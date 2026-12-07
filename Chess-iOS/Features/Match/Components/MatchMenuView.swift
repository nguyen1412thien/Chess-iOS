import SwiftUI

struct MatchMenuView: View, Equatable {
    let isPvP: Bool
    let canFlipBoard: Bool
    let canStartNewGame: Bool
    let size: CGFloat
    let openSettings: () -> Void
    let openMainMenu: () -> Void
    let flipBoard: () -> Void
    let openSaves: () -> Void
    let startNewGame: () -> Void
    let openLobby: () -> Void

    nonisolated static func == (lhs: MatchMenuView, rhs: MatchMenuView) -> Bool {
        lhs.isPvP == rhs.isPvP
            && lhs.canFlipBoard == rhs.canFlipBoard
            && lhs.canStartNewGame == rhs.canStartNewGame
            && lhs.size == rhs.size
    }

    var body: some View {
        Menu {
            Section {
                Button("Cài đặt", systemImage: "gearshape", action: openSettings)
                Button("Màn hình chính", systemImage: "house", action: openMainMenu)
            }
            Section {
                Button("Lưu", systemImage: "tray.and.arrow.down", action: openSaves)
                if isPvP {
                    Button("Phòng trực tuyến", systemImage: "person.2", action: openLobby)
                } else {
                    if canFlipBoard {
                        Button("Đảo bàn cờ", systemImage: "arrow.up.arrow.down", action: flipBoard)
                    }
                    Button("Ván mới", systemImage: "plus.circle", action: startNewGame)
                        .disabled(!canStartNewGame)
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.semibold))
                .frame(width: size, height: size)
                .contentShape(.circle)
        }
        .foregroundStyle(.primary)
        .accessibilityLabel("Tùy chọn")
        .accessibilityIdentifier("match-menu")
        .glassEffect(.regular.interactive(), in: .circle)
    }
}
