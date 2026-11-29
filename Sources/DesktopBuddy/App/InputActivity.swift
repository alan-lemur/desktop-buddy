import CoreGraphics

/// Privacy-preserving activity sensing.
///
/// `CGEventSource.secondsSinceLastEventType` reports only *how long ago* the last
/// event of a type happened. It needs no Accessibility or Input Monitoring
/// permission and never reveals which keys were pressed. That is all the
/// character needs to tell "typing a lot" from "idle".
enum InputActivity {
    private static let anyInput = CGEventType(rawValue: ~0)!

    static func secondsSinceAnyInput() -> Double {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    static func secondsSinceKeyPress() -> Double {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
    }
}
