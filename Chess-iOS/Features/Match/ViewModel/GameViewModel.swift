import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class GameViewModel {
    // Core Match State
    var state: ChessState = .initial
    var stateHistory: [ChessState] = [.initial]
    var history: [MoveRecord] = []
    var positionCounts: [String: Int] = [:]
    var outcome: GameOutcome = .ongoing

    // Mode & Players
    var mode: GameMode = .ai
    var hasActiveMatch = false
    var playerSide: Side = .white
    var aiLevel: AILevel = .club
    var preferredAISide: Side? = .white // nil means random

    // Board Interaction
    var selectedSquare: Square?
    var legalMovesForSelected: [Move] = []
    var pendingPromotionMove: Move?
    var isBoardFlipped = false

    // Audio & Animation Triggers
    var moveAudioID = 0
    var moveIsCheck = false
    var openingAnimationID = 0
    var undoMoves: [Move] = []
    var undoMoveAudioID = 0
    var pendingMoveSound: (id: Int, isCapture: Bool, isCheck: Bool)?

    // AI State
    var isAIThinking = false
    var aiTask: Task<Void, Never>?
    var winStreak: Int {
        didSet { UserDefaults.standard.set(winStreak, forKey: "chess_win_streak") }
    }

    // Replay State
    var replayIndex: Int?
    var isAutoReplaying = false
    var autoReplayTask: Task<Void, Never>?

    // Coach & Chat
    var coachMessages: [ChatMessage] = []
    var isCoachThinking = false
    var coachHighlightMove: Move?
    var unreadChatCount = 0

    // PvP State
    var pvpRoom: PvPRoom?
    var pvpToken: String?
    var pvpLocalSide: Side?
    var pvpChatMessages: [PvPChatMessage] = []
    var pvpTimeline: [ChatMessage] = []
    var isPvpChatOpen = false
    var pvpMoveError: String?
    var pvpRematchError: String?
    var pvpRematchNotice: String?
    var isSendingRematch = false
    var pvpGameTimeSeconds: TimeInterval = 600
    var pvpMoveTimeoutSeconds: TimeInterval = 60
    var pvpMoveRemainingSeconds: TimeInterval = 60
    var whiteRemainingSeconds: TimeInterval = 600
    var blackRemainingSeconds: TimeInterval = 600
    var clockTask: Task<Void, Never>?
    var pvpSyncTask: Task<Void, Never>?
    var pvpCountdownSeconds: Int? = nil
    var pvpServerOffsetMs: Double = 0
    var pvpCountdownTask: Task<Void, Never>?

    // Settings (persisted)
    var theme: ChessTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "chess_theme") }
    }
    var isSoundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isSoundEnabled, forKey: "chess_sound_enabled")
            SoundManager.shared.isEnabled = isSoundEnabled
        }
    }
    var isHapticsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isHapticsEnabled, forKey: "chess_haptics_enabled")
            SoundManager.shared.isHapticsEnabled = isHapticsEnabled
        }
    }
    var checkVoice: CheckVoice {
        didSet {
            UserDefaults.standard.set(checkVoice.rawValue, forKey: "chess_check_voice")
            SoundManager.shared.checkVoice = checkVoice
        }
    }
    var geminiApiKey: String {
        didSet { UserDefaults.standard.set(geminiApiKey, forKey: "chess_gemini_api_key") }
    }

    init() {
        let defaults = UserDefaults.standard
        self.winStreak = defaults.integer(forKey: "chess_win_streak")

        if let rawTheme = defaults.string(forKey: "chess_theme") {
            if rawTheme == "classic_wood" {
                self.theme = .classicGreen
            } else if let parsedTheme = ChessTheme(rawValue: rawTheme) {
                self.theme = parsedTheme
            } else {
                self.theme = .simpleModern
            }
        } else {
            self.theme = .simpleModern
        }

        let sound = defaults.object(forKey: "chess_sound_enabled") as? Bool ?? true
        self.isSoundEnabled = sound

        let haptics = defaults.object(forKey: "chess_haptics_enabled") as? Bool ?? true
        self.isHapticsEnabled = haptics

        if let rawVoice = defaults.string(forKey: "chess_check_voice"),
           let parsedVoice = CheckVoice(rawValue: rawVoice) {
            self.checkVoice = parsedVoice
        } else {
            self.checkVoice = .male
        }

        self.geminiApiKey = defaults.string(forKey: "chess_gemini_api_key") ?? ""
        self.positionCounts = [ChessEngine.repetitionKey(for: .initial): 1]

        SoundManager.shared.isEnabled = sound
        SoundManager.shared.isHapticsEnabled = haptics
        SoundManager.shared.checkVoice = checkVoice
    }
}
