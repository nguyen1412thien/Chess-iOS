import SpriteKit
import UIKit

extension Chess2DBoardScene {
    func rebuildBoardSurface() {
        boardLayer.removeAllChildren()
        let boardSide = squareSize * 8
        let totalSide = boardSide + frameMargin * 2

        // Outer wooden frame
        let frameRect = CGRect(
            x: boardOrigin.x - frameMargin,
            y: boardOrigin.y - frameMargin,
            width: totalSide,
            height: totalSide
        )
        let frameNode = SKShapeNode(rect: frameRect, cornerRadius: max(8, frameMargin * 0.55))
        frameNode.fillColor = WoodTheme.frameUI
        frameNode.strokeColor = WoodTheme.accentUI.withAlphaComponent(0.45)
        frameNode.lineWidth = 1.5
        boardLayer.addChild(frameNode)

        // Inner dark border around squares
        let innerBorder = SKShapeNode(rect: CGRect(x: boardOrigin.x - 1.5, y: boardOrigin.y - 1.5, width: boardSide + 3, height: boardSide + 3))
        innerBorder.fillColor = .clear
        innerBorder.strokeColor = WoodTheme.frameInnerUI
        innerBorder.lineWidth = 2
        boardLayer.addChild(innerBorder)

        // 8x8 squares
        for r in 0..<8 {
            for c in 0..<8 {
                let sq = Square(r: r, c: c)
                let center = pointForSquare(sq)
                let tile = SKSpriteNode(
                    color: sq.isLightSquare ? WoodTheme.lightSquareUI : WoodTheme.darkSquareUI,
                    size: CGSize(width: squareSize + 0.5, height: squareSize + 0.5)
                )
                tile.position = center
                boardLayer.addChild(tile)
            }
        }

        // Coordinates along the wooden frame
        let fontSize = max(9, frameMargin * 0.54)
        let files = ["a", "b", "c", "d", "e", "f", "g", "h"]
        for i in 0..<8 {
            let fileIndex = isFlipped ? (7 - i) : i
            let x = boardOrigin.x + (CGFloat(i) + 0.5) * squareSize

            let bottomLabel = makeCoordLabel(files[fileIndex], fontSize: fontSize)
            bottomLabel.position = CGPoint(x: x, y: boardOrigin.y - frameMargin * 0.5)
            boardLayer.addChild(bottomLabel)

            let rankNum = isFlipped ? (i + 1) : (8 - i)
            let y = boardOrigin.y + (CGFloat(7 - i) + 0.5) * squareSize
            let leftLabel = makeCoordLabel("\(rankNum)", fontSize: fontSize)
            leftLabel.position = CGPoint(x: boardOrigin.x - frameMargin * 0.5, y: y)
            boardLayer.addChild(leftLabel)
        }
    }

    private func makeCoordLabel(_ text: String, fontSize: CGFloat) -> SKLabelNode {
        let label = SKLabelNode(text: text)
        label.fontName = "HelveticaNeue-Medium"
        label.fontSize = fontSize
        label.fontColor = WoodTheme.coordTextUI
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        return label
    }
}
