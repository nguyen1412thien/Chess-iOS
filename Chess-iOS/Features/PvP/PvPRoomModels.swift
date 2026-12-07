import Foundation

struct PvPRematchOffer: Equatable, Codable, Identifiable, Sendable {
    let id: String
    let fromSide: Side
    let swapSides: Bool
}

struct PvPRoomMove: Equatable, Codable, Sendable {
    let uci: String
    let san: String
    let by: Side
    let fen: String?
}

struct PvPRoomOutcome: Equatable, Codable, Sendable {
    let type: String
    let winner: Side?

    func toGameOutcome() -> GameOutcome {
        switch type {
        case "checkmate":
            return .checkmate(winner: winner ?? .white)
        case "stalemate":
            return .stalemate
        case "threefoldRepetition":
            return .threefoldRepetition
        case "fiftyMoveRule":
            return .fiftyMoveRule
        case "insufficientMaterial":
            return .insufficientMaterial
        case "resignation":
            return .resignation(winner: winner ?? .white)
        case "timeout":
            return .timeout(winner: winner ?? .white)
        default:
            return .ongoing
        }
    }
}

struct PvPChatMessage: Equatable, Codable, Identifiable, Sendable {
    let id: String
    let senderSide: Side
    let senderName: String
    let text: String
    let timestampMs: Double?
}

struct PvPRoom: Equatable, Codable, Identifiable, Sendable {
    let id: String
    let code: String
    let status: String?
    let whiteName: String?
    let blackName: String?
    let supportsRematch: Bool
    let rematchOffer: PvPRematchOffer?
    let playerToken: String?
    let localSide: Side?
    let fen: String?
    let turn: Side?
    let moves: [PvPRoomMove]?
    let outcome: PvPRoomOutcome?
    let gameTimeSeconds: Double?
    let moveTimeoutSeconds: Double?
    let whiteRemainingSeconds: Double?
    let blackRemainingSeconds: Double?
    let moveRemainingSeconds: Double?
    let countdownEndsAtMs: Double?
    let countdownRemainingSeconds: Int?
    let serverTimeMs: Double?
    let chat: [PvPChatMessage]?

    var isBothPlayersJoined: Bool {
        whiteName != nil && blackName != nil
    }

    var isCountdownActive: Bool {
        status == "countdown"
    }
}

struct PvPRematchResult: Equatable, Codable, Sendable {
    let status: String
    let restarted: Bool?
    let swapped: Bool?
}

struct PvPServerEnvelope: Codable, Sendable {
    let type: String
    let room: PvPRoom?
    let move: PvPRoomMove?
    let outcome: PvPRoomOutcome?
    let rematch: PvPRematchResult?
    let message: PvPChatMessage?
    let code: String?
    let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case type, room, move, outcome, rematch, message, code
        case errorMessage = "messageText"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicKey.self)
        type = try container.decode(String.self, forKey: DynamicKey("type"))
        room = try container.decodeIfPresent(PvPRoom.self, forKey: DynamicKey("room"))
        move = try container.decodeIfPresent(PvPRoomMove.self, forKey: DynamicKey("move"))
        outcome = try container.decodeIfPresent(PvPRoomOutcome.self, forKey: DynamicKey("outcome"))
        rematch = try container.decodeIfPresent(PvPRematchResult.self, forKey: DynamicKey("rematch"))
        code = try container.decodeIfPresent(String.self, forKey: DynamicKey("code"))

        if type == "chat_message" {
            message = try container.decodeIfPresent(PvPChatMessage.self, forKey: DynamicKey("message"))
            errorMessage = nil
        } else {
            message = nil
            errorMessage = try container.decodeIfPresent(String.self, forKey: DynamicKey("message"))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        try container.encode(type, forKey: DynamicKey("type"))
        try container.encodeIfPresent(room, forKey: DynamicKey("room"))
    }

    private struct DynamicKey: CodingKey {
        var stringValue: String
        var intValue: Int?
        init(_ string: String) {
            self.stringValue = string
            self.intValue = nil
        }
        init?(stringValue: String) { self.init(stringValue) }
        init?(intValue: Int) { return nil }
    }
}

enum PvPServerEvent: Sendable {
    case connected
    case roomState(PvPRoom)
    case playerJoined(PvPRoom)
    case moveMade(PvPRoom)
    case gameOver(PvPRoom)
    case rematchUpdated(PvPRoom, restarted: Bool)
    case countdownFinished(PvPRoom)
    case chatMessage(PvPChatMessage)
    case serverError(code: String?, message: String)
    case disconnected
}
