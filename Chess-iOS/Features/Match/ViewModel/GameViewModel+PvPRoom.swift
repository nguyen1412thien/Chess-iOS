import Foundation

extension GameViewModel {
    func enterPvpRoom(_ room: PvPRoom, localSide: Side) {
        if pvpRoom != nil {
            leavePvpRoom()
        }
        let resolvedSide = room.localSide ?? localSide
        hasActiveMatch = true
        pvpRoom = room
        pvpToken = room.playerToken
        pvpLocalSide = resolvedSide
        pvpChatMessages = room.chat ?? []
        pvpTimeline = pvpChatMessages.map { msg in
            ChatMessage(
                sender: msg.senderSide == resolvedSide ? .user : .opponent,
                senderName: msg.senderName,
                text: msg.text,
                isPrivateCoach: false,
                serverMessageID: msg.id
            )
        }
        isCoachThinking = false
        unreadChatCount = 0
        pvpMoveError = nil
        pvpRematchError = nil
        pvpRematchNotice = nil
        isSendingRematch = false
        pvpGameTimeSeconds = room.gameTimeSeconds ?? 600
        pvpMoveTimeoutSeconds = room.moveTimeoutSeconds ?? 0
        pvpMoveRemainingSeconds = room.moveRemainingSeconds ?? pvpMoveTimeoutSeconds
        whiteRemainingSeconds = room.whiteRemainingSeconds ?? pvpGameTimeSeconds
        blackRemainingSeconds = room.blackRemainingSeconds ?? pvpGameTimeSeconds

        startNewGame(mode: .pvp, preferredSide: resolvedSide)
        isBoardFlipped = (resolvedSide == .black)
        applyPvPRoomSnapshot(room, isInitialSync: true)
        startMatchClock()
        startPvpWebSocketSync(code: room.code, token: room.playerToken ?? "")
    }

    func leavePvpRoom() {
        stopMatchClock()
        pvpCountdownTask?.cancel()
        pvpCountdownTask = nil
        pvpCountdownSeconds = nil
        pvpServerOffsetMs = 0
        pvpSyncTask?.cancel()
        pvpSyncTask = nil
        hasActiveMatch = false
        pvpRoom = nil
        pvpToken = nil
        pvpLocalSide = nil
        pvpChatMessages = []
        pvpTimeline = []
        isCoachThinking = false
        unreadChatCount = 0
        pvpMoveError = nil
        pvpRematchError = nil
        pvpRematchNotice = nil
        isSendingRematch = false
        Task {
            await PvPService.shared.disconnect()
        }
    }

    private func startPvpWebSocketSync(code: String, token: String) {
        pvpSyncTask?.cancel()
        guard !token.isEmpty else { return }

        pvpSyncTask = Task {
            let stream = await PvPService.shared.connect(code: code, token: token)
            for await event in stream {
                guard !Task.isCancelled, self.mode == .pvp else { break }
                switch event {
                case .connected:
                    self.pvpMoveError = nil
                case .roomState(let room):
                    self.applyPvPRoomSnapshot(room)
                case .playerJoined(let room):
                    self.applyPvPRoomSnapshot(room)
                    if room.status != "countdown" {
                        SoundManager.shared.playGameStart()
                    }
                case .moveMade(let room):
                    self.applyPvPRoomSnapshot(room)
                case .gameOver(let room):
                    self.applyPvPRoomSnapshot(room)
                case .rematchUpdated(let room, let restarted):
                    self.applyPvPRoomSnapshot(room, forceResetOnRematch: restarted)
                case .countdownFinished(let room):
                    self.applyPvPRoomSnapshot(room)
                    SoundManager.shared.playGameStart()
                case .chatMessage(let msg):
                    self.appendPvpChatMessage(msg)
                case .serverError(_, let message):
                    self.pvpMoveError = message
                    await self.resyncPvpRoomFromServer()
                case .disconnected:
                    break
                }
            }
        }
    }

    func resyncPvpRoomFromServer() async {
        guard let code = pvpRoom?.code, let token = pvpToken else { return }
        if let fresh = try? await PvPService.shared.fetchRoom(code: code, token: token) {
            applyPvPRoomSnapshot(fresh)
        }
    }

    func applyPvPRoomSnapshot(_ room: PvPRoom, isInitialSync: Bool = false, forceResetOnRematch: Bool = false) {
        let previousSide = pvpLocalSide
        pvpRoom = room

        if let serverTimeMs = room.serverTimeMs {
            pvpServerOffsetMs = serverTimeMs - Date().timeIntervalSince1970 * 1000
        }
        syncPvpCountdown(from: room)

        if let side = room.localSide {
            pvpLocalSide = side
            playerSide = side
            if previousSide != side || isInitialSync || forceResetOnRematch {
                isBoardFlipped = (side == .black)
            }
        }

        if let gameSec = room.gameTimeSeconds {
            pvpGameTimeSeconds = gameSec
        }
        if let moveTimeoutSec = room.moveTimeoutSeconds {
            pvpMoveTimeoutSeconds = moveTimeoutSec
        }
        if let moveRemSec = room.moveRemainingSeconds {
            pvpMoveRemainingSeconds = moveRemSec
        } else if pvpMoveTimeoutSeconds > 0 {
            pvpMoveRemainingSeconds = pvpMoveTimeoutSeconds
        }
        if let whiteSec = room.whiteRemainingSeconds {
            whiteRemainingSeconds = whiteSec
        }
        if let blackSec = room.blackRemainingSeconds {
            blackRemainingSeconds = blackSec
        }

        // Handle rematch restart (server cleared moves)
        let serverMoves = room.moves ?? []
        if forceResetOnRematch || (serverMoves.isEmpty && !history.isEmpty && room.outcome == nil) {
            startNewGame(mode: .pvp, preferredSide: pvpLocalSide ?? .white)
            isBoardFlipped = (pvpLocalSide == .black)
            pvpRematchError = nil
            pvpRematchNotice = nil
            isSendingRematch = false
            startMatchClock()
        }

        // Apply any moves from server that we don't have locally yet
        if serverMoves.count > history.count {
            for idx in history.count..<serverMoves.count {
                let serverMove = serverMoves[idx]
                if let move = Move(uci: serverMove.uci) {
                    applyRemoteMove(move)
                }
            }
        }

        // Sync server outcome (resignation, timeout, etc.)
        if let serverOutcome = room.outcome {
            let mapped = serverOutcome.toGameOutcome()
            if mapped != .ongoing && !gameOver {
                outcome = mapped
                handleGameOver()
            }
        }

        // Sync chat history if needed
        if let serverChat = room.chat {
            for msg in serverChat {
                appendPvpChatMessage(msg, countUnread: !isInitialSync)
            }
        }

        // Update rematch notice
        if let offer = room.rematchOffer {
            if offer.fromSide == pvpLocalSide {
                pvpRematchNotice = "Đã gửi lời mời đấu lại. Đang chờ đối thủ..."
            } else {
                pvpRematchNotice = offer.swapSides
                    ? "Đối thủ mời đấu lại (Đổi phe)."
                    : "Đối thủ mời đấu lại."
            }
        } else {
            pvpRematchNotice = nil
        }
    }

    private func syncPvpCountdown(from room: PvPRoom) {
        pvpCountdownTask?.cancel()
        pvpCountdownTask = nil

        if room.status == "countdown", let endsAtMs = room.countdownEndsAtMs {
            let computeRemaining: () -> Int? = { [weak self] in
                guard let self else { return nil }
                let nowServerMs = Date().timeIntervalSince1970 * 1000 + self.pvpServerOffsetMs
                let remainingMs = endsAtMs - nowServerMs
                guard remainingMs > 0 else { return nil }
                return min(5, max(1, Int(ceil(remainingMs / 1000.0))))
            }

            pvpCountdownSeconds = computeRemaining()

            pvpCountdownTask = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(100))
                    guard !Task.isCancelled else { break }
                    let remaining = computeRemaining()
                    self.pvpCountdownSeconds = remaining
                    if remaining == nil {
                        break
                    }
                }
            }
        } else {
            pvpCountdownSeconds = nil
        }
    }

    func applyRemoteMove(_ move: Move) {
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
        if pvpMoveTimeoutSeconds > 0 {
            pvpMoveRemainingSeconds = pvpMoveTimeoutSeconds
        }

        outcome = ChessEngine.outcome(for: nextState, positionCounts: positionCounts)
        if outcome.isGameOver {
            handleGameOver()
        }
    }

    func sendPvpMove(_ move: Move) {
        guard let code = pvpRoom?.code, let token = pvpToken else { return }
        pvpMoveError = nil
        let uci = move.uci

        Task {
            let sentViaWS = await PvPService.shared.sendWS(["type": "move", "uci": uci])
            if !sentViaWS {
                do {
                    let updated = try await PvPService.shared.sendMove(code: code, token: token, uci: uci)
                    self.applyPvPRoomSnapshot(updated)
                } catch {
                    self.pvpMoveError = error.localizedDescription
                    await self.resyncPvpRoomFromServer()
                }
            }
        }
    }

    func sendPvpResign() {
        guard let code = pvpRoom?.code, let token = pvpToken else { return }
        Task {
            let sentViaWS = await PvPService.shared.sendWS(["type": "resign"])
            if !sentViaWS {
                if let updated = try? await PvPService.shared.resign(code: code, token: token) {
                    self.applyPvPRoomSnapshot(updated)
                }
            }
        }
    }

    func sendPvpRematchOffer(swapSides: Bool) {
        guard let code = pvpRoom?.code, let token = pvpToken else { return }
        isSendingRematch = true
        pvpRematchError = nil

        Task {
            let sentViaWS = await PvPService.shared.sendWS([
                "type": "rematch",
                "action": "offer",
                "swapSides": swapSides
            ])
            if !sentViaWS {
                do {
                    let updated = try await PvPService.shared.rematch(
                        code: code,
                        token: token,
                        action: "offer",
                        swapSides: swapSides
                    )
                    self.applyPvPRoomSnapshot(updated)
                } catch {
                    self.pvpRematchError = error.localizedDescription
                }
            }
            self.isSendingRematch = false
        }
    }

    func respondPvpRematch(accept: Bool) {
        guard let code = pvpRoom?.code, let token = pvpToken else { return }
        isSendingRematch = true
        pvpRematchError = nil
        let action = accept ? "accept" : "decline"

        Task {
            let sentViaWS = await PvPService.shared.sendWS([
                "type": "rematch",
                "action": action
            ])
            if !sentViaWS {
                do {
                    let updated = try await PvPService.shared.rematch(
                        code: code,
                        token: token,
                        action: action
                    )
                    self.applyPvPRoomSnapshot(updated, forceResetOnRematch: accept)
                } catch {
                    self.pvpRematchError = error.localizedDescription
                }
            }
            self.isSendingRematch = false
        }
    }

    func sendPvpChat(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let code = pvpRoom?.code, let token = pvpToken else { return }

        Task {
            let sentViaWS = await PvPService.shared.sendWS(["type": "chat", "text": trimmed])
            if !sentViaWS {
                if let msg = try? await PvPService.shared.sendChat(code: code, token: token, text: trimmed) {
                    self.appendPvpChatMessage(msg, countUnread: false)
                }
            }
        }
    }

    func appendPvpChatMessage(_ msg: PvPChatMessage, countUnread: Bool = true) {
        guard !pvpChatMessages.contains(where: { $0.id == msg.id }) else { return }
        pvpChatMessages.append(msg)
        if !pvpTimeline.contains(where: { $0.serverMessageID == msg.id }) {
            pvpTimeline.append(
                ChatMessage(
                    sender: msg.senderSide == pvpLocalSide ? .user : .opponent,
                    senderName: msg.senderName,
                    text: msg.text,
                    isPrivateCoach: false,
                    serverMessageID: msg.id
                )
            )
        }
        if countUnread && msg.senderSide != pvpLocalSide {
            SoundManager.shared.playMessageReceived()
            if !isPvpChatOpen {
                unreadChatCount += 1
            }
        }
    }
}
