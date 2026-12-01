import CoreGraphics
import Foundation

// Shared drawing and physics building blocks for the character rigs.
// Coordinates are pose units, y up, origin at the ground under the character.

extension CGColor {
    static func hex(_ s: String, alpha: CGFloat = 1) -> CGColor {
        var v: UInt64 = 0
        Scanner(string: s.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: alpha)
    }
}

/// Facial parameters, so group members can have faces without a full Pose.
struct Face {
    var eyeOpen = 1.0, eyeHappy = 0.0, eyeWide = 0.0, pupilX = 0.0, pupilY = 0.0
    var mouthOpen = 0.0, mouthSmile = 0.35, blush = 0.0
    init() {}
    init(_ p: Pose) {
        eyeOpen = p.eyeOpen; eyeHappy = p.eyeHappy; eyeWide = p.eyeWide; pupilX = p.pupilX; pupilY = p.pupilY
        mouthOpen = p.mouthOpen; mouthSmile = p.mouthSmile; blush = p.blush
    }
}

enum Kit {
    static let leaf = CGColor.hex("75c35e"), leafDark = CGColor.hex("45883b")
    static let shared = SprigRenderer()

    static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    static func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> CGPath {
        CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: 2 * max(rx, 0.01), height: 2 * max(ry, 0.01)), transform: nil)
    }

    static func fill(_ ctx: CGContext, _ path: CGPath, _ color: CGColor) {
        ctx.addPath(path); ctx.setFillColor(color); ctx.fillPath()
    }

    static func stroke(_ ctx: CGContext, _ path: CGPath, _ color: CGColor, _ w: Double) {
        ctx.addPath(path); ctx.setStrokeColor(color); ctx.setLineWidth(w); ctx.strokePath()
    }

    static func paint(_ ctx: CGContext, _ path: CGPath, _ fillColor: CGColor, _ ink: CGColor, _ lw: Double = 1.6) {
        fill(ctx, path, fillColor); stroke(ctx, path, ink, lw)
    }

    static func clip(_ ctx: CGContext, _ path: CGPath) { ctx.addPath(path); ctx.clip() }

    /// Ellipse with a scalloped, fluffy edge. `jig` makes the scallops jiggle with `phase`.
    static func fluff(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ n: Int, _ amp: Double,
                      _ phase: Double = 0, _ jig: Double = 0) -> CGPath {
        let p = CGMutablePath()
        func at(_ a: Double) -> (Double, Double) { (cx + cos(a) * rx, cy + sin(a) * ry) }
        let s = at(0); p.move(to: pt(s.0, s.1))
        for i in 0..<n {
            let a1 = Double(i + 1) / Double(n) * 2 * .pi, am = (Double(i) + 0.5) / Double(n) * 2 * .pi
            let e = at(a1), m = at(am), k = amp * (1 + jig * sin(phase + Double(i) * 2.3))
            p.addQuadCurve(to: pt(e.0, e.1), control: pt(m.0 + cos(am) * k * 2, m.1 + sin(am) * k * 2))
        }
        p.closeSubpath(); return p
    }

    static func shadow(_ ctx: CGContext, _ pose: Pose, _ w: Double) {
        let air = min(max(pose.rootY, 0) / 30, 0.5), sw = w * (1 - air) * (1 + 0.15 * pose.sit)
        fill(ctx, ellipse(pose.rootX, 1.5, sw / 2, 2.5), CGColor(gray: 0, alpha: 0.12 * (1 - air)))
    }

    /// Pushes the root transform (position + spin). Returns true when facing away. Caller restores.
    static func rootFrame(_ ctx: CGContext, _ pose: Pose) -> Bool {
        ctx.saveGState(); ctx.translateBy(x: pose.rootX, y: pose.rootY)
        let c = cos(2 * .pi * pose.spin); ctx.scaleBy(x: max(abs(c), 0.12), y: 1); return c < 0
    }

    /// Pushes the upper-body transform (sit drop, lean, squash/stretch × k). Caller restores.
    static func bodyFrame(_ ctx: CGContext, _ pose: Pose, _ k: Double = 1) {
        ctx.saveGState(); ctx.translateBy(x: 0, y: -9 * pose.sit)
        ctx.translateBy(x: 0, y: 12); ctx.rotate(by: -pose.lean); ctx.translateBy(x: 0, y: -12)
        ctx.translateBy(x: 0, y: 10); ctx.scaleBy(x: 1 - pose.stretch * 0.5 * k, y: 1 + pose.stretch * k); ctx.translateBy(x: 0, y: -10)
    }

    /// Big glossy "dot" eyes in the style of the reference sheet.
    static func dotEye(_ ctx: CGContext, _ x: Double, _ y: Double, _ f: Face, _ w0: Double, _ h0: Double,
                       skin: CGColor, ink: CGColor, iris: CGColor? = nil) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.translateBy(x: x, y: y)
        let wide = clamp(f.eyeWide, 0, 1), open = clamp(f.eyeOpen, 0, 1), w = w0 * (1 + 0.22 * wide), h = h0 * (1 + 0.22 * wide)
        ctx.setStrokeColor(ink); ctx.setLineWidth(1.6); ctx.setLineCap(.round)
        if f.eyeHappy > 0.5 {
            ctx.move(to: pt(-w * 0.6, -h * 0.1)); ctx.addQuadCurve(to: pt(w * 0.6, -h * 0.1), control: pt(0, h * 0.55)); ctx.strokePath(); return
        }
        if open < 0.15 {
            ctx.move(to: pt(-w * 0.6, 0)); ctx.addQuadCurve(to: pt(w * 0.6, 0), control: pt(0, -h * 0.45)); ctx.strokePath(); return
        }
        let px = f.pupilX * w * 0.22, py = f.pupilY * h * 0.18, eye = ellipse(px, py, w / 2, h / 2)
        clip(ctx, eye)
        if let iris {
            fill(ctx, eye, iris); fill(ctx, ellipse(px, py, w * 0.3, h * 0.3), .hex("1d1718"))
        } else { fill(ctx, eye, .hex("231b1a")) }
        fill(ctx, ellipse(px + w * 0.16, py + h * 0.2, w * 0.17, w * 0.17), .hex("ffffff"))
        fill(ctx, ellipse(px - w * 0.14, py - h * 0.2, w * 0.08, w * 0.08), .hex("ffffff"))
        if open < 0.999 {
            let lid = h * (1 - open) + 0.5
            ctx.setFillColor(skin); ctx.fill(CGRect(x: px - w, y: py + h / 2 - lid, width: 2 * w, height: lid + 1))
        }
    }

    /// "ω" mouth that opens into a small oval.
    static func wMouth(_ ctx: CGContext, _ x: Double, _ y: Double, _ f: Face, _ ink: CGColor, _ size: Double = 1) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.translateBy(x: x, y: y); ctx.scaleBy(x: size, y: size)
        let o = clamp(f.mouthOpen, 0, 1), s = clamp(f.mouthSmile, -1, 1)
        if o > 0.08 {
            let m = ellipse(0, -1.5 - o * 2.4, 2.4 + o * 1.5, 1.2 + o * 3.4)
            fill(ctx, m, .hex("7a2e2e"))
            ctx.saveGState(); clip(ctx, m); fill(ctx, ellipse(0, -3 - o * 4.2, 2.4, 1.6), .hex("ee7d82")); ctx.restoreGState()
            stroke(ctx, m, ink, 1.3)
        } else {
            let d = 1.2 + 1.4 * max(0, s), p = CGMutablePath()
            p.move(to: pt(-3.2, 0)); p.addQuadCurve(to: pt(0, 0), control: pt(-1.6, -d)); p.addQuadCurve(to: pt(3.2, 0), control: pt(1.6, -d))
            ctx.setLineCap(.round); stroke(ctx, p, ink, 1.3)
        }
    }

    static func blushes(_ ctx: CGContext, _ dx: Double, _ y: Double, _ blush: Double, _ rx: Double = 3.4) {
        let c = CGColor(srgbRed: 0.95, green: 0.5, blue: 0.5, alpha: 0.3 + 0.45 * clamp(blush, 0, 1))
        for s in [-1.0, 1.0] { fill(ctx, ellipse(s * dx, y, rx, rx * 0.55), c) }
    }

    static func miniSprout(_ ctx: CGContext, _ x: Double, _ y: Double, _ bend: Double, _ k: Double = 1) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.translateBy(x: x, y: y); ctx.rotate(by: -bend); ctx.scaleBy(x: k, y: k)
        let stem = CGMutablePath(); stem.move(to: pt(0, -1)); stem.addQuadCurve(to: pt(0.8, 11), control: pt(-2.5, 6))
        ctx.setLineCap(.round); stroke(ctx, stem, leafDark, 2.2)
        for (rot, len) in [(0.95, 9.0), (-0.75, 7.8)] {
            ctx.saveGState(); ctx.translateBy(x: 0.8, y: 11); ctx.rotate(by: rot)
            let l = CGMutablePath(); l.move(to: .zero)
            l.addQuadCurve(to: pt(0, len), control: pt(-len * 0.45, len * 0.5)); l.addQuadCurve(to: .zero, control: pt(len * 0.45, len * 0.5))
            paint(ctx, l, leaf, leafDark, 1.1); ctx.restoreGState()
        }
    }

    static func limb(_ x0: Double, _ y0: Double, _ cx: Double, _ cy: Double, _ x1: Double, _ y1: Double) -> CGPath {
        let p = CGMutablePath(); p.move(to: pt(x0, y0)); p.addQuadCurve(to: pt(x1, y1), control: pt(cx, cy)); return p
    }

    static func softLimb(_ ctx: CGContext, _ path: CGPath, _ w: Double, _ fillColor: CGColor, _ ink: CGColor) {
        ctx.setLineCap(.round); stroke(ctx, path, ink, w + 3); stroke(ctx, path, fillColor, w)
    }

    struct ArmGeo { var sx, sy, hx, hy, cx, cy: Double }
    static func arm(_ s: Double, _ a: Double, _ bend: Double, _ sx: Double, _ sy: Double, _ len: Double) -> ArmGeo {
        let dx = s * sin(a), dy = -cos(a), reach = len * (1 - 0.15 * min(abs(bend), 1))
        let hx = sx + dx * reach, hy = sy + dy * reach
        return ArmGeo(sx: sx, sy: sy, hx: hx, hy: hy, cx: (sx + hx) / 2 + (-dy * s) * bend * 8, cy: (sy + hy) / 2 + (dx * s) * bend * 8)
    }

    struct LegGeo { var hx, hy, fx, fy: Double }
    static func leg(_ s: Double, _ p: Pose, hip: (Double, Double), sitHip: (Double, Double), spread: Double) -> LegGeo {
        let a = s < 0 ? p.legLAngle : p.legRAngle, lift = s < 0 ? p.legLLift : p.legRLift, k = p.sit
        return LegGeo(hx: lerp(s * hip.0, s * sitHip.0, k), hy: lerp(hip.1, sitHip.1, k),
                      fx: lerp(s * (hip.0 + sin(a) * 11), s * (spread + a * 6), k),
                      fy: lerp(3 + lift, 3 + max(-2, a * 8) + lift, k))
    }

    static func armsInFront(_ p: Pose) -> (Bool, Bool) {
        (p.armLAngle < -0.15 || p.armLAngle > 2, p.armRAngle < -0.15 || p.armRAngle > 2)
    }

    static func smoothSpine(_ pts: [Vec2]) -> CGPath {
        let p = CGMutablePath(); p.move(to: pt(pts[0].x, pts[0].y))
        for i in 1..<(pts.count - 1) {
            let m = (pts[i] + pts[i + 1]) * 0.5
            p.addQuadCurve(to: pt(m.x, m.y), control: pt(pts[i].x, pts[i].y))
        }
        p.addLine(to: pt(pts[pts.count - 1].x, pts[pts.count - 1].y)); return p
    }

    /// Outline of a thick, fluffy tail around a spine with a width profile.
    static func tailShape(_ pts: [Vec2], _ widths: [Double], fuzz: Double, phase: Double) -> CGPath {
        var left: [Vec2] = [], right: [Vec2] = []
        for i in pts.indices {
            let a = pts[max(i - 1, 0)], b = pts[min(i + 1, pts.count - 1)]
            let t = (b - a).normalized, w = widths[min(i, widths.count - 1)] * (1 + fuzz * sin(phase + Double(i) * 1.9))
            left.append(Vec2(pts[i].x - t.y * w, pts[i].y + t.x * w)); right.append(Vec2(pts[i].x + t.y * w, pts[i].y - t.x * w))
        }
        let ring = left + right.reversed(), p = CGMutablePath()
        let m0 = (ring[0] + ring[1]) * 0.5; p.move(to: pt(m0.x, m0.y))
        for i in 1...ring.count {
            let c = ring[i % ring.count], n = (c + ring[(i + 1) % ring.count]) * 0.5
            p.addQuadCurve(to: pt(n.x, n.y), control: pt(c.x, c.y))
        }
        p.closeSubpath(); return p
    }

    static func bucket(_ ctx: CGContext, alpha: Double, dx: Double, dy: Double, k: Double) {
        ctx.saveGState(); ctx.translateBy(x: dx, y: dy); ctx.scaleBy(x: k, y: k)
        shared.drawBucket(alpha: alpha, ctx); ctx.restoreGState()
    }

    /// Draws whatever the pose is holding: the popcorn bucket or the timer clock.
    /// `mouth` is the height of the mouth in the body frame: snacks travel there to be bitten.
    static func held(_ ctx: CGContext, _ p: Pose, bucket b: (Double, Double, Double), clock c: (Double, Double, Double), mouth: Double) {
        guard p.propAmount > 0.01 else { return }
        switch p.prop {
        case .popcorn: bucket(ctx, alpha: p.propAmount, dx: b.0, dy: b.1, k: b.2)
        case .clock: ClockRenderer.draw(p.clock, in: ctx, at: pt(c.0, c.1), scale: c.2, alpha: p.propAmount)
        case .book: Props.book(ctx, at: pt(c.0, c.1 + 2), scale: c.2 * 0.95, turn: p.propPhase, alpha: p.propAmount)
        case .food, .laptop, .none: break    // drawn after the front arms (see `heldFood`)
        }
    }

    /// Snacks go in front of the paws, so they read as held up to the mouth.
    /// The laptop goes in front too: paws disappear behind the lid onto the keyboard.
    static func heldFood(_ ctx: CGContext, _ p: Pose, at y: Double, mouth: Double) {
        guard p.propAmount > 0.01 else { return }
        if p.prop == .laptop { Props.laptop(ctx, at: pt(0, 21), scale: 1.05, alpha: p.propAmount) }
        guard p.prop == .food else { return }
        FoodRenderer.draw(p.food, in: ctx, at: pt(0, lerp(y - 2, mouth - 5, p.food.lift)), scale: 1.1, alpha: p.propAmount)
    }

    static func particles(_ ctx: CGContext, _ list: [Particle]) { for p in list { shared.drawParticle(p, ctx) } }

    /// Applies the common transform: origin at the ground point, `scale` points per unit.
    static func begin(_ ctx: CGContext, _ origin: CGPoint, _ scale: CGFloat) {
        ctx.translateBy(x: origin.x, y: origin.y); ctx.scaleBy(x: scale, y: scale)
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
    }
}

// MARK: - Physics

/// Measures a point's acceleration between frames (drives inertia-based secondary motion).
struct Accel {
    private var px: Double?, py = 0.0, vx = 0.0, vy = 0.0
    private(set) var ax = 0.0, ay = 0.0
    mutating func feed(_ x: Double, _ y: Double, _ dt: Double) {
        guard let lx = px, dt > 0 else { px = x; py = y; return }
        let nvx = (x - lx) / dt, nvy = (y - py) / dt
        ax = clamp((nvx - vx) / dt, -900, 900); ay = clamp((nvy - vy) / dt, -900, 900)
        vx = nvx; vy = nvy; px = x; py = y
    }
}

/// Damped scalar spring.
struct Spring {
    var k: Double, c: Double, x = 0.0, v = 0.0
    init(_ k: Double, _ c: Double) { self.k = k; self.c = c }
    @discardableResult mutating func step(_ target: Double, force: Double, dt: Double) -> Double {
        var t = 0.0
        while t < dt - 1e-9 {
            let s = min(1.0 / 60, dt - t)
            v += (k * (target - x) - c * v + force) * s; x += v * s; t += s
        }
        return x
    }
}

/// Angular spring chain (a tail): each segment springs toward a rest angle and is
/// pushed by the body's acceleration, giving sway, lag, overshoot and follow-through.
struct Chain {
    let n: Int, len: Double, k: Double, c: Double
    private(set) var a: [Double], w: [Double]
    private var rest: [Double], goal: [Double], ready = false
    init(_ n: Int, _ len: Double, k: Double = 120, c: Double = 8) {
        self.n = n; self.len = len; self.k = k; self.c = c
        a = Array(repeating: 0, count: n); w = a; rest = a; goal = a
    }
    mutating func setGoal(_ root: Double, _ curl: Double) { for i in 0..<n { goal[i] = i == 0 ? root : curl } }
    mutating func setGoals(_ arr: [Double]) { for i in 0..<n { goal[i] = arr[min(i, arr.count - 1)] } }
    var speed: Double { w.reduce(0) { max($0, abs($1)) } * len }
    mutating func step(_ dt: Double, ax: Double, ay: Double, ease: Double = 4, gx: Double = 0.004, gy: Double = 0.0012) {
        for i in 0..<n { rest[i] = ready ? approach(rest[i], goal[i], rate: ease, dt: dt) : goal[i] }
        if !ready { a = rest; ready = true }
        var t = 0.0
        while t < dt - 1e-9 {
            let s = min(1.0 / 120, dt - t); var th = 0.0
            for i in 0..<n {
                th += a[i]
                let m = Double(n - i) / Double(n), dx = cos(th), dy = sin(th)
                let torque = (dx * (-ay) * gy - dy * (-ax) * gx) * m * 60 - dx * 1.2 * m
                let kk = k * (1 - 0.45 * Double(i) / Double(n))
                w[i] += (kk * (rest[i] - a[i]) - c * w[i] + torque) * s
                a[i] += w[i] * s
                let dev = a[i] - rest[i]
                if abs(dev) > 0.9 { a[i] = rest[i] + (dev > 0 ? 0.9 : -0.9); w[i] *= 0.5 }
            }
            t += s
        }
    }
    func points(_ x0: Double, _ y0: Double) -> [Vec2] {
        var p = [Vec2(x0, y0)], x = x0, y = y0, th = 0.0
        for i in 0..<n { th += a[i]; x += cos(th) * len; y += sin(th) * len; p.append(Vec2(x, y)) }
        return p
    }
}

@inline(__always) func arch(_ t: Double, _ a: Double, _ b: Double) -> Double {
    (t > a && t < b) ? sin(.pi * (t - a) / (b - a)) : 0
}
