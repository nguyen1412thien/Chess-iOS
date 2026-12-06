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

actor PvPService {
    static let shared = PvPService()

    var baseURL: String = "https://chess-pvp.example.com/api"

    func createRoom(playerName: String) async throws -> PvPRoom {
        guard let url = URL(string: "\(baseURL)/rooms") else { throw PvPError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 8
        req.httpBody = try? JSONEncoder().encode(["playerName": playerName])

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw PvPError.serverUnavailable
            }
            return try JSONDecoder().decode(PvPRoom.self, from: data)
        } catch let err as PvPError {
            throw err
        } catch {
            throw PvPError.serverUnavailable
        }
    }

    func joinRoom(code: String, playerName: String) async throws -> PvPRoom {
        guard let url = URL(string: "\(baseURL)/rooms/\(code)/join") else { throw PvPError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 8
        req.httpBody = try? JSONEncoder().encode(["playerName": playerName])

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw PvPError.serverUnavailable
            }
            return try JSONDecoder().decode(PvPRoom.self, from: data)
        } catch let err as PvPError {
            throw err
        } catch {
            throw PvPError.serverUnavailable
        }
    }
}
