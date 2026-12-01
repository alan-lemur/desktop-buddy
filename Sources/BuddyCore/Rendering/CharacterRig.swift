import CoreGraphics
import Foundation

/// What a character rig may know each frame, beyond the pose itself.
public struct RigInfo: Sendable {
    public var state: BuddyState = .idle
    public var variant = 0
    public var elapsed = 0.0           // seconds in the current state
    public var dt = 1.0 / 60
    public var beatPhase = 0.0         // continuous beats from the animator's beat clock
    public var bpm = 104.0
    public var energy = 0.6
    public var music = false
    public var look: Vec2?
    public var intensity = 1.0
    public var dragVelocity = 0.0      // px/s while carried
    public var roomLeft = 80.0         // pose units available for group members to roam
    public var roomRight = 80.0
    public var anchorX: Double?        // character position in pose units, to keep group members in world space
    public var timer: TimerCue?        // set while a timer runs (the clock to hold, how excited to be)
    public var hat: String?            // id of the hat they're wearing (see `Hats`)
    public init() {}
}

/// A selectable character: artwork plus its own secondary motion and personality.
///
/// The behavior engine and animation clips are shared by every character. A rig
/// receives the shared `Pose` each frame and may reinterpret it (personality,
/// springy necks, tail physics, or an entire group of creatures), then draws.
/// To add a character, implement this protocol and list it in `CharacterCatalog`.
public protocol CharacterRig: AnyObject {
    /// Update secondary motion; return the pose that will be drawn.
    func update(dt: Double, pose: Pose, info: RigInfo) -> Pose
    func draw(pose: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat)
    func hitTest(_ point: Vec2, pose: Pose) -> Bool
    /// Where particles attached to the head / mouth should appear.
    func anchor(_ anchor: ParticleSpawn.Anchor, pose: Pose) -> Vec2?
    /// The point the character "looks from" (for cursor reactions).
    func face(pose: Pose) -> Vec2
    /// Generous bounds of everything drawn, in pose units relative to the ground origin.
    func contentBounds(pose: Pose) -> CGRect
    /// How much secondary motion happened last frame (pose units). Lets the app
    /// skip redraws only when nothing at all is moving.
    var motion: Double { get }
}

/// Sprig, the original character: the existing stateless renderer, unchanged.
public final class SprigRig: CharacterRig {
    var renderer = SprigRenderer()
    public init() {}
    public func update(dt: Double, pose: Pose, info: RigInfo) -> Pose {
        if renderer.hat?.id != info.hat { renderer.hat = Hats.find(info.hat) }
        return pose
    }
    public func draw(pose: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        renderer.draw(pose: pose, particles: particles, in: ctx, origin: origin, scale: scale)
    }
    public func hitTest(_ point: Vec2, pose: Pose) -> Bool { renderer.hitTest(point, pose: pose) }
    public func anchor(_ anchor: ParticleSpawn.Anchor, pose: Pose) -> Vec2? { nil }
    public func face(pose: Pose) -> Vec2 { Vec2(pose.rootX, pose.rootY + 58 - 9 * pose.sit) }
    public func contentBounds(pose: Pose) -> CGRect { CGRect(x: pose.rootX - 62, y: -4, width: 124, height: max(pose.rootY, 0) + 122) }
    public var motion: Double { 0 }
}

public enum CharacterID: String, CaseIterable, Sendable {
    case sprig, alpaca, fluffyBalls, lemur, snowFox
    case dog, cat, squirrel, hamster, cow, sheep, donkey, yak, rabbit, bear, elephant, koala, deer, raccoon, chicken, duck, owl, fish

    public var displayName: String {
        switch self {
        case .sprig: return "Sprig"
        case .alpaca: return "Alpaca"
        case .fluffyBalls: return "Fluffy Balls"
        case .lemur: return "Lemur"
        case .snowFox: return "Snow Fox"
        default: return rawValue.prefix(1).uppercased() + rawValue.dropFirst()
        }
    }

    /// Grammatical helper for captions ("Sprig is…", "Fluffy Balls are…").
    public var isPlural: Bool { self == .fluffyBalls }
}

public enum CharacterCatalog {
    public static func make(_ id: CharacterID) -> CharacterRig {
        switch id {
        case .sprig: return SprigRig()
        case .alpaca: return AlpacaRig()
        case .fluffyBalls: return FluffyBallsRig()
        case .lemur: return LemurRig()
        case .snowFox: return SnowFoxRig()
        default: return CritterRig(CritterSpec.of(id)!)
        }
    }
}
