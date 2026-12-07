import Foundation
import ChessCore

public final class ChessSearchEngine: SearchEngine, @unchecked Sendable {
    public static let mateScore = 100_000
    public static let mateThreshold = 90_000
    public static let maxPly = 64
    public static let maxQuiescencePly = 8

    private let tt: TranspositionTable
    private let evaluator: Evaluator
    private let stopLock = NSLock()
    private var externalStop = false

    public init(ttMegabytes: Int = 16, evaluator: Evaluator = DefaultEvaluator()) {
        self.tt = TranspositionTable(megabytes: ttMegabytes)
        self.evaluator = evaluator
    }

    public func stop() {
        stopLock.lock()
        externalStop = true
        stopLock.unlock()
    }

    public func newGame() {
        tt.clear()
    }

    private func isStopped() -> Bool {
        stopLock.lock()
        let v = externalStop
        stopLock.unlock()
        return v
    }

    private func resetStop() {
        stopLock.lock()
        externalStop = false
        stopLock.unlock()
    }

    // MARK: - Bitboard SEE (Static Exchange Evaluation)

    private static let seePieceValues: [Int] = [100, 320, 330, 500, 900, 20_000]

    @inline(__always)
    private static func attackersTo(_ pos: Position, sq: Int, occ: UInt64) -> UInt64 {
        let wp = BitboardTables.pawnAttacks[1][sq] & pos.pieces.0
        let bp = BitboardTables.pawnAttacks[0][sq] & pos.pieces.6
        let knights = BitboardTables.knightAttacks[sq] & (pos.pieces.1 | pos.pieces.7)
        let kings = BitboardTables.kingAttacks[sq] & (pos.pieces.5 | pos.pieces.11)
        let bishops = BitboardTables.bishopAttacks(sq: sq, occ: occ) & (pos.pieces.2 | pos.pieces.8 | pos.pieces.4 | pos.pieces.10)
        let rooks = BitboardTables.rookAttacks(sq: sq, occ: occ) & (pos.pieces.3 | pos.pieces.9 | pos.pieces.4 | pos.pieces.10)
        return wp | bp | knights | kings | bishops | rooks
    }

    public static func see(_ pos: Position, move: UInt32) -> Int {
        let from = PackedMove.from(move)
        let to = PackedMove.to(move)
        let promo = PackedMove.promo(move)
        let isEP = PackedMove.isEnPassant(move)

        let attackerCode = Int(pos.mailbox[from])
        guard attackerCode != Position.emptyPiece else { return 0 }

        var gain = [Int](repeating: 0, count: 32)
        var d = 0

        let initialCaptured: Int
        if isEP {
            initialCaptured = seePieceValues[0]
        } else {
            let capCode = Int(pos.mailbox[to])
            initialCaptured = capCode != Position.emptyPiece ? seePieceValues[capCode % 6] : 0
        }

        gain[0] = initialCaptured
        var attackerType = attackerCode % 6
        if promo != 0 {
            gain[0] += seePieceValues[promo] - seePieceValues[0]
            attackerType = promo
        }

        var occ = pos.allOcc ^ (1 &<< from)
        if isEP {
            let capSq = pos.turn == .white ? (to + 8) : (to - 8)
            occ ^= (1 &<< capSq)
        }

        var sideToMove = pos.turn.opposite
        var allAttackers = attackersTo(pos, sq: to, occ: occ) & occ
        let diagSliders = pos.pieces.2 | pos.pieces.8 | pos.pieces.4 | pos.pieces.10
        let orthoSliders = pos.pieces.3 | pos.pieces.9 | pos.pieces.4 | pos.pieces.10

        while d < 31 {
            d += 1
            gain[d] = seePieceValues[attackerType] - gain[d - 1]
            if max(-gain[d - 1], gain[d]) < 0 { break }

            let sideOcc = sideToMove == .white ? pos.occ.0 : pos.occ.1
            let sideAttackers = allAttackers & sideOcc
            if sideAttackers == 0 { break }

            let base = sideToMove == .white ? 0 : 6
            var pickedSq = -1
            var nextType = 5
            for t in 0..<6 {
                let bb = sideAttackers & pos.bb(for: base + t)
                if bb != 0 {
                    pickedSq = bb.trailingZeroBitCount
                    nextType = t
                    break
                }
            }
            if pickedSq < 0 { break }

            attackerType = nextType
            occ ^= (1 &<< pickedSq)
            if nextType == 0 || nextType == 2 || nextType == 4 {
                allAttackers |= BitboardTables.bishopAttacks(sq: to, occ: occ) & diagSliders
            }
            if nextType == 3 || nextType == 4 {
                allAttackers |= BitboardTables.rookAttacks(sq: to, occ: occ) & orthoSliders
            }
            allAttackers &= occ
            sideToMove = sideToMove.opposite
        }

        while d > 1 {
            d -= 1
            gain[d - 1] = -max(-gain[d - 1], gain[d])
        }
        return gain[0]
    }

    // MARK: - Search Entry Points

    public func search(_ pos: Position, historyHashes: [UInt64], limits: SearchLimits) -> SearchInfo? {
        resetStop()
        tt.newSearch()

        var rootPos = pos
        let legalRoot = rootPos.legalMoves()
        if legalRoot.isEmpty { return nil }

        let startTime = CFAbsoluteTimeGetCurrent()
        let timeLimitSec: TimeInterval? = limits.moveTimeMs.map { TimeInterval($0) / 1000.0 }
        let nodeLimit = limits.nodes
        let maxDepth = max(1, min(Self.maxPly - 4, limits.depth))
        let multiPV = min(limits.multiPV, legalRoot.count)

        let mainWorker = SearchWorker(
            tt: tt,
            evaluator: evaluator,
            historyHashes: historyHashes,
            startTime: startTime,
            timeLimitSec: timeLimitSec,
            nodeLimit: nodeLimit,
            externalStopCheck: { [weak self] in self?.isStopped() ?? true }
        )

        var helperWorkers: [SearchWorker] = []
        let helperGroup = DispatchGroup()
        let extraThreads = max(0, limits.threads - 1)
        if extraThreads > 0 && multiPV == 1 && legalRoot.count > 1 {
            for t in 1...extraThreads {
                let worker = SearchWorker(
                    tt: tt,
                    evaluator: evaluator,
                    historyHashes: historyHashes,
                    startTime: startTime,
                    timeLimitSec: timeLimitSec,
                    nodeLimit: nodeLimit,
                    externalStopCheck: { [weak self] in self?.isStopped() ?? true }
                )
                helperWorkers.append(worker)
                let startDepth = 1 + (t % 2)
                let helperPos = pos
                helperGroup.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    _ = worker.runIterativeDeepening(
                        pos: helperPos,
                        legalRoot: legalRoot,
                        maxDepth: maxDepth,
                        startDepth: startDepth,
                        multiPV: 1
                    )
                    helperGroup.leave()
                }
            }
        }

        let result = mainWorker.runIterativeDeepening(
            pos: pos,
            legalRoot: legalRoot,
            maxDepth: maxDepth,
            startDepth: 1,
            multiPV: multiPV
        )

        stop()
        helperGroup.wait()

        var totalNodes = mainWorker.nodes
        for w in helperWorkers { totalNodes += w.nodes }
        let elapsed = max(0.001, CFAbsoluteTimeGetCurrent() - startTime)
        let nps = Int(Double(totalNodes) / elapsed)

        return SearchInfo(
            depth: result.depth,
            nodes: totalNodes,
            nps: nps,
            timeMs: Int(elapsed * 1000),
            lines: result.lines
        )
    }

    public func evaluateSingleMove(
        _ pos: Position,
        move: Move,
        historyHashes: [UInt64],
        depth: Int,
        timeMs: Int
    ) -> PVLine? {
        resetStop()
        var p = pos
        guard let packed = p.pack(move) else { return nil }

        let startTime = CFAbsoluteTimeGetCurrent()
        let worker = SearchWorker(
            tt: tt,
            evaluator: evaluator,
            historyHashes: historyHashes,
            startTime: startTime,
            timeLimitSec: TimeInterval(timeMs) / 1000.0,
            nodeLimit: nil,
            externalStopCheck: { [weak self] in self?.isStopped() ?? true }
        )

        worker.prepareRootAccumulator(for: p)
        let movingPiece = Int(p.mailbox[PackedMove.from(packed)])
        let captured = p.mailbox[PackedMove.to(packed)]
        let prevTurn = p.turn
        let undo = p.makeMove(packed)
        worker.pushAccumulatorMove(fromPly: 0, toPly: 1, posAfter: p, move: packed, movingPiece: movingPiece, capturedPiece: captured, prevTurn: prevTurn)
        var bestScore = 0
        var completedDepth = 0
        let targetDepth = max(1, min(Self.maxPly - 4, depth))

        for d in 1...targetDepth {
            if worker.shouldAbort() { break }
            let val = -worker.alphaBeta(&p, depth: d - 1, ply: 1, accPly: 1, alpha: -Self.mateScore, beta: Self.mateScore, allowNull: true, lastMove: packed)
            if worker.aborted { break }
            bestScore = val
            completedDepth = d
        }

        if completedDepth == 0 {
            bestScore = -worker.evaluatePosition(p, accPly: 1)
            completedDepth = 1
        }
        p.unmakeMove(packed, undo)

        let score = Self.makeSearchScore(bestScore)
        var pvPos = pos
        _ = pvPos.makeMove(packed)
        let tail = worker.extractPV(from: &pvPos, maxLen: 7)
        return PVLine(move: move, score: score, depth: completedDepth, pv: [move] + tail)
    }

    fileprivate static func makeSearchScore(_ cp: Int) -> SearchScore {
        if cp >= mateThreshold {
            let plies = max(1, mateScore - cp)
            return .mate(plies: plies)
        }
        if cp <= -mateThreshold {
            let plies = max(1, mateScore + cp)
            return .mate(plies: -plies)
        }
        return .cp(cp)
    }
}

// MARK: - Search Worker (Zero-allocation per-ply buffers)

private final class SearchWorker: @unchecked Sendable {
    let tt: TranspositionTable
    let evaluator: Evaluator
    let nnue: NNUEEvaluator?
    let accStack: NNUEAccumulatorStack?
    let startTime: CFAbsoluteTime
    let timeLimitSec: TimeInterval?
    let nodeLimit: UInt64?
    let externalStopCheck: () -> Bool

    var nodes: UInt64 = 0
    var aborted = false

    private var moveBuf = [UInt32](repeating: 0, count: (ChessSearchEngine.maxPly + ChessSearchEngine.maxQuiescencePly + 2) * 256)
    private var scoreBuf = [Int32](repeating: 0, count: (ChessSearchEngine.maxPly + ChessSearchEngine.maxQuiescencePly + 2) * 256)
    private var killers = [UInt32](repeating: 0, count: ChessSearchEngine.maxPly * 2)
    private var history = [Int](repeating: 0, count: 12 * 64)
    private var counterMoves = [UInt32](repeating: 0, count: 64 * 64)
    private var pathHashes: [UInt64]
    private var gameHistorySet: Set<UInt64>

    init(
        tt: TranspositionTable,
        evaluator: Evaluator,
        historyHashes: [UInt64],
        startTime: CFAbsoluteTime,
        timeLimitSec: TimeInterval?,
        nodeLimit: UInt64?,
        externalStopCheck: @escaping () -> Bool
    ) {
        self.tt = tt
        self.evaluator = evaluator
        let resolvedNNUE = (evaluator as? NNUEEvaluator) ?? (evaluator as? DefaultEvaluator)?.nnueEvaluator
        self.nnue = resolvedNNUE
        self.accStack = resolvedNNUE?.makeAccumulatorStack(maxDepth: ChessSearchEngine.maxPly + ChessSearchEngine.maxQuiescencePly + 4)
        self.startTime = startTime
        self.timeLimitSec = timeLimitSec
        self.nodeLimit = nodeLimit
        self.externalStopCheck = externalStopCheck
        self.gameHistorySet = Set(historyHashes)
        self.pathHashes = []
        self.pathHashes.reserveCapacity(ChessSearchEngine.maxPly + 8)
    }

    @inline(__always)
    func prepareRootAccumulator(for pos: Position) {
        if let nnue, let accStack {
            nnue.refreshAccumulator(accStack, ply: 0, pos: pos)
        }
    }

    @inline(__always)
    func pushAccumulatorMove(
        fromPly: Int,
        toPly: Int,
        posAfter: Position,
        move: UInt32,
        movingPiece: Int,
        capturedPiece: UInt8,
        prevTurn: Side
    ) {
        if let nnue, let accStack {
            nnue.pushMove(
                accStack,
                fromPly: fromPly,
                toPly: toPly,
                posAfter: posAfter,
                move: move,
                movingPiece: movingPiece,
                capturedPiece: capturedPiece,
                prevTurn: prevTurn
            )
        }
    }

    @inline(__always)
    func evaluatePosition(_ pos: Position, accPly: Int) -> Int {
        if let nnue, let accStack {
            return nnue.evaluate(accStack, ply: accPly, turn: pos.turn)
        }
        return evaluator.evaluate(pos)
    }

    @inline(__always)
    func shouldAbort() -> Bool {
        if aborted { return true }
        if (nodes & 1023) == 0 {
            if externalStopCheck() {
                aborted = true
                return true
            }
            if let timeLimitSec, CFAbsoluteTimeGetCurrent() - startTime >= timeLimitSec {
                aborted = true
                return true
            }
            if let nodeLimit, nodes >= nodeLimit {
                aborted = true
                return true
            }
        }
        return false
    }

    func runIterativeDeepening(
        pos initialPos: Position,
        legalRoot: [UInt32],
        maxDepth: Int,
        startDepth: Int,
        multiPV: Int
    ) -> (depth: Int, lines: [PVLine]) {
        var pos = initialPos
        prepareRootAccumulator(for: pos)
        var orderedRoot = legalRoot
        var completedDepth = 0
        var bestLines: [PVLine] = []

        var prevBestScore = 0

        for depth in startDepth...maxDepth {
            if shouldAbort() { break }

            var candidates: [(move: UInt32, score: Int)] = []
            candidates.reserveCapacity(orderedRoot.count)

            if multiPV == 1 {
                var alpha = -ChessSearchEngine.mateScore
                var beta = ChessSearchEngine.mateScore
                var delta = 35
                if depth >= 4 && abs(prevBestScore) < ChessSearchEngine.mateThreshold {
                    alpha = max(-ChessSearchEngine.mateScore, prevBestScore - delta)
                    beta = min(ChessSearchEngine.mateScore, prevBestScore + delta)
                }

                var bestMove: UInt32 = orderedRoot[0]
                var bestScore = -ChessSearchEngine.mateScore

                while true {
                    bestScore = -ChessSearchEngine.mateScore
                    var curAlpha = alpha
                    for (idx, m) in orderedRoot.enumerated() {
                        let movingPiece = Int(pos.mailbox[PackedMove.from(m)])
                        let captured = pos.mailbox[PackedMove.to(m)]
                        let prevTurn = pos.turn
                        let undo = pos.makeMove(m)
                        pushAccumulatorMove(fromPly: 0, toPly: 1, posAfter: pos, move: m, movingPiece: movingPiece, capturedPiece: captured, prevTurn: prevTurn)
                        let score: Int
                        if idx == 0 {
                            score = -alphaBeta(&pos, depth: depth - 1, ply: 1, accPly: 1, alpha: -beta, beta: -curAlpha, allowNull: true, lastMove: m)
                        } else {
                            var s = -alphaBeta(&pos, depth: depth - 1, ply: 1, accPly: 1, alpha: -curAlpha - 1, beta: -curAlpha, allowNull: true, lastMove: m)
                            if !aborted && s > curAlpha && s < beta {
                                s = -alphaBeta(&pos, depth: depth - 1, ply: 1, accPly: 1, alpha: -beta, beta: -curAlpha, allowNull: true, lastMove: m)
                            }
                            score = s
                        }
                        pos.unmakeMove(m, undo)
                        if aborted { break }

                        if score > bestScore {
                            bestScore = score
                            bestMove = m
                        }
                        if score > curAlpha {
                            curAlpha = score
                        }
                        if curAlpha >= beta { break }
                    }

                    if aborted { break }

                    if bestScore <= alpha && alpha > -ChessSearchEngine.mateScore {
                        delta *= 2
                        alpha = max(-ChessSearchEngine.mateScore, bestScore - delta)
                        if delta > 600 { alpha = -ChessSearchEngine.mateScore }
                    } else if bestScore >= beta && beta < ChessSearchEngine.mateScore {
                        delta *= 2
                        beta = min(ChessSearchEngine.mateScore, bestScore + delta)
                        if delta > 600 { beta = ChessSearchEngine.mateScore }
                    } else {
                        break
                    }
                }

                if aborted { break }
                prevBestScore = bestScore
                if let idx = orderedRoot.firstIndex(of: bestMove), idx != 0 {
                    orderedRoot.remove(at: idx)
                    orderedRoot.insert(bestMove, at: 0)
                }
                candidates.append((bestMove, bestScore))
            } else {
                // Multi-PV root search
                let aspHalf = (depth >= 5 && abs(prevBestScore) < ChessSearchEngine.mateThreshold) ? 180 : ChessSearchEngine.mateScore
                var worstIncluded = -ChessSearchEngine.mateScore

                for (idx, m) in orderedRoot.enumerated() {
                    let movingPiece = Int(pos.mailbox[PackedMove.from(m)])
                    let captured = pos.mailbox[PackedMove.to(m)]
                    let prevTurn = pos.turn
                    let undo = pos.makeMove(m)
                    pushAccumulatorMove(fromPly: 0, toPly: 1, posAfter: pos, move: m, movingPiece: movingPiece, capturedPiece: captured, prevTurn: prevTurn)
                    let coachAlpha = idx < multiPV
                        ? max(-ChessSearchEngine.mateScore, prevBestScore - aspHalf)
                        : worstIncluded
                    let score = -alphaBeta(&pos, depth: depth - 1, ply: 1, accPly: 1, alpha: -ChessSearchEngine.mateScore, beta: -coachAlpha, allowNull: true, lastMove: m)
                    pos.unmakeMove(m, undo)
                    if aborted { break }

                    candidates.append((m, score))
                    if candidates.count >= multiPV {
                        candidates.sort { $0.score > $1.score }
                        worstIncluded = candidates[multiPV - 1].score
                    }
                }
                if aborted { break }
                candidates.sort { $0.score > $1.score }
                if let top = candidates.first { prevBestScore = top.score }
                // Put top multiPV moves at front for next iteration
                let topMoves = candidates.prefix(multiPV).map(\.move)
                var rest = orderedRoot.filter { !topMoves.contains($0) }
                orderedRoot = topMoves + rest
                rest.removeAll(keepingCapacity: false)
            }

            completedDepth = depth
            bestLines = candidates.prefix(multiPV).map { item in
                var pvPos = initialPos
                _ = pvPos.makeMove(item.move)
                let tail = extractPV(from: &pvPos, maxLen: 7)
                let mv = PackedMove.toMove(item.move)
                return PVLine(
                    move: mv,
                    score: ChessSearchEngine.makeSearchScore(item.score),
                    depth: depth,
                    pv: [mv] + tail
                )
            }
        }

        if bestLines.isEmpty, let first = legalRoot.first {
            let mv = PackedMove.toMove(first)
            bestLines = [PVLine(move: mv, score: .cp(evaluatePosition(initialPos, accPly: 0)), depth: 1, pv: [mv])]
            completedDepth = 1
        }
        return (completedDepth, bestLines)
    }

    func extractPV(from pos: inout Position, maxLen: Int) -> [Move] {
        var pv: [Move] = []
        pv.reserveCapacity(maxLen)
        var seen: Set<UInt64> = [pos.zobrist]

        for _ in 0..<maxLen {
            guard let entry = tt.probe(key: pos.zobrist), entry.bestMove != 0 else { break }
            let legal = pos.legalMoves()
            guard legal.contains(entry.bestMove) else { break }
            _ = pos.makeMove(entry.bestMove)
            pv.append(PackedMove.toMove(entry.bestMove))
            if !seen.insert(pos.zobrist).inserted { break }
        }
        return pv
    }

    func alphaBeta(
        _ pos: inout Position,
        depth rawDepth: Int,
        ply: Int,
        accPly: Int,
        alpha rawAlpha: Int,
        beta rawBeta: Int,
        allowNull: Bool,
        lastMove: UInt32
    ) -> Int {
        if shouldAbort() { return 0 }
        if ply >= ChessSearchEngine.maxPly - 1 {
            return evaluatePosition(pos, accPly: accPly)
        }

        // Draw detection
        if pos.halfmoveClock >= 100 { return 0 }
        if pathHashes.contains(pos.zobrist) || gameHistorySet.contains(pos.zobrist) {
            return 0
        }

        let inCheck = pos.isInCheck(pos.turn)
        var depth = rawDepth
        if inCheck { depth += 1 }
        if depth <= 0 {
            return quiescence(&pos, ply: 0, accPly: accPly, alpha: rawAlpha, beta: rawBeta)
        }

        nodes += 1
        let isPV = (rawBeta - rawAlpha) > 1
        var alpha = rawAlpha
        let beta = rawBeta

        // TT Probe
        var ttMove: UInt32 = 0
        var ttStaticEval: Int? = nil
        if let entry = tt.probe(key: pos.zobrist) {
            ttMove = entry.bestMove
            ttStaticEval = Int(entry.staticEval)
            if !isPV && Int(entry.depth) >= depth {
                let ttScore = scoreFromTT(entry.score, ply: ply)
                let bound = TranspositionTable.Bound(rawValue: entry.bound) ?? .none
                if bound == .exact { return ttScore }
                if bound == .lower && ttScore >= beta { return ttScore }
                if bound == .upper && ttScore <= alpha { return ttScore }
            }
        }

        // Internal Iterative Reduction (IIR)
        if depth >= 4 && ttMove == 0 {
            depth -= 1
        }

        let staticEval = ttStaticEval ?? evaluatePosition(pos, accPly: accPly)

        // Reverse Futility Pruning (RFP)
        if !isPV && !inCheck && depth <= 3 && abs(beta) < ChessSearchEngine.mateThreshold {
            let margin = 120 * depth
            if staticEval - margin >= beta {
                return staticEval - margin
            }
        }

        // Null Move Pruning (NMP) — no piece moves, so reuse the same accPly
        if allowNull && !isPV && !inCheck && depth >= 3 && staticEval >= beta && hasNonPawnMaterial(pos, side: pos.turn) {
            let r = 2 + (depth >= 6 ? 1 : 0)
            let saved = pos.makeNullMove()
            pathHashes.append(pos.zobrist)
            let nullScore = -alphaBeta(&pos, depth: depth - 1 - r, ply: ply + 1, accPly: accPly, alpha: -beta, beta: -beta + 1, allowNull: false, lastMove: 0)
            pathHashes.removeLast()
            pos.unmakeNullMove(saved)
            if aborted { return 0 }
            if nullScore >= beta {
                return nullScore >= ChessSearchEngine.mateThreshold ? beta : nullScore
            }
        }

        let startOffset = ply * 256
        let endOffset = pos.generatePseudoMoves(into: &moveBuf, startOffset: startOffset, capturesOnly: false)
        scoreMoves(pos, start: startOffset, end: endOffset, ply: ply, ttMove: ttMove, lastMove: lastMove)

        var bestMove: UInt32 = 0
        var bestScore = -ChessSearchEngine.mateScore
        var legalCount = 0
        let us = pos.turn
        let futilityAllowed = !isPV && !inCheck && depth <= 3 && (staticEval + 150 * depth <= alpha)

        pathHashes.append(pos.zobrist)
        defer { pathHashes.removeLast() }

        for i in startOffset..<endOffset {
            let m = pickBestMove(start: i, end: endOffset)
            let isQuiet = !PackedMove.isCapture(m) && PackedMove.promo(m) == 0

            let movingPiece = Int(pos.mailbox[PackedMove.from(m)])
            let captured = pos.mailbox[PackedMove.to(m)]
            let undo = pos.makeMove(m)
            if pos.isInCheck(us) {
                pos.unmakeMove(m, undo)
                continue
            }
            legalCount += 1

            let givesCheck = pos.isInCheck(pos.turn)

            // Futility Pruning
            if futilityAllowed && legalCount > 1 && isQuiet && !givesCheck {
                pos.unmakeMove(m, undo)
                continue
            }

            let nextAccPly = accPly + 1
            pushAccumulatorMove(fromPly: accPly, toPly: nextAccPly, posAfter: pos, move: m, movingPiece: movingPiece, capturedPiece: captured, prevTurn: us)

            var score: Int
            if legalCount == 1 {
                score = -alphaBeta(&pos, depth: depth - 1, ply: ply + 1, accPly: nextAccPly, alpha: -beta, beta: -alpha, allowNull: true, lastMove: m)
            } else {
                var reduction = 0
                if depth >= 3 && legalCount >= 4 && isQuiet && !inCheck && !givesCheck {
                    reduction = 1
                    if depth >= 5 && legalCount >= 8 { reduction = 2 }
                    if depth >= 8 && legalCount >= 16 { reduction = 3 }
                    reduction = min(reduction, depth - 2)
                }

                score = -alphaBeta(&pos, depth: depth - 1 - reduction, ply: ply + 1, accPly: nextAccPly, alpha: -alpha - 1, beta: -alpha, allowNull: true, lastMove: m)
                if !aborted && reduction > 0 && score > alpha {
                    score = -alphaBeta(&pos, depth: depth - 1, ply: ply + 1, accPly: nextAccPly, alpha: -alpha - 1, beta: -alpha, allowNull: true, lastMove: m)
                }
                if !aborted && score > alpha && score < beta {
                    score = -alphaBeta(&pos, depth: depth - 1, ply: ply + 1, accPly: nextAccPly, alpha: -beta, beta: -alpha, allowNull: true, lastMove: m)
                }
            }
            pos.unmakeMove(m, undo)

            if aborted { return 0 }

            if score > bestScore {
                bestScore = score
                bestMove = m
            }
            if score > alpha {
                alpha = score
                if alpha >= beta {
                    if isQuiet {
                        let kIdx = ply * 2
                        if killers[kIdx] != m {
                            killers[kIdx + 1] = killers[kIdx]
                            killers[kIdx] = m
                        }
                        let piece = Int(pos.mailbox[PackedMove.from(m)])
                        if piece < 12 {
                            let hIdx = piece * 64 + PackedMove.to(m)
                            history[hIdx] = min(32_000, history[hIdx] + depth * depth)
                        }
                        if lastMove != 0 {
                            let cmIdx = PackedMove.from(lastMove) * 64 + PackedMove.to(lastMove)
                            counterMoves[cmIdx] = m
                        }
                    }
                    break
                }
            }
        }

        if legalCount == 0 {
            return inCheck ? (-ChessSearchEngine.mateScore + ply) : 0
        }

        let bound: TranspositionTable.Bound
        if bestScore >= beta {
            bound = .lower
        } else if bestScore > rawAlpha {
            bound = .exact
        } else {
            bound = .upper
        }

        tt.store(
            key: pos.zobrist,
            bestMove: bestMove,
            score: scoreToTT(bestScore, ply: ply),
            staticEval: Int16(clamping: staticEval),
            depth: Int8(clamping: depth),
            bound: bound
        )

        return bestScore
    }

    private func quiescence(_ pos: inout Position, ply: Int, accPly: Int, alpha rawAlpha: Int, beta: Int) -> Int {
        if shouldAbort() { return 0 }
        nodes += 1

        let standPat = evaluatePosition(pos, accPly: accPly)
        if ply >= ChessSearchEngine.maxQuiescencePly { return standPat }
        if standPat >= beta { return beta }

        var alpha = max(rawAlpha, standPat)
        let startOffset = (ChessSearchEngine.maxPly + ply) * 256
        let endOffset = pos.generatePseudoMoves(into: &moveBuf, startOffset: startOffset, capturesOnly: true)
        scoreMoves(pos, start: startOffset, end: endOffset, ply: ChessSearchEngine.maxPly - 1, ttMove: 0, lastMove: 0)

        let us = pos.turn
        for i in startOffset..<endOffset {
            let m = pickBestMove(start: i, end: endOffset)

            // Delta pruning
            let capCode = Int(pos.mailbox[PackedMove.to(m)])
            let capVal = capCode != Position.emptyPiece ? pieceVal(capCode % 6) : 100
            if standPat + capVal + 200 < alpha && PackedMove.promo(m) == 0 {
                continue
            }

            // SEE pruning
            if ChessSearchEngine.see(pos, move: m) < 0 {
                continue
            }

            let movingPiece = Int(pos.mailbox[PackedMove.from(m)])
            let captured = pos.mailbox[PackedMove.to(m)]
            let undo = pos.makeMove(m)
            if pos.isInCheck(us) {
                pos.unmakeMove(m, undo)
                continue
            }
            let nextAccPly = accPly + 1
            pushAccumulatorMove(fromPly: accPly, toPly: nextAccPly, posAfter: pos, move: m, movingPiece: movingPiece, capturedPiece: captured, prevTurn: us)
            let score = -quiescence(&pos, ply: ply + 1, accPly: nextAccPly, alpha: -beta, beta: -alpha)
            pos.unmakeMove(m, undo)

            if aborted { return 0 }
            if score >= beta { return beta }
            if score > alpha { alpha = score }
        }
        return alpha
    }

    @inline(__always)
    private func hasNonPawnMaterial(_ pos: Position, side: Side) -> Bool {
        let base = side == .white ? 0 : 6
        return (pos.bb(for: base + 1) | pos.bb(for: base + 2) | pos.bb(for: base + 3) | pos.bb(for: base + 4)) != 0
    }

    @inline(__always)
    private func pieceVal(_ t: Int) -> Int {
        switch t {
        case 0: 100
        case 1: 320
        case 2: 330
        case 3: 500
        case 4: 900
        default: 20_000
        }
    }

    private func scoreMoves(_ pos: Position, start: Int, end: Int, ply: Int, ttMove: UInt32, lastMove: UInt32) {
        let k1 = killers[ply * 2]
        let k2 = killers[ply * 2 + 1]
        let cm = lastMove != 0 ? counterMoves[PackedMove.from(lastMove) * 64 + PackedMove.to(lastMove)] : 0

        for i in start..<end {
            let m = moveBuf[i]
            if m == ttMove {
                scoreBuf[i] = 10_000_000
            } else if PackedMove.isCapture(m) || PackedMove.promo(m) != 0 {
                let seeVal = ChessSearchEngine.see(pos, move: m)
                let base: Int32 = seeVal >= 0 ? 5_000_000 : -1_000_000
                scoreBuf[i] = base + Int32(seeVal)
            } else if m == k1 {
                scoreBuf[i] = 4_000_000
            } else if m == k2 {
                scoreBuf[i] = 3_900_000
            } else if m == cm {
                scoreBuf[i] = 3_800_000
            } else {
                let piece = Int(pos.mailbox[PackedMove.from(m)])
                let h = piece < 12 ? history[piece * 64 + PackedMove.to(m)] : 0
                scoreBuf[i] = Int32(h)
            }
        }
    }

    @inline(__always)
    private func pickBestMove(start: Int, end: Int) -> UInt32 {
        var bestIdx = start
        var bestScore = scoreBuf[start]
        var j = start + 1
        while j < end {
            if scoreBuf[j] > bestScore {
                bestScore = scoreBuf[j]
                bestIdx = j
            }
            j += 1
        }
        if bestIdx != start {
            moveBuf.swapAt(start, bestIdx)
            scoreBuf.swapAt(start, bestIdx)
        }
        return moveBuf[start]
    }

    @inline(__always)
    private func scoreToTT(_ score: Int, ply: Int) -> Int32 {
        if score >= ChessSearchEngine.mateThreshold { return Int32(score + ply) }
        if score <= -ChessSearchEngine.mateThreshold { return Int32(score - ply) }
        return Int32(score)
    }

    @inline(__always)
    private func scoreFromTT(_ score: Int32, ply: Int) -> Int {
        let s = Int(score)
        if s >= ChessSearchEngine.mateThreshold { return s - ply }
        if s <= -ChessSearchEngine.mateThreshold { return s + ply }
        return s
    }
}
