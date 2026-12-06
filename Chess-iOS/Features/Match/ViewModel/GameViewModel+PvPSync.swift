import Foundation

extension GameViewModel {
    func startMatchClock() {
        stopMatchClock()
        clockTask = Task {
            while !Task.isCancelled && mode == .pvp && !gameOver {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, mode == .pvp, !gameOver else { break }
                // Clock only ticks once both players are in the room
                guard pvpRoom?.blackName != nil else { continue }
                if state.turn == .white {
                    whiteRemainingSeconds = max(0, whiteRemainingSeconds - 1)
                    if whiteRemainingSeconds == 0 {
                        outcome = .timeout(winner: .black)
                        handleGameOver()
                    }
                } else {
                    blackRemainingSeconds = max(0, blackRemainingSeconds - 1)
                    if blackRemainingSeconds == 0 {
                        outcome = .timeout(winner: .white)
                        handleGameOver()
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
