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
                if theme.isAnimatedPixelTheme {
                    let assetName = theme.pieceResourceName(for: piece)
                    layoutPixelPieceNode(node, pieceKind: piece.kind, assetName: assetName, at: sq)
                    if node.isSelected { node.zPosition = 60 }
                } else {
                    node.zPosition = node.isSelected ? PieceZOrder.selected : PieceZOrder.resting
                }
                setElevation(node.isSelected ? liftedElevation : 0, on: node)
                pieceLayer.addChild(node)
                pieceNodes[sq] = node
            }
        }
    }

    func makePieceNode(piece: Piece) -> PieceNode {
        if theme.isAnimatedPixelTheme {
            let spec = theme.pixelSpec ?? .minifolksSpec
            let assetName = theme.pieceResourceName(for: piece)
            let frames = PixelSpriteAnimator.shared.textures(assetName: assetName, state: .idle, spec: spec)
            let firstTexture = frames.first ?? pieceTexture(for: piece)
            let node = PieceNode(piece: piece, texture: firstTexture)
            let facingSign: CGFloat = (piece.side == .black) ? -1.0 : 1.0
            let layout = pixelSpriteLayout(for: piece.kind, assetName: assetName, facingSign: facingSign)
            node.face.name = "pixelSprite"
            node.face.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            node.face.size = layout.size
            node.face.xScale = facingSign
            node.face.yScale = 1.0
            node.face.position = layout.localPos
            node.userData = node.userData ?? NSMutableDictionary()
            node.userData?["pixelAssetName"] = assetName
            node.userData?["pixelPieceKind"] = piece.kind.rawValue
            node.userData?["pixelSideIsWhite"] = (piece.side == .white)
            node.userData?["pixelIsRoyal"] = (piece.kind == .king || piece.kind == .queen)

            playPixelState(.idle, on: node, repeatForever: true, randomDelay: TimeInterval.random(in: 0...0.45))

            setElevation(0, on: node)
            return node
        }

        let node = PieceNode(piece: piece, texture: pieceTexture(for: piece))
        let side = pieceSide
        node.face.size = CGSize(width: side, height: side)
        setElevation(0, on: node)
        return node
    }

    private static let pixelAnimKey = "pixelAnim"

    func pixelContentHeightRatio(for kind: PieceKind) -> CGFloat {
        switch kind {
        case .pawn:   return 0.62
        case .rook:   return 0.70
        case .bishop: return 0.70
        case .queen:  return 0.84
        case .king:   return 0.88
        case .knight: return 1.12
        }
    }

    func pixelSpriteLayout(for kind: PieceKind, assetName: String, facingSign: CGFloat) -> (size: CGSize, localPos: CGPoint) {
        let spec = theme.pixelSpec ?? .minifolksSpec
        let s = squareSize
        let bbox = PixelSpriteAnimator.shared.normalizedContentBounds(assetName: assetName, spec: spec)
        let aspect = spec.frameSize.width / max(1, spec.frameSize.height)
        let targetContentH = pixelContentHeightRatio(for: kind) * s
        let maxContentH = s * (kind == .knight ? 1.15 : 0.92)
        let maxContentW = s * (kind == .knight ? 1.08 : 0.92)

        var spriteH = targetContentH / max(0.05, bbox.height)
        var spriteW = spriteH * aspect
        if spriteH * bbox.height > maxContentH {
            spriteH = maxContentH / bbox.height
            spriteW = spriteH * aspect
        }
        if spriteW * bbox.width > maxContentW {
            spriteW = maxContentW / bbox.width
            spriteH = spriteW / aspect
        }

        let localX = -(bbox.midX - 0.5) * spriteW * facingSign
        var localY = (-0.5 * s + 0.06 * s) - (bbox.minY - 0.5) * spriteH
        let contentTop = localY + (bbox.maxY - 0.5) * spriteH
        let maxTop = kind == .knight ? (0.64 * s) : (0.5 * s - 0.02 * s)
        if contentTop > maxTop {
            localY -= (contentTop - maxTop)
        }
        return (CGSize(width: spriteW, height: spriteH), CGPoint(x: localX, y: localY))
    }

    /// Chuẩn hóa size, tâm ngang nội dung, đáy chân (+0.06*s), clamp đỉnh (<= đỉnh ô - 0.02*s) và zPosition theo hàng
    func layoutPixelPieceNode(_ pieceNode: SKNode, pieceKind: PieceKind, assetName: String, at square: Square) {
        pieceNode.position = pointForSquare(square)
        pieceNode.zRotation = 0
        pieceNode.xScale = 1
        pieceNode.yScale = 1

        if let sprite = pixelSpriteNode(from: pieceNode) {
            let facingSign: CGFloat = sprite.xScale < 0 ? -1 : 1
            let layout = pixelSpriteLayout(for: pieceKind, assetName: assetName, facingSign: facingSign)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            sprite.size = layout.size
            sprite.texture?.filteringMode = .nearest
            sprite.xScale = facingSign
            sprite.yScale = 1
            sprite.zRotation = 0
            sprite.position = layout.localPos
        }

        if let ring = pieceNode.childNode(withName: "pixelPedestal") {
            ring.position = CGPoint(x: 0, y: -0.42 * squareSize)
            ring.zRotation = 0
        }

        pieceNode.zPosition = pixelPieceZPosition(for: square)
    }

    func pixelPieceZPosition(for square: Square) -> CGFloat {
        let visualRowFromBottom = isFlipped ? square.r : (7 - square.r)
        let normalizedFromTop = max(0, min(7, 7 - visualRowFromBottom))
        return 20 + CGFloat(normalizedFromTop)
    }

    func normalizePixelPiecePlacement(_ pieceNode: SKNode, at square: Square) {
        let kindRaw = pieceNode.userData?["pixelPieceKind"] as? String
        let kind = kindRaw.flatMap(PieceKind.init(rawValue:)) ?? (pieceNode as? PieceNode)?.piece.kind ?? .pawn
        let assetName = (pieceNode.userData?["pixelAssetName"] as? String)
            ?? (pieceNode as? PieceNode).map { theme.pieceResourceName(for: $0.piece) }
            ?? "minifolks_white_pawn"
        layoutPixelPieceNode(pieceNode, pieceKind: kind, assetName: assetName, at: square)
    }

    func pixelSpriteNode(from pieceNode: SKNode) -> SKSpriteNode? {
        if let child = pieceNode.childNode(withName: "pixelSprite") as? SKSpriteNode {
            return child
        }
        return pieceNode as? SKSpriteNode
    }

    @discardableResult
    func playPixelState(
        _ state: PixelAnimState,
        on pieceNode: SKNode,
        repeatForever: Bool,
        facingDX: CGFloat? = nil,
        randomDelay: TimeInterval = 0
    ) -> TimeInterval {
        guard theme.isAnimatedPixelTheme,
              let spec = theme.pixelSpec,
              let sprite = pixelSpriteNode(from: pieceNode),
              let assetName = pieceNode.userData?["pixelAssetName"] as? String else {
            return 0
        }

        if let dx = facingDX, abs(dx) > 1 {
            let baseScale = abs(sprite.xScale)
            let newSign: CGFloat = dx < 0 ? -1 : 1
            sprite.xScale = newSign * baseScale
            let bbox = PixelSpriteAnimator.shared.normalizedContentBounds(assetName: assetName, spec: spec)
            sprite.position.x = -(bbox.midX - 0.5) * sprite.size.width * newSign
        }

        sprite.removeAction(forKey: Self.pixelAnimKey)
        if let act = PixelSpriteAnimator.shared.action(
            assetName: assetName,
            state: state,
            spec: spec,
            repeatForever: repeatForever
        ) {
            if randomDelay > 0 {
                sprite.run(.sequence([.wait(forDuration: randomDelay), act]), withKey: Self.pixelAnimKey)
            } else {
                sprite.run(act, withKey: Self.pixelAnimKey)
            }
        }
        return PixelSpriteAnimator.shared.duration(assetName: assetName, state: state, spec: spec)
    }

    func pieceTexture(for piece: Piece) -> SKTexture {
        let key = "\(theme.rawValue)_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        if let cached = textureCache[key] { return cached }

        let resourceName = theme.pieceResourceName(for: piece)
        if theme.isAnimatedPixelTheme,
           let spec = theme.pixelSpec,
           let firstFrame = PixelSpriteAnimator.shared.textures(assetName: resourceName, state: .idle, spec: spec).first {
            textureCache[key] = firstFrame
            return firstFrame
        }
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
