// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "MacUpdater", platforms: [.macOS(.v14)], products: [.executable(name: "mac-updater", targets: ["MacUpdaterCLI"]), .executable(name: "MacUpdater", targets: ["MacUpdater"])], targets: [.executableTarget(name: "MacUpdaterCLI", dependencies: ["MacUpdaterCore"]), .target(name: "MacUpdaterCore"), .executableTarget(name: "MacUpdater", dependencies: ["MacUpdaterCore"]), .testTarget(name: "MacUpdaterCoreTests", dependencies: ["MacUpdaterCore"])])
