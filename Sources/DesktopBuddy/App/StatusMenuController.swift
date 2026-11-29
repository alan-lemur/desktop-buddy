import AppKit
import BuddyCore

/// The menu bar control: the only UI the app has.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let settings: Settings
    private let audio: AudioListener
    private let buddy: BuddyController
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    var onShowPrivacy: (() -> Void)?

    init(settings: Settings, audio: AudioListener, buddy: BuddyController) {
        self.settings = settings
        self.audio = audio
        self.buddy = buddy
        super.init()
        statusItem.button?.image = Self.makeIcon()
        statusItem.button?.toolTip = "Desktop Buddy"
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) { rebuild() }

    private func rebuild() {
        menu.removeAllItems()

        let who = settings.character
        let header = NSMenuItem(title: settings.isVisible ? buddy.caption : "\(who.displayName) \(who.isPlural ? "are" : "is") hidden", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        menu.addItem(item(settings.isVisible ? "Hide Companion" : "Show Companion", #selector(toggleVisible), key: "h"))
        let companion = NSMenuItem(title: "Companion", action: nil, keyEquivalent: "")
        let cm = NSMenu()
        for c in CharacterID.allCases {
            let it = check(c.displayName, settings.character == c, #selector(setCharacter(_:)))
            it.representedObject = c.rawValue
            cm.addItem(it)
        }
        companion.submenu = cm
        menu.addItem(companion)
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
