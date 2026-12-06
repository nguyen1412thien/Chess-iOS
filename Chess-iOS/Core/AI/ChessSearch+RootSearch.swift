import Foundation

extension ChessSearch {
    func findBestMove(in state: ChessState) -> Move? {
        let board = FastBoard(state: state)
        var pseudo = Self.generatePseudoMoves(in: board, capturesOnly: false)
        var legalMoves: [FastMove] = []
        legalMoves.reserveCapacity(pseudo.count)
        for m in pseudo {
            var next = board
            next.makeMove(m)
            if !Self.isInCheck(board.turn, in: next) {
                legalMoves.append(m)
            }
        }
        guard !legalMoves.isEmpty else { return nil }
        if legalMoves.count == 1 { return legalMoves[0].toMove }

        startTime = CFAbsoluteTimeGetCurrent()
        timeLimit = level.timeBudgetSeconds
        isTimeUp = false
        nodesSearched = 0

        var bestMove = legalMoves[0]
        var scoredMoves: [(FastMove, Int)] = []

        for depth in 1...level.maxDepth {
            var currentBest = bestMove
            var currentBestScore = -Self.mateScore * 2
            var alpha = -Self.mateScore * 2
            let beta = Self.mateScore * 2
            var iterationScores: [(FastMove, Int)] = []

            orderMoves(&pseudo, board: board, ttMove: bestMove, ply: 0)

            for m in legalMoves {
                var next = board
                next.makeMove(m)
                let score = -alphaBeta(board: next, depth: depth - 1, alpha: -beta, beta: -alpha, ply: 1)
                if isTimeUp { break }
                iterationScores.append((m, score))
                if score > currentBestScore {
                    currentBestScore = score
                    currentBest = m
                }
                if score > alpha {
                    alpha = score
                }
            }

            if isTimeUp { break }
            bestMove = currentBest
            scoredMoves = iterationScores

            // Re-order legalMoves by score for next depth
            legalMoves = iterationScores.sorted { $0.1 > $1.1 }.map(\.0)
            if currentBestScore >= Self.mateScore - 20 { break }
        }

        let noise = level.blunderNoiseCentipawns
        if noise > 0 && scoredMoves.count > 1 {
            let sorted = scoredMoves.sorted { $0.1 > $1.1 }
            let topScore = sorted[0].1
            let candidates = sorted.filter { topScore - $0.1 <= noise }
            if let picked = candidates.randomElement() {
                return picked.0.toMove
            }
        }

        return bestMove.toMove
    }
}
