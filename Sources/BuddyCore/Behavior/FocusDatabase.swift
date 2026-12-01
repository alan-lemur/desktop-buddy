import Foundation

/// Reads macOS's Focus database (~/Library/DoNotDisturb/DB): which Focus is on, and its
/// name. Tolerant by design: if a macOS update changes the format, the answer is simply
/// "no Focus" rather than a crash.
public enum FocusDatabase {
    public static func activeFocus(assertions: Data, configurations: Data?) -> (id: String, name: String)? {
        guard let root = try? JSONSerialization.jsonObject(with: assertions) as? [String: Any],
              let entries = root["data"] as? [[String: Any]] else { return nil }
        var id: String?
        for e in entries {
            for r in (e["storeAssertionRecords"] as? [[String: Any]]) ?? [] {
                if let d = r["assertionDetails"] as? [String: Any], let m = d["assertionDetailsModeIdentifier"] as? String { id = m }
            }
        }
        guard let mode = id else { return nil }
        var name = mode
        if let c = configurations, let croot = try? JSONSerialization.jsonObject(with: c) as? [String: Any] {
            for e in (croot["data"] as? [[String: Any]]) ?? [] {
                if let configs = e["modeConfigurations"] as? [String: Any], let m = configs[mode] as? [String: Any],
                   let info = m["mode"] as? [String: Any], let n = info["name"] as? String { name = n }
            }
        }
        if name == mode { name = fallbackName(mode) }
        return (mode, name)
    }

    public static func fallbackName(_ id: String) -> String {
        if id.contains("sleep") { return "Sleep" }
        if id.contains("donotdisturb") { return "Do Not Disturb" }
        return (id.split(separator: ".").last.map(String.init) ?? id).capitalized
    }
}
