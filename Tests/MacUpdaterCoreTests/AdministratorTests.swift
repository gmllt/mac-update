import Foundation
import Testing
@testable import MacUpdaterCore

struct AdministratorTests {
    @Test func privilegesRequireExplicitSupportedOperation() {
        let environment = ToolEnvironment(inherited: [:])
        #expect(environment.values["HOMEBREW_NO_SUDO"] == "1")
        #expect(environment.values["SUDO_ASKPASS"] == "/usr/bin/false")
        let item = Candidate(.brew, "example", kind: "cask", command: Command("brew", ["upgrade", "--cask", "example"]))
        let enabled = AdministratorExecution.environment(for: item, base: environment)
        #expect(enabled.values["SUDO_ASKPASS"] == nil)
        #expect(enabled.values["HOMEBREW_NO_SUDO"] == nil)
        #expect(AdministratorExecution.command(for: item, environment: environment) == item.command)
        let formula = Candidate(.brew, "example", kind: "formula", command: Command("brew", ["upgrade", "--formula", "example"]))
        #expect(!AdministratorExecution.supports(formula))
        let npm = Candidate(.npm, "example", command: Command("npm", ["install", "-g", "example"]))
        #expect(AdministratorExecution.environment(for: npm, base: environment).values == environment.values)
        let injected = Candidate(.mas, "example", command: Command("mas", ["upgrade", "--all"]))
        #expect(!AdministratorExecution.supports(injected))
        let selected = Candidate(.mas, "example", command: Command("mas", ["upgrade", "123"]))
        if let path = environment.resolve("mas") {
            #expect(AdministratorExecution.command(for: selected, environment: environment)?.executable == "/usr/bin/sudo")
            #expect(AdministratorExecution.command(for: selected, environment: environment)?.arguments == ["--", path, "upgrade", "123"])
        }
    }
    @Test func appStoreAndManagedSoftwareRemainControlled() async throws {
        let item = Candidate(.mas, "example", kind: "123", command: Command("mas", ["upgrade", "123"]))
        let policy = SafetyPolicy(approvedApplications: [item.id])
        #expect(await Preflight.validate(item, policy: policy, environment: ToolEnvironment()) != nil)
        #expect(await Preflight.validate(item, policy: policy, environment: ToolEnvironment(), allowSudo: true) == nil)
        let managed = Candidate(.mas, "Microsoft Defender", kind: "456", command: Command("mas", ["upgrade", "456"]))
        #expect(await Preflight.validate(managed, policy: SafetyPolicy(approvedApplications: [managed.id]), environment: ToolEnvironment(), allowSudo: true) != nil)
        #expect(try CLIOptions(arguments: ["--all", "--allow-sudo"]).allowSudo)
        #expect(try !CLIOptions(arguments: ["--all"]).allowSudo)
    }
    @Test func privateTerminalDoesNotLogPasswordAndPreservesExitStatus() async {
        let environment = ToolEnvironment().withAdministratorPrompt(operation: "Test")
        let script = #"stty -echo; printf '[MAC_UPDATER_SUDO_PASSWORD]:'; IFS= read -r password; stty echo; test "$password" = 'example-secret' || exit 9; printf authenticated; exit 7"#
        let result = await InteractiveCommandRunner().run(Command("/bin/sh", ["-c", script], timeout: 10), environment: environment, passwordRequest: { "example-secret" })
        #expect(result.status == 7)
        #expect(result.stdout.contains("authenticated"))
        #expect(!result.stdout.contains("example-secret"))
        #expect(!result.stdout.contains(InteractiveCommandRunner.promptMarker))
    }
    @Test func falsePasswordPromptNeverRequestsCredentials() async {
        let result = await InteractiveCommandRunner().run(Command("/usr/bin/printf", [InteractiveCommandRunner.promptMarker], timeout: 10), environment: ToolEnvironment().withAdministratorPrompt(operation: "Test"))
        #expect(result.stdout.contains("non vérifiable"))
    }

    @Test func cancellingPasswordPromptStopsBeforeAction() async {
        let command = Command("/bin/sh", ["-c", "stty -echo; printf '[MAC_UPDATER_SUDO_PASSWORD]:'; read value; printf action-started"], timeout: 5)
        let result = await InteractiveCommandRunner().run(command, environment: ToolEnvironment().withAdministratorPrompt(operation: "Test"), passwordRequest: { nil })
        #expect(!result.succeeded)
        #expect(!result.timedOut)
        #expect(!result.stdout.contains("action-started"))
    }

}
