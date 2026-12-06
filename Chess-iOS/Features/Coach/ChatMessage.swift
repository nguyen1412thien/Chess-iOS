import Foundation

struct ChatMessage: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let isUser: Bool
    let text: String
    let timestamp: Date
    let suggestedMove: Move?

    init(
        id: UUID = UUID(),
        isUser: Bool,
        text: String,
        timestamp: Date = Date(),
        suggestedMove: Move? = nil
    ) {
        self.id = id
        self.isUser = isUser
        self.text = text
        self.timestamp = timestamp
        self.suggestedMove = suggestedMove
    }
}
