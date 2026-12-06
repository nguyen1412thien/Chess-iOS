import SwiftUI

struct PvPLobbySheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var playerName = "Kỳ thủ"
    @State private var roomCode = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    let onJoined: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin người chơi") {
                    TextField("Tên hiển thị", text: $playerName)
                }

                Section("Tạo phòng mới") {
                    Button {
                        Task { await createRoom() }
                    } label: {
                        Label("Tạo phòng trực tuyến", systemImage: "plus.circle.fill")
                    }
                    .disabled(isLoading)
                }

                Section("Tham gia phòng") {
                    TextField("Nhập mã phòng", text: $roomCode)
                        .textInputAutocapitalization(.characters)
                    Button {
                        Task { await joinRoom() }
                    } label: {
                        Label("Vào phòng", systemImage: "arrow.right.circle.fill")
                    }
                    .disabled(isLoading || roomCode.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                if isLoading {
                    Section {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Đang kết nối máy chủ PvP...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Phòng trực tuyến")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func createRoom() async {
        isLoading = true
        errorMessage = nil
        do {
            let room = try await PvPService.shared.createRoom(playerName: playerName)
            vm.enterPvpRoom(room, localSide: .white)
            dismiss()
            onJoined()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func joinRoom() async {
        isLoading = true
        errorMessage = nil
        do {
            let room = try await PvPService.shared.joinRoom(code: roomCode, playerName: playerName)
            vm.enterPvpRoom(room, localSide: .black)
            dismiss()
            onJoined()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
