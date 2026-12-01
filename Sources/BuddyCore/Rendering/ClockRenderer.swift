import CoreGraphics
import Foundation

/// Draws the clock a character holds while a timer runs. Drawn centered on the
/// origin, about 34 × 30 pose units, in the same outlined cartoon style as the characters.
/// The web version mirrors this file shape-for-shape.
public enum ClockRenderer {
    static let ink = CGColor.hex("4b2d28")

    public static func draw(_ face: ClockFace, in ctx: CGContext, at c: CGPoint, scale k: CGFloat, alpha: Double = 1) {
        guard alpha > 0.01 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1)))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.translateBy(x: c.x, y: c.y); ctx.scaleBy(x: k, y: k)
        if face.ringing { ctx.rotate(by: CGFloat(-face.shake * 0.12)) }
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
        switch face.style {
        case .alarm: alarm(face, ctx)
        case .digital: digital(face, ctx)
        case .tomato: tomato(face, ctx)
        case .hourglass: hourglass(face, ctx)
        }
        if face.ringing { ringLines(face, ctx) }
        ctx.endTransparencyLayer()
    }

    // MARK: Styles

    private static func alarm(_ f: ClockFace, _ ctx: CGContext) {
        let s = f.ringing ? f.shake : 0
        // Feet
        for x in [-1.0, 1.0] {
            let leg = CGMutablePath(); leg.move(to: Kit.pt(x * 7, -10)); leg.addLine(to: Kit.pt(x * 10.5, -15))
            Kit.stroke(ctx, leg, ink, 3.6); Kit.stroke(ctx, leg, .hex("e7a33e"), 1.6)
        }
        // Bells and hammer
        for x in [-1.0, 1.0] {
            ctx.saveGState(); ctx.translateBy(x: x * 9, y: 11); ctx.rotate(by: CGFloat(-x * 0.6 + s * 0.3))
            let bell = CGMutablePath()
            bell.move(to: Kit.pt(-6, 0)); bell.addCurve(to: Kit.pt(6, 0), control1: Kit.pt(-6, 8.5), control2: Kit.pt(6, 8.5)); bell.closeSubpath()
            Kit.paint(ctx, bell, .hex("f2c14e"), ink, 1.4)
            Kit.fill(ctx, Kit.ellipse(-2, 4, 1.5, 1.2), .hex("fff1c4"))
            ctx.restoreGState()
        }
        let stem = CGMutablePath(); stem.move(to: Kit.pt(0, 12)); stem.addLine(to: Kit.pt(s * 3, 16.5))
        Kit.stroke(ctx, stem, ink, 1.4)
        Kit.paint(ctx, Kit.ellipse(s * 3, 17, 1.8, 1.8), .hex("f2c14e"), ink, 1.1)
        // Body and face
        Kit.paint(ctx, Kit.ellipse(0, 0, 13, 13), .hex("ef7f6a"), ink, 1.6)
        Kit.paint(ctx, Kit.ellipse(0, 0, 10.2, 10.2), .hex("fff8ec"), ink, 1.0)
        let frac = f.countdown ? 1 - f.progress : f.progress
        if frac > 0.002 {
            let wedge = CGMutablePath(); wedge.move(to: .zero)
            wedge.addArc(center: .zero, radius: 7.8, startAngle: .pi / 2, endAngle: CGFloat(.pi / 2 - frac * 2 * .pi), clockwise: true)
            wedge.closeSubpath()
            Kit.fill(ctx, wedge, f.countdown ? .hex("ff9c8c", alpha: 0.75) : .hex("8fd6b5", alpha: 0.75))
        }
        for i in 0..<12 {
            let a = Double(i) / 12 * 2 * .pi, r0 = i % 3 == 0 ? 7.6 : 8.4
            let t = CGMutablePath(); t.move(to: Kit.pt(sin(a) * r0, cos(a) * r0)); t.addLine(to: Kit.pt(sin(a) * 9.3, cos(a) * 9.3))
            Kit.stroke(ctx, t, ink, i % 3 == 0 ? 1.1 : 0.7)
        }
        let a = frac * 2 * .pi
        let hand = CGMutablePath(); hand.move(to: .zero); hand.addLine(to: Kit.pt(sin(a) * 7.2, cos(a) * 7.2))
        Kit.stroke(ctx, hand, ink, 1.5)
        Kit.fill(ctx, Kit.ellipse(0, 0, 1.4, 1.4), ink)
        if f.blinkOff { pauseBadge(ctx, 0, -4.5) }
    }

    private static func digital(_ f: ClockFace, _ ctx: CGContext) {
        let flash = f.ringing && f.shake > 0
        for x in [-1.0, 1.0] { Kit.paint(ctx, rounded(x * 11 - 2.5, -14, 5, 3.5, 1.5), .hex("5fa596"), ink, 1.2) }
        for x in [-1.0, 1.0] { Kit.paint(ctx, rounded(x * 8 - 3, 10, 6, 3.4, 1.2), .hex("f2c14e"), ink, 1.1) }
        Kit.paint(ctx, rounded(-17.5, -12, 35, 23, 5.5), .hex("8ad1c2"), ink, 1.6)
        Kit.fill(ctx, rounded(-15.5, -10, 31, 4, 2), .hex("6fbcab"))
        Kit.paint(ctx, rounded(-14.5, -7.5, 29, 16, 3), flash ? .hex("47695f") : .hex("2f3b3a"), ink, 1.1)
        let glow: CGColor = f.blinkOff ? .hex("9ff5c8", alpha: 0.18) : .hex("9ff5c8")
        sevenSeg(f.text, ctx, center: CGPoint(x: 0, y: 0.5), maxWidth: 25, height: 10, color: glow)
    }

    private static func tomato(_ f: ClockFace, _ ctx: CGContext) {
        let body = Kit.ellipse(0, -1, 15.5, 13.5)
        Kit.paint(ctx, body, .hex("ee5b4b"), ink, 1.6)
        ctx.saveGState(); Kit.clip(ctx, body)
        Kit.fill(ctx, Kit.ellipse(4, -9, 15, 8), .hex("d4473a"))
        // The turning dial: a band whose ticks scroll like a rotating cylinder.
        let band = CGRect(x: -17, y: -4.2, width: 34, height: 7.4)
        ctx.setFillColor(.hex("fff3dd")); ctx.fill(band)
        ctx.setStrokeColor(ink); ctx.setLineWidth(0.9)
        ctx.stroke(band)
        let turn = (f.countdown ? 1 - f.progress : f.progress) * 2 * .pi
        for i in 0..<24 {
            let th = Double(i) / 24 * 2 * .pi - turn
            guard cos(th) > 0.05 else { continue }
            let x = 15.5 * sin(th), major = i % 4 == 0
            let t = CGMutablePath(); t.move(to: Kit.pt(x, 3.2)); t.addLine(to: Kit.pt(x, major ? -1.4 : 0.8))
            Kit.stroke(ctx, t, CGColor.hex("4b2d28", alpha: 0.35 + 0.65 * cos(th)), major ? 1.1 : 0.7)
        }
        ctx.restoreGState()
        Kit.stroke(ctx, body, ink, 1.6)
        Kit.fill(ctx, Kit.ellipse(-8, 5, 3.2, 2), .hex("ffffff", alpha: 0.4))
        // Pointer
        let ptr = CGMutablePath(); ptr.move(to: Kit.pt(-2, 5.4)); ptr.addLine(to: Kit.pt(2, 5.4)); ptr.addLine(to: Kit.pt(0, 2.2)); ptr.closeSubpath()
        Kit.paint(ctx, ptr, ink, ink, 0.6)
        // Leaves and stem
        let leaves = CGMutablePath()
        for i in 0..<5 {
            let a = Double(i) / 5 * 2 * .pi + 0.3, b = a + .pi / 5
            let p1 = Kit.pt(sin(a) * 7, 11.5 + cos(a) * 3), p2 = Kit.pt(sin(b) * 2.4, 11.8 + cos(b) * 1.2)
            if i == 0 { leaves.move(to: p1) } else { leaves.addLine(to: p1) }
            leaves.addLine(to: p2)
        }
        leaves.closeSubpath()
        Kit.paint(ctx, leaves, .hex("75c35e"), ink, 1.1)
        let stem = CGMutablePath(); stem.move(to: Kit.pt(0, 12)); stem.addQuadCurve(to: Kit.pt(2, 16.5), control: Kit.pt(-0.5, 15))
        Kit.stroke(ctx, stem, ink, 2.6); Kit.stroke(ctx, stem, .hex("45883b"), 1.2)
        if f.blinkOff { pauseBadge(ctx, 0, -8.5) }
    }

    private static func hourglass(_ f: ClockFace, _ ctx: CGContext) {
        let p = clamp(f.progress, 0, 1)
        for x in [-1.0, 1.0] {
            let post = CGMutablePath(); post.move(to: Kit.pt(x * 11, -12)); post.addLine(to: Kit.pt(x * 11, 12))
            Kit.stroke(ctx, post, ink, 3.2); Kit.stroke(ctx, post, .hex("b07a48"), 1.5)
        }
        let glass = CGMutablePath()
        glass.move(to: Kit.pt(-8.5, 12)); glass.addLine(to: Kit.pt(8.5, 12))
        glass.addCurve(to: Kit.pt(1.3, 0), control1: Kit.pt(9.5, 5), control2: Kit.pt(2, 2.5))
        glass.addCurve(to: Kit.pt(8.5, -12), control1: Kit.pt(2, -2.5), control2: Kit.pt(9.5, -5))
        glass.addLine(to: Kit.pt(-8.5, -12))
        glass.addCurve(to: Kit.pt(-1.3, 0), control1: Kit.pt(-9.5, -5), control2: Kit.pt(-2, -2.5))
        glass.addCurve(to: Kit.pt(-8.5, 12), control1: Kit.pt(-2, 2.5), control2: Kit.pt(-9.5, 5))
        glass.closeSubpath()
        Kit.fill(ctx, glass, .hex("e8f6ff", alpha: 0.85))
        ctx.saveGState(); Kit.clip(ctx, glass)
        let sand = CGColor.hex("f2c879")
        let top = 10.5 * (1 - p)
        if top > 0.05 { ctx.setFillColor(sand); ctx.fill(CGRect(x: -10, y: 0.6, width: 20, height: top)) }
        let pile = 10.5 * p
        if pile > 0.05 {
            let mound = CGMutablePath(); mound.move(to: Kit.pt(-10, -12.5)); mound.addLine(to: Kit.pt(-10, -12 + pile * 0.6))
            mound.addQuadCurve(to: Kit.pt(10, -12 + pile * 0.6), control: Kit.pt(0, -12 + pile * 1.4)); mound.addLine(to: Kit.pt(10, -12.5))
            mound.closeSubpath(); Kit.fill(ctx, mound, sand)
        }
        if p > 0.001 && p < 0.999 && !f.blinkOff {
            let stream = CGMutablePath(); stream.move(to: Kit.pt(0, 0.8)); stream.addLine(to: Kit.pt(0, -12 + pile))
            Kit.stroke(ctx, stream, sand, 0.9)
        }
        ctx.restoreGState()
        Kit.stroke(ctx, glass, ink, 1.2)
        Kit.fill(ctx, Kit.ellipse(-5, 7, 0.9, 2.2), .hex("ffffff", alpha: 0.8))
        for y in [-1.0, 1.0] { Kit.paint(ctx, rounded(-13.5, y * 13.2 - 2, 27, 4, 2), .hex("c98f5b"), ink, 1.3) }
        if f.blinkOff { pauseBadge(ctx, 0, 4.5) }
    }

    // MARK: Pieces

    private static func rounded(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> CGPath {
        CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
    }

    private static func pauseBadge(_ ctx: CGContext, _ x: Double, _ y: Double) {
        Kit.paint(ctx, Kit.ellipse(x, y, 3.6, 3.6), .hex("ffffff"), ink, 0.9)
        for dx in [-1.0, 1.0] { Kit.fill(ctx, rounded(x + dx * 1.1 - 0.55, y - 1.7, 1.1, 3.4, 0.4), ink) }
    }

    private static func ringLines(_ f: ClockFace, _ ctx: CGContext) {
        let a = abs(f.shake)
        for x in [-1.0, 1.0] {
            for (j, r) in [5.0, 9.0].enumerated() {
                let arc = CGMutablePath()
                arc.addArc(center: Kit.pt(x * 16, 10), radius: r, startAngle: x > 0 ? -0.5 : .pi - 0.5, endAngle: x > 0 ? 0.5 : .pi + 0.5, clockwise: false)
                Kit.stroke(ctx, arc, CGColor.hex("4b2d28", alpha: 0.25 + 0.6 * a * (j == 0 ? 1 : 0.7)), 1.3)
            }
        }
    }

    /// Seven-segment digits (and colons), drawn as paths so they look the same everywhere.
    static func sevenSeg(_ text: String, _ ctx: CGContext, center: CGPoint, maxWidth: Double, height: Double, color: CGColor) {
        let segs: [Character: String] = ["0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd",
                                         "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g"]
        let dw = 0.55, colon = 0.3, gap = 0.18    // in units of the digit height
        let units = text.reduce(0.0) { $0 + ($1 == ":" ? colon : dw) + gap } - gap
        let h = min(height, maxWidth / max(units, 0.1)), th = h * 0.15
        var x = Double(center.x) - units * h / 2, y0 = Double(center.y) - h / 2
        ctx.setFillColor(color)
        for ch in text {
            if ch == ":" {
                for yy in [0.3, 0.7] { ctx.fill(CGRect(x: x + (colon * h - th) / 2, y: y0 + yy * h - th / 2, width: th, height: th)) }
                x += (colon + gap) * h; continue
            }
            let w = dw * h, on = segs[ch] ?? ""
            func bar(_ x0: Double, _ yy: Double, _ len: Double, horizontal: Bool) {
                let r = horizontal ? CGRect(x: x0 + th * 0.6, y: yy - th / 2, width: len - th * 1.2, height: th)
                                   : CGRect(x: x0 - th / 2, y: yy + th * 0.6, width: th, height: len - th * 1.2)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: th / 2, cornerHeight: th / 2, transform: nil)); ctx.fillPath()
            }
            let L = x + th / 2, R = x + w - th / 2, B = y0 + th / 2, M = y0 + h / 2, T = y0 + h - th / 2
            if on.contains("a") { bar(L, T, R - L, horizontal: true) }
            if on.contains("g") { bar(L, M, R - L, horizontal: true) }
            if on.contains("d") { bar(L, B, R - L, horizontal: true) }
            if on.contains("f") { bar(L, M, T - M, horizontal: false) }
            if on.contains("b") { bar(R, M, T - M, horizontal: false) }
            if on.contains("e") { bar(L, B, M - B, horizontal: false) }
            if on.contains("c") { bar(R, B, M - B, horizontal: false) }
            x += (dw + gap) * h
        }
    }
}
