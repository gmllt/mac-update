import Foundation

/// Use Apple's installer as the logged-in user; volume-owner authorization stays with Apple.
public enum AppleSoftwareUpdates {
    public static let executable = "/usr/sbin/softwareupdate"
    public static func validLabel(_ label: String) -> Bool {
        !label.isEmpty && !label.hasPrefix("-") && !label.contains("\n") && !label.contains("\r") && !label.contains("\0")
    }
    public static func parse(_ text: String) -> [Candidate] {
        text.components(separatedBy: "\n").compactMap { line in
            let value = line.trimmingCharacters(in: .whitespaces)
            guard value.hasPrefix("* Label: ") || value.hasPrefix("- Label: ") else { return nil }
            let label = String(value.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            guard validLabel(label) else { return nil }
            return Candidate(.macOS, label, kind: "système", command: Command(executable, ["--install", label, "--verbose"], timeout: 7200), note: "Installation Apple. Une authentification du propriétaire du Mac peut être demandée ; un redémarrage peut être nécessaire.")
        }
    }
    public static func supports(_ item: Candidate) -> Bool {
        item.manager == .macOS && validLabel(item.name) && item.command?.executable == executable && item.command?.arguments == ["--install", item.name, "--verbose"]
    }
    public static func command(for item: Candidate, restart: Bool = false, agreeToLicense: Bool = false) -> Command? {
        guard supports(item) else { return nil }
        return Command(executable, item.command!.arguments + ["--user", NSUserName(), "--stdinpass"] + (agreeToLicense ? ["--agree-to-license"] : []) + (restart ? ["--restart"] : []), timeout: 7200)
    }
    static func isAuthenticatedCommand(_ command: Command) -> Bool {
        let args = command.arguments
        guard command.executable == executable, (6...8).contains(args.count),
              args[0] == "--install", validLabel(args[1]), args[2] == "--verbose", args[3] == "--user", args[4] == NSUserName(), args[5] == "--stdinpass" else { return false }
        let options = Array(args.dropFirst(6))
        return options == [] || options == ["--restart"] || options == ["--agree-to-license"] || options == ["--agree-to-license", "--restart"]
    }
}
