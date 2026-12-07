import Foundation
import ChessCore

public protocol Evaluator: Sendable {
    func evaluate(_ pos: Position) -> Int
}

public final class DefaultEvaluator: Evaluator, Sendable {
    public let nnueEvaluator: NNUEEvaluator?
    private let classical = ClassicalEvaluator()

    public init(nnueURL: URL? = nil) {
        if let url = nnueURL, let loaded = try? NNUEEvaluator(url: url) {
            self.nnueEvaluator = loaded
        } else if let bundleURL = Bundle.module.url(forResource: "chess", withExtension: "nnue"),
                  let loaded = try? NNUEEvaluator(url: bundleURL) {
            self.nnueEvaluator = loaded
        } else {
            self.nnueEvaluator = nil
        }
    }

    public var isUsingNNUE: Bool { nnueEvaluator != nil }

    @inline(__always)
    public func evaluate(_ pos: Position) -> Int {
        if let nnueEvaluator {
            return nnueEvaluator.evaluate(pos)
        }
        return classical.evaluate(pos)
    }
}
