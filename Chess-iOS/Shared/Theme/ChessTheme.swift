import SwiftUI
import UIKit

enum ChessTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case simpleModern = "simple_modern"
    case classicWood = "classic_wood"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classicWood: "Gỗ Cổ Điển"
        case .simpleModern: "Tối Giản (Simple)"
        }
    }

    // MARK: - SwiftUI Tokens

    var accentColor: Color {
        switch self {
        case .classicWood:
            WoodTheme.accentColor
        case .simpleModern:
            Color(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0) // #7B61FF
        }
    }

    var sealBackground: Color {
        switch self {
        case .classicWood:
            WoodTheme.sealBrown
        case .simpleModern:
            Color(red: 0x34 / 255.0, green: 0x36 / 255.0, blue: 0x4C / 255.0) // #34364C
        }
    }

    func backdropColors(for colorScheme: ColorScheme) -> [Color] {
        switch self {
        case .classicWood:
            return colorScheme == .dark
                ? [Color(red: 0.13, green: 0.09, blue: 0.07), Color(red: 0.08, green: 0.05, blue: 0.04)]
                : [Color(red: 0.96, green: 0.92, blue: 0.86), Color(red: 0.89, green: 0.81, blue: 0.70)]
        case .simpleModern:
            return colorScheme == .dark
                ? [Color(red: 0x1D / 255.0, green: 0x1F / 255.0, blue: 0x2E / 255.0), Color(red: 0x12 / 255.0, green: 0x13 / 255.0, blue: 0x1D / 255.0)]
                : [Color(red: 0xF4 / 255.0, green: 0xF7 / 255.0, blue: 0xFA / 255.0), Color(red: 0xE8 / 255.0, green: 0xED / 255.0, blue: 0xF9 / 255.0)]
        }
    }

    // MARK: - SpriteKit Tokens

    var lightSquareUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.lightSquareUI
        case .simpleModern: UIColor(red: 0xE8 / 255.0, green: 0xED / 255.0, blue: 0xF9 / 255.0, alpha: 1) // #E8EDF9
        }
    }

    var darkSquareUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.darkSquareUI
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 1) // #B7C0D8
        }
    }

    var frameUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.frameUI
        case .simpleModern: UIColor(red: 0xF4 / 255.0, green: 0xF7 / 255.0, blue: 0xFA / 255.0, alpha: 1) // #F4F7FA
        }
    }

    var frameInnerUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.frameInnerUI
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 0.6)
        }
    }

    var frameBorderUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.accentUI.withAlphaComponent(0.45)
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 0.5)
        }
    }

    var coordTextUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.coordTextUI
        case .simpleModern: UIColor(red: 0x34 / 255.0, green: 0x36 / 255.0, blue: 0x4C / 255.0, alpha: 0.72) // #34364C
        }
    }

    var selectedHighlightUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.selectedHighlightUI
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.50) // #7B61FF @ 50%
        }
    }

    var lastMoveHighlightUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.lastMoveHighlightUI
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.26)
        }
    }

    var coachHighlightUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.coachHighlightUI
        case .simpleModern: UIColor(red: 0.22, green: 0.62, blue: 0.95, alpha: 0.44)
        }
    }

    var checkHighlightUI: UIColor {
        switch self {
        case .classicWood: WoodTheme.checkHighlightUI
        case .simpleModern: UIColor(red: 0.92, green: 0.24, blue: 0.24, alpha: 0.68)
        }
    }

    var hintDotUI: UIColor {
        switch self {
        case .classicWood: UIColor.black.withAlphaComponent(0.26)
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.50) // #7B61FF @ 50%
        }
    }

    var hintRingUI: UIColor {
        switch self {
        case .classicWood: UIColor.black.withAlphaComponent(0.28)
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.55)
        }
    }

    // MARK: - Piece Assets

    func simplePieceResourceName(for piece: Piece) -> String {
        "simple_\(piece.side.rawValue)_\(piece.kind.rawValue)"
    }

    // MARK: - Animation Profile

    var animationProfile: ChessAnimationProfile {
        switch self {
        case .classicWood:
            ChessAnimationProfile(
                liftScale: 0.09,
                liftHeightRatio: 0.15,
                travelBaseDuration: 0.28,
                travelDistanceFactor: 0.032,
                travelMaxDuration: 0.48,
                landingDuration: 0.24,
                captureLandingDuration: 0.29,
                checkLandingDuration: 0.22,
                squashX: 1.05,
                squashY: 0.95,
                captureSquashX: 1.08,
                captureSquashY: 0.92,
                knightArcHeightRatio: 0.28,
                normalArcHeightRatio: 0.08
            )
        case .simpleModern:
            ChessAnimationProfile(
                liftScale: 0.075,
                liftHeightRatio: 0.12,
                travelBaseDuration: 0.24,
                travelDistanceFactor: 0.028,
                travelMaxDuration: 0.42,
                landingDuration: 0.21,
                captureLandingDuration: 0.25,
                checkLandingDuration: 0.19,
                squashX: 1.035,
                squashY: 0.965,
                captureSquashX: 1.06,
                captureSquashY: 0.94,
                knightArcHeightRatio: 0.22,
                normalArcHeightRatio: 0.04
            )
        }
    }
}

struct ChessAnimationProfile: Sendable {
    let liftScale: CGFloat
    let liftHeightRatio: CGFloat
    let travelBaseDuration: TimeInterval
    let travelDistanceFactor: TimeInterval
    let travelMaxDuration: TimeInterval
    let landingDuration: TimeInterval
    let captureLandingDuration: TimeInterval
    let checkLandingDuration: TimeInterval
    let squashX: CGFloat
    let squashY: CGFloat
    let captureSquashX: CGFloat
    let captureSquashY: CGFloat
    let knightArcHeightRatio: CGFloat
    let normalArcHeightRatio: CGFloat
}
