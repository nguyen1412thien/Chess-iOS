import Foundation

final class ChessSearch {
    enum TTFlag: UInt8 {
        case exact = 0
        case lowerBound = 1
        case upperBound = 2
    }

    struct TTEntry {
        let hash: UInt64
        let depth: Int
        let score: Int
        let flag: TTFlag
        let bestMove: FastMove?
    }

    static let mateScore = 100_000
    static let maxPly = 64

    let level: AILevel
    var startTime: CFAbsoluteTime = 0
    var timeLimit: TimeInterval = 1.0
    var isTimeUp = false
    var nodesSearched = 0

    var tt: [UInt64: TTEntry] = [:]
    var killerMoves: [[FastMove?]] = Array(repeating: [nil, nil], count: maxPly)
    var historyTable: [[Int]] = Array(repeating: Array(repeating: 0, count: 64), count: 13)

    init(level: AILevel) {
        self.level = level
        self.tt.reserveCapacity(32_768)
    }

    func checkTime() {
        nodesSearched += 1
        if (nodesSearched & 1023) == 0 {
            if CFAbsoluteTimeGetCurrent() - startTime >= timeLimit {
                isTimeUp = true
            }
        }
    }
}
