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
            addSquareHighlight(at: selectedSquare, color: theme.selectedHighlightUI.withAlphaComponent(0.5), zPosition: 10)
        }

        let s = squareSize

        if let checkSide = inCheckSide, let kingSq = ChessEngine.kingSquare(for: checkSide, in: currentState) {
            let checkColor = UIColor(red: 0xE5/255, green: 0x39/255, blue: 0x35/255, alpha: 0.35)
            let glow = SKShapeNode(circleOfRadius: s * 0.46)
            glow.fillColor = checkColor
            glow.strokeColor = UIColor(red: 0xE5/255, green: 0x39/255, blue: 0x35/255, alpha: 0.75)
            glow.lineWidth = 2.5
            glow.position = pointForSquare(kingSq)
            glow.zPosition = 13
            glow.isUserInteractionEnabled = false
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
                let tint = SKSpriteNode(
                    color: UIColor(red: 0xE5/255, green: 0x39/255, blue: 0x35/255, alpha: 0.18),
                    size: CGSize(width: s, height: s)
                )
                tint.position = center
                tint.zPosition = 11
                tint.isUserInteractionEnabled = false
                hintLayer.addChild(tint)

                let lineWidth = 0.09 * s
                let radius = (0.94 * s - lineWidth) * 0.5
                let ring = SKShapeNode(circleOfRadius: radius)
                ring.fillColor = .clear
                ring.strokeColor = UIColor(red: 0xE5/255, green: 0x39/255, blue: 0x35/255, alpha: 0.75)
                ring.lineWidth = lineWidth
                ring.position = center
                ring.zPosition = 13
                ring.isUserInteractionEnabled = false
                hintLayer.addChild(ring)
            } else {
                let dot = SKShapeNode(circleOfRadius: 0.15 * s)
                dot.fillColor = UIColor.black.withAlphaComponent(0.25)
                dot.strokeColor = .clear
                dot.position = center
                dot.zPosition = 12
                dot.isUserInteractionEnabled = false
                hintLayer.addChild(dot)
            }
        }
    }

    private func addSquareHighlight(at square: Square, color: UIColor, zPosition: CGFloat = 10) {
        let node = SKSpriteNode(color: color, size: CGSize(width: squareSize + 0.5, height: squareSize + 0.5))
        node.position = pointForSquare(square)
        node.zPosition = zPosition
        node.isUserInteractionEnabled = false
        highlightLayer.addChild(node)
    }
}
