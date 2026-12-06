import Foundation

enum CheckVoice: String, CaseIterable, Identifiable, Codable, Sendable {
    case male = "check_zh_cn"
    case female = "check_zh_cn_alt"
    case off = "off"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .male: "Nam"
        case .female: "Nữ"
        case .off: "Tắt"
        }
    }

    var resourceName: String? {
        self == .off ? nil : rawValue
    }
}
