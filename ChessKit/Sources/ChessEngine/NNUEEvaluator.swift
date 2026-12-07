import Foundation
import ChessCore

/// Per-worker stack of HalfKA accumulators (256 Int16 White + 256 Int16 Black per ply)
/// plus zero-allocation scratch buffers for hidden layers.
public final class NNUEAccumulatorStack {
    public static let stridePerPly = NNUEEvaluator.hidden1 * 2 // 512 Int16 (0..<256 White, 256..<512 Black)
    public static let vectorsPerHalf = NNUEEvaluator.hidden1 / 8 // 32 SIMD8<Int16>

    public let maxDepth: Int
    fileprivate let rawBuffer: UnsafeMutableRawPointer
    fileprivate let accPtr: UnsafeMutablePointer<Int16>
    fileprivate let h1Out: UnsafeMutablePointer<Int32>
    fileprivate let h2Out: UnsafeMutablePointer<Int32>

    public init(maxDepth: Int) {
        self.maxDepth = max(2, maxDepth)
        let byteCount = self.maxDepth * Self.stridePerPly * MemoryLayout<Int16>.stride
        self.rawBuffer = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 16)
        self.accPtr = rawBuffer.bindMemory(to: Int16.self, capacity: self.maxDepth * Self.stridePerPly)
        self.h1Out = UnsafeMutablePointer<Int32>.allocate(capacity: NNUEEvaluator.hidden2)
        self.h2Out = UnsafeMutablePointer<Int32>.allocate(capacity: NNUEEvaluator.hidden3)
    }

    deinit {
        rawBuffer.deallocate()
        h1Out.deallocate()
        h2Out.deallocate()
    }

    @inline(__always)
    fileprivate func whitePtr(at ply: Int) -> UnsafeMutablePointer<Int16> {
        accPtr.advanced(by: ply * Self.stridePerPly)
    }

    @inline(__always)
    fileprivate func blackPtr(at ply: Int) -> UnsafeMutablePointer<Int16> {
        accPtr.advanced(by: ply * Self.stridePerPly + NNUEEvaluator.hidden1)
    }
}

/// HalfKA NNUE Evaluator:
/// Input (32 mirrored king buckets * 12 pieces * 64 squares) -> 256x2 (SCReLU, Int16) -> 16 (Int8) -> 32 -> 1
/// Supports O(1) incremental accumulator updates per move via `NNUEAccumulatorStack`.
public final class NNUEEvaluator: Evaluator, @unchecked Sendable {
    public enum LoadError: Error {
        case invalidHeader
        case truncatedFile
    }

    public static let kingBuckets = 32
    public static let piecePlanes = 12
    public static let squares = 64
    public static let hidden1 = 256
    public static let hidden2 = 16
    public static let hidden3 = 32
    public static let qa: Int32 = 255
    public static let qb: Int32 = 64
    public static let evalScale: Int32 = 400

    private let ftWeightsRaw: UnsafeMutableRawPointer
    private let ftWeights: UnsafeMutablePointer<Int16> // [32 * 12 * 64 * 256], 16-byte aligned
    private let ftBiasRaw: UnsafeMutableRawPointer
    private let ftBias: UnsafeMutablePointer<Int16>    // [256], 16-byte aligned
    private let l1Weights: [Int8]  // [16 * 512]
    private let l1Bias: [Int32]    // [16]
    private let l2Weights: [Int8]  // [32 * 16]
    private let l2Bias: [Int32]    // [32]
    private let outWeights: [Int8] // [32]
    private let outBias: Int32     // Rescaled to QB * QB (4096) to match h2Out * outWeights

    public init(url: URL) throws {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count >= 20 else { throw LoadError.invalidHeader }

        let magic = String(bytes: data[0..<4], encoding: .ascii)
        guard magic == "CNNU" else { throw LoadError.invalidHeader }

        var offset = 4
        func readUInt32() throws -> UInt32 {
            guard offset + 4 <= data.count else { throw LoadError.truncatedFile }
            let val = data.withUnsafeBytes { ptr in
                ptr.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
            }
            offset += 4
            return val
        }

        let version = try readUInt32()
        let h1 = Int(try readUInt32())
        let h2 = Int(try readUInt32())
        let h3 = Int(try readUInt32())
        guard version == 1, h1 == Self.hidden1, h2 == Self.hidden2, h3 == Self.hidden3 else {
            throw LoadError.invalidHeader
        }

        func readAlignedInt16(_ count: Int) throws -> (UnsafeMutableRawPointer, UnsafeMutablePointer<Int16>) {
            let byteCount = count * MemoryLayout<Int16>.stride
            guard offset + byteCount <= data.count else { throw LoadError.truncatedFile }
            let raw = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 16)
            data.withUnsafeBytes { rawPtr in
                let src = rawPtr.baseAddress!.advanced(by: offset)
                memcpy(raw, src, byteCount)
            }
            offset += byteCount
            return (raw, raw.bindMemory(to: Int16.self, capacity: count))
        }

        func readArray<T>(_ count: Int, as type: T.Type) throws -> [T] {
            let byteCount = count * MemoryLayout<T>.stride
            guard offset + byteCount <= data.count else { throw LoadError.truncatedFile }
            let arr = Array<T>(unsafeUninitializedCapacity: count) { buffer, initializedCount in
                data.withUnsafeBytes { rawPtr in
                    let src = rawPtr.baseAddress!.advanced(by: offset)
                    memcpy(buffer.baseAddress!, src, byteCount)
                }
                initializedCount = count
            }
            offset += byteCount
            return arr
        }

        let ftCount = Self.kingBuckets * Self.piecePlanes * Self.squares * Self.hidden1
        let (ftWRaw, ftWPtr) = try readAlignedInt16(ftCount)
        let (ftBRaw, ftBPtr) = try readAlignedInt16(Self.hidden1)
        self.ftWeightsRaw = ftWRaw
        self.ftWeights = ftWPtr
        self.ftBiasRaw = ftBRaw
        self.ftBias = ftBPtr
        self.l1Weights = try readArray(Self.hidden1 * 2 * Self.hidden2, as: Int8.self)
        self.l1Bias = try readArray(Self.hidden2, as: Int32.self)
        self.l2Weights = try readArray(Self.hidden2 * Self.hidden3, as: Int8.self)
        self.l2Bias = try readArray(Self.hidden3, as: Int32.self)
        self.outWeights = try readArray(Self.hidden3, as: Int8.self)
        let outB = try readArray(1, as: Int32.self)
        // v1 files store out_b scaled by QA * QB (255 * 64), whereas h2Out * outWeights is scaled by QB * QB (64 * 64).
        self.outBias = Int32((Int64(outB[0]) * Int64(Self.qb)) / Int64(Self.qa))
    }

    deinit {
        ftWeightsRaw.deallocate()
        ftBiasRaw.deallocate()
    }

    public func makeAccumulatorStack(maxDepth: Int) -> NNUEAccumulatorStack {
        NNUEAccumulatorStack(maxDepth: maxDepth)
    }

    @inline(__always)
    private static func kingBucket(kingSq: Int, perspective: Side) -> Int {
        let sq = perspective == .white ? kingSq : (kingSq ^ 56)
        let r = sq >> 3
        let c = sq & 7
        let mirroredC = c >= 4 ? (7 - c) : c
        return r * 4 + mirroredC
    }

    @inline(__always)
    private static func featureOffset(kingBucket: Int, mirror: Bool, pieceIdx: Int, sq: Int, perspective: Side) -> Int {
        let mSq = mirror ? (sq ^ 7) : sq
        let orientedSq: Int
        let orientedPiece: Int
        if perspective == .white {
            orientedSq = mSq
            orientedPiece = pieceIdx
        } else {
            orientedSq = mSq ^ 56
            orientedPiece = pieceIdx < 6 ? (pieceIdx + 6) : (pieceIdx - 6)
        }
        return ((kingBucket * Self.piecePlanes + orientedPiece) * Self.squares + orientedSq) * Self.hidden1
    }

    @inline(__always)
    private func addFeature(to dst: UnsafeMutablePointer<Int16>, offset: Int) {
        let count = NNUEAccumulatorStack.vectorsPerHalf
        dst.withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { dVec in
            ftWeights.advanced(by: offset).withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { sVec in
                for c in 0..<count {
                    dVec[c] &+= sVec[c]
                }
            }
        }
    }

    @inline(__always)
    private func subFeature(from dst: UnsafeMutablePointer<Int16>, offset: Int) {
        let count = NNUEAccumulatorStack.vectorsPerHalf
        dst.withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { dVec in
            ftWeights.advanced(by: offset).withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { sVec in
                for c in 0..<count {
                    dVec[c] &-= sVec[c]
                }
            }
        }
    }

    @inline(__always)
    private func subAddFeature(
        from src: UnsafePointer<Int16>,
        to dst: UnsafeMutablePointer<Int16>,
        subOffset: Int,
        addOffset: Int
    ) {
        let count = NNUEAccumulatorStack.vectorsPerHalf
        src.withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { sVec in
            dst.withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { dVec in
                ftWeights.advanced(by: subOffset).withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { subVec in
                    ftWeights.advanced(by: addOffset).withMemoryRebound(to: SIMD8<Int16>.self, capacity: count) { addVec in
                        for c in 0..<count {
                            dVec[c] = sVec[c] &- subVec[c] &+ addVec[c]
                        }
                    }
                }
            }
        }
    }

    @inline(__always)
    private func refreshPerspective(_ dst: UnsafeMutablePointer<Int16>, pos: Position, perspective: Side) {
        memcpy(dst, ftBias, Self.hidden1 * MemoryLayout<Int16>.stride)
        let kSq = perspective == .white ? pos.kingSq.0 : pos.kingSq.1
        let bucket = Self.kingBucket(kingSq: kSq, perspective: perspective)
        let mirror = (kSq & 7) >= 4

        for pieceIdx in 0..<12 {
            var bb = pos.bb(for: pieceIdx)
            while bb != 0 {
                let sq = bb.trailingZeroBitCount
                bb &= bb &- 1
                let off = Self.featureOffset(kingBucket: bucket, mirror: mirror, pieceIdx: pieceIdx, sq: sq, perspective: perspective)
                addFeature(to: dst, offset: off)
            }
        }
    }

    /// Fully recomputes both White and Black accumulators at `ply` from `pos`.
    public func refreshAccumulator(_ stack: NNUEAccumulatorStack, ply: Int, pos: Position) {
        refreshPerspective(stack.whitePtr(at: ply), pos: pos, perspective: .white)
        refreshPerspective(stack.blackPtr(at: ply), pos: pos, perspective: .black)
    }

    /// Incrementally updates the accumulator from `fromPly` into `toPly` for a move just applied to `posAfter`.
    /// Only refreshes a perspective if that side's king moved.
    @inline(__always)
    public func pushMove(
        _ stack: NNUEAccumulatorStack,
        fromPly: Int,
        toPly: Int,
        posAfter: Position,
        move: UInt32,
        movingPiece: Int,
        capturedPiece: UInt8,
        prevTurn: Side
    ) {
        let from = PackedMove.from(move)
        let to = PackedMove.to(move)
        let promo = PackedMove.promo(move)
        let isCastle = PackedMove.isCastle(move)
        let isEP = PackedMove.isEnPassant(move)
        let placedPiece = promo != 0 ? ((prevTurn == .white ? 0 : 6) + promo) : movingPiece

        let capSq: Int
        let capPiece: Int
        if isEP {
            capSq = prevTurn == .white ? (to + 8) : (to - 8)
            capPiece = prevTurn == .white ? 6 : 0
        } else if capturedPiece != Position.emptyPiece {
            capSq = to
            capPiece = Int(capturedPiece)
        } else {
            capSq = -1
            capPiece = -1
        }

        var rookPiece = -1
        var rookFrom = -1
        var rookTo = -1
        if isCastle {
            rookPiece = prevTurn == .white ? 3 : 9
            if to == 62 { rookFrom = 63; rookTo = 61 }
            else if to == 58 { rookFrom = 56; rookTo = 59 }
            else if to == 6 { rookFrom = 7; rookTo = 5 }
            else if to == 2 { rookFrom = 0; rookTo = 3 }
        }

        // White perspective
        let dstW = stack.whitePtr(at: toPly)
        if movingPiece == 5 {
            refreshPerspective(dstW, pos: posAfter, perspective: .white)
        } else {
            let srcW = stack.whitePtr(at: fromPly)
            let wk = posAfter.kingSq.0
            let wBucket = Self.kingBucket(kingSq: wk, perspective: .white)
            let wMirror = (wk & 7) >= 4
            let subOff = Self.featureOffset(kingBucket: wBucket, mirror: wMirror, pieceIdx: movingPiece, sq: from, perspective: .white)
            let addOff = Self.featureOffset(kingBucket: wBucket, mirror: wMirror, pieceIdx: placedPiece, sq: to, perspective: .white)
            subAddFeature(from: srcW, to: dstW, subOffset: subOff, addOffset: addOff)
            if capPiece >= 0 {
                let capOff = Self.featureOffset(kingBucket: wBucket, mirror: wMirror, pieceIdx: capPiece, sq: capSq, perspective: .white)
                subFeature(from: dstW, offset: capOff)
            }
            if rookPiece >= 0 {
                let rSub = Self.featureOffset(kingBucket: wBucket, mirror: wMirror, pieceIdx: rookPiece, sq: rookFrom, perspective: .white)
                let rAdd = Self.featureOffset(kingBucket: wBucket, mirror: wMirror, pieceIdx: rookPiece, sq: rookTo, perspective: .white)
                subFeature(from: dstW, offset: rSub)
                addFeature(to: dstW, offset: rAdd)
            }
        }

        // Black perspective
        let dstB = stack.blackPtr(at: toPly)
        if movingPiece == 11 {
            refreshPerspective(dstB, pos: posAfter, perspective: .black)
        } else {
            let srcB = stack.blackPtr(at: fromPly)
            let bk = posAfter.kingSq.1
            let bBucket = Self.kingBucket(kingSq: bk, perspective: .black)
            let bMirror = (bk & 7) >= 4
            let subOff = Self.featureOffset(kingBucket: bBucket, mirror: bMirror, pieceIdx: movingPiece, sq: from, perspective: .black)
            let addOff = Self.featureOffset(kingBucket: bBucket, mirror: bMirror, pieceIdx: placedPiece, sq: to, perspective: .black)
            subAddFeature(from: srcB, to: dstB, subOffset: subOff, addOffset: addOff)
            if capPiece >= 0 {
                let capOff = Self.featureOffset(kingBucket: bBucket, mirror: bMirror, pieceIdx: capPiece, sq: capSq, perspective: .black)
                subFeature(from: dstB, offset: capOff)
            }
            if rookPiece >= 0 {
                let rSub = Self.featureOffset(kingBucket: bBucket, mirror: bMirror, pieceIdx: rookPiece, sq: rookFrom, perspective: .black)
                let rAdd = Self.featureOffset(kingBucket: bBucket, mirror: bMirror, pieceIdx: rookPiece, sq: rookTo, perspective: .black)
                subFeature(from: dstB, offset: rSub)
                addFeature(to: dstB, offset: rAdd)
            }
        }
    }

    /// Evaluates the precomputed accumulator at `ply` with zero heap allocations.
    @inline(__always)
    public func evaluate(_ stack: NNUEAccumulatorStack, ply: Int, turn: Side) -> Int {
        let stmAcc = turn == .white ? stack.whitePtr(at: ply) : stack.blackPtr(at: ply)
        let oppAcc = turn == .white ? stack.blackPtr(at: ply) : stack.whitePtr(at: ply)
        let h1Out = stack.h1Out
        let h2Out = stack.h2Out

        // SCReLU on 512 -> 16 (output clamped to [0, QB=64] matching [0, 1] in PyTorch)
        l1Weights.withUnsafeBufferPointer { l1W in
            l1Bias.withUnsafeBufferPointer { l1B in
                for j in 0..<Self.hidden2 {
                    var sum: Int32 = l1B[j]
                    let wBase = j * (Self.hidden1 * 2)
                    for i in 0..<Self.hidden1 {
                        let v1 = max(Int32(0), min(Self.qa, Int32(stmAcc[i])))
                        let s1 = (v1 * v1) >> 8
                        sum += s1 * Int32(l1W[wBase + i])

                        let v2 = max(Int32(0), min(Self.qa, Int32(oppAcc[i])))
                        let s2 = (v2 * v2) >> 8
                        sum += s2 * Int32(l1W[wBase + Self.hidden1 + i])
                    }
                    h1Out[j] = max(0, min(Self.qb, sum >> 8))
                }
            }
        }

        // 16 -> 32 (output clamped to [0, QB=64] matching [0, 1] in PyTorch)
        l2Weights.withUnsafeBufferPointer { l2W in
            l2Bias.withUnsafeBufferPointer { l2B in
                for k in 0..<Self.hidden3 {
                    var sum = l2B[k]
                    let wBase = k * Self.hidden2
                    for j in 0..<Self.hidden2 {
                        sum += h1Out[j] * Int32(l2W[wBase + j])
                    }
                    h2Out[k] = max(0, min(Self.qb, sum >> 6))
                }
            }
        }

        // 32 -> 1 (h2Out * outWeights and outBias are both scaled by QB * QB = 4096)
        var outSum = outBias
        outWeights.withUnsafeBufferPointer { outW in
            for k in 0..<Self.hidden3 {
                outSum += h2Out[k] * Int32(outW[k])
            }
        }

        return Int((outSum * Self.evalScale) / (Self.qb * Self.qb))
    }

    /// Standalone evaluation for positions outside search.
    public func evaluate(_ pos: Position) -> Int {
        let stack = NNUEAccumulatorStack(maxDepth: 1)
        refreshAccumulator(stack, ply: 0, pos: pos)
        return evaluate(stack, ply: 0, turn: pos.turn)
    }
}
