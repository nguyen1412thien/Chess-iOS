import SpriteKit
import UIKit

extension Chess2DBoardScene {
    func rebuildBoardSurface() {
        boardLayer.removeAllChildren()
        labelsLayer.removeAllChildren()
        let boardSide = squareSize * 8
        let totalSide = boardSide + frameMargin * 2

        // Outer wooden frame
        let frameRect = CGRect(
            x: boardOrigin.x - frameMargin,
            y: boardOrigin.y - frameMargin,
            width: totalSide,
            height: totalSide
        )
        let frameCorner = theme.isAnimatedPixelTheme ? 0 : max(8, frameMargin * 0.55)
        let frameNode = SKShapeNode(rect: frameRect, cornerRadius: frameCorner)
        frameNode.fillColor = theme.frameUI
        frameNode.strokeColor = theme.frameBorderUI
        frameNode.lineWidth = theme.isAnimatedPixelTheme ? 2.5 : 1.5
        boardLayer.addChild(frameNode)

        // Inner border around squares
        let innerBorder = SKShapeNode(rect: CGRect(x: boardOrigin.x - 1.5, y: boardOrigin.y - 1.5, width: boardSide + 3, height: boardSide + 3))
        innerBorder.fillColor = .clear
        innerBorder.strokeColor = theme.frameInnerUI
        innerBorder.lineWidth = theme.isAnimatedPixelTheme ? 2.5 : 2
        boardLayer.addChild(innerBorder)

        // 8x8 squares
        for r in 0..<8 {
            for c in 0..<8 {
                let sq = Square(r: r, c: c)
                let center = pointForSquare(sq)
                let baseColor = sq.isLightSquare ? theme.lightSquareUI : theme.darkSquareUI
                let tile = SKSpriteNode(
                    color: baseColor,
                    size: CGSize(width: squareSize + 0.5, height: squareSize + 0.5)
                )
                tile.position = center
                boardLayer.addChild(tile)

                if theme.isAnimatedPixelTheme {
                    let seed = (r * 8 + c) * 37 + 13
                    let dotColor = UIColor.black.withAlphaComponent(sq.isLightSquare ? 0.08 : 0.14)
                    for i in 0..<2 {
                        let ox = CGFloat(((seed + i * 19) % 7) - 3) * (squareSize * 0.11)
                        let oy = CGFloat(((seed + i * 29) % 7) - 3) * (squareSize * 0.11)
                        let dot = SKSpriteNode(color: dotColor, size: CGSize(width: 2.5, height: 2.5))
                        dot.position = CGPoint(x: center.x + ox, y: center.y + oy)
                        boardLayer.addChild(dot)
                    }
                }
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
            bottomLabel.zPosition = 40
            labelsLayer.addChild(bottomLabel)

            let rankNum = isFlipped ? (i + 1) : (8 - i)
            let y = boardOrigin.y + (CGFloat(7 - i) + 0.5) * squareSize
            let leftLabel = makeCoordLabel("\(rankNum)", fontSize: fontSize)
            leftLabel.position = CGPoint(x: boardOrigin.x - frameMargin * 0.5, y: y)
            leftLabel.zPosition = 40
            labelsLayer.addChild(leftLabel)
        }
    }

    private func makeCoordLabel(_ text: String, fontSize: CGFloat) -> SKLabelNode {
        let label = SKLabelNode(text: text)
        label.fontName = "HelveticaNeue-Medium"
        label.fontSize = fontSize
        label.fontColor = theme.coordTextUI
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        return label
    }
}
