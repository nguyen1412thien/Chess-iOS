import Foundation

extension ChessEngine {
    public static func makeRecord(for move: Move, in state: ChessState) -> MoveRecord {
        let piece = state[move.from] ?? Piece(side: state.turn, kind: .pawn)
        let targetPiece = state[move.to]
        let isEnPassant = piece.kind == .pawn && move.to == state.enPassantTarget && targetPiece == nil
        let captured: Piece? = isEnPassant
            ? Piece(side: state.turn.opposite, kind: .pawn)
            : targetPiece
        let isCastle = piece.kind == .king && abs(move.to.c - move.from.c) == 2

        let next = applyUnchecked(move, to: state)
        let isCheck = isInCheck(side: next.turn, in: next)
        let isCheckmate = isCheck && legalMoves(in: next).isEmpty
        let sanText = san(for: move, in: state, nextState: next, isCheck: isCheck, isCheckmate: isCheckmate)

        return MoveRecord(
            move: move,
            san: sanText,
            piece: piece,
            captured: captured,
            isCheck: isCheck,
            isCheckmate: isCheckmate,
            isCastle: isCastle,
            isEnPassant: isEnPassant
        )
    }

    public static func san(for move: Move, in state: ChessState) -> String {
        let next = applyUnchecked(move, to: state)
        let isCheck = isInCheck(side: next.turn, in: next)
        let isCheckmate = isCheck && legalMoves(in: next).isEmpty
        return san(for: move, in: state, nextState: next, isCheck: isCheck, isCheckmate: isCheckmate)
    }

    private static func san(
        for move: Move,
        in state: ChessState,
        nextState: ChessState,
        isCheck: Bool,
        isCheckmate: Bool
    ) -> String {
        guard let piece = state[move.from] else { return move.uci }

        let suffix = isCheckmate ? "#" : (isCheck ? "+" : "")

        if piece.kind == .king && abs(move.to.c - move.from.c) == 2 {
            return (move.to.c == 6 ? "O-O" : "O-O-O") + suffix
        }

        let isEnPassant = piece.kind == .pawn && move.to == state.enPassantTarget && state[move.to] == nil
        let isCapture = state[move.to] != nil || isEnPassant

        var result = ""
        if piece.kind == .pawn {
            if isCapture {
                result.append(move.from.fileChar)
                result.append("x")
            }
            result.append(move.to.algebraic)
            if let promo = move.promotion {
                result.append("=")
                result.append(promo.sanLetter)
            }
        } else {
            result.append(piece.kind.sanLetter)
            result.append(disambiguation(for: move, piece: piece, in: state))
            if isCapture {
                result.append("x")
            }
            result.append(move.to.algebraic)
        }

        result.append(suffix)
        return result
    }

    private static func disambiguation(for move: Move, piece: Piece, in state: ChessState) -> String {
        let allLegal = legalMoves(in: state)
        let others = allLegal.filter { candidate in
            candidate.to == move.to &&
            candidate.from != move.from &&
            state[candidate.from] == piece
        }
        guard !others.isEmpty else { return "" }

        let sameFile = others.contains { $0.from.c == move.from.c }
        let sameRank = others.contains { $0.from.r == move.from.r }

        if !sameFile {
            return String(move.from.fileChar)
        } else if !sameRank {
            return String(move.from.rankChar)
        } else {
            return move.from.algebraic
        }
    }

    public static func move(fromSAN rawSAN: String, in state: ChessState) -> Move? {
        let cleaned = rawSAN
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "+", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "?", with: "")

        let legal = legalMoves(in: state)
        for move in legal {
            let candidateSAN = san(for: move, in: state)
                .replacingOccurrences(of: "+", with: "")
                .replacingOccurrences(of: "#", with: "")
            if candidateSAN == cleaned {
                return move
            }
        }
        return nil
    }

    public static func pgn(
        moves: [MoveRecord],
        outcome: GameOutcome = .ongoing,
        white: String = "Trắng",
        black: String = "Đen",
        event: String = "Chess-iOS"
    ) -> String {
        let resultTag: String
        switch outcome {
        case .ongoing: resultTag = "*"
        case .checkmate(let w), .resignation(let w), .timeout(let w):
            resultTag = w == .white ? "1-0" : "0-1"
        case .stalemate, .threefoldRepetition, .fiftyMoveRule, .insufficientMaterial:
            resultTag = "1/2-1/2"
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        let dateStr = formatter.string(from: Date())

        var lines: [String] = [
            "[Event \"\(event)\"]",
            "[Site \"iOS\"]",
            "[Date \"\(dateStr)\"]",
            "[White \"\(white)\"]",
            "[Black \"\(black)\"]",
            "[Result \"\(resultTag)\"]",
            ""
        ]

        var moveTokens: [String] = []
        var idx = 0
        while idx < moves.count {
            let moveNumber = (idx / 2) + 1
            let whiteSAN = moves[idx].san
            if idx + 1 < moves.count {
                let blackSAN = moves[idx + 1].san
                moveTokens.append("\(moveNumber). \(whiteSAN) \(blackSAN)")
            } else {
                moveTokens.append("\(moveNumber). \(whiteSAN)")
            }
            idx += 2
        }
        moveTokens.append(resultTag)
        lines.append(moveTokens.joined(separator: " "))
        return lines.joined(separator: "\n")
    }
}
