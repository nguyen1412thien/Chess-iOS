import Foundation

extension ChessSearch {
    private static let pieceValues = [0, 100, 320, 330, 500, 900, 20000]

    // Piece-Square Tables (White perspective, r=0 is rank 8, r=7 is rank 1)
    private static let pawnPST: [Int] = [
         0,  0,  0,  0,  0,  0,  0,  0,
        50, 50, 50, 50, 50, 50, 50, 50,
        10, 10, 20, 30, 30, 20, 10, 10,
         5,  5, 10, 27, 27, 10,  5,  5,
         0,  0,  0, 24, 24,  0,  0,  0,
         5, -5,-10,  0,  0,-10, -5,  5,
         5, 10, 10,-22,-22, 10, 10,  5,
         0,  0,  0,  0,  0,  0,  0,  0
    ]

    private static let knightPST: [Int] = [
        -50,-40,-30,-30,-30,-30,-40,-50,
        -40,-20,  0,  0,  0,  0,-20,-40,
        -30,  0, 10, 15, 15, 10,  0,-30,
        -30,  5, 15, 20, 20, 15,  5,-30,
        -30,  0, 15, 20, 20, 15,  0,-30,
        -30,  5, 10, 15, 15, 10,  5,-30,
        -40,-20,  0,  5,  5,  0,-20,-40,
        -50,-40,-30,-30,-30,-30,-40,-50
    ]

    private static let bishopPST: [Int] = [
        -20,-10,-10,-10,-10,-10,-10,-20,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -10,  0,  5, 10, 10,  5,  0,-10,
        -10,  5,  5, 10, 10,  5,  5,-10,
        -10,  0, 10, 10, 10, 10,  0,-10,
        -10, 10, 10, 10, 10, 10, 10,-10,
        -10,  5,  0,  0,  0,  0,  5,-10,
        -20,-10,-10,-10,-10,-10,-10,-20
    ]

    private static let rookPST: [Int] = [
         0,  0,  0,  0,  0,  0,  0,  0,
         5, 10, 10, 10, 10, 10, 10,  5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
         0,  0,  0,  5,  5,  0,  0,  0
    ]

    private static let queenPST: [Int] = [
        -20,-10,-10, -5, -5,-10,-10,-20,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -10,  0,  5,  5,  5,  5,  0,-10,
         -5,  0,  5,  5,  5,  5,  0, -5,
          0,  0,  5,  5,  5,  5,  0, -5,
        -10,  5,  5,  5,  5,  5,  0,-10,
        -10,  0,  5,  0,  0,  0,  0,-10,
        -20,-10,-10, -5, -5,-10,-10,-20
    ]

    private static let kingMidPST: [Int] = [
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -20,-30,-30,-40,-40,-30,-30,-20,
        -10,-20,-20,-20,-20,-20,-20,-10,
         20, 20,  0,  0,  0,  0, 20, 20,
         20, 30, 10,  0,  0, 10, 30, 20
    ]

    private static let kingEndPST: [Int] = [
        -50,-40,-30,-20,-20,-30,-40,-50,
        -30,-20,-10,  0,  0,-10,-20,-30,
        -30,-10, 20, 30, 30, 20,-10,-30,
        -30,-10, 30, 40, 40, 30,-10,-30,
        -30,-10, 30, 40, 40, 30,-10,-30,
        -30,-10, 20, 30, 30, 20,-10,-30,
        -30,-30,  0,  0,  0,  0,-30,-30,
        -50,-30,-30,-30,-30,-30,-30,-50
    ]

    /// Returns static score from the perspective of `board.turn` (in centipawns).
    static func evaluate(_ board: FastBoard) -> Int {
        var score = 0
        var whiteBishops = 0
        var blackBishops = 0
        var nonPawnMaterial = 0
        var whitePawnsPerFile = [0, 0, 0, 0, 0, 0, 0, 0]
        var blackPawnsPerFile = [0, 0, 0, 0, 0, 0, 0, 0]

        for sq in 0..<64 {
            let p = board.cells[sq]
            if p == 0 { continue }
            let kind = abs(p)
            if kind != 1 && kind != 6 {
                nonPawnMaterial += pieceValues[kind]
            }
            if p == 3 { whiteBishops += 1 }
            if p == -3 { blackBishops += 1 }
            if p == 1 { whitePawnsPerFile[sq % 8] += 1 }
            if p == -1 { blackPawnsPerFile[sq % 8] += 1 }
        }

        let isEndgame = nonPawnMaterial <= 2600

        for sq in 0..<64 {
            let p = board.cells[sq]
            if p == 0 { continue }
            let isWhite = p > 0
            let kind = abs(p)
            let pstSq = isWhite ? sq : ((7 - sq / 8) * 8 + (sq % 8))

            let base = pieceValues[kind]
            let positional: Int
            switch kind {
            case 1: positional = pawnPST[pstSq]
            case 2: positional = knightPST[pstSq]
            case 3: positional = bishopPST[pstSq]
            case 4: positional = rookPST[pstSq]
            case 5: positional = queenPST[pstSq]
            case 6: positional = isEndgame ? kingEndPST[pstSq] : kingMidPST[pstSq]
            default: positional = 0
            }

            let total = base + positional
            score += isWhite ? total : -total

            // Passed pawn bonus
            if kind == 1 {
                let r = sq / 8
                let c = sq % 8
                if isWhite {
                    if isPassedPawn(r: r, c: c, isWhite: true, in: board) {
                        score += (6 - r) * 10
                    }
                } else {
                    if isPassedPawn(r: r, c: c, isWhite: false, in: board) {
                        score -= (r - 1) * 10
                    }
                }
            }
        }

        // Bishop pair
        if whiteBishops >= 2 { score += 30 }
        if blackBishops >= 2 { score -= 30 }

        // Doubled pawn penalty
        for f in 0..<8 {
            if whitePawnsPerFile[f] > 1 { score -= 12 * (whitePawnsPerFile[f] - 1) }
            if blackPawnsPerFile[f] > 1 { score += 12 * (blackPawnsPerFile[f] - 1) }
        }

        return board.turn == .white ? score : -score
    }

    private static func isPassedPawn(r: Int, c: Int, isWhite: Bool, in board: FastBoard) -> Bool {
        let enemyPawn = isWhite ? -1 : 1
        let startR = isWhite ? 0 : (r + 1)
        let endR = isWhite ? r : 8
        guard startR < endR else { return false }
        let minC = max(0, c - 1)
        let maxC = min(7, c + 1)
        for rr in startR..<endR {
            for cc in minC...maxC {
                if board.cells[rr * 8 + cc] == enemyPawn {
                    return false
                }
            }
        }
        return true
    }
}
