import Foundation

extension ChessSearch {
    func alphaBeta(board: FastBoard, depth: Int, alpha: Int, beta: Int, ply: Int) -> Int {
        checkTime()
        if isTimeUp { return 0 }

        if board.halfmoveClock >= 100 { return 0 }

        var alpha = alpha
        let originalAlpha = alpha

        if let entry = tt[board.hash], entry.depth >= depth {
            switch entry.flag {
            case .exact:
                return entry.score
            case .lowerBound:
                if entry.score > alpha { alpha = entry.score }
            case .upperBound:
                if entry.score < beta {
                    if entry.score <= alpha { return entry.score }
                }
            }
            if alpha >= beta { return entry.score }
        }

        let inCheck = Self.isInCheck(board.turn, in: board)
        let effectiveDepth = inCheck && ply < Self.maxPly - 4 ? depth + 1 : depth

        if effectiveDepth <= 0 {
            return quiescence(board: board, alpha: alpha, beta: beta, ply: ply)
        }

        var moves = Self.generatePseudoMoves(in: board, capturesOnly: false)
        let ttMove = tt[board.hash]?.bestMove
        orderMoves(&moves, board: board, ttMove: ttMove, ply: ply)

        var legalCount = 0
        var bestScore = -Self.mateScore * 2
        var bestMove: FastMove?

        for move in moves {
            var next = board
            next.makeMove(move)
            if Self.isInCheck(board.turn, in: next) { continue }
            legalCount += 1

            let score = -alphaBeta(board: next, depth: effectiveDepth - 1, alpha: -beta, beta: -alpha, ply: ply + 1)
            if isTimeUp { return 0 }

            if score > bestScore {
                bestScore = score
                bestMove = move
            }
            if score > alpha {
                alpha = score
                if alpha >= beta {
                    if board.cells[move.to] == 0 && !move.isEnPassant && ply < Self.maxPly {
                        if killerMoves[ply][0] != move {
                            killerMoves[ply][1] = killerMoves[ply][0]
                            killerMoves[ply][0] = move
                        }
                        let pIdx = FastBoard.pieceIndex(board.cells[move.from])
                        historyTable[pIdx][move.to] += effectiveDepth * effectiveDepth
                    }
                    break
                }
            }
        }

        if legalCount == 0 {
            return inCheck ? (-Self.mateScore + ply) : 0
        }

        let flag: TTFlag
        if bestScore <= originalAlpha {
            flag = .upperBound
        } else if bestScore >= beta {
            flag = .lowerBound
        } else {
            flag = .exact
        }
        tt[board.hash] = TTEntry(hash: board.hash, depth: effectiveDepth, score: bestScore, flag: flag, bestMove: bestMove)
        return bestScore
    }

    private func quiescence(board: FastBoard, alpha: Int, beta: Int, ply: Int) -> Int {
        checkTime()
        if isTimeUp { return 0 }

        let standPat = Self.evaluate(board)
        if standPat >= beta { return beta }
        var alpha = max(alpha, standPat)

        if ply >= Self.maxPly - 1 { return alpha }

        var captures = Self.generatePseudoMoves(in: board, capturesOnly: true)
        orderMoves(&captures, board: board, ttMove: nil, ply: ply)

        for move in captures {
            var next = board
            next.makeMove(move)
            if Self.isInCheck(board.turn, in: next) { continue }

            let score = -quiescence(board: next, alpha: -beta, beta: -alpha, ply: ply + 1)
            if isTimeUp { return 0 }

            if score >= beta { return beta }
            if score > alpha { alpha = score }
        }
        return alpha
    }

    func orderMoves(_ moves: inout [FastMove], board: FastBoard, ttMove: FastMove?, ply: Int) {
        moves.sort { a, b in
            moveScore(a, board: board, ttMove: ttMove, ply: ply) > moveScore(b, board: board, ttMove: ttMove, ply: ply)
        }
    }

    private func moveScore(_ move: FastMove, board: FastBoard, ttMove: FastMove?, ply: Int) -> Int {
        if move == ttMove { return 10_000_000 }
        let captured = board.cells[move.to]
        if captured != 0 || move.isEnPassant {
            let victimVal = move.isEnPassant ? 100 : Self.mvvValue(abs(captured))
            let attackerVal = Self.mvvValue(abs(board.cells[move.from]))
            return 1_000_000 + victimVal * 10 - attackerVal
        }
        if move.promotion != 0 {
            return 900_000 + move.promotion * 100
        }
        if ply < Self.maxPly {
            if killerMoves[ply][0] == move { return 800_000 }
            if killerMoves[ply][1] == move { return 700_000 }
        }
        let p = board.cells[move.from]
        if p != 0 {
            return historyTable[FastBoard.pieceIndex(p)][move.to]
        }
        return 0
    }

    private static func mvvValue(_ kind: Int) -> Int {
        switch kind {
        case 1: 100
        case 2: 320
        case 3: 330
        case 4: 500
        case 5: 900
        case 6: 20000
        default: 0
        }
    }
}
