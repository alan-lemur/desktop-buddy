import CoreGraphics
import Foundation

// MARK: - Alpaca

/// Fluffy cream alpaca: elastic neck that stretches on the beat and lags behind
/// the body, wool that jiggles with every hop, and springy ears.
public final class AlpacaRig: CharacterRig {
    private let wool = CGColor.hex("f6e6cf"), woolShade = CGColor.hex("d6b894", alpha: 0.45), muzzle = CGColor.hex("fff5e8")
    private let inner = CGColor.hex("f2b6b0"), hoof = CGColor.hex("8a6a55"), ink = CGColor.hex("5b4636")
    private var t = 0.0, acc = Accel(), neck = Spring(70, 7), headX = Spring(55, 5), woolSpring = Spring(150, 4.5), ear = Spring(90, 5), jig = 0.0
    public private(set) var motion = 0.0
    private var hat: Hat?
    public init() {}

    public func update(dt: Double, pose: Pose, info: RigInfo) -> Pose {
        t += dt; var p = pose
        if hat?.id != info.hat { hat = Hats.find(info.hat) }
        p.sit = max(p.sit, pose.lie)     // asleep in "kush": legs folded underneath
        acc.feed(pose.rootX - pose.lean * 50, pose.rootY, dt)
        let dancing = info.state == .dance
        var neckGoal = pose.stretch * 1.6 - pose.sit * 0.12 - pose.lie * 0.2 + (info.state == .stretch ? 0.3 : 0) + (info.state == .surprise ? 0.25 : 0)
        if dancing { neckGoal += 0.2 * info.intensity * (0.5 - 0.5 * cos(2 * .pi * info.beatPhase)) - 0.08 }
        neck.step(clamp(neckGoal, -0.25, 0.45), force: -acc.ay * 0.0016, dt: dt)
        neck.x = clamp(neck.x, -0.3, 0.55)
        headX.step(dancing ? sin(.pi * info.beatPhase) * 0.25 * info.intensity : 0, force: -acc.ax * 0.006, dt: dt)
        woolSpring.step(0, force: -acc.ay * 0.01 - acc.ax * 0.004, dt: dt)
        ear.step(pose.headTilt * 0.8, force: -acc.ay * 0.004, dt: dt)
        jig = approach(jig, clamp(abs(woolSpring.v) * 0.05, 0.06, 0.55), rate: 6, dt: dt)
        p.armLBend = max(p.armLBend, 0.1); p.armRBend = max(p.armRBend, 0.1)
        motion = (abs(neck.v) * 9 + abs(headX.v) * 9 + abs(woolSpring.v) * 4) * dt
        return p
    }

    public func draw(pose p: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        Kit.begin(ctx, origin, scale)
        Kit.shadow(ctx, p, 54)
        let back = Kit.rootFrame(ctx, p), ph = t * 7
        for s in [-1.0, 1.0] where p.lie < 0.5 {
            let g = Kit.leg(s, p, hip: (10, 14), sitHip: (13, 7), spread: 19)
            Kit.softLimb(ctx, Kit.limb(g.hx, g.hy, g.hx, (g.hy + g.fy) / 2, g.fx, g.fy), 9.5, wool, ink)
            Kit.paint(ctx, Kit.ellipse(g.fx + s, g.fy - 0.5, 5.4, 3.4), hoof, ink, 1.4)
        }
        Kit.bodyFrame(ctx, p, 0.5)
        func arm(_ s: Double, _ a: Double, _ bend: Double) {
            let q = Kit.arm(s, a, bend, s * 18, 34, 17)
            Kit.softLimb(ctx, Kit.limb(q.sx, q.sy, q.cx, q.cy, q.hx, q.hy), 8, wool, ink)
            Kit.paint(ctx, Kit.ellipse(q.hx, q.hy, 4.4, 3.6), hoof, ink, 1.3)
        }
        let (lF, rF) = Kit.armsInFront(p)
        if !lF { arm(-1, p.armLAngle, p.armLBend) }; if !rF { arm(1, p.armRAngle, p.armRBend) }
        let wy = woolSpring.x * 4, body = Kit.fluff(0, 26 + wy * 0.4, 23 - wy * 0.3, 19 + wy, 20, 1.4, ph, jig)
        Kit.paint(ctx, body, wool, ink)
        ctx.saveGState(); Kit.clip(ctx, body); Kit.fill(ctx, Kit.ellipse(p.turn * 4, 10, 28, 9), woolShade); ctx.restoreGState()
        // Elastic neck: a fluffy column leaning toward the lagging head.
        let L = 9 * (1 + neck.x), hx = headX.x * 9 + p.turn * 2, baseY = 37.0, topY = baseY + L
        ctx.saveGState(); ctx.translateBy(x: hx * 0.45, y: baseY + L / 2 + 3); ctx.rotate(by: -atan2(hx, L + 10))
        Kit.paint(ctx, Kit.fluff(0, 0, 11.5, L / 2 + 8, 14, 1.2, ph + 2, jig), wool, ink, 1.4); ctx.restoreGState()
        // Head
        ctx.saveGState(); ctx.translateBy(x: hx + p.turn * 2, y: topY + 14 - p.headNod * 4); ctx.rotate(by: -p.headTilt)
        for s in [-1.0, 1.0] {
            ctx.saveGState(); ctx.translateBy(x: s * 12.5, y: 10); ctx.rotate(by: -s * (0.38 + 0.15 * ear.x * s) + ear.v * 0.01)
            let e = CGMutablePath(); e.move(to: Kit.pt(-3.4, 0)); e.addQuadCurve(to: Kit.pt(0, 13), control: Kit.pt(-4, 9))
            e.addQuadCurve(to: Kit.pt(3.4, 0), control: Kit.pt(4, 9)); e.closeSubpath()
            Kit.paint(ctx, e, wool, ink, 1.3); Kit.fill(ctx, Kit.ellipse(0, 5.5, 1.6, 3.8), inner); ctx.restoreGState()
        }
        Kit.paint(ctx, Kit.fluff(0, 0, 19, 16.5, 18, 1.2, ph + 4, jig * 0.6), wool, ink)
        Kit.paint(ctx, Kit.fluff(0, 13, 12, 7, 11, 1.4, ph + 1, jig), wool, ink, 1.3)
        if !back {
            let fx = p.turn * 3, f = Face(p)
            Kit.fill(ctx, Kit.ellipse(fx, -5.5, 8.5, 6), muzzle)
            Kit.blushes(ctx, 12.5, -4, p.blush, 3.4)
            for s in [-1.0, 1.0] { Kit.dotEye(ctx, fx + s * 7.4, 1.5, f, 5.2, 6.4, skin: wool, ink: ink) }
            Kit.wMouth(ctx, fx, -6.5, f, ink, 0.9)
        }
        if !Hats.coversSprout(hat) { Kit.miniSprout(ctx, 0, 19, p.sproutBend + p.headTilt * 0.4, 0.9) }
        Hats.draw(hat, in: ctx, halfWidth: 17, top: 18.5, sprout: p.sproutBend + p.headTilt * 0.4)
        Props.headphones(ctx, halfWidth: 20, cupY: 0, top: 22, alpha: p.headphones)
        ctx.restoreGState()
        if !back { Kit.held(ctx, p, bucket: (0, 2, 0.9), clock: (0, 27, 1.05), mouth: 37 + 9 * (1 + neck.x) + 14 - 6.5) }
        if lF { arm(-1, p.armLAngle, p.armLBend) }; if rF { arm(1, p.armRAngle, p.armRBend) }
        if !back { Kit.heldFood(ctx, p, at: 27, mouth: 37 + 9 * (1 + neck.x) + 14 - 6.5) }
        ctx.restoreGState(); ctx.restoreGState()
        Kit.particles(ctx, particles)
    }

    private func headY(_ p: Pose) -> Double { p.rootY - 9 * p.sit + 37 + 9 * (1 + neck.x) + 14 }
    public func hitTest(_ u: Vec2, pose p: Pose) -> Bool {
        let dx = (u.x - p.rootX) / 32, dy = (u.y - (p.rootY - 9 * p.sit + 46)) / 50; return dx * dx + dy * dy <= 1
    }
    public func anchor(_ a: ParticleSpawn.Anchor, pose p: Pose) -> Vec2? {
        a == .mouth ? Vec2(p.rootX + 3, headY(p) - 6) : (a == .head ? Vec2(p.rootX + 10, headY(p) + 22) : nil)
    }
    public func face(pose p: Pose) -> Vec2 { Vec2(p.rootX, headY(p)) }
    public func contentBounds(pose p: Pose) -> CGRect { CGRect(x: p.rootX - 70, y: -4, width: 140, height: max(p.rootY, 0) + 130) }
}

// MARK: - Lemur

/// Energetic ring-tailed lemur. The striped tail is a physics chain that sways,
/// swings with the dance, lags on turns, curls when sitting and wraps around him
/// to sleep. Idle fidgets: head scratches and little hops. Clings when carried.
public final class LemurRig: CharacterRig {
    private let fur = CGColor.hex("b8b3b6"), furDark = CGColor.hex("8e888c"), belly = CGColor.hex("efe8dd"), mask = CGColor.hex("f6f2ec")
    private let patch = CGColor.hex("3c3639"), iris = CGColor.hex("e3a64b"), inner = CGColor.hex("e9b3ae")
    private let stripeD = CGColor.hex("2f2a2d"), stripeL = CGColor.hex("f3efe9"), ink = CGColor.hex("3a3436")
    private var t = 0.0, acc = Accel(), tail = Chain(11, 5.2, k: 115, c: 7.5), ear = Spring(80, 5)
    private var scratch = 0.0, hop = 0.0, nextFidget = 6.0, front = false, spinPrev = 0.0
    private var rng = SeededRandom(seed: UInt64.random(in: 1...UInt64.max))
    public private(set) var motion = 0.0
    private var hat: Hat?
    public init() {}

    public func update(dt: Double, pose: Pose, info: RigInfo) -> Pose {
        t += dt; var p = pose; let st = info.state, k = info.intensity
        if hat?.id != info.hat { hat = Hats.find(info.hat) }
        p.sit = max(p.sit, pose.lie)
        p.rootY *= 1.25; p.headTilt *= 1.2; p.lean *= 1.1
        if st == .walk { p.rootY = abs(sin(.pi * info.elapsed * 1.8)) * 5 * k }
        if st == .carried {
            let c = sin(t * 8)
            p.armLAngle = 2.5 + 0.35 * c; p.armRAngle = 2.5 - 0.35 * c; p.legLLift = max(0, c) * 4; p.legRLift = max(0, -c) * 4
        }
        if st == .idle, t > nextFidget, scratch <= 0, hop <= 0 {
            if rng.chance(0.55) { scratch = 1.8 } else { hop = 0.9 }
            nextFidget = t + rng.range(8, 20)
        }
        if scratch > 0 {
            scratch -= dt
            let w = smoothstep(min(1, (1.8 - scratch) / 0.3)) * smoothstep(min(1, scratch / 0.3))
            p.armRAngle = lerp(p.armRAngle, 2.75, w); p.armRBend = lerp(p.armRBend, 0.6 + 0.45 * sin(t * 24), w)
            p.headTilt += 0.18 * w; p.eyeOpen *= 1 - 0.45 * w; p.mouthSmile = lerp(p.mouthSmile, 0.6, w)
        }
        if hop > 0 {
            hop -= dt; let h = max(0, hop)
            p.rootY += arch(0.9 - h, 0.1, 0.45) * 5 * k + arch(0.9 - h, 0.5, 0.85) * 3 * k
            p.stretch += 0.05 * arch(0.9 - h, 0.1, 0.45)
        }
        let sway = sin(t * 1.3) * 0.18
        front = st == .sleep || (st == .sit && info.variant == 1)
        if front { tail.setGoals([-1.4, -0.45, -0.7, -0.55, 0, 0, 0, 0, -0.1, -0.4, -0.5]) }
        else if st == .sit || st == .popcorn { tail.setGoal(-0.35 + sway * 0.5, 0.36) }
        else if st == .dance { tail.setGoal(-0.6 + sin(.pi * info.beatPhase) * 0.55 * k, 0.3) }
        else if st == .carried { tail.setGoal(-1.5 + sway, 0.1) }
        else { tail.setGoal(-0.65 + sway, 0.3) }
        let spinV = wrapHalf(pose.spin - spinPrev) / max(dt, 1e-3); spinPrev = pose.spin
        acc.feed(p.rootX + p.lean * 40 + spinV * 2, p.rootY, dt)
        tail.step(dt, ax: acc.ax - spinV * 40, ay: acc.ay)
        ear.step(0, force: -acc.ay * 0.004 - acc.ax * 0.002, dt: dt)
        motion = tail.speed * dt * 3
        return p
    }

    private func drawTail(_ ctx: CGContext, back: Bool) {
        let pts = tail.points(back ? -9 : 9, front ? 24 : 17)
        ctx.setLineCap(.round); Kit.stroke(ctx, Kit.smoothSpine(pts), ink, 9.5)
        for i in 0..<(pts.count - 1) {
            let seg = CGMutablePath(); seg.move(to: Kit.pt(pts[i].x, pts[i].y)); seg.addLine(to: Kit.pt(pts[i + 1].x, pts[i + 1].y))
            ctx.setLineCap(i == pts.count - 2 ? .round : .butt)
            Kit.stroke(ctx, seg, i % 2 == pts.count % 2 ? stripeL : stripeD, 6.6)
        }
        ctx.setLineCap(.round)
    }

    public func draw(pose p: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        Kit.begin(ctx, origin, scale)
        Kit.shadow(ctx, p, 50)
        let back = Kit.rootFrame(ctx, p)
        if !front { ctx.saveGState(); ctx.translateBy(x: 0, y: -9 * p.sit); drawTail(ctx, back: back); ctx.restoreGState() }
        for s in [-1.0, 1.0] {
            let g = Kit.leg(s, p, hip: (9, 14), sitHip: (13, 6), spread: 19)
            Kit.softLimb(ctx, Kit.limb(g.hx, g.hy, g.hx, (g.hy + g.fy) / 2, g.fx, g.fy), 8, fur, ink)
            Kit.paint(ctx, Kit.ellipse(g.fx + s * 1.5, g.fy, 5.6, 3.4), furDark, ink, 1.4)
        }
        Kit.bodyFrame(ctx, p)
        func arm(_ s: Double, _ a: Double, _ bend: Double) {
            let q = Kit.arm(s, a, bend, s * 17, 40, 19)
            Kit.softLimb(ctx, Kit.limb(q.sx, q.sy, q.cx, q.cy, q.hx, q.hy), 6.4, fur, ink)
            Kit.fill(ctx, Kit.ellipse(q.hx, q.hy, 3.8, 3.8), patch)
        }
        let (lF, rF) = Kit.armsInFront(p)
        if !lF { arm(-1, p.armLAngle, p.armLBend) }; if !rF { arm(1, p.armRAngle, p.armRBend) }
        let torso = Kit.ellipse(0, 31, 20, 22)
        Kit.paint(ctx, torso, fur, ink)
        if !back { ctx.saveGState(); Kit.clip(ctx, torso); Kit.fill(ctx, Kit.ellipse(p.turn * 5, 27, 13, 16), belly); ctx.restoreGState() }
        ctx.saveGState(); ctx.translateBy(x: p.turn * 4, y: 66 - p.headNod * 4); ctx.rotate(by: -p.headTilt)
        for s in [-1.0, 1.0] {
            ctx.saveGState(); ctx.translateBy(x: s * 17, y: 12); ctx.rotate(by: s * -0.2 - ear.x * 0.02 * s)
            Kit.paint(ctx, Kit.ellipse(0, 0, 7, 8), fur, ink, 1.4)
            Kit.fill(ctx, Kit.ellipse(-s * 0.5, -0.5, 4, 5), inner); Kit.fill(ctx, Kit.ellipse(s * 3, -2, 2.6, 4), mask)
            ctx.restoreGState()
        }
        let head = Kit.ellipse(0, 0, 21.5, 18.5)
        Kit.paint(ctx, head, fur, ink)
        if !back {
            let fx = p.turn * 3, f = Face(p)
            ctx.saveGState(); Kit.clip(ctx, head)
            Kit.fill(ctx, Kit.ellipse(fx, -4.5, 17, 13), mask)
            for s in [-1.0, 1.0] {
                ctx.saveGState(); ctx.translateBy(x: fx + s * 8.2, y: -1.5); ctx.rotate(by: s * 0.42)
                Kit.fill(ctx, Kit.ellipse(0, 0, 6.2, 8), patch); ctx.restoreGState()
            }
            let bridge = CGMutablePath(); bridge.move(to: Kit.pt(fx, 19)); bridge.addLine(to: Kit.pt(fx, 4))
            Kit.stroke(ctx, bridge, furDark, 3.4)
            ctx.restoreGState()
            for s in [-1.0, 1.0] { Kit.dotEye(ctx, fx + s * 8.2, -1, f, 6.6, 7.2, skin: patch, ink: ink, iris: iris) }
            Kit.fill(ctx, Kit.ellipse(fx, -8, 2.6, 1.8), patch)
            Kit.blushes(ctx, 14, -9, p.blush, 2.6)
            Kit.wMouth(ctx, fx, -11, f, ink, 0.7)
        }
        if !Hats.coversSprout(hat) { Kit.miniSprout(ctx, 0, 18, p.sproutBend + p.headTilt * 0.4, 0.9) }
        Hats.draw(hat, in: ctx, halfWidth: 19, top: 17.5, sprout: p.sproutBend + p.headTilt * 0.4)
        Props.headphones(ctx, halfWidth: 22.5, cupY: 0, top: 22, alpha: p.headphones)
        ctx.restoreGState()
        if !back { Kit.held(ctx, p, bucket: (0, 0, 0.9), clock: (0, 30, 1.1), mouth: 66 - 11) }
        if lF { arm(-1, p.armLAngle, p.armLBend) }; if rF { arm(1, p.armRAngle, p.armRBend) }
        if !back { Kit.heldFood(ctx, p, at: 30, mouth: 66 - 11) }
        ctx.restoreGState()
        if front { ctx.saveGState(); ctx.translateBy(x: 0, y: -9 * p.sit); drawTail(ctx, back: back); ctx.restoreGState() }
        ctx.restoreGState()
        Kit.particles(ctx, particles)
    }

    public func hitTest(_ u: Vec2, pose p: Pose) -> Bool {
        let dx = (u.x - p.rootX) / 34, dy = (u.y - (p.rootY - 9 * p.sit + 46)) / 50; return dx * dx + dy * dy <= 1
    }
    public func anchor(_ a: ParticleSpawn.Anchor, pose p: Pose) -> Vec2? {
        let y = p.rootY - 9 * p.sit + 66
        return a == .mouth ? Vec2(p.rootX + 2, y - 11) : (a == .head ? Vec2(p.rootX + 12, y + 26) : nil)
    }
    public func face(pose p: Pose) -> Vec2 { Vec2(p.rootX, p.rootY - 9 * p.sit + 66) }
    public func contentBounds(pose p: Pose) -> CGRect { CGRect(x: p.rootX - 80, y: -6, width: 160, height: max(p.rootY, 0) + 130) }
}

// MARK: - Snow Fox

/// Graceful, reserved snow fox: smaller hops, flowing sway, a big fluffy tail that
/// swishes and curls, twitchy ears, and a curled "snowball" sleeping pose.
public final class SnowFoxRig: CharacterRig {
    private let fur = CGColor.hex("fbfcff"), shade = CGColor.hex("dfe5f6"), tailShade = CGColor.hex("d3dcf3")
    private let inner = CGColor.hex("c9c7ef"), ink = CGColor.hex("4b4b5e")
    private var t = 0.0, acc = Accel(), tail = Chain(7, 6.4, k: 95, c: 7), ear = Spring(110, 6), curl = 0.0, spinPrev = 0.0
    public private(set) var motion = 0.0
    private var hat: Hat?
    public init() {}

    public func update(dt: Double, pose: Pose, info: RigInfo) -> Pose {
        t += dt; var p = pose; let st = info.state, k = info.intensity
        if hat?.id != info.hat { hat = Hats.find(info.hat) }
        p.sit = max(p.sit, pose.lie)
        p.rootY *= 0.65; p.stretch *= 0.7; p.headTilt = p.headTilt * 1.3 + sin(t * 0.9) * 0.03
        p.lean = p.lean * 1.15 + sin(t * 1.1) * 0.02 * k
        p.armLBend = lerp(p.armLBend, 0.55, 0.4); p.armRBend = lerp(p.armRBend, 0.55, 0.4)
        if st == .dance { p.eyeHappy = max(p.eyeHappy, 0.6); p.mouthOpen *= 0.5 }
        curl = approach(curl, st == .sleep ? 1 : 0, rate: 2.5, dt: dt)
        if curl > 0.01 {
            p.rootY -= 5 * curl; p.headNod = lerp(p.headNod, 0.95, curl); p.headTilt = lerp(p.headTilt, 0.35, curl)
            p.armLAngle = lerp(p.armLAngle, -0.5, curl); p.armRAngle = lerp(p.armRAngle, -0.5, curl); p.stretch -= 0.08 * curl
        }
        let sw = sin(t * 1.1) * 0.22
        if curl > 0.5 { tail.setGoal(-0.95, 0.27) }
        else if st == .sit || st == .popcorn || st == .listen { tail.setGoal(-2.7 + sw * 0.4, -0.4) }
        else if st == .dance { tail.setGoal(-2.6 + sin(.pi * info.beatPhase) * 0.6 * k, -0.42) }
        else if st == .carried { tail.setGoal(-1.75 + sw, -0.08) }
        else { tail.setGoal(-2.6 + sw, -0.45) }
        let spinV = wrapHalf(pose.spin - spinPrev) / max(dt, 1e-3); spinPrev = pose.spin
        acc.feed(p.rootX + p.lean * 40, p.rootY, dt)
        tail.step(dt, ax: acc.ax - spinV * 40, ay: acc.ay, ease: 3)
        ear.step(0, force: -acc.ay * 0.006 - acc.ax * 0.003, dt: dt)
        motion = tail.speed * dt * 3
        return p
    }

    private func drawTail(_ ctx: CGContext) {
        let pts = curl > 0.5 ? tail.points(-16, 25) : tail.points(-11, 15)
        let w = [5, 8.5, 11, 12.5, 12, 10, 7, 3.5]
        let outer = Kit.tailShape(pts, w, fuzz: 0.06, phase: t * 3)
        Kit.paint(ctx, outer, tailShade, ink)
        ctx.saveGState(); Kit.clip(ctx, outer)
        let innerW = w.enumerated().map { $0.element * (0.55 + 0.35 * Double($0.offset) / Double(w.count)) }
        Kit.fill(ctx, Kit.tailShape(pts.map { Vec2($0.x + 1.2, $0.y + 1.8) }, innerW, fuzz: 0, phase: 0), fur)
        ctx.restoreGState()
    }

    public func draw(pose p: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        Kit.begin(ctx, origin, scale)
        Kit.shadow(ctx, p, 52 + 14 * curl)
        let back = Kit.rootFrame(ctx, p), curled = curl > 0.5
        if !curled { ctx.saveGState(); ctx.translateBy(x: 0, y: -9 * p.sit); drawTail(ctx); ctx.restoreGState() }
        if curl < 0.95 {
            for s in [-1.0, 1.0] {
                let g = Kit.leg(s, p, hip: (9, 14), sitHip: (13, 6), spread: 18)
                Kit.softLimb(ctx, Kit.limb(g.hx, g.hy, g.hx, (g.hy + g.fy) / 2, g.fx, g.fy), 8, fur, ink)
                Kit.paint(ctx, Kit.ellipse(g.fx + s * 1.5, g.fy, 5.4, 3.4), fur, ink, 1.4)
            }
        }
        Kit.bodyFrame(ctx, p)
        func arm(_ s: Double, _ a: Double, _ bend: Double) {
            let q = Kit.arm(s, a, bend, s * 17, 39, 18)
            Kit.softLimb(ctx, Kit.limb(q.sx, q.sy, q.cx, q.cy, q.hx, q.hy), 6.4, fur, ink)
            Kit.paint(ctx, Kit.ellipse(q.hx, q.hy, 3.6, 3.6), fur, ink, 1.3)
        }
        let (lF, rF) = Kit.armsInFront(p)
        if !lF { arm(-1, p.armLAngle, p.armLBend) }; if !rF { arm(1, p.armRAngle, p.armRBend) }
        let torso = Kit.ellipse(0, 30, 20 + 4 * curl, 21 - 2 * curl)
        Kit.paint(ctx, torso, fur, ink)
        ctx.saveGState(); Kit.clip(ctx, torso); Kit.fill(ctx, Kit.ellipse(p.turn * 4 - 10, 18, 14, 16), shade)
        if !back { Kit.fill(ctx, Kit.fluff(p.turn * 4, 42, 12, 9, 10, 0.9, t * 2, 0.1), fur) }
        ctx.restoreGState()
        // Head
        ctx.saveGState(); ctx.translateBy(x: p.turn * 4, y: 63 - p.headNod * 6); ctx.rotate(by: -p.headTilt)
        for s in [-1.0, 1.0] {
            ctx.saveGState(); ctx.translateBy(x: s * 9, y: 10); ctx.rotate(by: s * (-0.28 + 0.06 * sin(t * 0.7 + s)) - ear.x * 0.03 * s)
            let e = CGMutablePath(); e.move(to: Kit.pt(-6.5, 0)); e.addQuadCurve(to: Kit.pt(s * 2.5, 21), control: Kit.pt(-3, 14))
            e.addQuadCurve(to: Kit.pt(7, -1), control: Kit.pt(6, 11)); e.closeSubpath()
            Kit.paint(ctx, e, fur, ink, 1.4)
            let i2 = CGMutablePath(); i2.move(to: Kit.pt(-3.5, 2)); i2.addQuadCurve(to: Kit.pt(s * 2, 16), control: Kit.pt(-1.5, 11))
            i2.addQuadCurve(to: Kit.pt(3.8, 1.5), control: Kit.pt(3.5, 9)); i2.closeSubpath()
            Kit.fill(ctx, i2, inner); ctx.restoreGState()
        }
        let head = CGMutablePath(); head.move(to: Kit.pt(-20, 2))
        head.addQuadCurve(to: Kit.pt(0, 17), control: Kit.pt(-21, 16)); head.addQuadCurve(to: Kit.pt(20, 2), control: Kit.pt(21, 16))
        head.addLine(to: Kit.pt(25, -7)); head.addQuadCurve(to: Kit.pt(12, -9), control: Kit.pt(14, -6))
        head.addQuadCurve(to: Kit.pt(-12, -9), control: Kit.pt(0, -17)); head.addQuadCurve(to: Kit.pt(-25, -7), control: Kit.pt(-14, -6))
        head.closeSubpath()
        Kit.paint(ctx, head, fur, ink)
        if !back {
            let fx = p.turn * 3, f = Face(p)
            ctx.saveGState(); Kit.clip(ctx, head); Kit.fill(ctx, Kit.ellipse(fx - 4, 13, 14, 5), shade); ctx.restoreGState()
            Kit.blushes(ctx, 12, -4.5, p.blush, 3.4)
            for s in [-1.0, 1.0] { Kit.dotEye(ctx, fx + s * 7.6, 0, f, 5, 6.2, skin: fur, ink: ink) }
            Kit.fill(ctx, Kit.ellipse(fx, -5.2, 1.8, 1.3), .hex("2d2a35"))
            Kit.wMouth(ctx, fx, -7.6, f, ink, 0.7)
        }
        if !Hats.coversSprout(hat) { Kit.miniSprout(ctx, 0, 16, p.sproutBend + p.headTilt * 0.4, 0.85) }
        Hats.draw(hat, in: ctx, halfWidth: 17, top: 16, sprout: p.sproutBend + p.headTilt * 0.4)
        Props.headphones(ctx, halfWidth: 21, cupY: 0, top: 19, alpha: p.headphones)
        ctx.restoreGState()
        if !back { Kit.held(ctx, p, bucket: (0, 0, 0.9), clock: (0, 29, 1.1), mouth: 63 - 7.6) }
        if lF { arm(-1, p.armLAngle, p.armLBend) }; if rF { arm(1, p.armRAngle, p.armRBend) }
        if !back { Kit.heldFood(ctx, p, at: 29, mouth: 63 - 7.6) }
        ctx.restoreGState()
        if curled { ctx.saveGState(); ctx.translateBy(x: 0, y: -9 * p.sit); drawTail(ctx); ctx.restoreGState() }
        ctx.restoreGState()
        Kit.particles(ctx, particles)
    }

    public func hitTest(_ u: Vec2, pose p: Pose) -> Bool {
        let dx = (u.x - p.rootX) / 36, dy = (u.y - (p.rootY - 9 * p.sit + 44)) / 50; return dx * dx + dy * dy <= 1
    }
    public func anchor(_ a: ParticleSpawn.Anchor, pose p: Pose) -> Vec2? {
        let y = p.rootY - 9 * p.sit + 63
        return a == .mouth ? Vec2(p.rootX + 2, y - 8) : (a == .head ? Vec2(p.rootX + 12, y + 26) : nil)
    }
    public func face(pose p: Pose) -> Vec2 { Vec2(p.rootX, p.rootY - 9 * p.sit + 63) }
    public func contentBounds(pose p: Pose) -> CGRect { CGRect(x: p.rootX - 80, y: -6, width: 160, height: max(p.rootY, 0) + 125) }
}
