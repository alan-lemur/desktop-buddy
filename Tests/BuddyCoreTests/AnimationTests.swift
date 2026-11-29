import CoreGraphics
import Testing
@testable import BuddyCore

@Test func blendEndpoints() {
    var a = Pose(); a.rootY = 0; a.armLAngle = 0
    var b = Pose(); b.rootY = 10; b.armLAngle = 2
    #expect(Pose.blend(a, b, 0) == a)
    #expect(Pose.blend(a, b, 1) == b)
    #expect(abs(Pose.blend(a, b, 0.5).rootY - 5) < 1e-9)
}

@Test func spinBlendsAlongShortestPath() {
    var a = Pose(); a.spin = 0.95
    var b = Pose(); b.spin = 0.05
    let mid = Pose.blend(a, b, 0.5).spin
    #expect(abs(fract(mid) - 0) < 1e-9 || abs(fract(mid) - 1) < 1e-9)
}

/// Every state transition should be continuous: no single frame may jump far.
@Test func transitionsAreSmooth() {
    let anim = Animator(seed: 1)
    var inputs = AnimatorInputs()
    inputs.beatFromMusic = true
    var prev = anim.update(dt: 1.0 / 60, inputs: inputs)
    var worst = 0.0
    for state in BuddyState.allCases + BuddyState.allCases.reversed() {
        anim.play(state)
        for _ in 0..<90 {
            let p = anim.update(dt: 1.0 / 60, inputs: inputs)
            worst = max(worst, abs(p.rootY - prev.rootY), abs(p.armLAngle - prev.armLAngle) * 10,
                        abs(p.sit - prev.sit) * 10, abs(p.lean - prev.lean) * 40)
            prev = p
        }
    }
    // Quick gestures (startle, being picked up) move arms up to ~0.4 rad per frame
    // (metric ≈ 4). A hard cut, e.g. arms snapping from rest to raised, scores > 20.
    #expect(worst < 6)
}

@Test func oneShotDurationsMatchClips() {
    for state in BuddyState.allCases {
        #expect(ClipLibrary.clip(for: state).duration == state.oneShotDuration)
    }
}

@Test func particlesSpawnAndExpire() {
    let anim = Animator(seed: 2)
    anim.play(.sleep)
    for _ in 0..<(60 * 6) { _ = anim.update(dt: 1.0 / 60, inputs: AnimatorInputs()) }
    #expect(anim.particles.particles.contains { $0.kind == .zee })
    anim.play(.idle)
    for _ in 0..<(60 * 5) { _ = anim.update(dt: 1.0 / 60, inputs: AnimatorInputs()) }
    #expect(anim.particles.particles.isEmpty)
}

@Test func beatClockLocksToObservedPhase() {
    var clock = BeatClock()
    let bpm = 128.0
    var truePhase = 0.37
    for _ in 0..<(60 * 8) {
        let dt = 1.0 / 60
        truePhase += dt * bpm / 60
        clock.steer(targetBPM: bpm, observedPhase: fract(truePhase), confidence: 0.9, dt: dt)
        clock.advance(dt: dt)
    }
    #expect(abs(clock.bpm - bpm) < 1)
    #expect(abs(wrapHalf(fract(clock.phase) - fract(truePhase))) < 0.05)
}

@Test func rendererHitTestAndDrawing() {
    let r = SprigRenderer()
    #expect(r.hitTest(Vec2(0, 45), pose: Pose()))
    #expect(!r.hitTest(Vec2(80, 45), pose: Pose()))
    #expect(!r.hitTest(Vec2(0, 140), pose: Pose()))
    // Smoke-test that every clip draws without trapping.
    let ctx = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let anim = Animator(seed: 3)
    for s in BuddyState.allCases {
        anim.play(s)
        let p = anim.update(dt: 0.5, inputs: AnimatorInputs())
        r.draw(pose: p, particles: anim.particles.particles, in: ctx, origin: CGPoint(x: 32, y: 4), scale: 0.5)
    }
}
