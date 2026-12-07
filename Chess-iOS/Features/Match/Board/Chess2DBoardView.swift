import SwiftUI
import SpriteKit

struct Chess2DBoardView: UIViewRepresentable {
    let theme: ChessTheme
    let state: ChessState
    let isFlipped: Bool
    let selected: Square?
    let legalMoves: [Move]
    let lastMove: Move?
    let coachMove: Move?
    let inCheckSide: Side?
    let reduceMotion: Bool
    let moveAudioID: Int
    let moveIsCheck: Bool
    let openingAnimationID: Int
    let undoMoves: [Move]
    let undoMoveAudioID: Int
    let canInteract: Bool
    let activeTurn: Side
    let onMoveContact: (Int) -> Void
    let onUndoMoveContact: (Int) -> Void
    let onSquareTapped: (Square) -> Void
    let onPieceDragged: (Square, Square) -> Void
    let onDeselect: () -> Void

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.backgroundColor = .clear
        view.allowsTransparency = true
        view.ignoresSiblingOrder = true
        view.preferredFramesPerSecond = 120
        let scene = Chess2DBoardScene(size: CGSize(width: 400, height: 400))
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        context.coordinator.scene = scene
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        guard let scene = context.coordinator.scene else { return }
        scene.onMoveContact = onMoveContact
        scene.onUndoMoveContact = onUndoMoveContact
        scene.onSquareTapped = onSquareTapped
        scene.onPieceDragged = onPieceDragged
        scene.onDeselect = onDeselect

        scene.apply(
            theme: theme,
            state: state,
            isFlipped: isFlipped,
            selected: selected,
            legalMoves: legalMoves,
            lastMove: lastMove,
            coachMove: coachMove,
            inCheckSide: inCheckSide,
            reduceMotion: reduceMotion,
            moveAudioID: moveAudioID,
            moveIsCheck: moveIsCheck,
            openingAnimationID: openingAnimationID,
            undoMoves: undoMoves,
            undoMoveAudioID: undoMoveAudioID,
            canInteract: canInteract,
            activeTurn: activeTurn
        )
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        weak var scene: Chess2DBoardScene?
    }
}
