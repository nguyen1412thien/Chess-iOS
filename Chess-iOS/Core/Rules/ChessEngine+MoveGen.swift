import Foundation

extension ChessEngine {
    static func legalMoves(in state: ChessState) -> [Move] {
        var result: [Move] = []
        result.reserveCapacity(40)
        for r in 0..<8 {
            for c in 0..<8 {
                guard let piece = state.grid[r][c], piece.side == state.turn else { continue }
                let from = Square(r: r, c: c)
                appendLegalMoves(from: from, piece: piece, in: state, into: &result)
            }
        }
        return result
    }

    static func legalMoves(from square: Square, in state: ChessState) -> [Move] {
        guard square.isValid,
              let piece = state[square],
              piece.side == state.turn
        else { return [] }
        var result: [Move] = []
        appendLegalMoves(from: square, piece: piece, in: state, into: &result)
        return result
    }

    static func apply(_ move: Move, to state: ChessState) -> ChessState? {
        guard let piece = state[move.from], piece.side == state.turn else { return nil }
        let legal = legalMoves(from: move.from, in: state)
        guard legal.contains(move) else { return nil }
        return applyUnchecked(move, to: state)
    }

    static func applyUnchecked(_ move: Move, to state: ChessState) -> ChessState {
        var next = state
        guard let piece = state[move.from] else { return next }

        let targetPiece = state[move.to]
        let isEnPassantCapture = piece.kind == .pawn && move.to == state.enPassantTarget && targetPiece == nil
        let isCapture = targetPiece != nil || isEnPassantCapture

        next[move.from] = nil
        if let promotion = move.promotion, piece.kind == .pawn {
            next[move.to] = Piece(side: piece.side, kind: promotion)
        } else {
            next[move.to] = piece
        }

        // En passant captured pawn removal
        if isEnPassantCapture {
            next[move.from.r, move.to.c] = nil
        }

        // Castling rook movement
        if piece.kind == .king && abs(move.to.c - move.from.c) == 2 {
            let rank = move.from.r
            if move.to.c == 6 {
                next[rank, 5] = next[rank, 7]
                next[rank, 7] = nil
            } else if move.to.c == 2 {
                next[rank, 3] = next[rank, 0]
                next[rank, 0] = nil
            }
        }

        // Update en passant target
        if piece.kind == .pawn && abs(move.to.r - move.from.r) == 2 {
            next.enPassantTarget = Square(r: (move.from.r + move.to.r) / 2, c: move.from.c)
        } else {
            next.enPassantTarget = nil
        }

        // Update castling rights
        if piece.kind == .king {
            if piece.side == .white {
                next.castling.remove([.whiteKingSide, .whiteQueenSide])
            } else {
                next.castling.remove([.blackKingSide, .blackQueenSide])
            }
        }
        if piece.kind == .rook {
            removeCastlingRight(at: move.from, from: &next.castling)
        }
        if targetPiece?.kind == .rook {
            removeCastlingRight(at: move.to, from: &next.castling)
        }

        // Halfmove clock & fullmove number
        if piece.kind == .pawn || isCapture {
            next.halfmoveClock = 0
        } else {
            next.halfmoveClock = state.halfmoveClock + 1
        }
        if state.turn == .black {
            next.fullmoveNumber = state.fullmoveNumber + 1
        }
        next.turn = state.turn.opposite
        return next
    }

    private static func removeCastlingRight(at square: Square, from rights: inout CastlingRights) {
        switch (square.r, square.c) {
        case (7, 7): rights.remove(.whiteKingSide)
        case (7, 0): rights.remove(.whiteQueenSide)
        case (0, 7): rights.remove(.blackKingSide)
        case (0, 0): rights.remove(.blackQueenSide)
        default: break
        }
    }

    private static func appendLegalMoves(
        from: Square,
        piece: Piece,
        in state: ChessState,
        into result: inout [Move]
    ) {
        var pseudo: [Move] = []
        switch piece.kind {
        case .pawn:
            appendPawnMoves(from: from, side: piece.side, in: state, into: &pseudo)
        case .knight:
            let deltas = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
            appendStepMoves(from: from, side: piece.side, deltas: deltas, in: state, into: &pseudo)
        case .bishop:
            let dirs = [(-1, -1), (-1, 1), (1, -1), (1, 1)]
            appendSlidingMoves(from: from, side: piece.side, dirs: dirs, in: state, into: &pseudo)
        case .rook:
            let dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
            appendSlidingMoves(from: from, side: piece.side, dirs: dirs, in: state, into: &pseudo)
        case .queen:
            let dirs = [(-1, -1), (-1, 1), (1, -1), (1, 1), (-1, 0), (1, 0), (0, -1), (0, 1)]
            appendSlidingMoves(from: from, side: piece.side, dirs: dirs, in: state, into: &pseudo)
        case .king:
            let deltas = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]
            appendStepMoves(from: from, side: piece.side, deltas: deltas, in: state, into: &pseudo)
            appendCastlingMoves(from: from, side: piece.side, in: state, into: &pseudo)
        }

        for move in pseudo {
            let next = applyUnchecked(move, to: state)
            if !isInCheck(side: piece.side, in: next) {
                result.append(move)
            }
        }
    }

    private static func appendPawnMoves(
        from: Square,
        side: Side,
        in state: ChessState,
        into result: inout [Move]
    ) {
        let dir = side.forwardDelta
        let oneR = from.r + dir
        if (0..<8).contains(oneR), state.grid[oneR][from.c] == nil {
            let to = Square(r: oneR, c: from.c)
            if oneR == side.promotionRank {
                for promo in PieceKind.promotionOptions {
                    result.append(Move(from: from, to: to, promotion: promo))
                }
            } else {
                result.append(Move(from: from, to: to))
                let twoR = from.r + dir * 2
                if from.r == side.pawnStartRank, (0..<8).contains(twoR), state.grid[twoR][from.c] == nil {
                    result.append(Move(from: from, to: Square(r: twoR, c: from.c)))
                }
            }
        }

        for dc in [-1, 1] {
            let nc = from.c + dc
            guard (0..<8).contains(oneR), (0..<8).contains(nc) else { continue }
            let to = Square(r: oneR, c: nc)
            if let target = state.grid[oneR][nc], target.side != side {
                if oneR == side.promotionRank {
                    for promo in PieceKind.promotionOptions {
                        result.append(Move(from: from, to: to, promotion: promo))
                    }
                } else {
                    result.append(Move(from: from, to: to))
                }
            } else if state.enPassantTarget == to {
                result.append(Move(from: from, to: to))
            }
        }
    }

    private static func appendStepMoves(
        from: Square,
        side: Side,
        deltas: [(Int, Int)],
        in state: ChessState,
        into result: inout [Move]
    ) {
        for (dr, dc) in deltas {
            let nr = from.r + dr
            let nc = from.c + dc
            guard (0..<8).contains(nr), (0..<8).contains(nc) else { continue }
            if let target = state.grid[nr][nc], target.side == side { continue }
            result.append(Move(from: from, to: Square(r: nr, c: nc)))
        }
    }

    private static func appendSlidingMoves(
        from: Square,
        side: Side,
        dirs: [(Int, Int)],
        in state: ChessState,
        into result: inout [Move]
    ) {
        for (dr, dc) in dirs {
            var nr = from.r + dr
            var nc = from.c + dc
            while (0..<8).contains(nr), (0..<8).contains(nc) {
                if let target = state.grid[nr][nc] {
                    if target.side != side {
                        result.append(Move(from: from, to: Square(r: nr, c: nc)))
                    }
                    break
                }
                result.append(Move(from: from, to: Square(r: nr, c: nc)))
                nr += dr
                nc += dc
            }
        }
    }

    private static func appendCastlingMoves(
        from: Square,
        side: Side,
        in state: ChessState,
        into result: inout [Move]
    ) {
        let rank = side.homeRank
        guard from == Square(r: rank, c: 4),
              !isInCheck(side: side, in: state)
        else { return }

        let enemy = side.opposite
        let kingSideRight: CastlingRights = side == .white ? .whiteKingSide : .blackKingSide
        if state.castling.contains(kingSideRight),
           let rook = state.grid[rank][7], rook.side == side, rook.kind == .rook,
           state.grid[rank][5] == nil, state.grid[rank][6] == nil,
           !isSquareAttacked(Square(r: rank, c: 5), by: enemy, in: state),
           !isSquareAttacked(Square(r: rank, c: 6), by: enemy, in: state) {
            result.append(Move(from: from, to: Square(r: rank, c: 6)))
        }

        let queenSideRight: CastlingRights = side == .white ? .whiteQueenSide : .blackQueenSide
        if state.castling.contains(queenSideRight),
           let rook = state.grid[rank][0], rook.side == side, rook.kind == .rook,
           state.grid[rank][1] == nil, state.grid[rank][2] == nil, state.grid[rank][3] == nil,
           !isSquareAttacked(Square(r: rank, c: 3), by: enemy, in: state),
           !isSquareAttacked(Square(r: rank, c: 2), by: enemy, in: state) {
            result.append(Move(from: from, to: Square(r: rank, c: 2)))
        }
    }
}
