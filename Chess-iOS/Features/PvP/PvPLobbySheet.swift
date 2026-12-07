import SwiftUI
import UIKit

private enum HostSideOption: String, CaseIterable, Identifiable {
    case random
    case white
    case black

    var id: String { rawValue }

    var title: String {
        switch self {
        case .random: "Ngẫu nhiên"
        case .white: "Trắng"
        case .black: "Đen"
        }
    }
}

struct PvPLobbySheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @AppStorage("pvp_player_name") private var playerName = "Kỳ thủ"
    @State private var roomCode = ""
    @State private var hostSide: HostSideOption = .random
    @State private var gameTimeSeconds = 600
    @State private var moveTimeoutSeconds = 60
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var didCopyCode = false
    @State private var showLeaveConfirmation = false

    let onJoined: () -> Void
    var onLeft: () -> Void = {}

    var body: some View {
        NavigationStack {
            Form {
                if vm.mode == .pvp, let room = vm.pvpRoom {
                    Section("Phòng hiện tại") {
                        HStack {
                            Text("Mã phòng")
                            Spacer()
                            Text(room.code)
                                .font(.title3.monospaced().bold())
                                .textSelection(.enabled)
                        }

                        Button {
                            UIPasteboard.general.string = room.code
                            didCopyCode = true
                        } label: {
                            Label(
                                didCopyCode ? "Đã sao chép" : "Sao chép mã phòng",
                                systemImage: didCopyCode ? "checkmark" : "document.on.document"
                            )
                        }
                        .onChange(of: room.code) { didCopyCode = false }

                        ShareLink(
                            item: "Mời bạn vào phòng Cờ Vua trực tuyến!\nMã phòng: \(room.code)",
                            subject: Text("Mời chơi Cờ Vua trực tuyến")
                        ) {
                            Label("Chia sẻ mã phòng", systemImage: "square.and.arrow.up")
                        }

                        HStack {
                            Text("Phe của bạn")
                            Spacer()
                            Text((vm.pvpLocalSide ?? vm.playerSide).displayName)
                                .fontWeight(.semibold)
                                .foregroundStyle(vm.theme.accentColor)
                        }

                        HStack {
                            Text("Phe Trắng")
                            Spacer()
                            Text(room.whiteName ?? "Đang chờ...")
                                .foregroundStyle(room.whiteName == nil ? .secondary : .primary)
                        }

                        HStack {
                            Text("Phe Đen")
                            Spacer()
                            Text(room.blackName ?? "Đang chờ...")
                                .foregroundStyle(room.blackName == nil ? .secondary : .primary)
                        }

                        HStack {
                            Text("Tổng thời gian")
                            Spacer()
                            Text(formatGameTime(vm.pvpGameTimeSeconds))
                                .foregroundStyle(.secondary)
                        }

                        HStack {
                            Text("Thời gian mỗi nước")
                            Spacer()
                            Text(formatMoveTimeout(vm.pvpMoveTimeoutSeconds))
                                .foregroundStyle(.secondary)
                        }

                        Button("Rời phòng", role: .destructive) {
                            showLeaveConfirmation = true
                        }
                    }
                } else {
                    Section("Thông tin người chơi") {
                        TextField("Tên hiển thị", text: $playerName)
                    }

                    Section("Tạo phòng mới") {
                        Picker(selection: $hostSide) {
                            ForEach(HostSideOption.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        } label: {
                            Text("Phe của bạn")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }

                        Picker(selection: $gameTimeSeconds) {
                            Text("3 phút").tag(180)
                            Text("5 phút").tag(300)
                            Text("10 phút").tag(600)
                            Text("15 phút").tag(900)
                            Text("30 phút").tag(1800)
                            Text("Không giới hạn").tag(0)
                        } label: {
                            Text("Tổng thời gian")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }

                        Picker(selection: $moveTimeoutSeconds) {
                            Text("15 giây").tag(15)
                            Text("30 giây").tag(30)
                            Text("60 giây").tag(60)
                            Text("90 giây").tag(90)
                            Text("Không giới hạn").tag(0)
                        } label: {
                            Text("Thời gian mỗi nước")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }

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
                            .autocorrectionDisabled()
                        Button {
                            Task { await joinRoom() }
                        } label: {
                            Label("Vào phòng", systemImage: "arrow.right.circle.fill")
                        }
                        .disabled(isLoading || roomCode.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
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
            .scrollDismissesKeyboard(.never)
            .alert("Rời phòng PvP?", isPresented: $showLeaveConfirmation) {
                Button("Rời phòng", role: .destructive) {
                    vm.leavePvpRoom()
                    onLeft()
                    dismiss()
                }
                Button("Hủy", role: .cancel) {}
            } message: {
                Text("Bạn sẽ rời ván PvP hiện tại.")
            }
            .navigationTitle("Phòng trực tuyến")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Đóng")
                    .disabled(isLoading)
                }
            }
        }
        .tint(vm.theme.accentColor)
        .presentationDetents([.medium, .large])
        .presentationContentInteraction(.scrolls)
        .interactiveDismissDisabled(isLoading)
        .onChange(of: vm.pvpRoom?.status) { _, status in
            if vm.mode == .pvp && status == "playing" {
                dismiss()
            }
        }
    }

    private func formatGameTime(_ seconds: TimeInterval) -> String {
        if seconds <= 0 { return "Không giới hạn" }
        return "\(Int(seconds / 60)) phút"
    }

    private func formatMoveTimeout(_ seconds: TimeInterval) -> String {
        if seconds <= 0 { return "Không giới hạn" }
        return "\(Int(seconds)) giây"
    }

    private func createRoom() async {
        isLoading = true
        errorMessage = nil
        do {
            let room = try await PvPService.shared.createRoom(
                playerName: playerName,
                hostSide: hostSide.rawValue,
                gameTimeSeconds: gameTimeSeconds,
                moveTimeoutSeconds: moveTimeoutSeconds
            )
            vm.enterPvpRoom(room, localSide: room.localSide ?? (hostSide == .black ? .black : .white))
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
            vm.enterPvpRoom(room, localSide: room.localSide ?? .black)
            dismiss()
            onJoined()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
