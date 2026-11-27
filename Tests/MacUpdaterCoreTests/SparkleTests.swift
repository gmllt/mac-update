import Foundation
import Testing
@testable import MacUpdaterCore

struct SparkleTests {
    private func app(_ name: String, root: URL, feed: String = "https://example.org/appcast.xml", identifier: String = "org.example.fixture") throws -> URL {
        let url = root.appendingPathComponent(name + ".app")
        try FileManager.default.createDirectory(at: url.appendingPathComponent("Contents/Frameworks/Sparkle.framework"), withIntermediateDirectories: true)
        let info = ["CFBundleIdentifier": identifier, "CFBundleDisplayName": name, "CFBundleVersion": "100", "CFBundleShortVersionString": "1.0", "SUFeedURL": feed, "SUPublicEDKey": Data(repeating: 1, count: 32).base64EncodedString()]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: url.appendingPathComponent("Contents/Info.plist"))
        return url
    }
    @Test func discoveryExcludesManagedDuplicatesAndUnsafeFeeds() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try app("Standalone", root: root)
        _ = try app("BrewManaged", root: root)
        _ = try app("Cisco VPN", root: root)
        _ = try app("PlainHTTP", root: root, feed: "http://example.org/feed")
        let store = try app("Store", root: root)
        try FileManager.default.createDirectory(at: store.appendingPathComponent("Contents/_MASReceipt"), withIntermediateDirectories: true)
        try Data().write(to: store.appendingPathComponent("Contents/_MASReceipt/receipt"))
        let apps = SparkleSupport.applications(roots: [root], excluding: ["BrewManaged.app"])
        #expect(apps.map(\.name) == ["Standalone"])
        #expect(SparkleSupport.applications(roots: [root], excluding: ["BrewManaged.app"], policy: SafetyPolicy(exclusions: ["Standalone"])).isEmpty)
    }
    @Test func realBrewArtifactShapesAreDeduplicated() throws {
        let json = #"{"casks":[{"artifacts":[{"app":["A.app",{"target":"Renamed.app"}]},{"app":["B.app"],"target":"/Applications/Other.app"}]}]}"#
        #expect(try SparkleSupport.caskApplicationNames(json: json) == ["A.app", "Renamed.app", "B.app", "Other.app"])
        #expect(throws: (any Error).self) { try SparkleSupport.caskApplicationNames(json: "{}") }
    }
    @Test func selectedSparkleAppRequiresApprovalAndHasStablePathIdentity() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try app("Standalone", root: root)
        let application = try #require(SparkleSupport.applications(roots: [root]).first)
        let item = try SparkleSupport.candidate(application: application, bridge: "/tmp/bridge", probeJSON: #"{"version":"200","displayVersion":"2.0"}"#)
        #expect(item.applicationPath == application.url.path)
        #expect(item.latest == "2.0")
        #expect(item.command?.arguments == ["--install", application.url.path])
        #expect(item.id == "sparkle:application:" + application.url.path)
        #expect(SafetyPolicy().reason(item) != nil)
        #expect(SafetyPolicy(approvedApplications: [item.id]).reason(item) == nil)
        #expect(!AdministratorExecution.supports(item)) // Never route Sparkle through sudo/PTY.
        #expect(throws: (any Error).self) { try SparkleSupport.candidate(application: application, bridge: "/tmp/bridge", probeJSON: "invalid") }
    }
    @Test func preflightRevalidatesApplicationAndAdminUsesNativeSparkle() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try app("Standalone", root: root)
        let binary = root.appendingPathComponent("mac-updater-sparkle")
        try "#!/bin/sh\nexit 0\n".write(to: binary, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: binary.path)
        let environment = ToolEnvironment(extraPath: root.path)
        let bridge = try #require(SparkleSupport.bridge(environment: environment))
        let application = try #require(SparkleSupport.applications(roots: [root]).first)
        let item = try SparkleSupport.candidate(application: application, bridge: bridge, probeJSON: #"{"version":"200"}"#)
        let policy = SafetyPolicy(approvedApplications: [item.id])
        #expect(await Preflight.validate(item, policy: policy, environment: environment) == nil)
        #expect(AdministratorExecution.command(for: item, environment: environment)?.arguments == ["--install", application.url.path, "--allow-admin"])
        #expect(AdministratorExecution.environment(for: item, base: environment).values == environment.values)
        try FileManager.default.removeItem(at: application.url.appendingPathComponent("Contents/Info.plist"))
        #expect(await Preflight.validate(item, policy: policy, environment: environment) != nil)
    }

}
