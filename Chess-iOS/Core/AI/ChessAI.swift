import Foundation

struct SearchCandidate: Sendable {
    let move: Move
    let scoreCp: Int
}

struct SearchAnalysis: Sendable {
    let bestMove: Move?
    let scoreCp: Int
    let mateInMoves: Int?
    let depth: Int
    let nodes: Int
    let pvMoves: [Move]
    let topCandidates: [SearchCandidate]
    let searchInfo: SearchInfo?
}

private final class CoachAnalysisCache: @unchecked Sendable {
    private let lock = NSLock()
    private let capacity = 24
    private var entries: [(key: UInt64, value: SearchAnalysis)] = []

    func get(_ key: UInt64) -> SearchAnalysis? {
        lock.lock()
        defer { lock.unlock() }
        guard let idx = entries.firstIndex(where: { $0.key == key }) else { return nil }
        let item = entries.remove(at: idx)
        entries.append(item)
        return item.value
    }

    func set(_ key: UInt64, value: SearchAnalysis) {
        lock.lock()
        defer { lock.unlock() }
        if let idx = entries.firstIndex(where: { $0.key == key }) {
            entries.remove(at: idx)
        } else if entries.count >= capacity {
            entries.removeFirst()
        }
        entries.append((key, value))
    }
}

enum ChessAI {
    private static let evaluator = DefaultEvaluator()
    private static let opponentEngine = ChessSearchEngine(ttMegabytes: 16, evaluator: evaluator)
    private static let coachEngine = ChessSearchEngine(ttMegabytes: 16, evaluator: evaluator)
    private static let coachCache = CoachAnalysisCache()

    static func bestMove(
        in state: ChessState,
        history: [MoveRecord],
        level: AILevel
    ) async -> Move? {
        await Task.detached(priority: .userInitiated) {
            LevelProfile.chooseMove(
                engine: opponentEngine,
                state: state,
                history: history,
                level: level
            )
        }.value
    }

    static func analyzePosition(
        in state: ChessState,
        history: [MoveRecord],
        maxDepth: Int = 16,
        timeBudget: TimeInterval = 2.5
    ) async -> SearchAnalysis {
        await Task.detached(priority: .userInitiated) {
            let pos = Position(state: state)
            let cacheKey = pos.zobrist ^ UInt64(maxDepth &* 0x9E3779B9)
            if let cached = coachCache.get(cacheKey) {
                return cached
            }

            let hashes = LevelProfile.historyHashes(from: history)
            let limits = SearchLimits(
                depth: maxDepth,
                nodes: nil,
                moveTimeMs: Int(timeBudget * 1000),
                multiPV: 2,
                threads: 2
            )

            guard let info = coachEngine.search(pos, historyHashes: hashes, limits: limits),
                  let primary = info.lines.first else {
                let empty = SearchAnalysis(
                    bestMove: nil,
                    scoreCp: 0,
                    mateInMoves: nil,
                    depth: 0,
                    nodes: 0,
                    pvMoves: [],
                    topCandidates: [],
                    searchInfo: nil
                )
                return empty
            }

            let candidates = info.lines.map { SearchCandidate(move: $0.move, scoreCp: $0.score.rawCP) }
            let result = SearchAnalysis(
                bestMove: primary.move,
                scoreCp: primary.score.rawCP,
                mateInMoves: primary.score.mateInMoves,
                depth: info.depth,
                nodes: Int(info.nodes),
                pvMoves: primary.pv,
                topCandidates: candidates,
                searchInfo: info
            )
            coachCache.set(cacheKey, value: result)
            return result
        }.value
    }

    static func evaluateMoveWithAnalysis(
        prevState: ChessState,
        actualMove: Move,
        prevHistory: [MoveRecord],
        timeBudget: TimeInterval = 0.8
    ) async -> MoveVerdict? {
        await Task.detached(priority: .userInitiated) {
            let prevPos = Position(state: prevState)
            let hashes = LevelProfile.historyHashes(from: prevHistory)
            let targetDepth = 12
            let cacheKey = prevPos.zobrist ^ UInt64(targetDepth &* 0x9E3779B9)

            let prevAnalysis: SearchAnalysis
            if let cached = coachCache.get(cacheKey) {
                prevAnalysis = cached
            } else {
                let limits = SearchLimits(
                    depth: targetDepth,
                    nodes: nil,
                    moveTimeMs: Int(timeBudget * 1000),
                    multiPV: 2,
                    threads: 2
                )
                guard let info = coachEngine.search(prevPos, historyHashes: hashes, limits: limits),
                      let primary = info.lines.first else {
                    return nil
                }
                let candidates = info.lines.map { SearchCandidate(move: $0.move, scoreCp: $0.score.rawCP) }
                let built = SearchAnalysis(
                    bestMove: primary.move,
                    scoreCp: primary.score.rawCP,
                    mateInMoves: primary.score.mateInMoves,
                    depth: info.depth,
                    nodes: Int(info.nodes),
                    pvMoves: primary.pv,
                    topCandidates: candidates,
                    searchInfo: info
                )
                coachCache.set(cacheKey, value: built)
                prevAnalysis = built
            }

            let evalDepth = max(4, prevAnalysis.depth)
            let playedSAN = ChessEngine.san(for: actualMove, in: prevState)
            let bestMove = prevAnalysis.bestMove
            let bestSAN = bestMove.map { ChessEngine.san(for: $0, in: prevState) }

            let playedLine: PVLine?
            if actualMove == bestMove, let first = prevAnalysis.searchInfo?.lines.first {
                playedLine = first
            } else {
                playedLine = coachEngine.evaluateSingleMove(
                    prevPos,
                    move: actualMove,
                    historyHashes: hashes,
                    depth: evalDepth,
                    timeMs: Int(timeBudget * 600)
                )
            }

            let bestCP = prevAnalysis.scoreCp
            let actualCP = playedLine?.score.rawCP ?? bestCP
            let winProbBefore = cpToWinProbability(bestCP)
            let winProbAfter = cpToWinProbability(actualCP)
            let winDrop = max(0.0, winProbBefore - winProbAfter)
            let dropCp = max(0, bestCP - actualCP)
            let category = (actualMove == bestMove) ? MoveCategory.brilliant : MoveCategory.classify(winProbDrop: winDrop)

            return MoveVerdict(
                playedMove: actualMove,
                playedSAN: playedSAN,
                bestMove: bestMove,
                bestSAN: bestSAN,
                winProbBefore: winProbBefore,
                winProbAfter: winProbAfter,
                dropCp: dropCp,
                category: category,
                bestLine: prevAnalysis.pvMoves,
                playedLine: playedLine?.pv ?? [actualMove]
            )
        }.value
    }

    static func evaluate(state: ChessState) -> Int {
        evaluator.evaluate(Position(state: state))
    }

    static func detectOpening(history: [MoveRecord]) -> String {
        OpeningBook.detectOpening(history: history)
    }
}
