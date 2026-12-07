import Foundation

public enum PieceKind: String, Codable, CaseIterable, Sendable {
    case king
    case queen
    case rook
    case bishop
    case knight
    case pawn

    public static let promotionOptions: [PieceKind] = [.queen, .rook, .bishop, .knight]

    public var sanLetter: String {
        switch self {
        case .king: "K"
        case .queen: "Q"
        case .rook: "R"
        case .bishop: "B"
        case .knight: "N"
        case .pawn: ""
        }
    }

    public var vietnameseName: String {
        switch self {
        case .king: "Vua"
        case .queen: "Hậu"
        case .rook: "Xe"
        case .bishop: "Tượng"
        case .knight: "Mã"
        case .pawn: "Tốt"
        }
    }

    public var fenLetter: Character {
        switch self {
        case .king: "K"
        case .queen: "Q"
        case .rook: "R"
        case .bishop: "B"
        case .knight: "N"
        case .pawn: "P"
        }
    }

    public var materialValue: Int {
        switch self {
        case .king: 0
        case .queen: 900
        case .rook: 500
        case .bishop: 330
        case .knight: 320
        case .pawn: 100
        }
    }

    public init?(fenLetter: Character) {
        switch fenLetter.uppercased() {
        case "K": self = .king
        case "Q": self = .queen
        case "R": self = .rook
        case "B": self = .bishop
        case "N": self = .knight
        case "P": self = .pawn
        default: return nil
        }
    }
}

public struct Piece: Equatable, Hashable, Codable, Sendable {
    public let side: Side
    public let kind: PieceKind

    public var fenChar: Character {
        let letter = kind.fenLetter
        return side == .white ? letter : Character(letter.lowercased())
    }

    public var symbol: String {
        switch (side, kind) {
        case (.white, .king): "♔"
        case (.white, .queen): "♕"
        case (.white, .rook): "♖"
        case (.white, .bishop): "♗"
        case (.white, .knight): "♘"
        case (.white, .pawn): "♙"
        case (.black, .king): "♚"
        case (.black, .queen): "♛"
        case (.black, .rook): "♜"
        case (.black, .bishop): "♝"
        case (.black, .knight): "♞"
        case (.black, .pawn): "♟"
        }
    }

    public init(side: Side, kind: PieceKind) {
        self.side = side
        self.kind = kind
    }

    public init?(fenChar: Character) {
        guard let kind = PieceKind(fenLetter: fenChar) else { return nil }
        self.side = fenChar.isUppercase ? .white : .black
        self.kind = kind
    }
}
