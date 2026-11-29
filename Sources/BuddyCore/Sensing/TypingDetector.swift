import Foundation

public struct TypingStatus: Equatable, Sendable {
    /// A key was pressed very recently.
    public var isTyping = false
    /// How long the current typing session has lasted (pauses up to `maxGap` don't break it).
    public var sessionSeconds = 0.0
    /// Fraction of the session spent actively typing (filters out isolated keystrokes).
    public var density = 0.0
    /// The session is long and dense enough to count as "sustained typing".
    public var isSustained = false
    public init() {}
}

/// Turns "seconds since the last key press" samples into a sustained-typing signal.
///
/// It never sees which keys were pressed — only the time since the last one, which
/// macOS exposes without any permission via `CGEventSource.secondsSinceLastEventType`.
public struct TypingDetector: Sendable {
    /// Seconds of continuous typing before the character starts dancing.
    public var sustainThreshold: Double
    /// A pause longer than this ends the typing session.
    public var maxGap: Double = 6
    /// Keys within this window count as "actively typing" for density.
    public var activeWindow: Double = 1.2
    /// Minimum fraction of active samples for a session to count as sustained.
    public var minDensity: Double = 0.45
    /// After a session is sustained, the dance stops once the user pauses this long.
    public var stopAfterPause: Double = 2.5

    private var sessionStart: Double?
    private var activeSamples = 0
    private var totalSamples = 0

    public init(sustainThreshold: Double = 40) { self.sustainThreshold = sustainThreshold }

    public mutating func update(now: Double, secondsSinceKey: Double) -> TypingStatus {
        var s = TypingStatus()
        s.isTyping = secondsSinceKey < activeWindow
        if secondsSinceKey > maxGap {
            sessionStart = nil
            activeSamples = 0
            totalSamples = 0
            return s
        }
        if sessionStart == nil {
            sessionStart = now - secondsSinceKey
            activeSamples = 0
            totalSamples = 0
        }
        totalSamples += 1
        if s.isTyping { activeSamples += 1 }
        s.sessionSeconds = now - (sessionStart ?? now)
        s.density = Double(activeSamples) / Double(max(totalSamples, 1))
        s.isSustained = s.sessionSeconds >= sustainThreshold && s.density >= minDensity
            && secondsSinceKey < stopAfterPause
        return s
    }
}
