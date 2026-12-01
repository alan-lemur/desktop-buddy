import Foundation

// Procedural animation clips. Each is a pure function of time and context.
// Amplitudes scale with `ctx.intensity`. Noise seeds are arbitrary constants
// that keep different body parts from moving in sync.

private let tau = 2 * Double.pi

/// Bell curve on [a, b]: 0 outside, 1 at the middle.
@inline(__always) private func hump(_ t: Double, _ a: Double, _ b: Double) -> Double {
    guard t > a, t < b else { return 0 }
    return sin(.pi * (t - a) / (b - a))
}

// MARK: - Idle family

public struct IdleClip: AnimationClip {
    public let name = "idle"
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime, k = ctx.intensity
        var p = Pose()
        let breathe = sin(t * tau / 3.8)
        p.lean = smoothNoise(t * 0.23, seed: 11) * 0.035 * k
        p.rootX = smoothNoise(t * 0.11, seed: 12) * 1.6 * k
        p.armLAngle = 0.3 + breathe * 0.03 + smoothNoise(t * 0.3, seed: 13) * 0.06 * k
        p.armRAngle = 0.3 + breathe * 0.03 + smoothNoise(t * 0.3, seed: 14) * 0.06 * k
        p.armLBend = 0.2 + smoothNoise(t * 0.2, seed: 19) * 0.15
        p.armRBend = 0.2 + smoothNoise(t * 0.2, seed: 20) * 0.15
        p.turn = smoothNoise(t * 0.09, seed: 15) * 0.18
        p.headTilt = smoothNoise(t * 0.13, seed: 16) * 0.06 * k
        p.mouthSmile = 0.32 + smoothNoise(t * 0.07, seed: 17) * 0.12
        // Occasional weight shift onto one foot.
        let shift = smoothNoise(t * 0.17, seed: 18)
        if shift > 0.45 { p.legRLift = (shift - 0.45) * 2 * k }
        if shift < -0.45 { p.legLLift = (-shift - 0.45) * 2 * k }
        return p
    }
}

public struct LookAroundClip: AnimationClip {
    public let name = "lookAround"
    public var duration: Double? { BuddyState.lookAround.oneShotDuration }
    public var lookWeight: Double { 0 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime
        let first = ctx.variant % 2 == 0 ? -1.0 : 1.0
        var p = IdleClip().pose(ctx)
        let look = keyframes([(0, 0), (0.7, 0.85), (1.7, 0.85), (2.5, -0.8), (3.6, -0.8), (4.4, 0)], at: t) * first
        p.turn = look
        p.pupilX = look * 0.9
        p.pupilY = keyframes([(0, 0), (1.0, 0.25), (2.5, -0.1), (4.4, 0)], at: t)
        p.headTilt = look * 0.08
        p.eyeWide = 0.15 * abs(look)
        return p
    }
}

public struct StretchClip: AnimationClip {
    public let name = "stretch"
    public var duration: Double? { BuddyState.stretch.oneShotDuration }
    public var lookWeight: Double { 0 }
    public var blinks: Bool { false }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime, k = ctx.intensity
        let up = keyframes([(0, 0), (0.9, 1), (2.1, 1), (3.0, 0)], at: t)
        let settle = keyframes([(2.7, 0), (2.95, 1), (3.2, 0)], at: t)
        var p = Pose()
        p.armLAngle = lerp(0.2, 2.95, up)
        p.armRAngle = lerp(0.2, 2.95, up)
        p.armLBend = lerp(0.2, -0.1, up)
        p.armRBend = lerp(0.2, -0.1, up)
        p.stretch = 0.13 * up * k - 0.06 * settle
        p.rootY = 1.5 * up
        p.legLLift = 1.2 * up
        p.legRLift = 1.2 * up
        p.lean = sin((t - 0.9) * 3) * 0.06 * up * k
        p.eyeOpen = 1 - 0.85 * up
        p.mouthOpen = 0.35 * up
        p.mouthSmile = lerp(0.35, 0.1, up)
        return p
    }
}

public struct YawnClip: AnimationClip {
    public let name = "yawn"
    public var duration: Double? { BuddyState.yawn.oneShotDuration }
    public var lookWeight: Double { 0 }
    public var blinks: Bool { false }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime
        let y = keyframes([(0, 0), (0.6, 1), (1.8, 1), (2.4, 0)], at: t)
        let hand = keyframes([(0.3, 0), (0.8, 1), (1.7, 1), (2.2, 0)], at: t)
        var p = IdleClip().pose(ctx)
        p.mouthOpen = 0.95 * y
        p.mouthSmile = lerp(0.3, -0.2, y)
        p.eyeOpen = 1 - 0.85 * y
        p.headNod = -0.25 * y
        p.headTilt = -0.1 * y
        p.armRAngle = lerp(p.armRAngle, -1.95, hand)
        p.armRBend = lerp(p.armRBend, 0.5, hand)
        p.stretch = 0.06 * y
        p.lean = -0.03 * y
        return p
    }
}

public struct SitClip: AnimationClip {
    public let name = "sit"
    public var blendIn: Double { 1.0 }
    public var lookWeight: Double { 0.8 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime, k = ctx.intensity
        var p = Pose()
        p.sit = 1
        p.turn = smoothNoise(t * 0.08, seed: 31) * 0.2
        p.mouthSmile = 0.4
        switch ctx.variant % 3 {
        case 0: // legs dangling and swinging
            let s = sin(t * 2.3)
            p.legLAngle = s * 0.3 * k
            p.legRAngle = sin(t * 2.3 + .pi * 0.85) * 0.3 * k
            p.armLAngle = 0.55; p.armRAngle = 0.55
            p.armLBend = 0.25; p.armRBend = 0.25
            p.lean = s * 0.015 * k
            p.headTilt = smoothNoise(t * 0.1, seed: 32) * 0.08
        case 1: // hands in lap, the occasional toe tap
            p.armLAngle = -0.35; p.armRAngle = -0.35
            p.armLBend = 0.45; p.armRBend = 0.45
            let gate = smoothNoise(t * 0.2, seed: 33) > 0.3 ? 1.0 : 0.0
            p.legRLift = max(0, sin(t * 5)) * 0.9 * gate * k
            p.headTilt = 0.08 + smoothNoise(t * 0.1, seed: 34) * 0.05
            p.lean = smoothNoise(t * 0.15, seed: 35) * 0.03
        default: // leaning back on hands, one leg bobbing
            p.armLAngle = 0.95; p.armRAngle = 0.95
            p.armLBend = -0.2; p.armRBend = -0.2
            p.stretch = -0.04
            p.headTilt = -0.1 + smoothNoise(t * 0.1, seed: 36) * 0.05
            p.legLAngle = 0.2
            p.legRAngle = -0.15 + 0.2 * sin(t * 1.5) * k
        }
        return p
    }
}

public struct SleepClip: AnimationClip {
    public let name = "sleep"
    public var blendIn: Double { 1.6 }
    public var lookWeight: Double { 0 }
    public var blinks: Bool { false }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime
        let breathe = sin(t * tau / 4.2)
        var p = Pose()
        if ctx.variant == 1 {
            // Sleep Focus: lying down and curled up, the way animals really sleep.
            p.lie = 1
            p.stretch = 0.035 * breathe
            p.headTilt = 0.05 * breathe
            p.eyeOpen = 0
            p.mouthOpen = 0.08 + 0.05 * breathe
            p.mouthSmile = 0.2
            p.armLAngle = -0.6; p.armRAngle = -0.6; p.armLBend = 0.6; p.armRBend = 0.6
            return p
        }
        p.sit = 1
        p.stretch = 0.03 * breathe - 0.02
        p.headNod = 0.55 + 0.05 * breathe
        // Very slowly changes which side the head droops toward.
        p.headTilt = tanh(smoothNoise(t * 0.02, seed: 41) * 4) * 0.22 + smoothNoise(t * 0.3, seed: 42) * 0.02
        p.lean = p.headTilt * 0.25
        p.eyeOpen = 0
        p.mouthOpen = 0.12 + 0.06 * breathe
        p.mouthSmile = 0.1
        p.armLAngle = 0.4; p.armRAngle = 0.4
        p.armLBend = 0.1; p.armRBend = 0.1
        p.legLAngle = 0.25; p.legRAngle = 0.2
        return p
    }
    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        every(2.4, phase: 1.5, ctx, dt) ? [ParticleSpawn(.zee, at: .head)] : []
    }
}

// MARK: - Dance

public struct DanceClip: AnimationClip {
    public let name = "dance"
    public var blendIn: Double { 0.7 }
    public var lookWeight: Double { 0.25 }
    public init() {}

    enum Move: Int, CaseIterable { case bounce, sway, pump, shuffle, twist }

    static let segmentBeats = 8.0

    private func moves(slow: Bool, music: Bool) -> [Move] {
        if slow { return [.sway, .bounce] }
        return music ? Move.allCases : [.bounce, .shuffle, .twist, .sway]
    }

    private func rawMove(_ seg: Int, _ set: [Move]) -> Int {
        Int((hashNoise(seg, 77) + 1) * 0.5 * Double(set.count) * 0.999)
    }

    /// Deterministic move per segment, never the same move twice in a row.
    func move(forSegment seg: Int, slow: Bool, music: Bool) -> Move {
        let set = moves(slow: slow, music: music)
        let r = rawMove(seg, set)
        return set[r == rawMove(seg - 1, set) ? (r + 1) % set.count : r]
    }

    func spins(_ seg: Int) -> Bool { seg % 2 == 1 && hashNoise(seg, 91) > 0.2 }

    public func pose(_ ctx: AnimContext) -> Pose {
        let b = ctx.beat
        let x = b.phase
        let slow = b.bpm < 92 || b.energy < 0.3
        let amp = ctx.intensity * (slow ? 0.55 : (0.6 + 0.5 * b.energy))
        let seg = Int(floor(x / Self.segmentBeats))
        let inSeg = x - Double(seg) * Self.segmentBeats
        let cur = move(forSegment: seg, slow: slow, music: b.fromMusic)
        var p = movePose(cur, x, amp, b.energy)
        if inSeg < 1 {
            let prev = move(forSegment: seg - 1, slow: slow, music: b.fromMusic)
            p = Pose.blend(movePose(prev, x, amp, b.energy), p, smoothstep(inSeg))
        }
        // Occasional spin, landing on the downbeat.
        if !slow, spins(seg), inSeg >= 4, inSeg < 6 {
            let s = (inSeg - 4) / 2
            p.spin = smoothstep(s)
            p.rootY += sin(.pi * s) * 3 * amp
            let w = sin(.pi * s)
            p.armLAngle = lerp(p.armLAngle, 1.5, w)
            p.armRAngle = lerp(p.armRAngle, 1.5, w)
        }
        // Face: happy, mouthing along on the beat.
        let joy = max(0, smoothNoise(x * 0.25, seed: 51))
        p.eyeHappy = max(p.eyeHappy, 0.25 + 0.75 * joy)
        p.mouthSmile = 0.8
        p.mouthOpen = max(p.mouthOpen, 0.25 * beatPulse(x) * b.energy + 0.1 * joy)
        p.blush = 0.3 * joy
        return p
    }

    func movePose(_ m: Move, _ x: Double, _ a: Double, _ e: Double) -> Pose {
        var p = Pose()
        let f = fract(x)
        let even = Int(floor(x)) % 2 == 0
        let bob = 0.5 - 0.5 * cos(tau * x)          // 0 on the beat, 1 between beats
        let pulse = beatPulse(x)
        switch m {
        case .bounce:
            p.rootY = 2.4 * a * bob
            p.stretch = a * (0.07 * bob - 0.06 * pulse)
            p.lean = 0.07 * a * sin(.pi * x)
            p.legLLift = even ? 3.2 * a * sin(.pi * f) : 0
            p.legRLift = even ? 0 : 3.2 * a * sin(.pi * f)
            p.armLAngle = 0.35 + 0.6 * a * max(0, sin(.pi * x))
            p.armRAngle = 0.35 + 0.6 * a * max(0, -sin(.pi * x))
            p.armLBend = 0.5; p.armRBend = 0.5
            p.headNod = 0.25 * a * pulse
            p.headTilt = 0.08 * a * sin(.pi * x)
        case .sway:
            let s = sin(.pi * x / 2)
            p.lean = 0.12 * a * s
            p.rootX = 4 * a * s
            p.turn = 0.25 * s
            let w = sin(.pi * x / 2 + 0.6) * 0.35 * a
            p.armLAngle = 2.1 + w; p.armRAngle = 2.1 - w
            p.armLBend = 0.1; p.armRBend = 0.1
            p.rootY = 0.8 * a * bob
            p.stretch = 0.03 * a * bob
            p.legLLift = max(0, s) * 1.5 * a
            p.legRLift = max(0, -s) * 1.5 * a
            p.eyeHappy = 0.7
            p.headTilt = -0.1 * s * a
        case .pump:
            let up = 1 - bob
            p.armLAngle = 1.0 + 1.7 * up * min(a, 1.2)
            p.armRAngle = p.armLAngle
            p.armLBend = 0.7 * bob; p.armRBend = 0.7 * bob
            p.rootY = 3.4 * a * bob
            p.stretch = a * (0.1 * bob - 0.08 * pulse)
            p.legLLift = 2 * a * bob; p.legRLift = 2 * a * bob
            p.headNod = 0.35 * pulse * a
            p.mouthOpen = 0.4 * pulse * e
        case .shuffle:
            let side = sin(.pi * x / 2)
            p.rootX = 7 * a * side
            p.turn = 0.35 * side
            p.lean = -0.06 * a * cos(.pi * x / 2)
            p.legLLift = even ? 3 * a * sin(.pi * f) : 0
            p.legRLift = even ? 0 : 3 * a * sin(.pi * f)
            p.legLAngle = 0.15 * a * sin(.pi * x)
            p.legRAngle = -0.15 * a * sin(.pi * x)
            p.armLAngle = 1.25 + 0.2 * sin(tau * x)
            p.armRAngle = 1.25 - 0.2 * sin(tau * x)
            p.armLBend = 0.9; p.armRBend = 0.9
            p.rootY = 1.2 * a * bob
        case .twist:
            let tw = sin(.pi * x)
            p.turn = 0.7 * a * tw
            p.lean = -0.04 * a * tw
            p.armLAngle = 1.3 + 0.3 * tw; p.armRAngle = 1.3 - 0.3 * tw
            p.armLBend = 0.8 * tw; p.armRBend = -0.8 * tw
            p.legLAngle = 0.2 * a * tw; p.legRAngle = -0.2 * a * tw
            p.stretch = -0.06 * a * bob
            p.headTilt = 0.1 * a * tw
        }
        return p
    }

    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        let b = ctx.beat
        let prev = b.phase - dt * b.bpm / 60
        let beat = Int(floor(b.phase))
        guard beat != Int(floor(prev)) else { return [] }
        if b.fromMusic {
            return beat % 2 == 0 && hashNoise(beat, 5) > -0.2 ? [ParticleSpawn(.note, at: .head)] : []
        }
        return beat % 4 == 0 && hashNoise(beat, 6) > 0.3 ? [ParticleSpawn(.sparkle, at: .hands)] : []
    }
}

// MARK: - Audio-attentive

public struct ListenClip: AnimationClip {
    public let name = "listen"
    public var blendIn: Double { 0.8 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime, k = ctx.intensity
        let side = (ctx.lookTarget?.x ?? 1) >= 0 ? 1.0 : -1.0
        var p = Pose()
        p.headTilt = 0.16 * side + smoothNoise(t * 0.2, seed: 61) * 0.04
        // Nods come in little bursts, as if agreeing with what is being said.
        let gate = smoothNoise(t * 0.35, seed: 62) > 0.3 ? 1.0 : 0.0
        p.headNod = max(0, sin(t * 6.5)) * 0.3 * gate * k
        p.armLAngle = -0.45; p.armRAngle = -0.45
        p.armLBend = 0.35; p.armRBend = 0.35
        p.lean = 0.03 * side
        p.rootX = smoothNoise(t * 0.1, seed: 63) * 1.0
        p.mouthSmile = 0.25
        p.eyeWide = 0.1 + 0.6 * ctx.excitement
        return p
    }
}

public struct PopcornClip: AnimationClip {
    public let name = "popcorn"
    public var blendIn: Double { 1.0 }
    static let cycle = 4.6

    public init() {}

    private func phases(_ ctx: AnimContext) -> (c: Double, eats: Bool) {
        let n = Int(floor(ctx.localTime / Self.cycle))
        let c = ctx.localTime - Double(n) * Self.cycle
        // Some cycles he just watches, hand resting on the bucket.
        return (c, n == 0 || hashNoise(n, 31) > -0.35)
    }

    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime
        let (c, eats) = phases(ctx)
        var p = Pose()
        p.sit = 1
        p.prop = .popcorn
        p.propAmount = 1
        p.armLAngle = -0.86; p.armLBend = 0.55
        let reach = eats ? keyframes([(0, 0), (0.5, 1), (0.8, 1), (1.3, 0)], at: c) : 0
        let mouth = eats ? keyframes([(0.9, 0), (1.35, 1), (1.7, 1), (2.1, 0)], at: c) : 0
        let rest = -0.95
        p.armRAngle = rest + (-1.39 - rest) * reach + (-1.95 - rest) * mouth
        p.armRBend = 0.3 + 0.2 * mouth
        let chewing = eats && c > 1.6 && c < 3.3
        p.mouthOpen = chewing ? 0.18 * (0.5 + 0.5 * sin(t * 15)) : 0.35 * mouth
        p.mouthSmile = chewing ? 0.25 : 0.3
        p.headNod = -0.05
        p.eyeWide = 0.8 * ctx.excitement
        p.lean = smoothNoise(t * 0.1, seed: 71) * 0.02
        p.legLAngle = 0.15 + sin(t * 1.2) * 0.08
        p.legRAngle = 0.15 + sin(t * 1.2 + 2) * 0.08
        return p
    }

    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        let (c, eats) = phases(ctx)
        guard eats, c >= 1.45, c - dt < 1.45 else { return [] }
        return hashNoise(Int(ctx.localTime), 32) > -0.3 ? [ParticleSpawn(.kernel, at: .mouth)] : []
    }
}

// MARK: - Reactions

public struct SurpriseClip: AnimationClip {
    public let name = "surprise"
    public var duration: Double? { BuddyState.surprise.oneShotDuration }
    public var blendIn: Double { 0.14 }
    public var lookWeight: Double { 0.6 }
    public var blinks: Bool { false }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime, k = ctx.intensity
        let away: Double = ctx.lookTarget.map { $0.x >= 0 ? -1 : 1 } ?? 0
        let anticipate = keyframes([(0, 0), (0.08, 1), (0.16, 0)], at: t)
        let hop = hump(t, 0.15, 0.55)
        let land = keyframes([(0.5, 0), (0.6, 1), (0.8, 0)], at: t)
        let up = keyframes([(0.03, 0), (0.27, 1), (0.8, 1), (1.25, 0.2)], at: t)
        var p = Pose()
        p.rootY = 7 * hop * k
        p.stretch = -0.12 * anticipate + 0.12 * hop - 0.1 * land
        p.lean = 0.12 * away * keyframes([(0.1, 0), (0.3, 1), (0.9, 1), (1.3, 0.2)], at: t)
        p.rootX = 4 * away * keyframes([(0.1, 0), (0.4, 1), (1.3, 0.6)], at: t)
        p.armLAngle = lerp(0.2, 2.6, up); p.armRAngle = lerp(0.2, 2.6, up)
        p.armLBend = -0.2; p.armRBend = -0.2
        p.eyeWide = keyframes([(0.04, 0), (0.14, 1), (0.9, 1), (1.3, 0.4)], at: t)
        p.mouthOpen = 0.55 * p.eyeWide
        p.mouthSmile = -0.1
        p.legLAngle = 0.25 * hop; p.legRAngle = 0.25 * hop
        return p
    }
    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        crossed(0.12, ctx, dt) ? [ParticleSpawn(.bang, at: .head)] : []
    }
}

public struct CuriousClip: AnimationClip {
    public let name = "curious"
    public var blendIn: Double { 0.5 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime, k = ctx.intensity
        // Turn toward the smoothed look direction: it swings over gradually when
        // the cursor crosses sides instead of snapping.
        let side = ctx.lookTarget == nil ? 1.0 : clamp(ctx.smoothLook.x * 3, -1, 1)
        var p = Pose()
        p.lean = 0.07 * side * k + smoothNoise(t * 0.3, seed: 81) * 0.02
        p.headTilt = 0.22 * side * (0.8 + 0.2 * sin(t * 1.3))
        p.turn = 0.35 * side
        p.eyeWide = 0.25
        p.mouthOpen = 0.12
        p.mouthSmile = 0.05
        let poke = 1.0 + 0.15 * sin(t * 3) * k
        p.armRAngle = lerp(0.3, poke, max(0, side)); p.armRBend = lerp(0.2, 0.7, max(0, side))
        p.armLAngle = lerp(0.3, poke, max(0, -side)); p.armLBend = lerp(0.2, 0.7, max(0, -side))
        return p
    }
    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        crossed(0.25, ctx, dt) ? [ParticleSpawn(.question, at: .head)] : []
    }
}

public struct HappyClip: AnimationClip {
    public let name = "happy"
    public var duration: Double? { BuddyState.happy.oneShotDuration }
    public var blendIn: Double { 0.25 }
    public var lookWeight: Double { 0.3 }
    public var blinks: Bool { false }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime, k = ctx.intensity
        let joy = keyframes([(0, 0), (0.3, 1), (1.5, 1), (1.8, 0.3)], at: t)
        let hops = hump(t, 0.05, 0.45) + 0.8 * hump(t, 0.55, 0.95)
        var p = Pose()
        p.rootY = 4.5 * k * hops
        p.stretch = 0.08 * hops - 0.05 * keyframes([(0.4, 0), (0.5, 1), (0.6, 0)], at: t)
        p.eyeHappy = joy
        p.blush = joy
        p.mouthSmile = lerp(0.35, 1, joy)
        p.mouthOpen = 0.35 * joy
        p.armLAngle = lerp(0.2, 2.3 + 0.3 * sin(t * 12), joy)
        p.armRAngle = lerp(0.2, 2.3 - 0.3 * sin(t * 12 + 1), joy)
        p.armLBend = 0.2; p.armRBend = 0.2
        return p
    }
    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        crossed(0.1, ctx, dt) || crossed(0.65, ctx, dt) ? [ParticleSpawn(.heart, at: .head)] : []
    }
}

// MARK: - Locomotion & handling

public struct WalkClip: AnimationClip {
    public let name = "walk"
    public var blendIn: Double { 0.35 }
    public var lookWeight: Double { 0.3 }
    /// Steps per second. The window controller moves the window at a matching speed.
    public static let cadence = 1.8
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let dir = ctx.variant == 0 ? -1.0 : 1.0
        let s = ctx.localTime * Self.cadence
        let f = fract(s)
        let leftStep = Int(floor(s)) % 2 == 0
        var p = Pose()
        p.legLLift = leftStep ? 3 * sin(.pi * f) : 0
        p.legRLift = leftStep ? 0 : 3 * sin(.pi * f)
        p.legLAngle = 0.22 * sin(.pi * s)
        p.legRAngle = -p.legLAngle
        p.rootY = 1.2 * abs(sin(.pi * s))
        p.armLAngle = 0.3 + 0.35 * sin(.pi * s)
        p.armRAngle = 0.3 - 0.35 * sin(.pi * s)
        p.armLBend = 0.3; p.armRBend = 0.3
        p.turn = 0.55 * dir
        p.lean = 0.04 * dir
        p.mouthSmile = 0.45
        return p
    }
}

public struct CarriedClip: AnimationClip {
    public let name = "carried"
    public var blendIn: Double { 0.25 }
    public var lookWeight: Double { 0 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime
        let v = clamp(ctx.dragVelocity / 600, -1, 1)
        var p = Pose()
        p.lean = -0.18 * v + sin(t * 3.2) * 0.05
        p.legLAngle = -0.1 + sin(t * 5) * 0.12 - v * 0.3
        p.legRAngle = 0.1 + sin(t * 5 + 1.5) * 0.12 + v * 0.3
        p.armLAngle = 2.4 + sin(t * 4) * 0.15
        p.armRAngle = 2.4 + sin(t * 4 + 2) * 0.15
        p.armLBend = 0.2; p.armRBend = 0.2
        p.stretch = 0.06
        p.eyeWide = 0.35
        p.mouthOpen = 0.3
        p.mouthSmile = 0.4
        p.pupilY = 0.4
        return p
    }
}

public struct LandClip: AnimationClip {
    public let name = "land"
    public var duration: Double? { BuddyState.land.oneShotDuration }
    public var blendIn: Double { 0.18 }
    public var lookWeight: Double { 0 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let sq = keyframes([(0, 0), (0.08, 1), (0.25, -0.5), (0.45, 0.15), (0.7, 0)], at: ctx.localTime)
        var p = Pose()
        p.stretch = -0.16 * sq
        p.armLAngle = 0.2 + 0.9 * max(0, sq); p.armRAngle = p.armLAngle
        p.eyeOpen = 1 - 0.5 * max(0, sq)
        p.mouthSmile = 0.5
        return p
    }
}

// MARK: - Timer

/// Holding the clock up in front of the chest while a timer or stopwatch runs.
/// Calm at first (a gentle sway, glancing down at the clock); in the final stretch
/// of a countdown he hops on the seconds, faster and higher as zero approaches.
public struct TimerClip: AnimationClip {
    public let name = "timer"
    public var blendIn: Double { 0.4 }
    public var lookWeight: Double { 0.6 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime, k = ctx.intensity
        let cue = ctx.timer ?? TimerCue(), u = cue.urgency
        var p = Pose()
        p.prop = .clock; p.propAmount = 1; p.clock = cue.face
        p.armLAngle = -0.3; p.armRAngle = -0.3
        p.armLBend = 0.15; p.armRBend = 0.15
        p.lean = smoothNoise(t * 0.2, seed: 91) * 0.03 * k
        p.rootX = smoothNoise(t * 0.1, seed: 92) * 1.2 * (1 - u)
        p.headTilt = smoothNoise(t * 0.13, seed: 94) * 0.06
        // Now and then he looks down to check the clock.
        let check = smoothstep(ramp(smoothNoise(t * 0.15, seed: 93), 0.2, 0.45)) * (1 - u)
        p.pupilY = -0.6 * check; p.headNod = 0.18 * check
        p.mouthSmile = 0.4 + 0.5 * u
        p.mouthOpen = 0.2 * u
        p.eyeWide = 0.4 * u
        p.blush = 0.6 * u
        if let ph = cue.hopPhase {
            // Hops land on whole seconds; bigger as the end gets close.
            let amp = (cue.hopRate >= 2 ? 6.5 : cue.hopRate >= 1 ? 4.5 : 2.6) * k
            let air = 0.6
            if ph < air {
                let x = ph / air
                p.rootY = amp * 4 * x * (1 - x)
                p.stretch = 0.07 * sin(.pi * x) * min(1, amp / 4)
                p.legLLift = 1.4 * sin(.pi * x); p.legRLift = p.legLLift
                p.armLAngle -= 0.12 * sin(.pi * x); p.armRAngle = p.armLAngle
            } else {
                let x = (ph - air) / (1 - air)
                p.stretch = -0.08 * sin(.pi * x) * min(1, amp / 4)
            }
        }
        return p
    }
}

/// Time's up: the clock rings and shakes while he jumps up and down with it.
public struct AlarmClip: AnimationClip {
    public let name = "alarm"
    public var blendIn: Double { 0.15 }
    public var lookWeight: Double { 0 }
    public var blinks: Bool { false }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime, k = ctx.intensity
        var p = Pose()
        p.prop = .clock; p.propAmount = 1
        p.clock = (ctx.timer ?? TimerCue()).face
        p.clock.ringing = true
        p.clock.shake = sin(t * 2 * .pi * 9)
        let ph = fract(t * 2.2), air = 0.62
        if ph < air {
            let x = ph / air
            p.rootY = 8 * k * 4 * x * (1 - x)
            p.stretch = 0.09 * sin(.pi * x)
            p.legLAngle = 0.35 * sin(.pi * x); p.legRAngle = p.legLAngle
            p.legLLift = 2 * sin(.pi * x); p.legRLift = p.legLLift
        } else {
            p.stretch = -0.1 * sin(.pi * (ph - air) / (1 - air))
        }
        p.armLAngle = -0.3 + 0.06 * sin(t * 18); p.armRAngle = -0.3 + 0.06 * sin(t * 18 + 1)
        p.armLBend = 0.15; p.armRBend = 0.15
        p.lean = 0.06 * sin(t * 2.2 * .pi) * k
        p.eyeHappy = 1; p.blush = 1
        p.mouthSmile = 1; p.mouthOpen = 0.45 + 0.15 * sin(t * 9)
        return p
    }
    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        if crossed(0.05, ctx, dt) { return [ParticleSpawn(.bang, at: .head)] }
        return every(0.45, phase: 0.3, ctx, dt) ? [ParticleSpawn(.note, at: .head)] : []
    }
}

// MARK: - Snacks

/// A snack drops into their hands; they eat it in three bites (crumbs flying),
/// then pat their tummy. Favourites get hearts and a happy hop. When they're full
/// they shake their head and let it drop instead.
public struct EatClip: AnimationClip {
    public let name = "eat"
    public var duration: Double? { BuddyState.eat.oneShotDuration }
    public var blendIn: Double { 0.2 }
    public var lookWeight: Double { 0 }
    public init() {}

    /// Packs the snack into the clip variant: food index, favourite / refuse flags,
    /// and a serial bit so the same snack twice in a row restarts the clip.
    public static func variant(_ f: FoodKind, favorite: Bool, refuse: Bool, serial: Int) -> Int {
        f.index + (refuse ? 200 : favorite ? 100 : 0) + (serial % 2) * 1000
    }
    public static func decode(_ v: Int) -> (food: FoodKind, favorite: Bool, refuse: Bool) {
        let flags = (v % 1000) / 100
        return (FoodKind.allCases[max(0, v % 100) % FoodKind.allCases.count], flags == 1, flags == 2)
    }

    static let bites = [1.05, 1.85, 2.65]

    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.localTime, k = ctx.intensity
        let (food, fav, refuse) = Self.decode(ctx.variant)
        var p = Pose()
        p.prop = .food; p.food.kind = food
        // Catch: it falls from above into the hands.
        let fall = clamp(t / 0.55, 0, 1)
        p.food.drop = 60 * (1 - fall) * (1 - fall)
        p.propAmount = smoothstep(t / 0.12)
        let catchSquash = arch(t, 0.5, 0.8)
        p.stretch = -0.07 * catchSquash
        p.pupilY = 0.6 * (1 - smoothstep((t - 0.3) / 0.4)) - 0.3 * smoothstep((t - 0.6) / 0.3)
        p.eyeWide = 0.5 * arch(t, 0, 0.7)
        p.mouthOpen = 0.25 * arch(t, 0.1, 0.6)
        p.armLAngle = -0.35; p.armRAngle = -0.35; p.armLBend = 0.2; p.armRBend = 0.2

        if refuse {
            // "No thank you": head shake, gentle push, it drops away; then a content tummy pat.
            let shake = arch(t, 0.8, 2.1)
            p.turn = 0.5 * sin(t * 16) * shake
            p.headTilt = 0.08 * sin(t * 16) * shake
            p.mouthSmile = lerp(0.35, -0.15, shake); p.eyeHappy = 0
            let drop = ramp(t, 2.1, 2.6)
            p.food.drop -= 45 * drop * drop
            p.propAmount *= 1 - drop
            p.armRAngle = lerp(-0.35, -0.1, shake); p.armRBend = lerp(0.2, -0.3, shake)
            pat(&p, t, from: 2.6, k: k)
            return p
        }

        // Three bites: lift to the mouth, chomp, chew.
        var eaten = 0.0, lift = 0.0, chomp = 0.0
        for b in Self.bites {
            lift = max(lift, keyframes([(b - 0.35, 0), (b - 0.12, 1), (b + 0.12, 1), (b + 0.4, 0.15)], at: t))
            chomp = max(chomp, arch(t, b - 0.12, b + 0.08))
            if t >= b { eaten += 1.0 / 3 }
        }
        p.food.eaten = eaten; p.food.lift = lift
        let chewing = t > Self.bites[0] && t < 3.4 && chomp < 0.05
        p.mouthOpen = max(p.mouthOpen, 0.65 * chomp + (chewing ? 0.16 * (0.5 + 0.5 * sin(t * 18)) : 0))
        p.mouthSmile = 0.45 + 0.3 * smoothstep((t - 3.2) / 0.3)
        p.blush = (fav ? 0.9 : 0.4) * smoothstep((t - 1) / 0.5)
        p.eyeHappy = chewing ? 0.6 + (fav ? 0.4 : 0) : 0
        p.headNod = -0.12 * lift
        let a = lerp(-0.35, -1.55, lift), bend = lerp(0.2, 0.6, lift)
        p.armLAngle = a; p.armRAngle = a; p.armLBend = bend; p.armRBend = bend
        p.stretch += 0.03 * chomp
        if t > 3.3 { p.prop = .none }
        pat(&p, t, from: 3.35, k: k)
        if fav { p.rootY = 4.5 * k * arch(t, 3.5, 3.95) }
        return p
    }

    /// A satisfied tummy pat at the end.
    private func pat(_ p: inout Pose, _ t: Double, from t0: Double, k: Double) {
        let w = smoothstep((t - t0) / 0.3)
        guard w > 0 else { return }
        p.armLAngle = lerp(p.armLAngle, -0.75 + 0.12 * sin(t * 12), w); p.armLBend = lerp(p.armLBend, 0.5, w)
        p.armRAngle = lerp(p.armRAngle, -0.75 + 0.12 * sin(t * 12 + 1.5), w); p.armRBend = lerp(p.armRBend, 0.5, w)
        p.eyeHappy = max(p.eyeHappy, w); p.mouthSmile = max(p.mouthSmile, 0.7 * w); p.lean = -0.04 * w
    }

    public func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] {
        let (_, fav, refuse) = Self.decode(ctx.variant)
        if refuse { return crossed(1.0, ctx, dt) ? [ParticleSpawn(.question, at: .head)] : [] }
        var out: [ParticleSpawn] = []
        for b in Self.bites where crossed(b, ctx, dt) { out += [ParticleSpawn(.kernel, at: .mouth), ParticleSpawn(.kernel, at: .mouth)] }
        if fav && (crossed(1.2, ctx, dt) || crossed(3.5, ctx, dt) || crossed(3.8, ctx, dt)) { out.append(ParticleSpawn(.heart, at: .head)) }
        if !fav && crossed(3.5, ctx, dt) { out.append(ParticleSpawn(.sparkle, at: .head)) }
        return out
    }
}

// MARK: - Modes

/// Work Focus: sitting with a laptop, typing in bursts, pausing to think now and then.
public struct WorkClip: AnimationClip {
    public let name = "work"
    public var blendIn: Double { 0.8 }
    public var lookWeight: Double { 0.15 }
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime, k = ctx.intensity
        var p = Pose()
        p.sit = 1; p.prop = .laptop; p.propAmount = 1
        // Typing comes in bursts; between them, a little think with a paw on the chin.
        let think = smoothstep(ramp(smoothNoise(t * 0.18, seed: 101), 0.35, 0.6))
        let type = 1 - think
        let tapL = max(0, sin(t * 23)) * type, tapR = max(0, sin(t * 23 + 2.1)) * type
        p.armLAngle = -0.55 + 0.1 * tapL; p.armLBend = 0.35
        p.armRAngle = lerp(-0.55 + 0.1 * tapR, -1.9, think); p.armRBend = lerp(0.35, 0.6, think)
        p.pupilY = lerp(-0.5, 0.45, think); p.pupilX = lerp(0.15 * sin(t * 0.7), 0.4, think)
        p.headNod = lerp(0.14, -0.08, think) + 0.02 * tapL
        p.headTilt = 0.1 * think + smoothNoise(t * 0.2, seed: 102) * 0.03
        p.mouthSmile = lerp(0.3, 0.15, think); p.mouthOpen = 0.05 * think
        p.lean = 0.04 * type + 0.01 * (tapL - tapR) * k
        p.legLAngle = 0.12; p.legRAngle = 0.08
        return p
    }
}

/// Reading Focus and Locked In: nose in a book, eyes running along the lines,
/// a page turn every so often. Calm: no fidgeting.
public struct StudyClip: AnimationClip {
    public let name = "study"
    public var blendIn: Double { 0.9 }
    public var lookWeight: Double { 0 }
    static let page = 9.0
    public init() {}
    public func pose(_ ctx: AnimContext) -> Pose {
        let t = ctx.globalTime
        var p = Pose()
        p.sit = 1; p.prop = .book; p.propAmount = 1
        let c = t.truncatingRemainder(dividingBy: Self.page), turn = ramp(c, Self.page - 0.7, Self.page - 0.1)
        p.propPhase = turn
        // Eyes sweep along a line, then hop back to the start of the next one.
        let line = fract(t / 2.3), sweep = line < 0.85 ? line / 0.85 : 1 - (line - 0.85) / 0.15
        p.pupilX = lerp(-0.45, 0.45, sweep); p.pupilY = -0.45 - 0.1 * fract(t / 2.3 / 6)
        p.headNod = 0.12; p.headTilt = 0.04 * sin(t * 0.3)
        p.armLAngle = -0.5; p.armLBend = 0.3
        p.armRAngle = -0.5 - 0.35 * arch(turn, 0, 1); p.armRBend = 0.3
        p.mouthSmile = 0.25
        p.legLAngle = 0.1; p.legRAngle = 0.05
        return p
    }
}

// MARK: - Library

/// Maps behavior states to clips. Swap or extend entries here to change how a
/// state looks without touching the behavior engine.
public enum ClipLibrary {
    public static func clip(for state: BuddyState) -> AnimationClip {
        switch state {
        case .idle: return IdleClip()
        case .lookAround: return LookAroundClip()
        case .stretch: return StretchClip()
        case .yawn: return YawnClip()
        case .sit: return SitClip()
        case .sleep: return SleepClip()
        case .dance: return DanceClip()
        case .listen: return ListenClip()
        case .popcorn: return PopcornClip()
        case .surprise: return SurpriseClip()
        case .curious: return CuriousClip()
        case .happy: return HappyClip()
        case .walk: return WalkClip()
        case .carried: return CarriedClip()
        case .land: return LandClip()
        case .timer: return TimerClip()
        case .alarm: return AlarmClip()
        case .eat: return EatClip()
        case .work: return WorkClip()
        case .study: return StudyClip()
        }
    }
}
