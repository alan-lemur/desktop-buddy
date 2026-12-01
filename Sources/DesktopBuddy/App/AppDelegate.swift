import AppKit
import BuddyCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private let audio = AudioListener()
    private var buddy: BuddyController!
    private var timer: TimerController!
    private var modes: ModeController!
    private var menu: StatusMenuController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        timer = TimerController(settings: settings)
        timer.onRingingChanged = { [weak self] ringing in self?.audio.setIgnoring(ringing) }
        modes = ModeController(settings: settings)
        buddy = BuddyController(settings: settings, audio: audio, timer: timer, modes: modes)
        menu = StatusMenuController(settings: settings, audio: audio, buddy: buddy, timer: timer, modes: modes)
        menu.onShowPrivacy = { [weak self] in self?.showPrivacy(firstRun: false) }

        var lastSize = settings.size
        var lastCharacter = settings.character
        settings.observe { [weak self] in
            guard let self else { return }
            if self.settings.character != lastCharacter {
                lastCharacter = self.settings.character
                self.buddy.applyCharacter()
            }
            if self.settings.size != lastSize {
                lastSize = self.settings.size
                self.buddy.applySize()
            }
            self.apply()
        }
        observeSystem()
        // `--start-timer <duration>` / `--start-stopwatch`: start one at launch (handy for testing and scripts).
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "--start-timer"), i + 1 < args.count, let s = BuddyTimer.parseDuration(args[i + 1]) {
            timer.startCountdown(s)
        } else if args.contains("--start-stopwatch") {
            timer.startStopwatch()
        }
        if let i = args.firstIndex(of: "--feed"), i + 1 < args.count, let f = FoodKind(rawValue: args[i + 1]) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.buddy.feed(f) }
        }

        if (settings.musicReactions || settings.speechReactions) && !settings.hasExplainedAudio {
            // Explain before macOS shows its own permission prompt.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.showPrivacy(firstRun: true)
                self?.apply()
            }
            if settings.isVisible { buddy.show() }
        } else {
            apply()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        buddy.saveAnchor()
        audio.setWanted(false)
    }

    /// Bring the running app in line with the current settings.
    private func apply() {
        if settings.isVisible { buddy.show() } else { buddy.hide() }
        audio.setWanted(settings.wantsAudio && settings.hasExplainedAudio)
    }

    // MARK: System events

    private func observeSystem() {
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.buddy.suspend()
                self?.audio.suspend()
            }
        }
        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            // Give audio devices a moment to come back after wake.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                MainActor.assumeIsolated {
                    self?.buddy.resume()
                    self?.audio.resume()
                }
            }
        }
        ws.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.buddy.suspend() }
        }
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.buddy.resume() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.buddy.ensureOnScreen() }
        }
    }

    // MARK: Privacy explanation

    private func showPrivacy(firstRun: Bool) {
        let alert = NSAlert()
        alert.messageText = firstRun ? "Let Sprig hear what your Mac is playing?" : "Privacy & Permissions"
        alert.informativeText = """
        Sprig can dance to music and settle in with popcorn when you watch something. To notice that, \
        Desktop Buddy analyzes your Mac's sound output on this computer only.

        • Audio is never recorded, saved, transcribed, or sent anywhere. It is reduced to a few numbers \
        (loudness, tempo, "music or speech?") and discarded immediately.
        • Only output audio is analyzed. The microphone is never used.
        • macOS will ask for "System Audio Recording" access. If you decline, Sprig still reacts to typing, \
        the cursor and idle time; he just won't hear music.
        • Typing detection uses only the time since your last key press, which needs no permission. \
        Which keys you press is never observed.

        You can change this anytime in the menu bar (React to Music / React to Speech & Movies) or in \
        System Settings › Privacy & Security › Screen & System Audio Recording.
        """
        if firstRun {
            alert.addButton(withTitle: "Allow Listening")
            alert.addButton(withTitle: "Not Now")
        } else {
            alert.addButton(withTitle: "OK")
            alert.addButton(withTitle: "Open System Settings")
        }
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if firstRun {
            settings.hasExplainedAudio = true
            if response != .alertFirstButtonReturn {
                settings.musicReactions = false
                settings.speechReactions = false
            }
        } else if response == .alertSecondButtonReturn {
            let urls = ["x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture",
                        "x-apple.systempreferences:com.apple.preference.security?Privacy"]
            for s in urls { if let u = URL(string: s), NSWorkspace.shared.open(u) { break } }
        }
    }
}
