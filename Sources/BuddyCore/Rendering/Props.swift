import CoreGraphics
import Foundation

/// Mode props: the laptop for Work, the book for Reading / Locked In, and headphones.
/// Shared by every character; the web version mirrors these shapes.
enum Props {
    static let ink = CGColor.hex("4b2d28")

    /// A laptop seen from the front: the lid's back (with a little sprout logo) and the
    /// front edge of the base. About 34 × 24 units, base resting at y = -11.
    static func laptop(_ ctx: CGContext, at c: CGPoint, scale k: CGFloat, alpha: Double) {
        guard alpha > 0.01 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1))); ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.translateBy(x: c.x, y: c.y); ctx.scaleBy(x: k, y: k)
        let base = CGPath(roundedRect: CGRect(x: -19, y: -13, width: 38, height: 4.5), cornerWidth: 2, cornerHeight: 2, transform: nil)
        Kit.paint(ctx, base, .hex("aeb7c4"), ink, 1.3)
        let lid = CGPath(roundedRect: CGRect(x: -16.5, y: -10, width: 33, height: 22), cornerWidth: 3, cornerHeight: 3, transform: nil)
        Kit.paint(ctx, lid, .hex("d9dfe7"), ink, 1.5)
        Kit.fill(ctx, CGPath(roundedRect: CGRect(x: -14.5, y: 6, width: 29, height: 3.5), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil), .hex("ffffff", alpha: 0.45))
        Kit.miniSprout(ctx, 0, -4, 0.1, 0.6)
        ctx.endTransparencyLayer()
    }

    /// A hardback book held open toward the reader: we see its cover. While a page turns
    /// (`turn` 0 → 1) a page arcs over the top from right to left.
    static func book(_ ctx: CGContext, at c: CGPoint, scale k: CGFloat, turn: Double, alpha: Double) {
        guard alpha > 0.01 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1))); ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.translateBy(x: c.x, y: c.y); ctx.scaleBy(x: k, y: k)
        if turn > 0.01 && turn < 0.99 {
            // The turning page stands up over the top edge, swinging from right to left.
            let x = lerp(12, -12, turn), h = 13 * sin(.pi * turn)
            let page = CGMutablePath(); page.move(to: Kit.pt(0, 9))
            page.addQuadCurve(to: Kit.pt(x, 9 + h), control: Kit.pt(x * 0.15, 9 + h * 1.05))
            page.addQuadCurve(to: Kit.pt(x * 0.92, 9), control: Kit.pt(x * 1.05, 9 + h * 0.5)); page.closeSubpath()
            Kit.paint(ctx, page, .hex("fffdf6"), ink, 1)
        }
        for side in [-1.0, 1.0] {
            let half = CGPath(roundedRect: CGRect(x: side < 0 ? -14 : 0, y: -9.5, width: 14, height: 19), cornerWidth: 2, cornerHeight: 2, transform: nil)
            Kit.paint(ctx, half, .hex("4f8fc0"), ink, 1.4)
        }
        Kit.fill(ctx, CGPath(roundedRect: CGRect(x: -14, y: 8.6, width: 28, height: 1.6), cornerWidth: 0.8, cornerHeight: 0.8, transform: nil), .hex("fffdf6"))
        Kit.paint(ctx, CGPath(roundedRect: CGRect(x: -1.6, y: -9.5, width: 3.2, height: 19), cornerWidth: 1, cornerHeight: 1, transform: nil), .hex("2f6c99"), ink, 1)
        Kit.paint(ctx, Kit.ellipse(7, 0.5, 3.4, 3.4), .hex("f2c14e"), ink, 1)
        for y in [-4.5, -6.5] { let l = CGMutablePath(); l.move(to: Kit.pt(3, y)); l.addLine(to: Kit.pt(11, y)); Kit.stroke(ctx, l, .hex("ffffff", alpha: 0.6), 1) }
        ctx.endTransparencyLayer()
    }

    /// Over-ear headphones, drawn in a head's frame: cups at (±halfWidth, cupY), band
    /// arching up to `top`.
    static func headphones(_ ctx: CGContext, halfWidth w: Double, cupY: Double, top: Double, alpha: Double, scale k: Double = 1) {
        guard alpha > 0.01 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1))); ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        let band = CGMutablePath(); band.move(to: Kit.pt(-w, cupY + 3))
        band.addCurve(to: Kit.pt(w, cupY + 3), control1: Kit.pt(-w, top + (top - cupY) * 0.35), control2: Kit.pt(w, top + (top - cupY) * 0.35))
        ctx.setLineCap(.round)
        Kit.stroke(ctx, band, ink, 5.2 * k); Kit.stroke(ctx, band, .hex("3e4452"), 3.2 * k)
        for side in [-1.0, 1.0] {
            let cup = CGPath(roundedRect: CGRect(x: side * w - 3.6 * k, y: cupY - 6 * k, width: 7.2 * k, height: 12 * k), cornerWidth: 3.2 * k, cornerHeight: 3.2 * k, transform: nil)
            Kit.paint(ctx, cup, .hex("ef7f6a"), ink, 1.4)
            Kit.fill(ctx, CGPath(roundedRect: CGRect(x: side * w - 1.2 * k - (side < 0 ? 0 : 0), y: cupY - 3.5 * k, width: 2.4 * k, height: 7 * k), cornerWidth: 1.2 * k, cornerHeight: 1.2 * k, transform: nil), .hex("ffffff", alpha: 0.35))
        }
        ctx.endTransparencyLayer()
    }
}
