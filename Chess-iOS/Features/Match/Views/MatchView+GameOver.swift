import SwiftUI

extension MatchView {
    var gameOverOverlay: some View {
        VStack(spacing: 12) {
            Image(systemName: vm.winner == nil ? "equal.circle.fill" : (vm.winner == vm.playerSide ? "crown.fill" : "flag.checkered"))
                .font(.system(size: 36))
                .foregroundStyle(vm.winner == nil ? .secondary : (vm.winner == vm.playerSide ? accent : .orange))

            Text(vm.winner.map { "\($0.displayName) Thắng!" } ?? "Hòa Cờ")
                .font(.title2.bold())

            Text(vm.gameOverReason)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if vm.mode == .pvp {
                pvpGameOverActions
            } else if !showsRematchChoices {
                HStack(spacing: 8) {
                    Button {
                        vm.replayIndex = vm.history.count
                    } label: {
                        gameOverButtonLabel("Xem lại", fillsWidth: true)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(.primary)
                    .disabled(vm.history.isEmpty)

                    Button(action: requestNewGame) {
                        gameOverButtonLabel("Ván mới", fillsWidth: true)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(accent)
                }
            } else {
                HStack(spacing: 8) {
                    Button { playAgain(swapSides: true) } label: {
                        gameOverButtonLabel("Đổi phe", fillsWidth: true)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(.primary)

                    Button { playAgain(swapSides: false) } label: {
                        gameOverButtonLabel("Đánh lại", fillsWidth: true)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(accent)
                }
            }
        }
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 320 : 250)
        .multilineTextAlignment(.center)
        .padding(20)
        .chessGlass(RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.4), radius: 20)
    }

    @ViewBuilder
    private var pvpGameOverActions: some View {
        if let notice = vm.pvpRematchNotice {
            Text(notice)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        if let error = vm.pvpRematchError {
            Text(error)
                .font(.caption)
                .foregroundStyle(.red)
        }

        if let offer = vm.pvpRoom?.rematchOffer, offer.fromSide != vm.pvpLocalSide {
            HStack(spacing: 8) {
                Button {
                    vm.respondPvpRematch(accept: false)
                } label: {
                    gameOverButtonLabel("Từ chối", fillsWidth: true)
                }
                .buttonStyle(.glass)
                .foregroundStyle(.primary)
                .disabled(vm.isSendingRematch)

                Button {
                    vm.respondPvpRematch(accept: true)
                } label: {
                    gameOverButtonLabel("Chấp nhận", fillsWidth: true)
                }
                .buttonStyle(.glassProminent)
                .tint(accent)
                .disabled(vm.isSendingRematch)
            }
        } else if vm.pvpRoom?.rematchOffer != nil {
            Button {
                vm.replayIndex = vm.history.count
            } label: {
                gameOverButtonLabel("Xem lại", fillsWidth: true)
            }
            .buttonStyle(.glass)
            .foregroundStyle(.primary)
            .disabled(vm.history.isEmpty)
        } else if vm.pvpRoom?.isBothPlayersJoined == true {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        vm.sendPvpRematchOffer(swapSides: true)
                    } label: {
                        gameOverButtonLabel("Đổi phe", fillsWidth: true)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(.primary)
                    .disabled(vm.isSendingRematch)

                    Button {
                        vm.sendPvpRematchOffer(swapSides: false)
                    } label: {
                        gameOverButtonLabel("Đấu lại", fillsWidth: true)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(accent)
                    .disabled(vm.isSendingRematch)
                }

                Button {
                    vm.replayIndex = vm.history.count
                } label: {
                    gameOverButtonLabel("Xem lại", fillsWidth: true)
                }
                .buttonStyle(.glass)
                .foregroundStyle(.primary)
                .disabled(vm.history.isEmpty)
            }
        }
    }

    func gameOverButtonLabel(_ title: LocalizedStringKey, fillsWidth: Bool = false) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .frame(minWidth: fillsWidth ? 0 : 74, maxWidth: fillsWidth ? .infinity : nil, minHeight: 34)
    }
}
