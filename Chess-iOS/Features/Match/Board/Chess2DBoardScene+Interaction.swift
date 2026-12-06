import SpriteKit
import UIKit

extension Chess2DBoardScene {
    var dragThreshold: CGFloat { squareSize * 0.22 }
    var dragFingerOffset: CGFloat { squareSize * 0.35 }
    var draggedNode: PieceNode? {
        dragSession?.isDragging == true ? dragSession?.node : nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard dragSession == nil, !awaitingMoveContact, !undoChainActive,
              let touch = touches.first else { return }
        let loc = touch.location(in: self)

        if canInteract,
           let sq = squareForPoint(loc),
           let piece = currentState[sq],
           piece.side == activeTurn,
           let node = pieceNodes[sq],
           !movingPieces.contains(where: { $0 === node }) {
            let wasAlreadySelected = (selectedSquare == sq)
            dragSession = DragSession(
                touch: touch,
                origin: sq,
                node: node,
                startPoint: loc,
                wasAlreadySelected: wasAlreadySelected
            )
            if !wasAlreadySelected {
                onSquareTapped?(sq)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard var session = dragSession, touches.contains(session.touch) else { return }
        let loc = session.touch.location(in: self)

        if !session.isDragging {
            guard hypot(loc.x - session.startPoint.x, loc.y - session.startPoint.y) >= dragThreshold else {
                return
            }
            session.isDragging = true
            dragSession = session
            startDragging(session.node)
        }

        session.node.position = CGPoint(x: loc.x, y: loc.y + dragFingerOffset)
        let candidate = squareForPoint(session.node.position)
        let validHover = candidate.flatMap { sq in
            legalMoves.contains(where: { $0.to == sq }) ? sq : nil
        }

        if validHover != session.hoveredSquare {
            session.hoveredSquare = validHover
            dragSession = session
            updateDragHoverHighlight(at: validHover)
            if validHover != nil {
                SoundManager.shared.selectionChanged()
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let session = dragSession {
            guard touches.contains(session.touch) else { return }
            let loc = session.touch.location(in: self)

            if session.isDragging {
                let target = squareForPoint(session.node.position)
                clearDragHoverHighlight()

                if let target,
                   target != session.origin,
                   legalMoves.contains(where: { $0.to == target }) {
                    dragSession = nil
                    pendingDraggedDrop = true
                    onPieceDragged?(session.origin, target)
                } else {
                    dragSession = nil
                    snapBackDraggedPiece(session, animated: true)
                    if target == nil {
                        onDeselect?()
                    } else if target != session.origin {
                        SoundManager.shared.playInvalidMove()
                    }
                }
            } else {
                dragSession = nil
                if session.wasAlreadySelected, squareForPoint(loc) == session.origin {
                    onSquareTapped?(session.origin)
                }
            }
            return
        }

        guard canInteract, let touch = touches.first else { return }
        let loc = touch.location(in: self)
        if let sq = squareForPoint(loc) {
            onSquareTapped?(sq)
        } else {
            onDeselect?()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let session = dragSession, touches.contains(session.touch) {
            cancelDrag(animated: true)
        }
    }

    private func startDragging(_ node: PieceNode) {
        node.removeAction(forKey: "pose")
        movePiece(node, to: movingPieceLayer, zPosition: PieceZOrder.moving)
        setElevation(liftedElevation, on: node)
    }

    func cancelDrag(animated: Bool) {
        clearDragHoverHighlight()
        guard let session = dragSession else { return }
        dragSession = nil
        if session.isDragging {
            snapBackDraggedPiece(session, animated: animated)
        }
    }

    private func snapBackDraggedPiece(_ session: DragSession, animated: Bool) {
        let node = session.node
        let originPoint = pointForSquare(session.origin)
        let targetZ = selectedSquare == session.origin ? PieceZOrder.selected : PieceZOrder.resting
        movePiece(node, to: pieceLayer, zPosition: targetZ)
        node.removeAction(forKey: "drag-snap")
        if animated && !reduceMotion {
            let move = SKAction.move(to: originPoint, duration: 0.12)
            move.timingMode = .easeOut
            node.run(move, withKey: "drag-snap")
        } else {
            node.position = originPoint
        }
        updateSelection()
    }

    private func updateDragHoverHighlight(at square: Square?) {
        clearDragHoverHighlight()
        guard let square else { return }
        let border = SKShapeNode(rectOf: CGSize(width: squareSize - 2, height: squareSize - 2), cornerRadius: 4)
        border.strokeColor = theme.selectedHighlightUI.withAlphaComponent(0.95)
        border.fillColor = theme.selectedHighlightUI.withAlphaComponent(0.22)
        border.lineWidth = max(2.5, squareSize * 0.06)
        border.position = pointForSquare(square)
        border.zPosition = 5
        highlightLayer.addChild(border)
        dragHoverNode = border
    }

    private func clearDragHoverHighlight() {
        dragHoverNode?.removeFromParent()
        dragHoverNode = nil
    }
}
