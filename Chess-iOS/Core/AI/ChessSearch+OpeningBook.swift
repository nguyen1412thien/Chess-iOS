import Foundation

extension ChessSearch {
    struct OpeningEntry {
        let moves: [String] // UCI prefix
        let name: String
        let replies: [String]
    }

    static let openingBook: [OpeningEntry] = [
        // 1. Khai cuộc Ý (Italian Game)
        OpeningEntry(moves: ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4"], name: "Khai cuộc Ý (Italian Game)", replies: ["f8c5", "g8f6"]),
        // 2. Tây Ban Nha (Ruy Lopez)
        OpeningEntry(moves: ["e2e4", "e7e5", "g1f3", "b8c6", "f1b5"], name: "Khai cuộc Tây Ban Nha (Ruy Lopez)", replies: ["a7a6", "g8f6"]),
        // 3. Khai cuộc Scotland (Scotch Game)
        OpeningEntry(moves: ["e2e4", "e7e5", "g1f3", "b8c6", "d2d4"], name: "Khai cuộc Scotland (Scotch Game)", replies: ["e5d4"]),
        // 4. Bốn Mã (Four Knights Game)
        OpeningEntry(moves: ["e2e4", "e7e5", "g1f3", "b8c6", "b1c3", "g8f6"], name: "Khai cuộc Bốn Mã (Four Knights)", replies: ["f1b5", "f1c4"]),
        // 5. Phòng thủ Nga (Petrov's Defense)
        OpeningEntry(moves: ["e2e4", "e7e5", "g1f3", "g8f6"], name: "Phòng thủ Nga (Petrov's Defense)", replies: ["f3e5", "d2d4"]),
        // 6. Gambit Vua (King's Gambit)
        OpeningEntry(moves: ["e2e4", "e7e5", "f2f4"], name: "Gambit Vua (King's Gambit)", replies: ["e5f4", "f8c5"]),
        // 7. Khai cuộc Tượng (Bishop's Opening)
        OpeningEntry(moves: ["e2e4", "e7e5", "f1c4"], name: "Khai cuộc Tượng (Bishop's Opening)", replies: ["g8f6", "f8c5"]),
        // 8. Phòng thủ Sicilia (Sicilian Defense)
        OpeningEntry(moves: ["e2e4", "c7c5", "g1f3", "d7d6", "d2d4"], name: "Phòng thủ Sicilia Najdorf / Cổ điển", replies: ["c5d4"]),
        OpeningEntry(moves: ["e2e4", "c7c5", "b1c3"], name: "Phòng thủ Sicilia Kín (Closed Sicilian)", replies: ["b8c6", "e7e6"]),
        OpeningEntry(moves: ["e2e4", "c7c5"], name: "Phòng thủ Sicilia (Sicilian Defense)", replies: ["g1f3", "b1c3"]),
        // 9. Phòng thủ Pháp (French Defense)
        OpeningEntry(moves: ["e2e4", "e7e6", "d2d4", "d7d5"], name: "Phòng thủ Pháp (French Defense)", replies: ["b1c3", "b1d2", "e4e5"]),
        OpeningEntry(moves: ["e2e4", "e7e6"], name: "Phòng thủ Pháp (French Defense)", replies: ["d2d4"]),
        // 10. Phòng thủ Caro-Kann
        OpeningEntry(moves: ["e2e4", "c7c6", "d2d4", "d7d5"], name: "Phòng thủ Caro-Kann", replies: ["b1c3", "e4e5", "e4d5"]),
        OpeningEntry(moves: ["e2e4", "c7c6"], name: "Phòng thủ Caro-Kann", replies: ["d2d4"]),
        // 11. Phòng thủ Scandinavia
        OpeningEntry(moves: ["e2e4", "d7d5"], name: "Phòng thủ Scandinavia (Scandinavian)", replies: ["e4d5"]),
        // 12. Phòng thủ Pirc
        OpeningEntry(moves: ["e2e4", "d7d6", "d2d4", "g8f6"], name: "Phòng thủ Pirc (Pirc Defense)", replies: ["b1c3"]),
        // 13. Phòng thủ Alekhine
        OpeningEntry(moves: ["e2e4", "g8f6"], name: "Phòng thủ Alekhine (Alekhine's Defense)", replies: ["e4e5"]),
        // 14. Khai cuộc Đế Vương (King's Pawn)
        OpeningEntry(moves: ["e2e4", "e7e5"], name: "Khai cuộc Đế Vương (King's Pawn)", replies: ["g1f3"]),
        OpeningEntry(moves: ["e2e4"], name: "Khai cuộc Tốt Vua (King's Pawn Opening)", replies: ["e7e5", "c7c5", "e7e6", "c7c6"]),
        // 15. Gambit Hậu (Queen's Gambit)
        OpeningEntry(moves: ["d2d4", "d7d5", "c2c4", "c7c6"], name: "Phòng thủ Slav (Slav Defense)", replies: ["g1f3", "b1c3"]),
        OpeningEntry(moves: ["d2d4", "d7d5", "c2c4", "e7e6"], name: "Gambit Hậu Từ chối (Queen's Gambit Declined)", replies: ["b1c3", "g1f3"]),
        OpeningEntry(moves: ["d2d4", "d7d5", "c2c4"], name: "Gambit Hậu (Queen's Gambit)", replies: ["e7e6", "c7c6", "d5c4"]),
        // 16. Hệ thống London (London System)
        OpeningEntry(moves: ["d2d4", "d7d5", "c1f4"], name: "Hệ thống London (London System)", replies: ["g8f6", "c7c5"]),
        // 17. Phòng thủ Ấn Độ Vua (King's Indian Defense)
        OpeningEntry(moves: ["d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "f8g7"], name: "Phòng thủ Ấn Độ Vua (King's Indian)", replies: ["e2e4"]),
        // 18. Phòng thủ Nimzo-Ấn Độ (Nimzo-Indian)
        OpeningEntry(moves: ["d2d4", "g8f6", "c2c4", "e7e6", "b1c3", "f8b4"], name: "Phòng thủ Nimzo-Ấn Độ (Nimzo-Indian)", replies: ["e2e3", "d1c2"]),
        // 19. Khai cuộc Catalan
        OpeningEntry(moves: ["d2d4", "g8f6", "c2c4", "e7e6", "g2g3"], name: "Khai cuộc Catalan (Catalan Opening)", replies: ["d7d5"]),
        // 20. Phòng thủ Benoni
        OpeningEntry(moves: ["d2d4", "g8f6", "c2c4", "c7c5"], name: "Phòng thủ Benoni (Benoni Defense)", replies: ["d4d5"]),
        // 21. Phòng thủ Hà Lan (Dutch Defense)
        OpeningEntry(moves: ["d2d4", "f7f5"], name: "Phòng thủ Hà Lan (Dutch Defense)", replies: ["c2c4", "g2g3"]),
        // 22. Khai cuộc Tốt Hậu
        OpeningEntry(moves: ["d2d4", "d7d5"], name: "Khai cuộc Tốt Hậu (Queen's Pawn)", replies: ["c2c4", "c1f4"]),
        OpeningEntry(moves: ["d2d4", "g8f6"], name: "Phòng thủ Ấn Độ (Indian Defense)", replies: ["c2c4", "c1f4"]),
        OpeningEntry(moves: ["d2d4"], name: "Khai cuộc Tốt Hậu (Queen's Pawn Opening)", replies: ["d7d5", "g8f6"]),
        // 23. Khai cuộc Anh (English Opening)
        OpeningEntry(moves: ["c2c4"], name: "Khai cuộc Anh (English Opening)", replies: ["e7e5", "g8f6", "c7c5"]),
        // 24. Khai cuộc Réti
        OpeningEntry(moves: ["g1f3", "d7d5"], name: "Khai cuộc Réti (Réti Opening)", replies: ["c2c4", "g2g3"]),
        OpeningEntry(moves: ["g1f3"], name: "Khai cuộc Zukertort / Réti", replies: ["d7d5", "g8f6"]),
        // Root
        OpeningEntry(moves: [], name: "Thế cờ xuất phát", replies: ["e2e4", "d2d4", "c2c4", "g1f3"])
    ]

    static func bookMove(history: [MoveRecord], state: ChessState) -> Move? {
        let uciHistory = history.map { $0.move.uci }
        let legal = ChessEngine.legalMoves(in: state)
        for entry in openingBook where entry.moves == uciHistory {
            let candidates = entry.replies.compactMap { Move(uci: $0) }.filter { legal.contains($0) }
            if let picked = candidates.randomElement() {
                return picked
            }
        }
        return nil
    }

    static func detectOpening(history: [MoveRecord]) -> String {
        guard !history.isEmpty else { return "Thế cờ xuất phát" }
        let uciHistory = history.map { $0.move.uci }
        var bestMatch = "Khai cuộc tự do"
        var bestLength = -1

        for entry in openingBook where !entry.moves.isEmpty {
            if uciHistory.count >= entry.moves.count &&
               Array(uciHistory.prefix(entry.moves.count)) == entry.moves &&
               entry.moves.count > bestLength {
                bestLength = entry.moves.count
                bestMatch = entry.name
            }
        }
        return bestMatch
    }
}
