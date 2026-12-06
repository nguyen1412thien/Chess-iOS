import Foundation

enum ChessCoach {
    struct CoachReply: Sendable {
        let text: String
        let suggestedMove: Move?
    }

    static func analyze(
        question: String,
        state: ChessState,
        history: [MoveRecord],
        openingName: String,
        apiKey: String
    ) async -> CoachReply {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let bestMove = await ChessAI.bestMove(in: state, history: history, level: .expert)
        let bestSAN = bestMove.map { ChessEngine.san(for: $0, in: state) }

        if !trimmedKey.isEmpty {
            if let geminiText = await askGemini(
                question: question,
                fen: ChessEngine.toFEN(state),
                sanHistory: history.map(\.san),
                openingName: openingName,
                bestSAN: bestSAN,
                apiKey: trimmedKey
            ) {
                return CoachReply(text: geminiText, suggestedMove: bestMove)
            }
        }

        return offlineAnalysis(
            question: question,
            state: state,
            history: history,
            openingName: openingName,
            bestMove: bestMove,
            bestSAN: bestSAN
        )
    }

    private static func offlineAnalysis(
        question: String,
        state: ChessState,
        history: [MoveRecord],
        openingName: String,
        bestMove: Move?,
        bestSAN: String?
    ) -> CoachReply {
        let rawCentipawns = ChessAI.evaluate(state: state)
        let whitePerspectiveCp = state.turn == .white ? rawCentipawns : -rawCentipawns
        let pawnScore = Double(whitePerspectiveCp) / 100.0
        let evalString = String(format: "%+.1f", pawnScore)

        let advantageText: String
        if abs(pawnScore) < 0.4 {
            advantageText = "Thế cờ cân bằng (\(evalString) tốt)."
        } else if pawnScore > 0 {
            advantageText = "Trắng đang ưu thế (\(evalString) tốt)."
        } else {
            advantageText = "Đen đang ưu thế (\(evalString) tốt)."
        }

        var lines: [String] = []
        lines.append("• Khai cuộc: \(openingName)")
        lines.append("• Đánh giá: \(advantageText)")

        if let bestSAN {
            lines.append("• Nước gợi ý tốt nhất cho \(state.turn.displayName): **\(bestSAN)**")
        }

        if ChessEngine.isInCheck(side: state.turn, in: state) {
            lines.append("• Lưu ý: Vua \(state.turn.displayName) đang bị chiếu — cần ưu tiên xử lý chiếu ngay.")
        } else if history.count < 16 {
            lines.append("• Gợi ý chiến lược: Kiểm soát trung tâm (e4, d4, e5, d5), phát triển Mã/Tượng sớm và nhập thành bảo vệ Vua.")
        } else {
            lines.append("• Gợi ý chiến thuật: Tìm cơ hội Đòn xiên (skewer), Ghim quân (pin), Chĩa đôi (fork) hoặc đẩy Tốt thông.")
        }

        return CoachReply(text: lines.joined(separator: "\n"), suggestedMove: bestMove)
    }

    private static func askGemini(
        question: String,
        fen: String,
        sanHistory: [String],
        openingName: String,
        bestSAN: String?,
        apiKey: String
    ) async -> String? {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)") else {
            return nil
        }

        let prompt = """
        Bạn là Đại kiện tướng Cờ Vua, trả lời ngắn gọn bằng tiếng Việt (tối đa 5 câu).
        FEN hiện tại: \(fen)
        Khai cuộc: \(openingName)
        Lịch sử nước đi (SAN): \(sanHistory.joined(separator: " "))
        Nước gợi ý từ engine: \(bestSAN ?? "không có")
        Câu hỏi của người chơi: \(question)
        """

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        request.timeoutInterval = 15

        guard let (respData, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String
        else {
            return nil
        }

        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
