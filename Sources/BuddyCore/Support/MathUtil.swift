import Foundation

// MARK: - Scalar helpers

@inline(__always) public func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

@inline(__always) public func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(max(x, lo), hi) }

/// Hermite smoothstep on [0, 1].
@inline(__always) public func smoothstep(_ t: Double) -> Double {
    let x = clamp(t, 0, 1)
    return x * x * (3 - 2 * x)
}

/// Linear ramp: 0 at `lo`, 1 at `hi`, clamped.
@inline(__always) public func ramp(_ x: Double, _ lo: Double, _ hi: Double) -> Double {
    clamp((x - lo) / (hi - lo), 0, 1)
}

/// Fractional part in [0, 1).
@inline(__always) public func fract(_ x: Double) -> Double { x - floor(x) }

/// Wraps a phase difference into [-0.5, 0.5).
@inline(__always) public func wrapHalf(_ x: Double) -> Double { fract(x + 0.5) - 0.5 }

/// Frame-rate independent exponential approach. `rate` is in 1/seconds.
@inline(__always) public func approach(_ current: Double, _ target: Double, rate: Double, dt: Double) -> Double {
    current + (target - current) * (1 - exp(-rate * dt))
}

/// A short "pulse" that peaks at f=0 and decays: used for on-beat accents.
@inline(__always) public func beatPulse(_ f: Double, sharpness: Double = 6) -> Double { exp(-fract(f) * sharpness) }

// MARK: - Vector

public struct Vec2: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    public static let zero = Vec2(0, 0)
    public var length: Double { (x * x + y * y).squareRoot() }
    public var normalized: Vec2 { let l = length; return l > 1e-9 ? Vec2(x / l, y / l) : .zero }
    public static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x + b.x, a.y + b.y) }
    public static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    public static func * (a: Vec2, s: Double) -> Vec2 { Vec2(a.x * s, a.y * s) }
    public static func lerp(_ a: Vec2, _ b: Vec2, _ t: Double) -> Vec2 { Vec2(BuddyCore.lerp(a.x, b.x, t), BuddyCore.lerp(a.y, b.y, t)) }
}

// MARK: - Deterministic randomness

/// SplitMix64: tiny, fast, seedable. Behavior and animation use seeded RNGs so
/// tests are reproducible and the character never runs in lock-step patterns.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    public mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }
    public mutating func chance(_ p: Double) -> Bool { unit() < p }
}

/// Integer hash → [-1, 1]. Stateless, so animation curves are pure functions of time.
@inline(__always) public func hashNoise(_ i: Int, _ seed: Int) -> Double {
    var x = UInt64(bitPattern: Int64(truncatingIfNeeded: i &* 374_761_393 &+ seed &* 668_265_263))
    x = (x ^ (x >> 13)) &* 1_274_126_177
    x ^= x >> 16
    return Double(x & 0xFFFF) / 65535.0 * 2 - 1
}

/// Smooth 1D value noise in [-1, 1]. Gives organic drift without visible loops.
public func smoothNoise(_ t: Double, seed: Int = 0) -> Double {
    let i = Int(floor(t))
    let f = t - floor(t)
    let u = f * f * (3 - 2 * f)
    return lerp(hashNoise(i, seed), hashNoise(i + 1, seed), u)
}

/// Keyframe track evaluated with smoothstep easing between keys.
/// `keys` must be sorted by time.
public func keyframes(_ keys: [(Double, Double)], at t: Double) -> Double {
    guard let first = keys.first else { return 0 }
    if t <= first.0 { return first.1 }
    for i in 1..<keys.count {
        let (t1, v1) = keys[i]
        if t <= t1 {
            let (t0, v0) = keys[i - 1]
            return lerp(v0, v1, smoothstep((t - t0) / max(t1 - t0, 1e-6)))
        }
    }
    return keys[keys.count - 1].1
}
