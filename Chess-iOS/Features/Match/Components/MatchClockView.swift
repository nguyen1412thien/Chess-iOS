import SwiftUI

struct MatchClockView: View {
    let vm: GameViewModel

    var body: some View {
        HStack(spacing: 12) {
            clockBadge(side: .white, seconds: vm.whiteRemainingSeconds, active: !vm.gameOver && vm.turn == .white)
            clockBadge(side: .black, seconds: vm.blackRemainingSeconds, active: !vm.gameOver && vm.turn == .black)
        }
        .font(.caption.monospacedDigit().weight(.semibold))
    }

    private func clockBadge(side: Side, seconds: TimeInterval, active: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(side == .white ? Color.white : Color(white: 0.2))
                .overlay(Circle().stroke(.primary.opacity(0.35), lineWidth: 0.8))
                .frame(width: 8, height: 8)
            Text("\(side.displayName): \(formatTime(seconds))")
                .foregroundStyle(active ? .primary : .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(active ? Color.accentColor.opacity(0.14) : Color.clear, in: Capsule())
    }

    private func formatTime(_ total: TimeInterval) -> String {
        let s = max(0, Int(total))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
