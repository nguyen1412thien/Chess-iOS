import SpriteKit
import UIKit

extension Chess2DBoardScene {
    func refreshHighlightsAndHints() {
        highlightLayer.removeAllChildren()
        hintLayer.removeAllChildren()

        if let lastMove {
            addSquareHighlight(at: lastMove.from, color: theme.lastMoveHighlightUI)
            addSquareHighlight(at: lastMove.to, color: theme.lastMoveHighlightUI)
        }

        if let coachMove {
            addSquareHighlight(at: coachMove.from, color: theme.coachHighlightUI)
            addSquareHighlight(at: coachMove.to, color: theme.coachHighlightUI)
        }

        if let selectedSquare {
            addSquareHighlight(at: selectedSquare, color: theme.selectedHighlightUI)
        }

        if let checkSide = inCheckSide, let kingSq = ChessEngine.kingSquare(for: checkSide, in: currentState) {
            let glow = SKShapeNode(circleOfRadius: squareSize * 0.46)
            glow.fillColor = theme.checkHighlightUI
            glow.strokeColor = .red
            glow.lineWidth = 2.5
            glow.position = pointForSquare(kingSq)
            if !reduceMotion {
                let pulseOut = SKAction.group([
                    .scale(to: 1.06, duration: 0.45),
                    .fadeAlpha(to: 1.0, duration: 0.45)
                ])
                pulseOut.timingMode = .easeInEaseOut
                let pulseIn = SKAction.group([
                    .scale(to: 0.95, duration: 0.45),
                    .fadeAlpha(to: 0.72, duration: 0.45)
                ])
                pulseIn.timingMode = .easeInEaseOut
                glow.run(.repeatForever(.sequence([pulseOut, pulseIn])), withKey: "check-pulse")
            }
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
                ring.strokeColor = theme.hintRingUI
                ring.lineWidth = max(3, squareSize * 0.09)
                ring.position = center
                hintLayer.addChild(ring)
            } else {
                let dot = SKShapeNode(circleOfRadius: squareSize * 0.16)
                dot.fillColor = theme.hintDotUI
                dot.strokeColor = .clear
                dot.position = center
                hintLayer.addChild(dot)
            }
        }
    }

    private func addSquareHighlight(at square: Square, color: UIColor) {
        let node = SKSpriteNode(color: color, size: CGSize(width: squareSize + 0.5, height: squareSize + 0.5))
        node.position = pointForSquare(square)
        highlightLayer.addChild(node)
    }
}
