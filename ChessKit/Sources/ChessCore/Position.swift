import Foundation

public enum PackedMove {
    public static let flagCastle: UInt32 = 1 << 15
    public static let flagEnPassant: UInt32 = 1 << 16
    public static let flagCapture: UInt32 = 1 << 17
    public static let flagDoublePush: UInt32 = 1 << 18

    @inline(__always)
    public static func make(
        from: Int,
        to: Int,
        promo: Int = 0,
        isCastle: Bool = false,
        isEnPassant: Bool = false,
        isCapture: Bool = false,
        isDoublePush: Bool = false
    ) -> UInt32 {
        var v = UInt32(from & 63) | (UInt32(to & 63) << 6) | (UInt32(promo & 7) << 12)
        if isCastle { v |= flagCastle }
        if isEnPassant { v |= flagEnPassant }
        if isCapture { v |= flagCapture }
        if isDoublePush { v |= flagDoublePush }
        return v
    }

    @inline(__always) public static func from(_ m: UInt32) -> Int { Int(m & 63) }
    @inline(__always) public static func to(_ m: UInt32) -> Int { Int((m >> 6) & 63) }
    /// 0=none, 1=knight, 2=bishop, 3=rook, 4=queen
    @inline(__always) public static func promo(_ m: UInt32) -> Int { Int((m >> 12) & 7) }
    @inline(__always) public static func isCastle(_ m: UInt32) -> Bool { (m & flagCastle) != 0 }
    @inline(__always) public static func isEnPassant(_ m: UInt32) -> Bool { (m & flagEnPassant) != 0 }
    @inline(__always) public static func isCapture(_ m: UInt32) -> Bool { (m & flagCapture) != 0 }
    @inline(__always) public static func isDoublePush(_ m: UInt32) -> Bool { (m & flagDoublePush) != 0 }

    @inline(__always)
    public static func toMove(_ m: UInt32) -> Move {
        let f = from(m)
        let t = to(m)
        let p: PieceKind?
        switch promo(m) {
        case 1: p = .knight
        case 2: p = .bishop
        case 3: p = .rook
        case 4: p = .queen
        default: p = nil
        }
        return Move(from: Square(r: f >> 3, c: f & 7), to: Square(r: t >> 3, c: t & 7), promotion: p)
    }

    public static func promoKind(_ promoCode: Int) -> PieceKind? {
        switch promoCode {
        case 1: .knight
        case 2: .bishop
        case 3: .rook
        case 4: .queen
        default: nil
        }
    }

    public static func promoCode(_ kind: PieceKind?) -> Int {
        switch kind {
        case .knight: 1
        case .bishop: 2
        case .rook: 3
        case .queen: 4
        default: 0
        }
    }
}

public struct Position: Sendable {
    public struct Undo: Sendable {
        public let capturedPiece: UInt8
        public let castling: UInt8
        public let epSquare: Int8
        public let halfmoveClock: UInt8
        public let zobrist: UInt64
    }

    public enum Error: Swift.Error {
        case invalidFEN
    }

    // 0..5 = White (P, N, B, R, Q, K), 6..11 = Black (p, n, b, r, q, k)
    public var pieces: (UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64)
    public var occ: (UInt64, UInt64)
    public var allOcc: UInt64
    public var mailbox: [UInt8]
    public var kingSq: (Int, Int)
    public var turn: Side
    public var castling: UInt8
    public var epSquare: Int8
    public var halfmoveClock: UInt8
    public var fullmoveNumber: UInt16
    public var zobrist: UInt64

    public static let emptyPiece: UInt8 = 255

    @inline(__always)
    public func bb(for piece: Int) -> UInt64 {
        switch piece {
        case 0: pieces.0
        case 1: pieces.1
        case 2: pieces.2
        case 3: pieces.3
        case 4: pieces.4
        case 5: pieces.5
        case 6: pieces.6
        case 7: pieces.7
        case 8: pieces.8
        case 9: pieces.9
        case 10: pieces.10
        case 11: pieces.11
        default: 0
        }
    }

    @inline(__always)
    private mutating func setBB(_ piece: Int, _ value: UInt64) {
        switch piece {
        case 0: pieces.0 = value
        case 1: pieces.1 = value
        case 2: pieces.2 = value
        case 3: pieces.3 = value
        case 4: pieces.4 = value
        case 5: pieces.5 = value
        case 6: pieces.6 = value
        case 7: pieces.7 = value
        case 8: pieces.8 = value
        case 9: pieces.9 = value
        case 10: pieces.10 = value
        case 11: pieces.11 = value
        default: break
        }
    }

    @inline(__always)
    private mutating func togglePiece(_ piece: Int, at sq: Int) {
        let bit: UInt64 = 1 &<< sq
        setBB(piece, bb(for: piece) ^ bit)
        if piece < 6 {
            occ.0 ^= bit
        } else {
            occ.1 ^= bit
        }
        allOcc = occ.0 | occ.1
        zobrist ^= Zobrist.pieceKeys[piece][sq]
    }

    public init(state: ChessState) {
        pieces = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        occ = (0, 0)
        allOcc = 0
        mailbox = Array(repeating: Self.emptyPiece, count: 64)
        kingSq = (60, 4)
        turn = state.turn
        castling = UInt8(state.castling.rawValue & 0x0F)
        epSquare = state.enPassantTarget.map { Int8($0.r * 8 + $0.c) } ?? -1
        halfmoveClock = UInt8(min(255, state.halfmoveClock))
        fullmoveNumber = UInt16(max(1, min(65535, state.fullmoveNumber)))
        zobrist = 0

        for r in 0..<8 {
            for c in 0..<8 {
                guard let p = state.grid[r][c] else { continue }
                let sq = r * 8 + c
                let idx = Self.pieceIndex(p)
                mailbox[sq] = UInt8(idx)
                togglePiece(idx, at: sq)
                if p.kind == .king {
                    if p.side == .white { kingSq.0 = sq } else { kingSq.1 = sq }
                }
            }
        }
        if turn == .black { zobrist ^= Zobrist.turnKey }
        zobrist ^= Zobrist.castlingKeys[Int(castling)]
        if epSquare >= 0 { zobrist ^= Zobrist.epFileKeys[Int(epSquare) & 7] }
    }

    public init(fen: String) throws {
        guard let state = ChessEngine.fromFEN(fen) else { throw Error.invalidFEN }
        self.init(state: state)
    }

    public func toChessState() -> ChessState {
        var grid = Array(repeating: [Piece?](repeating: nil, count: 8), count: 8)
        for sq in 0..<64 {
            let code = mailbox[sq]
            if code != Self.emptyPiece {
                grid[sq >> 3][sq & 7] = Self.pieceFromIndex(Int(code))
            }
        }
        let ep: Square? = epSquare >= 0 ? Square(r: Int(epSquare) >> 3, c: Int(epSquare) & 7) : nil
        return ChessState(
            grid: grid,
            turn: turn,
            castling: CastlingRights(rawValue: Int(castling)),
            enPassantTarget: ep,
            halfmoveClock: Int(halfmoveClock),
            fullmoveNumber: Int(fullmoveNumber)
        )
    }

    @inline(__always)
    public static func pieceIndex(_ p: Piece) -> Int {
        let base = p.side == .white ? 0 : 6
        switch p.kind {
        case .pawn: return base
        case .knight: return base + 1
        case .bishop: return base + 2
        case .rook: return base + 3
        case .queen: return base + 4
        case .king: return base + 5
        }
    }

    @inline(__always)
    public static func pieceFromIndex(_ idx: Int) -> Piece {
        let side: Side = idx < 6 ? .white : .black
        let kind: PieceKind
        switch idx % 6 {
        case 0: kind = .pawn
        case 1: kind = .knight
        case 2: kind = .bishop
        case 3: kind = .rook
        case 4: kind = .queen
        default: kind = .king
        }
        return Piece(side: side, kind: kind)
    }

    @inline(__always)
    public func isSquareAttacked(_ sq: Int, by side: Side) -> Bool {
        let base = side == .white ? 0 : 6
        // Pawns: squares from which `side` pawns attack `sq` = opposite-side pawn attacks from `sq`
        let oppSideIdx = side == .white ? 1 : 0
        if (BitboardTables.pawnAttacks[oppSideIdx][sq] & bb(for: base)) != 0 { return true }
        if (BitboardTables.knightAttacks[sq] & bb(for: base + 1)) != 0 { return true }
        if (BitboardTables.kingAttacks[sq] & bb(for: base + 5)) != 0 { return true }
        let queens = bb(for: base + 4)
        if (BitboardTables.rookAttacks(sq: sq, occ: allOcc) & (bb(for: base + 3) | queens)) != 0 { return true }
        if (BitboardTables.bishopAttacks(sq: sq, occ: allOcc) & (bb(for: base + 2) | queens)) != 0 { return true }
        return false
    }

    @inline(__always)
    public func isInCheck(_ side: Side) -> Bool {
        let kSq = side == .white ? kingSq.0 : kingSq.1
        return isSquareAttacked(kSq, by: side.opposite)
    }

    // Castling mask per square
    private static let castlingMask: [UInt8] = {
        var m = [UInt8](repeating: 0x0F, count: 64)
        m[0] = 0x0F & ~8   // a8 -> blackQueenSide (bit 3)
        m[4] = 0x0F & ~12  // e8 -> blackKingSide | blackQueenSide
        m[7] = 0x0F & ~4   // h8 -> blackKingSide (bit 2)
        m[56] = 0x0F & ~2  // a1 -> whiteQueenSide (bit 1)
        m[60] = 0x0F & ~3  // e1 -> whiteKingSide | whiteQueenSide
        m[63] = 0x0F & ~1  // h1 -> whiteKingSide (bit 0)
        return m
    }()

    @discardableResult
    public mutating func makeMove(_ packed: UInt32) -> Undo {
        let from = PackedMove.from(packed)
        let to = PackedMove.to(packed)
        let promo = PackedMove.promo(packed)
        let isCastle = PackedMove.isCastle(packed)
        let isEP = PackedMove.isEnPassant(packed)

        let movingPiece = Int(mailbox[from])
        var captured = mailbox[to]

        let undo = Undo(
            capturedPiece: captured,
            castling: castling,
            epSquare: epSquare,
            halfmoveClock: halfmoveClock,
            zobrist: zobrist
        )

        // Remove old EP and castling from zobrist
        if epSquare >= 0 { zobrist ^= Zobrist.epFileKeys[Int(epSquare) & 7] }
        zobrist ^= Zobrist.castlingKeys[Int(castling)]

        // Clear moving piece from origin
        mailbox[from] = Self.emptyPiece
        togglePiece(movingPiece, at: from)

        // Handle capture
        if isEP {
            let capSq = turn == .white ? (to + 8) : (to - 8)
            captured = mailbox[capSq]
            mailbox[capSq] = Self.emptyPiece
            togglePiece(Int(captured), at: capSq)
        } else if captured != Self.emptyPiece {
            togglePiece(Int(captured), at: to)
        }

        // Place moving (or promoted) piece at destination
        let placedPiece: Int
        if promo != 0 {
            placedPiece = (turn == .white ? 0 : 6) + promo
        } else {
            placedPiece = movingPiece
        }
        mailbox[to] = UInt8(placedPiece)
        togglePiece(placedPiece, at: to)

        // Update kingSq & castling rook
        if movingPiece == 5 {
            kingSq.0 = to
        } else if movingPiece == 11 {
            kingSq.1 = to
        }

        if isCastle {
            let rookPiece = turn == .white ? 3 : 9
            if to == 62 { // White O-O
                mailbox[63] = Self.emptyPiece; togglePiece(rookPiece, at: 63)
                mailbox[61] = UInt8(rookPiece); togglePiece(rookPiece, at: 61)
            } else if to == 58 { // White O-O-O
                mailbox[56] = Self.emptyPiece; togglePiece(rookPiece, at: 56)
                mailbox[59] = UInt8(rookPiece); togglePiece(rookPiece, at: 59)
            } else if to == 6 { // Black O-O
                mailbox[7] = Self.emptyPiece; togglePiece(rookPiece, at: 7)
                mailbox[5] = UInt8(rookPiece); togglePiece(rookPiece, at: 5)
            } else if to == 2 { // Black O-O-O
                mailbox[0] = Self.emptyPiece; togglePiece(rookPiece, at: 0)
                mailbox[3] = UInt8(rookPiece); togglePiece(rookPiece, at: 3)
            }
        }

        // Update EP square
        if PackedMove.isDoublePush(packed) {
            let ep = Int8((from + to) >> 1)
            epSquare = ep
            zobrist ^= Zobrist.epFileKeys[Int(ep) & 7]
        } else {
            epSquare = -1
        }

        // Update castling rights
        castling &= Self.castlingMask[from] & Self.castlingMask[to]
        zobrist ^= Zobrist.castlingKeys[Int(castling)]

        // Halfmove clock & fullmove
        if movingPiece == 0 || movingPiece == 6 || captured != Self.emptyPiece || isEP {
            halfmoveClock = 0
        } else {
            halfmoveClock &+= 1
        }
        if turn == .black {
            fullmoveNumber &+= 1
        }
        turn = turn.opposite
        zobrist ^= Zobrist.turnKey

        return undo
    }

    public mutating func unmakeMove(_ packed: UInt32, _ undo: Undo) {
        turn = turn.opposite
        if turn == .black {
            fullmoveNumber &-= 1
        }

        let from = PackedMove.from(packed)
        let to = PackedMove.to(packed)
        let promo = PackedMove.promo(packed)
        let isCastle = PackedMove.isCastle(packed)
        let isEP = PackedMove.isEnPassant(packed)

        let placedPiece = Int(mailbox[to])
        let originalPiece = promo != 0 ? (turn == .white ? 0 : 6) : placedPiece

        // Remove placed piece from destination
        mailbox[to] = Self.emptyPiece
        togglePiece(placedPiece, at: to)

        // Restore original piece at origin
        mailbox[from] = UInt8(originalPiece)
        togglePiece(originalPiece, at: from)

        if originalPiece == 5 { kingSq.0 = from } else if originalPiece == 11 { kingSq.1 = from }

        // Restore captured piece
        if isEP {
            let capSq = turn == .white ? (to + 8) : (to - 8)
            let capPawn = turn == .white ? 6 : 0
            mailbox[capSq] = UInt8(capPawn)
            togglePiece(capPawn, at: capSq)
        } else if undo.capturedPiece != Self.emptyPiece {
            mailbox[to] = undo.capturedPiece
            togglePiece(Int(undo.capturedPiece), at: to)
        }

        // Restore castling rook
        if isCastle {
            let rookPiece = turn == .white ? 3 : 9
            if to == 62 {
                mailbox[61] = Self.emptyPiece; togglePiece(rookPiece, at: 61)
                mailbox[63] = UInt8(rookPiece); togglePiece(rookPiece, at: 63)
            } else if to == 58 {
                mailbox[59] = Self.emptyPiece; togglePiece(rookPiece, at: 59)
                mailbox[56] = UInt8(rookPiece); togglePiece(rookPiece, at: 56)
            } else if to == 6 {
                mailbox[5] = Self.emptyPiece; togglePiece(rookPiece, at: 5)
                mailbox[7] = UInt8(rookPiece); togglePiece(rookPiece, at: 7)
            } else if to == 2 {
                mailbox[3] = Self.emptyPiece; togglePiece(rookPiece, at: 3)
                mailbox[0] = UInt8(rookPiece); togglePiece(rookPiece, at: 0)
            }
        }

        castling = undo.castling
        epSquare = undo.epSquare
        halfmoveClock = undo.halfmoveClock
        zobrist = undo.zobrist
    }

    public mutating func makeNullMove() -> (ep: Int8, zobrist: UInt64) {
        let saved = (epSquare, zobrist)
        if epSquare >= 0 {
            zobrist ^= Zobrist.epFileKeys[Int(epSquare) & 7]
            epSquare = -1
        }
        turn = turn.opposite
        zobrist ^= Zobrist.turnKey
        return saved
    }

    public mutating func unmakeNullMove(_ saved: (ep: Int8, zobrist: UInt64)) {
        turn = turn.opposite
        epSquare = saved.ep
        zobrist = saved.zobrist
    }

    /// Generates pseudo-legal moves into `buffer` starting at `startOffset`. Returns the end offset.
    public func generatePseudoMoves(into buffer: inout [UInt32], startOffset: Int, capturesOnly: Bool) -> Int {
        var idx = startOffset
        let isWhite = (turn == .white)
        let us = isWhite ? occ.0 : occ.1
        let enemyKingBB = bb(for: isWhite ? 11 : 5)
        let them = (isWhite ? occ.1 : occ.0) & ~enemyKingBB
        let empty = ~allOcc
        let base = isWhite ? 0 : 6
        let targetMask = capturesOnly ? them : (~us & ~enemyKingBB)

        @inline(__always)
        func emit(_ m: UInt32) {
            if idx < buffer.count {
                buffer[idx] = m
            } else {
                buffer.append(m)
            }
            idx += 1
        }

        // Pawns
        var pawns = bb(for: base)
        let promoRank = isWhite ? 0 : 7
        let startRank = isWhite ? 6 : 1
        let dir = isWhite ? -8 : 8
        let atkSide = isWhite ? 0 : 1
        while pawns != 0 {
            let from = pawns.trailingZeroBitCount
            pawns &= pawns &- 1
            let r = from >> 3

            // Captures
            var caps = BitboardTables.pawnAttacks[atkSide][from] & them
            while caps != 0 {
                let to = caps.trailingZeroBitCount
                caps &= caps &- 1
                if (to >> 3) == promoRank {
                    emit(PackedMove.make(from: from, to: to, promo: 4, isCapture: true))
                    emit(PackedMove.make(from: from, to: to, promo: 1, isCapture: true))
                    emit(PackedMove.make(from: from, to: to, promo: 3, isCapture: true))
                    emit(PackedMove.make(from: from, to: to, promo: 2, isCapture: true))
                } else {
                    emit(PackedMove.make(from: from, to: to, isCapture: true))
                }
            }

            // En passant
            if epSquare >= 0 {
                let ep = Int(epSquare)
                if (BitboardTables.pawnAttacks[atkSide][from] & (1 &<< ep)) != 0 {
                    emit(PackedMove.make(from: from, to: ep, isEnPassant: true, isCapture: true))
                }
            }

            // Quiet pushes (plus promotions in capturesOnly for queen promotion!)
            let one = from + dir
            if (empty & (1 &<< one)) != 0 {
                if (one >> 3) == promoRank {
                    emit(PackedMove.make(from: from, to: one, promo: 4))
                    if !capturesOnly {
                        emit(PackedMove.make(from: from, to: one, promo: 1))
                        emit(PackedMove.make(from: from, to: one, promo: 3))
                        emit(PackedMove.make(from: from, to: one, promo: 2))
                    }
                } else if !capturesOnly {
                    emit(PackedMove.make(from: from, to: one))
                    if r == startRank {
                        let two = one + dir
                        if (empty & (1 &<< two)) != 0 {
                            emit(PackedMove.make(from: from, to: two, isDoublePush: true))
                        }
                    }
                }
            }
        }

        // Knights
        var knights = bb(for: base + 1)
        while knights != 0 {
            let from = knights.trailingZeroBitCount
            knights &= knights &- 1
            var attacks = BitboardTables.knightAttacks[from] & targetMask
            while attacks != 0 {
                let to = attacks.trailingZeroBitCount
                attacks &= attacks &- 1
                let cap = (them & (1 &<< to)) != 0
                emit(PackedMove.make(from: from, to: to, isCapture: cap))
            }
        }

        // Bishops
        var bishops = bb(for: base + 2)
        while bishops != 0 {
            let from = bishops.trailingZeroBitCount
            bishops &= bishops &- 1
            var attacks = BitboardTables.bishopAttacks(sq: from, occ: allOcc) & targetMask
            while attacks != 0 {
                let to = attacks.trailingZeroBitCount
                attacks &= attacks &- 1
                let cap = (them & (1 &<< to)) != 0
                emit(PackedMove.make(from: from, to: to, isCapture: cap))
            }
        }

        // Rooks
        var rooks = bb(for: base + 3)
        while rooks != 0 {
            let from = rooks.trailingZeroBitCount
            rooks &= rooks &- 1
            var attacks = BitboardTables.rookAttacks(sq: from, occ: allOcc) & targetMask
            while attacks != 0 {
                let to = attacks.trailingZeroBitCount
                attacks &= attacks &- 1
                let cap = (them & (1 &<< to)) != 0
                emit(PackedMove.make(from: from, to: to, isCapture: cap))
            }
        }

        // Queens
        var queens = bb(for: base + 4)
        while queens != 0 {
            let from = queens.trailingZeroBitCount
            queens &= queens &- 1
            var attacks = BitboardTables.queenAttacks(sq: from, occ: allOcc) & targetMask
            while attacks != 0 {
                let to = attacks.trailingZeroBitCount
                attacks &= attacks &- 1
                let cap = (them & (1 &<< to)) != 0
                emit(PackedMove.make(from: from, to: to, isCapture: cap))
            }
        }

        // King
        let kSq = isWhite ? kingSq.0 : kingSq.1
        var kAttacks = BitboardTables.kingAttacks[kSq] & targetMask
        while kAttacks != 0 {
            let to = kAttacks.trailingZeroBitCount
            kAttacks &= kAttacks &- 1
            let cap = (them & (1 &<< to)) != 0
            emit(PackedMove.make(from: kSq, to: to, isCapture: cap))
        }

        // Castling
        if !capturesOnly {
            let enemy = turn.opposite
            if isWhite && kSq == 60 {
                if (castling & 1) != 0,
                   mailbox[63] == 3,
                   (allOcc & ((1 &<< 61) | (1 &<< 62))) == 0,
                   !isSquareAttacked(60, by: enemy),
                   !isSquareAttacked(61, by: enemy),
                   !isSquareAttacked(62, by: enemy) {
                    emit(PackedMove.make(from: 60, to: 62, isCastle: true))
                }
                if (castling & 2) != 0,
                   mailbox[56] == 3,
                   (allOcc & ((1 &<< 57) | (1 &<< 58) | (1 &<< 59))) == 0,
                   !isSquareAttacked(60, by: enemy),
                   !isSquareAttacked(59, by: enemy),
                   !isSquareAttacked(58, by: enemy) {
                    emit(PackedMove.make(from: 60, to: 58, isCastle: true))
                }
            } else if !isWhite && kSq == 4 {
                if (castling & 4) != 0,
                   mailbox[7] == 9,
                   (allOcc & ((1 &<< 5) | (1 &<< 6))) == 0,
                   !isSquareAttacked(4, by: enemy),
                   !isSquareAttacked(5, by: enemy),
                   !isSquareAttacked(6, by: enemy) {
                    emit(PackedMove.make(from: 4, to: 6, isCastle: true))
                }
                if (castling & 8) != 0,
                   mailbox[0] == 9,
                   (allOcc & ((1 &<< 1) | (1 &<< 2) | (1 &<< 3))) == 0,
                   !isSquareAttacked(4, by: enemy),
                   !isSquareAttacked(3, by: enemy),
                   !isSquareAttacked(2, by: enemy) {
                    emit(PackedMove.make(from: 4, to: 2, isCastle: true))
                }
            }
        }

        return idx
    }

    public mutating func legalMoves() -> [UInt32] {
        var buf = [UInt32](repeating: 0, count: 256)
        let end = generatePseudoMoves(into: &buf, startOffset: 0, capturesOnly: false)
        var result: [UInt32] = []
        result.reserveCapacity(end)
        let us = turn
        for i in 0..<end {
            let m = buf[i]
            let undo = makeMove(m)
            if !isInCheck(us) {
                result.append(m)
            }
            unmakeMove(m, undo)
        }
        return result
    }

    public mutating func pack(_ move: Move) -> UInt32? {
        let from = move.from.r * 8 + move.from.c
        let to = move.to.r * 8 + move.to.c
        let promo = PackedMove.promoCode(move.promotion)
        for m in legalMoves() {
            if PackedMove.from(m) == from && PackedMove.to(m) == to && PackedMove.promo(m) == promo {
                return m
            }
        }
        return nil
    }

    public mutating func perft(depth: Int) -> UInt64 {
        var buf = [UInt32](repeating: 0, count: max(1, depth) * 256)
        return perftRecursive(depth: depth, buffer: &buf, offset: 0)
    }

    private mutating func perftRecursive(depth: Int, buffer: inout [UInt32], offset: Int) -> UInt64 {
        if depth == 0 { return 1 }
        let end = generatePseudoMoves(into: &buffer, startOffset: offset, capturesOnly: false)
        var nodes: UInt64 = 0
        let us = turn
        for i in offset..<end {
            let m = buffer[i]
            let undo = makeMove(m)
            if !isInCheck(us) {
                if depth == 1 {
                    nodes += 1
                } else {
                    nodes += perftRecursive(depth: depth - 1, buffer: &buffer, offset: end)
                }
            }
            unmakeMove(m, undo)
        }
        return nodes
    }
}
