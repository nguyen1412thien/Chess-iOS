import Foundation

enum AIPreferredSide: String, CaseIterable, Identifiable, Codable, Sendable {
    case white
    case black
    case random

    var id: String { rawValue }

    var title: String {
        switch self {
        case .white: "Trắng (Đi trước)"
        case .black: "Đen (Đi sau)"
        case .random: "Ngẫu nhiên"
        }
    }

    var resolvedSide: Side? {
        switch self {
        case .white: .white
        case .black: .black
        case .random: nil
        }
    }
}
