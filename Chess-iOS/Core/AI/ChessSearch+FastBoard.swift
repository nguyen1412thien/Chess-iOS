import Foundation

struct FastMove: Equatable, Hashable {
    let from: Int      // 0...63 (r * 8 + c)
    let to: Int        // 0...63
    let promotion: Int // 0 = none, 2 = N, 3 = B, 4 = R, 5 = Q
    let isCastle: Bool
    let isEnPassant: Bool

    init(from: Int, to: Int, promotion: Int = 0, isCastle: Bool = false, isEnPassant: Bool = false) {
        self.from = from
        self.to = to
        self.promotion = promotion
        self.isCastle = isCastle
        self.isEnPassant = isEnPassant
    }

    var toMove: Move {
        let promoKind: PieceKind?
        switch promotion {
        case 2: promoKind = .knight
        case 3: promoKind = .bishop
        case 4: promoKind = .rook
        case 5: promoKind = .queen
        default: promoKind = nil
        }
        return Move(
            from: Square(r: from / 8, c: from % 8),
            to: Square(r: to / 8, c: to % 8),
            promotion: promoKind
        )
    }
}

/// Piece encoding: 0 = empty, +1..+6 = White (P,N,B,R,Q,K), -1..-6 = Black (P,N,B,R,Q,K)
struct FastBoard {
    var cells: [Int]
    var turn: Side
    var castling: Int // bitmask matching CastlingRights.rawValue
    var epSquare: Int // -1 if none, else 0...63
    var halfmoveClock: Int
    var hash: UInt64

    init(state: ChessState) {
        var arr = [Int](repeating: 0, count: 64)
        for r in 0..<8 {
            for c in 0..<8 {
                if let p = state.grid[r][c] {
                    arr[r * 8 + c] = FastBoard.encode(p)
                }
            }
        }
        self.cells = arr
        self.turn = state.turn
        self.castling = state.castling.rawValue
        self.epSquare = state.enPassantTarget.map { $0.r * 8 + $0.c } ?? -1
        self.halfmoveClock = state.halfmoveClock
        self.hash = 0
        self.hash = computeHash()
    }

    static func encode(_ piece: Piece) -> Int {
        let base: Int
        switch piece.kind {
        case .pawn: base = 1
        case .knight: base = 2
        case .bishop: base = 3
        case .rook: base = 4
        case .queen: base = 5
        case .king: base = 6
        }
        return piece.side == .white ? base : -base
    }

    static func pieceIndex(_ code: Int) -> Int {
        // Maps -6...-1, 1...6 to 0...11 for Zobrist/History
        code > 0 ? (code - 1) : (5 - code)
    }

    mutating func makeMove(_ move: FastMove) {
        let piece = cells[move.from]
        let captured = cells[move.to]

        cells[move.from] = 0
        if move.promotion != 0 {
            cells[move.to] = piece > 0 ? move.promotion : -move.promotion
        } else {
            cells[move.to] = piece
        }

        if move.isEnPassant {
            let capSq = (move.from / 8) * 8 + (move.to % 8)
            cells[capSq] = 0
        }

        if move.isCastle {
            let rank = move.from / 8
            if move.to % 8 == 6 {
                cells[rank * 8 + 5] = cells[rank * 8 + 7]
                cells[rank * 8 + 7] = 0
            } else if move.to % 8 == 2 {
                cells[rank * 8 + 3] = cells[rank * 8 + 0]
                cells[rank * 8 + 0] = 0
            }
        }

        // Update en passant square
        if abs(piece) == 1 && abs(move.to - move.from) == 16 {
            epSquare = (move.from + move.to) / 2
        } else {
            epSquare = -1
        }

        // Update castling rights
        if abs(piece) == 6 {
            castling &= (piece > 0) ? ~0b0011 : ~0b1100
        }
        if abs(piece) == 4 {
            clearCastlingForRookSquare(move.from)
        }
        if abs(captured) == 4 {
            clearCastlingForRookSquare(move.to)
        }

        if abs(piece) == 1 || captured != 0 || move.isEnPassant {
            halfmoveClock = 0
        } else {
            halfmoveClock += 1
        }

        turn = turn.opposite
        hash = computeHash()
    }

    private mutating func clearCastlingForRookSquare(_ sq: Int) {
        switch sq {
        case 63: castling &= ~CastlingRights.whiteKingSide.rawValue
        case 56: castling &= ~CastlingRights.whiteQueenSide.rawValue
        case 7: castling &= ~CastlingRights.blackKingSide.rawValue
        case 0: castling &= ~CastlingRights.blackQueenSide.rawValue
        default: break
        }
    }

    func kingSquare(for side: Side) -> Int {
        let target = side == .white ? 6 : -6
        for i in 0..<64 where cells[i] == target {
            return i
        }
        return -1
    }

    // MARK: - Zobrist
    private static let zobristPieces: [[UInt64]] = {
        var rng = SplitMix64(seed: 0x9E3779B97F4A7C15)
        return (0..<12).map { _ in (0..<64).map { _ in rng.next() } }
    }()
    private static let zobristSide: UInt64 = 0xD6E8FEB86659FD93
    private static let zobristCastle: [UInt64] = {
        var rng = SplitMix64(seed: 0xA0761D6478BD642F)
        return (0..<16).map { _ in rng.next() }
    }()
    private static let zobristEP: [UInt64] = {
        var rng = SplitMix64(seed: 0xE7037ED1A0B428DB)
        return (0..<8).map { _ in rng.next() }
    }()

    func computeHash() -> UInt64 {
        var h: UInt64 = 0
        for sq in 0..<64 {
            let p = cells[sq]
            if p != 0 {
                h ^= Self.zobristPieces[Self.pieceIndex(p)][sq]
            }
        }
        if turn == .black { h ^= Self.zobristSide }
        h ^= Self.zobristCastle[castling & 0xF]
        if epSquare >= 0 { h ^= Self.zobristEP[epSquare % 8] }
        return h
    }
}

private struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { self.state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
