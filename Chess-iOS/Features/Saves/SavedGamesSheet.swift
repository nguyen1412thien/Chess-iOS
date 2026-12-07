import SwiftUI

struct SavedGamesSheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var savedGames: [SavedGame] = []
    @State private var saveToLoad: SavedGame?
    @State private var saveName = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    TextField("Tên ván cờ (tùy chọn)", text: $saveName)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .glassEffect(.regular, in: .capsule)
                        .focused($isNameFocused)
                        .submitLabel(.done)
                        .onSubmit(save)

                    Button("Lưu", action: save)
                        .buttonStyle(.glassProminent)
                }
                .padding(.horizontal)

                if savedGames.isEmpty {
                    ContentUnavailableView(
                        "Chưa có ván đã lưu",
                        systemImage: "tray",
                        description: Text("Lưu lại ván cờ hiện tại để tiếp tục sau.")
                    )
                } else {
                    List {
                        ForEach(savedGames) { save in
                            Button {
                                if vm.gameOver {
                                    load(save)
                                } else {
                                    saveToLoad = save
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(save.title)
                                            .font(.headline)
                                        Text("\(save.mode.title) · \(save.uciMoves.count) nước · \(save.date.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "play.circle.fill")
                                        .foregroundStyle(vm.theme.accentColor)
                                }
                            }
                            .tint(.primary)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button {
                                    vm.deleteSavedGame(id: save.id)
                                    savedGames = vm.loadSavedGames()
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .tint(.red)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollDismissesKeyboard(.never)
                }
            }
            .alert("Mở ván đã lưu?", isPresented: Binding(
                get: { saveToLoad != nil },
                set: { if !$0 { saveToLoad = nil } }
            ), presenting: saveToLoad) { save in
                Button("Mở ván", role: .destructive) { load(save) }
                Button("Tiếp tục chơi", role: .cancel) {}
            } message: { _ in
                Text("Ván đã lưu sẽ thay thế ván đang chơi.")
            }
            .padding(.top, 8)
            .navigationTitle("Ván cờ đã lưu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Đóng")
                }
            }
            .onAppear {
                savedGames = vm.loadSavedGames()
            }
        }
        .presentationDetents([.medium, .large])
        .presentationContentInteraction(.scrolls)
    }

    private func load(_ game: SavedGame) {
        vm.loadSavedGame(game)
        dismiss()
    }

    private func save() {
        vm.saveCurrentGame(customTitle: saveName)
        savedGames = vm.loadSavedGames()
        saveName = ""
        isNameFocused = false
    }
}

private extension GameMode {
    var title: String {
        switch self {
        case .ai: "Đấu Máy"
        case .local: "2 Người"
        case .pvp: "Trực Tuyến"
        }
    }
}
