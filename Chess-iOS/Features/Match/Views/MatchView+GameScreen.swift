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
}
