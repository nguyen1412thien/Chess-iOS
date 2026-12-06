import Foundation

extension GameViewModel {
    func enterPvpRoom(_ room: PvPRoom, localSide: Side) {
        pvpRoom = room
        pvpLocalSide = localSide
        pvpMoveError = nil
        whiteRemainingSeconds = 600
        blackRemainingSeconds = 600
        startNewGame(mode: .pvp, preferredSide: localSide)
        isBoardFlipped = (localSide == .black)
        startMatchClock()
    }

    func leavePvpRoom() {
        stopMatchClock()
        pvpSyncTask?.cancel()
        pvpSyncTask = nil
        pvpRoom = nil
        pvpLocalSide = nil
        pvpMoveError = nil
    }
}
