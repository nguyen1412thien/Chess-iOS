import SwiftUI
import UIKit

enum ChessTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case simpleModern = "simple_modern"
    case classicGreen = "classic_green"
    case minifolksHumans = "minifolks_humans"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .simpleModern: "Tối Giản (Simple)"
        case .classicGreen: "Cổ Điển (Xanh Lá)"
        case .minifolksHumans: "Minifolks Pixel"
        }
    }

    var isAnimatedPixelTheme: Bool {
        self == .minifolksHumans
    }

    var pixelSpec: PixelSpriteSheetSpec? {
        self == .minifolksHumans ? .minifolksSpec : nil
    }

    // MARK: - SwiftUI Tokens

    var accentColor: Color {
        switch self {
        case .simpleModern:
            Color(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0) // #7B61FF
        case .classicGreen:
            Color(red: 119.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0) // #779555
        case .minifolksHumans:
            Color(red: 90.0 / 255.0, green: 143.0 / 255.0, blue: 73.0 / 255.0) // #5A8F49
        }
    }

    var sealBackground: Color {
        switch self {
        case .simpleModern:
            Color(red: 0x34 / 255.0, green: 0x36 / 255.0, blue: 0x4C / 255.0) // #34364C
        case .classicGreen:
            Color(red: 79.0 / 255.0, green: 106.0 / 255.0, blue: 54.0 / 255.0) // #4F6A36
        case .minifolksHumans:
            Color(red: 64.0 / 255.0, green: 84.0 / 255.0, blue: 52.0 / 255.0)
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
        case .minifolksHumans:
            return colorScheme == .dark
                ? [Color(red: 0x2D / 255.0, green: 0x47 / 255.0, blue: 0x39 / 255.0), Color(red: 0x1D / 255.0, green: 0x2F / 255.0, blue: 0x26 / 255.0)]
                : [Color(red: 0x49 / 255.0, green: 0x6F / 255.0, blue: 0x5D / 255.0), Color(red: 0x2D / 255.0, green: 0x47 / 255.0, blue: 0x39 / 255.0)]
        }
    }

    // MARK: - SpriteKit Tokens

    var lightSquareUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xE8 / 255.0, green: 0xED / 255.0, blue: 0xF9 / 255.0, alpha: 1) // #E8EDF9
        case .classicGreen: UIColor(red: 239.0 / 255.0, green: 238.0 / 255.0, blue: 210.0 / 255.0, alpha: 1) // #EFEED2
        case .minifolksHumans: UIColor(red: 0xE8 / 255.0, green: 0xE3 / 255.0, blue: 0xB5 / 255.0, alpha: 1) // #E8E3B5
        }
    }

    var darkSquareUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 1) // #B7C0D8
        case .classicGreen: UIColor(red: 119.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0, alpha: 1) // #779555
        case .minifolksHumans: UIColor(red: 0x7F / 255.0, green: 0xB0 / 255.0, blue: 0x69 / 255.0, alpha: 1) // #7FB069
        }
    }

    var frameUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xF4 / 255.0, green: 0xF7 / 255.0, blue: 0xFA / 255.0, alpha: 1) // #F4F7FA
        case .classicGreen: UIColor(red: 248.0 / 255.0, green: 248.0 / 255.0, blue: 248.0 / 255.0, alpha: 1) // #F8F8F8
        case .minifolksHumans: UIColor(red: 0x5C / 255.0, green: 0x3D / 255.0, blue: 0x2E / 255.0, alpha: 1) // #5C3D2E
        }
    }

    var frameInnerUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 0.6)
        case .classicGreen: UIColor(red: 119.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0, alpha: 0.45) // #779555
        case .minifolksHumans: UIColor(red: 0xA4 / 255.0, green: 0x71 / 255.0, blue: 0x48 / 255.0, alpha: 1) // #A47148
        }
    }

    var frameBorderUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0xB7 / 255.0, green: 0xC0 / 255.0, blue: 0xD8 / 255.0, alpha: 0.5)
        case .classicGreen: UIColor(red: 0xC8 / 255.0, green: 0xD1 / 255.0, blue: 0xBE / 255.0, alpha: 0.70) // #C8D1BE
        case .minifolksHumans: UIColor(red: 0x3E / 255.0, green: 0x27 / 255.0, blue: 0x1D / 255.0, alpha: 1) // #3E271D
        }
    }

    var coordTextUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x34 / 255.0, green: 0x36 / 255.0, blue: 0x4C / 255.0, alpha: 0.72) // #34364C
        case .classicGreen: UIColor(red: 0x5C / 255.0, green: 0x63 / 255.0, blue: 0x56 / 255.0, alpha: 0.85) // #5C6356
        case .minifolksHumans: UIColor(red: 0xE8 / 255.0, green: 0xE3 / 255.0, blue: 0xB5 / 255.0, alpha: 0.92) // #E8E3B5
        }
    }

    var selectedHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.50) // #7B61FF @ 50%
        case .classicGreen: UIColor(red: 0xF6 / 255.0, green: 0xF6 / 255.0, blue: 0x69 / 255.0, alpha: 0.62) // #F6F669
        case .minifolksHumans: UIColor(red: 0xF4 / 255.0, green: 0xD3 / 255.0, blue: 0x5E / 255.0, alpha: 0.62) // #F4D35E
        }
    }

    var lastMoveHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.26)
        case .classicGreen: UIColor(red: 0xF6 / 255.0, green: 0xF6 / 255.0, blue: 0x69 / 255.0, alpha: 0.42) // #F6F669
        case .minifolksHumans: UIColor(red: 0xF4 / 255.0, green: 0xD3 / 255.0, blue: 0x5E / 255.0, alpha: 0.36) // #F4D35E
        }
    }

    var coachHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0.22, green: 0.62, blue: 0.95, alpha: 0.44)
        case .classicGreen, .minifolksHumans: UIColor(red: 0.22, green: 0.62, blue: 0.95, alpha: 0.48)
        }
    }

    var checkHighlightUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0.92, green: 0.24, blue: 0.24, alpha: 0.68)
        case .classicGreen, .minifolksHumans: UIColor(red: 0.92, green: 0.24, blue: 0.24, alpha: 0.72)
        }
    }

    var hintDotUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.50) // #7B61FF @ 50%
        case .classicGreen: UIColor.black.withAlphaComponent(0.24)
        case .minifolksHumans: UIColor(red: 0x4E / 255.0, green: 0xCD / 255.0, blue: 0xC4 / 255.0, alpha: 0.76) // #4ECDC4
        }
    }

    var hintRingUI: UIColor {
        switch self {
        case .simpleModern: UIColor(red: 0x7B / 255.0, green: 0x61 / 255.0, blue: 0xFF / 255.0, alpha: 0.55)
        case .classicGreen: UIColor.black.withAlphaComponent(0.28)
        case .minifolksHumans: UIColor(red: 0x4E / 255.0, green: 0xCD / 255.0, blue: 0xC4 / 255.0, alpha: 0.85) // #4ECDC4
        }
    }

    // MARK: - Piece Assets

    func pieceResourceName(for piece: Piece) -> String {
        switch self {
        case .classicGreen:
            "classic_green_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        case .simpleModern:
            "simple_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        case .minifolksHumans:
            "minifolks_\(piece.side.rawValue)_\(piece.kind.rawValue)"
        }
    }

    // MARK: - Animation Profile

    var animationProfile: ChessAnimationProfile {
        switch self {
        case .classicGreen, .minifolksHumans:
            ChessAnimationProfile(
                liftScale: 0.06,
                liftHeightRatio: 0.10,
                travelBaseDuration: 0.18,
                travelDistanceFactor: 0.018,
                travelMaxDuration: 0.30,
                landingDuration: 0.12,
                captureLandingDuration: 0.14,
                checkLandingDuration: 0.11,
                squashX: 1.012,
                squashY: 0.990,
                captureSquashX: 1.022,
                captureSquashY: 0.982,
                knightArcHeightRatio: 0.18,
                normalArcHeightRatio: 0.045
            )
        case .simpleModern:
            ChessAnimationProfile(
                liftScale: 0.05,
                liftHeightRatio: 0.085,
                travelBaseDuration: 0.15,
                travelDistanceFactor: 0.015,
                travelMaxDuration: 0.26,
                landingDuration: 0.10,
                captureLandingDuration: 0.12,
                checkLandingDuration: 0.10,
                squashX: 1.008,
                squashY: 0.993,
                captureSquashX: 1.016,
                captureSquashY: 0.986,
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
