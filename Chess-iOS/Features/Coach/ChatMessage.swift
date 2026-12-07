import Foundation

struct ChatMessage: Identifiable, Equatable, Codable, Sendable {
    enum Sender: String, Codable, Sendable {
        case user
        case opponent
        case coach
    }

    let id: UUID
    let sender: Sender
    let senderName: String?
    let text: String
    let timestamp: Date
    let suggestedMove: Move?
    let isPrivateCoach: Bool
    let serverMessageID: String?

    var isUser: Bool { sender == .user }

    init(
        id: UUID = UUID(),
        sender: Sender,
        senderName: String? = nil,
        text: String,
        timestamp: Date = Date(),
        suggestedMove: Move? = nil,
        isPrivateCoach: Bool = false,
        serverMessageID: String? = nil
    ) {
        self.id = id
        self.sender = sender
        self.senderName = senderName
        self.text = text
        self.timestamp = timestamp
        self.suggestedMove = suggestedMove
        self.isPrivateCoach = isPrivateCoach
        self.serverMessageID = serverMessageID
    }

    init(
        id: UUID = UUID(),
        isUser: Bool,
        text: String,
        timestamp: Date = Date(),
        suggestedMove: Move? = nil
    ) {
        self.init(
            id: id,
            sender: isUser ? .user : .coach,
            senderName: nil,
            text: text,
            timestamp: timestamp,
            suggestedMove: suggestedMove,
            isPrivateCoach: false,
            serverMessageID: nil
        )
    }
}
