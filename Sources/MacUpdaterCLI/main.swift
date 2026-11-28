import Foundation
import Darwin
import MacUpdaterCore

final class Console: @unchecked Sendable {
    private let lock = NSLock()
    private let handle: FileHandle
    let url: URL
    init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        url = directory.appendingPathComponent("cli-\(UUID().uuidString).log")
        guard FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { throw CocoaError(.fileWriteUnknown) }
        handle = try FileHandle(forWritingTo: url)
    }
    func write(_ message: String) {
        lock.lock(); defer { lock.unlock() }
        let redacted = message.replacingOccurrences(of: #"(https?://)[^/\s@]+@"#, with: "$1[identifiants masqués]@", options: .regularExpression)
        let data = Data(redacted.utf8)
        FileHandle.standardOutput.write(data)
        do { try handle.write(contentsOf: data) } catch { FileHandle.standardError.write(Data("Erreur d’écriture du journal : \(error)\n".utf8)) }
    }
    deinit { try? handle.close() }
}

@main struct UpmantleCLI {
    static func main() async {
        do { exit(try await run()) }
        catch { FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8)); exit(1) }
    }
    @MainActor static func run() async throws -> Int32 {
        let options: CLIOptions
        do { options = try CLIOptions(arguments: Array(CommandLine.arguments.dropFirst())) }
        catch { FileHandle.standardError.write(Data("\(error.localizedDescription)\n\(CLIOptions.usage)\n".utf8)); return 64 }
        if options.help { print(CLIOptions.usage); return 0 }
        guard getuid() != 0 else { print("Exécution root interdite."); return 126 }
        guard options.yes || options.dryRun || isatty(STDIN_FILENO) != 0 else { print("Terminal interactif requis, ou fournir explicitement --yes."); return 64 }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let storage = home.appendingPathComponent("Library/Application Support/MacUpdater")
        let operationLock = OperationLock()
        guard try operationLock.acquire(directory: storage) else { print("Une opération Upmantle est déjà en cours."); return 75 }
        defer { operationLock.release() }
        let defaults = UserDefaults(suiteName: "fr.local.mac-updater")!
        let environment = ToolEnvironment(extraPath: defaults.string(forKey: "additionalPATH") ?? "")
        func lines(_ key: String) -> [String] { (defaults.string(forKey: key) ?? "").components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
        var policy = SafetyPolicy(approvedApplications: Set(lines("approvedApplications")), exclusions: lines("exclusions"))
        let console = try Console(directory: home.appendingPathComponent("Library/Logs/MacUpdater"))
        console.write("Upmantle CLI · \(Date())\nJournal : \(console.url.path)\n")
        let historyURL = storage.appendingPathComponent("history.json")
        var history: [OperationRecord] = []
        if FileManager.default.fileExists(atPath: historyURL.path) { history = try JSONDecoder().decode([OperationRecord].self, from: Data(contentsOf: historyURL)) }
        func record(_ title: String, command: String, status: Int32, start: Date) throws {
            history.insert(OperationRecord(date: start, title: title, command: command, status: status, duration: Date().timeIntervalSince(start), logFile: console.url.path, diskDelta: nil), at: 0)
            try JSONEncoder().encode(history).write(to: historyURL, options: .atomic)
        }
        let runner = CommandRunner()
        var errors = 0, blocked = 0
        if options.refresh && !options.dryRun && environment.resolve("brew") != nil {
            let command = Command("brew", ["update"], timeout: 600), start = Date()
            console.write("\nActualisation Homebrew / taps\n> \(command.display)\n")
            let result = await runner.run(command, environment: environment, output: { console.write($0) })
            try record("CLI · Homebrew / taps", command: command.display, status: result.status, start: start)
            if !result.succeeded { errors += 1; console.write("Échec : \(result.stderr)\n") }
            if result.timedOut { return 1 }
        }
        var brewText = ""
        if let file = environment.brewfile {
            do { brewText = try String(contentsOf: file, encoding: .utf8) }
            catch { errors += 1; console.write("Brewfile illisible : \(error)\n") }
        }
        var items: [Candidate] = []
        let available = Manager.allCases.filter { manager in
            if environment.managerPath(manager) != nil { return true }
            console.write("\(manager.title) : absent\n"); return false
        }
        let scanPolicy = policy, scanBrewText = brewText
        var scanTimedOut = false
        await SearchScheduler.run(available, operation: { manager in
            let start = Date()
            do {
                let result = try await UpdateScanner().scan(manager, environment: environment, brewText: scanBrewText, policy: scanPolicy) { console.write("[\(manager.title)] " + $0) }
                return SearchOutcome(manager: manager, started: start, result: result)
            } catch {
                return SearchOutcome(manager: manager, started: start, error: String(describing: error), errorCode: (error as NSError).code)
            }
        }, shouldStop: { scanTimedOut }, receive: { outcome in
            if let result = outcome.result {
                items += result.items; errors += result.failures
                console.write("\n\(outcome.manager.title) : \(result.detail)\n")
            } else {
                errors += 1
                console.write("\nÉchec recherche \(outcome.manager.title) : \(outcome.error ?? "inconnue")\n")
                if outcome.errorCode == 124 { scanTimedOut = true }
            }
            do {
                try record("CLI · recherche \(outcome.manager.title)", command: "Recherche \(outcome.manager.rawValue)", status: outcome.result.map { $0.failures == 0 ? 0 : 1 } ?? 1, start: outcome.started)
            } catch { errors += 1; console.write("Historique : \(error)\n") }
        })
        if scanTimedOut { return 1 }
        items = available.flatMap { manager in items.filter { $0.manager == manager } }
        if options.allowApplications { policy.approvedApplications.formUnion(items.filter { $0.kind == "cask" || $0.manager == .mas || $0.manager == .sparkle }.map(\.id)) }
        var plan: [Candidate] = []
        for item in items {
            if let reason = policy.reason(item) { blocked += 1; console.write("EXCLU · \(item.name) : \(reason)\n") }
            else { plan.append(item); console.write("PLAN · \(item.name)\(item.maintenance ? " [maintenance, version distante non comparée]" : "")\n  \(item.command!.display)\n") }
        }
        plan = plan.filter { $0.manager != .macOS } + plan.filter { $0.manager == .macOS }
        console.write("\n\(plan.count) opération(s), \(blocked) exclusion(s), \(errors) erreur(s) de recherche.\n")
        if options.dryRun { console.write("Prévisualisation uniquement ; aucun index actualisé et aucune installation.\n"); return errors > 0 ? 1 : blocked > 0 ? 2 : 0 }
        if options.restart && plan.contains(where: { $0.manager == .macOS }) { console.write("Apple pourra fermer les applications et redémarrer le Mac après les installations système.\n") }
        if !plan.isEmpty && !options.yes {
            console.write("Confirmer toutes ces installations ? [oui/N] ")
            guard readLine()?.lowercased() == "oui" else { console.write("Annulé.\n"); return 0 }
        }
        for (index, item) in plan.enumerated() {
            let start = Date()
            console.write("\n[\(index + 1)/\(plan.count)] \(item.name)\n")
            if let reason = await Preflight.validate(item, policy: policy, environment: environment, allowSudo: options.allowSudo) {
                blocked += 1; console.write("BLOQUÉ : \(reason)\n")
                try record("CLI · \(item.name)", command: "Précontrôle", status: 125, start: start)
                continue
            }
            var command = options.allowSudo ? AdministratorExecution.command(for: item, environment: environment)! : item.command!
            if options.allowSudo, let appleCommand = AppleSoftwareUpdates.command(for: item,
                restart: options.restart && item.id == plan.last(where: { $0.manager == .macOS })?.id,
                agreeToLicense: options.agreeToAppleLicense) { command = appleCommand }
            let executionEnvironment = options.allowSudo ? AdministratorExecution.environment(for: item, base: environment) : environment
            let result = await runner.run(command, environment: executionEnvironment, output: { console.write($0) })
            try record("CLI · \(item.name)", command: command.display, status: result.status, start: start)
            console.write("\n\(result.succeeded ? "OK" : "ÉCHEC") · code \(result.status)\n")
            if !result.succeeded { errors += 1; console.write(result.stderr + "\n") }
            if result.timedOut { console.write("Délai dépassé ; file arrêtée.\n"); return 1 }
        }
        console.write("\nTerminé · \(errors) erreur(s), \(blocked) exclusion(s) ou blocage(s).\n")
        return errors > 0 ? 1 : blocked > 0 ? 2 : 0
    }
}
