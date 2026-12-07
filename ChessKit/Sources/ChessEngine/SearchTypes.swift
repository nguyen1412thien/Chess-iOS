import Foundation
import ChessCore

public enum SearchScore: Sendable, Equatable {
    case cp(Int)
    case mate(plies: Int)

    public var rawCP: Int {
        switch self {
        case .cp(let v):
            return v
        case .mate(let plies):
            if plies >= 0 {
                return 100_000 - plies
            } else {
                return -100_000 - plies
            }
        }
    }

    public var mateInMoves: Int? {
        switch self {
        case .cp:
            return nil
        case .mate(let plies):
            if plies > 0 { return (plies + 1) / 2 }
            if plies < 0 { return -((-plies + 1) / 2) }
            return 0
        }
    }
}

public struct SearchLimits: Sendable {
    public var depth: Int
    public var nodes: UInt64?
    public var moveTimeMs: Int?
    public var multiPV: Int
    public var threads: Int

    public init(
        depth: Int = 16,
        nodes: UInt64? = nil,
        moveTimeMs: Int? = 1500,
        multiPV: Int = 1,
        threads: Int = 1
    ) {
        self.depth = depth
        self.nodes = nodes
        self.moveTimeMs = moveTimeMs
        self.multiPV = max(1, multiPV)
        self.threads = max(1, threads)
    }
}

public struct PVLine: Sendable {
    public let move: Move
    public let score: SearchScore
    public let depth: Int
    public let pv: [Move]

    public init(move: Move, score: SearchScore, depth: Int, pv: [Move]) {
        self.move = move
        self.score = score
        self.depth = depth
        self.pv = pv
    }
}

public struct SearchInfo: Sendable {
    public let depth: Int
    public let nodes: UInt64
    public let nps: Int
    public let timeMs: Int
    public let lines: [PVLine]

    public init(depth: Int, nodes: UInt64, nps: Int, timeMs: Int, lines: [PVLine]) {
        self.depth = depth
        self.nodes = nodes
        self.nps = nps
        self.timeMs = timeMs
        self.lines = lines
    }
}

public protocol SearchEngine: AnyObject, Sendable {
    func search(_ pos: Position, historyHashes: [UInt64], limits: SearchLimits) -> SearchInfo?
    func evaluateSingleMove(_ pos: Position, move: Move, historyHashes: [UInt64], depth: Int, timeMs: Int) -> PVLine?
    func stop()
    func newGame()
}
