import SpriteKit
import UIKit

extension Chess2DBoardScene {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard canInteract, let touch = touches.first else { return }
        let point = touch.location(in: self)

        guard let sq = squareForPoint(point) else {
            onDeselect?()
            return
        }

        // Only start dragging if touching a piece belonging to activeTurn
        if let piece = currentState[sq], piece.side == activeTurn, let node = pieceNodes[sq] {
            draggingFrom = sq
            dragStartPoint = point
            isDraggingPiece = false
            draggingNode = node
        } else {
            draggingFrom = nil
            draggingNode = nil
            isDraggingPiece = false
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard canInteract, let touch = touches.first, let from = draggingFrom, let node = draggingNode else { return }
        let point = touch.location(in: self)
        let dist = hypot(point.x - dragStartPoint.x, point.y - dragStartPoint.y)

        if !isDraggingPiece && dist > 6 {
            isDraggingPiece = true
            node.removeFromParent()
            dragLayer.addChild(node)
            node.setScale(1.12)
            if selectedSquare != from {
                onSquareTapped?(from)
            }
        }

        if isDraggingPiece {
            node.position = point
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard canInteract, let touch = touches.first else {
            resetDrag()
            return
        }
        let point = touch.location(in: self)

        if isDraggingPiece, let from = draggingFrom, let node = draggingNode {
            node.setScale(1.0)
            node.removeFromParent()
            pieceLayer.addChild(node)
            node.position = pointForSquare(from)

            if let target = squareForPoint(point), target != from {
                onPieceDragged?(from, target)
            }
            resetDrag()
            return
        }

        resetDrag()
        if let sq = squareForPoint(point) {
            onSquareTapped?(sq)
        } else {
            onDeselect?()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let from = draggingFrom, let node = draggingNode, isDraggingPiece {
            node.setScale(1.0)
            node.removeFromParent()
            pieceLayer.addChild(node)
            node.position = pointForSquare(from)
        }
        resetDrag()
    }

    private func resetDrag() {
        draggingFrom = nil
        draggingNode = nil
        isDraggingPiece = false
    }
}
