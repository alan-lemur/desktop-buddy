// swift-tools-version:5.10
//
// Desktop Buddy — an ambient desktop companion for macOS.
//
// Targets:
//   BuddyCore    Pure logic: animation rig, clips, behavior state machine,
//                audio feature analysis, typing detection, CoreGraphics renderer.
//                No AppKit, so it is unit-testable and reusable.
//   DesktopBuddy The AppKit application: floating window, menu bar, system
//                sensing (input idle times, cursor, Core Audio process tap).
import PackageDescription

let package = Package(
    name: "DesktopBuddy",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "DesktopBuddy", targets: ["DesktopBuddy"]),
    ],
    targets: [
        .target(name: "BuddyCore"),
        .executableTarget(name: "DesktopBuddy", dependencies: ["BuddyCore"]),
        .testTarget(name: "BuddyCoreTests", dependencies: ["BuddyCore"]),
    ]
)
