import SwiftUI
import UIKit

enum ChessTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case simpleModern = "simple_modern"
    case classicGreen = "classic_green"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .simpleModern: "Tối Giản (Simple)"
        case .classicGreen: "Cổ Điển (Xanh Lá)"
        }
    }

    // MARK: - SwiftUI Tokens

    var accentColor: Color {
        switch self {
        case .simpleModern:
            Color(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0) // #7B61FF
        case .classicGreen:
            Color(red: 119.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0) // #779555
        }
    }

    var sealBackground: Color {
        switch self {
        case .simpleModern:
            Color(red: 0x34 / 255.0, green: 0x36 / 255.0, blue: 0x4C / 255.0) // #34364C
        case .classicGreen:
            Color(red: 79.0 / 255.0, green: 106.0 / 255.0, blue: 54.0 / 255.0) // #4F6A36
        }
    }

    func backdropColors(for colorScheme: ColorScheme) -> [Color] {
        switch self {
        case .simpleModern:
            return colorScheme == .dark
                ? [Color(red: 0x1D / 255.0, green: 0x1F / 255.0, blue: 0x2E / 255.0), Color(red: 0x12 / 255.0, green: 0x13 / 255.0, blue: 0x1D / 255.0)]
                : [Color(red: 0xF4 / 255.0, green: 0xF7 / 255.0, blue: 0xFA / 255.0), Color(red: 0xE8 / 255.0, green: 0xED / 255.0, blue: 0xF9 / 255.0)]
        case .classicGreen:
            return colorScheme == .dark
                ? [Color(red: 0.09, green: 0.11, blue: 0.08), Color(red: 0.05, green: 0.07, blue: 0.05)]
                : [Color(red: 0.96, green: 0.97, blue: 0.94), Color(red: 0.91, green: 0.93, blue: 0.88)]
        }
    }

    // MARK: - SpriteKit Tokens

    var lightSquareUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xE8 / 255.0, green: 0xED / 255.0, blue: 0xF9 / 255.0, alpha: 1) // #E8EDF9
        case .classicGreen: UIColor(red: 239.0 / 255.0, green: 238.0 / 255.0, blue: 210.0 / 255.0, alpha: 1) // #EFEED2
        }
    }

    var darkSquareUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 1) // #B7C0D8
        case .classicGreen: UIColor(red: 119.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0, alpha: 1) // #779555
        }
    }

    var frameUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xF4 / 255.0, green: 0xF7 / 255.0, blue: 0xFA / 255.0, alpha: 1) // #F4F7FA
        case .classicGreen: UIColor(red: 248.0 / 255.0, green: 248.0 / 255.0, blue: 248.0 / 255.0, alpha: 1) // #F8F8F8
        }
    }

    var frameInnerUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 0.6)
        case .classicGreen: UIColor(red: 119.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0, alpha: 0.45) // #779555
        }
    }

    var frameBorderUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 0.5)
        case .classicGreen: UIColor(red: 0xC8 / 255.0, green: 0xD1 / 255.0, blue: 0xBE / 255.0, alpha: 0.70) // #C8D1BE
        }
    }

    var coordTextUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x34 / 255.0, green: 0x36 / 255.0, blue: 0x4C / 255.0, alpha: 0.72) // #34364C
        case .classicGreen: UIColor(red: 0x5C / 255.0, green: 0x63 / 255.0, blue: 0x56 / 255.0, alpha: 0.85) // #5C6356
        }
    }

    var selectedHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.50) // #7B61FF @ 50%
        case .classicGreen: UIColor(red: 0xF6 / 255.0, green: 0xF6 / 255.0, blue: 0x69 / 255.0, alpha: 0.62) // #F6F669
        }
    }

    var lastMoveHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.26)
        case .classicGreen: UIColor(red: 0xF6 / 255.0, green: 0xF6 / 255.0, blue: 0x69 / 255.0, alpha: 0.42) // #F6F669
        }
    }

    var coachHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0.22, green: 0.62, blue: 0.95, alpha: 0.44)
        case .classicGreen: UIColor(red: 0.22, green: 0.62, blue: 0.95, alpha: 0.48)
        }
    }

    var checkHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0.92, green: 0.24, blue: 0.24, alpha: 0.68)
        case .classicGreen: UIColor(red: 0.92, green: 0.24, blue: 0.24, alpha: 0.72)
        }
    }

    var hintDotUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.50) // #7B61FF @ 50%
        case .classicGreen: UIColor.black.withAlphaComponent(0.22)
        }
    }

    var hintRingUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.55)
        case .classicGreen: UIColor.black.withAlphaComponent(0.26)
        }
    }

    // MARK: - Piece Assets

    func pieceResourceName(for piece: Piece) -> String {
        switch self {
        case .classicGreen:
            "classic_green_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        case .simpleModern:
            "simple_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        }
    }

    // MARK: - Animation Profile

    var animationProfile: ChessAnimationProfile {
        switch self {
        case .classicGreen:
            ChessAnimationProfile(
                liftScale: 0.06,
                liftHeightRatio: 0.10,
                travelBaseDuration: 0.24,
                travelDistanceFactor: 0.026,
                travelMaxDuration: 0.40,
                landingDuration: 0.16,
                captureLandingDuration: 0.19,
                checkLandingDuration: 0.15,
                squashX: 1.018,
                squashY: 0.985,
                captureSquashX: 1.032,
                captureSquashY: 0.972,
                knightArcHeightRatio: 0.18,
                normalArcHeightRatio: 0.045
            )
        case .simpleModern:
            ChessAnimationProfile(
                liftScale: 0.05,
                liftHeightRatio: 0.085,
                travelBaseDuration: 0.20,
                travelDistanceFactor: 0.022,
                travelMaxDuration: 0.35,
                landingDuration: 0.14,
                captureLandingDuration: 0.17,
                checkLandingDuration: 0.13,
                squashX: 1.012,
                squashY: 0.990,
                captureSquashX: 1.024,
                captureSquashY: 0.980,
                knightArcHeightRatio: 0.15,
                normalArcHeightRatio: 0.03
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
