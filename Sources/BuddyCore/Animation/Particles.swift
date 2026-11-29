import Foundation

/// Little expressive effects that float off the character: music notes, Z's,
/// popcorn kernels, hearts, "!" and "?". They are character artwork, not UI.
public enum ParticleKind: Int, Sendable {
    case note, zee, kernel, heart, bang, question, sparkle
}

public struct Particle: Sendable {
    public var kind: ParticleKind
    public var position: Vec2       // character units, relative to the ground origin
    public var velocity: Vec2       // units / second
    public var gravity: Double
    public var age: Double = 0
    public var life: Double
    public var rotation: Double
    public var spinRate: Double
    public var scale: Double
    public var wobble: Double       // horizontal sway amplitude

    /// 0...1 opacity: quick fade-in, slow fade-out.
    public var alpha: Double {
        let t = age / life
        return min(1, t / 0.12) * (1 - smoothstep((t - 0.6) / 0.4))
    }
}

/// A request from a clip to spawn a particle near a body landmark.
public struct ParticleSpawn: Sendable {
    public enum Anchor: Sendable { case head, mouth, hands, feet }
    public var kind: ParticleKind
    public var anchor: Anchor
    public init(_ kind: ParticleKind, at anchor: Anchor) { self.kind = kind; self.anchor = anchor }
}

public struct ParticleSystem: Sendable {
    public private(set) var particles: [Particle] = []
    public var maxParticles = 24
    private var rng = SeededRandom(seed: 99)

    public init() {}

    /// `at` overrides the anchor point (pose units) for characters whose head or
    /// mouth is not where Sprig's is.
    public mutating func spawn(_ s: ParticleSpawn, pose: Pose, at: Vec2? = nil) {
        guard particles.count < maxParticles else { return }
        let bodyY = -9 * pose.sit + pose.rootY
        var p: Vec2
        var v: Vec2
        var gravity = 0.0
        var life = 2.2
        var scale = 1.0
        switch s.anchor {
        case .head: p = at.map { Vec2($0.x + rng.range(-6, 8), $0.y) } ?? Vec2(pose.rootX + rng.range(4, 22), bodyY + 92)
        case .mouth: p = at ?? Vec2(pose.rootX + 4, bodyY + 48)
        case .hands: p = Vec2(pose.rootX + rng.range(-24, 24), bodyY + 40)
        case .feet: p = Vec2(pose.rootX + rng.range(-14, 14), 4)
        }
        switch s.kind {
        case .note:
            let c = at.map { Vec2($0.x, $0.y - 20) } ?? Vec2(pose.rootX, bodyY + 72)
            p = Vec2(c.x + (rng.chance(0.5) ? -1 : 1) * rng.range(26, 40), c.y + rng.range(-12, 13))
            v = Vec2(rng.range(-6, 6), rng.range(14, 20)); life = 1.9
        case .zee:
            v = Vec2(rng.range(5, 9), 9); life = 2.8; scale = rng.range(0.8, 1.1)
        case .kernel:
            p = p + Vec2(rng.range(-3, 3), 0)
            v = Vec2(rng.range(-14, 14), rng.range(14, 24)); gravity = -70; life = 1.1; scale = 0.8
        case .heart:
            v = Vec2(rng.range(-4, 4), 18); life = 1.6
        case .bang, .question:
            p = at.map { Vec2($0.x + 8, $0.y + 4) } ?? Vec2(pose.rootX + 18, bodyY + 98)
            v = Vec2(0, 7); life = 1.3; scale = 1.1
        case .sparkle:
            v = Vec2(rng.range(-8, 8), rng.range(8, 16)); life = 1.0; scale = rng.range(0.6, 1.0)
        }
        particles.append(Particle(kind: s.kind, position: p, velocity: v, gravity: gravity,
                                  life: life, rotation: rng.range(-0.3, 0.3),
                                  spinRate: s.kind == .kernel ? rng.range(-6, 6) : rng.range(-0.4, 0.4),
                                  scale: scale, wobble: s.kind == .zee || s.kind == .note ? 3 : 0))
    }

    public mutating func update(dt: Double) {
        guard !particles.isEmpty else { return }
        for i in particles.indices {
            particles[i].age += dt
            particles[i].velocity.y += particles[i].gravity * dt
            let wob = particles[i].wobble * cos(particles[i].age * 4) * dt * 4
            particles[i].position = particles[i].position + particles[i].velocity * dt + Vec2(wob, 0)
            particles[i].rotation += particles[i].spinRate * dt
        }
        particles.removeAll { $0.age >= $0.life || $0.position.y < -6 }
    }

    public mutating func removeAll() { particles.removeAll() }
}
