import SpriteKit
import UIKit

enum PixelAnimState: String, Hashable, Sendable {
    case idle
    case walk
    case attack
    case die
}

struct PixelSpriteSheetSpec: Sendable {
    let frameSize: CGSize
    let rowMap: [PixelAnimState: Int]
    let timePerFrame: [PixelAnimState: TimeInterval]

    /// Cấu hình chuẩn cho bộ MinifolksHumans (32x32, `die` tự map vào hàng cuối cùng của từng sheet).
    static let minifolksSpec = PixelSpriteSheetSpec(
        frameSize: CGSize(width: 32, height: 32),
        rowMap: [
            .idle: 0,
            .walk: 1,
            .attack: 3,
            .die: Int.max
        ],
        timePerFrame: [
            .idle: 0.19,
            .walk: 0.115,
            .attack: 0.105,
            .die: 0.115
        ]
    )
}

@MainActor
final class PixelSpriteAnimator {
    static let shared = PixelSpriteAnimator()
    private init() {}

    private var textureCache: [String: [SKTexture]] = [:]
    private var previewImageCache: [String: UIImage] = [:]
    private var contentBoundsCache: [String: CGRect] = [:]

    nonisolated static let minifolksSpec = PixelSpriteSheetSpec.minifolksSpec

    /// Trả về bounding box nội dung thật (alpha > 0) chuẩn hóa 0...1 theo hệ tọa độ SpriteKit (gốc dưới-trái)
    func normalizedContentBounds(assetName: String, spec: PixelSpriteSheetSpec) -> CGRect {
        if let cached = contentBoundsCache[assetName] { return cached }
        guard let image = loadImage(named: assetName), let cgImage = image.cgImage else {
            return CGRect(x: 0.2, y: 0.05, width: 0.6, height: 0.8)
        }

        let fw = Int(spec.frameSize.width)
        let fh = Int(spec.frameSize.height)
        let cropRect = CGRect(x: 0, y: 0, width: min(fw, cgImage.width), height: min(fh, cgImage.height))
        guard let frameCG = cgImage.cropping(to: cropRect) else {
            return CGRect(x: 0.2, y: 0.05, width: 0.6, height: 0.8)
        }

        let w = frameCG.width, h = frameCG.height
        var raw = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &raw, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return CGRect(x: 0.2, y: 0.05, width: 0.6, height: 0.8)
        }
        ctx.draw(frameCG, in: CGRect(x: 0, y: 0, width: w, height: h))

        var minX = w, maxX = -1, minY = h, maxY = -1
        for y in 0..<h {
            for x in 0..<w {
                if raw[(y * w + x) * 4 + 3] > 10 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }

        guard maxX >= minX, maxY >= minY else {
            let fallback = CGRect(x: 0.2, y: 0.05, width: 0.6, height: 0.8)
            contentBoundsCache[assetName] = fallback
            return fallback
        }

        // Đổi từ gốc trên-trái (CGImage) sang gốc dưới-trái (SpriteKit)
        let normLeft   = CGFloat(minX) / CGFloat(w)
        let normRight  = CGFloat(maxX + 1) / CGFloat(w)
        let normBottom = CGFloat(h - 1 - maxY) / CGFloat(h)
        let normTop    = CGFloat(h - minY) / CGFloat(h)
        let rect = CGRect(x: normLeft, y: normBottom, width: normRight - normLeft, height: normTop - normBottom)
        contentBoundsCache[assetName] = rect
        return rect
    }

    func textures(assetName: String, state: PixelAnimState, spec: PixelSpriteSheetSpec) -> [SKTexture] {
        let key = "\(assetName)_\(state.rawValue)"
        if let cached = textureCache[key] { return cached }

        guard let image = loadImage(named: assetName), let cgImage = image.cgImage else {
            return []
        }

        let fw = Int(spec.frameSize.width)
        let fh = Int(spec.frameSize.height)
        let cols = cgImage.width / fw
        let rows = cgImage.height / fh
        guard cols > 0, rows > 0 else { return [] }

        let targetRow: Int
        switch state {
        case .idle:
            targetRow = 0
        case .walk:
            targetRow = min(1, rows - 1)
        case .attack:
            targetRow = rows >= 5 ? (rows - 3) : min(2, rows - 1)
        case .die:
            targetRow = max(0, rows - 1)
        }
        var frames: [SKTexture] = []

        for col in 0..<cols {
            let cropRect = CGRect(x: col * fw, y: targetRow * fh, width: fw, height: fh)
            guard let frameCG = cgImage.cropping(to: cropRect) else { continue }
            if !isCompletelyTransparent(frameCG) {
                let tex = SKTexture(cgImage: frameCG)
                tex.filteringMode = .nearest
                frames.append(tex)
            }
        }

        if frames.isEmpty && state != .idle {
            return textures(assetName: assetName, state: .idle, spec: spec)
        }

        textureCache[key] = frames
        return frames
    }

    func action(assetName: String, state: PixelAnimState, spec: PixelSpriteSheetSpec, repeatForever: Bool) -> SKAction? {
        let frames = textures(assetName: assetName, state: state, spec: spec)
        guard !frames.isEmpty else { return nil }
        let tpf: TimeInterval
        switch state {
        case .idle: tpf = 0.19
        case .walk: tpf = 0.115
        case .attack: tpf = 0.105
        case .die: tpf = 0.115
        }
        let anim = SKAction.animate(with: frames, timePerFrame: tpf, resize: false, restore: false)
        return repeatForever ? SKAction.repeatForever(anim) : anim
    }

    func duration(assetName: String, state: PixelAnimState, spec: PixelSpriteSheetSpec) -> TimeInterval {
        let count = max(1, textures(assetName: assetName, state: state, spec: spec).count)
        let tpf: TimeInterval
        switch state {
        case .idle: tpf = 0.19
        case .walk: tpf = 0.115
        case .attack: tpf = 0.105
        case .die: tpf = 0.115
        }
        return TimeInterval(count) * tpf
    }

    func projectileTextures(isMagic: Bool, isWhite: Bool) -> [SKTexture] {
        let key = "proj_trimmed_\(isMagic ? "magic" : "arrow")_\(isWhite ? "w" : "b")"
        if let cached = textureCache[key] { return cached }

        let assetName = isWhite ? "minifolks_projectiles_white" : "minifolks_projectiles_black"
        guard let image = loadImage(named: assetName), let cgImage = image.cgImage else {
            return [rangedProjectileTexture(isMagic: isMagic, isWhite: isWhite)]
        }

        let cell = 16
        let cols = cgImage.width / cell
        let rows = cgImage.height / cell
        let targetRow = min(isMagic ? 2 : 0, max(0, rows - 1))
        var frames: [SKTexture] = []

        for col in 0..<cols {
            let cropRect = CGRect(x: col * cell, y: targetRow * cell, width: cell, height: cell)
            guard let frameCG = cgImage.cropping(to: cropRect),
                  let trimmedRect = nonTransparentBounds(of: frameCG),
                  let trimmedCG = frameCG.cropping(to: trimmedRect) else { continue }
            let tex = SKTexture(cgImage: trimmedCG)
            tex.filteringMode = .nearest
            frames.append(tex)
        }

        if frames.isEmpty {
            return [rangedProjectileTexture(isMagic: isMagic, isWhite: isWhite)]
        }

        textureCache[key] = frames
        return frames
    }

    func rangedProjectileTexture(isMagic: Bool, isWhite: Bool) -> SKTexture {
        let key = "proj_\(isMagic ? "magic" : "arrow")_\(isWhite ? "w" : "b")"
        if let cached = textureCache[key]?.first { return cached }

        let w = isMagic ? 8 : 12
        let h = isMagic ? 8 : 5
        var pixels = [UInt8](repeating: 0, count: w * h * 4)

        func setPx(_ x: Int, _ y: Int, _ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8 = 255) {
            guard x >= 0, x < w, y >= 0, y < h else { return }
            let idx = (y * w + x) * 4
            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = a
        }

        if isMagic {
            let outer: (UInt8, UInt8, UInt8) = isWhite ? (70, 210, 255) : (210, 35, 95)
            let mid: (UInt8, UInt8, UInt8) = isWhite ? (170, 245, 255) : (255, 110, 145)
            let core: (UInt8, UInt8, UInt8) = (255, 255, 245)
            for y in 0..<h {
                for x in 0..<w {
                    let dx = Double(x) - 3.5
                    let dy = Double(y) - 3.5
                    let d = sqrt(dx * dx + dy * dy)
                    if d <= 1.5 { setPx(x, y, core.0, core.1, core.2) }
                    else if d <= 2.6 { setPx(x, y, mid.0, mid.1, mid.2) }
                    else if d <= 3.6 { setPx(x, y, outer.0, outer.1, outer.2, 220) }
                }
            }
        } else {
            let fletch: (UInt8, UInt8, UInt8) = isWhite ? (90, 215, 255) : (235, 65, 75)
            let shaft: (UInt8, UInt8, UInt8) = (175, 125, 75)
            let tip: (UInt8, UInt8, UInt8) = (235, 240, 248)
            for x in 2...9 { setPx(x, 2, shaft.0, shaft.1, shaft.2) }
            setPx(0, 1, fletch.0, fletch.1, fletch.2); setPx(1, 1, fletch.0, fletch.1, fletch.2)
            setPx(0, 2, fletch.0, fletch.1, fletch.2); setPx(1, 2, fletch.0, fletch.1, fletch.2)
            setPx(0, 3, fletch.0, fletch.1, fletch.2); setPx(1, 3, fletch.0, fletch.1, fletch.2)
            setPx(9, 1, tip.0, tip.1, tip.2); setPx(10, 1, tip.0, tip.1, tip.2)
            setPx(10, 2, tip.0, tip.1, tip.2); setPx(11, 2, tip.0, tip.1, tip.2)
            setPx(9, 3, tip.0, tip.1, tip.2); setPx(10, 3, tip.0, tip.1, tip.2)
        }

        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let cg = CGImage(
            width: w,
            height: h,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
        let tex = SKTexture(cgImage: cg)
        tex.filteringMode = .nearest
        textureCache[key] = [tex]
        return tex
    }

    func previewImage(assetName: String, spec: PixelSpriteSheetSpec) -> UIImage? {
        if let cached = previewImageCache[assetName] { return cached }
        guard let image = loadImage(named: assetName), let cgImage = image.cgImage else { return nil }
        let cropRect = CGRect(x: 0, y: 0, width: Int(spec.frameSize.width), height: Int(spec.frameSize.height))
        guard let frameCG = cgImage.cropping(to: cropRect) else { return nil }
        let uiImg = UIImage(cgImage: frameCG)
        previewImageCache[assetName] = uiImg
        return uiImg
    }

    private func nonTransparentBounds(of cgImage: CGImage) -> CGRect? {
        let w = cgImage.width
        let h = cgImage.height
        var raw = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &raw,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w {
                if raw[(y * w + x) * 4 + 3] > 0 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    private func isCompletelyTransparent(_ cgImage: CGImage) -> Bool {
        let w = cgImage.width
        let h = cgImage.height
        var raw = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &raw,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 3, to: raw.count, by: 4) {
            if raw[i] > 0 { return false }
        }
        return true
    }

    private func loadImage(named name: String) -> UIImage? {
        if let url = AssetLoader.url(forResource: name, withExtension: "png"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        return UIImage(named: name)
    }
}
