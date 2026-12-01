import Foundation

/// What you're up to, which changes how the companion behaves. It follows your
/// Mac's Focus when the app can see it, or you pick it from the menu.
public enum BuddyMode: String, CaseIterable, Sendable {
    case normal       // their usual self
    case sleep        // Sleep Focus: lying down, properly asleep, like an animal
    case headphones   // Do Not Disturb (and other Focuses): headphones on, ignoring the world
    case work         // Work Focus: typing away on a little laptop
    case reading      // Reading Focus: nose in a book
    case lockedIn     // Locked In study session: reading quietly, can't be interacted with

    public var displayName: String {
        switch self {
        case .normal: return "Normal"
        case .sleep: return "Sleeping"
        case .headphones: return "Headphones"
        case .work: return "Working"
        case .reading: return "Reading"
        case .lockedIn: return "Locked In"
        }
    }

    /// Maps a macOS Focus mode identifier to a mode. Any Focus without its own
    /// look (Do Not Disturb, Personal, Gaming, Fitness, custom ones…) means headphones.
    public static func forFocus(_ identifier: String) -> BuddyMode {
        let id = identifier.lowercased()
        if id.contains("sleep") { return .sleep }
        if id == "com.apple.focus.work" || id.hasSuffix(".work") { return .work }
        if id.contains("reading") { return .reading }
        return .headphones
    }

    /// Length of a Locked In session.
    public static let lockedInLength = 20.0 * 60
}
