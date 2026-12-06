import SwiftUI

struct PawnIconShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height)
        let ox = rect.midX - s / 2
        let oy = rect.midY - s / 2

        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: ox + nx * s, y: oy + ny * s)
        }

        var path = Path()

        // Head
        let headRadius = s * 0.185
        let headCenter = pt(0.50, 0.185)
        path.addEllipse(in: CGRect(
            x: headCenter.x - headRadius,
            y: headCenter.y - headRadius,
            width: headRadius * 2,
            height: headRadius * 2
        ))

        // Collar
        path.addRoundedRect(
            in: CGRect(x: ox + 0.31 * s, y: oy + 0.355 * s, width: 0.38 * s, height: 0.08 * s),
            cornerSize: CGSize(width: 0.04 * s, height: 0.04 * s)
        )

        // Body
        var body = Path()
        body.move(to: pt(0.385, 0.42))
        body.addQuadCurve(to: pt(0.245, 0.81), control: pt(0.37, 0.64))
        body.addLine(to: pt(0.755, 0.81))
        body.addQuadCurve(to: pt(0.615, 0.42), control: pt(0.63, 0.64))
        body.closeSubpath()
        path.addPath(body)

        // Base
        path.addRoundedRect(
            in: CGRect(x: ox + 0.165 * s, y: oy + 0.805 * s, width: 0.67 * s, height: 0.195 * s),
            cornerSize: CGSize(width: 0.065 * s, height: 0.065 * s)
        )

        return path
    }
}
