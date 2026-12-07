import Foundation

/// Lockless 4-way set-associative Transposition Table using XOR-key verification
/// so Lazy SMP helper threads never observe torn key/data pairs.
public final class TranspositionTable: @unchecked Sendable {
    public enum Bound: UInt8, Sendable {
        case none = 0
        case exact = 1
        case lower = 2
        case upper = 3
    }

    public struct Entry: Sendable {
        public var key: UInt64
        public var bestMove: UInt32
        public var score: Int32
        public var staticEval: Int16
        public var depth: Int8
        public var bound: UInt8
        public var generation: UInt8

        public static let empty = Entry(
            key: 0,
            bestMove: 0,
            score: 0,
            staticEval: 0,
            depth: -1,
            bound: 0,
            generation: 0
        )
    }

    /// Compact 16-byte slot: `keyXorData = key ^ data`.
    private struct Slot {
        var keyXorData: UInt64
        var data: UInt64
    }

    private static let bucketSize = 4
    private static let scoreBias: Int32 = 131_072 // Fits [-100_000, +100_000] into 18 unsigned bits

    private let slots: UnsafeMutablePointer<Slot>
    private let slotCount: Int
    private let bucketMask: UInt64
    private var generation: UInt8 = 1 // 3-bit generation (1..7)

    public init(megabytes: Int = 16) {
        let slotSize = MemoryLayout<Slot>.stride
        let totalSlots = max(1024, (megabytes * 1024 * 1024) / slotSize)
        var buckets = 1
        while buckets * Self.bucketSize * 2 <= totalSlots {
            buckets <<= 1
        }
        self.bucketMask = UInt64(buckets - 1)
        self.slotCount = buckets * Self.bucketSize
        self.slots = UnsafeMutablePointer<Slot>.allocate(capacity: slotCount)
        self.slots.initialize(repeating: Slot(keyXorData: 0, data: 0), count: slotCount)
    }

    deinit {
        slots.deallocate()
    }

    public func clear() {
        slots.update(repeating: Slot(keyXorData: 0, data: 0), count: slotCount)
        generation = 1
    }

    public func newSearch() {
        generation = (generation + 1) & 7
        if generation == 0 { generation = 1 }
    }

    @inline(__always)
    private static func pack(
        bestMove: UInt32,
        score: Int32,
        staticEval: Int16,
        depth: Int8,
        bound: UInt8,
        generation: UInt8
    ) -> UInt64 {
        let clampedScore = max(-130_000, min(130_000, score))
        let encodedScore = UInt64(UInt32(bitPattern: clampedScore + scoreBias) & 0x3FFFF) // 18 bits
        let encodedMove = UInt64(bestMove & 0x7FFFF)                                      // 19 bits
        let encodedEval = UInt64(UInt16(bitPattern: staticEval))                          // 16 bits
        let encodedDepth = UInt64(max(0, min(63, Int(depth))))                            // 6 bits
        let encodedBound = UInt64(bound & 3)                                              // 2 bits
        let encodedGen = UInt64(generation & 7)                                           // 3 bits

        return encodedMove
            | (encodedScore << 19)
            | (encodedEval << 37)
            | (encodedDepth << 53)
            | (encodedBound << 59)
            | (encodedGen << 61)
    }

    @inline(__always)
    private static func unpack(key: UInt64, data: UInt64) -> Entry {
        let bestMove = UInt32(data & 0x7FFFF)
        let score = Int32(bitPattern: UInt32((data >> 19) & 0x3FFFF)) - scoreBias
        let staticEval = Int16(bitPattern: UInt16((data >> 37) & 0xFFFF))
        let depth = Int8((data >> 53) & 0x3F)
        let bound = UInt8((data >> 59) & 3)
        let generation = UInt8((data >> 61) & 7)
        return Entry(
            key: key,
            bestMove: bestMove,
            score: score,
            staticEval: staticEval,
            depth: depth,
            bound: bound,
            generation: generation
        )
    }

    @inline(__always)
    public func probe(key: UInt64) -> Entry? {
        let base = Int(key & bucketMask) * Self.bucketSize
        for i in 0..<Self.bucketSize {
            let s = slots[base + i]
            let data = s.data
            if (s.keyXorData ^ data) == key && ((data >> 59) & 3) != 0 {
                return Self.unpack(key: key, data: data)
            }
        }
        return nil
    }

    @inline(__always)
    public func store(
        key: UInt64,
        bestMove: UInt32,
        score: Int32,
        staticEval: Int16,
        depth: Int8,
        bound: Bound
    ) {
        let base = Int(key & bucketMask) * Self.bucketSize
        let currentGen = generation
        var replaceIdx = base
        var lowestPriority = Int.max

        for i in 0..<Self.bucketSize {
            let idx = base + i
            let s = slots[idx]
            let data = s.data
            let slotBound = UInt8((data >> 59) & 3)
            if slotBound == 0 || (s.keyXorData ^ data) == key {
                replaceIdx = idx
                break
            }
            let slotDepth = Int((data >> 53) & 0x3F)
            let slotGen = UInt8((data >> 61) & 7)
            let priority = slotDepth + (slotGen == currentGen ? 64 : 0)
            if priority < lowestPriority {
                lowestPriority = priority
                replaceIdx = idx
            }
        }

        let oldSlot = slots[replaceIdx]
        let oldData = oldSlot.data
        let sameKey = ((oldSlot.keyXorData ^ oldData) == key) && (((oldData >> 59) & 3) != 0)
        var moveToStore = bestMove
        if sameKey {
            let oldMove = UInt32(oldData & 0x7FFFF)
            if moveToStore == 0 { moveToStore = oldMove }
            let oldGen = UInt8((oldData >> 61) & 7)
            let oldDepth = Int8((oldData >> 53) & 0x3F)
            if oldGen == currentGen && depth < oldDepth && bound != .exact {
                return
            }
        }

        let newData = Self.pack(
            bestMove: moveToStore,
            score: score,
            staticEval: staticEval,
            depth: depth,
            bound: bound.rawValue,
            generation: currentGen
        )
        slots[replaceIdx] = Slot(keyXorData: key ^ newData, data: newData)
    }
}
