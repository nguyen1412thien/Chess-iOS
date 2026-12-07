import Foundation

enum PvPError: LocalizedError, Sendable {
    case invalidURL
    case serverUnavailable
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "Địa chỉ máy chủ PvP không hợp lệ."
        case .serverUnavailable:
            "Không thể kết nối máy chủ PvP. Vui lòng thử lại sau."
        case .serverError(let msg):
            msg
        }
    }
}

private struct PvPAPIErrorPayload: Codable {
    let error: String?
    let message: String?
}

private struct PvPMoveResponse: Codable {
    let room: PvPRoom
}

private struct PvPRematchResponse: Codable {
    let room: PvPRoom
}

actor PvPService {
    static let shared = PvPService()

    var baseURL: String = "https://chess-server-40aq.onrender.com/api"
    var wsBaseURL: String = "wss://chess-server-40aq.onrender.com/ws"

    private var wsTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var isManuallyDisconnected = false

    // MARK: - REST API

    func createRoom(
        playerName: String,
        hostSide: String = "random",
        gameTimeSeconds: Int = 600,
        moveTimeoutSeconds: Int = 60
    ) async throws -> PvPRoom {
        let trimmed = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload: [String: Any] = [
            "playerName": trimmed.isEmpty ? "Kỳ thủ" : trimmed,
            "hostSide": hostSide,
            "gameTimeSeconds": gameTimeSeconds,
            "moveTimeoutSeconds": moveTimeoutSeconds
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await requestJSON(path: "/rooms", method: "POST", body: body, decodeAs: PvPRoom.self)
    }

    func joinRoom(code: String, playerName: String) async throws -> PvPRoom {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let trimmedName = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = try JSONEncoder().encode(["playerName": trimmedName.isEmpty ? "Kỳ thủ" : trimmedName])
        return try await requestJSON(
            path: "/rooms/\(normalizedCode)/join",
            method: "POST",
            body: body,
            decodeAs: PvPRoom.self
        )
    }

    func fetchRoom(code: String, token: String) async throws -> PvPRoom {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return try await requestJSON(
            path: "/rooms/\(normalizedCode)",
            method: "GET",
            token: token,
            decodeAs: PvPRoom.self
        )
    }

    func sendMove(code: String, token: String, uci: String) async throws -> PvPRoom {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let body = try JSONEncoder().encode(["token": token, "uci": uci])
        let resp = try await requestJSON(
            path: "/rooms/\(normalizedCode)/moves",
            method: "POST",
            body: body,
            token: token,
            decodeAs: PvPMoveResponse.self
        )
        return resp.room
    }

    func resign(code: String, token: String) async throws -> PvPRoom {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let body = try JSONEncoder().encode(["token": token])
        return try await requestJSON(
            path: "/rooms/\(normalizedCode)/resign",
            method: "POST",
            body: body,
            token: token,
            decodeAs: PvPRoom.self
        )
    }

    func rematch(code: String, token: String, action: String, swapSides: Bool = false) async throws -> PvPRoom {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let payload: [String: Any] = ["token": token, "action": action, "swapSides": swapSides]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let resp = try await requestJSON(
            path: "/rooms/\(normalizedCode)/rematch",
            method: "POST",
            body: body,
            token: token,
            decodeAs: PvPRematchResponse.self
        )
        return resp.room
    }

    func sendChat(code: String, token: String, text: String) async throws -> PvPChatMessage {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let body = try JSONEncoder().encode(["token": token, "text": text])
        return try await requestJSON(
            path: "/rooms/\(normalizedCode)/chat",
            method: "POST",
            body: body,
            token: token,
            decodeAs: PvPChatMessage.self
        )
    }

    // MARK: - WebSocket Real-Time

    func connect(code: String, token: String) -> AsyncStream<PvPServerEvent> {
        disconnect()
        isManuallyDisconnected = false

        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        return AsyncStream { continuation in
            let task = Task {
                var attempt = 0
                while !Task.isCancelled && !self.isManuallyDisconnected {
                    guard let wsURL = URL(string: "\(self.wsBaseURL)/rooms/\(normalizedCode)?token=\(token)") else {
                        continuation.yield(.serverError(code: "INVALID_URL", message: "URL WebSocket không hợp lệ."))
                        break
                    }

                    let socket = URLSession.shared.webSocketTask(with: wsURL)
                    self.setActiveSocket(socket)
                    socket.resume()
                    continuation.yield(.connected)

                    self.startPingLoop(for: socket)

                    var receivedAnyMessage = false
                    while !Task.isCancelled && !self.isManuallyDisconnected {
                        do {
                            let msg = try await socket.receive()
                            receivedAnyMessage = true
                            attempt = 0

                            let data: Data?
                            switch msg {
                            case .string(let text):
                                data = text.data(using: .utf8)
                            case .data(let raw):
                                data = raw
                            @unknown default:
                                data = nil
                            }

                            if let data, let envelope = try? JSONDecoder().decode(PvPServerEnvelope.self, from: data) {
                                if let event = self.mapEnvelope(envelope) {
                                    continuation.yield(event)
                                }
                            }
                        } catch {
                            break
                        }
                    }

                    self.stopPingLoop()
                    socket.cancel(with: .goingAway, reason: nil)
                    self.clearActiveSocketIfMatching(socket)

                    if Task.isCancelled || self.isManuallyDisconnected {
                        break
                    }

                    continuation.yield(.disconnected)
                    attempt = receivedAnyMessage ? 1 : attempt + 1
                    let delaySeconds = min(5.0, Double(attempt) * 1.0)
                    try? await Task.sleep(for: .seconds(delaySeconds))
                }
                continuation.finish()
            }

            receiveTask = task
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    func disconnect() {
        isManuallyDisconnected = true
        receiveTask?.cancel()
        receiveTask = nil
        pingTask?.cancel()
        pingTask = nil
        wsTask?.cancel(with: .normalClosure, reason: nil)
        wsTask = nil
    }

    func sendWS(_ payload: [String: Any]) async -> Bool {
        guard let wsTask,
              wsTask.state == .running,
              let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8)
        else {
            return false
        }

        do {
            try await wsTask.send(.string(text))
            return true
        } catch {
            return false
        }
    }

    private func setActiveSocket(_ socket: URLSessionWebSocketTask) {
        wsTask = socket
    }

    private func clearActiveSocketIfMatching(_ socket: URLSessionWebSocketTask) {
        if wsTask === socket {
            wsTask = nil
        }
    }

    private func startPingLoop(for socket: URLSessionWebSocketTask) {
        pingTask?.cancel()
        pingTask = Task {
            while !Task.isCancelled && !isManuallyDisconnected {
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled, !isManuallyDisconnected, wsTask === socket else { break }
                socket.sendPing { _ in }
            }
        }
    }

    private func stopPingLoop() {
        pingTask?.cancel()
        pingTask = nil
    }

    private func mapEnvelope(_ env: PvPServerEnvelope) -> PvPServerEvent? {
        switch env.type {
        case "room_state":
            return env.room.map { .roomState($0) }
        case "player_joined":
            return env.room.map { .playerJoined($0) }
        case "move_made":
            return env.room.map { .moveMade($0) }
        case "game_over":
            return env.room.map { .gameOver($0) }
        case "rematch_updated":
            return env.room.map { .rematchUpdated($0, restarted: env.rematch?.restarted ?? false) }
        case "countdown_finished":
            return env.room.map { .countdownFinished($0) }
        case "chat_message":
            return env.message.map { .chatMessage($0) }
        case "error":
            return .serverError(code: env.code, message: env.errorMessage ?? "Lỗi từ máy chủ.")
        default:
            return nil
        }
    }

    private func requestJSON<T: Decodable>(
        path: String,
        method: String,
        body: Data? = nil,
        token: String? = nil,
        decodeAs type: T.Type
    ) async throws -> T {
        guard let url = URL(string: "\(baseURL)\(path)") else { throw PvPError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 20
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body
        }
        if let token, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "X-Player-Token")
        }

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                throw PvPError.serverUnavailable
            }
            if !(200..<300).contains(http.statusCode) {
                if let apiErr = try? JSONDecoder().decode(PvPAPIErrorPayload.self, from: data),
                   let msg = apiErr.message, !msg.isEmpty {
                    throw PvPError.serverError(msg)
                }
                throw PvPError.serverUnavailable
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch let err as PvPError {
            throw err
        } catch {
            throw PvPError.serverUnavailable
        }
    }
}
