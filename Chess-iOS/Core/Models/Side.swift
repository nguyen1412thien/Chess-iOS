import Foundation

enum Side: String, Codable, CaseIterable, Sendable {
    case white
    case black

    var opposite: Side {
        self == .white ? .black : .white
    }

    var displayName: String {
        self == .white ? "Trắng" : "Đen"
    }

    var fenChar: Character {
        self == .white ? "w" : "b"
    }

    /// Rank direction when moving forward (`r = 0` is rank 8, `r = 7` is rank 1).
    var forwardDelta: Int {
        self == .white ? -1 : 1
    }

    var homeRank: Int {
        self == .white ? 7 : 0
    }

    var pawnStartRank: Int {
        self == .white ? 6 : 1
    }

    var promotionRank: Int {
        self == .white ? 0 : 7
    }
}
