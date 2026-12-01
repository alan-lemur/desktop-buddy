import Foundation

/// Props the character can hold. Renderers decide how each looks.
public enum Prop: Int, Sendable {
    case none
    case popcorn
    case clock
    case food
    case laptop
    case book
}

/// A complete, renderer-agnostic description of the character's body at one instant.
///
/// Clips produce poses; the animator blends them; a `CharacterRenderer` draws them.
/// Because behaviors and clips only ever speak in `Pose` parameters, the artwork
/// can be replaced without touching behavior logic.
///
/// Character space: units, origin at the feet (ground), +y up. The default rig is
/// about 104 units tall. Angles are radians.
public struct Pose: Equatable, Sendable {
    // Whole body
    public var rootX = 0.0          // horizontal offset (units)
    public var rootY = 0.0          // vertical offset; >0 = in the air
    public var lean = 0.0           // body rotation about the hips; + leans toward +x
    public var stretch = 0.0        // + taller/thinner, - squashed
    public var turn = 0.0           // -1...1 face turned toward -x / +x (2.5D)
    public var spin = 0.0           // 0...1 full turn; 0 and 1 face the viewer
    public var sit = 0.0            // 0 standing ... 1 sitting
    public var lie = 0.0            // 0 upright ... 1 lying down asleep, curled up the way that animal sleeps

    // Head / face
    public var headTilt = 0.0       // rotation of the face + sprout; + tilts toward +x
    public var headNod = 0.0        // 0...1 face lowered
    public var eyeOpen = 1.0        // 0 closed ... 1 open (blink overlay multiplies this)
    public var eyeHappy = 0.0       // 0...1 "^ ^" eyes
    public var eyeWide = 0.0        // 0...1 surprised enlargement
    public var pupilX = 0.0         // -1...1
    public var pupilY = 0.0         // -1...1
    public var mouthOpen = 0.0      // 0...1
    public var mouthSmile = 0.35    // -1 frown ... 1 big smile
    public var blush = 0.0          // 0...1

    // Limbs. Arm angles are measured from straight down; positive swings the arm
    // outward (away from the body), negative swings it across the front.
    public var armLAngle = 0.3
    public var armLBend = 0.2
    public var armRAngle = 0.3
    public var armRBend = 0.2
    public var legLAngle = 0.0      // swing of the leg; + swings outward
    public var legRAngle = 0.0
    public var legLLift = 0.0       // foot raise (units)
    public var legRLift = 0.0

    // Secondary
    public var sproutBend = 0.0     // added by the animator's spring
    public var prop: Prop = .none
    public var propAmount = 0.0     // 0...1 visibility of the prop
    public var propPhase = 0.0      // prop-specific animation (a book's page turning)
    public var headphones = 0.0     // 0...1 headphones on
    /// What the held clock shows (only drawn when `prop == .clock`).
    public var clock = ClockFace()
    /// The snack being eaten (only drawn when `prop == .food`).
    public var food = HeldFood()

    public init() {}

    public static let neutral = Pose()

    /// Approximate largest on-screen displacement (in pose units) between two poses.
    /// Used to skip redrawing frames that would look identical.
    public func visualDistance(to o: Pose) -> Double {
        var d = 0.0
        @inline(__always) func m(_ a: Double, _ b: Double, _ k: Double) { d = max(d, abs(a - b) * k) }
        m(rootX, o.rootX, 1); m(rootY, o.rootY, 1); m(lean, o.lean, 80); m(stretch, o.stretch, 88)
        m(turn, o.turn, 8); m(spin, o.spin, 60); m(sit, o.sit, 9)
        m(headTilt, o.headTilt, 30); m(headNod, o.headNod, 5)
        m(eyeOpen, o.eyeOpen, 14); m(eyeHappy, o.eyeHappy, 14); m(eyeWide, o.eyeWide, 3)
        m(pupilX, o.pupilX, 3); m(pupilY, o.pupilY, 3.5)
        m(mouthOpen, o.mouthOpen, 13); m(mouthSmile, o.mouthSmile, 5); m(blush, o.blush, 4)
        m(armLAngle, o.armLAngle, 23); m(armRAngle, o.armRAngle, 23)
        m(armLBend, o.armLBend, 9); m(armRBend, o.armRBend, 9)
        m(legLAngle, o.legLAngle, 13); m(legRAngle, o.legRAngle, 13)
        m(legLLift, o.legLLift, 1); m(legRLift, o.legRLift, 1)
        m(sproutBend, o.sproutBend, 16); m(propAmount, o.propAmount, 20)
        m(lie, o.lie, 40); m(propPhase, o.propPhase, 20); m(headphones, o.headphones, 20)
        if prop != o.prop { d = max(d, 20) }
        if prop == .clock {
            let a = clock, b = o.clock
            if a.text != b.text || a.style != b.style || a.blinkOff != b.blinkOff || a.ringing != b.ringing { d = max(d, 20) }
            m(a.progress, b.progress, 60); m(a.shake, b.shake, 25)
        }
        if prop == .food {
            if food.kind != o.food.kind || food.bites != o.food.bites { d = max(d, 20) }
            m(food.lift, o.food.lift, 30); m(food.drop, o.food.drop, 1)
        }
        return d
    }

    /// Linear blend of two poses. Discrete fields switch at the midpoint,
    /// except the prop, which stays visible while either side shows it.
    public static func blend(_ a: Pose, _ b: Pose, _ t: Double) -> Pose {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var p = Pose()
        p.rootX = lerp(a.rootX, b.rootX, t)
        p.rootY = lerp(a.rootY, b.rootY, t)
        p.lean = lerp(a.lean, b.lean, t)
        p.stretch = lerp(a.stretch, b.stretch, t)
        p.turn = lerp(a.turn, b.turn, t)
        // Spin is circular: blend along the shortest path.
        p.spin = a.spin + wrapHalf(b.spin - a.spin) * t
        p.sit = lerp(a.sit, b.sit, t)
        p.lie = lerp(a.lie, b.lie, t)
        p.propPhase = lerp(a.propPhase, b.propPhase, t)
        p.headphones = lerp(a.headphones, b.headphones, t)
        p.headTilt = lerp(a.headTilt, b.headTilt, t)
        p.headNod = lerp(a.headNod, b.headNod, t)
        p.eyeOpen = lerp(a.eyeOpen, b.eyeOpen, t)
        p.eyeHappy = lerp(a.eyeHappy, b.eyeHappy, t)
        p.eyeWide = lerp(a.eyeWide, b.eyeWide, t)
        p.pupilX = lerp(a.pupilX, b.pupilX, t)
        p.pupilY = lerp(a.pupilY, b.pupilY, t)
        p.mouthOpen = lerp(a.mouthOpen, b.mouthOpen, t)
        p.mouthSmile = lerp(a.mouthSmile, b.mouthSmile, t)
        p.blush = lerp(a.blush, b.blush, t)
        p.armLAngle = lerp(a.armLAngle, b.armLAngle, t)
        p.armLBend = lerp(a.armLBend, b.armLBend, t)
        p.armRAngle = lerp(a.armRAngle, b.armRAngle, t)
        p.armRBend = lerp(a.armRBend, b.armRBend, t)
        p.legLAngle = lerp(a.legLAngle, b.legLAngle, t)
        p.legRAngle = lerp(a.legRAngle, b.legRAngle, t)
        p.legLLift = lerp(a.legLLift, b.legLLift, t)
        p.legRLift = lerp(a.legRLift, b.legRLift, t)
        p.sproutBend = lerp(a.sproutBend, b.sproutBend, t)
        if a.prop == b.prop {
            p.prop = a.prop
            p.propAmount = lerp(a.propAmount, b.propAmount, t)
        } else if b.prop != .none {
            p.prop = b.prop
            p.propAmount = b.propAmount * t
        } else {
            p.prop = a.prop
            p.propAmount = a.propAmount * (1 - t)
        }
        p.clock = b.prop == .clock ? b.clock : a.clock
        p.food = b.prop == .food ? b.food : a.food
        return p
    }
}
