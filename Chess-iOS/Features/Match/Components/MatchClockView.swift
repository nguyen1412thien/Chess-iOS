import SwiftUI

struct MatchClockView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let vm: GameViewModel

    private var accent: Color { vm.theme.accentColor }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 6))
            : AnyLayout(HStackLayout(spacing: 8))

        layout {
            clockCard(
                side: .white,
                name: vm.pvpRoom?.whiteName ?? "Đang chờ...",
                seconds: vm.whiteRemainingSeconds,
                active: !vm.gameOver && vm.turn == .white
            )

            clockCard(
                side: .black,
                name: vm.pvpRoom?.blackName ?? "Đang chờ...",
                seconds: vm.blackRemainingSeconds,
                active: !vm.gameOver && vm.turn == .black
            )

            if vm.pvpMoveTimeoutSeconds > 0 && !vm.gameOver {
                let sec = max(0, Int(vm.pvpMoveRemainingSeconds))
                let isUrgent = sec <= 10
                HStack(spacing: 3) {
                    Image(systemName: "timer")
                    Text("\(sec)s")
                }
                .font(.caption2.monospacedDigit().weight(.bold))
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
                .foregroundStyle(isUrgent ? .red : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    (isUrgent ? Color.red : Color.primary).opacity(isUrgent ? 0.14 : 0.06),
                    in: RoundedRectangle(cornerRadius: 12)
                )
            }
        }
    }

    private func clockCard(side: Side, name: String, seconds: TimeInterval, active: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(side == .white ? Color.white : Color(white: 0.2))
                .overlay(Circle().stroke(.primary.opacity(0.35), lineWidth: 0.8))
                .frame(width: 8, height: 8)

            Text(name)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            Text(vm.pvpGameTimeSeconds == 0 ? "∞" : formatTime(seconds))
                .font(.caption.monospacedDigit().weight(.bold))
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
        }
        .foregroundStyle(active ? .primary : .secondary)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            active ? accent.opacity(0.18) : Color.primary.opacity(0.05),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay {
            if active {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(accent.opacity(0.45), lineWidth: 1)
            }
        }
    }

    private func formatTime(_ total: TimeInterval) -> String {
        let s = max(0, Int(total))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
