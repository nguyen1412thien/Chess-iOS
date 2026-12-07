import Foundation
import ChessCore
import ChessEngine
import ChessLevels
import ChessCoachKit

func argValue(_ flag: String, in args: [String]) -> String? {
    guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
    return args[idx + 1]
}

func runPerft(args: [String]) {
    let maxDepth = Int(argValue("--depth", in: args) ?? "5") ?? 5
    var startPos = Position(state: .initial)
    let expectedStart: [Int: UInt64] = [1: 20, 2: 400, 3: 8902, 4: 197281, 5: 4_865_609, 6: 119_060_324]

    print("=== Perft: Initial Position ===")
    for d in 1...maxDepth {
        let t0 = CFAbsoluteTimeGetCurrent()
        let nodes = startPos.perft(depth: d)
        let dt = max(0.0001, CFAbsoluteTimeGetCurrent() - t0)
        let nps = Int(Double(nodes) / dt)
        let status = expectedStart[d].map { $0 == nodes ? "OK" : "MISMATCH (expected \($0))" } ?? "OK"
        print("d\(d): \(nodes) nodes in \(String(format: "%.3f", dt))s (\(nps) nps) [\(status)]")
    }

    let kiwiFEN = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
    var kiwiPos = try! Position(fen: kiwiFEN)
    let expectedKiwi: [Int: UInt64] = [1: 48, 2: 2039, 3: 97862, 4: 4_085_603]
    print("\n=== Perft: Kiwipete ===")
    for d in 1...min(4, maxDepth) {
        let t0 = CFAbsoluteTimeGetCurrent()
        let nodes = kiwiPos.perft(depth: d)
        let dt = max(0.0001, CFAbsoluteTimeGetCurrent() - t0)
        let nps = Int(Double(nodes) / dt)
        let status = expectedKiwi[d].map { $0 == nodes ? "OK" : "MISMATCH (expected \($0))" } ?? "OK"
        print("d\(d): \(nodes) nodes in \(String(format: "%.3f", dt))s (\(nps) nps) [\(status)]")
    }
}

func runBench(args: [String]) {
    let timeMs = Int(argValue("--time", in: args) ?? "1500") ?? 1500
    let fens = [
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
        "r1bq1rk1/pp2ppbp/2np1np1/8/3NP3/2N1BP2/PPPQ2PP/R3KB1R w KQ - 0 9",
        "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
        "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
        "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
        "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10",
        "4k3/8/8/8/8/8/3R4/4K3 w - - 0 1"
    ]

    let engine = ChessSearchEngine()
    var totalNodes: UInt64 = 0
    var totalTimeMs = 0

    for (idx, fen) in fens.enumerated() {
        engine.newGame()
        let pos = try! Position(fen: fen)
        let limits = SearchLimits(depth: 20, nodes: nil, moveTimeMs: timeMs, multiPV: 1, threads: 1)
        if let info = engine.search(pos, historyHashes: [], limits: limits) {
            totalNodes += info.nodes
            totalTimeMs += max(1, info.timeMs)
            let bestUCI = info.lines.first?.move.uci ?? "none"
            print("Pos \(idx + 1): depth \(info.depth) | nodes \(info.nodes) | nps \(info.nps) | time \(info.timeMs)ms | best \(bestUCI)")
        }
    }

    let avgNPS = totalTimeMs > 0 ? Int(Double(totalNodes) / (Double(totalTimeMs) / 1000.0)) : 0
    print("\nBENCH TOTAL: \(totalNodes) nodes in \(totalTimeMs)ms | \(avgNPS) nps")
}

func runUCI() {
    let engine = ChessSearchEngine(ttMegabytes: 32)
    var currentPos = Position(state: .initial)
    var historyHashes: [UInt64] = []

    while let line = readLine() {
        let tokens = line.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ", omittingEmptySubsequences: true)
            .map(String.init)
        guard let cmd = tokens.first else { continue }

        switch cmd {
        case "uci":
            print("id name ChessKit-Bitboard")
            print("id author Chess-iOS")
            print("uciok")
            fflush(stdout)
        case "isready":
            print("readyok")
            fflush(stdout)
        case "ucinewgame":
            engine.newGame()
            currentPos = Position(state: .initial)
            historyHashes = []
        case "position":
            var idx = 1
            if idx < tokens.count && tokens[idx] == "startpos" {
                currentPos = Position(state: .initial)
                idx += 1
            } else if idx < tokens.count && tokens[idx] == "fen" {
                idx += 1
                var fenParts: [String] = []
                while idx < tokens.count && tokens[idx] != "moves" {
                    fenParts.append(tokens[idx])
                    idx += 1
                }
                if let p = try? Position(fen: fenParts.joined(separator: " ")) {
                    currentPos = p
                }
            }
            historyHashes = [currentPos.zobrist]
            if idx < tokens.count && tokens[idx] == "moves" {
                idx += 1
                while idx < tokens.count {
                    if let mv = Move(uci: tokens[idx]), let packed = currentPos.pack(mv) {
                        _ = currentPos.makeMove(packed)
                        historyHashes.append(currentPos.zobrist)
                    }
                    idx += 1
                }
            }
        case "go":
            var depth = 24
            var moveTimeMs: Int? = nil
            var nodes: UInt64? = nil
            var idx = 1
            while idx < tokens.count {
                switch tokens[idx] {
                case "depth":
                    if idx + 1 < tokens.count { depth = Int(tokens[idx + 1]) ?? depth; idx += 1 }
                case "movetime":
                    if idx + 1 < tokens.count { moveTimeMs = Int(tokens[idx + 1]); idx += 1 }
                case "nodes":
                    if idx + 1 < tokens.count { nodes = UInt64(tokens[idx + 1]); idx += 1 }
                default:
                    break
                }
                idx += 1
            }
            if moveTimeMs == nil && nodes == nil && depth == 24 {
                moveTimeMs = 1000
            }
            let limits = SearchLimits(depth: depth, nodes: nodes, moveTimeMs: moveTimeMs, multiPV: 1, threads: 1)
            if let info = engine.search(currentPos, historyHashes: historyHashes, limits: limits),
               let best = info.lines.first {
                let pvStr = best.pv.map(\.uci).joined(separator: " ")
                let scoreStr: String
                switch best.score {
                case .cp(let v): scoreStr = "cp \(v)"
                case .mate(let plies):
                    let m = plies > 0 ? (plies + 1) / 2 : -((-plies + 1) / 2)
                    scoreStr = "mate \(m)"
                }
                print("info depth \(info.depth) score \(scoreStr) nodes \(info.nodes) nps \(info.nps) time \(info.timeMs) pv \(pvStr)")
                print("bestmove \(best.move.uci)")
            } else {
                print("bestmove 0000")
            }
            fflush(stdout)
        case "stop":
            engine.stop()
        case "quit":
            return
        default:
            break
        }
    }
}

func playRandomOpening(_ pos: inout Position, plies: Int = 4, history: inout [UInt64]) {
    for _ in 0..<plies {
        let legal = pos.legalMoves()
        guard let m = legal.randomElement() else { break }
        _ = pos.makeMove(m)
        history.append(pos.zobrist)
    }
}

func runSelfplay(args: [String]) {
    let games = Int(argValue("--games", in: args) ?? "10") ?? 10
    let nodes = UInt64(argValue("--nodes", in: args) ?? "10000") ?? 10_000
    let threads = Int(argValue("--threads", in: args) ?? "1") ?? 1

    let e1 = ChessSearchEngine(ttMegabytes: 16)
    let e2 = ChessSearchEngine(ttMegabytes: 16)
    var wins = 0, draws = 0, losses = 0

    for g in 0..<games {
        var pos = Position(state: .initial)
        var hashes = [pos.zobrist]
        playRandomOpening(&pos, plies: 4, history: &hashes)
        let e1IsWhite = (g % 2 == 0)

        var counts: [UInt64: Int] = [pos.zobrist: 1]
        var plies = 0
        while plies < 220 {
            let legal = pos.legalMoves()
            if legal.isEmpty {
                if pos.isInCheck(pos.turn) {
                    let winnerIsWhite = (pos.turn == .black)
                    if winnerIsWhite == e1IsWhite { wins += 1 } else { losses += 1 }
                } else {
                    draws += 1
                }
                break
            }
            if pos.halfmoveClock >= 100 || (counts[pos.zobrist] ?? 0) >= 3 {
                draws += 1
                break
            }
            let engine = ((pos.turn == .white) == e1IsWhite) ? e1 : e2
            let limits = SearchLimits(depth: 16, nodes: nodes, moveTimeMs: nil, multiPV: 1, threads: threads)
            guard let info = engine.search(pos, historyHashes: hashes, limits: limits),
                  let mv = info.lines.first?.move,
                  let packed = pos.pack(mv) else {
                draws += 1
                break
            }
            _ = pos.makeMove(packed)
            hashes.append(pos.zobrist)
            counts[pos.zobrist] = (counts[pos.zobrist] ?? 0) + 1
            plies += 1
        }
        if plies >= 220 { draws += 1 }
    }

    let total = Double(max(1, wins + draws + losses))
    let score = (Double(wins) + 0.5 * Double(draws)) / total
    let clamped = min(0.995, max(0.005, score))
    let eloDiff = -400.0 * log10(1.0 / clamped - 1.0)
    print("Selfplay \(games) games: W=\(wins) D=\(draws) L=\(losses) | Score=\(String(format: "%.1f%%", score * 100)) | EloDiff=\(String(format: "%+.1f", eloDiff))")
}

func runDatagen(args: [String]) {
    let games = Int(argValue("--games", in: args) ?? "100") ?? 100
    let depth = Int(argValue("--depth", in: args) ?? "6") ?? 6
    let threads = max(1, Int(argValue("--threads", in: args) ?? "4") ?? 4)
    let outPath = argValue("--out", in: args) ?? "Training/data.bin"

    let outURL = URL(fileURLWithPath: outPath)
    try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    FileManager.default.createFile(atPath: outURL.path, contents: nil)
    guard let handle = try? FileHandle(forWritingTo: outURL) else {
        fputs("Cannot open output file: \(outPath)\n", stderr)
        exit(1)
    }
    defer { try? handle.close() }

    final class Counter: @unchecked Sendable { var value = 0 }
    let writeLock = NSLock()
    let group = DispatchGroup()
    let gamesPerThread = max(1, (games + threads - 1) / threads)
    let totalPositions = Counter()

    for t in 0..<threads {
        let startGame = t * gamesPerThread
        let endGame = min(games, startGame + gamesPerThread)
        if startGame >= endGame { continue }

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let engine = ChessSearchEngine(ttMegabytes: 8)
            var localBuffer = Data()

            struct Sample {
                var board: [UInt8]
                var meta: UInt8
                var scoreWhite: Int16
            }

            for _ in startGame..<endGame {
                var pos = Position(state: .initial)
                var hashes = [pos.zobrist]
                playRandomOpening(&pos, plies: 6, history: &hashes)
                var samples: [Sample] = []
                var counts: [UInt64: Int] = [pos.zobrist: 1]
                var outcomeWhite: Int8 = 0 // 1 = white win, 0 = draw, -1 = black win
                var plies = 0

                while plies < 180 {
                    let legal = pos.legalMoves()
                    if legal.isEmpty {
                        if pos.isInCheck(pos.turn) {
                            outcomeWhite = (pos.turn == .black) ? 1 : -1
                        }
                        break
                    }
                    if pos.halfmoveClock >= 100 || (counts[pos.zobrist] ?? 0) >= 3 {
                        outcomeWhite = 0
                        break
                    }

                    let limits = SearchLimits(depth: depth, nodes: nil, moveTimeMs: 250, multiPV: 1, threads: 1)
                    guard let info = engine.search(pos, historyHashes: hashes, limits: limits),
                          let best = info.lines.first,
                          let packed = pos.pack(best.move) else {
                        break
                    }

                    let inCheck = pos.isInCheck(pos.turn)
                    let isCap = PackedMove.isCapture(packed)
                    let rawCP = best.score.rawCP
                    if !inCheck && !isCap && abs(rawCP) < 3000 {
                        let whiteCP = pos.turn == .white ? rawCP : -rawCP
                        let meta: UInt8 = (pos.turn == .white ? 0 : 1) | ((pos.castling & 0x0F) << 1)
                        samples.append(Sample(
                            board: pos.mailbox,
                            meta: meta,
                            scoreWhite: Int16(clamping: whiteCP)
                        ))
                    }

                    _ = pos.makeMove(packed)
                    hashes.append(pos.zobrist)
                    counts[pos.zobrist] = (counts[pos.zobrist] ?? 0) + 1
                    plies += 1
                }

                for s in samples {
                    localBuffer.append(contentsOf: s.board)
                    localBuffer.append(s.meta)
                    var sc = s.scoreWhite.littleEndian
                    withUnsafeBytes(of: &sc) { localBuffer.append(contentsOf: $0) }
                    var outByte = UInt8(bitPattern: outcomeWhite)
                    withUnsafeBytes(of: &outByte) { localBuffer.append(contentsOf: $0) }
                }
            }

            writeLock.lock()
            handle.write(localBuffer)
            totalPositions.value += localBuffer.count / 68
            writeLock.unlock()
            group.leave()
        }
    }

    group.wait()
    print("Datagen complete: \(totalPositions.value) positions written to \(outPath)")
}

// MARK: - Main Entry

let args = CommandLine.arguments
let sub = args.count > 1 ? args[1] : "help"

switch sub {
case "perft":
    runPerft(args: args)
case "bench":
    runBench(args: args)
case "uci":
    runUCI()
case "selfplay":
    runSelfplay(args: args)
case "datagen":
    runDatagen(args: args)
default:
    print("""
    Usage: chesstool <command> [options]
      perft --depth <N>
      bench [--time <ms>]
      uci
      selfplay --games <G> --nodes <N> [--threads <T>]
      datagen --games <G> --depth <D> --threads <T> --out <path>
    """)
}
