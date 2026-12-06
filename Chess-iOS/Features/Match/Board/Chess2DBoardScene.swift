import SpriteKit
import UIKit

final class Chess2DBoardScene: SKScene {
    // Callbacks
    var onMoveContact: ((Int) -> Void)?
    var onUndoMoveContact: ((Int) -> Void)?
    var onSquareTapped: ((Square) -> Void)?
    var onPieceDragged: ((Square, Square) -> Void)?
    var onDeselect: (() -> Void)?

    // State
    var theme: ChessTheme = .classicWood
    var currentState: ChessState = .initial
    var isFlipped = false
    var selectedSquare: Square?
    var legalMoves: [Move] = []
    var lastMove: Move?
    var coachMove: Move?
    var inCheckSide: Side?
    var canInteract = true
    var activeTurn: Side = .white

    var lastMoveAudioID = 0
    var lastOpeningAnimationID = 0
    var lastUndoMoveAudioID = 0
    var hasRenderedOnce = false

    // Layout metrics
    var boardOrigin: CGPoint = .zero
    var squareSize: CGFloat = 40
    var frameMargin: CGFloat = 18

    // Layers
    let boardLayer = SKNode()
    let highlightLayer = SKNode()
    let pieceLayer = SKNode()
    let hintLayer = SKNode()
    let dragLayer = SKNode()

    var pieceNodes: [Square: SKSpriteNode] = [:]
    var textureCache: [String: SKTexture] = [:]

    // Dragging
    var draggingFrom: Square?
    var draggingNode: SKSpriteNode?
    var dragStartPoint: CGPoint = .zero
    var isDraggingPiece = false

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        boardLayer.zPosition = 0
        highlightLayer.zPosition = 10
        pieceLayer.zPosition = 20
        hintLayer.zPosition = 30
        dragLayer.zPosition = 50

        addChild(boardLayer)
        addChild(highlightLayer)
        addChild(pieceLayer)
        addChild(hintLayer)
        addChild(dragLayer)

        recalculateLayout()
        rebuildBoardSurface()
        syncPieces(animated: false, move: nil, audioID: 0)
        refreshHighlightsAndHints()
        hasRenderedOnce = true
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard size.width > 10 && size.height > 10 else { return }
        recalculateLayout()
        rebuildBoardSurface()
        repositionAllPieces()
        refreshHighlightsAndHints()
    }

    func recalculateLayout() {
        let side = min(size.width, size.height)
        frameMargin = max(14, side * 0.048)
        let playable = max(80, side - frameMargin * 2)
        squareSize = playable / 8.0
        let totalSide = playable + frameMargin * 2
        boardOrigin = CGPoint(
            x: (size.width - totalSide) / 2 + frameMargin,
            y: (size.height - totalSide) / 2 + frameMargin
        )
    }

    func pointForSquare(_ sq: Square) -> CGPoint {
        let displayCol = isFlipped ? (7 - sq.c) : sq.c
        // In SpriteKit, y=0 is bottom. Rank 8 (r=0) is at top when not flipped.
        let displayRowFromBottom = isFlipped ? sq.r : (7 - sq.r)
        return CGPoint(
            x: boardOrigin.x + (CGFloat(displayCol) + 0.5) * squareSize,
            y: boardOrigin.y + (CGFloat(displayRowFromBottom) + 0.5) * squareSize
        )
    }

    func squareForPoint(_ point: CGPoint) -> Square? {
        let dx = point.x - boardOrigin.x
        let dy = point.y - boardOrigin.y
        let boardSide = squareSize * 8
        guard dx >= 0, dx < boardSide, dy >= 0, dy < boardSide else { return nil }
        let displayCol = Int(dx / squareSize)
        let displayRowFromBottom = Int(dy / squareSize)
        let c = isFlipped ? (7 - displayCol) : displayCol
        let r = isFlipped ? displayRowFromBottom : (7 - displayRowFromBottom)
        let sq = Square(r: r, c: c)
        return sq.isValid ? sq : nil
    }

    func apply(
        theme: ChessTheme,
        state: ChessState,
        isFlipped: Bool,
        selected: Square?,
        legalMoves: [Move],
        lastMove: Move?,
        coachMove: Move?,
        inCheckSide: Side?,
        moveAudioID: Int,
        moveIsCheck: Bool,
        openingAnimationID: Int,
        undoMoves: [Move],
        undoMoveAudioID: Int,
        canInteract: Bool,
        activeTurn: Side
    ) {
        let themeChanged = self.theme != theme
        let flipChanged = self.isFlipped != isFlipped
        let stateChanged = self.currentState != state
        let audioChanged = moveAudioID != lastMoveAudioID
        let undoChanged = undoMoveAudioID != lastUndoMoveAudioID
        let openingChanged = openingAnimationID != lastOpeningAnimationID

        self.theme = theme
        self.currentState = state
        self.isFlipped = isFlipped
        self.selectedSquare = selected
        self.legalMoves = legalMoves
        self.lastMove = lastMove
        self.coachMove = coachMove
        self.inCheckSide = inCheckSide
        self.canInteract = canInteract
        self.activeTurn = activeTurn

        if themeChanged {
            textureCache.removeAll()
        }

        if flipChanged || themeChanged {
            rebuildBoardSurface()
        }

        if openingChanged {
            lastOpeningAnimationID = openingAnimationID
            syncPieces(animated: false, move: nil, audioID: 0)
            animateOpeningCascade()
        } else if undoChanged && !undoMoves.isEmpty {
            lastUndoMoveAudioID = undoMoveAudioID
            animateUndo(moves: undoMoves, audioID: undoMoveAudioID)
        } else if stateChanged || flipChanged || themeChanged {
            let shouldAnimate = hasRenderedOnce && !flipChanged && !themeChanged && lastMove != nil && audioChanged
            if audioChanged { lastMoveAudioID = moveAudioID }
            syncPieces(animated: shouldAnimate, move: lastMove, audioID: moveAudioID)
        } else if audioChanged {
            lastMoveAudioID = moveAudioID
        }

        refreshHighlightsAndHints()
    }
}
