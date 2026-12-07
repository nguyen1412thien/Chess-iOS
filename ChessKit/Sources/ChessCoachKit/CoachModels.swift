import Foundation
import ChessCore
import ChessEngine

public func cpToWinProbability(_ cp: Int) -> Double {
    1.0 / (1.0 + exp(-Double(cp) / 300.0))
}

public enum MoveCategory: String, Sendable, Codable {
    case brilliant = "rất hay"
    case good = "tốt"
    case inaccuracy = "hơi yếu"
    case mistake = "sai lầm"
    case blunder = "sai lầm nghiêm trọng"

    public static func classify(winProbDrop: Double) -> MoveCategory {
        if winProbDrop <= 0.02 { return .brilliant }
        if winProbDrop <= 0.06 { return .good }
        if winProbDrop <= 0.12 { return .inaccuracy }
        if winProbDrop <= 0.22 { return .mistake }
        return .blunder
    }
}

public struct MoveVerdict: Sendable {
    public let playedMove: Move
    public let playedSAN: String
    public let bestMove: Move?
    public let bestSAN: String?
    public let winProbBefore: Double
    public let winProbAfter: Double
    public let dropCp: Int
    public let category: MoveCategory
    public let bestLine: [Move]
    public let playedLine: [Move]

    public init(
        playedMove: Move,
        playedSAN: String,
        bestMove: Move?,
        bestSAN: String?,
        winProbBefore: Double,
        winProbAfter: Double,
        dropCp: Int,
        category: MoveCategory,
        bestLine: [Move],
        playedLine: [Move]
    ) {
        self.playedMove = playedMove
        self.playedSAN = playedSAN
        self.bestMove = bestMove
        self.bestSAN = bestSAN
        self.winProbBefore = winProbBefore
        self.winProbAfter = winProbAfter
        self.dropCp = dropCp
        self.category = category
        self.bestLine = bestLine
        self.playedLine = playedLine
    }
}

public struct CoachFacts: Sendable, Codable {
    public let sideToMove: Side
    public let inCheck: Bool
    public let hangingFriendlyPieces: [String]
    public let hangingEnemyPieces: [String]
    public let passedPawnsFriendly: [String]
    public let passedPawnsEnemy: [String]
    public let uncastledInOpenCenter: Bool

    public init(
        sideToMove: Side,
        inCheck: Bool,
        hangingFriendlyPieces: [String],
        hangingEnemyPieces: [String],
        passedPawnsFriendly: [String],
        passedPawnsEnemy: [String],
        uncastledInOpenCenter: Bool
    ) {
        self.sideToMove = sideToMove
        self.inCheck = inCheck
        self.hangingFriendlyPieces = hangingFriendlyPieces
        self.hangingEnemyPieces = hangingEnemyPieces
        self.passedPawnsFriendly = passedPawnsFriendly
        self.passedPawnsEnemy = passedPawnsEnemy
        self.uncastledInOpenCenter = uncastledInOpenCenter
    }
}
