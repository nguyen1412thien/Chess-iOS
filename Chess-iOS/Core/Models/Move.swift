import Foundation

struct Square: Equatable, Hashable, Codable, Sendable {
    let r: Int
    let c: Int

    var isValid: Bool {
        (0..<8).contains(r) && (0..<8).contains(c)
    }

    var isLightSquare: Bool {
        (r + c).isMultiple(of: 2)
    }

    var fileChar: Character {
        Character(UnicodeScalar(97 + c)!)
    }

    var rankChar: Character {
        Character(UnicodeScalar(48 + (8 - r))!)
    }

    var algebraic: String {
        guard isValid else { return "??" }
        return "\(fileChar)\(rankChar)"
    }

    init(r: Int, c: Int) {
        self.r = r
        self.c = c
    }

    init?(algebraic: String) {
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

struct Move: Equatable, Hashable, Codable, Sendable {
    let from: Square
    let to: Square
    let promotion: PieceKind?

    init(from: Square, to: Square, promotion: PieceKind? = nil) {
        self.from = from
        self.to = to
        self.promotion = promotion
    }

    var uci: String {
        let base = "\(from.algebraic)\(to.algebraic)"
        if let promotion {
            return base + promotion.fenLetter.lowercased()
        }
        return base
    }

    init?(uci: String) {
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

struct MoveRecord: Equatable, Hashable, Codable, Identifiable, Sendable {
    let id: UUID
    let move: Move
    let san: String
    let piece: Piece
    let captured: Piece?
    let isCheck: Bool
    let isCheckmate: Bool
    let isCastle: Bool
    let isEnPassant: Bool

    init(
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
