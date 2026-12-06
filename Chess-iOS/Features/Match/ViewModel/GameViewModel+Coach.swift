import Foundation

extension GameViewModel {
    func askCoach(_ prompt: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isCoachThinking else { return }

        coachMessages.append(ChatMessage(isUser: true, text: trimmed))
        isCoachThinking = true

        let snapshotState = state
        let snapshotHistory = history
        let opening = openingName
        let key = geminiApiKey

        Task {
            let reply = await ChessCoach.analyze(
                question: trimmed,
                state: snapshotState,
                history: snapshotHistory,
                openingName: opening,
                apiKey: key
            )
            self.isCoachThinking = false
            self.coachMessages.append(ChatMessage(isUser: false, text: reply.text, suggestedMove: reply.suggestedMove))
            if let move = reply.suggestedMove {
                self.coachHighlightMove = move
            }
        }
    }

    func highlightSuggestedMove(_ move: Move?) {
        coachHighlightMove = move
    }

    func clearUnreadChat() {
        unreadChatCount = 0
    }
}
