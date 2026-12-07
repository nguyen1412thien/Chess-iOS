import Foundation
import ChessCore

public struct ClassicalEvaluator: Evaluator, Sendable {
    public init() {}

    private static let mgPieceValue: [Int] = [100, 320, 330, 500, 900, 20000]
    private static let egPieceValue: [Int] = [110, 310, 335, 520, 930, 20000]
    private static let phaseWeights: [Int] = [0, 1, 1, 2, 4, 0]

    // PSTs indexed 0..63 from White's perspective (0 = a8, 63 = h1)
    private static let mgPawnPST: [Int] = [
         0,   0,   0,   0,   0,   0,   0,   0,
        50,  50,  50,  50,  50,  50,  50,  50,
        12,  14,  22,  32,  32,  22,  14,  12,
         5,   6,  14,  26,  26,  14,   6,   5,
         0,   0,   6,  22,  22,   6,   0,   0,
         5,  -4,  -8,   2,   2,  -8,  -4,   5,
         5,  10,  10, -22, -22,  10,  10,   5,
         0,   0,   0,   0,   0,   0,   0,   0
    ]

    private static let egPawnPST: [Int] = [
         0,   0,   0,   0,   0,   0,   0,   0,
        75,  75,  75,  75,  75,  75,  75,  75,
        45,  45,  45,  45,  45,  45,  45,  45,
        24,  24,  24,  26,  26,  24,  24,  24,
        10,  10,  10,  12,  12,  10,  10,  10,
         2,   2,   2,   4,   4,   2,   2,   2,
         0,   0,   0,   0,   0,   0,   0,   0,
         0,   0,   0,   0,   0,   0,   0,   0
    ]

    private static let knightPST: [Int] = [
        -50, -40, -30, -30, -30, -30, -40, -50,
        -40, -20,   0,   0,   0,   0, -20, -40,
        -30,   0,  12,  16,  16,  12,   0, -30,
        -30,   6,  16,  22,  22,  16,   6, -30,
        -30,   0,  16,  22,  22,  16,   0, -30,
        -30,   6,  12,  16,  16,  12,   6, -30,
        -40, -20,   0,   6,   6,   0, -20, -40,
        -50, -40, -30, -30, -30, -30, -40, -50
    ]

    private static let bishopPST: [Int] = [
        -20, -10, -10, -10, -10, -10, -10, -20,
        -10,   0,   0,   0,   0,   0,   0, -10,
        -10,   0,   8,  12,  12,   8,   0, -10,
        -10,   6,   6,  12,  12,   6,   6, -10,
        -10,   0,  12,  12,  12,  12,   0, -10,
        -10,  10,  10,  10,  10,  10,  10, -10,
        -10,   6,   0,   0,   0,   0,   6, -10,
        -20, -10, -10, -10, -10, -10, -10, -20
    ]

    private static let rookPST: [Int] = [
         0,   0,   0,   0,   0,   0,   0,   0,
         8,  14,  14,  14,  14,  14,  14,   8,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
         0,   0,   0,   6,   6,   0,   0,   0
    ]

    private static let queenPST: [Int] = [
        -20, -10, -10,  -5,  -5, -10, -10, -20,
        -10,   0,   0,   0,   0,   0,   0, -10,
        -10,   0,   6,   6,   6,   6,   0, -10,
         -5,   0,   6,   6,   6,   6,   0,  -5,
          0,   0,   6,   6,   6,   6,   0,  -5,
        -10,   6,   6,   6,   6,   6,   0, -10,
        -10,   0,   6,   0,   0,   0,   0, -10,
        -20, -10, -10,  -5,  -5, -10, -10, -20
    ]

    private static let mgKingPST: [Int] = [
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -20, -30, -30, -40, -40, -30, -30, -20,
        -10, -20, -20, -20, -20, -20, -20, -10,
         18,  18,   0,   0,   0,   0,  18,  18,
         22,  32,  12,   0,   0,  12,  32,  22
    ]

    private static let egKingPST: [Int] = [
        -50, -35, -25, -20, -20, -25, -35, -50,
        -35, -15,   0,   8,   8,   0, -15, -35,
        -25,   0,  16,  24,  24,  16,   0, -25,
        -20,   8,  24,  34,  34,  24,   8, -20,
        -20,   8,  24,  34,  34,  24,   8, -20,
        -25,   0,  16,  24,  24,  16,   0, -25,
        -35, -15,   0,   8,   8,   0, -15, -35,
        -50, -35, -25, -20, -20, -25, -35, -50
    ]

    private static let passedPawnBonusMG: [Int] = [0, 5, 10, 16, 28, 45, 70, 0]
    private static let passedPawnBonusEG: [Int] = [0, 10, 20, 35, 60, 95, 140, 0]

    private static let fileMasks: [UInt64] = (0..<8).map { c in
        var m: UInt64 = 0
        for r in 0..<8 { m |= 1 &<< (r * 8 + c) }
        return m
    }

    private static let adjacentFileMasks: [UInt64] = (0..<8).map { c in
        var m: UInt64 = 0
        if c > 0 { m |= fileMasks[c - 1] }
        if c < 7 { m |= fileMasks[c + 1] }
        return m
    }

    private static let whitePassedMasks: [UInt64] = (0..<64).map { sq in
        let r = sq >> 3, c = sq & 7
        var m: UInt64 = 0
        for rr in 0..<r {
            for cc in max(0, c - 1)...min(7, c + 1) {
                m |= 1 &<< (rr * 8 + cc)
            }
        }
        return m
    }

    private static let blackPassedMasks: [UInt64] = (0..<64).map { sq in
        let r = sq >> 3, c = sq & 7
        var m: UInt64 = 0
        if r < 7 {
            for rr in (r + 1)..<8 {
                for cc in max(0, c - 1)...min(7, c + 1) {
                    m |= 1 &<< (rr * 8 + cc)
                }
            }
        }
        return m
    }

    public func evaluate(_ pos: Position) -> Int {
        var mgScore = 0
        var egScore = 0
        var gamePhase = 0

        let wpBB = pos.pieces.0
        let bpBB = pos.pieces.6
        let allPawns = wpBB | bpBB
        let usAll = pos.occ.0
        let themAll = pos.occ.1
        let allOcc = pos.allOcc

        // White Pawns
        var bb = wpBB
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            let r = sq >> 3, c = sq & 7
            mgScore += Self.mgPieceValue[0] + Self.mgPawnPST[sq]
            egScore += Self.egPieceValue[0] + Self.egPawnPST[sq]
            if (wpBB & Self.fileMasks[c]).nonzeroBitCount > 1 { mgScore -= 10; egScore -= 12 }
            if (wpBB & Self.adjacentFileMasks[c]) == 0 { mgScore -= 12; egScore -= 14 }
            if (bpBB & Self.whitePassedMasks[sq]) == 0 {
                let adv = 7 - r
                mgScore += Self.passedPawnBonusMG[adv]
                egScore += Self.passedPawnBonusEG[adv]
            }
        }

        // Black Pawns
        bb = bpBB
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            let r = sq >> 3, c = sq & 7
            let pIdx = sq ^ 56
            mgScore -= Self.mgPieceValue[0] + Self.mgPawnPST[pIdx]
            egScore -= Self.egPieceValue[0] + Self.egPawnPST[pIdx]
            if (bpBB & Self.fileMasks[c]).nonzeroBitCount > 1 { mgScore += 10; egScore += 12 }
            if (bpBB & Self.adjacentFileMasks[c]) == 0 { mgScore += 12; egScore += 14 }
            if (wpBB & Self.blackPassedMasks[sq]) == 0 {
                mgScore -= Self.passedPawnBonusMG[r]
                egScore -= Self.passedPawnBonusEG[r]
            }
        }

        // White Knights
        bb = pos.pieces.1
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 1
            let pst = Self.knightPST[sq]
            let mob = (BitboardTables.knightAttacks[sq] & ~usAll).nonzeroBitCount
            mgScore += Self.mgPieceValue[1] + pst + (mob - 4) * 4
            egScore += Self.egPieceValue[1] + pst + (mob - 4) * 3
        }

        // Black Knights
        bb = pos.pieces.7
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 1
            let pst = Self.knightPST[sq ^ 56]
            let mob = (BitboardTables.knightAttacks[sq] & ~themAll).nonzeroBitCount
            mgScore -= Self.mgPieceValue[1] + pst + (mob - 4) * 4
            egScore -= Self.egPieceValue[1] + pst + (mob - 4) * 3
        }

        // White Bishops
        bb = pos.pieces.2
        let whiteBishops = bb.nonzeroBitCount
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 1
            let pst = Self.bishopPST[sq]
            let mob = (BitboardTables.bishopAttacks(sq: sq, occ: allOcc) & ~usAll).nonzeroBitCount
            mgScore += Self.mgPieceValue[2] + pst + (mob - 6) * 5
            egScore += Self.egPieceValue[2] + pst + (mob - 6) * 4
        }

        // Black Bishops
        bb = pos.pieces.8
        let blackBishops = bb.nonzeroBitCount
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 1
            let pst = Self.bishopPST[sq ^ 56]
            let mob = (BitboardTables.bishopAttacks(sq: sq, occ: allOcc) & ~themAll).nonzeroBitCount
            mgScore -= Self.mgPieceValue[2] + pst + (mob - 6) * 5
            egScore -= Self.egPieceValue[2] + pst + (mob - 6) * 4
        }

        if whiteBishops >= 2 { mgScore += 30; egScore += 45 }
        if blackBishops >= 2 { mgScore -= 30; egScore -= 45 }

        // White Rooks
        bb = pos.pieces.3
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 2
            let r = sq >> 3, c = sq & 7
            let pst = Self.rookPST[sq]
            let mob = (BitboardTables.rookAttacks(sq: sq, occ: allOcc) & ~usAll).nonzeroBitCount
            mgScore += Self.mgPieceValue[3] + pst + (mob - 7) * 3
            egScore += Self.egPieceValue[3] + pst + (mob - 7) * 4
            if (allPawns & Self.fileMasks[c]) == 0 {
                mgScore += 22; egScore += 18
            } else if (wpBB & Self.fileMasks[c]) == 0 {
                mgScore += 12; egScore += 10
            }
            if r == 1 { mgScore += 25; egScore += 25 }
        }

        // Black Rooks
        bb = pos.pieces.9
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 2
            let r = sq >> 3, c = sq & 7
            let pst = Self.rookPST[sq ^ 56]
            let mob = (BitboardTables.rookAttacks(sq: sq, occ: allOcc) & ~themAll).nonzeroBitCount
            mgScore -= Self.mgPieceValue[3] + pst + (mob - 7) * 3
            egScore -= Self.egPieceValue[3] + pst + (mob - 7) * 4
            if (allPawns & Self.fileMasks[c]) == 0 {
                mgScore -= 22; egScore -= 18
            } else if (bpBB & Self.fileMasks[c]) == 0 {
                mgScore -= 12; egScore -= 10
            }
            if r == 6 { mgScore -= 25; egScore -= 25 }
        }

        // White Queens
        bb = pos.pieces.4
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 4
            let pst = Self.queenPST[sq]
            let mob = (BitboardTables.queenAttacks(sq: sq, occ: allOcc) & ~usAll).nonzeroBitCount
            mgScore += Self.mgPieceValue[4] + pst + (mob - 10) * 2
            egScore += Self.egPieceValue[4] + pst + (mob - 10) * 2
        }

        // Black Queens
        bb = pos.pieces.10
        while bb != 0 {
            let sq = bb.trailingZeroBitCount; bb &= bb &- 1
            gamePhase += 4
            let pst = Self.queenPST[sq ^ 56]
            let mob = (BitboardTables.queenAttacks(sq: sq, occ: allOcc) & ~themAll).nonzeroBitCount
            mgScore -= Self.mgPieceValue[4] + pst + (mob - 10) * 2
            egScore -= Self.egPieceValue[4] + pst + (mob - 10) * 2
        }

        // Kings & Pawn Shield
        let wk = pos.kingSq.0
        mgScore += Self.mgKingPST[wk]
        egScore += Self.egKingPST[wk]
        let wkR = wk >> 3, wkC = wk & 7
        if wkR >= 6 {
            let shieldRank = wkR - 1
            for cc in max(0, wkC - 1)...min(7, wkC + 1) {
                if (wpBB & (1 &<< (shieldRank * 8 + cc))) != 0 { mgScore += 12 }
            }
        }
        if (wpBB & Self.fileMasks[wkC]) == 0 { mgScore -= 16 }

        let bk = pos.kingSq.1
        mgScore -= Self.mgKingPST[bk ^ 56]
        egScore -= Self.egKingPST[bk ^ 56]
        let bkR = bk >> 3, bkC = bk & 7
        if bkR <= 1 {
            let shieldRank = bkR + 1
            for cc in max(0, bkC - 1)...min(7, bkC + 1) {
                if (bpBB & (1 &<< (shieldRank * 8 + cc))) != 0 { mgScore -= 12 }
            }
        }
        if (bpBB & Self.fileMasks[bkC]) == 0 { mgScore += 16 }

        let phase = min(24, gamePhase)
        var score = (mgScore * phase + egScore * (24 - phase)) / 24
        score += (pos.turn == .white) ? 10 : -10
        return pos.turn == .white ? score : -score
    }
}
