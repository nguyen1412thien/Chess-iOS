import SwiftUI

extension MatchView {
    var gameOverOverlay: some View {
        VStack(spacing: 12) {
            Image(systemName: vm.winner == nil ? "equal.circle.fill" : (vm.winner == vm.playerSide ? "crown.fill" : "flag.checkered"))
                .font(.system(size: 36))
                .foregroundStyle(vm.winner == nil ? .secondary : (vm.winner == vm.playerSide ? WoodTheme.accentColor : .orange))

            Text(vm.winner.map { "\($0.displayName) Thắng!" } ?? "Hòa Cờ")
                .font(.title2.bold())

            Text(vm.gameOverReason)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if !showsRematchChoices {
                HStack(spacing: 8) {
                    Button {
                        vm.replayIndex = vm.history.count
                    } label: {
                        gameOverButtonLabel("Xem lại", fillsWidth: true)
                    }
                    .buttonStyle(.glass)
                    .disabled(vm.history.isEmpty)

                    Button(action: requestNewGame) {
                        gameOverButtonLabel("Ván mới", fillsWidth: true)
                    }
                    .buttonStyle(.glassProminent)
                }
            } else {
                HStack(spacing: 8) {
                    Button { playAgain(swapSides: true) } label: {
                        gameOverButtonLabel("Đổi phe", fillsWidth: true)
                    }
                    .buttonStyle(.glass)

                    Button { playAgain(swapSides: false) } label: {
                        gameOverButtonLabel("Đánh lại", fillsWidth: true)
                    }
                    .buttonStyle(.glassProminent)
                }
            }
        }
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 320 : 234)
        .multilineTextAlignment(.center)
        .padding(20)
        .chessGlass(RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.4), radius: 20)
    }

    func gameOverButtonLabel(_ title: LocalizedStringKey, fillsWidth: Bool = false) -> some View {
        Text(title)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minWidth: fillsWidth ? 0 : 74, maxWidth: fillsWidth ? .infinity : nil, minHeight: 32)
    }
}
