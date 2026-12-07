import Foundation
import AVFoundation
import UIKit

@MainActor
final class SoundManager {
    static let shared = SoundManager()

    var isEnabled = true {
        didSet {
            if !isEnabled {
                playback.enqueue { $0.stop() }
            } else {
                prepareClips()
            }
        }
    }

    var isHapticsEnabled = true
    var checkVoice: CheckVoice = .male {
        didSet {
            guard isEnabled, let name = checkVoice.resourceName else { return }
            playback.enqueue { $0.prepare([name]) }
        }
    }

    private let playback = AudioPlayback()

    private init() {}

    func selectionChanged() {
        guard isHapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func playSelect() {
        if isHapticsEnabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        play("chess_select")
    }

    func playMove(isCheck: Bool = false) {
        if isHapticsEnabled { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        play("chess_move", stopsSelection: true, isCheckImpact: isCheck)
    }

    func playSoftMove() {
        play("chess_move", volume: 0.35)
    }

    func playCapture(isCheck: Bool = false) {
        if isHapticsEnabled { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        let name = isCheck ? "chess_capture_check" : "chess_capture"
        play(name, stopsSelection: true, isCheckImpact: isCheck)
    }

    func playInvalidMove() {
        play("chess_invalid", interrupts: true)
    }

    func playCheck() {
        if isHapticsEnabled { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        guard let name = checkVoice.resourceName else { return }
        play(name)
    }

    func playGameStart() {
        play("chess_start", interrupts: true)
    }

    func playGameOver(win: Bool?) {
        if isHapticsEnabled {
            let feedback: UINotificationFeedbackGenerator.FeedbackType = win == true ? .success : .error
            UINotificationFeedbackGenerator().notificationOccurred(feedback)
        }
        if let win {
            play(win ? "chess_win" : "chess_loss")
        } else {
            play("chess_draw")
        }
    }

    func playMessageReceived() {
        if isHapticsEnabled { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
        play("chess_message", volume: 0.78)
    }

    private func prepareClips() {
        guard isEnabled else { return }
        var names = [
            "chess_select",
            "chess_move",
            "chess_capture",
            "chess_capture_check",
            "chess_start",
            "chess_invalid",
            "chess_win",
            "chess_loss",
            "chess_draw",
            "chess_message"
        ]
        if let voice = checkVoice.resourceName {
            names.append(voice)
        }
        let clipsToPrepare = names
        playback.enqueue { $0.prepare(clipsToPrepare) }
    }

    private func play(
        _ name: String,
        interrupts: Bool = false,
        stopsSelection: Bool = false,
        isCheckImpact: Bool = false,
        volume: Float = 1
    ) {
        guard isEnabled else { return }
        playback.enqueue {
            $0.play(
                name,
                interrupts: interrupts,
                stopsSelection: stopsSelection,
                isCheckImpact: isCheckImpact,
                volume: volume
            )
        }
    }
}
