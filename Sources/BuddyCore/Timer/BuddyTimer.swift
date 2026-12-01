import Foundation

/// How the clock the character holds is drawn.
public enum ClockStyle: String, CaseIterable, Sendable {
    case alarm, digital, tomato, hourglass

    public var displayName: String {
        switch self {
        case .alarm: return "Alarm Clock"
        case .digital: return "Digital"
        case .tomato: return "Kitchen Timer"
        case .hourglass: return "Hourglass"
        }
    }
}

/// Everything needed to draw the held clock for one frame.
public struct ClockFace: Equatable, Sendable {
    public var style: ClockStyle = .alarm
    /// What a digital readout shows ("4:32", "1:02:03").
    public var text = "0:00"
    /// Countdown: fraction of the time used up (0 → 1). Stopwatch: position within the current minute.
    public var progress = 0.0
    public var countdown = true
    /// Paused clocks blink their readout; this is the "off" half of the blink.
    public var blinkOff = false
    public var ringing = false
    /// -1...1 wobble while ringing; set by the animation clip each frame.
    public var shake = 0.0
    public init() {}
}

/// What the behavior engine and animation need to know about a running timer.
public struct TimerCue: Equatable, Sendable {
    public var face = ClockFace()
    /// 0 calm ... 1 about to ring (countdowns only).
    public var urgency = 0.0
    /// Position within the current hop (0 → 1), nil when the character should stand still.
    /// Hops land on whole seconds of the countdown, so they feel like a ticking clock.
    public var hopPhase: Double?
    /// Hops per second (0.5, 1 or 2); bigger hops as the end gets closer.
    public var hopRate = 0.0
    public var ringing = false
    public init() {}
}

/// A countdown timer or stopwatch. Pure value type driven by a monotonic clock
/// (`now` in seconds), so it is trivially testable and identical on every platform.
public struct BuddyTimer: Sendable, Equatable {
    public enum Mode: Sendable, Equatable { case countdown(Double), stopwatch }
    public enum Phase: Sendable, Equatable { case off, running, paused, ringing }
    public enum Event: Sendable, Equatable { case finished, silenced }

    /// The alarm stops by itself after this long if nobody dismisses it.
    public static let ringLimit = 60.0

    public private(set) var mode: Mode = .stopwatch
    public private(set) var phase: Phase = .off
    public private(set) var ringStart = 0.0
    private var runStart = 0.0      // start of the current running stretch
    private var banked = 0.0        // elapsed time from earlier stretches (before pauses)

    public init() {}

    public var isActive: Bool { phase != .off }
    public var isCountdown: Bool { if case .countdown = mode { return true } else { return false } }
    public var duration: Double? { if case let .countdown(d) = mode { return d } else { return nil } }

    // MARK: Control

    public mutating func startCountdown(_ seconds: Double, now: Double) {
        mode = .countdown(max(1, seconds)); phase = .running; runStart = now; banked = 0
    }

    public mutating func startStopwatch(now: Double) {
        mode = .stopwatch; phase = .running; runStart = now; banked = 0
    }

    public mutating func pause(now: Double) {
        guard phase == .running else { return }
        banked += now - runStart; phase = .paused
    }

    public mutating func resume(now: Double) {
        guard phase == .paused else { return }
        runStart = now; phase = .running
    }

    public mutating func togglePause(now: Double) {
        if phase == .running { pause(now: now) } else if phase == .paused { resume(now: now) }
    }

    /// Stop everything (also dismisses a ringing alarm).
    public mutating func stop() { phase = .off; banked = 0 }

    /// Call regularly. Reports when a countdown reaches zero and when the alarm gives up.
    public mutating func update(now: Double) -> Event? {
        switch phase {
        case .running:
            if let d = duration, elapsed(now: now) >= d {
                phase = .ringing; ringStart = runStart + (d - banked); banked = d
                return .finished
            }
        case .ringing:
            if now - ringStart >= Self.ringLimit { phase = .off; return .silenced }
        default: break
        }
        return nil
    }

    // MARK: Readouts

    public func elapsed(now: Double) -> Double {
        switch phase {
        case .running: return banked + max(0, now - runStart)
        case .paused, .ringing: return banked
        case .off: return 0
        }
    }

    public func remaining(now: Double) -> Double? {
        duration.map { max(0, $0 - elapsed(now: now)) }
    }

    /// The final stretch in which the character gets excited: a quarter of the
    /// timer, 8–60 s, a multiple of 4 so hop-rate changes land on whole seconds.
    public static func rampWindow(for duration: Double) -> Double {
        clamp((duration * 0.25 / 4).rounded() * 4, 8, 60)
    }

    public func urgency(now: Double) -> Double {
        guard let d = duration, let r = remaining(now: now) else { return 0 }
        if phase == .ringing { return 1 }
        return clamp(1 - r / Self.rampWindow(for: d), 0, 1)
    }

    /// "m:ss", or "h:mm:ss" from an hour up. Countdowns round up so "0:00" only shows at the end.
    public static func format(_ seconds: Double, roundUp: Bool) -> String {
        let s = Int(roundUp ? ceil(seconds - 1e-6) : floor(seconds + 1e-6))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    public func displayText(now: Double) -> String {
        if let r = remaining(now: now) { return Self.format(r, roundUp: true) }
        return Self.format(elapsed(now: now), roundUp: false)
    }

    /// Everything the character needs this frame, or nil when no timer is showing.
    public func cue(now: Double, style: ClockStyle) -> TimerCue? {
        guard isActive else { return nil }
        var c = TimerCue()
        let e = elapsed(now: now)
        c.face.style = style
        c.face.text = displayText(now: now)
        c.face.countdown = isCountdown
        c.face.ringing = phase == .ringing
        c.face.blinkOff = phase == .paused && fract(now / 1.2) > 0.6
        c.ringing = phase == .ringing
        if let d = duration, let r = remaining(now: now) {
            c.face.progress = clamp(e / d, 0, 1)
            c.urgency = urgency(now: now)
            let w = Self.rampWindow(for: d)
            if phase == .running, r < w, r > 0 {
                c.hopRate = r > w / 2 ? 0.5 : (r > 5 ? 1 : 2)
                c.hopPhase = 1 - fract(r * c.hopRate)
            }
        } else {
            c.face.progress = fract(e / 60)
            // A little celebratory hop each time the stopwatch passes a full minute.
            if phase == .running, e > 1, fract(e / 60) * 60 < 0.8 { c.hopPhase = fract(e / 60) * 60 / 0.8; c.hopRate = 1 }
        }
        return c
    }
}

public extension BuddyTimer {
    /// Parses what someone types for a custom timer: "5" (minutes), "7:30", "1:05:00",
    /// "90s", "2m", "1h 30m", "1.5h". Returns seconds, or nil if it makes no sense.
    static func parseDuration(_ raw: String) -> Double? {
        let s = raw.lowercased().trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return nil }
        if s.contains(":") {
            let parts = s.split(separator: ":", omittingEmptySubsequences: false).map { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard parts.count <= 3, parts.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
            let total = parts.reduce(0.0) { $0 * 60 + $1! }
            return total > 0 ? total : nil
        }
        if let m = Double(s) { return m > 0 ? m * 60 : nil }
        var total = 0.0, number = "", matched = false
        for ch in s + " " {
            if ch.isNumber || ch == "." { number.append(ch); continue }
            if ch == " " && number.isEmpty { continue }
            guard let v = Double(number) else { if ch.isLetter { return nil }; continue }
            switch ch {
            case "h": total += v * 3600
            case "m": total += v * 60
            case "s": total += v
            case " ": continue          // "1h 30" waits for its unit
            default: return nil
            }
            matched = true; number = ""
        }
        guard number.isEmpty, matched, total > 0 else { return nil }
        return total
    }
}
