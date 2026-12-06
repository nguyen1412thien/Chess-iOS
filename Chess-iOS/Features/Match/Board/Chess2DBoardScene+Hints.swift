import SpriteKit
import UIKit

extension Chess2DBoardScene {
    func refreshHighlightsAndHints() {
        highlightLayer.removeAllChildren()
        hintLayer.removeAllChildren()

        if let lastMove {
            addSquareHighlight(at: lastMove.from, color: WoodTheme.lastMoveHighlightUI)
            addSquareHighlight(at: lastMove.to, color: WoodTheme.lastMoveHighlightUI)
        }

        if let coachMove {
            addSquareHighlight(at: coachMove.from, color: WoodTheme.coachHighlightUI)
            addSquareHighlight(at: coachMove.to, color: WoodTheme.coachHighlightUI)
        }

        if let selectedSquare {
            addSquareHighlight(at: selectedSquare, color: WoodTheme.selectedHighlightUI)
        }

        if let checkSide = inCheckSide, let kingSq = ChessEngine.kingSquare(for: checkSide, in: currentState) {
            let glow = SKShapeNode(circleOfRadius: squareSize * 0.46)
            glow.fillColor = WoodTheme.checkHighlightUI
            glow.strokeColor = .red
            glow.lineWidth = 2.5
            glow.position = pointForSquare(kingSq)
            highlightLayer.addChild(glow)
        }

        // Legal move indicators
        var seenTargets = Set<Square>()
        for move in legalMoves {
            guard seenTargets.insert(move.to).inserted else { continue }
            let isCapture = currentState[move.to] != nil ||
                (currentState[move.from]?.kind == .pawn && move.to == currentState.enPassantTarget)
            let center = pointForSquare(move.to)

            if isCapture {
                let ring = SKShapeNode(circleOfRadius: squareSize * 0.42)
                ring.fillColor = .clear
                ring.strokeColor = UIColor.black.withAlphaComponent(0.28)
                ring.lineWidth = max(3, squareSize * 0.09)
                ring.position = center
                hintLayer.addChild(ring)
            } else {
                let dot = SKShapeNode(circleOfRadius: squareSize * 0.16)
                dot.fillColor = UIColor.black.withAlphaComponent(0.26)
                dot.strokeColor = .clear
                dot.position = center
                hintLayer.addChild(dot)
            }
        }
    }

    private func addSquareHighlight(at square: Square, color: UIColor) {
        let node = SKSpriteNode(color: color, size: CGSize(width: squareSize, height: squareSize))
        node.position = pointForSquare(square)
        highlightLayer.addChild(node)
    }
}
