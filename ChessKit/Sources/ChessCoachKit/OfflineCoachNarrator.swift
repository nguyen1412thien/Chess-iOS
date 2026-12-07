import Foundation
import ChessCore
import ChessEngine

public enum OfflineCoachNarrator {
    public static func narrate(
        question: String,
        state: ChessState,
        openingName: String,
        playerSide: Side?,
        isPlayersTurn: Bool,
        analysis: SearchInfo?,
        facts: CoachFacts,
        verdict: MoveVerdict?
    ) -> String {
        let turnLabel = state.turn.displayName
        let lower = question.lowercased()
        let isMoveSuggestion = lower.contains("gợi ý") || lower.contains("goi y")
            || lower.contains("đi đâu") || lower.contains("nên đi")
        var lines: [String] = []

        let bestLine = analysis?.lines.first
        let evalText = formatEvaluation(score: bestLine?.score, turn: state.turn)
        let bestSAN = bestLine.map { ChessEngine.san(for: $0.move, in: state) }
        let pvSAN = bestLine.map { CoachTactics.formatPV($0.pv, from: state, maxMoves: 8) } ?? ""

        if !isPlayersTurn {
            let mySideLabel = playerSide?.displayName ?? state.turn.opposite.displayName
            if isMoveSuggestion {
                lines.append("Hiện đang là lượt đối thủ (\(turnLabel)). Hãy chờ đối thủ đi xong rồi bấm **Gợi ý nước đi** để Trợ lý gợi ý cho phe \(mySideLabel).")
            }
            lines.append("Đánh giá (\(turnLabel) đi): \(evalText).")
            if !openingName.isEmpty && openingName != "Chưa xác định" {
                lines.append("Khai cuộc: \(openingName).")
            }
            if let verdict {
                lines.append(formatVerdict(verdict))
            }
            if isMoveSuggestion, let bestSAN {
                lines.append("Cảnh báo: đề phòng đối thủ đi **\(bestSAN)**.")
            }
            return lines.joined(separator: "\n")
        }

        let depth = analysis?.depth ?? 0
        lines.append("Đánh giá (\(turnLabel) đi, depth \(depth)): \(evalText).")
        if !openingName.isEmpty && openingName != "Chưa xác định" {
            lines.append("Khai cuộc: \(openingName).")
        }
        if let verdict {
            lines.append(formatVerdict(verdict))
        }
        if facts.inCheck {
            lines.append("Vua \(turnLabel) đang bị chiếu, cần ưu tiên thoát chiếu an toàn.")
        }
        if !facts.hangingEnemyPieces.isEmpty {
            lines.append("Cơ hội chiến thuật: đối phương đang treo \(facts.hangingEnemyPieces.prefix(2).joined(separator: ", ")).")
        }
        if !facts.hangingFriendlyPieces.isEmpty {
            lines.append("Cảnh báo: quân nhà đang bị đe dọa (\(facts.hangingFriendlyPieces.prefix(2).joined(separator: ", "))).")
        }
        if facts.uncastledInOpenCenter {
            lines.append("Lưu ý an toàn: Vua vẫn ở trung tâm trong khi cột giữa đang mở, nên cân nhắc nhập thành.")
        }

        if let bestSAN {
            lines.append("Nước đề xuất: **\(bestSAN)**.")
        } else {
            lines.append("Không còn nước đi hợp lệ.")
        }

        if !pvSAN.isEmpty {
            lines.append("Biến chính dự kiến: \(pvSAN).")
        }

        if let linesCount = analysis?.lines.count, linesCount >= 2, let backup = analysis?.lines[1] {
            let backupSAN = ChessEngine.san(for: backup.move, in: state)
            let backupWhiteCp = state.turn == .white ? backup.score.rawCP : -backup.score.rawCP
            let backupStr = String(format: "%+.2f", Double(backupWhiteCp) / 100.0)
            lines.append("Phương án 2: \(backupSAN) (\(backupStr)).")
        }

        return lines.joined(separator: "\n")
    }

    public static func formatVerdict(_ verdict: MoveVerdict) -> String {
        let cat = verdict.category.rawValue
        if verdict.bestMove == verdict.playedMove || verdict.dropCp <= 20 {
            return "Nước vừa đi (\(verdict.playedSAN)): \(cat.capitalized)."
        }
        let loss = String(format: "%.1f", Double(max(0, verdict.dropCp)) / 100.0)
        let alt = verdict.bestSAN.map { ", nên đi \($0)" } ?? ""
        return "Nước vừa đi (\(verdict.playedSAN)): \(cat.capitalized) (mất ~\(loss) tốt\(alt))."
    }

    public static func formatEvaluation(score: SearchScore?, turn: Side) -> String {
        guard let score else { return "0.00 (Cân bằng)" }
        if let mate = score.mateInMoves {
            let sideWinning = (mate > 0) ? turn : turn.opposite
            return "\(sideWinning.displayName) chiếu hết trong \(abs(mate)) nước"
        }
        let whiteCp = turn == .white ? score.rawCP : -score.rawCP
        let pawns = Double(whiteCp) / 100.0
        let scoreStr = String(format: "%+.2f", pawns)
        if abs(whiteCp) < 35 { return "\(scoreStr) (Cân bằng)" }
        if whiteCp >= 200 { return "\(scoreStr) (Trắng thắng thế rõ)" }
        if whiteCp > 0 { return "\(scoreStr) (Trắng nhỉnh hơn)" }
        if whiteCp <= -200 { return "\(scoreStr) (Đen thắng thế rõ)" }
        return "\(scoreStr) (Đen nhỉnh hơn)"
    }
}
