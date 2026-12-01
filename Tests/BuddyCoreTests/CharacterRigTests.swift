import CoreGraphics
import Foundation
import Testing
@testable import BuddyCore

/// Drives a rig through the shared animator, the way the app does.
private func run(_ rig: CharacterRig, _ state: BuddyState, seconds: Double, variant: Int = 0,
                 beatStart: Double = 0, each: ((Pose) -> Void)? = nil) -> Pose {
    let anim = Animator(seed: 5)
    var inputs = AnimatorInputs()
    inputs.beatFromMusic = true; inputs.beatEnergy = 0.8; inputs.targetBPM = 120; inputs.beatConfidence = 1
    anim.play(state, variant: variant)
    var shown = Pose(), t = 0.0
    while t < seconds {
        inputs.dragVelocity = state == .carried ? 300 * sin(t * 3) : 0
        let raw = anim.update(dt: 1.0 / 60, inputs: inputs)
        var info = RigInfo()
        info.state = anim.state; info.variant = anim.variant; info.elapsed = anim.stateElapsed
        info.beatPhase = anim.beatClock.phase + beatStart; info.bpm = 120; info.energy = 0.8; info.music = true
        info.dragVelocity = inputs.dragVelocity; info.roomLeft = 90; info.roomRight = 90; info.anchorX = 0
        shown = rig.update(dt: 1.0 / 60, pose: raw, info: info)
        each?(shown)
        t += 1.0 / 60
    }
    return shown
}

private func finite(_ p: Pose) -> Bool {
    [p.rootX, p.rootY, p.lean, p.stretch, p.headTilt, p.armLAngle, p.armRAngle, p.sproutBend].allSatisfy(\.isFinite)
}

@Test(arguments: CharacterID.allCases)
func everyCharacterHandlesEveryState(_ id: CharacterID) {
    let rig = CharacterCatalog.make(id)
    let ctx = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for state in BuddyState.allCases {
        let p = run(rig, state, seconds: 1.5)
        #expect(finite(p), "\(id) \(state)")
        rig.draw(pose: p, particles: [], in: ctx, origin: CGPoint(x: 48, y: 4), scale: 0.6)
        let f = rig.face(pose: p)
        #expect(f.x.isFinite && f.y.isFinite)
        #expect(rig.motion.isFinite)
    }
}

@Test(arguments: CharacterID.allCases.filter { $0 != .fluffyBalls })
func clickingTheBodyHits(_ id: CharacterID) {
    let rig = CharacterCatalog.make(id)
    let p = run(rig, .idle, seconds: 0.5)
    #expect(rig.hitTest(Vec2(p.rootX, 40), pose: p))
    #expect(!rig.hitTest(Vec2(p.rootX + 90, 40), pose: p))
    #expect(!rig.hitTest(Vec2(p.rootX, 160), pose: p))
}

@Test func lemurTailStaysAboveGroundWhenWrapped() {
    let rig = LemurRig()
    var lowest = Double.infinity
    _ = run(rig, .sleep, seconds: 5)
    // The front-wrapped tail is drawn from the body frame, lowered by the sit drop (9 units).
    let mirror = Mirror(reflecting: rig)
    if let tail = mirror.children.first(where: { $0.label == "tail" })?.value as? Chain {
        for pt in tail.points(9, 24) { lowest = min(lowest, pt.y - 9) }
    }
    #expect(lowest > -3)
}

@Test func tailsSwingWhileDancing() {
    for rig in [LemurRig() as CharacterRig, SnowFoxRig()] {
        var peak = 0.0
        _ = run(rig, .dance, seconds: 6) { _ in peak = max(peak, rig.motion) }
        #expect(peak > 0.05, "\(type(of: rig)) tail should move with the dance")
    }
}

@Test func alpacaNeckStretchesOnTheBeat() {
    let rig = AlpacaRig()
    var lo = Double.infinity, hi = -Double.infinity
    _ = run(rig, .dance, seconds: 6) { p in let y = rig.face(pose: p).y - p.rootY; lo = min(lo, y); hi = max(hi, y) }
    #expect(hi - lo > 1.5)   // head height varies as the neck stretches and compresses
}

// MARK: Fluffy Balls

@Test func ballsSleepInAPile() {
    for _ in 0..<4 {
        let rig = FluffyBallsRig()
        _ = run(rig, .idle, seconds: Double.random(in: 20...60))
        _ = run(rig, .sleep, seconds: 5)
        let b = rig.debugBalls
        #expect(b[1].perched, "Puff should be on top of the pile")
        #expect(b[1].y > b[0].y + 20 && b[1].y > b[2].y + 20)
        #expect(abs(b[0].y - 22) < 3 && abs(b[2].y - 21) < 3, "the other two rest on the ground")
    }
}

@Test func ballsPlayOnTheirOwn() {
    let rig = FluffyBallsRig()
    var tasks = Set<String>(), perchedFrames = 0, frames = 0
    _ = run(rig, .idle, seconds: 240) { _ in
        frames += 1
        if let t = rig.debugTask { tasks.insert(t) }
        if rig.debugBalls.contains(where: \.perched) { perchedFrames += 1 }
    }
    #expect(tasks.count >= 4, "varied activities, got \(tasks)")
    #expect(perchedFrames > 0, "they should climb on each other sometimes")
    for b in rig.debugBalls { #expect(b.x.isFinite && b.y.isFinite && b.y >= 0) }
}

@Test func ballsDanceInFormations() {
    let rig = FluffyBallsRig()
    var moves = Set<String>(), tower = 0
    _ = run(rig, .dance, seconds: 90) { _ in
        moves.insert(rig.debugDanceMove)
        if rig.debugBalls.filter(\.perched).count == 2 { tower += 1 }
    }
    #expect(moves.count >= 4, "got \(moves)")
    #expect(tower > 0, "the three-high tower should form during stack segments")
}

@Test func carriedBallsHangAsAChainThenFall() {
    let rig = FluffyBallsRig()
    _ = run(rig, .carried, seconds: 2)
    let hang = rig.debugBalls.map(\.y)
    #expect(hang[2] < hang[1] && hang[1] < hang[0], "Bun at the bottom, Mochi on top")
    _ = run(rig, .land, seconds: 2)
    #expect(rig.debugBalls.allSatisfy { $0.y < 90 })
}

// MARK: Critters

@Test func everyNewCreatureHasARecipe() {
    let custom: Set<CharacterID> = [.sprig, .alpaca, .fluffyBalls, .lemur, .snowFox]
    for id in CharacterID.allCases where !custom.contains(id) {
        #expect(CritterSpec.of(id) != nil, "\(id)")
        #expect(CharacterCatalog.make(id) is CritterRig)
    }
}

@Test func fishFloatsAndBirdsStandOnTheGround() {
    let fish = run(CharacterCatalog.make(.fish), .idle, seconds: 2)
    #expect(fish.rootY > 8, "the fish swims above the floor")
    let duck = run(CharacterCatalog.make(.duck), .idle, seconds: 2)
    #expect(duck.rootY < 3)
}

@Test func dogsWagFasterWhenHappy() {
    let dog = CharacterCatalog.make(.dog)
    var calm = 0.0, happy = 0.0
    _ = run(dog, .idle, seconds: 3) { _ in calm = max(calm, dog.motion) }
    _ = run(dog, .dance, seconds: 3) { _ in happy = max(happy, dog.motion) }
    #expect(happy > calm)
}
