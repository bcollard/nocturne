// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nocturne",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Nocturne",
            path: "Sources/Nocturne",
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
