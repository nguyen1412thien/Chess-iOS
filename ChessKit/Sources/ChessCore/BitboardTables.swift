import Foundation

public enum BitboardTables {
    public static let knightAttacks: [UInt64] = {
        var table = [UInt64](repeating: 0, count: 64)
        let deltas = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
        for sq in 0..<64 {
            let r = sq >> 3
            let c = sq & 7
            var bb: UInt64 = 0
            for (dr, dc) in deltas {
                let nr = r + dr, nc = c + dc
                if (0..<8).contains(nr), (0..<8).contains(nc) {
                    bb |= 1 << (nr * 8 + nc)
                }
            }
            table[sq] = bb
        }
        return table
    }()

    public static let kingAttacks: [UInt64] = {
        var table = [UInt64](repeating: 0, count: 64)
        for sq in 0..<64 {
            let r = sq >> 3
            let c = sq & 7
            var bb: UInt64 = 0
            for dr in -1...1 {
                for dc in -1...1 where dr != 0 || dc != 0 {
                    let nr = r + dr, nc = c + dc
                    if (0..<8).contains(nr), (0..<8).contains(nc) {
                        bb |= 1 << (nr * 8 + nc)
                    }
                }
            }
            table[sq] = bb
        }
        return table
    }()

    /// `pawnAttacks[0][sq]` = squares attacked by a White pawn on `sq`.
    /// `pawnAttacks[1][sq]` = squares attacked by a Black pawn on `sq`.
    public static let pawnAttacks: [[UInt64]] = {
        var white = [UInt64](repeating: 0, count: 64)
        var black = [UInt64](repeating: 0, count: 64)
        for sq in 0..<64 {
            let r = sq >> 3
            let c = sq & 7
            if r > 0 {
                if c > 0 { white[sq] |= 1 << ((r - 1) * 8 + (c - 1)) }
                if c < 7 { white[sq] |= 1 << ((r - 1) * 8 + (c + 1)) }
            }
            if r < 7 {
                if c > 0 { black[sq] |= 1 << ((r + 1) * 8 + (c - 1)) }
                if c < 7 { black[sq] |= 1 << ((r + 1) * 8 + (c + 1)) }
            }
        }
        return [white, black]
    }()

    public static let fileMasks: [UInt64] = {
        (0..<64).map { sq in
            let c = sq & 7
            var m: UInt64 = 0
            for r in 0..<8 where r * 8 + c != sq {
                m |= 1 << (r * 8 + c)
            }
            return m
        }
    }()

    public static let diagMasks: [UInt64] = {
        (0..<64).map { sq in
            let r = sq >> 3, c = sq & 7
            var m: UInt64 = 0
            for d in 1..<8 {
                if r + d < 8 && c + d < 8 { m |= 1 << ((r + d) * 8 + (c + d)) }
                if r - d >= 0 && c - d >= 0 { m |= 1 << ((r - d) * 8 + (c - d)) }
            }
            return m
        }
    }()

    public static let antiDiagMasks: [UInt64] = {
        (0..<64).map { sq in
            let r = sq >> 3, c = sq & 7
            var m: UInt64 = 0
            for d in 1..<8 {
                if r + d < 8 && c - d >= 0 { m |= 1 << ((r + d) * 8 + (c - d)) }
                if r - d >= 0 && c + d < 8 { m |= 1 << ((r - d) * 8 + (c + d)) }
            }
            return m
        }
    }()

    /// Kindergarten rank attacks: `rankAttacks[sq * 64 + inner6BitOcc]`
    public static let rankAttacks: [UInt64] = {
        var table = [UInt64](repeating: 0, count: 64 * 64)
        for sq in 0..<64 {
            let r = sq >> 3
            let c = sq & 7
            for occ6 in 0..<64 {
                let rankOcc = UInt8(occ6 << 1)
                var atk: UInt64 = 0
                if c < 7 {
                    for nc in (c + 1)..<8 {
                        atk |= 1 << (r * 8 + nc)
                        if (rankOcc & (1 << nc)) != 0 { break }
                    }
                }
                if c > 0 {
                    for nc in stride(from: c - 1, through: 0, by: -1) {
                        atk |= 1 << (r * 8 + nc)
                        if (rankOcc & (1 << nc)) != 0 { break }
                    }
                }
                table[sq * 64 + occ6] = atk
            }
        }
        return table
    }()

    @inline(__always)
    private static func hyperbolaAttack(sq: Int, occ: UInt64, mask: UInt64) -> UInt64 {
        let s: UInt64 = 1 &<< sq
        let o = occ & mask
        let forward = o ^ (o &- (s &<< 1))
        let revO = o.byteSwapped
        let revS = s.byteSwapped
        let reverse = (revO ^ (revO &- (revS &<< 1))).byteSwapped
        return (forward ^ reverse) & mask
    }

    @inline(__always)
    public static func rookAttacks(sq: Int, occ: UInt64) -> UInt64 {
        let innerOcc = Int((occ &>> ((sq & ~7) + 1)) & 63)
        let rAtk = rankAttacks[sq * 64 + innerOcc]
        let fAtk = hyperbolaAttack(sq: sq, occ: occ, mask: fileMasks[sq])
        return rAtk | fAtk
    }

    @inline(__always)
    public static func bishopAttacks(sq: Int, occ: UInt64) -> UInt64 {
        let dAtk = hyperbolaAttack(sq: sq, occ: occ, mask: diagMasks[sq])
        let aAtk = hyperbolaAttack(sq: sq, occ: occ, mask: antiDiagMasks[sq])
        return dAtk | aAtk
    }

    @inline(__always)
    public static func queenAttacks(sq: Int, occ: UInt64) -> UInt64 {
        rookAttacks(sq: sq, occ: occ) | bishopAttacks(sq: sq, occ: occ)
    }
}

public enum Zobrist {
    public static let pieceKeys: [[UInt64]] = {
        var state: UInt64 = 0x9E3779B97F4A7C15
        func nextRandom() -> UInt64 {
            state ^= state >> 12
            state ^= state << 25
            state ^= state >> 27
            return state &* 0x2545F4914F6CDD1D
        }
        var table = Array(repeating: Array(repeating: UInt64(0), count: 64), count: 12)
        for p in 0..<12 {
            for sq in 0..<64 {
                table[p][sq] = nextRandom()
            }
        }
        return table
    }()

    public static let turnKey: UInt64 = {
        var state: UInt64 = 0xD1B54A32D192ED03
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        return state &* 0x2545F4914F6CDD1D
    }()

    public static let castlingKeys: [UInt64] = {
        var state: UInt64 = 0xA0761D6478BD642F
        func nextRandom() -> UInt64 {
            state ^= state >> 12
            state ^= state << 25
            state ^= state >> 27
            return state &* 0x2545F4914F6CDD1D
        }
        return (0..<16).map { _ in nextRandom() }
    }()

    public static let epFileKeys: [UInt64] = {
        var state: UInt64 = 0xE7037ED1A0B428DB
        func nextRandom() -> UInt64 {
            state ^= state >> 12
            state ^= state << 25
            state ^= state >> 27
            return state &* 0x2545F4914F6CDD1D
        }
        return (0..<8).map { _ in nextRandom() }
    }()
}
