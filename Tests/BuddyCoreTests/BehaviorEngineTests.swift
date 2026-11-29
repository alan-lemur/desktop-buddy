import Foundation
import Testing
@testable import BuddyCore

/// Drives the engine at 10 Hz with a perception builder.
private func drive(_ e: BehaviorEngine, from t0: Double, seconds: Double, settings: BehaviorSettings = BehaviorSettings(),
                   _ make: (Double) -> Perception) -> [BuddyState] {
    var states: [BuddyState] = []
    var t = t0
    while t < t0 + seconds {
        var p = make(t)
        p.now = t
        states.append(e.update(p, settings).state)
        t += 0.1
    }
    return states
}

private func base(_ t: Double) -> Perception {
    var p = Perception()
    p.now = t
    p.secondsSinceInput = 1
    p.roomLeft = 500
    p.roomRight = 500
    return p
}

@Test func sustainedTypingDances() {
    let e = BehaviorEngine(seed: 1)
    let states = drive(e, from: 0, seconds: 3) { t in
        var p = base(t)
        p.typing.isSustained = true
        p.typing.density = 0.9
        return p
    }
    #expect(states.last == .dance)
}

@Test func musicDancesAndRespectsToggle() {
    var music = AudioScene()
    music.kind = .music
    music.bpm = 120
    music.beatConfidence = 0.9
    let e = BehaviorEngine(seed: 2)
    let on = drive(e, from: 0, seconds: 2) { t in var p = base(t); p.audio = music; return p }
    #expect(on.last == .dance)

    var off = BehaviorSettings()
    off.musicReactions = false
    let e2 = BehaviorEngine(seed: 2)
    let states = drive(e2, from: 0, seconds: 2, settings: off) { t in var p = base(t); p.audio = music; return p }
    #expect(!states.contains(.dance))
}

@Test func speechListensAndLongformBringsPopcorn() {
    var speech = AudioScene()
    speech.kind = .speech
    speech.speechConfidence = 0.8
    let e = BehaviorEngine(seed: 3)
    let s1 = drive(e, from: 0, seconds: 2) { t in var p = base(t); p.audio = speech; return p }
    #expect(s1.last == .listen)

    speech.programSeconds = 200
    // Over several minutes of a "film", he should alternate listening and popcorn.
    let s2 = drive(e, from: 2, seconds: 240) { t in var p = base(t); p.audio = speech; return p }
    #expect(s2.contains(.popcorn))
    #expect(Set(s2).isSubset(of: [.listen, .popcorn]))
}

@Test func inactivitySitsThenSleepsThenWakes() {
    let e = BehaviorEngine(seed: 4)
    var settings = BehaviorSettings()
    settings.sitAfter = 10
    settings.sleepAfter = 30
    let idle = drive(e, from: 0, seconds: 60, settings: settings) { t in
        var p = base(t)
        p.secondsSinceInput = t
        return p
    }
    #expect(idle.contains(.sit))
    #expect(idle.last == .sleep)
    // The user comes back: yawn, then stretch, then idle.
    let wake = drive(e, from: 60, seconds: 10, settings: settings) { t in base(t) }
    #expect(wake.first == .yawn)
    #expect(wake.contains(.stretch))
    #expect(wake.last == .idle || wake.last == .lookAround)
}

@Test func dragCarriesThenLands() {
    let e = BehaviorEngine(seed: 5)
    let s = drive(e, from: 0, seconds: 1) { t in var p = base(t); p.isDragging = true; return p }
    #expect(s.last == .carried)
    let after = drive(e, from: 1, seconds: 1) { t in base(t) }
    #expect(after.first == .land)
}

@Test func clickMakesHappy() {
    let e = BehaviorEngine(seed: 6)
    _ = drive(e, from: 0, seconds: 1) { t in base(t) }
    var p = base(1.0)
    p.clicked = true
    #expect(e.update(p, BehaviorSettings()).state == .happy)
}

@Test func cursorApproachSurprisesThenCurious() {
    let e = BehaviorEngine(seed: 7)
    _ = drive(e, from: 0, seconds: 1) { t in base(t) }
    let s = drive(e, from: 1, seconds: 4) { t in
        var p = base(t)
        p.cursor = CursorInfo(offset: Vec2(40, 10), speed: 300)
        return p
    }
    #expect(s.first == .surprise)
    #expect(s.last == .curious)
}

@Test func pausedStaysCalm() {
    var settings = BehaviorSettings()
    settings.paused = true
    var music = AudioScene()
    music.kind = .music
    let e = BehaviorEngine(seed: 8)
    let s = drive(e, from: 0, seconds: 30, settings: settings) { t in
        var p = base(t)
        p.audio = music
        p.typing.isSustained = true
        return p
    }
    #expect(Set(s) == [.idle])
}

@Test func walkingStopsAtScreenEdge() {
    let e = BehaviorEngine(seed: 9)
    var room = 300.0
    var walked = false
    var t = 0.0
    // Run long enough for an idle walk to be scheduled; shrink room while walking.
    while t < 600 {
        var p = base(t)
        p.roomLeft = room
        p.roomRight = room
        let out = e.update(p, BehaviorSettings())
        if out.state == .walk {
            walked = true
            room = max(0, room - abs(out.walkSpeed) * 0.1 * 20)
        }
        t += 0.1
    }
    #expect(walked)
    #expect(e.state != .walk || room > 4)
}

@Test func curiosityDoesNotFlickerAtTheEdge() {
    let e = BehaviorEngine(seed: 10)
    _ = drive(e, from: 0, seconds: 40) { t in base(t) }   // let the surprise cooldown expire
    // Cursor oscillates around the notice radius (160 pt character → 152 pt).
    let s = drive(e, from: 40, seconds: 8) { t in
        var p = base(t)
        let d = 150 + 20 * sin(t * 3)
        p.cursor = CursorInfo(offset: Vec2(d, 0), speed: 120)
        return p
    }
    var switches = 0
    for i in 1..<s.count where s[i] != s[i - 1] { switches += 1 }
    #expect(switches <= 2)
    #expect(s.last == .curious)
}
