import SpriteKit
import UIKit

extension Chess2DBoardScene {
    var liftedElevation: CGFloat { reduceMotion ? 0.22 : 1.0 }
    var pieceSide: CGFloat { squareSize * 0.90 }

    func repositionAllPieces() {
        for (sq, node) in pieceNodes {
            if theme.isAnimatedPixelTheme {
                let assetName = (node.userData?["pixelAssetName"] as? String) ?? theme.pieceResourceName(for: node.piece)
                layoutPixelPieceNode(node, pieceKind: node.piece.kind, assetName: assetName, at: sq)
                if node.isSelected { node.zPosition = 60 }
            } else {
                let side = pieceSide
                node.face.setScale(1.0)
                node.face.size = CGSize(width: side, height: side)
                node.face.xScale = 1
                node.face.yScale = 1
                node.position = pointForSquare(sq)
            }
            setElevation(node.elevation, on: node)
        }
    }

    // MARK: - Elevation & Layering

    func setElevation(_ elevation: CGFloat, on node: PieceNode) {
        let profile = theme.animationProfile
        node.elevation = elevation
        let sign: CGFloat = node.face.xScale < 0 ? -1 : 1
        let baseY: CGFloat
        if theme.isAnimatedPixelTheme {
            let assetName = (node.userData?["pixelAssetName"] as? String) ?? theme.pieceResourceName(for: node.piece)
            baseY = pixelSpriteLayout(for: node.piece.kind, assetName: assetName, facingSign: sign).localPos.y
        } else {
            baseY = 0
        }
        node.face.position.y = baseY + squareSize * profile.liftHeightRatio * elevation
        let s = 1 + profile.liftScale * elevation
        node.face.xScale = sign * s
        node.face.yScale = s
    }

    func movePiece(_ piece: PieceNode, to layer: SKNode, zPosition: CGFloat) {
        if piece.parent !== layer {
            let scenePosition = piece.parent?.convert(piece.position, to: self) ?? piece.position
            piece.removeFromParent()
            layer.addChild(piece)
            piece.position = layer.convert(scenePosition, from: self)
        }
        piece.zPosition = zPosition
    }

    func elevationAction(for node: PieceNode, from start: CGFloat, to target: CGFloat, duration: TimeInterval) -> SKAction {
        let safeDuration = max(0.001, duration)
        let action = SKAction.customAction(withDuration: safeDuration) { [weak self] sprite, elapsed in
            guard let self, let piece = sprite as? PieceNode else { return }
            let t = min(1, elapsed / CGFloat(safeDuration))
            let smooth = t * t * (3 - 2 * t)
            self.setElevation(start + (target - start) * smooth, on: piece)
        }
        return .sequence([
            action,
            .run { [weak self, weak node] in
                if let node { self?.setElevation(target, on: node) }
            }
        ])
    }

    // MARK: - Selection

    func updateSelection() {
        for (square, node) in pieceNodes {
            let selected = (square == selectedSquare)
            guard !movingPieces.contains(where: { $0 === node }),
                  node !== draggedNode,
                  selected != node.isSelected else { continue }

            node.isSelected = selected
            node.removeAction(forKey: "pose")

            if selected {
                node.zPosition = theme.isAnimatedPixelTheme ? 60 : PieceZOrder.selected
                node.run(
                    elevationAction(
                        for: node,
                        from: node.elevation,
                        to: liftedElevation,
                        duration: reduceMotion ? 0.08 : 0.16
                    ),
                    withKey: "pose"
                )
            } else {
                let duration: TimeInterval = reduceMotion ? 0.06 : 0.11
                let restingZ = theme.isAnimatedPixelTheme ? pixelPieceZPosition(for: square) : PieceZOrder.resting
                node.run(.sequence([
                    elevationAction(for: node, from: node.elevation, to: 0, duration: duration),
                    .run { [weak node] in node?.zPosition = restingZ }
                ]), withKey: "pose")
                if selectedSquare == nil {
                    SoundManager.shared.playSoftMove()
                }
            }
        }
    }

    // MARK: - Audio Reporting

    func reportMoveContact(_ id: Int) {
        guard id != 0, lastReportedAudioID != id else { return }
        lastReportedAudioID = id
        DispatchQueue.main.async { [weak self] in
            self?.onMoveContact?(id)
        }
    }

    func reportUndoMoveContact(_ id: Int) {
        guard id != 0, lastReportedUndoAudioID != id else { return }
        lastReportedUndoAudioID = id
        DispatchQueue.main.async { [weak self] in
            self?.onUndoMoveContact?(id)
        }
    }

    // MARK: - Flight Helpers

    func resetPieceAppearance(_ node: PieceNode) {
        node.removeAllActions()
        node.alpha = 1
        node.zRotation = 0
        node.xScale = 1
        node.yScale = 1
        node.isSelected = false
        node.face.removeAllActions()
        node.face.colorBlendFactor = 0
        node.face.zRotation = 0
        if theme.isAnimatedPixelTheme {
            let facingSign: CGFloat = (node.piece.side == .black) ? -1 : 1
            let assetName = (node.userData?["pixelAssetName"] as? String) ?? theme.pieceResourceName(for: node.piece)
            let layout = pixelSpriteLayout(for: node.piece.kind, assetName: assetName, facingSign: facingSign)
            node.face.size = layout.size
            node.face.position = layout.localPos
            node.face.xScale = facingSign
        } else {
            node.face.position = .zero
            node.face.xScale = 1
        }
        node.face.yScale = 1
        setElevation(0, on: node)
    }

    func finishInFlightAnimationIfNeeded() {
        for previous in movingPieces {
            resetPieceAppearance(previous)
            if let square = pieceNodes.first(where: { $0.value === previous })?.key {
                let restingZ: CGFloat
                if theme.isAnimatedPixelTheme {
                    normalizePixelPiecePlacement(previous, at: square)
                    restingZ = pixelPieceZPosition(for: square)
                } else {
                    previous.position = pointForSquare(square)
                    restingZ = PieceZOrder.resting
                }
                movePiece(previous, to: pieceLayer, zPosition: restingZ)
                startPixelIdleIfNeeded(on: previous)
            } else {
                previous.removeFromParent()
            }
        }
        movingPieces.removeAll()

        pieceLayer.enumerateChildNodes(withName: "dyingPixelVictim") { node, _ in
            node.removeAllActions()
            node.removeFromParent()
        }
        movingPieceLayer.enumerateChildNodes(withName: "pixelProjectile") { node, _ in
            node.removeAllActions()
            node.removeFromParent()
        }
        capturedPieceNode?.removeAllActions()
        capturedPieceNode?.face.removeAllActions()
        capturedPieceNode?.removeFromParent()
        capturedPieceNode = nil
    }

    func startPixelIdleIfNeeded(on node: PieceNode) {
        playPixelState(.idle, on: node, repeatForever: true)
    }

    func prepareMoverForFlight(_ mover: PieceNode) {
        mover.removeAllActions()
        mover.alpha = 1
        mover.isSelected = false
        mover.face.removeAction(forKey: "restore")
        mover.face.removeAction(forKey: "promote")
        if mover.elevation == 0 && !theme.isAnimatedPixelTheme {
            mover.face.position = .zero
            mover.face.setScale(1)
        }
        movePiece(mover, to: movingPieceLayer, zPosition: theme.isAnimatedPixelTheme ? 60 : PieceZOrder.moving)
    }

    func moveTravelDuration(distance: Double, isCheck: Bool) -> TimeInterval {
        if reduceMotion { return 0.13 }
        let profile = theme.animationProfile
        let base = min(profile.travelMaxDuration, profile.travelBaseDuration + profile.travelDistanceFactor * distance)
        return isCheck ? base * 0.88 : base
    }

    func travelProgress(_ time: CGFloat) -> CGFloat {
        let t = min(max(time, 0), 1)
        return 1 - pow(1 - t, 3)
    }

    func travelAction(to target: CGPoint, duration: TimeInterval, mover: PieceNode, pieceKind: PieceKind) -> SKAction {
        let safeDuration = max(0.001, duration)
        let origin = mover.position
        let delta = CGVector(dx: target.x - origin.x, dy: target.y - origin.y)
        let initialElevation = mover.elevation
        let profile = theme.animationProfile
        let arcRatio = pieceKind == .knight ? profile.knightArcHeightRatio : profile.normalArcHeightRatio

        return SKAction.customAction(withDuration: safeDuration) { [weak self] sprite, elapsed in
            guard let self, let node = sprite as? PieceNode else { return }
            let time = min(1, elapsed / CGFloat(safeDuration))
            let progress = self.travelProgress(time)
            node.position = CGPoint(x: origin.x + delta.dx * progress, y: origin.y + delta.dy * progress)
            if !self.reduceMotion {
                let endElevation = self.liftedElevation * 0.35
                let baseElev = initialElevation + (endElevation - initialElevation) * progress
                let arc = sin(.pi * progress) * (arcRatio / max(0.01, profile.liftHeightRatio))
                let elev = min(1.20, baseElev + arc)
                self.setElevation(elev, on: node)
            } else {
                let elev = initialElevation + (self.liftedElevation - initialElevation) * progress
                self.setElevation(elev, on: node)
            }
        }
    }

    func landing(
        for node: PieceNode,
        from elevation: CGFloat,
        isCapture: Bool = false,
        isCheck: Bool = false,
        onContact: (() -> Void)? = nil
    ) -> SKAction {
        if reduceMotion {
            return .sequence([
                .run { onContact?() },
                elevationAction(for: node, from: elevation, to: 0, duration: 0.075)
            ])
        }

        let startElevation = min(elevation, max(0.35 * liftedElevation, node.elevation))
        let profile = theme.animationProfile
        let duration = isCheck
            ? profile.checkLandingDuration
            : (isCapture ? profile.captureLandingDuration : profile.landingDuration)
        let raisedScale = 1 + profile.liftScale * startElevation
        let impactSquashX = isCapture ? profile.captureSquashX : profile.squashX
        let impactSquashY = isCapture ? profile.captureSquashY : profile.squashY
        let dipY: CGFloat = isCapture ? -0.010 : -0.005

        let poses: [(time: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
            (0, profile.liftHeightRatio * startElevation, raisedScale, raisedScale),
            (0.55, dipY, impactSquashX, impactSquashY),
            (1, 0, 1, 1)
        ]

        let impact = SKAction.customAction(withDuration: duration) { [weak self] sprite, elapsed in
            guard let self, let piece = sprite as? PieceNode else { return }
            let progress = min(1, elapsed / CGFloat(duration))
            let next = poses.dropFirst().firstIndex { progress <= $0.time } ?? (poses.count - 1)
            let start = poses[next - 1]
            let end = poses[next]
            let t = (progress - start.time) / (end.time - start.time)
            let eased = t * t * (3 - 2 * t)
            self.setElevation(next == 1 ? startElevation * (1 - eased) : 0, on: piece)
            piece.face.position.y = self.squareSize * (start.y + (end.y - start.y) * eased)
            piece.face.xScale = start.width + (end.width - start.width) * eased
            piece.face.yScale = start.height + (end.height - start.height) * eased
        }

        return .sequence([
            .run { onContact?() },
            impact,
            .run { [weak self, weak node] in
                if let node { self?.setElevation(0, on: node) }
            }
        ])
    }

    // MARK: - Move Animation

    func animateMove(
        _ move: Move,
        prevState: ChessState,
        mover: PieceNode,
        audioID: Int,
        isCheck: Bool
    ) {
        awaitingMoveContact = true
        finishInFlightAnimationIfNeeded()

        let movingPieceModel = prevState[move.from] ?? mover.piece
        let isEnPassant = movingPieceModel.kind == .pawn && move.from.c != move.to.c && prevState[move.to] == nil
        let capturedSquare = isEnPassant ? Square(r: move.from.r, c: move.to.c) : move.to
        let isCastle = movingPieceModel.kind == .king && abs(move.to.c - move.from.c) == 2

        capturedPieceNode = pieceNodes.removeValue(forKey: capturedSquare)
        if let capturedPieceNode {
            resetPieceAppearance(capturedPieceNode)
            capturedPieceNode.zPosition = PieceZOrder.captured
        }

        pieceNodes.removeValue(forKey: move.from)
        pieceNodes[move.to] = mover
        movingPieces.append(mover)
        prepareMoverForFlight(mover)

        // Castling rook parallel setup
        var rookFlight: (node: PieceNode, target: CGPoint, toSquare: Square)?
        if isCastle {
            let isKingSide = move.to.c > move.from.c
            let rookFrom = Square(r: move.from.r, c: isKingSide ? 7 : 0)
            let rookTo = Square(r: move.from.r, c: isKingSide ? 5 : 3)
            if let rookNode = pieceNodes.removeValue(forKey: rookFrom) {
                pieceNodes[rookTo] = rookNode
                movingPieces.append(rookNode)
                prepareMoverForFlight(rookNode)
                rookFlight = (rookNode, pointForSquare(rookTo), rookTo)
            }
        }

        let isDraggedDrop = pendingDraggedDrop
        pendingDraggedDrop = false

        let isCapture = capturedPieceNode != nil
        let target = pointForSquare(move.to)
        let travel: TimeInterval
        if isDraggedDrop {
            travel = reduceMotion ? 0.05 : 0.09
        } else {
            let distance = Double(hypot(target.x - mover.position.x, target.y - mover.position.y) / squareSize)
            travel = moveTravelDuration(distance: distance, isCheck: isCheck)
        }

        let startPos = mover.position

        if theme.isAnimatedPixelTheme {
            mover.zPosition = PieceZOrder.moving + 50
            let spec = theme.pixelSpec ?? .minifolksSpec
            let isWhite = movingPieceModel.side == .white

            if let rookFlight {
                let rookStart = rookFlight.node.position
                let rookDur = isDraggedDrop ? 0.22 : pixelWalkDuration(from: rookStart, to: rookFlight.target)
                rookFlight.node.zPosition = PieceZOrder.moving + 40
                playPixelState(.walk, on: rookFlight.node, repeatForever: true, facingDX: rookFlight.target.x - rookStart.x)
                let rookMove = SKAction.move(to: rookFlight.target, duration: rookDur)
                rookMove.timingMode = .linear
                rookFlight.node.run(.sequence([
                    rookMove,
                    .run { [weak self, weak rookNode = rookFlight.node] in
                        guard let self, let rookNode else { return }
                        self.movePiece(rookNode, to: self.pieceLayer, zPosition: self.pixelPieceZPosition(for: rookFlight.toSquare))
                        self.normalizePixelPiecePlacement(rookNode, at: rookFlight.toSquare)
                        self.movingPieces.removeAll { $0 === rookNode }
                        self.playPixelState(.idle, on: rookNode, repeatForever: true)
                    }
                ]), withKey: "flight")
            }

            if isCapture, let victim = capturedPieceNode {
                self.capturedPieceNode = nil
                victim.name = "dyingPixelVictim"
                let dx = target.x - startPos.x
                let dy = target.y - startPos.y
                let isRanged = (movingPieceModel.kind == .queen || movingPieceModel.kind == .bishop)
                let isMagic = (movingPieceModel.kind == .queen)
                let attackerAsset = theme.pieceResourceName(for: movingPieceModel)
                let victimAsset = theme.pieceResourceName(for: victim.piece)
                let atkDur = PixelSpriteAnimator.shared.duration(assetName: attackerAsset, state: .attack, spec: spec)
                let dieDur = PixelSpriteAnimator.shared.duration(assetName: victimAsset, state: .die, spec: spec)

                if isRanged {
                    let releaseDelay = atkDur * 0.50
                    let flightDur = pixelProjectileDuration(from: startPos, to: target)
                    let walkDur = pixelWalkDuration(from: startPos, to: target)
                    let waitBeforeWalk = max(0.10, (releaseDelay + flightDur + dieDur + 0.30) - atkDur)

                    playPixelState(.attack, on: mover, repeatForever: false, facingDX: dx)

                    let frames = PixelSpriteAnimator.shared.projectileTextures(isMagic: isMagic, isWhite: isWhite)
                    let proj = SKSpriteNode(texture: frames[0])
                    proj.name = "pixelProjectile"
                    let texSize = frames[0].size()
                    if isMagic {
                        proj.size = CGSize(width: squareSize * 0.62, height: squareSize * 0.62)
                    } else {
                        let w = squareSize * 0.72
                        let h = max(squareSize * 0.26, w * (texSize.height / max(1, texSize.width)))
                        proj.size = CGSize(width: w, height: h)
                    }
                    let projStart = CGPoint(x: startPos.x, y: startPos.y + squareSize * 0.08)
                    proj.position = projStart
                    proj.zPosition = 500
                    proj.zRotation = atan2(dy, dx)
                    if frames.count > 1 {
                        proj.run(.repeatForever(.animate(with: frames, timePerFrame: 0.065)))
                    }

                    let fly = SKAction.move(to: target, duration: flightDur)
                    fly.timingMode = .linear
                    proj.isHidden = true
                    movingPieceLayer.addChild(proj)
                    proj.run(.sequence([
                        .wait(forDuration: releaseDelay),
                        .unhide(),
                        fly,
                        .removeFromParent(),
                        .run { [weak self, weak victim] in
                            guard let self else { return }
                            self.spawnPixelImpact(at: target, isMagic: isMagic, isWhite: isWhite)
                            self.reportMoveContact(audioID)
                            if let victim {
                                self.triggerPixelDie(victim: victim, facingDX: -dx, dieDur: dieDur)
                            }
                        }
                    ]))

                    let walkMove = SKAction.move(to: target, duration: walkDur)
                    walkMove.timingMode = .linear
                    mover.run(.sequence([
                        .wait(forDuration: atkDur),
                        .run { [weak self, weak mover] in
                            if let mover { self?.playPixelState(.idle, on: mover, repeatForever: true) }
                        },
                        .wait(forDuration: waitBeforeWalk),
                        .run { [weak self, weak mover] in
                            if let mover { self?.playPixelState(.walk, on: mover, repeatForever: true, facingDX: dx) }
                        },
                        walkMove,
                        .run { [weak self, weak mover, weak victim] in
                            victim?.removeFromParent()
                            guard let self, let mover else { return }
                            self.finishPixelMove(mover: mover, targetSquare: move.to, move: move, movingPieceModel: movingPieceModel)
                        }
                    ]), withKey: "flight")
                } else {
                    let dist = max(1, hypot(dx, dy))
                    let offset = squareSize * 0.30
                    let approachPos = CGPoint(x: target.x - (dx / dist) * offset, y: target.y - (dy / dist) * offset)
                    let walkDur = isDraggedDrop ? 0.18 : pixelWalkDuration(from: startPos, to: approachPos)
                    let approachMove = SKAction.move(to: approachPos, duration: walkDur)
                    approachMove.timingMode = .linear
                    let hitDelay = atkDur * 0.45
                    let postHitWait = max(0.06, max(atkDur, hitDelay + dieDur + 0.20) - hitDelay)
                    let stepIn = SKAction.move(to: target, duration: 0.18)
                    stepIn.timingMode = .linear

                    playPixelState(.walk, on: mover, repeatForever: true, facingDX: dx)

                    mover.run(.sequence([
                        approachMove,
                        .run { [weak self, weak mover] in
                            if let mover { self?.playPixelState(.attack, on: mover, repeatForever: false, facingDX: dx) }
                        },
                        .wait(forDuration: hitDelay),
                        .run { [weak self, weak victim] in
                            guard let self else { return }
                            self.spawnPixelImpact(at: target, isMagic: false, isWhite: isWhite)
                            self.reportMoveContact(audioID)
                            if let victim {
                                self.triggerPixelDie(victim: victim, facingDX: -dx, dieDur: dieDur)
                            }
                        },
                        .wait(forDuration: postHitWait),
                        .run { [weak self, weak mover] in
                            if let mover { self?.playPixelState(.walk, on: mover, repeatForever: true, facingDX: dx) }
                        },
                        stepIn,
                        .run { [weak self, weak mover, weak victim] in
                            victim?.removeFromParent()
                            guard let self, let mover else { return }
                            self.finishPixelMove(mover: mover, targetSquare: move.to, move: move, movingPieceModel: movingPieceModel)
                        }
                    ]), withKey: "flight")
                }
                return
            }

            let walkDur = isDraggedDrop ? 0.18 : pixelWalkDuration(from: startPos, to: target)
            playPixelState(.walk, on: mover, repeatForever: true, facingDX: target.x - startPos.x)
            let walkMove = SKAction.move(to: target, duration: walkDur)
            walkMove.timingMode = .linear
            mover.run(.sequence([
                walkMove,
                .run { [weak self, weak mover] in
                    guard let self, let mover else { return }
                    self.capturedPieceNode?.removeFromParent()
                    self.capturedPieceNode = nil
                    self.reportMoveContact(audioID)
                    self.finishPixelMove(mover: mover, targetSquare: move.to, move: move, movingPieceModel: movingPieceModel)
                }
            ]), withKey: "flight")
            return
        }

        if let rookFlight {
            let rookDist = Double(hypot(rookFlight.target.x - rookFlight.node.position.x, rookFlight.target.y - rookFlight.node.position.y) / squareSize)
            let rookTravel = max(travel, moveTravelDuration(distance: rookDist, isCheck: false))
            let rookMotion = travelAction(to: rookFlight.target, duration: rookTravel, mover: rookFlight.node, pieceKind: .rook)
            rookFlight.node.run(.sequence([
                rookMotion,
                .run { [weak rookNode = rookFlight.node] in rookNode?.position = rookFlight.target },
                landing(for: rookFlight.node, from: liftedElevation * 0.55, isCapture: false, isCheck: false),
                .run { [weak self, weak rookNode = rookFlight.node] in
                    guard let self, let rookNode else { return }
                    self.movePiece(rookNode, to: self.pieceLayer, zPosition: PieceZOrder.resting)
                    self.movingPieces.removeAll { $0 === rookNode }
                }
            ]), withKey: "flight")
        }

        let motion = travelAction(to: target, duration: travel, mover: mover, pieceKind: movingPieceModel.kind)

        mover.run(.sequence([
            motion,
            .run { [weak self, weak mover] in
                guard let self, let mover else { return }
                mover.position = target
                self.capturedPieceNode?.removeFromParent()
                self.capturedPieceNode = nil
                self.awaitingMoveContact = false

                if let promotedKind = move.promotion {
                    let promotedPiece = Piece(side: movingPieceModel.side, kind: promotedKind)
                    mover.piece = promotedPiece
                    mover.face.texture = self.pieceTexture(for: promotedPiece)
                    if !self.reduceMotion {
                        mover.face.run(.sequence([
                            .scale(to: 1.07, duration: 0.09),
                            .scale(to: 1.0, duration: 0.09)
                        ]), withKey: "promote")
                    }
                }
                self.refreshHighlightsAndHints()
            },
            landing(
                for: mover,
                from: liftedElevation * 0.55,
                isCapture: isCapture,
                isCheck: isCheck,
                onContact: { [weak self] in
                    self?.reportMoveContact(audioID)
                }
            ),
            .run { [weak self, weak mover] in
                guard let self, let mover else { return }
                self.movePiece(mover, to: self.pieceLayer, zPosition: PieceZOrder.resting)
                self.movingPieces.removeAll { $0 === mover }
                self.updateSelection()
            }
        ]), withKey: "flight")
    }

    // MARK: - Pixel Animation Helpers

    private func pixelWalkDuration(from start: CGPoint, to end: CGPoint) -> TimeInterval {
        let distTiles = hypot(end.x - start.x, end.y - start.y) / max(1, squareSize)
        return min(1.25, max(0.42, 0.14 + TimeInterval(distTiles) * 0.26))
    }

    private func pixelProjectileDuration(from start: CGPoint, to end: CGPoint) -> TimeInterval {
        let distTiles = hypot(end.x - start.x, end.y - start.y) / max(1, squareSize)
        return min(0.70, max(0.34, 0.18 + TimeInterval(distTiles) * 0.11))
    }

    private func triggerPixelDie(victim: PieceNode, facingDX: CGFloat, dieDur: TimeInterval) {
        victim.removeAllActions()
        victim.face.removeAllActions()
        playPixelState(.die, on: victim, repeatForever: false, facingDX: facingDX)
        victim.run(.sequence([
            .wait(forDuration: dieDur + 0.14),
            .fadeOut(withDuration: 0.22),
            .removeFromParent()
        ]))
    }

    private func finishPixelMove(mover: PieceNode, targetSquare: Square, move: Move, movingPieceModel: Piece) {
        awaitingMoveContact = false
        if let promotedKind = move.promotion {
            let promotedPiece = Piece(side: movingPieceModel.side, kind: promotedKind)
            mover.piece = promotedPiece
            let newAsset = theme.pieceResourceName(for: promotedPiece)
            mover.userData = mover.userData ?? NSMutableDictionary()
            mover.userData?["pixelAssetName"] = newAsset
            mover.userData?["pixelPieceKind"] = promotedPiece.kind.rawValue
            mover.userData?["pixelIsRoyal"] = (promotedPiece.kind == .king || promotedPiece.kind == .queen)
            mover.face.texture = pieceTexture(for: promotedPiece)
        }
        movePiece(mover, to: pieceLayer, zPosition: pixelPieceZPosition(for: targetSquare))
        normalizePixelPiecePlacement(mover, at: targetSquare)
        refreshHighlightsAndHints()
        movingPieces.removeAll { $0 === mover }
        playPixelState(.idle, on: mover, repeatForever: true)
        updateSelection()
    }

    private func spawnPixelImpact(at pos: CGPoint, isMagic: Bool, isWhite: Bool) {
        let color: UIColor = isMagic
            ? (isWhite ? UIColor(red: 0.45, green: 0.90, blue: 1.0, alpha: 1) : UIColor(red: 0.98, green: 0.28, blue: 0.48, alpha: 1))
            : UIColor(red: 1.0, green: 0.92, blue: 0.55, alpha: 1)
        for i in 0..<6 {
            let spark = SKSpriteNode(color: color, size: CGSize(width: 4, height: 4))
            spark.position = pos
            spark.zPosition = 510
            movingPieceLayer.addChild(spark)
            let angle = CGFloat(i) * (.pi * 2 / 6) + CGFloat.random(in: -0.25...0.25)
            let radius = squareSize * CGFloat.random(in: 0.22...0.38)
            let target = CGPoint(x: pos.x + cos(angle) * radius, y: pos.y + sin(angle) * radius)
            spark.run(.sequence([
                .group([
                    .move(to: target, duration: 0.20),
                    .fadeOut(withDuration: 0.20),
                    .scale(to: 0.3, duration: 0.20)
                ]),
                .removeFromParent()
            ]))
        }
    }

    // MARK: - Undo Chain Animation

    /// Returns states from final undone state (`states[0]`) forward to `prevState` (`states.last`).
    /// `moves` is ordered newest-first (`moves[0]` was played last).
    func undoStates(from undoneState: ChessState, moves: [Move]) -> [ChessState]? {
        var states: [ChessState] = [undoneState]
        var current = undoneState
        for move in moves.reversed() {
            guard let next = ChessEngine.apply(move, to: current) else { return nil }
            states.append(next)
            current = next
        }
        return states
    }

    func runUndoStep(_ moves: [Move], states: [ChessState], index: Int, audioID: Int) {
        let move = moves[index]
        let isFinal = (index == moves.count - 1)
        let restoredState = states[moves.count - 1 - index]
        let stateBeforeUndo = states[moves.count - index]

        guard let mover = pieceNodes[move.to] else {
            undoChainActive = false
            awaitingMoveContact = false
            rebuildPieces()
            reportUndoMoveContact(audioID)
            refreshHighlightsAndHints()
            return
        }

        undoChainActive = !isFinal
        animateUndo(
            move,
            mover: mover,
            stateAfterUndo: restoredState,
            stateBeforeUndo: stateBeforeUndo,
            audioID: isFinal ? audioID : nil,
            onFinished: isFinal ? nil : { [weak self] in
                self?.runUndoStep(moves, states: states, index: index + 1, audioID: audioID)
            }
        )
    }

    func animateUndo(
        _ move: Move,
        mover: PieceNode,
        stateAfterUndo: ChessState,
        stateBeforeUndo: ChessState,
        audioID: Int?,
        onFinished: (() -> Void)? = nil
    ) {
        let isIntermediate = onFinished != nil
        awaitingMoveContact = true
        finishInFlightAnimationIfNeeded()

        let originalPiece = stateAfterUndo[move.from] ?? mover.piece
        let isEnPassant = originalPiece.kind == .pawn && move.from.c != move.to.c && stateAfterUndo[move.to] == nil
        let capturedSquare = isEnPassant ? Square(r: move.from.r, c: move.to.c) : move.to
        let restoredCaptured = stateAfterUndo[capturedSquare]
        let isCastle = originalPiece.kind == .king && abs(move.to.c - move.from.c) == 2

        pieceNodes.removeValue(forKey: move.to)
        pieceNodes.removeValue(forKey: move.from)?.removeFromParent()
        pieceNodes[move.from] = mover
        movingPieces.append(mover)
        prepareMoverForFlight(mover)

        // Revert promoted pawn texture immediately on undo
        if move.promotion != nil {
            let pawnPiece = Piece(side: originalPiece.side, kind: .pawn)
            mover.piece = pawnPiece
            mover.face.texture = pieceTexture(for: pawnPiece)
        }

        // Restore captured piece (including en passant)
        if let restoredCaptured {
            let restoredNode = makePieceNode(piece: restoredCaptured)
            restoredNode.position = pointForSquare(capturedSquare)
            setElevation(0, on: restoredNode)
            restoredNode.alpha = 0
            restoredNode.face.setScale(0.88)
            restoredNode.zPosition = PieceZOrder.resting
            pieceLayer.addChild(restoredNode)
            pieceNodes[capturedSquare] = restoredNode
            let appearDuration = min(0.12, reduceMotion ? 0.08 : 0.12)
            restoredNode.run(.group([
                .fadeIn(withDuration: appearDuration),
                .run { [weak restoredNode] in
                    restoredNode?.face.run(.scale(to: 1, duration: appearDuration), withKey: "restore")
                }
            ]), withKey: "restore")
        }

        // Undo castling rook
        if isCastle {
            let isKingSide = move.to.c > move.from.c
            let rookCurrent = Square(r: move.from.r, c: isKingSide ? 5 : 3)
            let rookOrigin = Square(r: move.from.r, c: isKingSide ? 7 : 0)
            if let rookNode = pieceNodes.removeValue(forKey: rookCurrent) {
                pieceNodes[rookOrigin] = rookNode
                movingPieces.append(rookNode)
                prepareMoverForFlight(rookNode)
                let rookTarget = pointForSquare(rookOrigin)
                let rookDist = Double(hypot(rookTarget.x - rookNode.position.x, rookTarget.y - rookNode.position.y) / squareSize)
                let rookTravel = moveTravelDuration(distance: rookDist, isCheck: false)
                let rookMotion = travelAction(to: rookTarget, duration: rookTravel, mover: rookNode, pieceKind: .rook)
                rookNode.run(.sequence([
                    rookMotion,
                    .run { [weak rookNode] in rookNode?.position = rookTarget },
                    landing(for: rookNode, from: liftedElevation * 0.55, isCapture: false, isCheck: false),
                    .run { [weak self, weak rookNode] in
                        guard let self, let rookNode else { return }
                        self.movePiece(rookNode, to: self.pieceLayer, zPosition: PieceZOrder.resting)
                        self.movingPieces.removeAll { $0 === rookNode }
                    }
                ]), withKey: "flight")
            }
        }

        let target = pointForSquare(move.from)
        let distance = Double(hypot(target.x - mover.position.x, target.y - mover.position.y) / squareSize)
        let travel = moveTravelDuration(distance: distance, isCheck: false)
        let motion = travelAction(to: target, duration: travel, mover: mover, pieceKind: originalPiece.kind)

        mover.run(.sequence([
            motion,
            .run { [weak self, weak mover] in
                guard let self, let mover else { return }
                mover.position = target
                guard !isIntermediate else { return }
                self.awaitingMoveContact = false
                self.refreshHighlightsAndHints()
            },
            landing(
                for: mover,
                from: liftedElevation * 0.55,
                isCapture: restoredCaptured != nil,
                onContact: { [weak self] in
                    guard let self, let audioID else { return }
                    self.reportUndoMoveContact(audioID)
                }
            ),
            .run { [weak self, weak mover] in
                guard let self, let mover else { return }
                self.movePiece(mover, to: self.pieceLayer, zPosition: PieceZOrder.resting)
                self.movingPieces.removeAll { $0 === mover }
                self.updateSelection()
                onFinished?()
            }
        ]), withKey: "flight")
    }

    // MARK: - Opening Cascade

    func animateOpeningCascade() {
        guard !reduceMotion else { return }

        let fileOrder = [3, 4, 2, 5, 1, 6, 0, 7]
        let fileRank = Dictionary(uniqueKeysWithValues: fileOrder.enumerated().map { ($1, $0) })
        let sortedSquares = pieceNodes.keys.sorted { lhs, rhs in
            let leftFile = fileRank[lhs.c] ?? lhs.c
            let rightFile = fileRank[rhs.c] ?? rhs.c
            if leftFile != rightFile { return leftFile < rightFile }
            let leftRow = abs(lhs.r * 2 - 7)
            let rightRow = abs(rhs.r * 2 - 7)
            if leftRow != rightRow { return leftRow < rightRow }
            return lhs.r < rhs.r
        }

        for (index, sq) in sortedSquares.enumerated() {
            guard let node = pieceNodes[sq] else { continue }
            node.removeAllActions()
            node.alpha = 0
            node.face.setScale(0.82)
            setElevation(0.65, on: node)

            let delay = Double(index) * 0.014
            let revealDuration: TimeInterval = 0.20
            node.run(.sequence([
                .wait(forDuration: delay),
                .group([
                    .fadeIn(withDuration: 0.14),
                    elevationAction(for: node, from: 0.65, to: 0, duration: revealDuration),
                    .run { [weak node] in
                        node?.face.run(.scale(to: 1.0, duration: revealDuration), withKey: "opening-scale")
                    }
                ])
            ]), withKey: "opening")
        }
    }
}
