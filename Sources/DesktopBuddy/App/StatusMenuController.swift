import AppKit
import BuddyCore

/// The menu bar control: the only UI the app has.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let settings: Settings
    private let audio: AudioListener
    private let buddy: BuddyController
    private let timer: TimerController
    private let modes: ModeController
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    var onShowPrivacy: (() -> Void)?

    init(settings: Settings, audio: AudioListener, buddy: BuddyController, timer: TimerController, modes: ModeController) {
        self.settings = settings
        self.audio = audio
        self.buddy = buddy
        self.timer = timer
        self.modes = modes
        super.init()
        statusItem.button?.image = Self.makeIcon()
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        timer.observe { [weak self] in self?.updateTitle() }
        modes.observe { [weak self] in self?.updateTitle() }
        statusItem.button?.toolTip = "Desktop Buddy"
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) { rebuild() }

    /// While a timer runs, the menu bar shows the time next to the icon.
    private func updateTitle() {
        guard let button = statusItem.button else { return }
        var title: String
        switch timer.timer.phase {
        case .off: title = modes.isLockedIn ? " 🔒 " + BuddyTimer.format(modes.lockedInRemaining, roundUp: true) : ""
        case .ringing: title = " Time’s up!"
        case .paused: title = " \(timer.displayText) ❚❚"
        case .running: title = " " + timer.displayText
        }
        if button.title != title { button.title = title }
    }

    private func rebuild() {
        menu.removeAllItems()

        let who = settings.character
        let header = NSMenuItem(title: settings.isVisible ? buddy.caption : "\(who.displayName) \(who.isPlural ? "are" : "is") hidden", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        menu.addItem(item(settings.isVisible ? "Hide Companion" : "Show Companion", #selector(toggleVisible), key: "h"))
        menu.addItem(hatMenu())
        let companion = NSMenuItem(title: "Companion", action: nil, keyEquivalent: "")
        let cm = NSMenu()
        for c in CharacterID.allCases {
            if c == .dog { cm.addItem(.separator()) }     // the originals first, then the menagerie
            let it = check(c.displayName, settings.character == c, #selector(setCharacter(_:)))
            it.representedObject = c.rawValue
            cm.addItem(it)
        }
        companion.submenu = cm
        menu.addItem(companion)
        menu.addItem(modeMenu())
        if modes.isLockedIn {
            let left = Int(ceil(modes.lockedInRemaining / 60))
            let li = NSMenuItem(title: "🔒 Locked In: \(left) min left", action: nil, keyEquivalent: ""); li.isEnabled = false
            menu.addItem(li)
            menu.addItem(item("End Locked In Early…", #selector(endLockedIn)))
        } else {
            menu.addItem(item("Lock In for 20 Minutes…", #selector(startLockedIn), key: "l"))
        }
        menu.addItem(.separator())
        menu.addItem(feedMenu())
        menu.addItem(timerMenu())
        if timer.isActive {
            menu.addItem(item(timer.isRinging ? "Dismiss Alarm" : (timer.timer.isCountdown ? "Stop Timer" : "Stop Stopwatch"), #selector(stopTimer), key: "."))
        }
        menu.addItem(item(settings.isPaused ? "Resume Reactions" : "Pause Reactions", #selector(togglePaused), key: "p"))
        menu.addItem(.separator())

        menu.addItem(check("React to Music", settings.musicReactions, #selector(toggleMusic)))
        menu.addItem(check("React to Speech & Movies", settings.speechReactions, #selector(toggleSpeech)))
        menu.addItem(check("Let Them Wander", settings.wander, #selector(toggleWander)))

        let intensity = NSMenuItem(title: "Animation Intensity", action: nil, keyEquivalent: "")
        let im = NSMenu()
        for i in Intensity.allCases {
            let it = check(i.title, settings.intensity == i, #selector(setIntensity(_:)))
            it.representedObject = i.rawValue
            im.addItem(it)
        }
        intensity.submenu = im
        menu.addItem(intensity)

        let size = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        let sm = NSMenu()
        for s in BuddySize.allCases {
            let it = check(s.title, settings.size == s, #selector(setSize(_:)))
            it.representedObject = s.rawValue
            sm.addItem(it)
        }
        size.submenu = sm
        menu.addItem(size)
        menu.addItem(.separator())

        let status = NSMenuItem(title: audio.status.menuTitle, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(item("Privacy & Permissions…", #selector(showPrivacy)))
        menu.addItem(item("Bring Companion Back to This Screen", #selector(resetPosition)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Desktop Buddy", #selector(quit), key: "q"))
    }

    /// Hats, grouped by style. Each companion keeps its own.
    private func hatMenu() -> NSMenuItem {
        let who = settings.character, current = settings.hat(for: who)
        let root = NSMenuItem(title: "Hat: " + (Hats.find(current)?.name ?? "None"), action: nil, keyEquivalent: "")
        let m = NSMenu()
        let none = check("No Hat", current == nil, #selector(setHat(_:))); none.representedObject = ""
        m.addItem(none)
        m.addItem(item("Surprise Me", #selector(randomHat)))
        m.addItem(.separator())
        for g in Hats.groups {
            let gi = NSMenuItem(title: g, action: nil, keyEquivalent: ""), gm = NSMenu()
            for h in Hats.all where h.group == g {
                let it = check(h.name, current == h.id, #selector(setHat(_:))); it.representedObject = h.id
                gm.addItem(it)
            }
            gi.submenu = gm
            if Hats.all.contains(where: { $0.group == g && $0.id == current }) { gi.state = .on }
            m.addItem(gi)
        }
        m.addItem(.separator())
        let note = NSMenuItem(title: "Each companion keeps its own hat", action: nil, keyEquivalent: ""); note.isEnabled = false
        m.addItem(note)
        root.submenu = m
        return root
    }

    @objc private func setHat(_ sender: NSMenuItem) {
        let id = sender.representedObject as? String
        settings.setHat(id?.isEmpty == false ? id : nil, for: settings.character)
    }

    @objc private func randomHat() {
        let current = settings.hat(for: settings.character)
        settings.setHat(Hats.all.filter { $0.id != current }.randomElement()?.id, for: settings.character)
    }

    /// Mode: follow the Mac's Focus, or pick one.
    private func modeMenu() -> NSMenuItem {
        let root = NSMenuItem(title: "Mode: \(modes.mode.displayName)", action: nil, keyEquivalent: "")
        let m = NSMenu()
        let follow = check("Follow My Focus Mode", settings.followFocus, #selector(toggleFollowFocus))
        m.addItem(follow)
        if settings.followFocus {
            let line: String
            switch modes.focus.access {
            case .denied, .unknown: line = "Needs Full Disk Access to see your Focus…"
            case .granted: line = modes.focus.active.map { "\($0.name) Focus is on → \(BuddyMode.forFocus($0.id).displayName)" } ?? "No Focus on right now"
            }
            let info = item(line, #selector(explainFocus)); info.isEnabled = modes.focus.access != .granted
            info.indentationLevel = 1
            m.addItem(info)
        }
        m.addItem(.separator())
        let header = NSMenuItem(title: settings.followFocus ? "When no Focus is on:" : "Mode:", action: nil, keyEquivalent: ""); header.isEnabled = false
        m.addItem(header)
        for mode in [BuddyMode.normal, .sleep, .headphones, .work, .reading] {
            let it = check(mode.displayName, settings.manualMode == mode, #selector(setManualMode(_:)))
            it.representedObject = mode.rawValue
            it.indentationLevel = 1
            m.addItem(it)
        }
        root.submenu = m
        root.isEnabled = !modes.isLockedIn
        return root
    }

    @objc private func toggleFollowFocus() {
        settings.followFocus.toggle()
        if settings.followFocus, modes.focus.access != .granted { explainFocus() }
    }

    @objc private func setManualMode(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let v = BuddyMode(rawValue: raw) { settings.manualMode = v }
    }

    @objc private func explainFocus() {
        let alert = NSAlert()
        alert.messageText = "Follow your Focus mode?"
        alert.informativeText = """
        Your companion can match what you're doing: sleeping when Sleep Focus is on, wearing headphones \
        for Do Not Disturb, typing on a laptop for Work, and reading for Reading.

        macOS keeps the current Focus in a private file, so Desktop Buddy needs Full Disk Access to see it. \
        It reads only that one small file (which Focus is on, and its name). Nothing is saved or sent anywhere.

        In System Settings › Privacy & Security › Full Disk Access, click +, choose Desktop Buddy, \
        then quit and reopen it. (If you rebuild or update the app, you may need to switch it off and on again.)

        Without it, just pick a mode from this menu.
        """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn,
           let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(u)
        }
    }

    @objc private func startLockedIn() {
        let who = settings.character
        let alert = NSAlert()
        alert.messageText = "Lock in for 20 minutes?"
        alert.informativeText = "\(who.displayName) will study quietly with a book and won't react to anything. You won't be able to click, drag or feed \(who.isPlural ? "them" : "them") until the 20 minutes are up. Good luck!"
        alert.addButton(withTitle: "Lock In")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { modes.startLockedIn() }
    }

    @objc private func endLockedIn() {
        let left = Int(ceil(modes.lockedInRemaining / 60))
        let alert = NSAlert()
        alert.messageText = "End Locked In early?"
        alert.informativeText = "You have \(left) minute\(left == 1 ? "" : "s") left. Stay focused, you've got this."
        alert.addButton(withTitle: "Keep Going")
        alert.addButton(withTitle: "End Session")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn { modes.endLockedIn() }
    }

    /// Snacks, grouped, with this companion's favourites starred.
    private func feedMenu() -> NSMenuItem {
        let who = settings.character
        let root = NSMenuItem(title: modes.isLockedIn ? "Feed (not while Locked In)" : buddy.isFull ? "Feed (too full right now)" : "Feed", action: nil, keyEquivalent: "")
        root.isEnabled = !modes.isLockedIn
        let m = NSMenu()
        for g in FoodKind.Group.allCases {
            if g != .vegetables { m.addItem(.separator()) }
            let header = NSMenuItem(title: g.rawValue, action: nil, keyEquivalent: ""); header.isEnabled = false
            m.addItem(header)
            for f in FoodKind.allCases where f.group == g {
                let fav = who.favoriteFoods.contains(f)
                let it = item(f.displayName + (fav ? "  ★" : ""), #selector(feed(_:)))
                it.representedObject = f.rawValue
                if fav { it.toolTip = "One of \(who.displayName)'s favourites" }
                m.addItem(it)
            }
        }
        m.addItem(.separator())
        m.addItem(item("Surprise Snack", #selector(feedRandom), key: "f"))
        let note = NSMenuItem(title: "★ = \(who.displayName)'s favourites", action: nil, keyEquivalent: ""); note.isEnabled = false
        m.addItem(note)
        root.submenu = m
        return root
    }

    @objc private func feed(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let f = FoodKind(rawValue: raw) { buddy.feed(f) }
    }
    @objc private func feedRandom() { buddy.feed(FoodKind.allCases.randomElement()!) }

    private func timerMenu() -> NSMenuItem {
        let t = timer.timer
        let title: String
        switch t.phase {
        case .off: title = "Timer & Stopwatch"
        case .ringing: title = "Timer — time’s up!"
        case .paused: title = (t.isCountdown ? "Timer — " : "Stopwatch — ") + timer.displayText + " (paused)"
        case .running: title = (t.isCountdown ? "Timer — " : "Stopwatch — ") + timer.displayText + (t.isCountdown ? " left" : "")
        }
        let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let m = NSMenu()
        if t.isActive {
            if t.phase == .ringing {
                m.addItem(item("Dismiss Alarm", #selector(stopTimer)))
                m.addItem(item("Snooze 1 Minute", #selector(addMinute)))
            } else {
                m.addItem(item(t.phase == .paused ? "Resume" : "Pause", #selector(togglePauseTimer)))
                if t.isCountdown { m.addItem(item("Add 1 Minute", #selector(addMinute))) }
                m.addItem(item(t.isCountdown ? "Stop Timer" : "Stop Stopwatch", #selector(stopTimer)))
            }
            m.addItem(.separator())
        }
        let start = NSMenuItem(title: t.isActive ? "Start New Timer" : "Start Timer", action: nil, keyEquivalent: "")
        let sm = NSMenu()
        for minutes in [1, 3, 5, 10, 15, 20, 25, 30, 45, 60] {
            let it = item(minutes == 60 ? "1 hour" : "\(minutes) minute\(minutes == 1 ? "" : "s")", #selector(startPreset(_:)))
            it.representedObject = Double(minutes * 60)
            sm.addItem(it)
        }
        sm.addItem(.separator())
        sm.addItem(item("Custom…", #selector(startCustom)))
        start.submenu = sm
        m.addItem(start)
        m.addItem(item(t.isActive && !t.isCountdown ? "Restart Stopwatch" : "Start Stopwatch", #selector(startStopwatch)))
        m.addItem(.separator())

        let style = NSMenuItem(title: "Clock Style", action: nil, keyEquivalent: "")
        let stm = NSMenu()
        for c in ClockStyle.allCases {
            let it = check(c.displayName, settings.clockStyle == c, #selector(setClockStyle(_:)))
            it.representedObject = c.rawValue
            stm.addItem(it)
        }
        style.submenu = stm
        m.addItem(style)
        let sound = NSMenuItem(title: "Alarm Sound", action: nil, keyEquivalent: "")
        let som = NSMenu()
        for a in AlarmSound.allCases {
            let it = check(a.displayName, settings.alarmSound == a, #selector(setAlarmSound(_:)))
            it.representedObject = a.rawValue
            som.addItem(it)
        }
        sound.submenu = som
        m.addItem(sound)
        root.submenu = m
        return root
    }

    @objc private func startPreset(_ sender: NSMenuItem) {
        if let s = sender.representedObject as? Double { timer.startCountdown(s) }
    }

    @objc private func startCustom() {
        let alert = NSAlert()
        alert.messageText = "Custom Timer"
        alert.informativeText = "How long? For example 7, 7:30, 1:15:00, 90s or 1h 20m."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        let last = settings.lastTimerSeconds
        field.stringValue = BuddyTimer.format(last > 0 ? last : 300, roundUp: true)
        alert.accessoryView = field
        alert.addButton(withTitle: "Start")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        while alert.runModal() == .alertFirstButtonReturn {
            if let s = BuddyTimer.parseDuration(field.stringValue), s <= 24 * 3600 {
                settings.lastTimerSeconds = s
                timer.startCountdown(s)
                return
            }
            alert.informativeText = "Sorry, I couldn’t read “\(field.stringValue)”. Try 7, 7:30, 1:15:00, 90s or 1h 20m (up to 24 hours)."
        }
    }

    @objc private func startStopwatch() { timer.startStopwatch() }
    @objc private func togglePauseTimer() { timer.togglePause() }
    @objc private func addMinute() { timer.addMinute() }
    @objc private func stopTimer() { timer.stop() }

    @objc private func setClockStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let v = ClockStyle(rawValue: raw) { settings.clockStyle = v }
    }

    @objc private func setAlarmSound(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let v = AlarmSound(rawValue: raw) {
            settings.alarmSound = v
            timer.previewSound(v)
        }
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.target = self
        return it
    }

    private func check(_ title: String, _ on: Bool, _ action: Selector) -> NSMenuItem {
        let it = item(title, action)
        it.state = on ? .on : .off
        return it
    }

    @objc private func toggleVisible() { settings.isVisible.toggle() }
    @objc private func togglePaused() { settings.isPaused.toggle() }
    @objc private func toggleMusic() { settings.musicReactions.toggle() }
    @objc private func toggleSpeech() { settings.speechReactions.toggle() }
    @objc private func toggleWander() { settings.wander.toggle() }
    @objc private func showPrivacy() { onShowPrivacy?() }
    @objc private func resetPosition() {
        if !settings.isVisible { settings.isVisible = true }
        buddy.resetPosition()
    }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func setIntensity(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let v = Intensity(rawValue: raw) { settings.intensity = v }
    }

    @objc private func setCharacter(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let v = CharacterID(rawValue: raw) { settings.character = v }
    }

    @objc private func setSize(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let v = BuddySize(rawValue: raw) { settings.size = v }
    }

    /// A tiny template silhouette of Sprig for the menu bar.
    static func makeIcon() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()
            let body = NSBezierPath()
            body.move(to: NSPoint(x: 9, y: 1.5))
            body.curve(to: NSPoint(x: 15.2, y: 4.4), controlPoint1: NSPoint(x: 13.2, y: 1.5), controlPoint2: NSPoint(x: 15.2, y: 2.4))
            body.curve(to: NSPoint(x: 13, y: 13.2), controlPoint1: NSPoint(x: 15.4, y: 8), controlPoint2: NSPoint(x: 14.4, y: 11.8))
            body.curve(to: NSPoint(x: 9, y: 14.6), controlPoint1: NSPoint(x: 12, y: 14.3), controlPoint2: NSPoint(x: 10.4, y: 14.6))
            body.curve(to: NSPoint(x: 5, y: 13.2), controlPoint1: NSPoint(x: 7.6, y: 14.6), controlPoint2: NSPoint(x: 6, y: 14.3))
            body.curve(to: NSPoint(x: 2.8, y: 4.4), controlPoint1: NSPoint(x: 3.6, y: 11.8), controlPoint2: NSPoint(x: 2.6, y: 8))
            body.curve(to: NSPoint(x: 9, y: 1.5), controlPoint1: NSPoint(x: 2.8, y: 2.4), controlPoint2: NSPoint(x: 4.8, y: 1.5))
            body.close()
            // Eyes as holes.
            body.appendOval(in: NSRect(x: 5.6, y: 8.2, width: 2.2, height: 2.8))
            body.appendOval(in: NSRect(x: 10.2, y: 8.2, width: 2.2, height: 2.8))
            body.windingRule = .evenOdd
            body.fill()
            let stem = NSBezierPath()
            stem.move(to: NSPoint(x: 9, y: 14.2))
            stem.line(to: NSPoint(x: 9.2, y: 16.4))
            stem.lineWidth = 1.2
            stem.stroke()
            NSBezierPath(ovalIn: NSRect(x: 9.4, y: 15.6, width: 3.4, height: 1.9)).fill()
            NSBezierPath(ovalIn: NSRect(x: 5.8, y: 15.4, width: 3.0, height: 1.7)).fill()
            return true
        }
        img.isTemplate = true
        return img
    }
}
