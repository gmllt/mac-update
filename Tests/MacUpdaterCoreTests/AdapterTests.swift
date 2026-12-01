import Foundation
import Testing
@testable import MacUpdaterCore

struct AdapterTests {
    private func fixture(_ name: String, output: String, directory: URL) throws {
        let url = directory.appendingPathComponent(name)
        try ("#!/bin/sh\ncat <<'MAC_UPDATER_FIXTURE'\n" + output + "\nMAC_UPDATER_FIXTURE\n").write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }
    @Test func inventoriesKeepUnknownVersionsOutOfUpdateCount() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try fixture("pipx", output: #"{"venvs":{"black":{}}}"#, directory: dir)
        try fixture("uv", output: "ruff v0.12.0\n- ruff", directory: dir)
        try fixture("code", output: "example.extension@1.0.0", directory: dir)
        try fixture("claude", output: "2.0.0 (Claude Code)", directory: dir)
        try fixture("go", output: "go version go1.24 darwin/arm64", directory: dir)
        let env = ToolEnvironment(extraPath: dir.path)
        let scanner = UpdateScanner()
        for manager in [Manager.pipx, .uv, .vscode, .claude, .go] {
            let result = try await scanner.scan(manager, environment: env, brewText: "go \"example.org/tool/cmd/tool\"") { _ in }
            #expect(result.items.count == 1)
            #expect(result.items[0].maintenance)
            #expect(result.items[0].latest.isEmpty)
            #expect(result.items[0].command != nil)
        }
    }
    @Test func rustCargoAndMacOSFixtures() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try fixture("rustup", output: "stable-aarch64-apple-darwin - Update available : 1.90 -> 1.91\nrustup - Update available : 1 -> 2", directory: dir)
        try fixture("cargo-install-update", output: "Package Installed Latest Needs update\nexample v1.0.0 v2.0.0 Yes\ncurrent v1 v1 No", directory: dir)
        try fixture("softwareupdate", output: "Software Update Tool\n* Label: macOS Update-27.2", directory: dir)
        let env = ToolEnvironment(extraPath: dir.path), scanner = UpdateScanner()
        let rust = try await scanner.scan(.rustup, environment: env, brewText: "") { _ in }
        #expect(rust.items.count == 1)
        #expect(rust.items[0].command?.arguments.last == "--no-self-update")
        let cargo = try await scanner.scan(.cargo, environment: env, brewText: "") { _ in }
        #expect(cargo.items.count == 1)
        #expect(cargo.items[0].command?.arguments == ["example"])
        let system = try await scanner.scan(.macOS, environment: env, brewText: "") { _ in }
        #expect(system.items.count == 1)
        #expect(system.items[0].command?.executable == AppleSoftwareUpdates.executable)
    }
    @Test func homebrewPreflightBlocksDependenciesAndInstallerHooks() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let env = ToolEnvironment(extraPath: dir.path)
        try fixture("brew", output: "libsomething\nivanti-vpn", directory: dir)
        let formula = Candidate(.brew, "example", kind: "formula", command: Command("brew", ["upgrade", "--formula", "example"]))
        #expect(await Preflight.validate(formula, policy: SafetyPolicy(), environment: env) != nil)
        try fixture("brew", output: #"{"casks":[{"artifacts":[{"pkg":["installer.pkg"]}]}]}"#, directory: dir)
        let cask = Candidate(.brew, "example", kind: "cask", command: Command("brew", ["upgrade", "--cask", "example"]))
        #expect(await Preflight.validate(cask, policy: SafetyPolicy(approvedApplications: [cask.id]), environment: env) != nil)
        #expect(await Preflight.validate(cask, policy: SafetyPolicy(approvedApplications: [cask.id]), environment: env, allowSudo: true) == nil)
        try fixture("brew", output: #"{"casks":[{"artifacts":[{"app":["MacUpdaterFixtureNeverInstalled.app"]}]}]}"#, directory: dir)
        #expect(await Preflight.validate(cask, policy: SafetyPolicy(approvedApplications: [cask.id]), environment: env) == nil)
    }
}
