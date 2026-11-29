// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kafel",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Kafel", targets: ["Kafel"]),
    ],
    targets: [
        // The math and the drag logic, no UI: quarters, screens, coordinates, drag detection.
        .target(name: "KafelCore"),
        // The menu bar app (AppKit + Accessibility API).
        .executableTarget(name: "Kafel", dependencies: ["KafelCore"]),
        .testTarget(name: "KafelCoreTests", dependencies: ["KafelCore"]),
    ],
    swiftLanguageModes: [.v5]
)
