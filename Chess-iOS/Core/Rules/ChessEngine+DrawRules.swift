import Foundation

extension ChessEngine {
    static func outcome(for state: ChessState, positionCounts: [String: Int]) -> GameOutcome {
        let legal = legalMoves(in: state)
        if legal.isEmpty {
            if isInCheck(side: state.turn, in: state) {
                return .checkmate(winner: state.turn.opposite)
            } else {
                return .stalemate
            }
        }

        let key = repetitionKey(for: state)
        if (positionCounts[key] ?? 0) >= 3 {
            return .threefoldRepetition
        }

        if state.halfmoveClock >= 100 {
            return .fiftyMoveRule
        }

        if isInsufficientMaterial(in: state) {
            return .insufficientMaterial
        }

        return .ongoing
    }

    static func isInsufficientMaterial(in state: ChessState) -> Bool {
        var whiteMinors: [(PieceKind, Bool)] = []
        var blackMinors: [(PieceKind, Bool)] = []

        for r in 0..<8 {
            for c in 0..<8 {
                guard let piece = state.grid[r][c], piece.kind != .king else { continue }
                switch piece.kind {
                case .queen, .rook, .pawn:
                    return false
                case .bishop, .knight:
                    let isLight = (r + c).isMultiple(of: 2)
                    if piece.side == .white {
                        whiteMinors.append((piece.kind, isLight))
                    } else {
                        blackMinors.append((piece.kind, isLight))
                    }
                case .king:
                    break
                }
            }
        }

        let totalMinors = whiteMinors.count + blackMinors.count
        if totalMinors <= 1 {
            // K vs K, K+B vs K, K+N vs K
            return true
        }

        // K+B vs K+B with bishops on the same square color
        if whiteMinors.count == 1 && blackMinors.count == 1,
           whiteMinors[0].0 == .bishop && blackMinors[0].0 == .bishop,
           whiteMinors[0].1 == blackMinors[0].1 {
            return true
        }

        return false
    }
}
