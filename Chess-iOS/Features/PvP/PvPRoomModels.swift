import Foundation

struct PvPRematchOffer: Equatable, Codable, Identifiable, Sendable {
    let id: String
    let fromSide: Side
    let swapSides: Bool
}

struct PvPRoom: Equatable, Codable, Identifiable, Sendable {
    let id: String
    let code: String
    let whiteName: String
    let blackName: String?
    let supportsRematch: Bool
    let rematchOffer: PvPRematchOffer?
}
