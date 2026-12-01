import Foundation

/// Everything a clip may read while producing a pose.
public struct AnimContext: Sendable {
    /// Seconds since this clip started playing.
    public var localTime: Double = 0
    /// Animator clock (seconds since launch). Useful for noise that should not
    /// restart when the clip restarts.
    public var globalTime: Double = 0
    /// Global animation intensity (Calm ≈ 0.6, Normal = 1, Lively ≈ 1.35).
    public var intensity: Double = 1
    public var beat = BeatInfo()
    /// Where the character wants to look, as a direction in character space
    /// (x right, y up), magnitude 0...1. Nil = no particular target.
    public var lookTarget: Vec2?
    /// Clip variant chosen by the behavior engine (sitting position, walk direction, ...).
    public var variant: Int = 0
    /// Recent audio "jolt" 0...1 (a loud moment in a movie, for example).
    public var excitement: Double = 0
    /// Horizontal drag velocity in px/s while being carried.
    public var dragVelocity: Double = 0
    /// The running timer, when the character is holding the clock.
    public var timer: TimerCue?
    /// The animator's smoothed look direction: use it for anything that should
    /// turn toward the cursor gradually instead of flipping.
    public var smoothLook = Vec2.zero
    public init() {}
}

/// A procedural animation: a pure function from time/context to a pose.
///
/// Clips never touch rendering or behavior; they only describe body parameters.
/// Add a new animation by adding a type that conforms to this protocol and
/// mapping a `BuddyState` to it in `ClipLibrary`.
public protocol AnimationClip: Sendable {
    var name: String { get }
    /// Nil for looping clips.
    var duration: Double? { get }
    /// Crossfade time when this clip becomes active.
    var blendIn: Double { get }
    /// 0...1 how strongly the animator's look-at overlay may steer eyes/face.
    var lookWeight: Double { get }
    /// Whether the automatic blink overlay applies.
    var blinks: Bool { get }
    func pose(_ ctx: AnimContext) -> Pose
    /// Particles to spawn between `ctx.localTime - dt` and `ctx.localTime`.
    func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn]
}

public extension AnimationClip {
    var duration: Double? { nil }
    var blendIn: Double { 0.45 }
    var lookWeight: Double { 1 }
    var blinks: Bool { true }
    func emissions(_ ctx: AnimContext, dt: Double) -> [ParticleSpawn] { [] }
}

/// True once when the clip clock crosses `t` (for event-style emissions).
@inline(__always) func crossed(_ t: Double, _ ctx: AnimContext, _ dt: Double) -> Bool {
    ctx.localTime >= t && ctx.localTime - dt < t
}

/// True once every `period` seconds (offset by `phase`).
@inline(__always) func every(_ period: Double, phase: Double = 0, _ ctx: AnimContext, _ dt: Double) -> Bool {
    let a = floor((ctx.localTime - dt - phase) / period)
    let b = floor((ctx.localTime - phase) / period)
    return b > a && ctx.localTime - phase >= 0
}
