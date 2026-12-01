import Foundation

/// A free-running beat oscillator that is gently steered toward the detected
/// beat (a simple phase-locked loop). Dances read its continuous phase, so a
/// noisy beat estimate never makes the character stutter.
public struct BeatClock: Sendable {
    public private(set) var phase = 0.0     // continuous beats
    public private(set) var bpm = 104.0

    public init() {}

    public mutating func advance(dt: Double) { phase += dt * bpm / 60 }

    /// - Parameters:
    ///   - targetBPM: desired tempo.
    ///   - observedPhase: fractional beat position measured from audio "now" (0 = on a beat), if known.
    ///   - confidence: 0...1 how much to trust the observation.
    public mutating func steer(targetBPM: Double, observedPhase: Double?, confidence: Double, dt: Double) {
        bpm = approach(bpm, targetBPM, rate: 0.4 + 2.0 * confidence, dt: dt)
        if let obs = observedPhase {
            let err = wrapHalf(obs - fract(phase))
            phase += err * min(1, 2.5 * confidence * dt)
        }
    }
}

/// What the behavior layer tells the animator each frame (besides which clip to play).
public struct AnimatorInputs: Sendable {
    public var lookTarget: Vec2?
    public var intensity = 1.0
    public var excitement = 0.0
    public var dragVelocity = 0.0
    /// Tempo the beat clock should follow.
    public var targetBPM = 104.0
    /// Measured fractional beat position right now, when music is detected.
    public var observedBeatPhase: Double?
    public var beatConfidence = 0.0
    public var beatEnergy = 0.6
    public var beatFromMusic = false
    public var timer: TimerCue?
    /// Wearing headphones (Do Not Disturb): they bob to their own music.
    public var headphones = false
    public init() {}
}

/// Plays clips, crossfades between them, and layers "aliveness" on top:
/// blinking, eye saccades, look-at, breathing, and a springy sprout.
///
/// The animator runs on the display clock (`update(dt:)` once per frame) and is
/// completely independent of the behavior engine's tick rate.
public final class Animator {
    private struct Active {
        let clip: AnimationClip
        let start: Double
        let variant: Int
    }

    private indirect enum Node {
        case clip(Active)
        case blend(from: Node, to: Active, start: Double, duration: Double)
    }

    public private(set) var time = 0.0
    public private(set) var particles = ParticleSystem()
    public private(set) var state: BuddyState = .idle
    public private(set) var variant = 0
    public private(set) var beatClock = BeatClock()
    public private(set) var lastPose = Pose()
    /// Lets the active character place particles at its own head / mouth.
    public var anchorProvider: ((ParticleSpawn.Anchor, Pose) -> Vec2?)?

    private var root: Node
    private var rng: SeededRandom

    // Overlay state
    private var nextBlink = 2.0
    private var blinkStart = -10.0
    private var doubleBlinkPending = false
    private var gaze = Vec2.zero            // smoothed eye direction
    private var faceGaze = Vec2.zero        // smoother, slower head follow
    private var saccade = Vec2.zero
    private var nextSaccade = 1.0
    private var sproutAngle = 0.0
    private var sproutVel = 0.0
    private var lastRootX = 0.0
    private var lastRootVX = 0.0
    private var headphones = 0.0

    public init(seed: UInt64 = 7) {
        rng = SeededRandom(seed: seed)
        root = .clip(Active(clip: IdleClip(), start: 0, variant: 0))
    }

    /// Seconds the current clip has been playing.
    public var stateElapsed: Double {
        if case let .clip(a) = root { return time - a.start }
        if case let .blend(_, to, _, _) = root { return time - to.start }
        return 0
    }

    /// Switch to the clip for `state`, crossfading from whatever is showing now.
    /// Re-requesting the active state and variant is a no-op unless `restart`.
    public func play(_ state: BuddyState, variant: Int = 0, restart: Bool = false) {
        if state == self.state, variant == self.variant, !restart { return }
        self.state = state
        self.variant = variant
        let clip = ClipLibrary.clip(for: state)
        let next = Active(clip: clip, start: time, variant: variant)
        root = .blend(from: root, to: next, start: time, duration: clip.blendIn)
    }

    public func update(dt rawDT: Double, inputs: AnimatorInputs) -> Pose {
        let dt = clamp(rawDT, 0, 0.1)
        time += dt

        beatClock.steer(targetBPM: inputs.targetBPM, observedPhase: inputs.observedBeatPhase,
                        confidence: inputs.beatConfidence, dt: dt)
        beatClock.advance(dt: dt)

        var ctx = AnimContext()
        ctx.globalTime = time
        ctx.intensity = inputs.intensity
        ctx.lookTarget = inputs.lookTarget
        ctx.excitement = inputs.excitement
        ctx.dragVelocity = inputs.dragVelocity
        ctx.beat.phase = beatClock.phase
        ctx.beat.bpm = beatClock.bpm
        ctx.beat.energy = inputs.beatEnergy
        ctx.beat.fromMusic = inputs.beatFromMusic
        ctx.timer = inputs.timer
        ctx.smoothLook = faceGaze

        root = collapse(root)
        var pose = evaluate(root, ctx: ctx)
        let active = activeClip(root)

        // Particles requested by the current clip.
        var c = ctx
        c.localTime = time - active.start
        c.variant = active.variant
        for spawn in active.clip.emissions(c, dt: dt) {
            particles.spawn(spawn, pose: pose, at: anchorProvider?(spawn.anchor, pose))
        }
        // Headphones: fade them on and off; bob along and float the odd note while relaxing.
        headphones = approach(headphones, inputs.headphones ? 1 : 0, rate: 5, dt: dt)
        pose.headphones = headphones
        let vibing: Set<BuddyState> = [.idle, .sit, .lookAround, .walk, .work]
        if headphones > 0.5, vibing.contains(state) {
            pose.headNod += 0.07 * inputs.intensity * (0.5 - 0.5 * cos(2 * .pi * time * 1.7))
            if floor(time / 3.6) != floor((time - dt) / 3.6) {
                particles.spawn(ParticleSpawn(.note, at: .head), pose: pose, at: anchorProvider?(.head, pose))
            }
        }
        particles.update(dt: dt)

        applyOverlays(&pose, clip: active.clip, inputs: inputs, dt: dt)
        lastPose = pose
        return pose
    }

    // MARK: - Blend tree

    private func activeClip(_ n: Node) -> Active {
        switch n {
        case let .clip(a): return a
        case let .blend(_, to, _, _): return to
        }
    }

    private func collapse(_ n: Node) -> Node {
        switch n {
        case .clip: return n
        case let .blend(from, to, start, duration):
            if time - start >= duration { return .clip(to) }
            return .blend(from: collapse(from), to: to, start: start, duration: duration)
        }
    }

    private func evaluate(_ n: Node, ctx: AnimContext) -> Pose {
        switch n {
        case let .clip(a):
            var c = ctx
            c.localTime = time - a.start
            c.variant = a.variant
            return a.clip.pose(c)
        case let .blend(from, to, start, duration):
            let w = smoothstep((time - start) / max(duration, 1e-3))
            return Pose.blend(evaluate(from, ctx: ctx), evaluate(.clip(to), ctx: ctx), w)
        }
    }

    // MARK: - Overlays

    private func applyOverlays(_ p: inout Pose, clip: AnimationClip, inputs: AnimatorInputs, dt: Double) {
        // Breathing: a tiny, constant rise and fall so he is never frozen.
        p.stretch += 0.012 * sin(time * 2 * .pi / 3.8)

        // Gaze: follow the requested target, otherwise make small saccades.
        if time >= nextSaccade {
            nextSaccade = time + rng.range(1.2, 4.0)
            saccade = rng.chance(0.35) ? .zero : Vec2(rng.range(-0.45, 0.45), rng.range(-0.25, 0.3))
        }
        let target = inputs.lookTarget ?? saccade
        // Calmer settings follow the cursor more lazily (no sudden whips of the head).
        let calm = 1 - ramp(inputs.intensity, 0.6, 1.0)
        let eyeRate = 14 * (1 - 0.55 * calm), faceRate = 3 * (1 - 0.55 * calm)
        gaze = Vec2(approach(gaze.x, target.x, rate: eyeRate, dt: dt), approach(gaze.y, target.y, rate: eyeRate, dt: dt))
        faceGaze = Vec2(approach(faceGaze.x, target.x, rate: faceRate, dt: dt), approach(faceGaze.y, target.y, rate: faceRate, dt: dt))
        let w = clip.lookWeight
        p.pupilX = clamp(p.pupilX + gaze.x * w, -1, 1)
        p.pupilY = clamp(p.pupilY + gaze.y * w, -1, 1)
        p.turn = clamp(p.turn + faceGaze.x * 0.35 * w, -1, 1)
        p.headTilt += faceGaze.x * 0.05 * w
        p.headNod -= faceGaze.y * 0.12 * w

        // Blinking: every few seconds, sometimes a double blink.
        if time >= nextBlink {
            blinkStart = time
            if doubleBlinkPending {
                doubleBlinkPending = false
                nextBlink = time + rng.range(2.0, 6.0)
            } else if rng.chance(0.15) {
                doubleBlinkPending = true
                nextBlink = time + 0.28
            } else {
                nextBlink = time + rng.range(2.0, 6.0)
            }
        }
        if clip.blinks {
            let bt = (time - blinkStart) / 0.17
            if bt >= 0, bt <= 1 { p.eyeOpen *= 1 - sin(bt * .pi) }
        }

        // Sprout: an underdamped spring pulled by lean/tilt and kicked by sideways motion.
        let vx = (p.rootX - lastRootX) / max(dt, 1e-3)
        let ax = (vx - lastRootVX) / max(dt, 1e-3)
        lastRootX = p.rootX
        lastRootVX = vx
        let rest = -p.lean * 0.8 - p.headTilt * 0.5 - p.turn * 0.15 - inputs.dragVelocity * 0.0004
        let step = min(dt, 1.0 / 30)
        sproutVel += (-140 * (sproutAngle - rest) - 7 * sproutVel - clamp(ax, -400, 400) * 0.05) * step
        sproutAngle = clamp(sproutAngle + sproutVel * step, -0.9, 0.9)
        p.sproutBend = sproutAngle
    }
}
