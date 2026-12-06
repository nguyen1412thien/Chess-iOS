import SpriteKit
import UIKit

extension Chess2DBoardScene {
    private var pieceSide: CGFloat { squareSize * 0.90 }

    func repositionAllPieces() {
        let side = pieceSide
        for (sq, node) in pieceNodes {
            let sx = node.xScale
            let sy = node.yScale
            node.setScale(1.0)
            node.size = CGSize(width: side, height: side)
            node.xScale = sx
            node.yScale = sy
            node.position = pointForSquare(sq)
        }
    }

    func syncPieces(animated: Bool, move: Move?, audioID: Int) {
        pieceLayer.removeAllChildren()
        pieceNodes.removeAll()

        let side = pieceSide
        for r in 0..<8 {
            for c in 0..<8 {
                guard let piece = currentState.grid[r][c] else { continue }
                let sq = Square(r: r, c: c)
                let node = SKSpriteNode(texture: pieceTexture(for: piece), size: CGSize(width: side, height: side))
                node.position = pointForSquare(sq)
                pieceLayer.addChild(node)
                pieceNodes[sq] = node
            }
        }

        if animated, let move, let movedNode = pieceNodes[move.to] {
            let startPos = pointForSquare(move.from)
            let endPos = pointForSquare(move.to)
            movedNode.position = startPos
            movedNode.zPosition = 25
            let slide = SKAction.move(to: endPos, duration: 0.16)
            slide.timingMode = .easeOut
            movedNode.run(slide) { [weak self] in
                movedNode.zPosition = 0
                self?.onMoveContact?(audioID)
            }
        } else if audioID != 0 && hasRenderedOnce {
            onMoveContact?(audioID)
        }
    }

    func animateOpeningCascade() {
        for (sq, node) in pieceNodes {
            node.removeAllActions()
            node.alpha = 0
            node.setScale(0.7)
            let delay = Double(sq.r + sq.c) * 0.015
            let wait = SKAction.wait(forDuration: delay)
            let fade = SKAction.fadeIn(withDuration: 0.18)
            let scale = SKAction.scale(to: 1.0, duration: 0.18)
            scale.timingMode = .easeOut
            node.run(SKAction.sequence([wait, SKAction.group([fade, scale])]))
        }
    }

    func animateUndo(moves: [Move], audioID: Int) {
        syncPieces(animated: false, move: nil, audioID: 0)
        guard let lastUndone = moves.first, let node = pieceNodes[lastUndone.from] else {
            onUndoMoveContact?(audioID)
            return
        }
        let fromPos = pointForSquare(lastUndone.to)
        let toPos = pointForSquare(lastUndone.from)
        node.position = fromPos
        node.zPosition = 25
        let slide = SKAction.move(to: toPos, duration: 0.15)
        slide.timingMode = .easeOut
        node.run(slide) { [weak self] in
            node.zPosition = 0
            self?.onUndoMoveContact?(audioID)
        }
    }
}
