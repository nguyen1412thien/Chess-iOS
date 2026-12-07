import Foundation

extension GameViewModel {
    private var savesFileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("chess_saved_games.json")
    }

    func loadSavedGames() -> [SavedGame] {
        guard let data = try? Data(contentsOf: savesFileURL),
              let decoded = try? JSONDecoder().decode([SavedGame].self, from: data)
        else { return [] }
        return decoded.sorted { $0.date > $1.date }
    }

    func saveCurrentGame(customTitle: String? = nil) {
        var existing = loadSavedGames()
        let modeText = mode == .ai ? "Đấu Máy (\(aiLevel.shortTitle))" : (mode == .local ? "2 Người" : "Trực Tuyến")
        let title = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? customTitle!
            : "\(modeText) • \(history.count) nước"

        let saved = SavedGame(
            title: title,
            mode: mode,
            aiLevel: aiLevel,
            playerSide: playerSide,
            fen: ChessEngine.toFEN(state),
            uciMoves: history.map(\.move.uci),
            openingName: openingName
        )
        existing.insert(saved, at: 0)
        persistSavedGames(existing)
    }

    func deleteSavedGame(id: UUID) {
        let updated = loadSavedGames().filter { $0.id != id }
        persistSavedGames(updated)
    }

    func loadSavedGame(_ saved: SavedGame) {
        if mode == .pvp { leavePvpRoom() }
        hasActiveMatch = true
        aiTask?.cancel()
        aiTask = nil
        isAIThinking = false
        stopAutoReplay()

        mode = saved.mode == .pvp ? .local : saved.mode
        aiLevel = saved.aiLevel
        playerSide = saved.playerSide

        var rebuiltState: ChessState = .initial
        var rebuiltStates: [ChessState] = [.initial]
        var rebuiltHistory: [MoveRecord] = []
        var counts: [String: Int] = [ChessEngine.repetitionKey(for: .initial): 1]

        var replaySucceeded = true
        for uci in saved.uciMoves {
            guard let move = Move(uci: uci),
                  let next = ChessEngine.apply(move, to: rebuiltState)
            else {
                replaySucceeded = false
                break
            }
            let record = ChessEngine.makeRecord(for: move, in: rebuiltState)
            rebuiltState = next
            rebuiltStates.append(next)
            rebuiltHistory.append(record)
            let key = ChessEngine.repetitionKey(for: next)
            counts[key, default: 0] += 1
        }

        if replaySucceeded {
            state = rebuiltState
            stateHistory = rebuiltStates
            history = rebuiltHistory
            positionCounts = counts
        } else if let fenState = ChessEngine.fromFEN(saved.fen) {
            state = fenState
            stateHistory = [fenState]
            history = []
            positionCounts = [ChessEngine.repetitionKey(for: fenState): 1]
        }

        outcome = ChessEngine.outcome(for: state, positionCounts: positionCounts)
        selectedSquare = nil
        legalMovesForSelected = []
        pendingPromotionMove = nil
        coachHighlightMove = nil
        replayIndex = nil
        isBoardFlipped = (mode == .ai && playerSide == .black)
        openingAnimationID += 1
        SoundManager.shared.playGameStart()
        triggerAIIfNeeded()
    }

    private func persistSavedGames(_ games: [SavedGame]) {
        guard let data = try? JSONEncoder().encode(games) else { return }
        try? data.write(to: savesFileURL, options: .atomic)
    }
}
