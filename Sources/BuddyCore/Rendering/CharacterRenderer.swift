import CoreGraphics

/// Draws a character from a `Pose`. This is the only place that knows what the
/// character looks like: implement this protocol to swap the artwork (vector,
/// sprite sheets, ...) without touching animation or behavior code.
public protocol CharacterRenderer {
    /// Height of the rig in pose units (used to map the user's size setting to a scale).
    var unitHeight: Double { get }

    /// Draw into `ctx`. `origin` is the ground point under the character in the
    /// context's coordinates (y up); `scale` is points per pose unit.
    func draw(pose: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat)

    /// Whether a point (pose units, relative to the ground origin) is on the character.
    /// Used for click-through: everywhere else, clicks pass to the apps below.
    func hitTest(_ point: Vec2, pose: Pose) -> Bool
}
