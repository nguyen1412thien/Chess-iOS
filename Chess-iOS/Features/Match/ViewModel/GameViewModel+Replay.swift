import Foundation

extension GameViewModel {
    func undoLastMove() {
        guard canUndoMove else { return }
        let steps = (mode == .ai && state.turn == playerSide) ? 2 : 1
        guard history.count >= steps else { return }

        var poppedMoves: [Move] = []
        for _ in 0..<steps {
            if let last = history.popLast() {
                poppedMoves.append(last.move)
            }
            if stateHistory.count > 1 {
                let removed = stateHistory.removeLast()
                let key = ChessEngine.repetitionKey(for: removed)
                if let count = positionCounts[key], count > 1 {
                    positionCounts[key] = count - 1
                } else {
                    positionCounts.removeValue(forKey: key)
                }
            }
        }

        state = stateHistory.last ?? .initial
        outcome = .ongoing
        selectedSquare = nil
        legalMovesForSelected = []
        coachHighlightMove = nil

        undoMoves = poppedMoves
        undoMoveAudioID += 1
    }

    func jumpToReplay(_ index: Int?) {
        stopAutoReplay()
        guard let index else {
            replayIndex = nil
            return
        }
        let clamped = min(max(0, index), history.count)
        replayIndex = clamped
    }

    func stepReplay(_ delta: Int) {
        let current = replayIndex ?? history.count
        let next = min(max(0, current + delta), history.count)
        if next == history.count && !gameOver {
            replayIndex = nil
        } else {
            replayIndex = next
        }
        SoundManager.shared.playSoftMove()
    }

    func toggleAutoReplay() {
        if isAutoReplaying {
            stopAutoReplay()
            return
        }
        if replayIndex == nil || replayIndex == history.count {
            replayIndex = 0
        }
        isAutoReplaying = true
        autoReplayTask = Task {
            while !Task.isCancelled && isAutoReplaying {
                try? await Task.sleep(for: .milliseconds(850))
                guard !Task.isCancelled else { break }
                let current = replayIndex ?? 0
                if current >= history.count {
                    stopAutoReplay()
                    break
                }
                replayIndex = current + 1
                SoundManager.shared.playSoftMove()
            }
        }
    }

    func stopAutoReplay() {
        autoReplayTask?.cancel()
        autoReplayTask = nil
        isAutoReplaying = false
    }
}
