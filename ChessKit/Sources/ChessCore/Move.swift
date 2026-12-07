import Foundation

public struct Square: Equatable, Hashable, Codable, Sendable {
    public let r: Int
    public let c: Int

    public var isValid: Bool {
        (0..<8).contains(r) && (0..<8).contains(c)
    }

    public var isLightSquare: Bool {
        (r + c).isMultiple(of: 2)
    }

    public var fileChar: Character {
        Character(UnicodeScalar(97 + c)!)
    }

    public var rankChar: Character {
        Character(UnicodeScalar(48 + (8 - r))!)
    }

    public var algebraic: String {
        guard isValid else { return "??" }
        return "\(fileChar)\(rankChar)"
    }

    public init(r: Int, c: Int) {
        self.r = r
        self.c = c
    }

    public init?(algebraic: String) {
        guard algebraic.count == 2 else { return nil }
        let chars = Array(algebraic.lowercased())
        guard let fileAscii = chars[0].asciiValue,
              let rankAscii = chars[1].asciiValue,
              fileAscii >= 97, fileAscii <= 104,
              rankAscii >= 49, rankAscii <= 56
        else { return nil }
        self.c = Int(fileAscii - 97)
        self.r = 8 - Int(rankAscii - 48)
    }
}

public struct Move: Equatable, Hashable, Codable, Sendable {
    public let from: Square
    public let to: Square
    public let promotion: PieceKind?

    public init(from: Square, to: Square, promotion: PieceKind? = nil) {
        self.from = from
        self.to = to
        self.promotion = promotion
    }

    public var uci: String {
        let base = "\(from.algebraic)\(to.algebraic)"
        if let promotion {
            return base + promotion.fenLetter.lowercased()
        }
        return base
    }

    public init?(uci: String) {
        let trimmed = uci.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard trimmed.count == 4 || trimmed.count == 5 else { return nil }
        let chars = Array(trimmed)
        guard let from = Square(algebraic: String(chars[0...1])),
              let to = Square(algebraic: String(chars[2...3]))
        else { return nil }
        var promo: PieceKind?
        if chars.count == 5 {
            guard let kind = PieceKind(fenLetter: chars[4]),
                  PieceKind.promotionOptions.contains(kind)
            else { return nil }
            promo = kind
        }
        self.init(from: from, to: to, promotion: promo)
    }
}

public struct MoveRecord: Equatable, Hashable, Codable, Identifiable, Sendable {
    public let id: UUID
    public let move: Move
    public let san: String
    public let piece: Piece
    public let captured: Piece?
    public let isCheck: Bool
    public let isCheckmate: Bool
    public let isCastle: Bool
    public let isEnPassant: Bool

    public init(
        id: UUID = UUID(),
        move: Move,
        san: String,
        piece: Piece,
        captured: Piece? = nil,
        isCheck: Bool = false,
        isCheckmate: Bool = false,
        isCastle: Bool = false,
        isEnPassant: Bool = false
    ) {
        self.id = id
        self.move = move
        self.san = san
        self.piece = piece
        self.captured = captured
        self.isCheck = isCheck
        self.isCheckmate = isCheckmate
        self.isCastle = isCastle
        self.isEnPassant = isEnPassant
    }
}
