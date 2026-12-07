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
        let targetSide: Side? = mode == .ai ? playerSide : nil
        let recent = Array(coachMessages.dropLast().suffix(4))

        Task {
            let reply = await ChessCoach.analyze(
                question: trimmed,
                state: snapshotState,
                history: snapshotHistory,
                openingName: opening,
                playerSide: targetSide,
                recentMessages: recent,
                apiKey: key
            )
            self.isCoachThinking = false
            self.coachMessages.append(ChatMessage(isUser: false, text: reply.text, suggestedMove: reply.suggestedMove))
            SoundManager.shared.playMessageReceived()
            if let move = reply.suggestedMove {
                self.coachHighlightMove = move
            }
        }
    }

    func sendPrivateCoachPrompt(_ prompt: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard mode == .pvp, !trimmed.isEmpty, !isCoachThinking else { return }

        pvpTimeline.append(
            ChatMessage(
                sender: .user,
                text: trimmed,
                isPrivateCoach: true
            )
        )
        isCoachThinking = true

        let snapshotState = state
        let snapshotHistory = history
        let opening = openingName
        let key = geminiApiKey
        let roomCodeSnapshot = pvpRoom?.code
        let mySide = pvpLocalSide ?? playerSide
        let recent = Array(pvpTimeline.filter { $0.isPrivateCoach }.dropLast().suffix(4))

        Task {
            let reply = await ChessCoach.analyze(
                question: trimmed,
                state: snapshotState,
                history: snapshotHistory,
                openingName: opening,
                playerSide: mySide,
                recentMessages: recent,
                apiKey: key
            )
            guard self.mode == .pvp, self.pvpRoom?.code == roomCodeSnapshot else { return }
            self.isCoachThinking = false

            let positionUnchanged = (self.state == snapshotState && self.history.count == snapshotHistory.count && !self.gameOver)
            let isMyTurnNow = self.state.turn == (self.pvpLocalSide ?? self.playerSide)
            let currentSuggestion = (positionUnchanged && isMyTurnNow) ? reply.suggestedMove : nil
            if let currentSuggestion {
                self.coachHighlightMove = currentSuggestion
            }

            self.pvpTimeline.append(
                ChatMessage(
                    sender: .coach,
                    senderName: "Trợ lý",
                    text: reply.text,
                    suggestedMove: currentSuggestion,
                    isPrivateCoach: true
                )
            )
            SoundManager.shared.playMessageReceived()
        }
    }

    func highlightSuggestedMove(_ move: Move?) {
        coachHighlightMove = move
    }

    func clearUnreadChat() {
        unreadChatCount = 0
    }
}
