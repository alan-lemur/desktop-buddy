import CoreGraphics
import Foundation
import Testing
@testable import BuddyCore

@Test func focusModesMapToBuddyModes() {
    #expect(BuddyMode.forFocus("com.apple.sleep.sleep-mode") == .sleep)
    #expect(BuddyMode.forFocus("com.apple.donotdisturb.mode.default") == .headphones)
    #expect(BuddyMode.forFocus("com.apple.focus.work") == .work)
    #expect(BuddyMode.forFocus("com.apple.focus.reading") == .reading)
    #expect(BuddyMode.forFocus("com.apple.focus.gaming") == .headphones)
}

@Test func readsTheActiveFocusFromTheDatabase() {
    let assertions = """
    {"data":[{"storeAssertionRecords":[{"assertionDetails":{"assertionDetailsModeIdentifier":"com.apple.focus.work","assertionDetailsReason":"user-action"}}]}]}
    """.data(using: .utf8)!
    let configs = """
    {"data":[{"modeConfigurations":{"com.apple.focus.work":{"mode":{"name":"Work","modeIdentifier":"com.apple.focus.work"}}}}]}
    """.data(using: .utf8)!
    let f = FocusDatabase.activeFocus(assertions: assertions, configurations: configs)
    #expect(f?.id == "com.apple.focus.work" && f?.name == "Work")
    let none = #"{"data":[{"storeAssertionRecords":[]}]}"#.data(using: .utf8)!
    #expect(FocusDatabase.activeFocus(assertions: none, configurations: nil) == nil)
    #expect(FocusDatabase.activeFocus(assertions: Data("garbage".utf8), configurations: nil) == nil)
    let dnd = #"{"data":[{"storeAssertionRecords":[{"assertionDetails":{"assertionDetailsModeIdentifier":"com.apple.donotdisturb.mode.default"}}]}]}"#.data(using: .utf8)!
    #expect(FocusDatabase.activeFocus(assertions: dnd, configurations: nil)?.name == "Do Not Disturb")
}

private func engineState(_ mode: BuddyMode, clicked: Bool = false, fed: Bool = false, ticks: Int = 5) -> BuddyState {
    let e = BehaviorEngine(seed: 9)
    var p = Perception(), s = BuddyState.idle
    p.mode = mode
    for i in 0..<ticks {
        p.now = Double(i) * 0.1
        p.clicked = clicked && i == ticks - 1
        p.fed = fed && i == ticks - 1 ? (FoodKind.apple, false) : nil
        s = e.update(p, BehaviorSettings()).state
    }
    return s
}

@Test func modesDriveTheirStates() {
    #expect(engineState(.sleep) == .sleep)
    #expect(engineState(.work) == .work)
    #expect(engineState(.reading) == .study)
    #expect(engineState(.lockedIn) == .study)
    #expect(engineState(.sleep, clicked: true) == .sleep, "sound asleep: a click doesn't wake them")
    #expect(engineState(.work, clicked: true) == .happy, "at work they still enjoy a pat")
    #expect(engineState(.lockedIn, clicked: true) == .study)
    #expect(engineState(.lockedIn, fed: true) == .study, "no snacks while locked in")
}

@Test func headphonesIgnoreTheCursorAndMusic() {
    let e = BehaviorEngine(seed: 2)
    var p = Perception(); p.mode = .headphones
    p.cursor = CursorInfo(offset: Vec2(20, 0), speed: 400)
    p.audio.kind = .music; p.audio.bpm = 120
    for i in 0..<60 { p.now = Double(i) * 0.1; let s = e.update(p, BehaviorSettings()).state; #expect(s != .surprise && s != .curious && s != .dance) }
}

@Test func calmSettingNeverStartles() {
    let e = BehaviorEngine(seed: 4)
    var calm = BehaviorSettings(); calm.intensity = 0.6
    var p = Perception()
    for i in 0..<50 {
        p.now = Double(i) * 0.1
        p.cursor = CursorInfo(offset: Vec2(i % 2 == 0 ? 30 : -30, 10), speed: 800)
        #expect(e.update(p, calm).state != .surprise)
    }
}

@Test func calmCuriosityTurnsGradually() {
    // The curious lean follows the smoothed look, so a cursor crossing sides doesn't flip it in one frame.
    let clip = CuriousClip()
    var c = AnimContext(); c.lookTarget = Vec2(1, 0); c.smoothLook = Vec2(0.05, 0)
    let a = clip.pose(c)
    c.smoothLook = Vec2(-0.05, 0)
    let b = clip.pose(c)
    #expect(abs(a.lean - b.lean) < 0.03)
}

@Test(arguments: CharacterID.allCases)
func everyoneCanLieDownWearHeadphonesWorkAndRead(_ id: CharacterID) {
    let rig = CharacterCatalog.make(id)
    let ctx = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for (state, variant) in [(BuddyState.sleep, 1), (.work, 0), (.study, 0)] {
        let anim = Animator(seed: 1); var inputs = AnimatorInputs(); inputs.headphones = true
        anim.play(state, variant: variant)
        var pose = Pose()
        for _ in 0..<90 {
            let raw = anim.update(dt: 1.0 / 60, inputs: inputs)
            var info = RigInfo(); info.state = state; info.variant = variant; info.elapsed = anim.stateElapsed
            pose = rig.update(dt: 1.0 / 60, pose: raw, info: info)
        }
        rig.draw(pose: pose, particles: [], in: ctx, origin: CGPoint(x: 32, y: 4), scale: 0.4)
        #expect(pose.headphones > 0.9)
        if state == .sleep { #expect(pose.lie > 0.4, "\(id) lies down") }
    }
}
