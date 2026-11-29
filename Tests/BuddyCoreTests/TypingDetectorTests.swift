import Testing
@testable import BuddyCore

/// Simulates key timing at 10 Hz sampling, like the app does.
private func run(_ d: inout TypingDetector, seconds: Double, keyEvery interval: Double, start: Double = 0) -> TypingStatus {
    var status = TypingStatus()
    var t = start
    var lastKey = start
    while t < start + seconds {
        if t - lastKey >= interval { lastKey = t }
        status = d.update(now: t, secondsSinceKey: t - lastKey)
        t += 0.1
    }
    return status
}

@Test func continuousTypingBecomesSustained() {
    var d = TypingDetector(sustainThreshold: 40)
    let early = run(&d, seconds: 20, keyEvery: 0.2)
    #expect(early.isTyping)
    #expect(!early.isSustained)
    let later = run(&d, seconds: 25, keyEvery: 0.2, start: 20)
    #expect(later.isSustained)
}

@Test func isolatedKeystrokesNeverSustain() {
    var d = TypingDetector(sustainThreshold: 40)
    // One key every 8 s: each gap exceeds maxGap, so the session keeps resetting.
    let s = run(&d, seconds: 120, keyEvery: 8)
    #expect(!s.isSustained)
}

@Test func sparseTypingFailsDensity() {
    var d = TypingDetector(sustainThreshold: 40)
    // A key every 4 s keeps a session alive but is not "typing a lot".
    let s = run(&d, seconds: 90, keyEvery: 4)
    #expect(s.sessionSeconds > 40)
    #expect(!s.isSustained)
}

@Test func pauseEndsDanceButKeepsSession() {
    var d = TypingDetector(sustainThreshold: 10)
    _ = run(&d, seconds: 15, keyEvery: 0.2)
    // 3 s pause: no longer dancing, but the session survives a short think.
    let paused = d.update(now: 18, secondsSinceKey: 3)
    #expect(!paused.isSustained)
    #expect(paused.sessionSeconds > 10)
}
