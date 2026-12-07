import Foundation

public enum Side: String, Codable, CaseIterable, Sendable {
    case white
    case black

    public var opposite: Side {
        self == .white ? .black : .white
    }

    public var displayName: String {
        self == .white ? "Trắng" : "Đen"
    }

    public var fenChar: Character {
        self == .white ? "w" : "b"
    }

    /// Rank direction when moving forward (`r = 0` is rank 8, `r = 7` is rank 1).
    public var forwardDelta: Int {
        self == .white ? -1 : 1
    }

    public var homeRank: Int {
        self == .white ? 7 : 0
    }

    public var pawnStartRank: Int {
        self == .white ? 6 : 1
    }

    public var promotionRank: Int {
        self == .white ? 0 : 7
    }
}
