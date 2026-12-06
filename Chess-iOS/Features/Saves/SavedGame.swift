import Foundation

struct SavedGame: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let date: Date
    let mode: GameMode
    let aiLevel: AILevel
    let playerSide: Side
    let fen: String
    let uciMoves: [String]
    let openingName: String

    init(
        id: UUID = UUID(),
        title: String,
        date: Date = Date(),
        mode: GameMode,
        aiLevel: AILevel,
        playerSide: Side,
        fen: String,
        uciMoves: [String],
        openingName: String
    ) {
        self.id = id
        self.title = title
        self.date = date
        self.mode = mode
        self.aiLevel = aiLevel
        self.playerSide = playerSide
        self.fen = fen
        self.uciMoves = uciMoves
        self.openingName = openingName
    }
}
