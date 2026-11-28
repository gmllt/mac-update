import Foundation
import Testing
@testable import MacUpdaterCore

struct HomebrewRefreshTests {
    private func fixture(failRefresh: Bool = false) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let script = """
        #!/bin/sh
        printf '%s\\n' "$*" >> "$HOME/calls"
        case "$1" in
          update) exit \(failRefresh ? 7 : 0) ;;
          outdated) printf '%s\\n' '{"formulae":[{"name":"fabric-ai","installed_versions":["1.0"],"current_version":"1.1"}],"casks":[{"name":"example","installed_versions":["2.0"],"current_version":"2.1"}]}' ;;
          *) exit 99 ;;
        esac
        """
        let executable = dir.appendingPathComponent("brew")
        try script.write(to: executable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: executable.path)
        return dir
    }
    @Test func guiRefreshesBeforeReadingOutdatedPackages() async throws {
        let dir = try fixture()
        defer { try? FileManager.default.removeItem(at: dir) }
        let env = ToolEnvironment(extraPath: dir.path, inherited: [:], home: dir.path)
        let result = try await UpdateScanner().scan(.brew, environment: env, brewText: "", refreshHomebrew: true) { _ in }
        #expect(result.items.map(\.name) == ["fabric-ai", "example"])
        #expect(try String(contentsOf: dir.appendingPathComponent("calls"), encoding: .utf8) == "update\noutdated --json=v2 --greedy\n")
        #expect(env.values["HOMEBREW_NO_ASK"] == "1")
        let cask = try #require(result.items.last)
        #expect(cask.command?.arguments == ["upgrade", "--greedy", "--cask", "example"])
        #expect(AdministratorExecution.supports(cask))
        #expect(SafetyPolicy().reason(cask) != nil)
    }
    @Test func failedRefreshDoesNotReportAnEmptySuccessfulScan() async throws {
        let dir = try fixture(failRefresh: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let env = ToolEnvironment(extraPath: dir.path, inherited: [:], home: dir.path)
        do {
            _ = try await UpdateScanner().scan(.brew, environment: env, brewText: "", refreshHomebrew: true) { _ in }
            Issue.record("A failed refresh must fail the Homebrew scan")
        } catch { #expect((error as NSError).code == 7) }
        #expect(try String(contentsOf: dir.appendingPathComponent("calls"), encoding: .utf8) == "update\n")
    }
    @Test func separateCLIRefreshIsNotRepeatedByScanner() async throws {
        let dir = try fixture()
        defer { try? FileManager.default.removeItem(at: dir) }
        let env = ToolEnvironment(extraPath: dir.path, inherited: [:], home: dir.path)
        _ = try await UpdateScanner().scan(.brew, environment: env, brewText: "") { _ in }
        #expect(try String(contentsOf: dir.appendingPathComponent("calls"), encoding: .utf8) == "outdated --json=v2 --greedy\n")
    }
}
