import Foundation

public struct ToolEnvironment: Sendable {
    public let values: [String: String]
    public init(extraPath: String = "", inherited: [String: String] = ProcessInfo.processInfo.environment, home: String = FileManager.default.homeDirectoryForCurrentUser.path) {
        let known = ["\(home)/.local/bin", "\(home)/.cargo/bin", "\(home)/.n/bin", "\(home)/go/bin", "\(home)/venvs/global/bin", "/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin", "/Applications/Visual Studio Code.app/Contents/Resources/app/bin"]
        var seen = Set<String>()
        let paths = (extraPath.split(separator: ":").map(String.init) + known + (inherited["PATH"] ?? "").split(separator: ":").map(String.init)).filter { $0.hasPrefix("/") && seen.insert($0).inserted }
        var env = inherited
        env["HOME"] = home; env["PATH"] = paths.joined(separator: ":")
        env["LC_ALL"] = "en_US.UTF-8"; env["LANG"] = "en_US.UTF-8"
        // Homebrew confirmation is handled by Upmantle before any selected upgrade.
        env["HOMEBREW_NO_ASK"] = "1"
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"; env["HOMEBREW_NO_INSTALL_CLEANUP"] = "1"
        env["HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK"] = "1"
        env["HOMEBREW_NO_ENV_HINTS"] = "1"; env["HOMEBREW_NO_ANALYTICS"] = "1"
        env["CI"] = "1"; env["NONINTERACTIVE"] = "1"; env["GIT_TERMINAL_PROMPT"] = "0"
        env["SUDO_ASKPASS"] = "/usr/bin/false"
        env["HOMEBREW_NO_SUDO"] = "1"
        self.values = env
    }
    private init(values: [String: String]) { self.values = values }
    public func withAdministratorPrompt(operation: String) -> ToolEnvironment {
        var env = values
        env.removeValue(forKey: "SUDO_ASKPASS")
        env["SUDO_PROMPT"] = InteractiveCommandRunner.promptMarker
        env["MAC_UPDATER_OPERATION"] = operation
        env.removeValue(forKey: "HOMEBREW_NO_SUDO")
        env.removeValue(forKey: "NONINTERACTIVE")
        env.removeValue(forKey: "CI")
        return ToolEnvironment(values: env)
    }
    public func resolve(_ name: String) -> String? {
        if name.hasPrefix("/") { return FileManager.default.isExecutableFile(atPath: name) ? name : nil }
        return (values["PATH"] ?? "").split(separator: ":").map { "\($0)/\(name)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
    public func managerPath(_ manager: Manager) -> String? {
        if manager == .intellij { return JetBrainsPlugins.installations(environment: self).first?.launcher }
        return manager == .sparkle ? SparkleSupport.bridge(environment: self) : resolve(manager.executable)
    }
    public var brewfile: URL? {
        let home = values["HOME"] ?? ""
        let candidates = [values["HOMEBREW_BUNDLE_FILE_GLOBAL"], values["XDG_CONFIG_HOME"].map { "\($0)/homebrew/Brewfile" }, "\(home)/.homebrew/Brewfile", "\(home)/.Brewfile"].compactMap { $0 }
        return candidates.first.map { URL(fileURLWithPath: $0) }.flatMap { first in
            // An explicitly configured path wins even if absent. Otherwise inspect fallbacks.
            if values["HOMEBREW_BUNDLE_FILE_GLOBAL"] != nil || values["XDG_CONFIG_HOME"] != nil { return first }
            return candidates.first(where: { FileManager.default.fileExists(atPath: $0) }).map { URL(fileURLWithPath: $0) }
        }
    }
}

public struct BrewEntry: Identifiable, Hashable, Sendable {
    public let type: String
    public let name: String
    public var id: String { type + ":" + name }
}
public enum BrewfileReader {
    /// Only literal declarations: never execute the Ruby DSL or hooks.
    public static func entries(_ text: String) -> [BrewEntry] {
        let pattern = #"^\s*(brew|cask|tap|mas|go|cargo|uv|vscode|npm)\s+["']([^"'\n]+)["']"#
        let regex = try! NSRegularExpression(pattern: pattern, options: .anchorsMatchLines)
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            guard let t = Range($0.range(at: 1), in: text), let n = Range($0.range(at: 2), in: text) else { return nil }
            return BrewEntry(type: String(text[t]), name: String(text[n]))
        }
    }
}
