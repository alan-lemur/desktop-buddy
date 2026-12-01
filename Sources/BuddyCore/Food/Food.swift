import CoreGraphics
import Foundation

/// Snacks you can feed a companion.
public enum FoodKind: String, CaseIterable, Sendable {
    case carrot, broccoli, corn, lettuce
    case apple, banana, strawberry, watermelon, grapes
    case acorn, peanut, walnut

    public enum Group: String, CaseIterable, Sendable { case vegetables = "Vegetables", fruits = "Fruits", nuts = "Nuts" }

    public var group: Group {
        switch self {
        case .carrot, .broccoli, .corn, .lettuce: return .vegetables
        case .apple, .banana, .strawberry, .watermelon, .grapes: return .fruits
        case .acorn, .peanut, .walnut: return .nuts
        }
    }

    public var displayName: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    public var index: Int { Self.allCases.firstIndex(of: self)! }
}

extension CharacterID {
    /// Each companion's favourite snacks: they get extra excited about these.
    public var favoriteFoods: Set<FoodKind> {
        switch self {
        case .sprig: return [.strawberry, .watermelon]
        case .alpaca: return [.lettuce, .carrot]
        case .fluffyBalls: return [.grapes, .strawberry]
        case .lemur: return [.banana, .grapes]
        case .snowFox: return [.strawberry, .apple]
        case .dog: return [.peanut, .carrot]
        case .cat: return [.corn]
        case .squirrel: return [.acorn, .walnut, .peanut]
        case .hamster: return [.peanut, .corn, .walnut]
        case .cow: return [.corn, .lettuce]
        case .sheep: return [.lettuce, .apple]
        case .donkey: return [.carrot, .apple]
        case .yak: return [.lettuce, .broccoli]
        case .rabbit: return [.carrot, .lettuce]
        case .bear: return [.strawberry, .grapes, .walnut]
        case .elephant: return [.banana, .peanut, .watermelon]
        case .koala: return [.lettuce]
        case .deer: return [.apple, .acorn]
        case .raccoon: return [.grapes, .corn, .watermelon]
        case .chicken: return [.corn]
        case .duck: return [.corn, .lettuce]
        case .owl: return [.walnut]
        case .fish: return [.peanut]
        }
    }
}

/// The snack being held (only drawn when `Pose.prop == .food`).
public struct HeldFood: Equatable, Sendable {
    public var kind = FoodKind.apple
    /// 0 whole ... 1 finished (each third is a bite).
    public var eaten = 0.0
    /// 0 held at the chest ... 1 at the mouth.
    public var lift = 0.0
    /// Height above the hands while it falls in (pose units).
    public var drop = 0.0
    public init() {}

    /// Number of bites taken so far (0...3).
    public var bites: Int { min(3, Int(floor(eaten * 3 + 1e-6))) }
}

/// Draws the snacks, outlined in the same cartoon style as the characters.
/// Each is about 18 units across, centered on the origin. Bites are cut out
/// of the top with an even-odd clip. The web version mirrors these shapes.
public enum FoodRenderer {
    static let ink = CGColor.hex("4b2d28")
    static let bitePositions: [(Double, Double)] = [(7, 7), (-7, 7.5), (0.5, 10.5)]

    public static func draw(_ f: HeldFood, in ctx: CGContext, at c: CGPoint, scale k: CGFloat, alpha: Double = 1) {
        guard alpha > 0.01, f.bites < 3 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1)))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.translateBy(x: c.x, y: c.y + CGFloat(f.drop)); ctx.scaleBy(x: k, y: k)
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
        if f.bites > 0 {
            let clip = CGMutablePath(); clip.addRect(CGRect(x: -40, y: -40, width: 80, height: 80))
            for (x, y) in bitePositions.prefix(f.bites) { clip.addEllipse(in: CGRect(x: x - 5.5, y: y - 5.5, width: 11, height: 11)) }
            ctx.addPath(clip); ctx.clip(using: .evenOdd)
        }
        switch f.kind {
        case .carrot: carrot(ctx)
        case .broccoli: broccoli(ctx)
        case .corn: corn(ctx)
        case .lettuce: lettuce(ctx)
        case .apple: apple(ctx)
        case .banana: banana(ctx)
        case .strawberry: strawberry(ctx)
        case .watermelon: watermelon(ctx)
        case .grapes: grapes(ctx)
        case .acorn: acorn(ctx)
        case .peanut: peanut(ctx)
        case .walnut: walnut(ctx)
        }
        ctx.endTransparencyLayer()
    }

    private static func line(_ ctx: CGContext, _ pts: [(Double, Double)], _ color: CGColor, _ w: Double) {
        let p = CGMutablePath(); p.move(to: Kit.pt(pts[0].0, pts[0].1)); for q in pts.dropFirst() { p.addLine(to: Kit.pt(q.0, q.1)) }
        Kit.stroke(ctx, p, color, w)
    }

    private static func carrot(_ ctx: CGContext) {
        ctx.saveGState(); ctx.rotate(by: -0.5)
        for a in [-0.5, 0.0, 0.5] {
            let l = CGMutablePath(); l.move(to: Kit.pt(0, 8)); l.addQuadCurve(to: Kit.pt(sin(a) * 7, 16), control: Kit.pt(sin(a) * 2 - 2, 13))
            Kit.softLimb(ctx, l, 2.2, .hex("6cc05a"), ink)
        }
        let body = CGMutablePath(); body.move(to: Kit.pt(-5, 8)); body.addQuadCurve(to: Kit.pt(5, 8), control: Kit.pt(0, 10))
        body.addQuadCurve(to: Kit.pt(0.5, -12), control: Kit.pt(4.5, -4)); body.addQuadCurve(to: Kit.pt(-5, 8), control: Kit.pt(-4.5, -4))
        Kit.paint(ctx, body, .hex("f28a2e"), ink, 1.4)
        for y in [3.0, -2.0, -6.5] { line(ctx, [(-2.5 + y * 0.12, y), (0.5, y - 0.6)], .hex("c9631a"), 1) }
        ctx.restoreGState()
    }

    private static func broccoli(_ ctx: CGContext) {
        let stalk = CGMutablePath(); stalk.move(to: Kit.pt(-3, -10)); stalk.addLine(to: Kit.pt(3, -10)); stalk.addLine(to: Kit.pt(2.5, 0)); stalk.addLine(to: Kit.pt(-2.5, 0)); stalk.closeSubpath()
        Kit.paint(ctx, stalk, .hex("a8d67a"), ink, 1.3)
        for (x, y, r) in [(-5.5, 3.0, 5.0), (5.5, 3.0, 5.0), (0.0, 6.5, 5.8)] { Kit.paint(ctx, Kit.fluff(x, y, r, r, 9, 0.7), .hex("4f9e45"), ink, 1.3) }
        for (x, y) in [(-6.0, 4.0), (5.0, 4.5), (0.5, 7.5), (-2.0, 9.0)] { Kit.fill(ctx, Kit.ellipse(x, y, 1, 1), .hex("7cc26a")) }
    }

    private static func corn(_ ctx: CGContext) {
        ctx.saveGState(); ctx.rotate(by: -0.35)
        let cob = Kit.ellipse(0, 1, 5.5, 11)
        Kit.paint(ctx, cob, .hex("f6cf45"), ink, 1.3)
        ctx.saveGState(); Kit.clip(ctx, cob)
        for r in 0..<8 { for c in -1...1 { Kit.fill(ctx, Kit.ellipse(Double(c) * 3.2, -8 + Double(r) * 2.8, 1.2, 1.1), .hex("e0aa22")) } }
        ctx.restoreGState()
        for side in [-1.0, 1.0] {
            let h = CGMutablePath(); h.move(to: Kit.pt(0, -11)); h.addQuadCurve(to: Kit.pt(side * 8, 4), control: Kit.pt(side * 9, -9))
            h.addQuadCurve(to: Kit.pt(0, -11), control: Kit.pt(side * 3, -4)); Kit.paint(ctx, h, .hex("7cc26a"), ink, 1.2)
        }
        ctx.restoreGState()
    }

    private static func lettuce(_ ctx: CGContext) {
        Kit.paint(ctx, Kit.fluff(0, 0, 10, 9, 12, 1.2), .hex("7cc26a"), ink, 1.4)
        Kit.paint(ctx, Kit.fluff(0, 0.5, 6.5, 6, 10, 1), .hex("b6e08f"), ink, 1.1)
        for a in [-0.8, 0.0, 0.8] { line(ctx, [(0, -2), (sin(a) * 5, 4)], .hex("5a9e48"), 0.9) }
    }

    private static func apple(_ ctx: CGContext) {
        let a = CGMutablePath(); a.move(to: Kit.pt(0, 6.5))
        a.addCurve(to: Kit.pt(0, -9), control1: Kit.pt(13, 12), control2: Kit.pt(11, -11))
        a.addCurve(to: Kit.pt(0, 6.5), control1: Kit.pt(-11, -11), control2: Kit.pt(-13, 12))
        Kit.paint(ctx, a, .hex("e5483e"), ink, 1.4)
        Kit.fill(ctx, Kit.ellipse(-4.5, 1.5, 1.8, 3), .hex("ffffff", alpha: 0.45))
        line(ctx, [(0, 6), (1, 10.5)], ink, 1.6)
        let leaf = CGMutablePath(); leaf.move(to: Kit.pt(1, 9)); leaf.addQuadCurve(to: Kit.pt(7, 11), control: Kit.pt(4, 13)); leaf.addQuadCurve(to: Kit.pt(1, 9), control: Kit.pt(4, 8))
        Kit.paint(ctx, leaf, .hex("6cc05a"), ink, 1.1)
    }

    private static func banana(_ ctx: CGContext) {
        let b = CGMutablePath(); b.move(to: Kit.pt(-10, 6))
        b.addQuadCurve(to: Kit.pt(10, 7), control: Kit.pt(-1, -14)); b.addQuadCurve(to: Kit.pt(-10, 6), control: Kit.pt(0, -5))
        Kit.paint(ctx, b, .hex("f7d74a"), ink, 1.4)
        line(ctx, [(-6, 2), (0, -3.5), (6, 2)], .hex("e0b52a"), 1)
        Kit.paint(ctx, Kit.ellipse(10, 7, 1.4, 1.4), .hex("6b4a2a"), ink, 0.8)
        let stem = CGMutablePath(); stem.move(to: Kit.pt(-10, 6)); stem.addLine(to: Kit.pt(-12, 8.5)); Kit.softLimb(ctx, stem, 1.6, .hex("8a6a3a"), ink)
    }

    private static func strawberry(_ ctx: CGContext) {
        let s = CGMutablePath(); s.move(to: Kit.pt(-8, 5))
        s.addQuadCurve(to: Kit.pt(8, 5), control: Kit.pt(0, 9)); s.addQuadCurve(to: Kit.pt(0, -10), control: Kit.pt(9, -3)); s.addQuadCurve(to: Kit.pt(-8, 5), control: Kit.pt(-9, -3))
        Kit.paint(ctx, s, .hex("ea3f4f"), ink, 1.4)
        for (x, y) in [(-4.0, 2.0), (0.0, 3.0), (4.0, 2.0), (-2.0, -2.0), (2.5, -2.0), (0.0, -6.0), (-4.5, -1.5)] { Kit.fill(ctx, Kit.ellipse(x, y, 0.6, 0.9), .hex("ffe9a0")) }
        for a in [-1.0, -0.35, 0.35, 1.0] {
            let l = CGMutablePath(); l.move(to: Kit.pt(0, 6)); l.addQuadCurve(to: Kit.pt(sin(a) * 7, 6 - cos(a) * 2), control: Kit.pt(sin(a) * 3, 8.5))
            l.addQuadCurve(to: Kit.pt(0, 6), control: Kit.pt(sin(a) * 4, 5)); Kit.paint(ctx, l, .hex("5fb34e"), ink, 1)
        }
        line(ctx, [(0, 7), (0.5, 10)], ink, 1.4)
    }

    private static func watermelon(_ ctx: CGContext) {
        let rind = CGMutablePath(); rind.move(to: Kit.pt(-11, 6)); rind.addLine(to: Kit.pt(11, 6))
        rind.addQuadCurve(to: Kit.pt(0, -10), control: Kit.pt(11, -6)); rind.addQuadCurve(to: Kit.pt(-11, 6), control: Kit.pt(-11, -6)); rind.closeSubpath()
        Kit.paint(ctx, rind, .hex("4f9e45"), ink, 1.4)
        let flesh = CGMutablePath(); flesh.move(to: Kit.pt(-9, 6)); flesh.addLine(to: Kit.pt(9, 6))
        flesh.addQuadCurve(to: Kit.pt(0, -7), control: Kit.pt(9, -4)); flesh.addQuadCurve(to: Kit.pt(-9, 6), control: Kit.pt(-9, -4)); flesh.closeSubpath()
        Kit.fill(ctx, flesh, .hex("f2595e"))
        Kit.stroke(ctx, rind, ink, 1.4)
        for (x, y) in [(-4.0, 2.5), (0.0, 0.0), (4.0, 2.5), (-1.5, 4.0), (2.0, -3.0)] { Kit.fill(ctx, Kit.ellipse(x, y, 0.8, 1.2), .hex("2b1b1a")) }
    }

    private static func grapes(_ ctx: CGContext) {
        for (x, y) in [(-5.0, 5.0), (0.0, 5.5), (5.0, 5.0), (-2.5, 1.0), (2.5, 1.0), (-5.0, -3.0), (0.0, -3.0), (5.0, -3.0), (-2.5, -7.0), (2.5, -7.0), (0.0, -10.5)] {
            Kit.paint(ctx, Kit.ellipse(x, y, 3.2, 3.2), .hex("8e5bb8"), ink, 1.1)
            Kit.fill(ctx, Kit.ellipse(x - 1, y + 1, 0.8, 0.8), .hex("ffffff", alpha: 0.5))
        }
        let stem = CGMutablePath(); stem.move(to: Kit.pt(0, 8)); stem.addQuadCurve(to: Kit.pt(2, 12), control: Kit.pt(0, 11)); Kit.softLimb(ctx, stem, 1.4, .hex("6b4a2a"), ink)
        let leaf = CGMutablePath(); leaf.move(to: Kit.pt(1, 10)); leaf.addQuadCurve(to: Kit.pt(8, 11), control: Kit.pt(5, 14)); leaf.addQuadCurve(to: Kit.pt(1, 10), control: Kit.pt(5, 8))
        Kit.paint(ctx, leaf, .hex("6cc05a"), ink, 1)
    }

    private static func acorn(_ ctx: CGContext) {
        let nut = CGMutablePath(); nut.move(to: Kit.pt(-7, 3)); nut.addQuadCurve(to: Kit.pt(0, -10), control: Kit.pt(-7, -7)); nut.addQuadCurve(to: Kit.pt(7, 3), control: Kit.pt(7, -7)); nut.closeSubpath()
        Kit.paint(ctx, nut, .hex("c98a4b"), ink, 1.4)
        Kit.fill(ctx, Kit.ellipse(-3, -3, 1.4, 3), .hex("ffffff", alpha: 0.3))
        let cap = Kit.ellipse(0, 4.5, 8.5, 4.5)
        Kit.paint(ctx, cap, .hex("8a5a33"), ink, 1.4)
        ctx.saveGState(); Kit.clip(ctx, cap)
        for i in -3...3 { line(ctx, [(Double(i) * 3 - 3, 0), (Double(i) * 3 + 3, 9)], .hex("6b4226"), 0.8); line(ctx, [(Double(i) * 3 + 3, 0), (Double(i) * 3 - 3, 9)], .hex("6b4226"), 0.8) }
        ctx.restoreGState()
        line(ctx, [(0, 9), (1, 12)], ink, 1.8)
    }

    private static func peanut(_ ctx: CGContext) {
        ctx.saveGState(); ctx.rotate(by: 0.5)
        let p = CGMutablePath(); p.move(to: Kit.pt(0, 11))
        p.addCurve(to: Kit.pt(3.5, 0), control1: Kit.pt(7, 11), control2: Kit.pt(6.5, 3))
        p.addCurve(to: Kit.pt(0, -11), control1: Kit.pt(6.5, -3), control2: Kit.pt(7, -11))
        p.addCurve(to: Kit.pt(-3.5, 0), control1: Kit.pt(-7, -11), control2: Kit.pt(-6.5, -3))
        p.addCurve(to: Kit.pt(0, 11), control1: Kit.pt(-6.5, 3), control2: Kit.pt(-7, 11))
        Kit.paint(ctx, p, .hex("e2b778"), ink, 1.4)
        for (x, y) in [(-2.0, 6.0), (2.0, 7.5), (0.0, 4.0), (-2.0, -5.0), (2.0, -6.5), (0.0, -8.5)] { Kit.fill(ctx, Kit.ellipse(x, y, 0.7, 0.7), .hex("b98a4f")) }
        ctx.restoreGState()
    }

    private static func walnut(_ ctx: CGContext) {
        let w = Kit.fluff(0, 0, 9.5, 8.5, 10, 0.6)
        Kit.paint(ctx, w, .hex("c9a06a"), ink, 1.4)
        let seam = CGMutablePath(); seam.move(to: Kit.pt(0, 9)); seam.addCurve(to: Kit.pt(0, -9), control1: Kit.pt(-2.5, 3), control2: Kit.pt(2.5, -3))
        Kit.stroke(ctx, seam, ink, 1.1)
        for (x, y) in [(-5.0, 2.0), (-4.0, -3.5), (4.5, 3.0), (5.0, -2.5)] {
            let s = CGMutablePath(); s.move(to: Kit.pt(x - 1.5, y)); s.addQuadCurve(to: Kit.pt(x + 1.5, y), control: Kit.pt(x, y + 1.6)); Kit.stroke(ctx, s, .hex("9c7444"), 0.9)
        }
    }
}
