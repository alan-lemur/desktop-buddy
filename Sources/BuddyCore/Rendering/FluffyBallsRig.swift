import CoreGraphics
import Foundation

/// Three little creatures that live together: Mochi (calm, cream), Puff (energetic,
/// coral) and Bun (mischievous, blue). Each has its own body, physics, face and
/// habits. A small choreographer turns the shared behavior state into group
/// activities: stacking (and collapsing), bumping, chasing, cuddling, squabbling
/// over the top spot, sleeping in a pile, and dancing in formation.
///
/// Physics: gravity, ground bounce, circle–circle collisions with restitution,
/// leapfrogging over a friend in the way. Climbing uses a shaped hop arc and then
/// "perches" with a spring to whoever is underneath (round things don't balance
/// on their own); releasing a perch hands control back to free physics.
public final class FluffyBallsRig: CharacterRig {
    final class Ball {
        let name: String, fill: CGColor, shade: CGColor, r: Double, energy: Double, calm: Double, mischief: Double, home: Double, i: Int
        var x: Double, y: Double, vx = 0.0, vy = 0.0, sq = 0.0, sqv = 0.0, roll = 0.0, z = 0.0, tx: Double, ty: Double?
        var hopCd = 0.0, sprout = Spring(120, 6), lookX = 0.0, lookY = 0.0, blinkAt: Double, blinkT = 9.0
        var happy = 0.0, wide = 0.0, mouth = 0.0, closed = false, strain = 0.0, grounded = true, collide = true
        var gy = 0.0, load = 0.0, bob = 0.0
        var arc: (x0: Double, y0: Double, on: [Int], t0: Double, dur: Double)?
        var hold: (on: [Int], dx: Double)?
        init(_ name: String, _ fill: String, _ shade: CGColor, r: Double, energy: Double, calm: Double, mischief: Double, home: Double, i: Int) {
            self.name = name; self.fill = .hex(fill); self.shade = shade; self.r = r; self.energy = energy; self.calm = calm
            self.mischief = mischief; self.home = home; self.i = i; x = home; y = r; tx = home; blinkAt = 1 + Double(i) * 1.3
        }
    }

    struct Task {
        var type: String, start: Double
        var a = 0, b = 0, phase = "", hold = 0.0, dur = 0.0, t0 = 0.0, next = 0.0, who = 1, dir = 0.0, collapsed = false
    }

    private let ink = CGColor.hex("5a4846"), G = 900.0
    private(set) var balls: [Ball]
    private var rng = SeededRandom(seed: UInt64.random(in: 1...UInt64.max))
    private var t = 0.0, state: BuddyState?, prevState: BuddyState?, task: Task?, nextTask = 3.0
    private var lastBeat = -1, danceMove = "", segIdx = -99, anchorPrev: Double?, bounds = (-120.0, 120.0)
    private var pending: [(Double, () -> Void)] = []
    private var lastHopPhase = 1.0
    private var headphones = 0.0
    private var hat: Hat?
    public private(set) var motion = 0.0

    public init() {
        balls = [
            Ball("Mochi", "f6e3cc", .hex("d6b28c", alpha: 0.45), r: 22, energy: 0.45, calm: 0.9, mischief: 0.15, home: -45, i: 0),
            Ball("Puff", "f3a58f", .hex("d66e56", alpha: 0.4), r: 23, energy: 1.0, calm: 0.3, mischief: 0.4, home: 0, i: 1),
            Ball("Bun", "aac4eb", .hex("6888c4", alpha: 0.4), r: 21, energy: 0.75, calm: 0.5, mischief: 1.0, home: 45, i: 2),
        ]
        for b in balls { b.hopCd = rng.range(0, 1) }
    }

    // MARK: Helpers

    private func pick(_ w: [Double]) -> Int {
        var x = rng.unit() * w.reduce(0, +)
        for (i, v) in w.enumerated() { x -= v; if x <= 0 { return i } }
        return w.count - 1
    }
    private func others(_ i: Int) -> [Int] { [0, 1, 2].filter { $0 != i } }
    private func hop(_ b: Ball, _ power: Double) {
        guard b.grounded, b.hold == nil, b.arc == nil else { return }
        b.vy = power; b.sqv -= power * 0.012; b.grounded = false
    }
    private func perch(_ b: Ball, _ on: [Int]) -> Vec2 {
        if on.count == 1 { let a = balls[on[0]]; return Vec2(a.x + (b.hold?.dx ?? 0), a.y + a.r * (1 - a.sq) + b.r - 3) }
        let a = balls[on[0]], c = balls[on[1]], half = abs(a.x - c.x) / 2, d = a.r + b.r - 3
        return Vec2((a.x + c.x) / 2, max(a.y, c.y) + sqrt(max(d * d - half * half, 40)))
    }
    private func climb(_ b: Ball, _ on: [Int], _ dur: Double = 0.55) {
        if b.arc != nil { return }
        if let h = b.hold, h.on == on { return }
        b.hold = nil; b.arc = (b.x, b.y, on, t, dur); b.sqv -= 3; b.collide = false; b.grounded = false; b.happy = max(b.happy, 0.5)
    }
    private func release(_ b: Ball, _ vx: Double = 0, _ vy: Double = 0) {
        guard b.hold != nil || b.arc != nil else { return }
        b.hold = nil; b.arc = nil; b.vx = vx; b.vy = vy; b.grounded = false; b.collide = true; b.ty = nil
    }
    private func releaseAll() { for b in balls { release(b, b.vx * 0.3, 40) } }
    private func endTask() { task = nil; nextTask = t + rng.range(2.5, 6); for b in balls { b.strain = 0; b.mouth = 0 } }

    // MARK: States

    private func enter(_ st: BuddyState, _ info: RigInfo) {
        task = nil; nextTask = t + rng.range(1.5, 4)
        let piled: Set<BuddyState> = [.sit, .sleep]
        if !(piled.contains(st) && prevState.map { piled.contains($0) } == true) { releaseAll() }
        prevState = st
        for b in balls { b.ty = nil; b.collide = b.hold == nil && b.arc == nil; b.z = 0 }
        if st == .surprise {
            for b in balls { b.wide = 1; hop(b, 240 + 120 * b.energy); b.vx += ((info.look?.x ?? 0) > 0 ? -1 : 1) * rng.range(30, 90) }
        }
        if st == .happy { for (i, b) in balls.enumerated() { pending.append((t + Double(i) * 0.14, { [unowned self] in self.hop(b, 230 + 90 * b.energy) })) } }
    }

    private func freePlay() {
        let B = balls
        if task == nil, t >= nextTask {
            let roll = rng.unit()
            if roll < 0.24 {
                let c = pick(B.map { $0.energy + $0.mischief }), o = others(c)
                task = Task(type: "stack", start: t, a: c, b: o[rng.chance(0.5) ? 0 : 1], phase: "approach", hold: rng.range(4, 8))
            } else if roll < 0.4 {
                let a = pick(B.map { $0.mischief + 0.2 }), o = others(a)
                task = Task(type: "bump", start: t, a: a, b: o[rng.chance(0.5) ? 0 : 1], phase: "run")
            } else if roll < 0.54 {
                task = Task(type: "chase", start: t, a: 2, b: rng.chance(0.7) ? 1 : 0, dur: rng.range(3.5, 5.5))
            } else if roll < 0.68 { task = Task(type: "cuddle", start: t, dur: rng.range(4, 7)) }
            else if roll < 0.8 { task = Task(type: "fight", start: t, dur: rng.range(5, 7), next: t + 0.4, who: 1) }
            else { task = Task(type: "wander", start: t, dur: rng.range(3, 5)) }
        }
        for b in B {
            if b.hold == nil && b.arc == nil { b.tx = b.home + sin(t * (0.3 + b.energy * 0.4) + Double(b.i) * 2) * 4 * b.energy }
            b.happy = approach(b.happy, 0, rate: 1, dt: 1.0 / 30)
        }
        guard var k = task else { return }
        let el = t - k.start
        switch k.type {
        case "wander":
            for b in B { b.tx = b.home + sin(k.start + Double(b.i) * 3) * 20 }
            if el > k.dur { endTask(); return }
        case "cuddle":
            for (i, b) in B.enumerated() { b.tx = Double(i - 1) * 33; b.happy = 1 }
            if el > k.dur { endTask(); return }
        case "stack":
            let c = B[k.a], base = B[k.b]
            if k.phase == "approach" {
                c.tx = base.x + (c.x < base.x ? -40 : 40); base.tx = base.x
                if abs(c.x - c.tx) < 8 && c.grounded { climb(c, [base.i]); k.phase = "on"; k.t0 = t }
            } else if k.phase == "on" {
                let held = t - k.t0, wob = min(1, held / k.hold) * (0.3 + c.mischief * 0.7)
                if c.hold != nil { c.hold!.dx = sin(t * 3.1) * 5 * wob }
                base.tx = base.x; base.strain = 0.6; c.happy = 0.8
                if held > k.hold {
                    let side: Double = rng.chance(0.5) ? -1 : 1
                    if rng.chance(0.55) { release(c, side * 170, 140); c.wide = 1; base.wide = 0.7; c.tx = c.x + side * 50; k.collapsed = true }
                    else { release(c, side * 90, 220); c.tx = c.home }
                    k.phase = "fall"; k.t0 = t
                }
            } else if k.phase == "fall" {
                if k.collapsed { c.tx = c.x }
                if t - k.t0 > 1.5 { endTask(); return }
            }
            if el > 18 { release(c, 0, 100); endTask(); return }
        case "bump":
            let a = B[k.a], b = B[k.b]
            if k.phase == "run" {
                a.tx = b.x; a.vx += (b.x > a.x ? 1 : -1) * 20; a.mouth = 0.3
                if abs(a.x - b.x) < a.r + b.r + 2 { k.phase = "roll"; k.t0 = t; b.wide = 0.8 }
            } else { a.tx = a.x; b.tx = b.x; if t - k.t0 > 1.6 { endTask(); return } }
            if el > 6 { endTask(); return }
        case "chase":
            let ru = B[k.a], ch = B[k.b]
            if el < 0.6 { ru.tx = ch.x + (ru.x > ch.x ? 20 : -20); ru.happy = 1 }
            else {
                if k.dir == 0 { k.dir = ru.x > ch.x ? 1 : -1 }
                if ru.x > bounds.1 - 30 { k.dir = -1 }; if ru.x < bounds.0 + 30 { k.dir = 1 }
                ru.tx = ru.x + k.dir * 60; ch.tx = ru.x; ru.happy = 1; ch.wide = 0.3; ch.mouth = 0.4
            }
            if el > k.dur { endTask(); return }
        case "fight":
            let base = B[0], a = B[1], b = B[2]
            base.tx = base.x; base.strain = 0.5
            for q in [a, b] { if q.hold == nil && q.arc == nil && q.grounded { q.tx = base.x + (q === a ? -42 : 42) }; q.mouth = 0.35 }
            if t >= k.next {
                let who = k.who == 1 ? a : b, other = who === a ? b : a
                if who.hold == nil && who.arc == nil && who.grounded {
                    climb(who, [0], 0.5)
                    if other.hold != nil {
                        pending.append((t + 0.45, { [unowned self] in self.release(other, (other === a ? -1 : 1) * 160, 160); other.wide = 0.8 }))
                    }
                }
                k.who = k.who == 1 ? 2 : 1; k.next = t + rng.range(1.1, 1.8)
            }
            if el > k.dur {
                for q in [a, b] where q.hold != nil { release(q, (q === a ? -1 : 1) * 150, 150) }
                base.wide = 0.5; endTask(); return
            }
        default: break
        }
        task = k
    }

    private func choreograph(_ info: RigInfo) {
        let st = info.state, B = balls
        for b in B { b.closed = false; b.strain = approach(b.strain, 0, rate: 2, dt: 1.0 / 30); b.bob = 0 }
        if st == .idle || st == .lookAround || st == .walk {
            freePlay()
            if st == .lookAround { for (i, b) in B.enumerated() { b.lookX = sin(t * 1.3 + Double(i) * 2.1) * 0.9 } }
            return
        }
        if task != nil { releaseAll(); task = nil }
        func pile() {
            B[0].tx = -21.5; B[2].tx = 20.5
            let top = B[1]
            if top.hold == nil && top.arc == nil {
                if abs(B[0].x + 21.5) < 6 && abs(B[2].x - 20.5) < 6 && top.grounded { climb(top, [0, 2], 0.6) }
                else { top.tx = top.x < 0 ? -62 : 62 }
            }
        }
        switch st {
        case .sit: pile(); for b in B { b.happy = 0.45 }
        case .sleep: pile(); for (i, b) in B.enumerated() { b.closed = true; b.happy = 0; b.gy = 0.03 * sin(t * 1.4 + Double(i) * 2) }
        case .stretch, .yawn:
            for (i, b) in B.enumerated() {
                let s = arch(info.elapsed - Double(i) * 0.35, 0.1, 1.6)
                b.gy = -0.22 * s; b.mouth = st == .yawn ? 0.9 * s : 0.2 * s; b.closed = s > 0.3; b.tx = b.home
            }
        case .listen, .popcorn:
            for (i, b) in B.enumerated() { b.tx = Double(i - 1) * 36 }
            if st == .popcorn {
                let turn = Int(info.elapsed / 2.2) % 3, b = B[turn], ph = info.elapsed.truncatingRemainder(dividingBy: 2.2)
                b.tx = Double(turn - 1) * 16; b.mouth = ph > 0.8 && ph < 1.8 ? 0.18 * (0.5 + 0.5 * sin(t * 15)) : 0
            } else {
                for (i, b) in B.enumerated() where fract(t * 0.3 + Double(i) * 0.33) < 0.02 { b.sqv += 0.8 }
            }
        case .curious:
            let dir: Double = (info.look?.x ?? 1) >= 0 ? 1 : -1
            B[2].tx = B[2].home + dir * 26; B[2].happy = 0.5; B[0].tx = B[0].home - dir * 18; B[1].tx = B[1].home
            if B[1].grounded && rng.chance(0.02) { hop(B[1], 150) }
        case .happy: for b in B { b.happy = 1; b.tx = b.home }
        case .surprise: for b in B { b.tx = b.x }
        case .carried:
            let sw = clamp(-info.dragVelocity / 900, -0.6, 0.6)
            for (i, b) in B.enumerated() {
                let depth = Double([2, 1, 0][i])
                b.collide = false; b.tx = sw * (2 - depth) * 16 + sin(t * 3 + Double(i)) * 1.5; b.ty = 22 + depth * 38; b.wide = 0.3
            }
        case .land: for b in B { b.ty = nil; b.collide = true }
        case .dance: dance(info)
        case .timer:
            // Puff carries the clock on its head; the other two bounce on the seconds,
            // higher as time runs out.
            let cue = info.timer, u = cue?.urgency ?? 0
            for b in B { b.tx = b.home * 0.9; b.happy = 0.3 + 0.6 * u; b.wide = max(b.wide, 0.4 * u) }
            if let ph = cue?.hopPhase {
                if ph < lastHopPhase { for b in [B[0], B[2]] { hop(b, 110 + 170 * u + 40 * b.energy) } }
                lastHopPhase = ph
            } else { lastHopPhase = 1 }
        case .work, .study:
            // Huddled round the laptop / book, eyes down; the one in the middle does the typing.
            B[0].tx = -36; B[1].tx = 0; B[2].tx = 36
            for (i, b) in B.enumerated() {
                b.lookY = -0.65; b.lookX = clamp(-b.x / 30, -1, 1); b.happy = 0.3; b.mouth = 0
                if st == .work, i == 1 { b.bob = 0.03 * max(0, sin(t * 23)) }
            }
        case .eat:
            // Gather round the snack and take turns nibbling.
            let (_, fav, refuse) = EatClip.decode(info.variant), e = info.elapsed
            B[0].tx = -34; B[1].tx = 0; B[2].tx = 34
            for (i, b) in B.enumerated() {
                b.lookY = -0.6; b.lookX = clamp(-b.x / 30, -1, 1)
                if refuse { b.happy = 0.2; b.mouth = 0; continue }
                let turn = Int(e / 0.8) % 3 == i && e > 0.9 && e < 3.3
                b.mouth = turn ? 0.2 * (0.5 + 0.5 * sin(t * 18)) : 0
                b.happy = e > 3.3 ? 1 : (fav ? 0.8 : 0.5)
                if e > 3.4, e < 3.5, fav { hop(b, 200 + 60 * b.energy) }
            }
        case .alarm:
            for b in B {
                b.happy = 1; b.tx = b.home * 1.1; b.mouth = 0.35
                if b.grounded, b.i != 1 || info.elapsed > 0.2 { hop(b, b.i == 1 ? 200 : 250 + 70 * b.energy) }
            }
        default: break
        }
    }

    private func dance(_ info: RigInfo) {
        let B = balls, beat = info.beatPhase, seg = Int(floor(beat / 8)), k = info.intensity, e = info.energy
        if seg != segIdx {
            segIdx = seg
            let moves = ["sync", "wave", "circle", "stack", "chaos"]
            var m = moves[Int((hashNoise(seg, 13) + 1) / 2 * Double(moves.count) * 0.999)]
            if m == danceMove { m = moves[(moves.firstIndex(of: m)! + 1) % moves.count] }
            if m == "stack" && e < 0.35 { m = "wave" }
            if danceMove == "stack" && m != "stack" { for (i, b) in B.enumerated() { release(b, Double(i - 1) * 120, 200) } }
            danceMove = m
        }
        let m = danceMove, beatIdx = Int(floor(beat)), crossed = beatIdx != lastBeat
        lastBeat = beatIdx
        for b in B {
            b.happy = 0.5 + 0.5 * max(0, sin(beat * 0.7 + Double(b.i)))
            if b.hold == nil && b.arc == nil { b.collide = m != "circle" }
            if m != "circle" { b.z = approach(b.z, 0, rate: 4, dt: 1.0 / 30) }
        }
        func power(_ b: Ball) -> Double { (150 + 110 * b.energy) * (0.6 + 0.6 * e) * k }
        switch m {
        case "sync", "wave":
            for b in B { b.tx = b.home * 0.9 + sin(.pi * beat / 2) * 6 }
            for (i, b) in B.enumerated() {
                let off = m == "wave" ? Double(i) / 3 : 0, f = fract(beat - off), pf = fract(beat - off - info.dt * info.bpm / 60)
                if f < pf { hop(b, power(b)) }
            }
        case "circle":
            for (i, b) in B.enumerated() { let a = 2 * .pi * beat / 8 + Double(i) * 2 * .pi / 3; b.tx = cos(a) * 44; b.z = sin(a) }
            if crossed { for b in B { hop(b, power(b) * 0.6) } }
        case "stack":
            let base = B[0], mid = B[2], top = B[1]
            base.tx = 0
            if mid.hold == nil && mid.arc == nil {
                if abs(mid.x - base.x) < 56 && mid.grounded { climb(mid, [0]) } else { mid.tx = base.x + (mid.x < base.x ? -46 : 46) }
            } else if mid.hold != nil && top.hold == nil && top.arc == nil {
                if abs(top.x - base.x) < 60 && top.grounded { climb(top, [2], 0.7) } else { top.tx = base.x + (top.x < base.x ? -50 : 50) }
            }
            let pulse = beatPulse(beat, sharpness: 5)
            base.gy = 0.12 * pulse * k
            if mid.hold != nil { mid.bob = 3 * pulse * k; mid.hold!.dx = sin(.pi * beat) * 3 }
            if top.hold != nil { top.bob = 5 * pulse * k; top.hold!.dx = -sin(.pi * beat) * 4 }
        default:
            if crossed {
                for b in B where rng.chance(0.55 + 0.3 * b.energy) {
                    b.tx = clamp(b.home + rng.range(-30, 30), bounds.0 + 20, bounds.1 - 20); hop(b, power(b) * rng.range(0.7, 1.2))
                }
            }
        }
    }

    // MARK: Physics

    private func physics(_ dt: Double) {
        let B = balls
        var t0 = 0.0
        while t0 < dt - 1e-9 {
            let h = min(1.0 / 120, dt - t0)
            for b in B {
                b.hopCd -= h; b.load = max(0, b.load - h)
                if let a = b.arc {
                    let u = clamp((t + t0 - a.t0) / a.dur, 0, 1), end = perch(b, a.on), e = smoothstep(u)
                    let nx = lerp(a.x0, end.x, e), ny = lerp(a.y0, end.y, u) + sin(.pi * u) * 26
                    b.vx = (nx - b.x) / h; b.vy = (ny - b.y) / h; b.x = nx; b.y = ny
                    if u >= 1 { b.hold = (a.on, 0); b.arc = nil; b.sqv += 4; for j in a.on { B[j].sqv += 3 } }
                    continue
                }
                if let hold = b.hold {
                    var end = perch(b, hold.on); end.y += b.bob
                    b.vx += (400 * (end.x - b.x) - 28 * b.vx) * h; b.vy += (400 * (end.y - b.y) - 28 * b.vy) * h
                    b.x += b.vx * h; b.y += b.vy * h; b.grounded = true
                    for j in hold.on { B[j].load = 0.15; B[j].strain = max(B[j].strain, 0.45) }
                    continue
                }
                if let ty = b.ty {
                    b.vx += (90 * (b.tx - b.x) - 9 * b.vx) * h; b.vy += (90 * (ty - b.y) - 9 * b.vy) * h
                } else {
                    b.vy -= G * h
                    let loaded = b.load > 0, move = b.tx - b.x, dir: Double = move >= 0 ? 1 : -1
                    let speed = (55 + 70 * b.energy) * (loaded ? 0.25 : 1), want = clamp(move * 3, -speed, speed)
                    let blocker = (!loaded && b.grounded && b.collide && abs(move) > 18 && b.hopCd <= 0) ? B.first { o in
                        o !== b && o.collide && o.hold == nil && (o.x - b.x) * dir > 0 && abs(o.x - b.x) < b.r + o.r + 8
                            && abs(o.y - b.y) < 12 && abs(move) > abs(o.x - b.x)
                    } : nil
                    if let o = blocker {   // leapfrog over a friend in the way
                        b.vy = sqrt(2 * G * (2 * o.r + 16)); b.vx = dir * 140; b.grounded = false; b.hopCd = 0.7; b.happy = max(b.happy, 0.6)
                    } else if b.grounded {
                        b.vx += (want - b.vx) * min(1, 6 * h)
                        if !loaded && abs(move) > 9 && b.hopCd <= 0 { b.vy = 70 + 40 * b.energy; b.grounded = false; b.hopCd = 0.32 - 0.12 * b.energy }
                    } else { b.vx += (want - b.vx) * min(1, 0.8 * h) }
                }
                b.x += b.vx * h; b.y += b.vy * h
                if b.y < b.r {
                    if b.vy < -120 { b.sqv += -b.vy * 0.006 }
                    b.y = b.r; b.vy = b.vy < -160 ? -b.vy * 0.22 : 0; b.grounded = b.vy == 0
                }
                if b.x < bounds.0 + b.r { b.x = bounds.0 + b.r; b.vx = abs(b.vx) * 0.4 }
                if b.x > bounds.1 - b.r { b.x = bounds.1 - b.r; b.vx = -abs(b.vx) * 0.4 }
            }
            for i in 0..<3 {
                for j in (i + 1)..<3 {
                    let a = B[i], b = B[j]
                    guard a.collide && b.collide else { continue }
                    var dx = b.x - a.x, dy = b.y - a.y
                    let d = max(hypot(dx, dy), 1e-6), minD = a.r + b.r - 2
                    guard d < minD else { continue }
                    dx /= d; dy /= d
                    let ma = a.r * a.r, mb = b.r * b.r, push = minD - d
                    a.x -= dx * push * mb / (ma + mb); a.y -= dy * push * mb / (ma + mb)
                    b.x += dx * push * ma / (ma + mb); b.y += dy * push * ma / (ma + mb)
                    let rv = (b.vx - a.vx) * dx + (b.vy - a.vy) * dy
                    if rv < 0 {
                        let imp = -(rv < -120 ? 1.35 : 1.0) * rv / (1 / ma + 1 / mb)
                        a.vx -= imp * dx / ma; a.vy -= imp * dy / ma; b.vx += imp * dx / mb; b.vy += imp * dy / mb
                    }
                    if dy > 0.6 && b.vy <= 0 { b.grounded = true } else if dy < -0.6 && a.vy <= 0 { a.grounded = true }
                }
            }
            t0 += h
        }
        var m = 0.0
        for b in B {
            let weight = b.load > 0 ? 0.12 : 0
            b.sqv += (160 * (weight + b.gy - b.sq) - 9 * b.sqv) * dt; b.sq = clamp(b.sq + b.sqv * dt, -0.3, 0.35)
            b.gy = approach(b.gy, 0, rate: 3, dt: dt)
            let rolling = b.hold == nil && b.grounded && abs(b.vx) > 120
            b.roll = rolling ? b.roll - b.vx / b.r * dt : approach(b.roll, (b.roll / (2 * .pi)).rounded() * 2 * .pi, rate: 5, dt: dt)
            b.sprout.step(clamp(-b.vx * 0.003, -0.6, 0.6), force: -clamp(b.vy, -400, 400) * 0.02, dt: dt)
            if b.hold == nil && b.arc == nil && b.y < b.r + 1 && !b.collide && state != .carried && danceMove != "circle" { b.collide = true }
            m = max(m, (abs(b.vx) + abs(b.vy)) * dt + abs(b.sqv) * dt * b.r + abs(b.sprout.v) * dt * 10)
        }
        motion = m
    }

    // MARK: CharacterRig

    public func update(dt: Double, pose: Pose, info: RigInfo) -> Pose {
        t += dt
        if hat?.id != info.hat { hat = Hats.find(info.hat) }
        if let ax = info.anchorX {
            if let prev = anchorPrev, abs(ax - prev) < 200 {
                let d = ax - prev
                for b in balls {
                    if b.hold == nil { b.x -= d; b.tx -= d }
                    if b.arc != nil { b.arc!.x0 -= d }
                }
            }
            anchorPrev = ax
        }
        bounds = (-max(info.roomLeft, 60), max(info.roomRight, 60))
        let due = pending.filter { $0.0 <= t }; pending.removeAll { $0.0 <= t }; due.forEach { $0.1() }
        if info.state != state { state = info.state; enter(info.state, info) }
        choreograph(info)
        physics(min(dt, 0.05))
        for b in balls {
            if t > b.blinkAt { b.blinkT = 0; b.blinkAt = t + rng.range(2, 5.5) }
            b.blinkT += dt; b.wide = approach(b.wide, 0, rate: 1.6, dt: dt)
            var tx = info.look?.x ?? sin(t * 0.4 + Double(b.i) * 2) * 0.4, ty = info.look?.y ?? 0
            if info.look == nil && b.mischief > 0.9 {   // Bun keeps an eye on the others
                let o = balls[Int(t / 3) % 2]; tx = clamp((o.x - b.x) / 40, -1, 1); ty = clamp((o.y - b.y) / 60, -1, 1)
            }
            b.lookX = approach(b.lookX, tx, rate: 5, dt: dt); b.lookY = approach(b.lookY, ty, rate: 5, dt: dt)
        }
        return pose
    }

    private func face(of b: Ball) -> Face {
        var f = Face()
        let blink = b.blinkT < 0.16 ? 1 - sin(b.blinkT / 0.16 * .pi) : 1
        f.eyeOpen = b.closed ? 0 : blink * (1 - 0.35 * b.strain) * (b.calm > 0.8 ? 0.9 : 1)
        f.eyeHappy = b.happy > 0.6 && !b.closed ? 1 : 0; f.eyeWide = b.wide; f.pupilX = b.lookX; f.pupilY = b.lookY
        f.mouthOpen = b.mouth; f.mouthSmile = 0.3 + 0.5 * b.happy - 0.6 * b.strain; f.blush = b.happy
        return f
    }

    private func drawBall(_ ctx: CGContext, _ b: Ball) {
        let rx = b.r * (1 + 0.5 * b.sq), ry = b.r * (1 - b.sq), cy = b.y - b.r * b.sq, depth = 1 - 0.07 * b.z
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.translateBy(x: b.x, y: cy); ctx.scaleBy(x: depth, y: depth); ctx.rotate(by: b.roll)
        let body = Kit.fluff(0, 0, rx, ry, 20, 0.95, t * 4 + Double(b.i) * 3, 0.12 + min(0.4, abs(b.sqv) * 0.04))
        Kit.paint(ctx, body, b.fill, ink, 1.5)
        ctx.saveGState(); Kit.clip(ctx, body); Kit.fill(ctx, Kit.ellipse(b.lookX * 2, -ry * 0.75, rx * 1.1, ry * 0.55), b.shade); ctx.restoreGState()
        let f = face(of: b), fx = b.lookX * 3.5, fy = b.lookY * 2 + 1
        Kit.blushes(ctx, 12, fy - 4, f.blush, 3.6)
        for s in [-1.0, 1.0] { Kit.dotEye(ctx, fx + s * 7, fy + 2, f, 4.4, 5.6, skin: b.fill, ink: ink) }
        if b.mischief > 0.9 && b.mouth < 0.08 && b.happy < 0.6 {   // Bun's sly half-smile
            let m = CGMutablePath(); m.move(to: Kit.pt(fx - 3, fy - 4.5)); m.addQuadCurve(to: Kit.pt(fx + 3.6, fy - 3.4), control: Kit.pt(fx + 0.5, fy - 6.4))
            Kit.stroke(ctx, m, ink, 1.3)
        } else { Kit.wMouth(ctx, fx, fy - 4.5, f, ink, 0.9) }
        if !Hats.coversSprout(hat) { Kit.miniSprout(ctx, 0, ry - 1, b.sprout.x, 0.78) }
        Hats.draw(hat, in: ctx, halfWidth: rx * 0.8, top: ry - 1.5, sprout: b.sprout.x)
        Props.headphones(ctx, halfWidth: rx + 1, cupY: 1, top: ry + 3, alpha: headphones, scale: 0.85)
    }

    public func draw(pose: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        Kit.begin(ctx, origin, scale)
        headphones = pose.headphones
        for b in balls {
            let air = min(max(b.y - b.r, 0) / 40, 0.7)
            Kit.fill(ctx, Kit.ellipse(b.x, 1.5, b.r * (1 - air * 0.5), 2.4), CGColor(gray: 0, alpha: 0.11 * (1 - air)))
        }
        for b in balls.sorted(by: { ($0.z != $1.z) ? $0.z > $1.z : $0.y < $1.y }) { drawBall(ctx, b) }
        if pose.prop == .popcorn && pose.propAmount > 0.01 { Kit.bucket(ctx, alpha: pose.propAmount, dx: 3, dy: -6, k: 0.75) }
        // Work and study happen on the floor in front of them.
        if pose.prop == .laptop { Props.laptop(ctx, at: Kit.pt(0, 14), scale: 1, alpha: pose.propAmount) }
        if pose.prop == .book { Props.book(ctx, at: Kit.pt(0, 11), scale: 1, turn: pose.propPhase, alpha: pose.propAmount) }
        if pose.prop == .food {
            // The snack sits on the ground in front of them; they share it.
            FoodRenderer.draw(pose.food, in: ctx, at: Kit.pt(0, 10), scale: 0.9, alpha: pose.propAmount)
        }
        if pose.prop == .clock, let c = clockCenter {
            ClockRenderer.draw(pose.clock, in: ctx, at: Kit.pt(c.x, c.y), scale: 0.95, alpha: pose.propAmount)
        }
        Kit.particles(ctx, particles)
    }

    /// The clock rides on Puff's head.
    private var clockCenter: Vec2? {
        let b = balls[1]
        return Vec2(b.x, b.y - b.r * b.sq + b.r * (1 - b.sq) + 12)
    }

    public func hitTest(_ u: Vec2, pose: Pose) -> Bool { balls.contains { hypot(u.x - $0.x, u.y - $0.y) < $0.r + 4 } }
    private var top: Ball { balls.max { $0.y + $0.r < $1.y + $1.r }! }
    public func anchor(_ a: ParticleSpawn.Anchor, pose: Pose) -> Vec2? {
        a == .mouth ? Vec2(top.x + 2, top.y - 2) : (a == .head ? Vec2(top.x + 6, top.y + top.r + 6) : nil)
    }
    public func face(pose: Pose) -> Vec2 { Vec2(top.x, top.y) }
    public func contentBounds(pose: Pose) -> CGRect {
        var r = CGRect.null
        for b in balls { r = r.union(CGRect(x: b.x - b.r - 6, y: b.y - b.r - 4, width: 2 * b.r + 12, height: 2 * b.r + 22)) }
        if pose.prop == .clock, let c = clockCenter { r = r.union(CGRect(x: c.x - 22, y: c.y - 16, width: 44, height: 40)) }
        return r.union(CGRect(x: r.minX, y: -4, width: 1, height: 1))
    }

    // Test hooks
    var debugBalls: [(name: String, x: Double, y: Double, perched: Bool)] { balls.map { ($0.name, $0.x, $0.y, $0.hold != nil) } }
    var debugTask: String? { task?.type }
    var debugDanceMove: String { danceMove }
}
