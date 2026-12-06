import Foundation

enum GameMode: String, Codable, CaseIterable, Sendable {
    case ai
    case local
    case pvp
}
