import Foundation

@main
struct ChessCoreTestRunner {
    static func main() async {
        testInitialLegalMoves()
        testFoolsMateAndSAN()
        testEnPassant()
        testCastlingRules()
        testPromotionAndSAN()
        testDisambiguationSAN()
        testInsufficientMaterialAndDrawRules()
        testFENRoundTripAndPGN()
        await testAIOpeningAndBestMove()
        print("ALL CHESS CORE TESTS PASSED!")
    }

    static func assertTrue(_ cond: Bool, _ message: String) {
        if !cond {
            fputs("FAILED: \(message)\n", stderr)
            exit(1)
        }
    }

    static func testInitialLegalMoves() {
        let state = ChessState.initial
        let moves = ChessEngine.legalMoves(in: state)
        assertTrue(moves.count == 20, "Initial position must have 20 legal moves, got \(moves.count)")
    }

    static func testFoolsMateAndSAN() {
        var state = ChessState.initial
        let sans = ["f3", "e5", "g4", "Qh4#"]
        var records: [MoveRecord] = []
        for san in sans {
            guard let move = ChessEngine.move(fromSAN: san, in: state) else {
                assertTrue(false, "Failed to parse SAN: \(san)")
                return
            }
            let record = ChessEngine.makeRecord(for: move, in: state)
            assertTrue(record.san == san, "Expected SAN \(san), got \(record.san)")
            records.append(record)
            state = ChessEngine.apply(move, to: state)!
        }
        let outcome = ChessEngine.outcome(for: state, positionCounts: [:])
        assertTrue(outcome == .checkmate(winner: .black), "Expected black checkmate")
    }

    static func testEnPassant() {
        let fen = "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3"
        guard let state = ChessEngine.fromFEN(fen) else {
            assertTrue(false, "Valid FEN failed")
            return
        }
        guard let epMove = ChessEngine.move(fromSAN: "exd6", in: state) else {
            assertTrue(false, "En passant exd6 should be legal")
            return
        }
        let record = ChessEngine.makeRecord(for: epMove, in: state)
        assertTrue(record.isEnPassant, "Should flag en passant")
        assertTrue(record.san == "exd6", "Expected exd6, got \(record.san)")
        let next = ChessEngine.apply(epMove, to: state)!
        assertTrue(next[Square(algebraic: "d5")!] == nil, "Captured pawn on d5 should be removed")
    }

    static func testCastlingRules() {
        let fen = "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"
        let state = ChessEngine.fromFEN(fen)!
        assertTrue(ChessEngine.move(fromSAN: "O-O", in: state) != nil, "O-O should be legal")
        assertTrue(ChessEngine.move(fromSAN: "O-O-O", in: state) != nil, "O-O-O should be legal")

        // Attacked f1 blocks O-O
        let attackedFen = "r3k2r/8/8/8/8/5r2/8/R3K2R w KQkq - 0 1"
        let attackedState = ChessEngine.fromFEN(attackedFen)!
        assertTrue(ChessEngine.move(fromSAN: "O-O", in: attackedState) == nil, "O-O must be blocked when f1 is attacked")
    }

    static func testPromotionAndSAN() {
        let fen = "4k3/P7/8/8/8/8/8/4K3 w - - 0 1"
        let state = ChessEngine.fromFEN(fen)!
        let move = Move(from: Square(algebraic: "a7")!, to: Square(algebraic: "a8")!, promotion: .queen)
        let record = ChessEngine.makeRecord(for: move, in: state)
        assertTrue(record.san == "a8=Q+", "Expected a8=Q+, got \(record.san)")
    }

    static func testDisambiguationSAN() {
        // Two white knights on b1 and f3 can both reach d2
        let fen = "4k3/8/8/8/8/5N2/8/1N2K3 w - - 0 1"
        let state = ChessEngine.fromFEN(fen)!
        let move = Move(from: Square(algebraic: "b1")!, to: Square(algebraic: "d2")!)
        let san = ChessEngine.san(for: move, in: state)
        assertTrue(san == "Nbd2", "Expected Nbd2, got \(san)")
    }

    static func testInsufficientMaterialAndDrawRules() {
        let kVsK = ChessEngine.fromFEN("4k3/8/8/8/8/8/8/4K3 w - - 0 1")!
        assertTrue(ChessEngine.isInsufficientMaterial(in: kVsK), "K vs K is insufficient")

        let kbVsKbSame = ChessEngine.fromFEN("4k1b1/8/8/8/8/8/8/4KB2 w - - 0 1")!
        assertTrue(ChessEngine.isInsufficientMaterial(in: kbVsKbSame), "K+B vs K+B same color is insufficient")

        let fifty = ChessEngine.fromFEN("4k3/8/8/8/8/8/4R3/4K3 w - - 100 60")!
        assertTrue(ChessEngine.outcome(for: fifty, positionCounts: [:]) == .fiftyMoveRule, "Halfmove 100 is 50-move draw")
    }

    static func testFENRoundTripAndPGN() {
        let state = ChessState.initial
        let fen = ChessEngine.toFEN(state)
        assertTrue(fen == ChessEngine.initialFEN, "Initial FEN mismatch: \(fen)")
        let parsed = ChessEngine.fromFEN(fen)
        assertTrue(parsed == state, "FEN round-trip mismatch")
    }

    static func testAIOpeningAndBestMove() async {
        var state = ChessState.initial
        var records: [MoveRecord] = []
        for uci in ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4"] {
            let m = Move(uci: uci)!
            records.append(ChessEngine.makeRecord(for: m, in: state))
            state = ChessEngine.apply(m, to: state)!
        }
        let opening = ChessAI.detectOpening(history: records)
        assertTrue(opening.contains("Khai cuộc Ý"), "Expected Italian Game, got \(opening)")

        let aiMove = await ChessAI.bestMove(in: state, history: records, level: .club)
        assertTrue(aiMove != nil, "AI must return a legal move")
    }
}
