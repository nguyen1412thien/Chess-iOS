import SpriteKit
import UIKit

@MainActor
final class Chess2DBoardScene: SKScene {
    // MARK: - Piece Container & Z-Order

    final class PieceNode: SKNode {
        let face: SKSpriteNode
        var piece: Piece
        var elevation: CGFloat = 0
        var isSelected = false

        init(piece: Piece, texture: SKTexture) {
            self.piece = piece
            self.face = SKSpriteNode(texture: texture)
            super.init()
            face.zPosition = 1
            addChild(face)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }

    enum PieceZOrder {
        static let captured: CGFloat = 0
        static let resting: CGFloat = 1
        static let selected: CGFloat = 4
        static let moving: CGFloat = 10
    }

    struct DragSession {
        let touch: UITouch
        let origin: Square
        let node: PieceNode
        let startPoint: CGPoint
        let wasAlreadySelected: Bool
        var isDragging = false
        var hoveredSquare: Square?
    }

    // Callbacks
    var onMoveContact: ((Int) -> Void)?
    var onUndoMoveContact: ((Int) -> Void)?
    var onSquareTapped: ((Square) -> Void)?
    var onPieceDragged: ((Square, Square) -> Void)?
    var onDeselect: (() -> Void)?

    // State
    var theme: ChessTheme = .simpleModern
    var currentState: ChessState = .initial
    var isFlipped = false
    var reduceMotion = false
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
    var lastReportedAudioID = 0
    var lastReportedUndoAudioID = 0
    var hasRenderedOnce = false

    // Layout metrics
    var boardOrigin: CGPoint = .zero
    var squareSize: CGFloat = 40
    var frameMargin: CGFloat = 18

    // Layers
    let boardLayer = SKNode()
    let highlightLayer = SKNode()
    let hintLayer = SKNode()
    let pieceCropNode = SKCropNode()
    let pieceMaskNode = SKSpriteNode(color: .white, size: CGSize(width: 320, height: 320))
    let pieceLayer = SKNode()
    let movingPieceLayer = SKNode()
    let labelsLayer = SKNode()

    var pieceNodes: [Square: PieceNode] = [:]
    var textureCache: [String: SKTexture] = [:]
    var movingPieces: [PieceNode] = []
    var capturedPieceNode: PieceNode?
    var awaitingMoveContact = false
    var undoChainActive = false
    var pendingDraggedDrop = false

    // Dragging
    var dragSession: DragSession?
    var dragHoverNode: SKNode?

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        boardLayer.zPosition = 0
        highlightLayer.zPosition = 10
        hintLayer.zPosition = 20
        pieceCropNode.zPosition = 30
        pieceCropNode.maskNode = pieceMaskNode
        pieceLayer.zPosition = 0
        pieceCropNode.addChild(pieceLayer)
        movingPieceLayer.zPosition = 35
        labelsLayer.zPosition = 40

        addChild(boardLayer)
        addChild(highlightLayer)
        addChild(hintLayer)
        addChild(pieceCropNode)
        addChild(movingPieceLayer)
        addChild(labelsLayer)

        recalculateLayout()
        rebuildBoardSurface()
        rebuildPieces()
        updateSelection()
        refreshHighlightsAndHints()
        hasRenderedOnce = true
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard size.width > 10 && size.height > 10 else { return }
        cancelDrag(animated: false)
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
        let boardSide = squareSize * 8
        pieceMaskNode.size = CGSize(width: boardSide, height: boardSide)
        pieceMaskNode.position = CGPoint(x: boardOrigin.x + boardSide * 0.5, y: boardOrigin.y + boardSide * 0.5)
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
        reduceMotion: Bool,
        moveAudioID: Int,
        moveIsCheck: Bool,
        openingAnimationID: Int,
        undoMoves: [Move],
        undoMoveAudioID: Int,
        canInteract: Bool,
        activeTurn: Side
    ) {
        self.canInteract = canInteract
        self.activeTurn = activeTurn
        if !canInteract {
            cancelDrag(animated: false)
        }

        let themeChanged = self.theme != theme
        let flipChanged = self.isFlipped != isFlipped
        let motionChanged = self.reduceMotion != reduceMotion
        let stateChanged = self.currentState != state
        let selectionChanged = self.selectedSquare != selected
        let audioChanged = moveAudioID != lastMoveAudioID
        let undoChanged = undoMoveAudioID != lastUndoMoveAudioID
        let openingChanged = openingAnimationID != lastOpeningAnimationID

        let prevState = self.currentState
        self.theme = theme
        self.currentState = state
        self.isFlipped = isFlipped
        self.reduceMotion = reduceMotion
        self.selectedSquare = selected
        self.legalMoves = legalMoves
        self.lastMove = lastMove
        self.coachMove = coachMove
        self.inCheckSide = inCheckSide

        if themeChanged {
            textureCache.removeAll()
        }

        if flipChanged || themeChanged {
            rebuildBoardSurface()
        }

        if openingChanged {
            lastOpeningAnimationID = openingAnimationID
            if audioChanged { lastMoveAudioID = moveAudioID }
            if undoChanged { lastUndoMoveAudioID = undoMoveAudioID }
            cancelDrag(animated: false)
            rebuildPieces()
            animateOpeningCascade()
        } else if themeChanged || flipChanged || motionChanged {
            cancelDrag(animated: false)
            awaitingMoveContact = false
            undoChainActive = false
            rebuildPieces()
            if audioChanged {
                lastMoveAudioID = moveAudioID
                reportMoveContact(moveAudioID)
            }
            if undoChanged {
                lastUndoMoveAudioID = undoMoveAudioID
                reportUndoMoveContact(undoMoveAudioID)
            }
        } else if stateChanged {
            cancelDrag(animated: false)
            if undoChainActive {
                undoChainActive = false
                awaitingMoveContact = false
                rebuildPieces()
                if audioChanged {
                    lastMoveAudioID = moveAudioID
                    reportMoveContact(moveAudioID)
                }
                if undoChanged {
                    lastUndoMoveAudioID = undoMoveAudioID
                    reportUndoMoveContact(undoMoveAudioID)
                }
            } else if undoChanged && !undoMoves.isEmpty,
                      let states = undoStates(from: state, moves: undoMoves),
                      states.last == prevState {
                lastUndoMoveAudioID = undoMoveAudioID
                runUndoStep(undoMoves, states: states, index: 0, audioID: undoMoveAudioID)
            } else if hasRenderedOnce && audioChanged,
                      let move = lastMove,
                      ChessEngine.apply(move, to: prevState) == state,
                      let mover = pieceNodes[move.from] {
                lastMoveAudioID = moveAudioID
                animateMove(move, prevState: prevState, mover: mover, audioID: moveAudioID, isCheck: moveIsCheck)
            } else {
                awaitingMoveContact = false
                rebuildPieces()
                if audioChanged {
                    lastMoveAudioID = moveAudioID
                    reportMoveContact(moveAudioID)
                }
                if undoChanged {
                    lastUndoMoveAudioID = undoMoveAudioID
                    reportUndoMoveContact(undoMoveAudioID)
                }
            }
        } else {
            if audioChanged { lastMoveAudioID = moveAudioID }
            if undoChanged { lastUndoMoveAudioID = undoMoveAudioID }
        }

        if selectionChanged || stateChanged || themeChanged || flipChanged || motionChanged {
            updateSelection()
        }
        refreshHighlightsAndHints()
    }
}
