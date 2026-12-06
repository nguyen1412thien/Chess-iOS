import Foundation

extension ChessSearch {
    static func isSquareAttacked(_ sq: Int, by attacker: Side, in board: FastBoard) -> Bool {
        let r = sq / 8
        let c = sq % 8
        let sign = attacker == .white ? 1 : -1

        // Pawn
        let pawnDir = attacker == .white ? -1 : 1
        let pr = r - pawnDir
        if (0..<8).contains(pr) {
            if c > 0 && board.cells[pr * 8 + c - 1] == sign * 1 { return true }
            if c < 7 && board.cells[pr * 8 + c + 1] == sign * 1 { return true }
        }

        // Knight
        let kDeltas = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
        for (dr, dc) in kDeltas {
            let nr = r + dr, nc = c + dc
            if (0..<8).contains(nr), (0..<8).contains(nc), board.cells[nr * 8 + nc] == sign * 2 {
                return true
            }
        }

        // King
        for dr in -1...1 {
            for dc in -1...1 where dr != 0 || dc != 0 {
                let nr = r + dr, nc = c + dc
                if (0..<8).contains(nr), (0..<8).contains(nc), board.cells[nr * 8 + nc] == sign * 6 {
                    return true
                }
            }
        }

        // Ortho
        for (dr, dc) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
            var nr = r + dr, nc = c + dc
            while (0..<8).contains(nr), (0..<8).contains(nc) {
                let p = board.cells[nr * 8 + nc]
                if p != 0 {
                    if p == sign * 4 || p == sign * 5 { return true }
                    break
                }
                nr += dr; nc += dc
            }
        }

        // Diag
        for (dr, dc) in [(-1, -1), (-1, 1), (1, -1), (1, 1)] {
            var nr = r + dr, nc = c + dc
            while (0..<8).contains(nr), (0..<8).contains(nc) {
                let p = board.cells[nr * 8 + nc]
                if p != 0 {
                    if p == sign * 3 || p == sign * 5 { return true }
                    break
                }
                nr += dr; nc += dc
            }
        }

        return false
    }

    static func isInCheck(_ side: Side, in board: FastBoard) -> Bool {
        let kSq = board.kingSquare(for: side)
        guard kSq >= 0 else { return false }
        return isSquareAttacked(kSq, by: side.opposite, in: board)
    }

    static func generatePseudoMoves(in board: FastBoard, capturesOnly: Bool = false) -> [FastMove] {
        var moves: [FastMove] = []
        moves.reserveCapacity(capturesOnly ? 16 : 44)
        let side = board.turn
        let isWhite = side == .white

        for sq in 0..<64 {
            let p = board.cells[sq]
            if p == 0 { continue }
            if (p > 0) != isWhite { continue }

            let kind = abs(p)
            let r = sq / 8
            let c = sq % 8

            switch kind {
            case 1: // Pawn
                let dir = isWhite ? -1 : 1
                let startRank = isWhite ? 6 : 1
                let promoRank = isWhite ? 0 : 7
                let oneR = r + dir
                if !capturesOnly && (0..<8).contains(oneR) && board.cells[oneR * 8 + c] == 0 {
                    let to = oneR * 8 + c
                    if oneR == promoRank {
                        for promo in [5, 4, 3, 2] { moves.append(FastMove(from: sq, to: to, promotion: promo)) }
                    } else {
                        moves.append(FastMove(from: sq, to: to))
                        let twoR = r + dir * 2
                        if r == startRank && board.cells[twoR * 8 + c] == 0 {
                            moves.append(FastMove(from: sq, to: twoR * 8 + c))
                        }
                    }
                }
                for dc in [-1, 1] {
                    let nc = c + dc
                    guard (0..<8).contains(oneR), (0..<8).contains(nc) else { continue }
                    let to = oneR * 8 + nc
                    let target = board.cells[to]
                    if target != 0 && (target > 0) != isWhite {
                        if oneR == promoRank {
                            for promo in [5, 4, 3, 2] { moves.append(FastMove(from: sq, to: to, promotion: promo)) }
                        } else {
                            moves.append(FastMove(from: sq, to: to))
                        }
                    } else if to == board.epSquare {
                        moves.append(FastMove(from: sq, to: to, isEnPassant: true))
                    }
                }

            case 2: // Knight
                for (dr, dc) in [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)] {
                    let nr = r + dr, nc = c + dc
                    guard (0..<8).contains(nr), (0..<8).contains(nc) else { continue }
                    let to = nr * 8 + nc
                    let target = board.cells[to]
                    if target == 0 {
                        if !capturesOnly { moves.append(FastMove(from: sq, to: to)) }
                    } else if (target > 0) != isWhite {
                        moves.append(FastMove(from: sq, to: to))
                    }
                }

            case 3, 4, 5: // Sliding
                let dirs: [(Int, Int)]
                if kind == 3 { dirs = [(-1, -1), (-1, 1), (1, -1), (1, 1)] }
                else if kind == 4 { dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)] }
                else { dirs = [(-1, -1), (-1, 1), (1, -1), (1, 1), (-1, 0), (1, 0), (0, -1), (0, 1)] }

                for (dr, dc) in dirs {
                    var nr = r + dr, nc = c + dc
                    while (0..<8).contains(nr), (0..<8).contains(nc) {
                        let to = nr * 8 + nc
                        let target = board.cells[to]
                        if target == 0 {
                            if !capturesOnly { moves.append(FastMove(from: sq, to: to)) }
                        } else {
                            if (target > 0) != isWhite {
                                moves.append(FastMove(from: sq, to: to))
                            }
                            break
                        }
                        nr += dr; nc += dc
                    }
                }

            case 6: // King
                for dr in -1...1 {
                    for dc in -1...1 where dr != 0 || dc != 0 {
                        let nr = r + dr, nc = c + dc
                        guard (0..<8).contains(nr), (0..<8).contains(nc) else { continue }
                        let to = nr * 8 + nc
                        let target = board.cells[to]
                        if target == 0 {
                            if !capturesOnly { moves.append(FastMove(from: sq, to: to)) }
                        } else if (target > 0) != isWhite {
                            moves.append(FastMove(from: sq, to: to))
                        }
                    }
                }
                if !capturesOnly {
                    let homeR = isWhite ? 7 : 0
                    if r == homeR && c == 4 && !isInCheck(side, in: board) {
                        let kRight = isWhite ? CastlingRights.whiteKingSide.rawValue : CastlingRights.blackKingSide.rawValue
                        if (board.castling & kRight) != 0,
                           board.cells[homeR * 8 + 5] == 0,
                           board.cells[homeR * 8 + 6] == 0,
                           board.cells[homeR * 8 + 7] == (isWhite ? 4 : -4),
                           !isSquareAttacked(homeR * 8 + 5, by: side.opposite, in: board),
                           !isSquareAttacked(homeR * 8 + 6, by: side.opposite, in: board) {
                            moves.append(FastMove(from: sq, to: homeR * 8 + 6, isCastle: true))
                        }
                        let qRight = isWhite ? CastlingRights.whiteQueenSide.rawValue : CastlingRights.blackQueenSide.rawValue
                        if (board.castling & qRight) != 0,
                           board.cells[homeR * 8 + 1] == 0,
                           board.cells[homeR * 8 + 2] == 0,
                           board.cells[homeR * 8 + 3] == 0,
                           board.cells[homeR * 8 + 0] == (isWhite ? 4 : -4),
                           !isSquareAttacked(homeR * 8 + 3, by: side.opposite, in: board),
                           !isSquareAttacked(homeR * 8 + 2, by: side.opposite, in: board) {
                            moves.append(FastMove(from: sq, to: homeR * 8 + 2, isCastle: true))
                        }
                    }
                }
            default:
                break
            }
        }
        return moves
    }
}
