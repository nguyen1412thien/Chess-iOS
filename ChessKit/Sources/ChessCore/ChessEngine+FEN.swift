import Foundation

extension ChessEngine {
    public static let initialFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

    public static func repetitionKey(for state: ChessState) -> String {
        let placement = fenPlacement(for: state)
        let ep = state.enPassantTarget?.algebraic ?? "-"
        return "\(placement) \(state.turn.fenChar) \(state.castling.fenString) \(ep)"
    }

    public static func toFEN(_ state: ChessState) -> String {
        "\(repetitionKey(for: state)) \(state.halfmoveClock) \(state.fullmoveNumber)"
    }

    public static func fromFEN(_ fen: String) -> ChessState? {
        let parts = fen.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 4 else { return nil }

        let ranks = parts[0].split(separator: "/", omittingEmptySubsequences: false)
        guard ranks.count == 8 else { return nil }

        var grid = Array(repeating: [Piece?](repeating: nil, count: 8), count: 8)
        for (r, rankStr) in ranks.enumerated() {
            var c = 0
            for ch in rankStr {
                if let emptyCount = ch.wholeNumberValue, emptyCount >= 1, emptyCount <= 8 {
                    c += emptyCount
                } else if let piece = Piece(fenChar: ch) {
                    guard c < 8 else { return nil }
                    grid[r][c] = piece
                    c += 1
                } else {
                    return nil
                }
            }
            guard c == 8 else { return nil }
        }

        let turn: Side
        switch parts[1] {
        case "w": turn = .white
        case "b": turn = .black
        default: return nil
        }

        guard let castling = CastlingRights(fenString: String(parts[2])) else { return nil }

        let ep: Square?
        if parts[3] == "-" {
            ep = nil
        } else {
            guard let sq = Square(algebraic: String(parts[3])) else { return nil }
            ep = sq
        }

        let halfmove = parts.count >= 5 ? (Int(parts[4]) ?? 0) : 0
        let fullmove = parts.count >= 6 ? max(1, Int(parts[5]) ?? 1) : 1

        return ChessState(
            grid: grid,
            turn: turn,
            castling: castling,
            enPassantTarget: ep,
            halfmoveClock: halfmove,
            fullmoveNumber: fullmove
        )
    }

    private static func fenPlacement(for state: ChessState) -> String {
        var ranks: [String] = []
        ranks.reserveCapacity(8)
        for r in 0..<8 {
            var rankStr = ""
            var emptyCount = 0
            for c in 0..<8 {
                if let piece = state.grid[r][c] {
                    if emptyCount > 0 {
                        rankStr.append("\(emptyCount)")
                        emptyCount = 0
                    }
                    rankStr.append(piece.fenChar)
                } else {
                    emptyCount += 1
                }
            }
            if emptyCount > 0 {
                rankStr.append("\(emptyCount)")
            }
            ranks.append(rankStr)
        }
        return ranks.joined(separator: "/")
    }
}
