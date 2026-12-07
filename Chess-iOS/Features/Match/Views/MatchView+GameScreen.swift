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
                                MatchStatusBarView(onOpenLobby: { sheet = .lobby })
                                replayControls
                            }
                        }
                        .frame(width: min(350, size.width * 0.45))
                    }
                } else if dynamicTypeSize.isAccessibilitySize || size.height < 420 {
                    ScrollView {
                        VStack(spacing: 10) {
                            MatchStatusBarView(onOpenLobby: { sheet = .lobby })
                            boardArea.frame(height: min(size.width * 1.05, 560))
                            replayControls
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        MatchStatusBarView(onOpenLobby: { sheet = .lobby })
                        boardArea
                            .padding(.bottom, 22)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .overlay(alignment: .bottom) {
                                replayControls
                                    .padding(.bottom, 6)
                            }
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

    var boardArea: some View {
        boardView.overlay {
            if vm.gameOver && vm.replayIndex == nil {
                gameOverOverlay
                    .padding(8)
            } else if vm.mode == .pvp,
                      let count = vm.pvpCountdownSeconds,
                      count > 0,
                      vm.replayIndex == nil,
                      !vm.gameOver {
                GeometryReader { geo in
                    let side = min(geo.size.width, geo.size.height)
                    let frameMargin = max(14, side * 0.048)
                    let playable = max(80, side - frameMargin * 2)
                    let squareSize = playable / 8.0
                    let badgeSize = squareSize * 0.88

                    ZStack {
                        Circle()
                            .fill(Color.black.opacity(0.78))
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.88), lineWidth: 2)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 8, y: 2)

                        Text("\(count)")
                            .font(.system(size: badgeSize * 0.58, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .id(count)
                    }
                    .frame(width: badgeSize, height: badgeSize)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .animation(.spring(response: 0.25, dampingFraction: 0.75), value: count)
                }
                .allowsHitTesting(false)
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
}
