import Foundation

/// Cursor position relative to the character's face, in screen points (+y up).
public struct CursorInfo: Sendable {
    public var offset: Vec2
    public var distance: Double { offset.length }
    public var speed: Double            // points / second
    public init(offset: Vec2, speed: Double) { self.offset = offset; self.speed = speed }
}

/// Everything the character can perceive, sampled by the app each behavior tick.
public struct Perception: Sendable {
    public var now = 0.0
    public var secondsSinceInput = 0.0      // any keyboard / mouse / trackpad input
    public var typing = TypingStatus()
    public var cursor: CursorInfo?
    public var audio = AudioScene.silent
    public var isDragging = false
    public var clicked = false              // a click (not a drag) on the character this tick
    public var timer: TimerCue?             // a running timer / stopwatch / ringing alarm
    /// A snack was just given (and whether it's one of this companion's favourites).
    public var fed: (food: FoodKind, favorite: Bool)?
    /// What you're up to (from your Focus, the menu, or a Locked In session).
    public var mode = BuddyMode.normal
    public var characterSize = 160.0        // points
    public var roomLeft = 0.0               // points available for walking
    public var roomRight = 0.0
    /// Direction from the character toward the middle of its screen (where content is).
    public var screenCenterDirection = Vec2(0, 0.3)
    public init() {}
}

public struct BehaviorSettings: Sendable {
    public var paused = false
    public var musicReactions = true
    public var speechReactions = true
    public var wander = true
    public var intensity = 1.0
    /// Inactivity before sitting down / falling asleep (seconds).
    public var sitAfter = 150.0
    public var sleepAfter = 720.0
    /// Continuous program audio (speech, effects) before it counts as "watching something".
    public var longformAfter = 75.0
    public init() {}
}

public struct BehaviorOutput: Sendable {
    public var state: BuddyState = .idle
    public var variant = 0
    public var lookTarget: Vec2?
    public var walkSpeed = 0.0              // points / second, signed
    public var targetBPM = 104.0
    /// Beat reference for music: the beat count `phase` was observed at host time `time`.
    /// Evaluate it every frame with `beatPhase(at:)` so the dance never uses a stale phase.
    public var beatAnchor: (phase: Double, time: Double)?
    public var beatConfidence = 0.0
    public var beatEnergy = 0.6
    public var beatFromMusic = false
    public var excitement = 0.0

    public init() {}

    public func beatPhase(at time: Double) -> Double? {
        beatAnchor.map { fract($0.phase + (time - $0.time) * targetBPM / 60) }
    }
}

/// The behavioral state machine.
///
/// Each tick it turns a `Perception` into a desired state using a priority list
/// (physical handling → one-shot completion → pets → cursor → audio → typing →
/// inactivity → idle micro-actions). Hysteresis and minimum durations come from
/// one-shot lengths, cooldowns and the smoothed inputs, so it never flickers.
///
/// To add a behavior: add a `BuddyState`, a clip, and a rule in `decide`.
public final class BehaviorEngine {
    public private(set) var state: BuddyState = .idle
    public private(set) var variant = 0
    public private(set) var stateStart = 0.0

    private var rng: SeededRandom
    private var queue: [(BuddyState, Int)] = []
    private var lastTick: Double?

    // Cooldowns and schedules
    private var lastSurprise = -1e9
    private var lastHappy = -1e9
    private var nextIdleAction: Double?
    private var nextSitShift = 0.0
    private var cursorNearSince: Double?
    private var cursorFarSince: Double?
    private var curiousStart = 0.0
    private var curiousCooldownUntil = 0.0
    private var lastSpeechSeen = -1e9
    private var episodeUntil = 0.0
    private var inPopcorn = false

    // Snacks: each one fills them up a bit; it wears off over a few minutes.
    public private(set) var fullness = 0.0
    public static let fullAt = 5.0
    /// Five snacks in a row and they're full (it wears off at one snack per 2.5 minutes).
    public var isFull: Bool { fullness > Self.fullAt - 0.5 }
    private var feedSerial = 0

    // Gaze
    private var attentionUntil = 0.0
    private var attentionStart = 0.0
    private var ignoreCursorUntil = 0.0
    private var glanceTarget: Vec2?
    private var glanceUntil = 0.0
    private var nextGlance = 3.0

    // Walking
    private var walkRemaining = 0.0
    private var walkDir = 1.0

    public init(seed: UInt64 = 42) { rng = SeededRandom(seed: seed) }

    public func update(_ p: Perception, _ s: BehaviorSettings) -> BehaviorOutput {
        let dt = clamp(p.now - (lastTick ?? p.now), 0, 0.5)
        lastTick = p.now
        if nextIdleAction == nil { nextIdleAction = p.now + rng.range(6, 12) }

        fullness = max(0, fullness - dt / 150)      // one snack's worth every 2.5 minutes
        let (next, v) = decide(p, s, dt: dt)
        if next != state || v != variant {
            if next != state { stateStart = p.now }
            state = next
            variant = v
        }

        var out = BehaviorOutput()
        out.state = state
        out.variant = variant
        out.lookTarget = look(p, s)
        out.excitement = p.audio.excitement
        if state == .walk { out.walkSpeed = walkDir * 34 * (p.characterSize / 160) * clamp(s.intensity, 0.7, 1.3) }

        if p.audio.kind == .music, s.musicReactions, p.audio.bpm > 0 {
            // Fold into a danceable range; phase scales with the same factor.
            var fold = 1.0
            while p.audio.bpm * fold > 165 { fold /= 2 }
            while p.audio.bpm * fold < 70 { fold *= 2 }
            out.targetBPM = p.audio.bpm * fold
            out.beatAnchor = (p.audio.beatPhase * fold, p.audio.wallTime)
            out.beatConfidence = p.audio.beatConfidence
            out.beatEnergy = p.audio.energy
            out.beatFromMusic = true
        } else {
            out.targetBPM = 100 + 8 * s.intensity
            out.beatEnergy = clamp(0.45 + 0.35 * p.typing.density, 0, 1)
        }
        return out
    }

    // MARK: - State selection

    private func decide(_ p: Perception, _ s: BehaviorSettings, dt: Double) -> (BuddyState, Int) {
        let now = p.now
        let elapsed = now - stateStart

        // 1. Being carried always wins; dropping always lands.
        if p.isDragging { queue.removeAll(); return (.carried, 0) }
        if state == .carried { return (.land, 0) }

        // 1b. A ringing alarm beats everything else; a running timer is held up
        //     (one-shots and pets still play, the clock comes back right after).
        if let tm = p.timer, tm.ringing { queue.removeAll(); return (.alarm, 0) }

        // Locked In: quietly studying, nothing else gets through.
        if p.mode == .lockedIn { queue.removeAll(); return (.study, 0) }

        // 1c. A snack: always worth stopping for (it even wakes them up), unless they're full.
        if let f = p.fed {
            queue.removeAll()
            feedSerial += 1
            let full = isFull
            if !full { fullness += 1 }
            return (.eat, EatClip.variant(f.food, favorite: f.favorite, refuse: full, serial: feedSerial))
        }

        // 2. Let one-shots finish (a pet can still interrupt calm ones).
        if let d = state.oneShotDuration, elapsed < d {
            let interruptible: Set<BuddyState> = [.lookAround, .stretch, .yawn]
            if !(p.clicked && interruptible.contains(state)) { return (state, variant) }
        }
        if state.oneShotDuration != nil, !queue.isEmpty { return queue.removeFirst() }

        // 3. Being clicked ("petted"). Sound asleep in Sleep mode, they don't wake up for it.
        if p.clicked, now - lastHappy > 1.0, p.mode != .sleep {
            lastHappy = now
            queue.removeAll()
            return (.happy, 0)
        }

        if p.timer != nil { queue.removeAll(); return (.timer, 0) }
        if state == .alarm { return (.happy, 0) }   // dismissed: a happy little hop

        // Modes that take over the whole day.
        switch p.mode {
        case .sleep: queue.removeAll(); return (.sleep, 1)
        case .work: return (.work, 0)
        case .reading: return (.study, 0)
        default: break
        }
        let headphones = p.mode == .headphones
        let calm = s.intensity < 0.8

        if s.paused { return (.idle, 0) }

        // 4. Cursor proximity: surprise, then curiosity.
        if let c = p.cursor, state != .sleep, !headphones {
            let size = p.characterSize
            let busy: Set<BuddyState> = [.dance, .popcorn, .walk]
            if !calm, c.distance < 0.42 * size, c.speed > 40, now - lastSurprise > 30, !busy.contains(state) {
                lastSurprise = now
                curiousStart = now
                return (.surprise, 0)
            }
            // Hysteresis: notice within 0.95× size, lose interest only beyond 1.3× size
            // for 1.5 s, and stay curious at least 2.5 s, so hovering at the edge
            // doesn't make him flicker between states.
            let enter = c.distance < 0.95 * size
            let stay = c.distance < 1.3 * size
            cursorFarSince = stay ? nil : (cursorFarSince ?? now)
            if state == .curious {
                let lostInterest = (cursorFarSince.map { now - $0 > 1.5 } ?? false) && elapsed > 2.5
                if now - curiousStart >= 10 {
                    curiousCooldownUntil = now + 20
                } else if !lostInterest {
                    return (.curious, 0)
                }
            } else if enter {
                cursorNearSince = cursorNearSince ?? now
                let lingering = now - (cursorNearSince ?? now) > (calm ? 2.5 : 1.2) || now - lastSurprise < 3
                if lingering, !busy.contains(state), now > curiousCooldownUntil {
                    curiousStart = now
                    return (.curious, 0)
                }
            } else if !stay {
                cursorNearSince = nil
            }
        } else {
            cursorNearSince = nil
            if state == .curious, elapsed < 2.5 { return (.curious, 0) }
        }

        // 5. Waking up when the user returns.
        if state == .sleep, p.secondsSinceInput < 2 {
            queue = [(.stretch, 0)]
            return (.yawn, 0)
        }

        // 6. Audio.
        let a = p.audio
        if s.musicReactions, a.kind == .music, !headphones { return (.dance, 1) }
        if s.speechReactions, !headphones {
            if a.kind == .speech || a.speechConfidence > 0.45 { lastSpeechSeen = now }
            let recentSpeech = now - lastSpeechSeen < 4
            if a.programSeconds > s.longformAfter, a.kind != .silence || recentSpeech {
                if now >= episodeUntil || !(state == .popcorn || state == .listen) {
                    // Alternate between munching popcorn and just watching.
                    inPopcorn = state == .popcorn || state == .listen ? !inPopcorn : rng.chance(0.5)
                    episodeUntil = now + (inPopcorn ? rng.range(25, 50) : rng.range(18, 35))
                }
                return (inPopcorn ? .popcorn : .listen, 0)
            }
            if a.kind == .speech || (recentSpeech && (state == .listen || state == .popcorn)) {
                return (.listen, 0)
            }
        }

        // 7. Sustained typing.
        if p.typing.isSustained { return (.dance, 0) }

        // 8. Inactivity: sit, then sleep.
        if p.secondsSinceInput > s.sleepAfter {
            if state == .sleep { return (.sleep, 0) }
            if state == .sit, elapsed > 15 {
                queue = [(.sleep, 0)]
                return (.yawn, 0)
            }
            return sitting(now)
        }
        if p.secondsSinceInput > s.sitAfter {
            if state == .sit, let next = nextIdleAction, now >= next {
                nextIdleAction = now + rng.range(20, 45)
                if rng.chance(0.25) {
                    queue = [(.sit, variant)]
                    return (.yawn, 0)
                }
            }
            return sitting(now)
        }
        if state == .sit || state == .sleep {
            // The user is back: get up, sometimes with a stretch.
            nextIdleAction = now + rng.range(6, 12)
            return rng.chance(0.4) ? (.stretch, 0) : (.idle, 0)
        }

        // 9. Walking continues until the planned distance is covered or the edge is reached.
        if state == .walk {
            walkRemaining -= 34 * (p.characterSize / 160) * dt
            let room = walkDir > 0 ? p.roomRight : p.roomLeft
            if walkRemaining > 0, room > 4, s.wander { return (.walk, walkDir > 0 ? 1 : 0) }
            nextIdleAction = now + rng.range(8, 16)
            return (.idle, 0)
        }

        // 10. Idle micro-behaviors.
        if let next = nextIdleAction, now >= next {
            nextIdleAction = now + rng.range(7, 16)
            let sleepy = p.secondsSinceInput > 60
            let roll = rng.unit()
            if roll < 0.32 { return (.lookAround, rng.chance(0.5) ? 0 : 1) }
            if roll < 0.40 { return (.stretch, 0) }
            if roll < (sleepy ? 0.55 : 0.46) { return (.yawn, 0) }
            if s.wander, roll > 0.9 {
                let canL = p.roomLeft > 60, canR = p.roomRight > 60
                if canL || canR {
                    walkDir = canL && canR ? (rng.chance(0.5) ? -1 : 1) : (canR ? 1 : -1)
                    let room = walkDir > 0 ? p.roomRight : p.roomLeft
                    walkRemaining = min(rng.range(50, 150) * p.characterSize / 160, room - 10)
                    return (.walk, walkDir > 0 ? 1 : 0)
                }
            }
        }
        return (.idle, 0)
    }

    private func sitting(_ now: Double) -> (BuddyState, Int) {
        if state != .sit {
            nextSitShift = now + rng.range(40, 90)
            return (.sit, Int(rng.unit() * 3) % 3)
        }
        if now >= nextSitShift {
            nextSitShift = now + rng.range(40, 90)
            return (.sit, (variant + 1 + Int(rng.unit() * 2)) % 3)
        }
        return (.sit, variant)
    }

    // MARK: - Gaze

    private func cursorDirection(_ c: CursorInfo, size: Double) -> Vec2 {
        let mag = 0.45 + 0.55 * (1 - ramp(c.distance, 0.5 * size, 4 * size))
        return c.offset.normalized * mag
    }

    private func look(_ p: Perception, _ s: BehaviorSettings) -> Vec2? {
        let now = p.now
        switch state {
        case .listen, .popcorn:
            return p.screenCenterDirection.normalized * 0.8
        case .sleep, .stretch, .yawn, .lookAround, .carried, .land, .alarm, .eat, .study:
            return nil
        case .curious, .surprise:
            return p.cursor.map { cursorDirection($0, size: p.characterSize) }
        default:
            break
        }
        if s.paused || p.mode != .normal && p.mode != .work { return p.mode == .headphones ? glance(p) : nil }
        let calm = s.intensity < 0.8
        if let c = p.cursor, c.distance < 4 * p.characterSize, now > ignoreCursorUntil, p.mode == .normal {
            if c.speed > 60 {
                if now > attentionUntil {
                    // A new movement nearby: notice it most of the time (less often when calm).
                    if rng.chance(calm ? 0.35 : 0.7) {
                        attentionStart = now
                    } else {
                        ignoreCursorUntil = now + 3
                        return glance(p)
                    }
                }
                attentionUntil = now + 2.5
            }
            if now - attentionStart > 9, now < attentionUntil {
                ignoreCursorUntil = now + 12           // got bored of the cursor
                attentionUntil = now
            }
            if now < attentionUntil { return cursorDirection(c, size: p.characterSize) * (calm ? 0.6 : 1) }
        }
        return glance(p)
    }

    private func glance(_ p: Perception) -> Vec2? {
        let now = p.now
        if now >= nextGlance {
            nextGlance = now + rng.range(4, 10)
            glanceUntil = now + rng.range(1, 2.5)
            glanceTarget = rng.chance(0.4) ? p.screenCenterDirection.normalized * 0.7
                : Vec2(rng.range(-0.9, 0.9), rng.range(-0.3, 0.6))
        }
        return now < glanceUntil ? glanceTarget : nil
    }
}
