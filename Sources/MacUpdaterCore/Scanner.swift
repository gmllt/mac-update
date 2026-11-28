import Foundation
public struct ScanResult: Sendable {
    public let items: [Candidate]
    public let detail: String
    public let failures: Int
    public init(items: [Candidate], detail: String, failures: Int = 0) { self.items = items; self.detail = detail; self.failures = failures }
}
public struct UpdateScanner: Sendable {
    public let runner: CommandRunner
    public init(runner: CommandRunner = CommandRunner()) { self.runner = runner }
    public func scan(_ manager: Manager, environment: ToolEnvironment, brewText: String, policy: SafetyPolicy = SafetyPolicy(), refreshHomebrew: Bool = false, output: @escaping @Sendable (String) -> Void) async throws -> ScanResult {
        func run(_ args: [String], accepted: Set<Int32> = [0], timeout: TimeInterval = 300) async throws -> String {
            let command = Command(manager.executable, args, timeout: timeout)
            output("\n> \(command.display)\n")
            let result = await runner.run(command, environment: environment, output: output)
            guard accepted.contains(result.status), !result.timedOut else { throw NSError(domain: "MacUpdater", code: Int(result.status), userInfo: [NSLocalizedDescriptionKey: "\(manager.title) : code \(result.status). \(result.stderr.suffix(800))"]) }
            return result.stdout
        }
        var items: [Candidate] = []
        switch manager {
        case .brew:
            // GUI searches refresh metadata just like the CLI, which refreshes separately.
            // A failed refresh must remain an error, never a misleading "up to date" result.
            if refreshHomebrew { _ = try await run(["update"], timeout: 600) }
            items = try UpdateParsers.brew(await run(["outdated", "--json=v2", "--greedy"], timeout: 600))
        case .mas:
            let text = try await run(["outdated"])
            items = UpdateParsers.mas(text)
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && items.isEmpty { throw ParseError.invalid("Sortie mas non reconnue ; consulter les logs") }
        case .npm:
            items = try UpdateParsers.npm(await run(["outdated", "--global", "--json"], accepted: [0, 1]))
        case .go:
            _ = try await run(["version"])
            items = BrewfileReader.entries(brewText).filter { $0.type == "go" }.compactMap { entry in
                let name = String(entry.name.split(separator: "@").first ?? "")
                guard UpdateParsers.validName(name) else { return nil }
                return Candidate(.go, name, kind: "Brewfile", command: Command("go", ["install", "\(name)@latest"], timeout: 1800), note: "Version distante non comparée ; réinstaller @latest.", maintenance: true)
            }
        case .pipx:
            let text = try await run(["list", "--json"])
            guard let bytes = text.data(using: .utf8), let root = try JSONSerialization.jsonObject(with: bytes) as? [String: Any], let venvs = root["venvs"] as? [String: Any] else { throw ParseError.invalid("JSON pipx") }
            items = venvs.keys.sorted().filter(UpdateParsers.validName).map { Candidate(.pipx, $0, kind: "outil", command: Command("pipx", ["upgrade", $0], timeout: 1800), note: "Version distante non comparée.", maintenance: true) }
        case .uv:
            let text = try await run(["tool", "list"])
            items = text.split(separator: "\n").filter { !$0.hasPrefix(" ") && !$0.hasPrefix("-") }.compactMap { line in
                let parts = line.split(separator: " ")
                guard parts.count >= 2, parts[1].hasPrefix("v"), UpdateParsers.validName(String(parts[0])) else { return nil }
                let name = String(parts[0])
                return Candidate(.uv, name, current: String(parts[1]), kind: "outil", command: Command("uv", ["tool", "upgrade", name], timeout: 1800), note: "Version distante non comparée.", maintenance: true)
            }
        case .rustup:
            let text = try await run(["check"])
            items = text.split(separator: "\n").filter { $0.contains("Update available") }.compactMap { line in
                let name = String(line.split(separator: " ").first ?? "").trimmingCharacters(in: CharacterSet(charactersIn: ":"))
                guard UpdateParsers.validName(name), name != "rustup" else { return nil }
                return Candidate(.rustup, name, kind: "toolchain", command: Command("rustup", ["update", name, "--no-self-update"], timeout: 1800), note: String(line))
            }
        case .cargo:
            let text = try await run(["--list"])
            items = text.split(separator: "\n").compactMap { line in
                let columns = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                guard columns.count >= 4, columns.last?.lowercased() == "yes", UpdateParsers.validName(columns[0]) else { return nil }
                return Candidate(.cargo, columns[0], current: columns[1], latest: columns[2], kind: "crate", command: Command("cargo-install-update", [columns[0]], timeout: 1800))
            }
        case .vscode:
            let text = try await run(["--list-extensions", "--show-versions"])
            items = text.split(separator: "\n").compactMap { line in
                let parts = line.split(separator: "@")
                guard parts.count == 2, UpdateParsers.validName(String(parts[0])), parts[0].contains(".") else { return nil }
                return Candidate(.vscode, String(parts[0]), current: String(parts[1]), kind: "extension", command: Command("code", ["--install-extension", String(parts[0]), "--force"], timeout: 900), note: "Version distante non comparée ; installer la dernière version.", maintenance: true)
            }
        case .intellij:
            for ide in JetBrainsPlugins.installations(environment: environment) {
                items += await JetBrainsPlugins.inventory(ide, environment: environment)
            }
        case .claude:
            let text = try await run(["--version"])
            // Homebrew-owned installations must be updated only through Homebrew.
            let path = environment.resolve("claude") ?? ""
            let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            if !resolved.contains("/Caskroom/") && !resolved.contains("/Cellar/") {
                items = [Candidate(.claude, "Claude Code", current: text.trimmingCharacters(in: .whitespacesAndNewlines), kind: "natif", command: Command("claude", ["update"], timeout: 900), note: "Version distante non comparée.", maintenance: true)]
            } else { return ScanResult(items: [], detail: "Installation Homebrew : utiliser le cask claude-code.") }
        case .sparkle:
            return try await SparkleSupport.scan(environment: environment, policy: policy, output: output)
        case .macOS:
            let text = try await run(["--list"])
            items = AppleSoftwareUpdates.parse(text)
        }
        let count = items.filter { !$0.maintenance }.count
        let maintenance = items.filter(\.maintenance).count
        return ScanResult(items: items, detail: "\(count) mise(s) à jour · \(maintenance) maintenance(s)")
    }
}
