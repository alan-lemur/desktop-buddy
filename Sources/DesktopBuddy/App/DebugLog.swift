import Foundation

/// Opt-in diagnostics written to ~/Library/Logs/DesktopBuddy/debug.log.
/// Enable with: defaults write app.desktopbuddy.DesktopBuddy debugLog -bool YES
/// Logs only behavior states and summary numbers — never audio or keystrokes.
enum DebugLog {
    static let enabled = UserDefaults.standard.bool(forKey: "debugLog")
    private static let handle: FileHandle? = {
        guard enabled else { return nil }
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DesktopBuddy")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("debug.log")
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        let h = try? FileHandle(forWritingTo: url)
        h?.seekToEndOfFile()
        return h
    }()

    static func write(_ message: String) {
        guard enabled, let handle else { return }
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        handle.write(line.data(using: .utf8)!)
    }
}
