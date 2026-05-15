import SwiftUI

/// The outline of a notch panel that wraps around the hardware notch:
/// two shoulders rise alongside the notch to the screen's top, with small
/// rounded outer "wings" that flare softly at the top edge. The body
/// hangs below with a wider, more softly rounded bottom.
struct NotchWrappingShape: Shape {
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    /// Radius at the notch's bottom corners (= the hardware notch's own
    /// bottom radius). The panel curves INWARD here so it hugs the notch.
    let notchCornerRadius: CGFloat
    /// Radius at the panel's outer BOTTOM corners.
    let bottomCornerRadius: CGFloat
    /// Radius at the panel's outer TOP corners — the "wings" that flare
    /// off the top of each shoulder.
    let topCornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let W = rect.width
        let H = rect.height
        let notchLeft = (W - notchWidth) / 2
        let notchRight = notchLeft + notchWidth
        let nR = min(notchCornerRadius, notchHeight, notchWidth / 2)
        let bR = min(bottomCornerRadius, W / 2, H / 2)
        let tR = min(topCornerRadius, max(0, notchLeft), H / 2)
        let nH = notchHeight

        var p = Path()
        // Top-left "wing": curve outward from the left edge up to the top edge.
        p.move(to: CGPoint(x: 0, y: tR))
        p.addQuadCurve(
            to: CGPoint(x: tR, y: 0),
            control: CGPoint(x: 0, y: 0)
        )
        // Top edge of left shoulder to notch's top-left.
        p.addLine(to: CGPoint(x: notchLeft, y: 0))
        // --- notch cutout ---
        p.addLine(to: CGPoint(x: notchLeft, y: nH - nR))
        p.addQuadCurve(
            to: CGPoint(x: notchLeft + nR, y: nH),
            control: CGPoint(x: notchLeft + nR, y: nH - nR)
        )
        p.addLine(to: CGPoint(x: notchRight - nR, y: nH))
        p.addQuadCurve(
            to: CGPoint(x: notchRight, y: nH - nR),
            control: CGPoint(x: notchRight - nR, y: nH - nR)
        )
        p.addLine(to: CGPoint(x: notchRight, y: 0))
        // Top edge of right shoulder to top-right "wing".
        p.addLine(to: CGPoint(x: W - tR, y: 0))
        // Top-right "wing".
        p.addQuadCurve(
            to: CGPoint(x: W, y: tR),
            control: CGPoint(x: W, y: 0)
        )
        // Right side down to bottom-right rounded corner.
        p.addLine(to: CGPoint(x: W, y: H - bR))
        p.addQuadCurve(
            to: CGPoint(x: W - bR, y: H),
            control: CGPoint(x: W, y: H)
        )
        // Bottom edge.
        p.addLine(to: CGPoint(x: bR, y: H))
        // Bottom-left rounded corner.
        p.addQuadCurve(
            to: CGPoint(x: 0, y: H - bR),
            control: CGPoint(x: 0, y: H)
        )
        p.closeSubpath()
        return p
    }
}
