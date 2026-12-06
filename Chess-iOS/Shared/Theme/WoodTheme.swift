import SwiftUI
import UIKit

enum WoodTheme {
    static let title = "Gỗ Cổ Điển"

    // Colors from spec
    static let lightSquareHex = 0xF0D9B5
    static let darkSquareHex = 0xB58863
    static let frameHex = 0x4A2E1B
    static let accentHex = 0xD9A652

    static let accentColor = Color(red: 0.851, green: 0.651, blue: 0.322) // #D9A652
    static let sealBrown = Color(red: 0.34, green: 0.19, blue: 0.11)

    static let lightSquareUI = UIColor(red: 0xF0 / 255.0, green: 0xD9 / 255.0, blue: 0xB5 / 255.0, alpha: 1)
    static let darkSquareUI = UIColor(red: 0xB5 / 255.0, green: 0x88 / 255.0, blue: 0x63 / 255.0, alpha: 1)
    static let frameUI = UIColor(red: 0x4A / 255.0, green: 0x2E / 255.0, blue: 0x1B / 255.0, alpha: 1)
    static let frameInnerUI = UIColor(red: 0x33 / 255.0, green: 0x1F / 255.0, blue: 0x12 / 255.0, alpha: 1)
    static let accentUI = UIColor(red: 0xD9 / 255.0, green: 0xA6 / 255.0, blue: 0x52 / 255.0, alpha: 1)
    static let coordTextUI = UIColor(red: 0xE8 / 255.0, green: 0xD0 / 255.0, blue: 0xAA / 255.0, alpha: 0.92)

    static let lastMoveHighlightUI = UIColor(red: 0.95, green: 0.82, blue: 0.28, alpha: 0.44)
    static let selectedHighlightUI = UIColor(red: 0.25, green: 0.65, blue: 0.42, alpha: 0.48)
    static let coachHighlightUI = UIColor(red: 0.22, green: 0.62, blue: 0.95, alpha: 0.50)
    static let checkHighlightUI = UIColor(red: 0.88, green: 0.18, blue: 0.16, alpha: 0.72)

    static let whitePieceFill = UIColor(red: 0.98, green: 0.95, blue: 0.89, alpha: 1)
    static let whitePieceStroke = UIColor(red: 0.28, green: 0.18, blue: 0.11, alpha: 1)
    static let blackPieceFill = UIColor(red: 0.14, green: 0.11, blue: 0.09, alpha: 1)
    static let blackPieceStroke = UIColor(red: 0.82, green: 0.67, blue: 0.40, alpha: 0.92)
}
