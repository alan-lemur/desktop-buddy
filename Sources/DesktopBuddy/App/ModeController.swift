import AppKit
import BuddyCore

/// Decides what mode the companion is in: a Locked In session beats everything;
/// otherwise your Mac's Focus (when we're allowed to see it); otherwise the mode
/// picked in the menu.
@MainActor
final class ModeController {
    private let settings: Settings
    let focus = FocusMonitor()
    private var ticker: Timer?
    private var observers: [() -> Void] = []
    private(set) var mode = BuddyMode.normal

    init(settings: Settings) {
        self.settings = settings
        focus.onChange = { [weak self] in self?.refresh() }
        settings.observe { [weak self] in self?.refresh() }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        t.tolerance = 0.3
        RunLoop.main.add(t, forMode: .common)
        ticker = t
        focus.poll()
        refresh()
    }

    func observe(_ f: @escaping () -> Void) { observers.append(f) }

    // MARK: Locked In

    var isLockedIn: Bool { lockedInRemaining > 0 }
    var lockedInRemaining: Double { max(0, (settings.lockedInUntil ?? .distantPast).timeIntervalSinceNow) }

    func startLockedIn() { settings.lockedInUntil = Date().addingTimeInterval(BuddyMode.lockedInLength) }
    func endLockedIn() { settings.lockedInUntil = nil }

    // MARK: Mode

    /// Where the current mode comes from, for the menu.
    var source: String {
        if isLockedIn { return "Locked In" }
        if settings.followFocus, let f = focus.active { return "your \(f.name) Focus" }
        return "the menu"
    }

    private var tickCount = 0
    private func tick() {
        tickCount += 1
        if tickCount % 3 == 0 { focus.poll() }       // reading two tiny files every 3 s
        if settings.lockedInUntil != nil, !isLockedIn { settings.lockedInUntil = nil }   // session over
        refresh(notifyAlways: isLockedIn)            // the countdown in the menu bar
    }

    private func refresh(notifyAlways: Bool = false) {
        let next: BuddyMode
        if isLockedIn { next = .lockedIn }
        else if settings.followFocus, let f = focus.active { next = BuddyMode.forFocus(f.id) }
        else { next = settings.manualMode }
        let changed = next != mode
        mode = next
        if changed || notifyAlways { observers.forEach { $0() } }
    }
}

/// Reads which Focus is on from the files macOS keeps in ~/Library/DoNotDisturb/DB.
/// That folder is private: reading it needs Full Disk Access, which the user grants in
/// System Settings. Without it we simply report `.denied` and the menu mode is used.
/// Only the Focus identifier and name are read; nothing is stored or sent anywhere.
@MainActor
final class FocusMonitor {
    enum Access: Equatable { case unknown, granted, denied }
    struct Focus: Equatable { var id: String; var name: String }

    private(set) var access = Access.unknown
    private(set) var active: Focus?
    var onChange: (() -> Void)?

    private let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/DoNotDisturb/DB")

    func poll() {
        let before = (access, active)
        do {
            let data = try Data(contentsOf: dir.appendingPathComponent("Assertions.json"))
            access = .granted
            let configs = try? Data(contentsOf: dir.appendingPathComponent("ModeConfigurations.json"))
            active = FocusDatabase.activeFocus(assertions: data, configurations: configs).map { Focus(id: $0.id, name: $0.name) }
        } catch let e as NSError where e.domain == NSCocoaErrorDomain && e.code == NSFileReadNoSuchFileError {
            access = .granted; active = nil          // no Focus has ever been turned on
        } catch {
            access = .denied; active = nil
        }
        if before.0 != access || before.1 != active {
            DebugLog.write("focus access=\(access) active=\(active?.id ?? "none")")
            onChange?()
        }
    }

}
