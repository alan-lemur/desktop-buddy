import Foundation
import Testing
@testable import BuddyCore

@Test func countdownRunsPausesAndRings() {
    var t = BuddyTimer()
    t.startCountdown(60, now: 100)
    #expect(t.displayText(now: 100) == "1:00")
    #expect(t.displayText(now: 100.2) == "1:00")          // rounds up: never shows 0:59 too early
    #expect(t.displayText(now: 101) == "0:59")
    t.pause(now: 110)
    #expect(t.remaining(now: 500) == 50)                   // paused time doesn't count
    t.resume(now: 500)
    #expect(t.update(now: 549) == nil)
    #expect(t.update(now: 550.01) == .finished)
    #expect(t.phase == .ringing)
    #expect(t.displayText(now: 560) == "0:00")
    #expect(t.update(now: 550 + BuddyTimer.ringLimit + 0.1) == .silenced)
    #expect(!t.isActive)
}

@Test func stopwatchCountsUp() {
    var t = BuddyTimer()
    t.startStopwatch(now: 0)
    #expect(t.displayText(now: 75.9) == "1:15")
    #expect(t.displayText(now: 3723) == "1:02:03")
    #expect(t.update(now: 99_999) == nil)                  // a stopwatch never rings
    #expect(t.urgency(now: 50) == 0)
}

@Test func excitementBuildsInTheFinalStretch() {
    var t = BuddyTimer()
    t.startCountdown(300, now: 0)
    let w = BuddyTimer.rampWindow(for: 300)
    #expect(w == 60)                                       // a quarter, capped at a minute
    #expect(t.cue(now: 10, style: .alarm)?.hopPhase == nil)
    #expect(t.urgency(now: 10) == 0)
    let early = t.cue(now: 300 - 50, style: .alarm)!, late = t.cue(now: 300 - 3, style: .alarm)!
    #expect(early.hopRate == 0.5 && late.hopRate == 2)
    #expect(late.urgency > early.urgency)
    // Hop phase is continuous across the rate changes (they land on whole seconds).
    var prev: Double?
    var s = 300 - w + 0.01
    while s < 299.9 {
        let ph = t.cue(now: s, style: .alarm)!.hopPhase!
        if let p = prev, ph < p { #expect(p > 0.9 && ph < 0.1, "phase jumped at \(s)") }
        prev = ph; s += 0.01
    }
}

@Test func shortTimersStillGetAFinalStretch() {
    #expect(BuddyTimer.rampWindow(for: 10) == 8)
    #expect(BuddyTimer.rampWindow(for: 3600) == 60)
    #expect(Int(BuddyTimer.rampWindow(for: 100)) % 4 == 0)
}

@Test func parsesTypedDurations() {
    #expect(BuddyTimer.parseDuration("5") == 300)
    #expect(BuddyTimer.parseDuration("7:30") == 450)
    #expect(BuddyTimer.parseDuration("1:05:00") == 3900)
    #expect(BuddyTimer.parseDuration("90s") == 90)
    #expect(BuddyTimer.parseDuration("1h 20m") == 4800)
    #expect(BuddyTimer.parseDuration("1.5h") == 5400)
    #expect(BuddyTimer.parseDuration("2m30s") == 150)
    #expect(BuddyTimer.parseDuration("") == nil)
    #expect(BuddyTimer.parseDuration("soon") == nil)
    #expect(BuddyTimer.parseDuration("0") == nil)
    #expect(BuddyTimer.parseDuration("5 bananas") == nil)
}

@Test(arguments: AlarmSound.allCases)
func alarmSoundsRender(_ sound: AlarmSound) {
    let s = sound.render(sampleRate: 22_050)
    #expect(s.count == Int(sound.loopLength * 22_050))
    let peak = s.reduce(Float(0)) { max($0, abs($1)) }
    #expect(abs(peak - 0.6) < 0.01)
    #expect(s.allSatisfy { $0.isFinite })
    #expect(sound.wavData(sampleRate: 8000).count == 44 + Int(sound.loopLength * 8000) * 2)
}

@Test func engineHoldsTheClockThenRingsThenCelebrates() {
    let e = BehaviorEngine(seed: 1)
    var p = Perception(), now = 0.0
    func tick(_ cue: TimerCue?, clicked: Bool = false) -> BuddyState {
        now += 0.1; p.now = now; p.timer = cue; p.clicked = clicked; return e.update(p, BehaviorSettings()).state
    }
    var cue = TimerCue()
    #expect(tick(cue) == .timer)
    var paused = BehaviorSettings(); paused.paused = true
    now += 0.1; p.now = now; p.timer = cue
    #expect(e.update(p, paused).state == .timer)           // an explicit timer shows even when reactions are paused
    cue.ringing = true
    #expect(tick(cue) == .alarm)
    p.isDragging = true
    #expect(tick(cue) == .carried)                          // you can still pick them up
    p.isDragging = false
    _ = tick(cue)
    for _ in 0..<10 { _ = tick(cue) }
    #expect(tick(cue) == .alarm)
    #expect(tick(nil) == .happy)                            // dismissed
}

@Test func clockChangesForceARedraw() {
    var a = Pose(); a.prop = .clock; a.propAmount = 1
    var b = a
    #expect(a.visualDistance(to: b) == 0)
    b.clock.text = "0:09"
    #expect(a.visualDistance(to: b) >= 20)
    let mid = Pose.blend(Pose(), b, 0.5)
    #expect(mid.prop == .clock && mid.clock.text == "0:09")
}

// MARK: Snacks

@Test func feedingEatsThenGetsFull() {
    let e = BehaviorEngine(seed: 3)
    var p = Perception(), now = 0.0
    func tick(_ fed: FoodKind? = nil) -> BehaviorOutput {
        now += 0.1; p.now = now; p.fed = fed.map { ($0, false) }; return e.update(p, BehaviorSettings())
    }
    var refused = 0
    for i in 0..<7 {
        let out = tick(.carrot)
        #expect(out.state == .eat)
        if EatClip.decode(out.variant).refuse { refused += 1 } else { #expect(EatClip.decode(out.variant).food == .carrot) }
        for _ in 0..<5 { #expect(tick().state == .eat, "snack \(i) plays through") }
    }
    #expect(refused == 2, "after five snacks they're full")
    for _ in 0..<(150 * 10 * 2) { _ = tick() }      // wait ~5 minutes
    #expect(!EatClip.decode(tick(.apple).variant).refuse)
}

@Test func sameSnackTwiceRestartsTheClip() {
    let a = EatClip.variant(.corn, favorite: true, refuse: false, serial: 1)
    let b = EatClip.variant(.corn, favorite: true, refuse: false, serial: 2)
    #expect(a != b)
    #expect(EatClip.decode(a).food == .corn && EatClip.decode(a).favorite && EatClip.decode(b).favorite)
}

@Test func snackIsBittenThreeTimesThenGone() {
    let clip = EatClip(), v = EatClip.variant(.apple, favorite: false, refuse: false, serial: 0)
    func at(_ t: Double) -> Pose { var c = AnimContext(); c.localTime = t; c.variant = v; return clip.pose(c) }
    #expect(at(0.7).food.bites == 0 && at(0.7).prop == .food)
    #expect(at(1.2).food.bites == 1)
    #expect(at(2.9).food.bites == 3)
    #expect(at(3.6).prop == .none)
    #expect(at(1.05).food.lift > 0.9, "lifted to the mouth to bite")
}

@Test func everyoneHasAFavouriteExceptMaybeTheFish() {
    for id in CharacterID.allCases { #expect(!id.favoriteFoods.isEmpty, "\(id)") }
    #expect(CharacterID.rabbit.favoriteFoods.contains(.carrot))
    #expect(CharacterID.squirrel.favoriteFoods.contains(.acorn))
}
