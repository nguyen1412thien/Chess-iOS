import SpriteKit
import UIKit

extension Chess2DBoardScene {
    var liftedElevation: CGFloat { reduceMotion ? 0.22 : 1.0 }
    var pieceSide: CGFloat { squareSize * 0.90 }

    func repositionAllPieces() {
        let side = pieceSide
        for (sq, node) in pieceNodes {
            let sx = node.face.xScale
            let sy = node.face.yScale
            node.face.setScale(1.0)
            node.face.size = CGSize(width: side, height: side)
            node.face.xScale = sx
            node.face.yScale = sy
            setElevation(node.elevation, on: node)
            node.position = pointForSquare(sq)
        }
    }

    // MARK: - Elevation & Layering

    func setElevation(_ elevation: CGFloat, on node: PieceNode) {
        let profile = theme.animationProfile
        node.elevation = elevation
        node.face.position.y = squareSize * profile.liftHeightRatio * elevation
        node.face.setScale(1 + profile.liftScale * elevation)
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
                node.zPosition = PieceZOrder.selected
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
                node.run(.sequence([
                    elevationAction(for: node, from: node.elevation, to: 0, duration: duration),
                    .run { [weak node] in node?.zPosition = PieceZOrder.resting }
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
        node.isSelected = false
        node.face.removeAllActions()
        node.face.position = .zero
        node.face.setScale(1)
        setElevation(0, on: node)
    }

    func finishInFlightAnimationIfNeeded() {
        for previous in movingPieces {
            resetPieceAppearance(previous)
            if let square = pieceNodes.first(where: { $0.value === previous })?.key {
                previous.position = pointForSquare(square)
                movePiece(previous, to: pieceLayer, zPosition: PieceZOrder.resting)
            } else {
                previous.removeFromParent()
            }
        }
        movingPieces.removeAll()

        capturedPieceNode?.removeAllActions()
        capturedPieceNode?.removeFromParent()
        capturedPieceNode = nil
    }

    func prepareMoverForFlight(_ mover: PieceNode) {
        mover.removeAllActions()
        mover.alpha = 1
        mover.isSelected = false
        mover.face.removeAction(forKey: "restore")
        mover.face.removeAction(forKey: "promote")
        if mover.elevation == 0 {
            mover.face.position = .zero
            mover.face.setScale(1)
        }
        movePiece(mover, to: movingPieceLayer, zPosition: PieceZOrder.moving)
    }

    func moveTravelDuration(distance: Double, isCheck: Bool) -> TimeInterval {
        if reduceMotion { return 0.13 }
        let profile = theme.animationProfile
        let base = min(profile.travelMaxDuration, profile.travelBaseDuration + profile.travelDistanceFactor * distance)
        return isCheck ? base * 0.88 : base
    }

    func travelProgress(_ time: CGFloat) -> CGFloat {
        let t = min(max(time, 0), 1)
        return t * t * t * (t * (t * 6 - 15) + 10)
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
                let endElevation = self.liftedElevation * 0.55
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
        let dipY: CGFloat = isCapture ? -0.015 : (isCheck ? -0.013 : -0.008)

        let poses: [(time: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
            (0, profile.liftHeightRatio * startElevation, raisedScale, raisedScale),
            (0.52, dipY, impactSquashX, impactSquashY),
            (0.80, isCapture ? 0.006 : 0.003, 0.997, 1.003),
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
        var rookFlight: (node: PieceNode, target: CGPoint)?
        if isCastle {
            let isKingSide = move.to.c > move.from.c
            let rookFrom = Square(r: move.from.r, c: isKingSide ? 7 : 0)
            let rookTo = Square(r: move.from.r, c: isKingSide ? 5 : 3)
            if let rookNode = pieceNodes.removeValue(forKey: rookFrom) {
                pieceNodes[rookTo] = rookNode
                movingPieces.append(rookNode)
                prepareMoverForFlight(rookNode)
                rookFlight = (rookNode, pointForSquare(rookTo))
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

        let motion = travelAction(to: target, duration: travel, mover: mover, pieceKind: movingPieceModel.kind)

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
