import Foundation

public enum AdministratorExecution {
    public static func environment(for item: Candidate, base: ToolEnvironment) -> ToolEnvironment {
        guard supports(item) else { return base }
        return base.withAdministratorPrompt(operation: item.name)
    }
    public static func supports(_ item: Candidate) -> Bool {
        if item.manager == .macOS { return AppleSoftwareUpdates.supports(item) }
        guard let command = item.command else { return false }
        if item.manager == .brew {
            return item.kind == "cask" && command.executable == "brew" && (["upgrade", "--cask", item.name] == command.arguments || ["upgrade", "--greedy", "--cask", item.name] == command.arguments)
        }
        if item.manager == .mas {
            return command.executable == "mas" && command.arguments.count == 2 && command.arguments[0] == "upgrade" && command.arguments[1].range(of: #"^[0-9]+$"#, options: .regularExpression) != nil
        }
        return false
    }
    public static func command(for item: Candidate, environment: ToolEnvironment) -> Command? {
        if item.manager == .macOS { return AppleSoftwareUpdates.command(for: item) }
        if item.manager == .sparkle, let path = item.applicationPath, let bridge = SparkleSupport.bridge(environment: environment), item.command?.executable == bridge, item.command?.arguments == ["--install", path] {
            return Command(bridge, ["--install", path, "--allow-admin"], timeout: item.command!.timeout)
        }
        guard supports(item), let command = item.command else { return item.command }
        // Never run brew as root. It delegates its privileged filesystem/install actions to sudo.
        guard item.manager == .mas, let path = environment.resolve("mas") else { return command }
        return Command("/usr/bin/sudo", ["--", path] + command.arguments, timeout: command.timeout)
    }
}
