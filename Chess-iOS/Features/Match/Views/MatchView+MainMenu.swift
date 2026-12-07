import SwiftUI

extension MatchView {
    private var hasActiveMatchBar: Bool {
        vm.hasActiveMatch && (vm.mode != .pvp || vm.pvpRoom != nil)
    }

    var mainMenu: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 26) {
                    VStack(spacing: 12) {
                        PawnIconShape()
                            .fill(.white)
                            .frame(width: 40, height: 40)
                            .frame(width: 72, height: 72)
                            .background(Color(red: 49.0 / 255.0, green: 59.0 / 255.0, blue: 86.0 / 255.0), in: .rect(cornerRadius: 19))
                            .overlay {
                                RoundedRectangle(cornerRadius: 15)
                                    .strokeBorder(Color(red: 0.86, green: 0.90, blue: 0.98).opacity(0.48), lineWidth: 1.2)
                                    .padding(5)
                            }
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity)
                    .background {
                        Canvas { context, size in
                            let step: CGFloat = 20
                            var lines = Path()
                            for x in stride(from: step / 2, to: size.width, by: step) {
                                lines.move(to: CGPoint(x: x, y: 0))
                                lines.addLine(to: CGPoint(x: x, y: size.height))
                            }
                            for y in stride(from: step / 2, to: size.height, by: step) {
                                lines.move(to: CGPoint(x: 0, y: y))
                                lines.addLine(to: CGPoint(x: size.width, y: y))
                            }
                            context.stroke(lines, with: .color(accent.opacity(0.20)), lineWidth: 1)
                        }
                        .padding(.vertical, -14)
                        .mask(RadialGradient(colors: [.black, .clear], center: .center, startRadius: 34, endRadius: 148))
                        .accessibilityHidden(true)
                    }

                    GlassEffectContainer(spacing: 0) {
                        VStack(spacing: 10) {
                            modeButton(.ai, title: "Đấu Máy", subtitle: "Thử sức với AI 10 cấp độ", icon: "cpu")
                            modeButton(.local, title: "2 Người", subtitle: "Đánh đôi trên cùng thiết bị", icon: "person.2")
                            modeButton(.pvp, title: "Trực Tuyến", subtitle: "Thi đấu PvP qua phòng riêng", icon: "globe")
                        }
                    }
                }
                .frame(maxWidth: 390)
                .padding(.horizontal, 20)
                .padding(.vertical, 54)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                sheet = .settings
            } label: {
                Label("Cài đặt", systemImage: "gearshape")
                    .labelStyle(.iconOnly)
                    .font(.title3.weight(.semibold))
                    .frame(width: 48, height: 48)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .chessGlass(Circle(), interactive: true)
            .padding(.horizontal, 20)
            .padding(.top, 6)
        }
        .safeAreaInset(edge: .bottom, spacing: 8) {
            if hasActiveMatchBar {
                MatchStatusBarView(
                    onOpenLobby: { sheet = .lobby },
                    onTapBar: { inGame = true }
                )
                .frame(maxWidth: 440)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
    }

    func modeButton(_ mode: GameMode, title: String, subtitle: String, icon: String) -> some View {
        Button {
            switch mode {
            case .ai:
                sheet = .aiSetup
            case .pvp:
                sheet = .lobby
            case .local:
                vm.startNewGame(mode: .local)
                inGame = true
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 64)
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .chessGlass(RoundedRectangle(cornerRadius: 22), interactive: true)
    }
}
