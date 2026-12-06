import Foundation

enum AILevel: Int, CaseIterable, Codable, Identifiable, Sendable {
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

    var id: Int { rawValue }

    var title: String {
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

    var shortTitle: String {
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

    var maxDepth: Int {
        switch self {
        case .novice: 1
        case .beginner: 2
        case .casual: 2
        case .club: 3
        case .player: 3
        case .expert: 4
        case .candidateMaster: 4
        case .fideMaster: 5
        case .internationalMaster: 5
        case .grandmaster: 6
        }
    }

    var timeBudgetSeconds: TimeInterval {
        switch self {
        case .novice: 0.15
        case .beginner: 0.25
        case .casual: 0.35
        case .club: 0.50
        case .player: 0.70
        case .expert: 1.00
        case .candidateMaster: 1.40
        case .fideMaster: 1.90
        case .internationalMaster: 2.50
        case .grandmaster: 3.20
        }
    }

    /// Probability of picking a suboptimal move among top candidates (for lower levels).
    var blunderNoiseCentipawns: Int {
        switch self {
        case .novice: 240
        case .beginner: 150
        case .casual: 90
        case .club: 45
        case .player: 20
        case .expert: 8
        case .candidateMaster, .fideMaster, .internationalMaster, .grandmaster: 0
        }
    }
}

enum ChessAI {
    static func bestMove(
        in state: ChessState,
        history: [MoveRecord],
        level: AILevel
    ) async -> Move? {
        await Task.detached(priority: .userInitiated) {
            if level.rawValue >= 4, let bookMove = ChessSearch.bookMove(history: history, state: state) {
                return bookMove
            }
            let search = ChessSearch(level: level)
            return search.findBestMove(in: state)
        }.value
    }

    static func evaluate(state: ChessState) -> Int {
        let board = FastBoard(state: state)
        return ChessSearch.evaluate(board)
    }

    static func detectOpening(history: [MoveRecord]) -> String {
        ChessSearch.detectOpening(history: history)
    }
}
