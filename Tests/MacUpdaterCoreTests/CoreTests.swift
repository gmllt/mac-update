import Foundation
import Testing
@testable import MacUpdaterCore

struct CoreTests {
    @Test func testBrewJSON() throws {
        let json = #"{"formulae":[{"name":"ripgrep","installed_versions":["14.0"],"current_version":"15.0"}],"casks":[{"name":"rectangle","installed_versions":["0.8"],"current_version":"0.9"}]}"#
        let items = try UpdateParsers.brew(json)
        #expect(items.count == 2)
        #expect(items[0].command?.arguments == ["upgrade", "--formula", "ripgrep"])
        #expect(items[1].id == "brew:cask:rectangle")
        #expect(throws: (any Error).self) { try UpdateParsers.brew("{}") }
        #expect(throws: (any Error).self) { try UpdateParsers.brew("network error") }
    }
    @Test func testNpmScopedPackageAndVersion() throws {
        let json = #"{"@scope/tool":{"current":"1.0","wanted":"1.1","latest":"2.0"},"--evil":{"latest":"1"}}"#
        let result = try UpdateParsers.npm(json)
        #expect(result.count == 1)
        #expect(result[0].command?.arguments == ["install", "--global", "@scope/tool@2.0"])
        #expect(!(UpdateParsers.validName("x;touch /tmp/evil")))
        #expect(!(UpdateParsers.validName("$(id)")))
        #expect(!(UpdateParsers.validName("--force")))
        #expect(throws: (any Error).self) { try UpdateParsers.npm(#"{"error":{"code":"EACCES"}}"#) }
    }
    @Test func testMasParser() {
        let items = UpdateParsers.mas("123456 Example App (1.0 -> 2.0)\n")
        #expect(items.first?.name == "Example App")
        #expect(items.first?.command?.arguments == ["upgrade", "123456"])
    }
    @Test func testSafetyCannotOverrideProtectedName() {
        let item = Candidate(.brew, "cisco-secure-client", kind: "cask", command: Command("brew", ["upgrade", "--cask", "cisco-secure-client"]))
        let policy = SafetyPolicy(approvedApplications: [item.id])
        #expect(policy.reason(item) != nil)
        let safe = Candidate(.brew, "rectangle", kind: "cask", command: Command("brew", ["upgrade", "--cask", "rectangle"]))
        #expect(SafetyPolicy().reason(safe) != nil)
        #expect(SafetyPolicy(approvedApplications: [safe.id]).reason(safe) == nil)
        #expect(SafetyPolicy(exclusions: ["rectangle"]).reason(safe) != nil)
        #expect(SafetyPolicy().reason(Candidate(.macOS, "macOS")) != nil)
    }
    @Test func testBrewfileDoesNotExecuteRuby() {
        let entries = BrewfileReader.entries("# brew \"ignored\"\nbrew \"ripgrep\"\ngo 'example.org/tool/cmd/tool'\nsystem 'touch /tmp/never'\nif true\n cask \"rectangle\"\nend")
        #expect(entries.map(\.type) == ["brew", "go", "cask"])
    }
    @Test func testGUIPathAndNoRelativeDirectories() {
        let env = ToolEnvironment(extraPath: ".:/tmp/tools:/tmp/tools", inherited: ["PATH": "relative:/usr/bin"], home: "/Users/example")
        let paths = env.values["PATH"]!.split(separator: ":").map(String.init)
        #expect(paths.first == "/tmp/tools")
        #expect(paths.filter { $0 == "/tmp/tools" }.count == 1)
        #expect(!(paths.contains("."))); #expect(!(paths.contains("relative")))
        #expect(paths.contains("/Users/example/.n/bin"))
        #expect(env.values["HOMEBREW_NO_INSTALL_CLEANUP"] == "1")
    }
    @Test func testBrewfilePrecedence() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".homebrew"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        try "brew \"rg\"".write(to: home.appendingPathComponent(".homebrew/Brewfile"), atomically: true, encoding: .utf8)
        #expect(ToolEnvironment(inherited: [:], home: home.path).brewfile?.lastPathComponent == "Brewfile")
        #expect(ToolEnvironment(inherited: ["HOMEBREW_BUNDLE_FILE_GLOBAL": "/tmp/custom"], home: home.path).brewfile?.path == "/tmp/custom")
    }
    @Test func testCacheAgeAndSymlinkProtection() throws {
        let fm = FileManager.default
        let home = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let root = home.appendingPathComponent("Library/Caches/Homebrew/downloads")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: home) }
        let old = root.appendingPathComponent("old"), recent = root.appendingPathComponent("recent"), personal = home.appendingPathComponent("personal")
        try Data("old".utf8).write(to: old); try Data("recent".utf8).write(to: recent); try Data("keep".utf8).write(to: personal)
        try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -9 * 86400)], ofItemAtPath: old.path)
        try fm.createSymbolicLink(at: root.appendingPathComponent("link"), withDestinationURL: personal)
        let files = try BrewDownloadCache.files(home: home, deep: false)
        #expect(files.map(\.url.lastPathComponent) == ["old"])
        #expect(try BrewDownloadCache.files(home: home, deep: true).count == 2)
        try BrewDownloadCache.remove(files[0], home: home)
        #expect(fm.fileExists(atPath: personal.path))
        #expect(fm.fileExists(atPath: recent.path))
        #expect(throws: (any Error).self) { try BrewDownloadCache.remove(CacheFile(url: personal, size: 4), home: home) }
        try fm.removeItem(at: root)
        try fm.createSymbolicLink(at: root, withDestinationURL: home)
        #expect(throws: (any Error).self) { try BrewDownloadCache.files(home: home, deep: true) }
    }
    @Test func testRunnerSeparatesStreamsAndContinuesAfterFailure() async {
        let runner = CommandRunner(), env = ToolEnvironment()
        let result = await runner.run(Command("/bin/sh", ["-c", "printf output; printf error >&2; exit 7"]), environment: env)
        #expect(result.status == 7); #expect(result.stdout == "output"); #expect(result.stderr == "error")
        let next = await runner.run(Command("/usr/bin/printf", ["ok"]), environment: env)
        #expect(next.succeeded)
        let missing = await runner.run(Command("mac-updater-nonexistent-command", []), environment: env)
        #expect(missing.status == 127)
    }
    @Test func testRunnerTimeout() async {
        let result = await CommandRunner().run(Command("/bin/sleep", ["10"], timeout: 0.1), environment: ToolEnvironment())
        #expect(result.timedOut); #expect(result.status == 124)
    }
    @Test func testCleanupCommandsNeverTargetUserData() {
        let plan = CleanupPlanner.plan(deep: true, environment: ToolEnvironment())
        #expect(!(plan.contains { $0.command?.executable == "rm" || $0.command?.executable == "docker" || $0.command?.arguments.contains("cleanup") == true }))
    }
    @Test func testHistoryRoundTrip() throws {
        let record = OperationRecord(date: Date(), title: "Failure", command: "brew upgrade rg", status: 1, duration: 1.5, logFile: "/tmp/log", diskDelta: -100)
        let decoded = try JSONDecoder().decode(OperationRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded.id == record.id); #expect(decoded.diskDelta == -100)
    }
}
