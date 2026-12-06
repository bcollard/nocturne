// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nocturne",
    platforms: [.macOS(.v14)],
    targets: [
        // The XPC protocol and code-signing checks used by both processes.
        .target(
            name: "NocturneShared",
            path: "Sources/NocturneShared",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Nocturne",
            dependencies: ["NocturneShared"],
            path: "Sources/Nocturne",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // Root helper for "Keep Awake with Lid Closed". Runs as a launchd
        // daemon registered through SMAppService.
        .executableTarget(
            name: "NocturneHelper",
            dependencies: ["NocturneShared"],
            path: "Sources/NocturneHelper",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "NocturneTests",
            dependencies: ["Nocturne"],
            path: "Tests/NocturneTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
