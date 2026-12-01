import CoreGraphics
import Foundation

/// Describes a creature built by `CritterRig`: body proportions, parts, markings
/// and personality. Every part is drawn in the same outlined, dot-eyed style as
/// the other companions, and the web version reads the same numbers.
struct CritterSpec {
    enum Ears { case none, pointy, floppy, round, long, side, elephant, tufts }
    enum Horns { case none, nubs, curved, antlers }
    enum Muzzle { case none, snout, wide, koala, cat, beak, bill, owl, trunk }
    enum Tail { case none, curl, thin, bushy, puff, ringed, tuft, feathers, fin }
    enum Limbs { case paws, hooves, wings, fins }
    enum Feet { case paws, hooves, bird, webbed, none }
    enum Extra { case spots, dots, mask, whiskers, pouches, wool, shaggy, disc, comb, tusks, scales, earFluff, mane, chest }

    var fur: String, shade: String, belly: String, ink = "4b3a36", inner = "f2b6b0", nose = "3a2d2b"
    var snout: String? = nil      // muzzle colour; defaults to the belly colour
    var accent = "3a3536", hoof = "6b5446", horn = "efe3c8", beak = "f2b544"
    var ears = Ears.pointy, horns = Horns.none, muzzle = Muzzle.none, tail = Tail.none
    var limbs = Limbs.paws, feet = Feet.paws
    var extras: Set<Extra> = []
    var headR = (21.0, 18.5), headY = 66.0, torso = (20.0, 22.0), torsoY = 31.0
    var earSize = 1.0, eye = (w: 5.6, h: 6.8, dx: 8.0, y: 1.0), armLen = 17.0, legHip = 9.0
    var hold = (y: 29.0, k: 1.1)
    var hop = 1.0, sway = 1.0, floaty = false, birdy = false, sleepyEyes = false, wagFast = false
}

/// One rig, many creatures: draws any `CritterSpec` and gives it secondary motion
/// (springy ears, wagging or swishing tails, a swaying trunk, a fish that floats)
/// plus a little personality (hop height, sway, head bobs).
public final class CritterRig: CharacterRig {
    let s: CritterSpec
    private let fur: CGColor, shade: CGColor, belly: CGColor, ink: CGColor, inner: CGColor, nose: CGColor
    private let accent: CGColor, hoof: CGColor, horn: CGColor, beakC: CGColor, snoutC: CGColor
    private var t = 0.0, acc = Accel(), ear = Spring(90, 5), trunk = Spring(60, 4), puff = Spring(160, 6), wag = 0.0, wagRate = 2.0
    private var tail: Chain?, headDX = 0.0, flap = 0.0, nextFlap = 4.0, state = BuddyState.idle
    // Body geometry for the frame being drawn (changes while lying down).
    private var curTorso = (0.0, 0.0), curTorsoX = 0.0, curTorsoY = 0.0
    private var hat: Hat?
    public private(set) var motion = 0.0

    init(_ spec: CritterSpec) {
        s = spec
        fur = .hex(spec.fur); shade = .hex(spec.shade, alpha: 0.5); belly = .hex(spec.belly); ink = .hex(spec.ink)
        inner = .hex(spec.inner); nose = .hex(spec.nose); accent = .hex(spec.accent); hoof = .hex(spec.hoof)
        horn = .hex(spec.horn); beakC = .hex(spec.beak); snoutC = .hex(spec.snout ?? spec.belly)
        switch spec.tail {
        case .thin: tail = Chain(8, 4.2, k: 100, c: 7)
        case .bushy: tail = Chain(8, 7.2, k: 90, c: 7)
        case .ringed: tail = Chain(8, 4.6, k: 105, c: 7.5)
        case .tuft: tail = Chain(5, 4.2, k: 120, c: 7)
        case .curl: tail = Chain(4, 4.5, k: 160, c: 8)
        default: tail = nil
        }
    }

    // MARK: Motion

    public func update(dt: Double, pose: Pose, info: RigInfo) -> Pose {
        t += dt; state = info.state
        if hat?.id != info.hat { hat = Hats.find(info.hat) }
        var p = pose
        let st = info.state, k = info.intensity
        p.rootY *= s.hop; p.lean *= s.sway; p.headTilt *= 0.8 + 0.2 * s.sway
        if s.sleepyEyes && st != .surprise && st != .alarm { p.eyeOpen *= 0.82 }
        if s.floaty && st != .carried {
            // Fish swim in the air: a gentle bob, lower while "sitting".
            p.rootY = p.rootY * 0.6 + (14 - 6 * p.sit) + 2.5 * sin(t * 2.1)
            p.lean += 0.05 * sin(t * 1.3)
            // Asleep: settles on the floor, tipped onto its side.
            p.rootY = lerp(p.rootY, -16, p.lie); p.lean = lerp(p.lean, 0.5, p.lie)
        }
        if s.birdy {
            // Bird head bobs: forward-back jerks while walking, little pecks when idle.
            let target = st == .walk ? (fract(info.elapsed * 1.8) < 0.5 ? 2.5 : -1.5) : (st == .idle ? max(0, sin(t * 0.7)) * 1.2 : 0)
            headDX = approach(headDX, target * (info.look?.x ?? 1 >= 0 ? 1 : -1), rate: 18, dt: dt)
        }
        if s.limbs == .wings && (st == .happy || st == .alarm || st == .surprise) {
            // Wings flutter when excited.
            p.armLAngle += 0.25 * sin(t * 30); p.armRAngle += 0.25 * sin(t * 30 + 1)
        }

        acc.feed(p.rootX + p.lean * 40, p.rootY, dt)
        ear.step(p.headTilt * 0.8, force: -acc.ay * 0.004 - acc.ax * 0.003, dt: dt)
        trunk.step(-p.lean * 2 - p.headTilt, force: -acc.ax * 0.006 - acc.ay * 0.002, dt: dt)
        puff.step(0, force: -acc.ay * 0.02, dt: dt)

        // Tail wag rate follows mood.
        let excited = st == .dance || st == .happy || st == .alarm || st == .curious || (st == .timer && (info.timer?.urgency ?? 0) > 0.3)
        wagRate = approach(wagRate, excited ? (s.wagFast ? 14 : 6) : (st == .sleep ? 0.4 : 2), rate: 3, dt: dt)
        wag += wagRate * dt
        if s.ears == .elephant {
            if t > nextFlap { nextFlap = t + Double.random(in: 3...7); flap = 1 }
            flap = max(0, flap - dt * 1.2)
        }
        if var c = tail {
            let w = sin(wag), sway = sin(t * 1.2) * 0.15, low = st == .sit || st == .sleep || st == .popcorn
            if pose.lie > 0.5 && s.limbs != .wings {
                // Curled up: the tail wraps around the front, along the floor.
                c.setGoal(3.05, s.tail == .curl ? -0.35 : -0.12)
            } else {
            switch s.tail {
            case .curl: c.setGoal(1.05 + 0.45 * w, 0.55)
            case .thin: low ? c.setGoal(-0.15, 0.32) : c.setGoal(0.35 + sway + 0.25 * w * (excited ? 1 : 0.3), 0.22)
            case .bushy: low ? c.setGoal(1.0, 0.02) : c.setGoal(1.5 + sway * 0.5 + 0.2 * w * (excited ? 1 : 0.2), -0.1)
            case .ringed: low ? c.setGoal(-0.3, 0.38) : c.setGoal(-0.55 + sway + 0.3 * w * (excited ? 1 : 0.3), 0.3)
            case .tuft: c.setGoal(-1.2 + 0.35 * w * (excited ? 1 : 0.4), -0.08)
            default: break
            }
            }
            c.step(dt, ax: acc.ax, ay: acc.ay * (s.floaty ? 0.3 : 1))
            tail = c
        }
        motion = ((tail?.speed ?? 0) * 3 + abs(ear.v) * 8 + abs(trunk.v) * 8 + abs(puff.v) * 4) * dt + (s.floaty || s.birdy ? 0.3 : 0)
        return p
    }

    // MARK: Drawing

    public func draw(pose p: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        Kit.begin(ctx, origin, scale)
        if s.floaty {
            let air = min(max(p.rootY, 0) / 40, 0.6)
            Kit.fill(ctx, Kit.ellipse(p.rootX, 1.5, s.torso.0 * 1.2 * (1 - air * 0.5), 2.4), CGColor(gray: 0, alpha: 0.1 * (1 - air)))
        } else { Kit.shadow(ctx, p, s.torso.0 * 2.6 * (1 + 0.55 * p.lie)) }
        // Lying down (Sleep): four-legged creatures curl up with the head resting on the
        // floor at the front and the tail wrapped round; birds roost (fluffed up, head
        // tucked low, feet hidden); the fish settles on the floor (see `update`).
        let L = clamp(p.lie, 0, 1), roost = s.limbs == .wings, lying = L > 0.5
        curTorso = (s.torso.0 * (1 + (roost ? 0.12 : 0.5) * L), s.torso.1 * (1 - (roost ? 0.1 : 0.33) * L))
        curTorsoX = roost ? 0 : s.torso.0 * 0.25 * L
        curTorsoY = lerp(s.torsoY, curTorso.1 + 1, s.torso.0 > 0 ? L : 0)
        let headX = lerp(p.turn * 4 + headDX, roost ? -s.torso.0 * 0.15 : -(s.torso.0 * 1.15 + 2), s.torso.0 > 0 ? L : 0)
        let headY = lerp(s.headY - p.headNod * 4, roost ? curTorsoY + curTorso.1 * 0.8 + s.headR.1 * 0.4 : s.headR.1 * 0.8 + 1, s.torso.0 > 0 ? L : 0)
        let back = Kit.rootFrame(ctx, p)
        if !(lying && !roost) { ctx.saveGState(); ctx.translateBy(x: 0, y: -9 * p.sit); drawTail(ctx, p); ctx.restoreGState() }
        if !lying { drawLegs(ctx, p) }
        Kit.bodyFrame(ctx, p)
        let (lF, rF) = Kit.armsInFront(p)
        if !lying { if !lF { drawArm(ctx, -1, p.armLAngle, p.armLBend) }; if !rF { drawArm(ctx, 1, p.armRAngle, p.armRBend) } }
        drawTorso(ctx, p, back)
        if lying && !roost {
            // Tail wrapped in front, and two front paws tucked under the chin.
            if s.tail != .fin { ctx.saveGState(); drawTail(ctx, p, wrapped: true); ctx.restoreGState() }
            if s.limbs != .fins {
                for dx in [-6.0, 3.0] {
                    Kit.paint(ctx, Kit.ellipse(headX + dx + 4, 3.2, 5, 3.2), s.limbs == .hooves ? hoof : fur, ink, 1.3)
                }
            }
        }
        ctx.saveGState()
        ctx.translateBy(x: headX, y: headY); ctx.rotate(by: -p.headTilt + (roost ? 0.12 : 0.28) * L)
        drawHead(ctx, p, back)
        ctx.restoreGState()
        if !back { Kit.held(ctx, p, bucket: (0, 0, 0.9), clock: (0, s.hold.y, s.hold.k), mouth: s.headY - 8) }
        if !lying { if lF { drawArm(ctx, -1, p.armLAngle, p.armLBend) }; if rF { drawArm(ctx, 1, p.armRAngle, p.armRBend) } }
        if !back { Kit.heldFood(ctx, p, at: s.hold.y, mouth: s.headY - 8) }
        ctx.restoreGState()
        ctx.restoreGState()
        Kit.particles(ctx, particles)
    }

    private func drawTail(_ ctx: CGContext, _ p: Pose, wrapped: Bool = false) {
        // Wrapped (lying down): starts at the back end of the body, low down.
        let ty = wrapped ? 5 : s.torsoY - s.torso.1 * 0.55, tx = wrapped ? curTorsoX + curTorso.0 * 0.85 : s.torso.0 * 0.55
        switch s.tail {
        case .none: break
        case .curl, .thin:
            guard let c = tail else { return }
            let pts = c.points(tx, ty), w = s.tail == .curl ? 5.5 : 4.2
            ctx.setLineCap(.round); Kit.stroke(ctx, Kit.smoothSpine(pts), ink, w + 3); Kit.stroke(ctx, Kit.smoothSpine(pts), fur, w)
        case .bushy:
            guard let c = tail else { return }
            let pts = c.points(tx - 4, ty + 2), w = [5.0, 9, 12, 13.5, 14, 13.5, 12, 9, 5]
            let outer = Kit.tailShape(pts, w, fuzz: 0.08, phase: t * 3)
            Kit.paint(ctx, outer, fur, ink)
            ctx.saveGState(); Kit.clip(ctx, outer)
            Kit.fill(ctx, Kit.tailShape(pts.map { Vec2($0.x - 1.5, $0.y + 1) }, w.map { $0 * 0.45 }, fuzz: 0, phase: 0), belly)
            ctx.restoreGState()
        case .ringed:
            guard let c = tail else { return }
            let pts = c.points(tx, ty)
            ctx.setLineCap(.round); Kit.stroke(ctx, Kit.smoothSpine(pts), ink, 9)
            for i in 0..<(pts.count - 1) {
                let seg = CGMutablePath(); seg.move(to: Kit.pt(pts[i].x, pts[i].y)); seg.addLine(to: Kit.pt(pts[i + 1].x, pts[i + 1].y))
                ctx.setLineCap(i == pts.count - 2 ? .round : .butt)
                Kit.stroke(ctx, seg, i % 2 == 0 ? fur : accent, 6.2)
            }
            ctx.setLineCap(.round)
        case .tuft:
            guard let c = tail else { return }
            let pts = c.points(tx, ty + 4)
            ctx.setLineCap(.round); Kit.stroke(ctx, Kit.smoothSpine(pts), ink, 4.4); Kit.stroke(ctx, Kit.smoothSpine(pts), fur, 2.2)
            let e = pts[pts.count - 1]
            Kit.paint(ctx, Kit.fluff(e.x, e.y - 1, 3.2, 4, 7, 0.6), accent, ink, 1.1)
        case .puff:
            let y = ty + 2 + puff.x * 3
            Kit.paint(ctx, Kit.fluff(tx + 4, y, 6, 5.5, 9, 0.8, t * 2, 0.15), belly, ink, 1.4)
        case .feathers:
            ctx.saveGState(); ctx.translateBy(x: tx + 2, y: ty + 6); ctx.rotate(by: CGFloat(0.15 * sin(wag) + puff.x * 0.2))
            for (i, a) in [0.35, 0.85, 1.35].enumerated() {
                ctx.saveGState(); ctx.rotate(by: CGFloat(-a + 0.8))
                Kit.paint(ctx, Kit.ellipse(7, 0, 8 - Double(i), 3.6), i == 1 ? shade : fur, ink, 1.3)
                ctx.restoreGState()
            }
            ctx.restoreGState()
        case .fin:
            ctx.saveGState(); ctx.translateBy(x: s.headR.0 - 3, y: s.headY - 2); ctx.rotate(by: CGFloat(0.35 * sin(wag * 1.5)))
            let f = CGMutablePath(); f.move(to: .zero)
            f.addQuadCurve(to: Kit.pt(15, 11), control: Kit.pt(8, 1)); f.addQuadCurve(to: Kit.pt(11, 0), control: Kit.pt(10, 6))
            f.addQuadCurve(to: Kit.pt(15, -11), control: Kit.pt(10, -6)); f.addQuadCurve(to: .zero, control: Kit.pt(8, -1))
            Kit.paint(ctx, f, accent, ink, 1.4)
            ctx.restoreGState()
        }
    }

    private func drawLegs(_ ctx: CGContext, _ p: Pose) {
        guard s.feet != .none else { return }
        for side in [-1.0, 1.0] {
            let g = Kit.leg(side, p, hip: (s.legHip, 14), sitHip: (13, 6), spread: 18)
            switch s.feet {
            case .bird, .webbed:
                let leg = Kit.limb(g.hx, g.hy + 4, g.hx, (g.hy + g.fy) / 2, g.fx, g.fy)
                Kit.softLimb(ctx, leg, 1.6, beakC, ink)
                if s.feet == .webbed {
                    let w = CGMutablePath(); w.move(to: Kit.pt(g.fx - 1, g.fy + 1)); w.addLine(to: Kit.pt(g.fx + side * 7, g.fy - 1.5))
                    w.addLine(to: Kit.pt(g.fx - side * 3, g.fy - 1.5)); w.closeSubpath(); Kit.paint(ctx, w, beakC, ink, 1.2)
                } else {
                    for a in [-0.7, 0.0, 0.7] {
                        let toe = CGMutablePath(); toe.move(to: Kit.pt(g.fx, g.fy)); toe.addLine(to: Kit.pt(g.fx + sin(a) * 4.5 + side * 1.5, g.fy - 1.5))
                        Kit.softLimb(ctx, toe, 1.2, beakC, ink)
                    }
                }
            case .hooves:
                Kit.softLimb(ctx, Kit.limb(g.hx, g.hy, g.hx, (g.hy + g.fy) / 2, g.fx, g.fy), 7.5, fur, ink)
                Kit.paint(ctx, Kit.ellipse(g.fx + side * 0.8, g.fy - 0.5, 4.6, 3.2), hoof, ink, 1.3)
            default:
                Kit.softLimb(ctx, Kit.limb(g.hx, g.hy, g.hx, (g.hy + g.fy) / 2, g.fx, g.fy), 8, fur, ink)
                Kit.paint(ctx, Kit.ellipse(g.fx + side * 1.5, g.fy, 5.4, 3.4), fur, ink, 1.4)
            }
        }
    }

    private func drawArm(_ ctx: CGContext, _ side: Double, _ a: Double, _ bend: Double) {
        // A creature without a separate torso (the fish) grows its fins from the round body.
        let round = s.torso.0 <= 0
        let sx = side * (round ? s.headR.0 * 0.92 : s.torso.0 * 0.85), sy = round ? s.headY - 6 : s.torsoY + s.torso.1 * 0.42
        let q = Kit.arm(side, a, bend, sx, sy, s.armLen)
        switch s.limbs {
        case .wings, .fins:
            // A feathered wing or a fin: a teardrop pointing along the arm.
            let dx = q.hx - q.sx, dy = q.hy - q.sy, len = max(hypot(dx, dy), 1), k = s.limbs == .fins ? 0.75 : 1
            ctx.saveGState(); ctx.translateBy(x: q.sx, y: q.sy); ctx.rotate(by: CGFloat(atan2(dy, dx)))
            let w = CGMutablePath(); w.move(to: Kit.pt(-2, 0))
            w.addQuadCurve(to: Kit.pt(len * k + 2, 0), control: Kit.pt(len * 0.45 * k, 9 * k))
            w.addQuadCurve(to: Kit.pt(-2, 0), control: Kit.pt(len * 0.45 * k, -7 * k))
            Kit.paint(ctx, w, s.limbs == .fins ? accent : fur, ink, 1.4)
            if s.limbs == .wings {
                for f in [0.45, 0.7] {
                    let l = CGMutablePath(); l.move(to: Kit.pt(len * f, -2.5)); l.addLine(to: Kit.pt(len * f + 3, 1.5)); Kit.stroke(ctx, l, shade, 1.1)
                }
            }
            ctx.restoreGState()
        case .hooves:
            Kit.softLimb(ctx, Kit.limb(q.sx, q.sy, q.cx, q.cy, q.hx, q.hy), 6.8, fur, ink)
            Kit.paint(ctx, Kit.ellipse(q.hx, q.hy, 3.9, 3.3), hoof, ink, 1.2)
        case .paws:
            Kit.softLimb(ctx, Kit.limb(q.sx, q.sy, q.cx, q.cy, q.hx, q.hy), 6.4, fur, ink)
            Kit.paint(ctx, Kit.ellipse(q.hx, q.hy, 3.7, 3.7), fur, ink, 1.3)
        }
    }

    private func drawTorso(_ ctx: CGContext, _ p: Pose, _ back: Bool) {
        let (rx, ry) = curTorso, y = curTorsoY
        guard rx > 0 else { return }
        ctx.saveGState(); ctx.translateBy(x: curTorsoX, y: 0); defer { ctx.restoreGState() }
        let fluffy = s.extras.contains(.wool) || s.extras.contains(.shaggy)
        let body = fluffy ? Kit.fluff(0, y, rx, ry, 18, 1.4, t * 3, 0.15) : Kit.ellipse(0, y, rx, ry)
        Kit.paint(ctx, body, fur, ink)
        ctx.saveGState(); Kit.clip(ctx, body)
        Kit.fill(ctx, Kit.ellipse(p.turn * 4 + rx * 0.3, y - ry * 0.75, rx * 1.1, ry * 0.45), shade)
        if !back {
            if s.extras.contains(.chest) || !fluffy {
                Kit.fill(ctx, Kit.ellipse(p.turn * 5, y - ry * 0.12, rx * 0.62, ry * 0.72), belly)
            }
            if s.extras.contains(.scales) {
                for r in 0..<3 { for c in -1...1 {
                    let a = CGMutablePath(), cx = Double(c) * 7 + Double(r % 2) * 3.5 + p.turn * 4, cy = y + 6 - Double(r) * 7
                    a.addArc(center: Kit.pt(cx, cy), radius: 3.6, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false)
                    Kit.stroke(ctx, a, shade, 1.1)
                } }
            }
            if s.extras.contains(.disc) {   // owl belly chevrons
                for r in 0..<3 { for c in -1...1 where !(r == 2 && c != 0) {
                    let v = CGMutablePath(), cx = Double(c) * 6 + p.turn * 4, cy = y + 4 - Double(r) * 6
                    v.move(to: Kit.pt(cx - 2.2, cy + 1)); v.addLine(to: Kit.pt(cx, cy - 1)); v.addLine(to: Kit.pt(cx + 2.2, cy + 1))
                    Kit.stroke(ctx, v, shade, 1.1)
                } }
            }
        }
        if s.extras.contains(.spots) {
            for (x, yy, a, b) in [(-11.0, 8.0, 6.0, 5.0), (10.0, -6.0, 5.0, 6.5), (-4.0, -14.0, 4.0, 3.0)] {
                Kit.fill(ctx, Kit.ellipse(x - p.turn * 3, y + yy, a, b), accent)
            }
        }
        if s.extras.contains(.dots) {
            for (x, yy) in [(-12.0, 9.0), (-6.0, 13.0), (8.0, 11.0), (13.0, 5.0), (-14.0, 2.0)] {
                Kit.fill(ctx, Kit.ellipse(x, y + yy, 1.6, 1.4), CGColor.hex("fffaf0", alpha: 0.9))
            }
        }
        ctx.restoreGState()
    }

    private func drawHead(_ ctx: CGContext, _ p: Pose, _ back: Bool) {
        let (rx, ry) = s.headR, e = s.earSize, fx = p.turn * 3
        let earSwing = ear.x * 0.6 + ear.v * 0.01
        // Behind the head: horns, long and side ears, elephant ears.
        switch s.horns {
        case .nubs:
            for side in [-1.0, 1.0] {
                let h = CGMutablePath(); h.move(to: Kit.pt(side * rx * 0.4, ry * 0.8))
                h.addQuadCurve(to: Kit.pt(side * (rx * 0.62), ry + 6), control: Kit.pt(side * rx * 0.62, ry * 0.85))
                Kit.softLimb(ctx, h, 3.6, horn, ink)
            }
        case .curved:
            for side in [-1.0, 1.0] {
                let h = CGMutablePath(); h.move(to: Kit.pt(side * rx * 0.55, ry * 0.65))
                h.addQuadCurve(to: Kit.pt(side * (rx + 8), ry + 8), control: Kit.pt(side * (rx + 7), ry * 0.3))
                Kit.softLimb(ctx, h, 4.6, horn, ink)
            }
        case .antlers:
            for side in [-1.0, 1.0] {
                let a = CGMutablePath(); a.move(to: Kit.pt(side * rx * 0.35, ry * 0.85)); a.addQuadCurve(to: Kit.pt(side * (rx * 0.7), ry + 14), control: Kit.pt(side * rx * 0.3, ry + 8))
                a.move(to: Kit.pt(side * rx * 0.42, ry + 6)); a.addLine(to: Kit.pt(side * (rx * 0.85), ry + 7))
                a.move(to: Kit.pt(side * rx * 0.55, ry + 11)); a.addLine(to: Kit.pt(side * rx * 0.3, ry + 15))
                Kit.softLimb(ctx, a, 2.4, horn, ink)
            }
        case .none: break
        }
        switch s.ears {
        case .long:
            for side in [-1.0, 1.0] {
                ctx.saveGState(); ctx.translateBy(x: side * rx * 0.36, y: ry * 0.7)
                ctx.rotate(by: CGFloat(-side * 0.18 - earSwing * (side > 0 ? 1.2 : 0.8)))
                let L = ry * 1.45 * e
                Kit.paint(ctx, Kit.ellipse(0, L * 0.55, 5.6 * e, L * 0.55), fur, ink, 1.4)
                Kit.fill(ctx, Kit.ellipse(0, L * 0.55, 2.8 * e, L * 0.42), inner)
                if s.extras.contains(.mane) { Kit.fill(ctx, Kit.ellipse(0, L * 1.0, 3.4 * e, L * 0.1), accent) }
                ctx.restoreGState()
            }
        case .side:
            for side in [-1.0, 1.0] {
                ctx.saveGState(); ctx.translateBy(x: side * rx * 0.9, y: ry * 0.35); ctx.rotate(by: CGFloat(side * (-0.25 + earSwing * 0.5)))
                let l = CGMutablePath(); l.move(to: Kit.pt(0, 2.5))
                l.addQuadCurve(to: Kit.pt(side * 12 * e, -1), control: Kit.pt(side * 7 * e, 6 * e)); l.addQuadCurve(to: Kit.pt(0, -3), control: Kit.pt(side * 7 * e, -4 * e))
                Kit.paint(ctx, l, fur, ink, 1.4); Kit.fill(ctx, Kit.ellipse(side * 6 * e, 0.3, 3.5 * e, 1.6 * e), inner)
                ctx.restoreGState()
            }
        case .elephant:
            for side in [-1.0, 1.0] {
                let f = arch(1 - flap, 0, 1) * 0.35
                ctx.saveGState(); ctx.translateBy(x: side * rx * 0.75, y: ry * 0.1); ctx.rotate(by: CGFloat(side * (-0.15 - f - earSwing * 0.3)))
                let ear = Kit.ellipse(side * 9 * e, -2, 11 * e, 14 * e)
                Kit.paint(ctx, ear, fur, ink, 1.5); Kit.fill(ctx, Kit.ellipse(side * 9.5 * e, -2, 7 * e, 10 * e), inner)
                ctx.restoreGState()
            }
        default: break
        }
        if case .pointy = s.ears { pointyEars(ctx, rx, ry, e, tuft: s.extras.contains(.earFluff)) }
        if case .round = s.ears {
            for side in [-1.0, 1.0] {
                let r = ry * 0.42 * e
                Kit.paint(ctx, Kit.ellipse(side * rx * 0.72, ry * 0.72, r, r), fur, ink, 1.4)
                Kit.fill(ctx, Kit.ellipse(side * rx * 0.72, ry * 0.68, r * 0.58, r * 0.58), inner)
            }
        }
        if case .tufts = s.ears {
            for side in [-1.0, 1.0] {
                let tf = CGMutablePath(); tf.move(to: Kit.pt(side * rx * 0.35, ry * 0.8))
                tf.addLine(to: Kit.pt(side * rx * 0.85, ry + 6 * e)); tf.addLine(to: Kit.pt(side * rx * 0.85, ry * 0.4)); tf.closeSubpath()
                Kit.paint(ctx, tf, fur, ink, 1.3)
            }
        }

        // The head itself.
        let fluffyHead = s.extras.contains(.wool)
        let head = Kit.ellipse(0, 0, rx, ry)
        Kit.paint(ctx, head, fur, ink)
        if fluffyHead { Kit.paint(ctx, Kit.fluff(0, ry * 0.62, rx * 0.82, ry * 0.5, 12, 1.3, t * 2, 0.1), belly, ink, 1.3) }
        if s.extras.contains(.shaggy) { Kit.paint(ctx, Kit.fluff(0, ry * 0.55, rx * 0.88, ry * 0.42, 12, 1.5, t * 2, 0.15), accent, ink, 1.3) }
        if s.extras.contains(.mane) && s.ears == .long {
            Kit.paint(ctx, Kit.fluff(0, ry * 0.85, rx * 0.32, ry * 0.3, 8, 1.2, t * 2, 0.15), accent, ink, 1.2)
        }
        if s.extras.contains(.comb) {
            let c = CGMutablePath(); c.move(to: Kit.pt(-8, ry - 2))
            for (i, x) in [-5.0, 0.0, 5.0].enumerated() { c.addQuadCurve(to: Kit.pt(x + 3, ry - 2), control: Kit.pt(x - 0.5, ry + 9 + Double(i % 2) * 3)) }
            c.closeSubpath(); Kit.paint(ctx, c, accent, ink, 1.3)
        }

        if !back {
            ctx.saveGState(); Kit.clip(ctx, head)
            if s.torso.0 <= 0 {
                // Round-bodied (fish): belly and scales live on the head-body.
                Kit.fill(ctx, Kit.ellipse(fx, -ry * 0.55, rx * 0.7, ry * 0.45), belly)
                Kit.fill(ctx, Kit.ellipse(fx + rx * 0.3, -ry * 0.95, rx * 1.1, ry * 0.4), shade)
                if s.extras.contains(.scales) {
                    for r in 0..<2 { for c in -1...1 {
                        let a = CGMutablePath(), cx = Double(c) * 7 + Double(r % 2) * 3.5 + fx, cy = -ry * 0.4 - Double(r) * 6
                        a.addArc(center: Kit.pt(cx, cy), radius: 3.4, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false)
                        Kit.stroke(ctx, a, shade, 1.1)
                    } }
                }
            }
            if s.extras.contains(.mask) {
                for side in [-1.0, 1.0] {
                    ctx.saveGState(); ctx.translateBy(x: fx + side * 8.5, y: s.eye.y); ctx.rotate(by: CGFloat(side * 0.35))
                    Kit.fill(ctx, Kit.ellipse(0, 0, 8.5, 6), accent); ctx.restoreGState()
                }
                let br = CGMutablePath(); br.move(to: Kit.pt(fx, ry)); br.addLine(to: Kit.pt(fx, 4)); Kit.stroke(ctx, br, accent, 3)
            }
            if s.extras.contains(.disc) {
                for side in [-1.0, 1.0] { Kit.fill(ctx, Kit.ellipse(fx + side * 8.5, 0, 10.5, 10), belly) }
            }
            ctx.restoreGState()
            if s.extras.contains(.pouches) {
                for side in [-1.0, 1.0] { Kit.paint(ctx, Kit.ellipse(side * rx * 0.8 + fx, -ry * 0.45, rx * 0.3, ry * 0.27), belly, ink, 1.2) }
            }
            let f = Face(p)
            let skin = s.extras.contains(.mask) ? accent : (s.extras.contains(.disc) ? belly : fur)
            for side in [-1.0, 1.0] { Kit.dotEye(ctx, fx + side * s.eye.dx, s.eye.y, f, s.eye.w, s.eye.h, skin: skin, ink: ink) }
            Kit.blushes(ctx, rx * 0.6, -5, p.blush, 3.2)
            drawMuzzle(ctx, p, f, fx)
        }
        // Floppy ears hang in front of the head's sides.
        if case .floppy = s.ears {
            for side in [-1.0, 1.0] {
                ctx.saveGState(); ctx.translateBy(x: side * rx * 0.78, y: ry * 0.55); ctx.rotate(by: CGFloat(side * (0.12 + earSwing * 0.8)))
                let l = CGMutablePath(); l.move(to: Kit.pt(-side * 3, 2))
                l.addQuadCurve(to: Kit.pt(side * 3, -15 * e), control: Kit.pt(side * 9 * e, -2))
                l.addQuadCurve(to: Kit.pt(-side * 3, 2), control: Kit.pt(-side * 4, -12 * e))
                Kit.paint(ctx, l, accent, ink, 1.4)
                ctx.restoreGState()
            }
        }
        let crown = ry - 0.5 + (s.extras.contains(.wool) ? 3 : 0)
        if !Hats.coversSprout(hat) { Kit.miniSprout(ctx, 0, crown, p.sproutBend + p.headTilt * 0.4, 0.85) }
        Hats.draw(hat, in: ctx, halfWidth: rx * 0.85, top: crown, sprout: p.sproutBend + p.headTilt * 0.4)
        Props.headphones(ctx, halfWidth: rx + 1, cupY: 0, top: ry + 5, alpha: p.headphones)
    }

    private func pointyEars(_ ctx: CGContext, _ rx: Double, _ ry: Double, _ e: Double, tuft: Bool) {
        for side in [-1.0, 1.0] {
            ctx.saveGState(); ctx.translateBy(x: side * rx * 0.58, y: ry * 0.62); ctx.rotate(by: CGFloat(side * -0.32 - ear.x * 0.05 * side))
            let ear = CGMutablePath(); ear.move(to: Kit.pt(-6 * e, 0)); ear.addQuadCurve(to: Kit.pt(0, 14 * e), control: Kit.pt(-4 * e, 9 * e))
            ear.addQuadCurve(to: Kit.pt(6 * e, 0), control: Kit.pt(4 * e, 9 * e)); ear.closeSubpath()
            Kit.paint(ctx, ear, fur, ink, 1.4)
            Kit.fill(ctx, Kit.ellipse(0, 5 * e, 2.6 * e, 4.4 * e), inner)
            if tuft {
                let tf = CGMutablePath(); tf.move(to: Kit.pt(-1, 13 * e)); tf.addLine(to: Kit.pt(0, 18 * e)); tf.addLine(to: Kit.pt(1.5, 13 * e))
                Kit.stroke(ctx, tf, ink, 1.6)
            }
            ctx.restoreGState()
        }
    }

    private func drawMuzzle(_ ctx: CGContext, _ p: Pose, _ f: Face, _ fx: Double) {
        let o = clamp(p.mouthOpen, 0, 1)
        switch s.muzzle {
        case .none: Kit.wMouth(ctx, fx, -7, f, ink, 0.9)
        case .snout:
            Kit.fill(ctx, Kit.ellipse(fx, -7, 9.5, 6.8), snoutC)
            Kit.fill(ctx, Kit.ellipse(fx, -4, 3.2, 2.3), nose)
            Kit.wMouth(ctx, fx, -8, f, ink, 0.85)
            if s.wagFast && o > 0.15 { Kit.paint(ctx, Kit.ellipse(fx + 1, -12.5, 2.2, 3), .hex("ee7d82"), ink, 1) }   // dog tongue
        case .wide:
            Kit.paint(ctx, Kit.ellipse(fx, -8.5, 13, 8), snoutC, ink, 1.2)
            for side in [-1.0, 1.0] { Kit.fill(ctx, Kit.ellipse(fx + side * 4.5, -6.5, 1.5, 2), nose) }
            Kit.wMouth(ctx, fx, -11.5, f, ink, 0.85)
        case .koala:
            Kit.fill(ctx, Kit.ellipse(fx, -3.5, 5, 6.5), nose)
            Kit.fill(ctx, Kit.ellipse(fx - 1.5, -1, 1.4, 2), .hex("ffffff", alpha: 0.5))
            Kit.wMouth(ctx, fx, -11.5, f, ink, 0.8)
        case .cat:
            let n = CGMutablePath(); n.move(to: Kit.pt(fx - 2.2, -3)); n.addLine(to: Kit.pt(fx + 2.2, -3)); n.addLine(to: Kit.pt(fx, -5)); n.closeSubpath()
            Kit.paint(ctx, n, inner, ink, 1)
            Kit.wMouth(ctx, fx, -5.5, f, ink, 0.85)
        case .beak, .owl:
            let w = s.muzzle == .owl ? 2.6 : 3.4, top = CGMutablePath()
            top.move(to: Kit.pt(fx - w, -2.5)); top.addLine(to: Kit.pt(fx + w, -2.5)); top.addLine(to: Kit.pt(fx, -8 - (s.muzzle == .owl ? 1 : 0))); top.closeSubpath()
            if o > 0.1 {
                let low = CGMutablePath(); low.move(to: Kit.pt(fx - w * 0.8, -4 - o * 3)); low.addLine(to: Kit.pt(fx + w * 0.8, -4 - o * 3)); low.addLine(to: Kit.pt(fx, -8 - o * 4)); low.closeSubpath()
                Kit.paint(ctx, low, beakC, ink, 1.1)
            }
            Kit.paint(ctx, top, beakC, ink, 1.2)
            if s.extras.contains(.comb) { Kit.paint(ctx, Kit.ellipse(fx + 1.5, -11, 2.2, 3.2), accent, ink, 1.1) }   // wattle
        case .bill:
            if o > 0.1 { Kit.paint(ctx, CGPath(roundedRect: CGRect(x: fx - 6, y: -11 - o * 3, width: 12, height: 4), cornerWidth: 2, cornerHeight: 2, transform: nil), beakC, ink, 1.1) }
            Kit.paint(ctx, CGPath(roundedRect: CGRect(x: fx - 7.5, y: -9, width: 15, height: 6), cornerWidth: 3, cornerHeight: 3, transform: nil), beakC, ink, 1.3)
            for side in [-1.0, 1.0] { Kit.fill(ctx, Kit.ellipse(fx + side * 2.5, -4.5, 0.8, 0.6), ink) }
        case .trunk:
            Kit.wMouth(ctx, fx + 8, -10, f, ink, 0.7)
            if s.extras.contains(.tusks) {
                for side in [-1.0, 1.0] {
                    let tk = CGMutablePath(); tk.move(to: Kit.pt(fx + side * 5, -8)); tk.addQuadCurve(to: Kit.pt(fx + side * 7, -15), control: Kit.pt(fx + side * 4, -13))
                    Kit.softLimb(ctx, tk, 2.2, horn, ink)
                }
            }
            let sw = clamp(trunk.x, -1, 1), tr = CGMutablePath()
            tr.move(to: Kit.pt(fx, -2))
            tr.addQuadCurve(to: Kit.pt(fx + sw * 6, -18), control: Kit.pt(fx - sw * 3, -12))
            tr.addQuadCurve(to: Kit.pt(fx + sw * 6 + 5 + o * 3, -16 + o * 4), control: Kit.pt(fx + sw * 6 + 1, -23))
            Kit.softLimb(ctx, tr, 6.5, fur, ink)
            for y in [-7.0, -11.0] { let w = CGMutablePath(); w.move(to: Kit.pt(fx - 2.5 - sw, y)); w.addLine(to: Kit.pt(fx + 2.5 - sw, y)); Kit.stroke(ctx, w, shade, 1) }
        }
        if s.extras.contains(.whiskers) {
            for side in [-1.0, 1.0] {
                for (i, dy) in [-0.5, 1.5].enumerated() {
                    let w = CGMutablePath(); w.move(to: Kit.pt(fx + side * 6, -5 - Double(i)))
                    w.addLine(to: Kit.pt(fx + side * 14, -5 + dy)); Kit.stroke(ctx, w, ink, 0.8)
                }
            }
        }
    }

    // MARK: Geometry

    private var top: Double { s.headY + s.headR.1 }
    public func hitTest(_ u: Vec2, pose p: Pose) -> Bool {
        let base = p.rootY - 9 * p.sit, cy = base + top / 2, hw = max(s.torso.0, s.headR.0) + 10
        let dx = (u.x - p.rootX) / hw, dy = (u.y - cy) / (top / 2 + 6)
        return dx * dx + dy * dy <= 1
    }
    public func anchor(_ a: ParticleSpawn.Anchor, pose p: Pose) -> Vec2? {
        let y = p.rootY - 9 * p.sit + s.headY
        return a == .mouth ? Vec2(p.rootX + 2, y - 9) : (a == .head ? Vec2(p.rootX + 12, y + s.headR.1 + 8) : nil)
    }
    public func face(pose p: Pose) -> Vec2 { Vec2(p.rootX, p.rootY - 9 * p.sit + s.headY) }
    public func contentBounds(pose p: Pose) -> CGRect {
        CGRect(x: p.rootX - 85, y: -6, width: 170, height: max(p.rootY, 0) + top + 40)
    }
}
