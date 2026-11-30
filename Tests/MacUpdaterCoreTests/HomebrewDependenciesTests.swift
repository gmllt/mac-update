import Foundation
import Testing
@testable import MacUpdaterCore

struct HomebrewDependenciesTests {
    private func environment(output: String, status: Int = 0) throws -> (URL, ToolEnvironment) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let script = """
        #!/bin/sh
        if [ "$*" != "deps --formula --full-name --include-build example" ]; then
          echo "Error: unsupported dependency command: $*" >&2
          exit 64
        fi
        cat <<'DEPENDENCY_FIXTURE' \(status == 0 ? "" : ">&2")
        \(output)
        DEPENDENCY_FIXTURE
        exit \(status)
        """
        let path = dir.appendingPathComponent("brew")
        try script.write(to: path, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: path.path)
        return (dir, ToolEnvironment(extraPath: dir.path))
    }
    private var formula: Candidate { Candidate(.brew, "example", kind: "formula", command: Command("brew", ["upgrade", "--formula", "example"])) }
    @Test func supportedDependencyCommandAllowsSafeFormulaAndEmptyDependencyLists() async throws {
        for output in ["go\nsafe-dependency", ""] {
            let (dir, env) = try environment(output: output)
            defer { try? FileManager.default.removeItem(at: dir) }
            #expect(await Preflight.validate(formula, policy: SafetyPolicy(), environment: env) == nil)
        }
    }
    @Test func transitiveSensitiveDependenciesStillBlockTheUpdate() async throws {
        let (dir, env) = try environment(output: "safe-dependency\ncompany/security/openssl@3")
        defer { try? FileManager.default.removeItem(at: dir) }
        let result = await Preflight.validate(formula, policy: SafetyPolicy(), environment: env)
        #expect(result?.contains("company/security/openssl@3") == true)
    }
    @Test func failedQueriesStayBlockedAndExplainTheUnderlyingError() async throws {
        let (dir, env) = try environment(output: "Error: fixture catalog unavailable", status: 2)
        defer { try? FileManager.default.removeItem(at: dir) }
        let result = await Preflight.validate(formula, policy: SafetyPolicy(), environment: env)
        #expect(result?.contains("code 2") == true)
        #expect(result?.contains("fixture catalog unavailable") == true)
        #expect(result?.contains("--full-name") == true)
    }
}
