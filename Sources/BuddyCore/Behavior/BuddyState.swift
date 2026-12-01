import Foundation

/// Every high-level thing the character can be doing. The behavior engine picks
/// one; the clip library maps each to an animation.
public enum BuddyState: String, CaseIterable, Sendable {
    case idle
    case lookAround
    case stretch
    case yawn
    case sit
    case sleep
    case dance
    case listen
    case popcorn
    case surprise
    case curious
    case happy
    case walk
    case carried
    case land
    case timer      // holding up the clock while a timer / stopwatch runs
    case alarm      // the countdown finished: jumping with a ringing clock
    case eat        // munching a snack someone gave them (variant encodes which; see EatClip)
    case work       // typing on a laptop (Work Focus)
    case study      // reading a book (Reading Focus, Locked In)

    /// Fixed duration for one-shot states; nil for states that loop until the
    /// behavior engine changes its mind. Shared by clips and the engine so both
    /// agree on when a one-shot ends.
    public var oneShotDuration: Double? {
        switch self {
        case .lookAround: return 4.6
        case .stretch: return 3.2
        case .yawn: return 2.8
        case .surprise: return 1.3
        case .happy: return 1.8
        case .land: return 0.7
        case .eat: return 4.4
        default: return nil
        }
    }

    /// Human-friendly description used by the menu bar header.
    public var caption: String {
        switch self {
        case .idle, .lookAround: return "hanging out"
        case .stretch: return "stretching"
        case .yawn: return "yawning"
        case .sit: return "sitting"
        case .sleep: return "napping"
        case .dance: return "dancing"
        case .listen: return "listening"
        case .popcorn: return "watching with popcorn"
        case .surprise: return "startled"
        case .curious: return "curious"
        case .happy: return "happy"
        case .walk: return "strolling"
        case .carried: return "being carried"
        case .land: return "landing"
        case .timer: return "keeping time"
        case .alarm: return "ringing the alarm!"
        case .eat: return "having a snack"
        case .work: return "working"
        case .study: return "studying"
        }
    }
}

/// Beat information handed to dance animations.
public struct BeatInfo: Sendable {
    public var phase: Double = 0        // continuous beat count (fractional part = position in beat)
    public var bpm: Double = 104
    public var energy: Double = 0.6     // 0...1
    public var fromMusic = false
    public init() {}
}
