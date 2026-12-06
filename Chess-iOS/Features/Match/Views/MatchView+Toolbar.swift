import SwiftUI

extension MatchView {
    var gameToolbar: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                if vm.mode == .ai && !dynamicTypeSize.isAccessibilitySize {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        gameToolbarButtons.frame(maxWidth: 260)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4)
                    .glassEffect(.regular, in: .capsule)
                    .frame(maxWidth: .infinity)
                } else {
                    gameToolbarButtons
                        .padding(.horizontal, 4)
                        .glassEffect(.regular, in: .capsule)
                        .frame(maxWidth: vm.mode == .local && !dynamicTypeSize.isAccessibilitySize ? 236 : .infinity)
                }

                if vm.mode == .local && !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }

                matchMenu
            }
            .frame(maxWidth: 440)
            .padding(.horizontal, 20)
        }
    }

    var gameToolbarButtons: some View {
        HStack(spacing: 0) {
            if vm.mode != .pvp {
                toolbarButton("Đi lại", icon: "arrow.uturn.backward") {
                    undoAction()
                }
                .disabled(!vm.canUndoMove)
            }
            toolbarButton("Biên bản", icon: "list.number") {
                sheet = .moves
            }
            if vm.mode != .local {
                toolbarButton(
                    vm.mode == .pvp ? "Trò chuyện" : "Trợ lý",
                    icon: vm.mode == .pvp ? "bubble.left.and.bubble.right" : "sparkles",
                    badge: vm.unreadChatCount
                ) {
                    sheet = .coach
                }
            }
            toolbarButton("Xin thua", icon: "flag.fill", foreground: accent) {
                confirmation = .resign
            }
            .disabled(vm.gameOver)
        }
    }

    func undoAction() {
        vm.undoLastMove()
    }

    func toolbarButton(
        _ title: String,
        icon: String,
        badge: Int = 0,
        foreground: Color = .primary,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            toolbarLabel(icon: icon, title: title, badge: badge)
                .foregroundStyle(foreground)
        }
        .buttonStyle(.plain)
    }

    var matchMenu: some View {
        MatchMenuView(
            isPvP: vm.mode == .pvp,
            canStartNewGame: vm.mode != .pvp,
            size: toolbarHeight,
            openSettings: { sheet = .settings },
            openMainMenu: {
                if vm.gameOver {
                    returnToMainMenu()
                } else {
                    confirmation = .mainMenu
                }
            },
            flipBoard: { vm.flipBoard() },
            openSaves: { sheet = .saves },
            startNewGame: requestNewGame,
            openLobby: { sheet = .lobby }
        )
        .equatable()
    }

    func requestNewGame() {
        if vm.gameOver {
            if vm.mode == .ai {
                showsRematchChoices = false
                vm.startNewGame(mode: .ai)
            } else {
                showsRematchChoices = true
            }
        } else {
            confirmation = .newGame
        }
    }

    func playAgain(swapSides: Bool) {
        vm.startNewGame(preferredSide: swapSides ? vm.playerSide.opposite : vm.playerSide)
    }

    func returnToMainMenu() {
        if vm.mode == .pvp {
            vm.leavePvpRoom()
        }
        inGame = false
    }

    func toolbarLabel(icon: String, title: String, badge: Int = 0) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .semibold))
                    .frame(width: 26, height: 25)
                if badge > 0 {
                    Text(badge > 99 ? "99+" : "\(badge)")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(.red)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .offset(x: 9, y: -5)
                        .accessibilityHidden(true)
                }
            }
            Text(title)
                .font(title == "Xin thua" ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.85)
                .allowsTightening(true)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 7)
        .frame(minWidth: 44, maxWidth: .infinity, minHeight: toolbarHeight)
        .contentShape(.rect)
        .accessibilityLabel(title)
        .accessibilityValue(badge > 0 ? "\(badge)" : "")
    }
}
