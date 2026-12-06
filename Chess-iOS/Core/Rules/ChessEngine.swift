import Foundation

struct CastlingRights: OptionSet, Codable, Hashable, Sendable {
    let rawValue: Int

    static let whiteKingSide = CastlingRights(rawValue: 1 << 0)
    static let whiteQueenSide = CastlingRights(rawValue: 1 << 1)
    static let blackKingSide = CastlingRights(rawValue: 1 << 2)
    static let blackQueenSide = CastlingRights(rawValue: 1 << 3)

    static let all: CastlingRights = [.whiteKingSide, .whiteQueenSide, .blackKingSide, .blackQueenSide]

    var fenString: String {
        var result = ""
        if contains(.whiteKingSide) { result.append("K") }
        if contains(.whiteQueenSide) { result.append("Q") }
        if contains(.blackKingSide) { result.append("k") }
        if contains(.blackQueenSide) { result.append("q") }
        return result.isEmpty ? "-" : result
    }

    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    init?(fenString: String) {
        if fenString == "-" {
            self.rawValue = 0
            return
        }
        var rights: CastlingRights = []
        for ch in fenString {
            switch ch {
            case "K": rights.insert(.whiteKingSide)
            case "Q": rights.insert(.whiteQueenSide)
            case "k": rights.insert(.blackKingSide)
            case "q": rights.insert(.blackQueenSide)
            default: return nil
            }
        }
        self = rights
    }
}

enum GameOutcome: Equatable, Codable, Sendable {
    case ongoing
    case checkmate(winner: Side)
    case stalemate
    case threefoldRepetition
    case fiftyMoveRule
    case insufficientMaterial
    case resignation(winner: Side)
    case timeout(winner: Side)

    var isGameOver: Bool {
        self != .ongoing
    }

    var winner: Side? {
        switch self {
        case .checkmate(let w), .resignation(let w), .timeout(let w):
            return w
        case .ongoing, .stalemate, .threefoldRepetition, .fiftyMoveRule, .insufficientMaterial:
            return nil
        }
    }

    var reasonText: String {
        switch self {
        case .ongoing: ""
        case .checkmate: "Chiếu hết"
        case .stalemate: "Hết nước đi"
        case .threefoldRepetition: "Lặp lại thế cờ 3 lần"
        case .fiftyMoveRule: "Luật 50 nước"
        case .insufficientMaterial: "Không đủ lực lượng"
        case .resignation: "Xin thua"
        case .timeout: "Hết giờ"
        }
    }
}

struct ChessState: Equatable, Codable, Sendable {
    var grid: [[Piece?]]
    var turn: Side
    var castling: CastlingRights
    var enPassantTarget: Square?
    var halfmoveClock: Int
    var fullmoveNumber: Int

    init(
        grid: [[Piece?]] = Array(repeating: Array(repeating: nil, count: 8), count: 8),
        turn: Side = .white,
        castling: CastlingRights = .all,
        enPassantTarget: Square? = nil,
        halfmoveClock: Int = 0,
        fullmoveNumber: Int = 1
    ) {
        self.grid = grid
        self.turn = turn
        self.castling = castling
        self.enPassantTarget = enPassantTarget
        self.halfmoveClock = halfmoveClock
        self.fullmoveNumber = fullmoveNumber
    }

    subscript(r: Int, c: Int) -> Piece? {
        get {
            guard (0..<8).contains(r), (0..<8).contains(c) else { return nil }
            return grid[r][c]
        }
        set {
            guard (0..<8).contains(r), (0..<8).contains(c) else { return }
            grid[r][c] = newValue
        }
    }

    subscript(sq: Square) -> Piece? {
        get { self[sq.r, sq.c] }
        set { self[sq.r, sq.c] = newValue }
    }

    static let initial: ChessState = {
        var grid = Array(repeating: [Piece?](repeating: nil, count: 8), count: 8)
        let backRank: [PieceKind] = [.rook, .knight, .bishop, .queen, .king, .bishop, .knight, .rook]
        for c in 0..<8 {
            grid[0][c] = Piece(side: .black, kind: backRank[c])
            grid[1][c] = Piece(side: .black, kind: .pawn)
            grid[6][c] = Piece(side: .white, kind: .pawn)
            grid[7][c] = Piece(side: .white, kind: backRank[c])
        }
        return ChessState(
            grid: grid,
            turn: .white,
            castling: .all,
            enPassantTarget: nil,
            halfmoveClock: 0,
            fullmoveNumber: 1
        )
    }()
}

enum ChessEngine {
    static func kingSquare(for side: Side, in state: ChessState) -> Square? {
        for r in 0..<8 {
            for c in 0..<8 {
                if let piece = state.grid[r][c], piece.side == side, piece.kind == .king {
                    return Square(r: r, c: c)
                }
            }
        }
        return nil
    }

    static func isInCheck(side: Side, in state: ChessState) -> Bool {
        guard let kingSq = kingSquare(for: side, in: state) else { return false }
        return isSquareAttacked(kingSq, by: side.opposite, in: state)
    }

    static func isSquareAttacked(_ target: Square, by attacker: Side, in state: ChessState) -> Bool {
        // Pawn attacks: attacker pawn moves `attacker.forwardDelta`, so it attacks from `target.r - attacker.forwardDelta`
        let pawnSourceR = target.r - attacker.forwardDelta
        if (0..<8).contains(pawnSourceR) {
            for dc in [-1, 1] {
                let sc = target.c + dc
                if (0..<8).contains(sc),
                   let p = state.grid[pawnSourceR][sc],
                   p.side == attacker, p.kind == .pawn {
                    return true
                }
            }
        }

        // Knight attacks
        let knightDeltas = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
        for (dr, dc) in knightDeltas {
            let nr = target.r + dr
            let nc = target.c + dc
            if (0..<8).contains(nr), (0..<8).contains(nc),
               let p = state.grid[nr][nc],
               p.side == attacker, p.kind == .knight {
                return true
            }
        }

        // King attacks
        for dr in -1...1 {
            for dc in -1...1 where dr != 0 || dc != 0 {
                let nr = target.r + dr
                let nc = target.c + dc
                if (0..<8).contains(nr), (0..<8).contains(nc),
                   let p = state.grid[nr][nc],
                   p.side == attacker, p.kind == .king {
                    return true
                }
            }
        }

        // Orthogonal rays (Rook / Queen)
        let orthoDirs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        for (dr, dc) in orthoDirs {
            var nr = target.r + dr
            var nc = target.c + dc
            while (0..<8).contains(nr), (0..<8).contains(nc) {
                if let p = state.grid[nr][nc] {
                    if p.side == attacker && (p.kind == .rook || p.kind == .queen) {
                        return true
                    }
                    break
                }
                nr += dr
                nc += dc
            }
        }

        // Diagonal rays (Bishop / Queen)
        let diagDirs = [(-1, -1), (-1, 1), (1, -1), (1, 1)]
        for (dr, dc) in diagDirs {
            var nr = target.r + dr
            var nc = target.c + dc
            while (0..<8).contains(nr), (0..<8).contains(nc) {
                if let p = state.grid[nr][nc] {
                    if p.side == attacker && (p.kind == .bishop || p.kind == .queen) {
                        return true
                    }
                    break
                }
                nr += dr
                nc += dc
            }
        }

        return false
    }
}
