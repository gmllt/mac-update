import Foundation
import Testing
@testable import MacUpdaterCore

struct AppleAndIDEUpdatesTests {
    @Test func appleLabelsAndExactInstallationCommands() throws {
        let updates = AppleSoftwareUpdates.parse("""
        Software Update Tool
        * Label: macOS Example 27.3-AB123
            Title: macOS Example, Version: 27.3, Action: restart,
        * Label: Command Line Tools for Xcode-27.3
        - Label: Safari-27.3
        * Label: --all
        """)
        #expect(updates.count == 3)
        let item = try #require(updates.first)
        #expect(item.name == "macOS Example 27.3-AB123")
        #expect(SafetyPolicy().reason(item) == nil)
        #expect(SafetyPolicy(exclusions: ["Example"]).reason(item) != nil)
        #expect(AppleSoftwareUpdates.supports(item))
        let normal = try #require(AppleSoftwareUpdates.command(for: item))
        #expect(!normal.arguments.contains("--restart"))
        #expect(!normal.arguments.contains("--agree-to-license"))
        let license = try #require(AppleSoftwareUpdates.command(for: item, restart: true, agreeToLicense: true))
        #expect(AppleSoftwareUpdates.isAuthenticatedCommand(license))
        #expect(license.arguments.suffix(2) == ["--agree-to-license", "--restart"])
        #expect(normal.arguments.contains("--stdinpass"))
        #expect(AppleSoftwareUpdates.isAuthenticatedCommand(normal))
        let restart = try #require(AppleSoftwareUpdates.command(for: item, restart: true))
        #expect(restart.arguments.last == "--restart")
        #expect(AppleSoftwareUpdates.isAuthenticatedCommand(restart))
        #expect(!AppleSoftwareUpdates.isAuthenticatedCommand(Command(normal.executable, normal.arguments + ["--all"])))
        #expect(!AppleSoftwareUpdates.supports(Candidate(.macOS, "--all", command: Command(AppleSoftwareUpdates.executable, ["--install", "--all", "--verbose"]))))
        #expect(!AppleSoftwareUpdates.validLabel("label\n--all"))
        #expect(!AppleSoftwareUpdates.validLabel("label\0"))
    }
    @Test func appleNeverStartsWithoutExplicitAuthorization() async throws {
        let item = try #require(AppleSoftwareUpdates.parse("* Label: FixtureUpdate-1").first)
        let env = ToolEnvironment()
        #expect(await Preflight.validate(item, policy: SafetyPolicy(), environment: env) != nil)
        let command = try #require(AppleSoftwareUpdates.command(for: item))
        // Authorization must fail before launching the real Apple executable or asking for a password.
        let result = await CommandRunner().run(command, environment: env)
        #expect(result.status == 126)
        #expect(result.stdout.isEmpty)
        #expect(throws: (any Error).self) { try CLIOptions(arguments: ["--all", "--restart"]) }
        #expect(try CLIOptions(arguments: ["--all", "--allow-sudo", "--restart"]).restart)
    }
    @Test func applePreflightRechecksSelectedLabel() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let tool = root.appendingPathComponent("softwareupdate")
        func fixture(_ text: String) throws {
            try Data(("#!/bin/sh\nprintf '%s\\n' '" + text + "'\n").utf8).write(to: tool)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: tool.path)
        }
        let item = try #require(AppleSoftwareUpdates.parse("* Label: FixtureUpdate-1").first)
        let env = ToolEnvironment(extraPath: root.path)
        try fixture("* Label: FixtureUpdate-1")
        #expect(await Preflight.validate(item, policy: SafetyPolicy(), environment: env, allowSudo: true) == nil)
        try fixture("No new software available.")
        #expect(await Preflight.validate(item, policy: SafetyPolicy(), environment: env, allowSudo: true) != nil)
    }
    @Test func secretInputIsSeparateFromArgumentsAndCapturedOutput() async {
        let command = Command("/bin/sh", ["-c", "IFS= read -r value; test \"$value\" = 'fixture-secret' || exit 9; printf authenticated"], timeout: 5)
        let result = await CommandRunner().runProcess(command, environment: ToolEnvironment(), input: Data("fixture-secret\n".utf8)) { _ in }
        #expect(result.succeeded)
        #expect(result.stdout == "authenticated")
        #expect(!result.stdout.contains("fixture-secret"))
        #expect(result.stderr.isEmpty)
    }
    @Test func jetBrainsXMLKeepsPluginIdentityAndRejectsOptions() {
        let valid = JetBrainsPlugins.descriptor(Data("<idea-plugin><id>org.example.plugin</id><version>2.1</version><depends>ignored</depends></idea-plugin>".utf8))
        #expect(valid?.id == "org.example.plugin")
        #expect(valid?.version == "2.1")
        #expect(JetBrainsPlugins.descriptor(Data("<idea-plugin><id>--all</id></idea-plugin>".utf8)) == nil)
        #expect(JetBrainsPlugins.descriptor(Data("<idea-plugin><id>org.example/plugin</id></idea-plugin>".utf8)) == nil)
        #expect(JetBrainsPlugins.descriptor(Data("not XML".utf8)) == nil)
    }
    @Test func jetBrainsInventoryUsesNativeTargetedUpdater() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let app = root.appendingPathComponent("Applications/IntelliJ IDEA.app")
        let resources = app.appendingPathComponent("Contents/Resources")
        let launcher = app.appendingPathComponent("Contents/MacOS/idea")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: launcher.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexit 99\n".utf8).write(to: launcher)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: launcher.path)
        try Data(#"{"productCode":"IU","version":"2026.3","dataDirectoryName":"IntelliJIdea2026.3"}"#.utf8).write(to: resources.appendingPathComponent("product-info.json"))
        let env = ToolEnvironment(inherited: [:], home: root.path)
        let ide = try #require(JetBrainsPlugins.installations(environment: env, roots: [root.appendingPathComponent("Applications")]).first)
        let jar = root.appendingPathComponent("Library/Application Support/JetBrains/IntelliJIdea2026.3/plugins/example/lib/plugin.jar")
        try FileManager.default.createDirectory(at: jar.deletingLastPathComponent(), withIntermediateDirectories: true)
        let xml = root.appendingPathComponent("META-INF/plugin.xml")
        try FileManager.default.createDirectory(at: xml.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("<idea-plugin><id>org.example.plugin</id><version>1.0</version></idea-plugin>".utf8).write(to: xml)
        let zip = Process()
        zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        zip.currentDirectoryURL = root
        zip.arguments = ["-q", jar.path, "META-INF/plugin.xml"]
        try zip.run(); zip.waitUntilExit()
        #expect(zip.terminationStatus == 0)
        let items = await JetBrainsPlugins.inventory(ide, environment: env)
        #expect(items.count == 1)
        #expect(items.first?.current == "1.0")
        #expect(items.first?.command?.arguments == ["update", "org.example.plugin"])
        #expect(items.first?.maintenance == true)
        #expect(items.first?.applicationPath == ide.url.path)
        // The fake launcher must not be invoked while searching.
        #expect(items.first?.command?.executable == ide.launcher)
    }
}
