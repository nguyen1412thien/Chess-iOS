import Foundation

extension GameViewModel {
    var turn: Side { state.turn }
    var gameOver: Bool { outcome.isGameOver }
    var winner: Side? { outcome.winner }
    var gameOverReason: String { outcome.reasonText }

    var inCheckSide: Side? {
        guard !gameOver else { return nil }
        return ChessEngine.isInCheck(side: state.turn, in: state) ? state.turn : nil
    }

    var displayedState: ChessState {
        if let idx = replayIndex, stateHistory.indices.contains(idx) {
            return stateHistory[idx]
        }
        return state
    }

    var displayedLastMove: Move? {
        if let idx = replayIndex {
            return idx > 0 && idx - 1 < history.count ? history[idx - 1].move : nil
        }
        return history.last?.move
    }

    var openingName: String {
        ChessAI.detectOpening(history: history)
    }

    var statusText: String {
        if gameOver {
            if let winner {
                return "\(winner.displayName) thắng • \(gameOverReason)"
            }
            return "Hòa cờ • \(gameOverReason)"
        }
        if mode == .pvp && pvpRoom?.isBothPlayersJoined != true {
            return "Đang chờ đối thủ vào phòng..."
        }
        if mode == .pvp, let sec = pvpCountdownSeconds {
            return "Trận đấu bắt đầu sau \(sec)s..."
        }
        if mode == .ai && isAIThinking {
            return "Máy đang suy nghĩ..."
        }
        if let checkSide = inCheckSide {
            return "\(checkSide.displayName) đang bị chiếu!"
        }
        return "Lượt \(state.turn.displayName) đi"
    }

    var canUndoMove: Bool {
        guard mode != .pvp, replayIndex == nil, !isAIThinking else { return false }
        if mode == .ai {
            let minMoves = playerSide == .white ? 2 : 1
            return history.count >= minMoves
        }
        return !history.isEmpty
    }

    func canHumanInteract() -> Bool {
        guard !gameOver, replayIndex == nil, pendingPromotionMove == nil else { return false }
        switch mode {
        case .local:
            return true
        case .ai:
            return state.turn == playerSide && !isAIThinking
        case .pvp:
            return pvpRoom?.isBothPlayersJoined == true
                && pvpCountdownSeconds == nil
                && pvpRoom?.isCountdownActive != true
                && state.turn == pvpLocalSide
        }
    }

    func startNewGame(mode: GameMode? = nil, preferredSide: Side? = nil) {
        let targetMode = mode ?? self.mode
        if self.mode == .pvp && targetMode != .pvp {
            leavePvpRoom()
        }
        hasActiveMatch = true
        aiTask?.cancel()
        aiTask = nil
        isAIThinking = false
        autoReplayTask?.cancel()
        autoReplayTask = nil
        isAutoReplaying = false

        if let mode { self.mode = mode }
        if let preferredSide {
            self.playerSide = preferredSide
        } else if self.mode == .ai {
            self.playerSide = preferredAISide ?? (Bool.random() ? .white : .black)
        } else {
            self.playerSide = .white
        }

        state = .initial
        stateHistory = [.initial]
        history = []
        positionCounts = [ChessEngine.repetitionKey(for: .initial): 1]
        outcome = .ongoing
        selectedSquare = nil
        legalMovesForSelected = []
        pendingPromotionMove = nil
        coachHighlightMove = nil
        replayIndex = nil
        isBoardFlipped = (self.mode == .ai && self.playerSide == .black)
        openingAnimationID += 1
        SoundManager.shared.playGameStart()

        triggerAIIfNeeded()
    }

    func flipBoard() {
        isBoardFlipped.toggle()
        SoundManager.shared.selectionChanged()
    }

    func clearSelection() {
        selectedSquare = nil
        legalMovesForSelected = []
    }

    func handleSquareTap(_ square: Square) {
        guard canHumanInteract() else { return }

        if let selected = selectedSquare {
            if selected == square {
                clearSelection()
                return
            }
            let matching = legalMovesForSelected.filter { $0.to == square }
            if !matching.isEmpty {
                attemptUserMove(candidates: matching)
                return
            }
        }

        if let piece = state[square], piece.side == state.turn {
            selectedSquare = square
            legalMovesForSelected = ChessEngine.legalMoves(from: square, in: state)
            SoundManager.shared.playSelect()
        } else {
            if selectedSquare != nil {
                SoundManager.shared.playInvalidMove()
            }
            clearSelection()
        }
    }

    func handlePieceDrag(from: Square, to: Square) {
        guard canHumanInteract() else { return }
        let legal = ChessEngine.legalMoves(from: from, in: state).filter { $0.to == to }
        if !legal.isEmpty {
            attemptUserMove(candidates: legal)
        } else {
            SoundManager.shared.playInvalidMove()
            clearSelection()
        }
    }

    private func attemptUserMove(candidates: [Move]) {
        if candidates.count > 1 && candidates.allSatisfy({ $0.promotion != nil }) {
            pendingPromotionMove = candidates[0]
            return
        }
        if let move = candidates.first {
            executeMove(move)
        }
    }

    func completePromotion(with kind: PieceKind) {
        guard let base = pendingPromotionMove else { return }
        pendingPromotionMove = nil
        let move = Move(from: base.from, to: base.to, promotion: kind)
        executeMove(move)
    }

    func cancelPromotion() {
        pendingPromotionMove = nil
        clearSelection()
    }

    func executeMove(_ move: Move) {
        guard let nextState = ChessEngine.apply(move, to: state) else { return }
        let record = ChessEngine.makeRecord(for: move, in: state)

        state = nextState
        stateHistory.append(nextState)
        history.append(record)

        let key = ChessEngine.repetitionKey(for: nextState)
        positionCounts[key, default: 0] += 1

        selectedSquare = nil
        legalMovesForSelected = []
        coachHighlightMove = nil

        moveAudioID += 1
        moveIsCheck = record.isCheck
        pendingMoveSound = (moveAudioID, record.captured != nil, record.isCheck)

        outcome = ChessEngine.outcome(for: nextState, positionCounts: positionCounts)
        if mode == .pvp {
            if pvpMoveTimeoutSeconds > 0 {
                pvpMoveRemainingSeconds = pvpMoveTimeoutSeconds
            }
            sendPvpMove(move)
        }
        if outcome.isGameOver {
            handleGameOver()
        } else {
            triggerAIIfNeeded()
        }
    }

    func resign() {
        guard !gameOver else { return }
        aiTask?.cancel()
        aiTask = nil
        isAIThinking = false

        let loser: Side = mode == .local ? state.turn : (mode == .pvp ? (pvpLocalSide ?? state.turn) : playerSide)
        outcome = .resignation(winner: loser.opposite)
        if mode == .pvp {
            sendPvpResign()
        }
        handleGameOver()
    }

    func handleGameOver() {
        if mode == .ai {
            if outcome.winner == playerSide {
                winStreak += 1
            } else if outcome.winner != nil {
                winStreak = 0
            }
        }
        let winFlag: Bool? = outcome.winner.map { $0 == playerSide }
        SoundManager.shared.playGameOver(win: winFlag)
    }

    func playMoveAudio(id: Int) {
        guard let pending = pendingMoveSound, pending.id == id else { return }
        pendingMoveSound = nil
        if pending.isCapture {
            SoundManager.shared.playCapture(isCheck: pending.isCheck)
        } else {
            SoundManager.shared.playMove(isCheck: pending.isCheck)
        }
        if pending.isCheck && !gameOver {
            SoundManager.shared.playCheck()
        }
    }

    func playUndoMoveAudio(id: Int) {
        SoundManager.shared.playSoftMove()
    }

    func triggerAIIfNeeded() {
        guard mode == .ai, !gameOver, state.turn != playerSide else { return }
        isAIThinking = true
        let snapshotState = state
        let snapshotHistory = history
        let level = aiLevel

        aiTask = Task {
            let start = ContinuousClock.now
            let move = await ChessAI.bestMove(in: snapshotState, history: snapshotHistory, level: level)
            let minThinkingDelay: Duration = .milliseconds(650)
            let elapsed = start.duration(to: .now)
            if elapsed < minThinkingDelay {
                try? await Task.sleep(for: minThinkingDelay - elapsed)
            }
            guard !Task.isCancelled else { return }
            self.isAIThinking = false
            if let move {
                self.executeMove(move)
            }
        }
    }
}
