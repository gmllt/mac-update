// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Upmantle",
    defaultLocalization: "fr",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Upmantle", targets: ["MacUpdater"]),
        // A distinct build product avoids case collisions on default macOS volumes.
        // Packaging installs this executable as `upmantle`, with a `mac-updater` alias.
        .executable(name: "upmantle-cli", targets: ["MacUpdaterCLI"]),
    ],
    targets: [
        .target(name: "MacUpdaterCore", resources: [.process("Resources")]),
        .executableTarget(name: "MacUpdater", dependencies: ["MacUpdaterCore"]),
        .executableTarget(name: "MacUpdaterCLI", dependencies: ["MacUpdaterCore"]),
        .testTarget(name: "MacUpdaterCoreTests", dependencies: ["MacUpdaterCore"]),
    ]
)
