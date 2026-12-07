import SpriteKit
import UIKit

extension Chess2DBoardScene {
    func rebuildPieces() {
        awaitingMoveContact = false
        undoChainActive = false
        movingPieces.removeAll()
        capturedPieceNode = nil
        pieceLayer.removeAllChildren()
        movingPieceLayer.removeAllChildren()
        pieceNodes.removeAll()

        for r in 0..<8 {
            for c in 0..<8 {
                guard let piece = currentState.grid[r][c] else { continue }
                let sq = Square(r: r, c: c)
                let node = makePieceNode(piece: piece)
                node.position = pointForSquare(sq)
                node.isSelected = (sq == selectedSquare)
                node.zPosition = node.isSelected ? PieceZOrder.selected : PieceZOrder.resting
                setElevation(node.isSelected ? liftedElevation : 0, on: node)
                pieceLayer.addChild(node)
                pieceNodes[sq] = node
            }
        }
    }

    func makePieceNode(piece: Piece) -> PieceNode {
        let node = PieceNode(piece: piece, texture: pieceTexture(for: piece))
        let side = pieceSide
        node.face.size = CGSize(width: side, height: side)
        setElevation(0, on: node)
        return node
    }

    func pieceTexture(for piece: Piece) -> SKTexture {
        let key = "\(theme.rawValue)_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        if let cached = textureCache[key] { return cached }

        let resourceName = theme.pieceResourceName(for: piece)
        if let url = AssetLoader.url(forResource: resourceName, withExtension: "png"),
           let image = UIImage(contentsOfFile: url.path) {
            let texture = SKTexture(image: image)
            texture.filteringMode = .linear
            textureCache[key] = texture
            return texture
        }

        let size: CGFloat = 160
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setAllowsAntialiasing(true)
            cg.setShouldAntialias(true)

            let fill = piece.side == .white
                ? UIColor(red: 0.98, green: 0.98, blue: 0.97, alpha: 1)
                : UIColor(red: 0.16, green: 0.17, blue: 0.19, alpha: 1)
            let stroke = piece.side == .white
                ? UIColor(red: 0.20, green: 0.22, blue: 0.24, alpha: 1)
                : UIColor(red: 0.86, green: 0.88, blue: 0.85, alpha: 0.92)

            let path = stauntonPath(for: piece.kind, in: CGRect(x: 16, y: 12, width: size - 32, height: size - 24))
            fill.setFill()
            path.fill()

            stroke.setStroke()
            path.lineWidth = 4.2
            path.lineJoinStyle = .round
            path.lineCapStyle = .round
            path.stroke()

            // Inner detail lines for clarity
            drawPieceDetails(for: piece.kind, strokeColor: stroke, in: CGRect(x: 16, y: 12, width: size - 32, height: size - 24))
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        textureCache[key] = texture
        return texture
    }

    private func stauntonPath(for kind: PieceKind, in rect: CGRect) -> UIBezierPath {
        let w = rect.width
        let h = rect.height
        let x0 = rect.minX
        let y0 = rect.minY
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: x0 + nx * w, y: y0 + ny * h)
        }

        let path = UIBezierPath()
        switch kind {
        case .pawn:
            path.addArc(withCenter: pt(0.5, 0.27), radius: w * 0.17, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            let body = UIBezierPath()
            body.move(to: pt(0.37, 0.42))
            body.addLine(to: pt(0.63, 0.42))
            body.addQuadCurve(to: pt(0.76, 0.84), controlPoint: pt(0.63, 0.68))
            body.addLine(to: pt(0.82, 0.94))
            body.addLine(to: pt(0.18, 0.94))
            body.addLine(to: pt(0.24, 0.84))
            body.addQuadCurve(to: pt(0.37, 0.42), controlPoint: pt(0.37, 0.68))
            body.close()
            path.append(body)

        case .rook:
            path.move(to: pt(0.22, 0.16))
            path.addLine(to: pt(0.33, 0.16))
            path.addLine(to: pt(0.33, 0.26))
            path.addLine(to: pt(0.44, 0.26))
            path.addLine(to: pt(0.44, 0.16))
            path.addLine(to: pt(0.56, 0.16))
            path.addLine(to: pt(0.56, 0.26))
            path.addLine(to: pt(0.67, 0.26))
            path.addLine(to: pt(0.67, 0.16))
            path.addLine(to: pt(0.78, 0.16))
            path.addLine(to: pt(0.78, 0.36))
            path.addLine(to: pt(0.69, 0.42))
            path.addLine(to: pt(0.72, 0.82))
            path.addLine(to: pt(0.83, 0.94))
            path.addLine(to: pt(0.17, 0.94))
            path.addLine(to: pt(0.28, 0.82))
            path.addLine(to: pt(0.31, 0.42))
            path.addLine(to: pt(0.22, 0.36))
            path.close()

        case .bishop:
            path.addArc(withCenter: pt(0.5, 0.14), radius: w * 0.06, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            let body = UIBezierPath()
            body.move(to: pt(0.50, 0.20))
            body.addQuadCurve(to: pt(0.72, 0.56), controlPoint: pt(0.76, 0.34))
            body.addLine(to: pt(0.65, 0.66))
            body.addLine(to: pt(0.75, 0.84))
            body.addLine(to: pt(0.83, 0.94))
            body.addLine(to: pt(0.17, 0.94))
            body.addLine(to: pt(0.25, 0.84))
            body.addLine(to: pt(0.35, 0.66))
            body.addLine(to: pt(0.28, 0.56))
            body.addQuadCurve(to: pt(0.50, 0.20), controlPoint: pt(0.24, 0.34))
            body.close()
            path.append(body)

        case .knight:
            path.move(to: pt(0.35, 0.94))
            path.addLine(to: pt(0.84, 0.94))
            path.addLine(to: pt(0.78, 0.82))
            path.addQuadCurve(to: pt(0.76, 0.30), controlPoint: pt(0.86, 0.52))
            path.addQuadCurve(to: pt(0.52, 0.12), controlPoint: pt(0.68, 0.14))
            path.addLine(to: pt(0.44, 0.20))
            path.addLine(to: pt(0.36, 0.14))
            path.addLine(to: pt(0.34, 0.26))
            path.addLine(to: pt(0.17, 0.44))
            path.addQuadCurve(to: pt(0.24, 0.56), controlPoint: pt(0.14, 0.54))
            path.addLine(to: pt(0.45, 0.48))
            path.addQuadCurve(to: pt(0.30, 0.82), controlPoint: pt(0.50, 0.64))
            path.addLine(to: pt(0.18, 0.94))
            path.close()

        case .queen:
            let crownPoints: [CGPoint] = [
                pt(0.14, 0.30), pt(0.32, 0.52), pt(0.34, 0.20),
                pt(0.46, 0.48), pt(0.50, 0.16), pt(0.54, 0.48),
                pt(0.66, 0.20), pt(0.68, 0.52), pt(0.86, 0.30),
                pt(0.74, 0.78), pt(0.83, 0.94), pt(0.17, 0.94),
                pt(0.26, 0.78)
            ]
            path.move(to: crownPoints[0])
            for p in crownPoints.dropFirst() { path.addLine(to: p) }
            path.close()
            for tip in [pt(0.14, 0.26), pt(0.34, 0.16), pt(0.50, 0.12), pt(0.66, 0.16), pt(0.86, 0.26)] {
                let dot = UIBezierPath(arcCenter: tip, radius: w * 0.045, startAngle: 0, endAngle: .pi * 2, clockwise: true)
                path.append(dot)
            }

        case .king:
            // Cross on top
            let cross = UIBezierPath()
            cross.move(to: pt(0.46, 0.07))
            cross.addLine(to: pt(0.54, 0.07))
            cross.addLine(to: pt(0.54, 0.15))
            cross.addLine(to: pt(0.62, 0.15))
            cross.addLine(to: pt(0.62, 0.22))
            cross.addLine(to: pt(0.54, 0.22))
            cross.addLine(to: pt(0.54, 0.30))
            cross.addLine(to: pt(0.46, 0.30))
            cross.addLine(to: pt(0.46, 0.22))
            cross.addLine(to: pt(0.38, 0.22))
            cross.addLine(to: pt(0.38, 0.15))
            cross.addLine(to: pt(0.46, 0.15))
            cross.close()
            path.append(cross)

            let body = UIBezierPath()
            body.move(to: pt(0.50, 0.30))
            body.addQuadCurve(to: pt(0.82, 0.44), controlPoint: pt(0.74, 0.28))
            body.addQuadCurve(to: pt(0.72, 0.78), controlPoint: pt(0.84, 0.62))
            body.addLine(to: pt(0.83, 0.94))
            body.addLine(to: pt(0.17, 0.94))
            body.addLine(to: pt(0.28, 0.78))
            body.addQuadCurve(to: pt(0.18, 0.44), controlPoint: pt(0.16, 0.62))
            body.addQuadCurve(to: pt(0.50, 0.30), controlPoint: pt(0.26, 0.28))
            body.close()
            path.append(body)
        }
        return path
    }

    private func drawPieceDetails(for kind: PieceKind, strokeColor: UIColor, in rect: CGRect) {
        let w = rect.width
        let h = rect.height
        let x0 = rect.minX
        let y0 = rect.minY
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: x0 + nx * w, y: y0 + ny * h)
        }

        let detail = UIBezierPath()
        detail.lineWidth = 3.2
        detail.lineCapStyle = .round
        strokeColor.setStroke()

        // Base collar line for all pieces
        detail.move(to: pt(0.26, 0.83))
        detail.addLine(to: pt(0.74, 0.83))

        if kind == .bishop {
            detail.move(to: pt(0.44, 0.38))
            detail.addLine(to: pt(0.56, 0.50))
            detail.move(to: pt(0.56, 0.38))
            detail.addLine(to: pt(0.44, 0.50))
        } else if kind == .king {
            detail.move(to: pt(0.50, 0.32))
            detail.addLine(to: pt(0.50, 0.76))
        } else if kind == .knight {
            let eye = UIBezierPath(arcCenter: pt(0.35, 0.34), radius: w * 0.032, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            strokeColor.setFill()
            eye.fill()
        }
        detail.stroke()
    }
}
