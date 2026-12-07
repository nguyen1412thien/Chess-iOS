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
        playerSide: Side? = nil,
        recentMessages: [ChatMessage] = [],
        apiKey: String
    ) async -> CoachReply {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let isPlayersTurn = (playerSide == nil) || (state.turn == playerSide)

        let analysis = await ChessAI.analyzePosition(
            in: state,
            history: history,
            maxDepth: 16,
            timeBudget: 2.5
        )
        let facts = CoachTactics.analyzeFacts(in: state)
        let verdict = await evaluateLastMove(history: history)

        let bestMove = analysis.bestMove
        let bestSAN = bestMove.map { ChessEngine.san(for: $0, in: state) }
        let pvSAN = CoachTactics.formatPV(analysis.pvMoves, from: state, maxMoves: 8)
        let evalText = OfflineCoachNarrator.formatEvaluation(
            score: analysis.searchInfo?.lines.first?.score ?? .cp(analysis.scoreCp),
            turn: state.turn
        )
        let replySuggestedMove: Move? = isPlayersTurn ? bestMove : nil

        let backupText: String?
        if analysis.topCandidates.count >= 2 {
            let backup = analysis.topCandidates[1]
            let backupSAN = ChessEngine.san(for: backup.move, in: state)
            let backupWhiteCp = state.turn == .white ? backup.scoreCp : -backup.scoreCp
            backupText = "\(backupSAN) (\(String(format: "%+.2f", Double(backupWhiteCp) / 100.0)))"
        } else {
            backupText = nil
        }

        if !trimmedKey.isEmpty {
            if let geminiText = await askGemini(
                question: question,
                fen: ChessEngine.toFEN(state),
                sanHistory: history.map(\.san),
                openingName: openingName,
                evalText: evalText,
                depth: analysis.depth,
                bestSAN: bestSAN,
                pvSAN: pvSAN,
                backupText: backupText,
                facts: facts,
                verdict: verdict,
                recentMessages: recentMessages,
                playerSide: playerSide,
                turn: state.turn,
                isPlayersTurn: isPlayersTurn,
                apiKey: trimmedKey
            ) {
                return CoachReply(text: geminiText, suggestedMove: replySuggestedMove)
            }
        }

        let offlineText = OfflineCoachNarrator.narrate(
            question: question,
            state: state,
            openingName: openingName,
            playerSide: playerSide,
            isPlayersTurn: isPlayersTurn,
            analysis: analysis.searchInfo,
            facts: facts,
            verdict: verdict
        )
        return CoachReply(text: offlineText, suggestedMove: replySuggestedMove)
    }

    private static func evaluateLastMove(history: [MoveRecord]) async -> MoveVerdict? {
        guard let last = history.last else { return nil }
        var prevState = ChessState.initial
        for rec in history.dropLast() {
            guard let next = ChessEngine.apply(rec.move, to: prevState) else { return nil }
            prevState = next
        }
        return await ChessAI.evaluateMoveWithAnalysis(
            prevState: prevState,
            actualMove: last.move,
            prevHistory: Array(history.dropLast()),
            timeBudget: 0.65
        )
    }

    private static func askGemini(
        question: String,
        fen: String,
        sanHistory: [String],
        openingName: String,
        evalText: String,
        depth: Int,
        bestSAN: String?,
        pvSAN: String,
        backupText: String?,
        facts: CoachFacts,
        verdict: MoveVerdict?,
        recentMessages: [ChatMessage],
        playerSide: Side?,
        turn: Side,
        isPlayersTurn: Bool,
        apiKey: String
    ) async -> String? {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)") else {
            return nil
        }

        let turnLabel = turn.displayName
        let playerLabel = playerSide?.displayName ?? turnLabel
        let turnInstruction = isPlayersTurn
            ? """
            Nước tốt nhất cho người chơi: \(bestSAN ?? "không có")
            Biến chính (PV 8 nước): \(pvSAN)
            Phương án 2: \(backupText ?? "không có")
            """
            : "Đang là lượt đối thủ, TUYỆT ĐỐI KHÔNG gợi ý nước đi cho đối thủ; chỉ đánh giá thế cờ cho phe người chơi, nhận xét nước vừa đi và cảnh báo mối đe doạ cần phòng thủ."

        let verdictText = verdict.map { OfflineCoachNarrator.formatVerdict($0) } ?? "Chưa có"
        let tacticsLines = [
            facts.inCheck ? "Đang bị chiếu" : nil,
            facts.hangingFriendlyPieces.isEmpty ? nil : "Quân nhà treo: \(facts.hangingFriendlyPieces.joined(separator: ", "))",
            facts.hangingEnemyPieces.isEmpty ? nil : "Quân địch treo: \(facts.hangingEnemyPieces.joined(separator: ", "))",
            facts.passedPawnsFriendly.isEmpty ? nil : "Tốt thông nhà: \(facts.passedPawnsFriendly.joined(separator: ", "))",
            facts.uncastledInOpenCenter ? "Vua chưa nhập thành khi trung lộ mở" : nil
        ].compactMap { $0 }.joined(separator: "; ")

        let historyChat = recentMessages.suffix(4).map { msg in
            let role = msg.isUser ? "Người chơi" : "Trợ lý"
            return "\(role): \(msg.text)"
        }.joined(separator: "\n")

        let prompt = """
        Bạn là Đại kiện tướng Cờ Vua, trả lời súc tích, thực tế bằng tiếng Việt (tối đa 5 câu).
        Phe của người chơi: \(playerLabel)
        Lượt hiện tại: \(turnLabel)
        FEN hiện tại: \(fen)
        Khai cuộc: \(openingName)
        Lịch sử nước đi (SAN): \(sanHistory.joined(separator: " "))
        Đánh giá engine (depth \(depth)): \(evalText)
        Đánh giá nước vừa đi: \(verdictText)
        Chiến thuật Bitboard: \(tacticsLines.isEmpty ? "Bình thường" : tacticsLines)
        \(turnInstruction)
        \(historyChat.isEmpty ? "" : "Ngữ cảnh hội thoại gần đây:\n\(historyChat)\n")Câu hỏi của người chơi: \(question)
        """

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        request.timeoutInterval = 10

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
