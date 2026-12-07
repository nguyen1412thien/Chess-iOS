import SwiftUI
import UIKit

struct MatchStatusBarView: View {
    @Environment(GameViewModel.self) private var vm

    let onOpenLobby: () -> Void
    var onTapBar: (() -> Void)? = nil

    @State private var copiedCode = false

    private var accent: Color { vm.theme.accentColor }

    private var mainStatusText: String {
        if let idx = vm.replayIndex {
            return "Đang xem lại \(idx)/\(vm.history.count)"
        }
        return vm.statusText
    }

    private var subtitleText: String {
        if !vm.history.isEmpty {
            return vm.openingName
        }
        switch vm.mode {
        case .ai:
            return vm.aiLevel.shortTitle
        case .local:
            return "Hai người chơi"
        case .pvp:
            if vm.pvpRoom?.isBothPlayersJoined != true {
                return "Chạm để mở phòng & chia sẻ mã"
            }
            return "Trực tuyến"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                leadingIndicator

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(mainStatusText)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        if vm.mode == .ai && vm.isAIThinking {
                            ProgressView()
                                .controlSize(.mini)
                        }
                    }

                    Text(subtitleText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                trailingBadge
            }

            if vm.mode == .pvp, vm.pvpRoom != nil {
                Divider()
                    .opacity(0.35)

                MatchClockView(vm: vm)

                if let error = vm.pvpMoveError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if vm.gameOver && vm.replayIndex != nil, let notice = vm.pvpRematchNotice {
                    Text(notice)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .chessGlass(RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(accent.opacity(0.22), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .onTapGesture {
            if let onTapBar {
                onTapBar()
            } else if vm.mode == .pvp && vm.pvpRoom?.status == "waiting" {
                onOpenLobby()
            } else {
                vm.clearSelection()
            }
        }
    }

    @ViewBuilder
    private var leadingIndicator: some View {
        if vm.replayIndex != nil {
            Image(systemName: "clock.arrow.circlepath")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 20, height: 20)
        } else {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.25))
                    .frame(width: 20, height: 20)
                Circle()
                    .fill(vm.turn == .white ? Color.white : Color(white: 0.2))
                    .overlay(Circle().stroke(.primary.opacity(0.35), lineWidth: 1))
                    .frame(width: 12, height: 12)
            }
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var trailingBadge: some View {
        if vm.mode == .pvp, let room = vm.pvpRoom {
            Button {
                UIPasteboard.general.string = room.code
                copiedCode = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    copiedCode = false
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: copiedCode ? "checkmark" : "doc.on.doc")
                        .font(.caption2)
                    Text(copiedCode ? "Đã chép" : room.code)
                        .font(.caption.monospaced().bold())
                }
                .foregroundStyle(accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(accent.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sao chép mã phòng \(room.code)")
        } else if vm.mode == .ai && vm.winStreak >= 2 {
            Label("\(vm.winStreak)", systemImage: "bolt.fill")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(accent.opacity(0.14), in: Capsule())
                .accessibilityLabel("Chuỗi \(vm.winStreak) trận thắng")
        } else {
            Text(vm.history.isEmpty ? "Bắt đầu" : "Nước \(vm.history.count)")
                .font(.caption2.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.primary.opacity(0.07), in: Capsule())
        }
    }
}
