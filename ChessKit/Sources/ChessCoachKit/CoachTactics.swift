import Foundation
import ChessCore
import ChessEngine

public enum CoachTactics {
    public static func analyzeFacts(in state: ChessState) -> CoachFacts {
        var pos = Position(state: state)
        let us = pos.turn
        let them = us.opposite
        let inCheck = pos.isInCheck(us)

        var hangingFriendly: [String] = []
        var hangingEnemy: [String] = []
        var passedFriendly: [String] = []
        var passedEnemy: [String] = []

        let usPawns = pos.bb(for: us == .white ? 0 : 6)
        let themPawns = pos.bb(for: them == .white ? 0 : 6)

        for sq in 0..<64 {
            let code = Int(pos.mailbox[sq])
            guard code != Position.emptyPiece else { continue }
            let piece = Position.pieceFromIndex(code)
            let square = Square(r: sq >> 3, c: sq & 7)
            let label = "\(piece.kind.vietnameseName) tại \(square.algebraic)"

            if piece.kind == .pawn {
                let isPassed = isPassedPawn(sq: sq, side: piece.side, enemyPawns: piece.side == us ? themPawns : usPawns)
                if isPassed {
                    if piece.side == us { passedFriendly.append(square.algebraic) }
                    else { passedEnemy.append(square.algebraic) }
                }
            } else if piece.kind != .king {
                if piece.side == us {
                    if isSquareHanging(&pos, sq: sq, defender: us, attacker: them) {
                        hangingFriendly.append(label)
                    }
                } else {
                    if isSquareHanging(&pos, sq: sq, defender: them, attacker: us) {
                        hangingEnemy.append(label)
                    }
                }
            }
        }

        // Check if king is still on e-file with open center
        let kSq = us == .white ? pos.kingSq.0 : pos.kingSq.1
        let kFile = kSq & 7
        let kRank = kSq >> 3
        let onStartSquare = (us == .white && kRank == 7 && kFile == 4) || (us == .black && kRank == 0 && kFile == 4)
        let centerFileMask: UInt64 = 0x1818181818181818 // d and e files
        let centerPawns = (usPawns | themPawns) & centerFileMask
        let uncastledOpen = onStartSquare && centerPawns.nonzeroBitCount <= 1

        return CoachFacts(
            sideToMove: us,
            inCheck: inCheck,
            hangingFriendlyPieces: hangingFriendly,
            hangingEnemyPieces: hangingEnemy,
            passedPawnsFriendly: passedFriendly,
            passedPawnsEnemy: passedEnemy,
            uncastledInOpenCenter: uncastledOpen
        )
    }

    private static func isSquareHanging(_ pos: inout Position, sq: Int, defender: Side, attacker: Side) -> Bool {
        guard pos.isSquareAttacked(sq, by: attacker) else { return false }
        if !pos.isSquareAttacked(sq, by: defender) { return true }
        // Check lowest-value attacker SEE
        let savedTurn = pos.turn
        pos.turn = attacker
        var buf = [UInt32](repeating: 0, count: 256)
        let end = pos.generatePseudoMoves(into: &buf, startOffset: 0, capturesOnly: true)
        var bestSEE = Int.min
        for i in 0..<end {
            let m = buf[i]
            if PackedMove.to(m) == sq {
                let s = ChessSearchEngine.see(pos, move: m)
                if s > bestSEE { bestSEE = s }
            }
        }
        pos.turn = savedTurn
        return bestSEE > 50
    }

    private static func isPassedPawn(sq: Int, side: Side, enemyPawns: UInt64) -> Bool {
        let r = sq >> 3
        let c = sq & 7
        var mask: UInt64 = 0
        if side == .white {
            for rr in 0..<r {
                for cc in max(0, c - 1)...min(7, c + 1) { mask |= 1 &<< (rr * 8 + cc) }
            }
        } else if r < 7 {
            for rr in (r + 1)..<8 {
                for cc in max(0, c - 1)...min(7, c + 1) { mask |= 1 &<< (rr * 8 + cc) }
            }
        }
        return (enemyPawns & mask) == 0
    }

    public static func formatPV(_ moves: [Move], from state: ChessState, maxMoves: Int = 8) -> String {
        var cur = state
        var parts: [String] = []
        for m in moves.prefix(maxMoves) {
            let san = ChessEngine.san(for: m, in: cur)
            parts.append(san)
            guard let next = ChessEngine.apply(m, to: cur) else { break }
            cur = next
        }
        return parts.joined(separator: " ")
    }
}
