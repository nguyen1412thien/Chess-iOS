import SwiftUI

enum MatchSheet: Identifiable {
    case aiSetup
    case moves
    case coach
    case saves
    case settings
    case lobby

    var id: String {
        switch self {
        case .aiSetup: "aiSetup"
        case .moves: "moves"
        case .coach: "coach"
        case .saves: "saves"
        case .settings: "settings"
        case .lobby: "lobby"
        }
    }
}

enum MatchConfirmation: Identifiable {
    case resign
    case newGame
    case mainMenu

    var id: String {
        switch self {
        case .resign: "resign"
        case .newGame: "newGame"
        case .mainMenu: "mainMenu"
        }
    }
}

struct MatchView: View {
    @Environment(GameViewModel.self) var vm
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @State var inGame = false
    @State var sheet: MatchSheet?
    @State var confirmation: MatchConfirmation?
    @State var showsRematchChoices = false
    @State var showPvPComingSoon = false

    var accent: Color { vm.theme.accentColor }
    let toolbarHeight: CGFloat = 62

    var body: some View {
        Group {
            if inGame {
                gameScreen
                    .safeAreaInset(edge: .bottom, spacing: 8) {
                        gameToolbar
                            .background {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture { vm.clearSelection() }
                            }
                    }
            } else {
                mainMenu
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .background {
            ThemeBackdropView(theme: vm.theme)
        }
        .tint(accent)
        .onChange(of: vm.gameOver) { showsRematchChoices = false }
        .overlay {
            if let promoMove = vm.pendingPromotionMove,
               let piece = vm.state[promoMove.from] {
                PromotionPickerOverlay(
                    side: piece.side,
                    onSelect: { vm.completePromotion(with: $0) },
                    onCancel: { vm.cancelPromotion() }
                )
            }
        }
        .alert("Trực Tuyến", isPresented: $showPvPComingSoon) {
            Button("Đã hiểu", role: .cancel) {}
        } message: {
            Text("Tính năng đang phát triển.")
        }
        .alert(
            confirmationTitle,
            isPresented: Binding(
                get: { confirmation != nil },
                set: { if !$0 { confirmation = nil } }
            ),
            presenting: confirmation
        ) { action in
            confirmationActions(for: action)
        } message: { action in
            Text(confirmationMessage(for: action))
        }
        .sheet(item: $sheet) { item in
            sheetContent(for: item)
        }
    }

    private var confirmationTitle: String {
        switch confirmation {
        case .resign: "Xin thua ván cờ này?"
        case .newGame: "Bắt đầu ván mới?"
        case .mainMenu: "Về menu chính?"
        case nil: ""
        }
    }

    private func confirmationMessage(for action: MatchConfirmation) -> String {
        switch action {
        case .resign: "Đối phương sẽ được tính thắng ván này."
        case .newGame: "Ván mới sẽ thay thế ván đang chơi."
        case .mainMenu: "Bạn sẽ rời ván đang chơi."
        }
    }

    @ViewBuilder
    private func confirmationActions(for action: MatchConfirmation) -> some View {
        switch action {
        case .resign:
            Button("Xin thua", role: .destructive) { vm.resign() }
        case .newGame:
            Button("Ván mới", role: .destructive) {
                if vm.mode == .ai {
                    sheet = .aiSetup
                } else {
                    vm.startNewGame()
                }
            }
        case .mainMenu:
            Button("Về menu chính", role: .destructive) { returnToMainMenu() }
        }
        Button(action == .newGame ? "Tiếp tục" : "Tiếp tục chơi", role: .cancel) {}
    }

    @ViewBuilder
    func sheetContent(for item: MatchSheet) -> some View {
        switch item {
        case .aiSetup:
            AISetupSheet { inGame = true }
        case .moves:
            MoveHistorySheet()
        case .coach:
            CoachChatSheet()
        case .saves:
            SavedGamesSheet()
        case .settings:
            SettingsSheet()
        case .lobby:
            PvPLobbySheet { inGame = true }
        }
    }
}
