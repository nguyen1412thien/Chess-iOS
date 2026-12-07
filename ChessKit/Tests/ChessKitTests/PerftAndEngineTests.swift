import XCTest
@testable import ChessCore
@testable import ChessEngine
@testable import ChessLevels
@testable import ChessCoachKit

final class PerftAndEngineTests: XCTestCase {
    func testInitialPerft() {
        var pos = Position(state: .initial)
        XCTAssertEqual(pos.perft(depth: 1), 20)
        XCTAssertEqual(pos.perft(depth: 2), 400)
        XCTAssertEqual(pos.perft(depth: 3), 8902)
        XCTAssertEqual(pos.perft(depth: 4), 197281)
    }

    func testKiwipetePerft() throws {
        let fen = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
        var pos = try Position(fen: fen)
        XCTAssertEqual(pos.perft(depth: 1), 48)
        XCTAssertEqual(pos.perft(depth: 2), 2039)
        XCTAssertEqual(pos.perft(depth: 3), 97862)
    }

    func testCastlingEnPassantAndPromotion() throws {
        let epState = ChessEngine.fromFEN("rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3")!
        var epPos = Position(state: epState)
        let epMove = Move(uci: "e5d6")!
        XCTAssertNotNil(epPos.pack(epMove))

        let castleState = ChessEngine.fromFEN("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")!
        var castlePos = Position(state: castleState)
        XCTAssertNotNil(castlePos.pack(Move(uci: "e1g1")!))
        XCTAssertNotNil(castlePos.pack(Move(uci: "e1c1")!))

        let promoState = ChessEngine.fromFEN("4k3/P7/8/8/8/8/8/4K3 w - - 0 1")!
        var promoPos = Position(state: promoState)
        XCTAssertNotNil(promoPos.pack(Move(uci: "a7a8q")!))
    }

    func testMateInOneAndTwo() throws {
        let engine = ChessSearchEngine()

        let mate1 = try Position(fen: "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1")
        let info1 = engine.search(mate1, historyHashes: [], limits: SearchLimits(depth: 4, moveTimeMs: 300))
        XCTAssertEqual(info1?.lines.first?.move, Move(uci: "d1d8"))
        XCTAssertEqual(info1?.lines.first?.score.mateInMoves, 1)

        let mate2 = try Position(fen: "7k/8/5K2/8/2Q5/8/8/8 w - - 0 1")
        let info2 = engine.search(mate2, historyHashes: [], limits: SearchLimits(depth: 6, moveTimeMs: 500))
        XCTAssertEqual(info2?.lines.first?.score.mateInMoves, 2)
    }

    func testDefaultEvaluatorFallbackToClassical() {
        let eval = DefaultEvaluator()
        let pos = Position(state: .initial)
        let score = eval.evaluate(pos)
        if eval.isUsingNNUE {
            XCTAssertTrue(abs(score) < 5000)
        } else {
            XCTAssertEqual(score, ClassicalEvaluator().evaluate(pos))
        }
    }

    func testNNUEIncrementalMatchesFullRefresh() throws {
        guard let nnue = DefaultEvaluator().nnueEvaluator else {
            return
        }

        let testCases: [(String, [String])] = [
            // Normal moves, captures, both-side castling
            ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", ["e1g1", "e8g8", "e2a6", "f6d5", "e4d5"]),
            // En passant + capture + black king move
            ("rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3", ["e5d6", "e7d6", "d2d4", "e8d7"]),
            // Promotion + king moves
            ("4k3/P7/8/8/8/8/8/4K3 w - - 0 1", ["a7a8q", "e8d7", "e1e2"])
        ]

        for (fen, uciMoves) in testCases {
            var pos = try Position(fen: fen)
            let stack = nnue.makeAccumulatorStack(maxDepth: 16)
            nnue.refreshAccumulator(stack, ply: 0, pos: pos)
            XCTAssertEqual(nnue.evaluate(stack, ply: 0, turn: pos.turn), nnue.evaluate(pos))

            var ply = 0
            for uci in uciMoves {
                let mv = try XCTUnwrap(Move(uci: uci))
                let packed = try XCTUnwrap(pos.pack(mv))
                let movingPiece = Int(pos.mailbox[PackedMove.from(packed)])
                let captured = pos.mailbox[PackedMove.to(packed)]
                let prevTurn = pos.turn
                _ = pos.makeMove(packed)
                nnue.pushMove(
                    stack,
                    fromPly: ply,
                    toPly: ply + 1,
                    posAfter: pos,
                    move: packed,
                    movingPiece: movingPiece,
                    capturedPiece: captured,
                    prevTurn: prevTurn
                )
                ply += 1
                let incScore = nnue.evaluate(stack, ply: ply, turn: pos.turn)
                let fullScore = nnue.evaluate(pos)
                XCTAssertEqual(incScore, fullScore, "Mismatch after \(uci) from \(fen)")
            }
        }
    }
}
