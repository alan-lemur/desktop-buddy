import AppKit

// Developer tools (no UI): rendering and offline audio analysis.
let arguments = CommandLine.arguments
if arguments.contains("--render-logo") { exit(LogoTool.run(arguments)) }
if arguments.contains(where: { $0.hasPrefix("--render") }) { exit(RenderTool.run(arguments)) }
if arguments.contains("--analyze") { exit(AnalyzeTool.run(arguments)) }

// The app: a menu bar accessory (no Dock icon) with one floating character window.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
