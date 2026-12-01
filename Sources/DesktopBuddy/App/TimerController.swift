import AppKit
import AVFoundation
import BuddyCore

/// Owns the timer / stopwatch, plays the alarm, and tells everyone when it changes.
/// Runs on the wall clock, so a countdown keeps its time across sleep.
@MainActor
final class TimerController {
    private let settings: Settings
    private(set) var timer = BuddyTimer()
    private var ticker: Timer?
    private var player: AVAudioPlayer?
    private var preview: AVAudioPlayer?
    private var observers: [() -> Void] = []
    private var lastText = ""

    /// Called when the alarm starts or stops, so audio reactions can ignore it.
    var onRingingChanged: ((Bool) -> Void)?

    init(settings: Settings) { self.settings = settings }

    static var now: Double { Date().timeIntervalSinceReferenceDate }

    func observe(_ f: @escaping () -> Void) { observers.append(f) }
    private func changed() { lastText = ""; observers.forEach { $0() } }

    var isActive: Bool { timer.isActive }
    var isRinging: Bool { timer.phase == .ringing }
    var displayText: String { timer.displayText(now: Self.now) }

    func cue() -> TimerCue? { timer.cue(now: Self.now, style: settings.clockStyle) }

    // MARK: Control

    func startCountdown(_ seconds: Double) {
        stopAlarm()
        timer.startCountdown(seconds, now: Self.now)
        startTicking(); changed()
    }

    func startStopwatch() {
        stopAlarm()
        timer.startStopwatch(now: Self.now)
        startTicking(); changed()
    }

    func togglePause() { timer.togglePause(now: Self.now); changed() }

    func addMinute() {
        guard let d = timer.duration else { return }
        stopAlarm()     // while ringing, this works as a one-minute snooze
        let elapsed = timer.elapsed(now: Self.now), paused = timer.phase == .paused
        timer.startCountdown(d + 60, now: Self.now - elapsed)
        if paused { timer.pause(now: Self.now) }
        startTicking(); changed()
    }

    /// Stop the timer; also dismisses a ringing alarm.
    func stop() {
        timer.stop()
        stopAlarm()
        ticker?.invalidate(); ticker = nil
        changed()
    }

    // MARK: Ticking

    private func startTicking() {
        guard ticker == nil else { return }
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func tick() {
        switch timer.update(now: Self.now) {
        case .finished: startAlarm(); changed()
        case .silenced: stop()
        case nil:
            let text = displayText
            if text != lastText { lastText = text; observers.forEach { $0() } }
        }
    }

    // MARK: Sound

    private func startAlarm() {
        player?.stop()
        player = try? AVAudioPlayer(data: settings.alarmSound.wavData())
        player?.numberOfLoops = -1
        player?.volume = 0.35
        player?.play()
        player?.setVolume(1, fadeDuration: 12)    // starts gentle, gets insistent
        onRingingChanged?(true)
    }

    private func stopAlarm() {
        guard player != nil else { return }
        player?.stop(); player = nil
        onRingingChanged?(false)
    }

    /// Plays one loop of a sound (when picking one in the menu).
    func previewSound(_ s: AlarmSound) {
        preview?.stop()
        preview = try? AVAudioPlayer(data: s.wavData())
        preview?.volume = 0.8
        preview?.play()
    }
}
