import SwiftUI

extension MatchView {
    var gameScreen: some View {
        GeometryReader { geometry in
            let size = geometry.size
            Group {
                if size.width >= 650 && size.height < 550 {
                    HStack(spacing: 14) {
                        boardArea
                        ScrollView {
                            VStack(spacing: 12) {
                                statusGlassPill
                                aiStats
                                replayControls
                            }
                        }
                        .frame(width: min(350, size.width * 0.45))
                    }
                } else if dynamicTypeSize.isAccessibilitySize || size.height < 420 {
                    ScrollView {
                        VStack(spacing: 10) {
                            statusGlassPill
                            aiStats
                            boardArea.frame(height: min(size.width * 1.05, 560))
                            replayControls
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        statusGlassPill
                        aiStats
                        boardArea
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        replayControls
                    }
                    .animation(.easeInOut(duration: 0.2), value: vm.replayIndex != nil)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: 1100, maxHeight: .infinity)
            .frame(maxWidth: .infinity)
        }
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { vm.clearSelection() }
        }
    }

    @ViewBuilder
    var aiStats: some View {
        if vm.mode == .ai && vm.winStreak >= 2 {
            Label("\(vm.winStreak)", systemImage: "bolt.fill")
                .accessibilityLabel("Chuỗi \(vm.winStreak) trận thắng")
                .font(.caption.monospacedDigit().weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 4)
                .contentShape(Rectangle())
                .onTapGesture { vm.clearSelection() }
        }
    }

    var boardArea: some View {
        boardView.overlay {
            if vm.gameOver && vm.replayIndex == nil {
                gameOverOverlay
                    .padding(8)
            }
        }
    }

    @ViewBuilder
    var replayControls: some View {
        if vm.replayIndex != nil {
            ReplayControls()
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    var boardView: some View {
        Chess2DBoardView(
            theme: vm.theme,
            state: vm.displayedState,
            isFlipped: vm.isBoardFlipped,
            selected: vm.replayIndex == nil ? vm.selectedSquare : nil,
            legalMoves: vm.replayIndex == nil ? vm.legalMovesForSelected : [],
            lastMove: vm.displayedLastMove,
            coachMove: vm.replayIndex == nil ? vm.coachHighlightMove : nil,
            inCheckSide: vm.replayIndex == nil ? vm.inCheckSide : nil,
            reduceMotion: reduceMotion,
            moveAudioID: vm.moveAudioID,
            moveIsCheck: vm.moveIsCheck,
            openingAnimationID: vm.openingAnimationID,
            undoMoves: vm.undoMoves,
            undoMoveAudioID: vm.undoMoveAudioID,
            canInteract: vm.canHumanInteract(),
            activeTurn: vm.turn,
            onMoveContact: { vm.playMoveAudio(id: $0) },
            onUndoMoveContact: { vm.playUndoMoveAudio(id: $0) },
            onSquareTapped: { vm.handleSquareTap($0) },
            onPieceDragged: { vm.handlePieceDrag(from: $0, to: $1) },
            onDeselect: { vm.clearSelection() }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    // MARK: - Status Pill
    var statusGlassPill: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Circle()
                    .fill(vm.turn == .white ? Color.white : Color(white: 0.2))
                    .overlay(Circle().stroke(.primary.opacity(0.35), lineWidth: 1))
                    .frame(width: 11, height: 11)

                ZStack(alignment: .leading) {
                    Text(vm.statusText)
                        .opacity(vm.replayIndex == nil ? 1 : 0)
                        .accessibilityHidden(vm.replayIndex != nil)
                    Text("Đang xem lại nước \(vm.replayIndex ?? vm.history.count)/\(vm.history.count)")
                        .opacity(vm.replayIndex == nil ? 0 : 1)
                        .accessibilityHidden(vm.replayIndex == nil)
                }
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

                if vm.mode == .ai {
                    ProgressView()
                        .controlSize(.mini)
                        .opacity(vm.isAIThinking ? 1 : 0)
                        .accessibilityHidden(!vm.isAIThinking)
                }
            }

            Text(vm.openingName)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .opacity(vm.history.isEmpty ? 0 : 1)
                .accessibilityHidden(vm.history.isEmpty)

            if vm.mode == .pvp, let error = vm.pvpMoveError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if vm.mode == .pvp, let room = vm.pvpRoom {
                PvPRoomBanner(room: room, localSide: vm.pvpLocalSide)
                MatchClockView(vm: vm)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .onTapGesture { vm.clearSelection() }
    }
}

private struct PvPRoomBanner: View {
    let room: PvPRoom
    let localSide: Side?

    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Button {
                UIPasteboard.general.string = room.code
                copied = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    copied = false
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Phòng: \(room.code)")
                        .font(.caption.monospaced().weight(.bold))
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption2)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.accentColor.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            Text("\(room.whiteName) vs \(room.blackName ?? "Đang chờ...")")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
