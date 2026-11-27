import Foundation
import Testing
@testable import MacUpdaterCore

struct CLITests {
    @Test func explicitBulkConsentAndPreview() throws {
        let options = try CLIOptions(arguments: ["--all", "--yes", "--allow-applications", "--no-refresh"])
        #expect(options.all && options.yes && options.allowApplications && !options.refresh)
        #expect(try CLIOptions(arguments: ["--dry-run"]).dryRun)
        #expect(try CLIOptions(arguments: ["--help"]).help)
        #expect(throws: (any Error).self) { try CLIOptions(arguments: []) }
        #expect(throws: (any Error).self) { try CLIOptions(arguments: ["--yes"]) }
        #expect(throws: (any Error).self) { try CLIOptions(arguments: ["--all", "--force"]) }
    }
    @Test func sharedLockPreventsConcurrentRunsAndReleases() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let gui = OperationLock(), cli = OperationLock()
        #expect(try gui.acquire(directory: directory))
        #expect(try !cli.acquire(directory: directory))
        gui.release()
        #expect(try cli.acquire(directory: directory))
        cli.release()
    }
    @Test func bulkApprovalCannotOverrideSecurityOrExclusions() {
        let item = Candidate(.brew, "ivanti-vpn", kind: "cask", command: Command("brew", ["upgrade", "--cask", "ivanti-vpn"]))
        #expect(SafetyPolicy(approvedApplications: [item.id]).reason(item) != nil)
    }
}
