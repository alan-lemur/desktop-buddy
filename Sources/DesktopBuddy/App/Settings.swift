import AppKit
import BuddyCore

enum Intensity: String, CaseIterable {
    case calm, normal, lively
    var value: Double { switch self { case .calm: return 0.6; case .normal: return 1.0; case .lively: return 1.35 } }
    var title: String { rawValue.capitalized }
}

enum BuddySize: String, CaseIterable {
    case small, medium, large
    /// Character height in points (spec: roughly 120–200).
    var points: CGFloat { switch self { case .small: return 125; case .medium: return 160; case .large: return 200 } }
    var title: String { rawValue.capitalized }
}

/// User preferences, persisted in UserDefaults. Observers are notified on change.
@MainActor
final class Settings {
    private let d = UserDefaults.standard
    private var observers: [() -> Void] = []

    init() {
        d.register(defaults: [
            "visible": true, "paused": false, "music": true, "speech": true, "wander": true,
            "intensity": Intensity.normal.rawValue, "size": BuddySize.medium.rawValue,
            "explainedAudio": false, "character": CharacterID.sprig.rawValue,
            "followFocus": true, "manualMode": BuddyMode.normal.rawValue,
            "clockStyle": ClockStyle.alarm.rawValue, "alarmSound": AlarmSound.chimes.rawValue, "lastTimer": 300.0,
        ])
    }

    func observe(_ f: @escaping () -> Void) { observers.append(f) }
    private func changed() { observers.forEach { $0() } }

    var isVisible: Bool { get { d.bool(forKey: "visible") } set { d.set(newValue, forKey: "visible"); changed() } }
    var isPaused: Bool { get { d.bool(forKey: "paused") } set { d.set(newValue, forKey: "paused"); changed() } }
    var musicReactions: Bool { get { d.bool(forKey: "music") } set { d.set(newValue, forKey: "music"); changed() } }
    var speechReactions: Bool { get { d.bool(forKey: "speech") } set { d.set(newValue, forKey: "speech"); changed() } }
    var wander: Bool { get { d.bool(forKey: "wander") } set { d.set(newValue, forKey: "wander"); changed() } }
    var hasExplainedAudio: Bool { get { d.bool(forKey: "explainedAudio") } set { d.set(newValue, forKey: "explainedAudio") } }

    var intensity: Intensity {
        get { Intensity(rawValue: d.string(forKey: "intensity") ?? "") ?? .normal }
        set { d.set(newValue.rawValue, forKey: "intensity"); changed() }
    }

    var character: CharacterID {
        get { CharacterID(rawValue: d.string(forKey: "character") ?? "") ?? .sprig }
        set { d.set(newValue.rawValue, forKey: "character"); changed() }
    }

    /// Follow the Mac's Focus mode when it can be read.
    var followFocus: Bool { get { d.bool(forKey: "followFocus") } set { d.set(newValue, forKey: "followFocus"); changed() } }

    /// The mode picked in the menu (used when no Focus is on or it can't be read).
    var manualMode: BuddyMode {
        get { BuddyMode(rawValue: d.string(forKey: "manualMode") ?? "") ?? .normal }
        set { d.set(newValue.rawValue, forKey: "manualMode"); changed() }
    }

    /// End of the current Locked In session. Saved, so quitting doesn't end it early.
    var lockedInUntil: Date? {
        get { d.object(forKey: "lockedInUntil") as? Date }
        set { if let v = newValue { d.set(v, forKey: "lockedInUntil") } else { d.removeObject(forKey: "lockedInUntil") }; changed() }
    }

    /// Each companion remembers its own hat (character id → hat id).
    func hat(for c: CharacterID) -> String? { (d.dictionary(forKey: "hats") as? [String: String])?[c.rawValue] }
    func setHat(_ hat: String?, for c: CharacterID) {
        var all = (d.dictionary(forKey: "hats") as? [String: String]) ?? [:]
        all[c.rawValue] = hat
        d.set(all, forKey: "hats"); changed()
    }

    var clockStyle: ClockStyle {
        get { ClockStyle(rawValue: d.string(forKey: "clockStyle") ?? "") ?? .alarm }
        set { d.set(newValue.rawValue, forKey: "clockStyle"); changed() }
    }

    var alarmSound: AlarmSound {
        get { AlarmSound(rawValue: d.string(forKey: "alarmSound") ?? "") ?? .chimes }
        set { d.set(newValue.rawValue, forKey: "alarmSound"); changed() }
    }

    /// The last custom countdown length, offered again next time.
    var lastTimerSeconds: Double {
        get { d.double(forKey: "lastTimer") }
        set { d.set(newValue, forKey: "lastTimer") }
    }

    var size: BuddySize {
        get { BuddySize(rawValue: d.string(forKey: "size") ?? "") ?? .medium }
        set { d.set(newValue.rawValue, forKey: "size"); changed() }
    }

    /// Bottom-center of the character in global screen coordinates.
    var savedAnchor: CGPoint? {
        get {
            guard let a = d.array(forKey: "anchor") as? [Double], a.count == 2 else { return nil }
            return CGPoint(x: a[0], y: a[1])
        }
        set {
            if let p = newValue { d.set([Double(p.x), Double(p.y)], forKey: "anchor") } else { d.removeObject(forKey: "anchor") }
        }
    }

    /// Audio is wanted when visible, not paused, and at least one audio reaction is on.
    var wantsAudio: Bool { isVisible && !isPaused && (musicReactions || speechReactions) }

    var behavior: BehaviorSettings {
        var b = BehaviorSettings()
        b.paused = isPaused
        b.musicReactions = musicReactions
        b.speechReactions = speechReactions
        b.wander = wander
        b.intensity = intensity.value
        return b
    }
}
