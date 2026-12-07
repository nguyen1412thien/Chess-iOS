import Foundation

public struct CastlingRights: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int

    public static let whiteKingSide = CastlingRights(rawValue: 1 << 0)
    public static let whiteQueenSide = CastlingRights(rawValue: 1 << 1)
    public static let blackKingSide = CastlingRights(rawValue: 1 << 2)
    public static let blackQueenSide = CastlingRights(rawValue: 1 << 3)

    public static let all: CastlingRights = [.whiteKingSide, .whiteQueenSide, .blackKingSide, .blackQueenSide]

    public var fenString: String {
        var result = ""
        if contains(.whiteKingSide) { result.append("K") }
        if contains(.whiteQueenSide) { result.append("Q") }
        if contains(.blackKingSide) { result.append("k") }
        if contains(.blackQueenSide) { result.append("q") }
        return result.isEmpty ? "-" : result
    }

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public init?(fenString: String) {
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

public enum GameOutcome: Equatable, Codable, Sendable {
    case ongoing
    case checkmate(winner: Side)
    case stalemate
    case threefoldRepetition
    case fiftyMoveRule
    case insufficientMaterial
    case resignation(winner: Side)
    case timeout(winner: Side)

    public var isGameOver: Bool {
        self != .ongoing
    }

    public var winner: Side? {
        switch self {
        case .checkmate(let w), .resignation(let w), .timeout(let w):
            return w
        case .ongoing, .stalemate, .threefoldRepetition, .fiftyMoveRule, .insufficientMaterial:
            return nil
        }
    }

    public var reasonText: String {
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

public struct ChessState: Equatable, Codable, Sendable {
    public var grid: [[Piece?]]
    public var turn: Side
    public var castling: CastlingRights
    public var enPassantTarget: Square?
    public var halfmoveClock: Int
    public var fullmoveNumber: Int

    public init(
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

    public subscript(r: Int, c: Int) -> Piece? {
        get {
            guard (0..<8).contains(r), (0..<8).contains(c) else { return nil }
            return grid[r][c]
        }
        set {
            guard (0..<8).contains(r), (0..<8).contains(c) else { return }
            grid[r][c] = newValue
        }
    }

    public subscript(sq: Square) -> Piece? {
        get { self[sq.r, sq.c] }
        set { self[sq.r, sq.c] = newValue }
    }

    public static let initial: ChessState = {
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

public enum ChessEngine {
    public static func kingSquare(for side: Side, in state: ChessState) -> Square? {
        for r in 0..<8 {
            for c in 0..<8 {
                if let piece = state.grid[r][c], piece.side == side, piece.kind == .king {
                    return Square(r: r, c: c)
                }
            }
        }
        return nil
    }

    public static func isInCheck(side: Side, in state: ChessState) -> Bool {
        guard let kingSq = kingSquare(for: side, in: state) else { return false }
        return isSquareAttacked(kingSq, by: side.opposite, in: state)
    }

    public static func isSquareAttacked(_ target: Square, by attacker: Side, in state: ChessState) -> Bool {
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
