import Foundation

extension GameViewModel {
    func startMatchClock() {
        stopMatchClock()
        clockTask = Task {
            while !Task.isCancelled && mode == .pvp && !gameOver {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, mode == .pvp, !gameOver else { break }
                // Clock only ticks once both players are in the room
                guard pvpRoom?.isBothPlayersJoined == true else { continue }
                guard pvpCountdownSeconds == nil && pvpRoom?.isCountdownActive != true else { continue }

                if pvpGameTimeSeconds > 0 {
                    if state.turn == .white {
                        whiteRemainingSeconds = max(0, whiteRemainingSeconds - 1)
                        if whiteRemainingSeconds == 0 {
                            outcome = .timeout(winner: .black)
                            handleGameOver()
                            break
                        }
                    } else {
                        blackRemainingSeconds = max(0, blackRemainingSeconds - 1)
                        if blackRemainingSeconds == 0 {
                            outcome = .timeout(winner: .white)
                            handleGameOver()
                            break
                        }
                    }
                }

                if pvpMoveTimeoutSeconds > 0 {
                    pvpMoveRemainingSeconds = max(0, pvpMoveRemainingSeconds - 1)
                    if pvpMoveRemainingSeconds == 0 {
                        outcome = .timeout(winner: state.turn.opposite)
                        handleGameOver()
                        break
                    }
                }
            }
        }
    }

    func stopMatchClock() {
        clockTask?.cancel()
        clockTask = nil
    }
}
