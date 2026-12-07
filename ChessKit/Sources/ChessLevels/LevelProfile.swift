import Foundation
import ChessCore
import ChessEngine

public enum AILevel: Int, CaseIterable, Codable, Identifiable, Sendable {
    case novice = 1
    case beginner = 2
    case casual = 3
    case club = 4
    case player = 5
    case expert = 6
    case candidateMaster = 7
    case fideMaster = 8
    case internationalMaster = 9
    case grandmaster = 10

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .novice: "Tập sự (Elo ~600)"
        case .beginner: "Nhập môn (Elo ~800)"
        case .casual: "Phong trào (Elo ~1000)"
        case .club: "Câu lạc bộ (Elo ~1200)"
        case .player: "Kỳ thủ (Elo ~1400)"
        case .expert: "Cao thủ (Elo ~1600)"
        case .candidateMaster: "Ứng viên Kiện tướng (CM)"
        case .fideMaster: "Kiện tướng FIDE (FM)"
        case .internationalMaster: "Kiện tướng Quốc tế (IM)"
        case .grandmaster: "Đại Kiện Tướng (GM)"
        }
    }

    public var shortTitle: String {
        switch self {
        case .novice: "Tập sự"
        case .beginner: "Nhập môn"
        case .casual: "Phong trào"
        case .club: "Câu lạc bộ"
        case .player: "Kỳ thủ"
        case .expert: "Cao thủ"
        case .candidateMaster: "CM"
        case .fideMaster: "FM"
        case .internationalMaster: "IM"
        case .grandmaster: "GM"
        }
    }

    public var profile: LevelProfile {
        switch self {
        case .novice:
            return LevelProfile(depth: 3, timeMs: 100, multiPV: 4, temperatureCp: 240, threads: 1, useBook: false, filterHugeBlunders: false)
        case .beginner:
            return LevelProfile(depth: 4, timeMs: 140, multiPV: 4, temperatureCp: 150, threads: 1, useBook: false, filterHugeBlunders: false)
        case .casual:
            return LevelProfile(depth: 5, timeMs: 200, multiPV: 4, temperatureCp: 90, threads: 1, useBook: false, filterHugeBlunders: false)
        case .club:
            return LevelProfile(depth: 6, timeMs: 300, multiPV: 3, temperatureCp: 45, threads: 1, useBook: true, filterHugeBlunders: true)
        case .player:
            return LevelProfile(depth: 7, timeMs: 420, multiPV: 3, temperatureCp: 22, threads: 1, useBook: true, filterHugeBlunders: true)
        case .expert:
            return LevelProfile(depth: 8, timeMs: 600, multiPV: 3, temperatureCp: 10, threads: 1, useBook: true, filterHugeBlunders: true)
        case .candidateMaster:
            return LevelProfile(depth: 9, timeMs: 900, multiPV: 1, temperatureCp: 0, threads: 1, useBook: true, filterHugeBlunders: true)
        case .fideMaster:
            return LevelProfile(depth: 11, timeMs: 1400, multiPV: 1, temperatureCp: 0, threads: 1, useBook: true, filterHugeBlunders: true)
        case .internationalMaster:
            return LevelProfile(depth: 13, timeMs: 2200, multiPV: 1, temperatureCp: 0, threads: 2, useBook: true, filterHugeBlunders: true)
        case .grandmaster:
            return LevelProfile(depth: 16, timeMs: 3500, multiPV: 1, temperatureCp: 0, threads: 2, useBook: true, filterHugeBlunders: true)
        }
    }

    public var maxDepth: Int { profile.depth }
    public var timeBudgetSeconds: TimeInterval { TimeInterval(profile.timeMs) / 1000.0 }
    public var blunderNoiseCentipawns: Int { profile.temperatureCp }
}

public struct LevelProfile: Sendable {
    public let depth: Int
    public let timeMs: Int
    public let multiPV: Int
    public let temperatureCp: Int
    public let threads: Int
    public let useBook: Bool
    public let filterHugeBlunders: Bool

    public init(
        depth: Int,
        timeMs: Int,
        multiPV: Int,
        temperatureCp: Int,
        threads: Int,
        useBook: Bool,
        filterHugeBlunders: Bool
    ) {
        self.depth = depth
        self.timeMs = timeMs
        self.multiPV = multiPV
        self.temperatureCp = temperatureCp
        self.threads = threads
        self.useBook = useBook
        self.filterHugeBlunders = filterHugeBlunders
    }

    public static func chooseMove(
        engine: SearchEngine,
        state: ChessState,
        history: [MoveRecord],
        level: AILevel
    ) -> Move? {
        let prof = level.profile
        if prof.useBook, let book = OpeningBook.bookMove(history: history, state: state) {
            return book
        }

        let pos = Position(state: state)
        let hashes = historyHashes(from: history)
        let limits = SearchLimits(
            depth: prof.depth,
            nodes: nil,
            moveTimeMs: prof.timeMs,
            multiPV: prof.multiPV,
            threads: prof.threads
        )

        guard let info = engine.search(pos, historyHashes: hashes, limits: limits),
              !info.lines.isEmpty else {
            return ChessEngine.legalMoves(in: state).first
        }

        if prof.multiPV == 1 || prof.temperatureCp <= 0 || info.lines.count == 1 {
            return info.lines[0].move
        }

        let bestCP = info.lines[0].score.rawCP
        var candidates = info.lines
        if prof.filterHugeBlunders {
            let filtered = candidates.filter { bestCP - $0.score.rawCP <= 350 }
            if !filtered.isEmpty { candidates = filtered }
        }

        // Softmax sampling over centipawn differences
        let temp = Double(max(1, prof.temperatureCp))
        var weights: [Double] = []
        weights.reserveCapacity(candidates.count)
        var sum = 0.0
        for line in candidates {
            let diff = Double(line.score.rawCP - bestCP)
            let w = exp(max(-20.0, diff / temp))
            weights.append(w)
            sum += w
        }

        if sum <= 0 { return candidates[0].move }
        let r = Double.random(in: 0..<sum)
        var acc = 0.0
        for (idx, w) in weights.enumerated() {
            acc += w
            if r <= acc {
                return candidates[idx].move
            }
        }
        return candidates[0].move
    }

    public static func historyHashes(from history: [MoveRecord]) -> [UInt64] {
        guard !history.isEmpty else { return [] }
        var pos = Position(state: .initial)
        var counts: [UInt64: Int] = [pos.zobrist: 1]
        var repeated: [UInt64] = []
        for rec in history {
            if let packed = pos.pack(rec.move) {
                _ = pos.makeMove(packed)
                let c = (counts[pos.zobrist] ?? 0) + 1
                counts[pos.zobrist] = c
                if c >= 2 {
                    repeated.append(pos.zobrist)
                }
            }
        }
        return repeated
    }
}
