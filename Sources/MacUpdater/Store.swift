import SwiftUI
import AppKit
import UserNotifications
import MacUpdaterCore

@MainActor final class AppStore: ObservableObject {
    private let persistsPreferences: Bool
    let systemPreferences: SystemPreferencesController
    @Published var managers: [ManagerState] = []
    @Published var items: [Candidate] = []
    @Published var selected = Set<String>()
    @Published var busy = false
    @Published var stopRequested = false
    @Published var completed = 0
    @Published var total = 0
    @Published var current = "Prêt"
    @Published var log = ""
    @Published var history: [OperationRecord] = []
    @Published var diskFree: Int64? = Disk.available()
    @Published var recovered: Int64?
    @Published var error: String?
    @Published var lastScanFailures = 0
    @Published var lastScan: Date?
    @Published var statuses: [String: String] = [:]
    @Published var brewText = ""
    @Published var brewURL: URL?
    @Published var cacheFiles: [CacheFile] = []
    @Published var cleanupDeep = false
    @Published var pending: [Candidate] = []
    @Published var agreeToAppleLicense = false
    @Published var restartAfterUpdates = false
    @Published var confirmUpdates = false
    @Published var confirmCleanup = false
    @AppStorage("allowSudo") var allowSudo = false
    @AppStorage("additionalPATH") var additionalPATH = ""
    @AppStorage("approvedApplications") var approvedText = ""
    @AppStorage("exclusions") var exclusionsText = ""
    @AppStorage("notifications") var notifications = false
    @AppStorage("appearance") var appearance = "system"
    @Published var languagePreference = UserDefaults.standard.string(forKey: "languagePreference") ?? "system" {
        didSet { if persistsPreferences { UserDefaults.standard.set(languagePreference, forKey: "languagePreference") } }
    }
    @Published var schedule: SearchSchedule = {
        guard let data = UserDefaults.standard.data(forKey: "searchSchedule"),
              let value = try? JSONDecoder().decode(SearchSchedule.self, from: data) else { return SearchSchedule() }
        return value
    }() {
        didSet {
            if persistsPreferences, let data = try? JSONEncoder().encode(schedule) { UserDefaults.standard.set(data, forKey: "searchSchedule") }
            if backgroundServicesStarted { rescheduleSearch() }
        }
    }
    @Published var nextAutomaticSearch: Date?
    #if DEBUG
    var automaticSearchOverride: (() async -> Bool)?
    #endif
    var searchTimer: Timer?
    var backgroundServicesStarted = false
    var pendingUpdateNotification: String?
    var automaticSearchDue = false
    var automaticSearchRunning = false
    var automaticSearchRetryAfter: Date?
    var scheduleTimeZone = TimeZone.autoupdatingCurrent.identifier
    var lastScheduleTick = Date()
    @AppStorage("lastNotifiedUpdates") var lastNotifiedUpdates = ""
    private var sessionLogURL: URL?
    private var sessionHandle: FileHandle?
    private let runner = CommandRunner()
    private let operationLock = OperationLock()
    var environment: ToolEnvironment { ToolEnvironment(extraPath: additionalPATH) }
    var policy: SafetyPolicy { SafetyPolicy(approvedApplications: Set(lines(approvedText)), exclusions: lines(exclusionsText)) }
    var updatable: [Candidate] { items.filter { !$0.maintenance && policy.reason($0) == nil } }
    var updatesCount: Int { items.filter { !$0.maintenance }.count }
    var progress: Double { total == 0 ? 0 : Double(completed) / Double(total) }
    var storage: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/MacUpdater") }
    var logs: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/MacUpdater") }
    init(preview: Bool = false) {
        persistsPreferences = !preview
        systemPreferences = SystemPreferencesController(client: MacSystemPreferences(preview: preview))
        if preview { schedule = SearchSchedule(); languagePreference = "system"; detect(); return }
        do {
            try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            if FileManager.default.fileExists(atPath: storage.appendingPathComponent("history.json").path) {
                history = try JSONDecoder().decode([OperationRecord].self, from: Data(contentsOf: storage.appendingPathComponent("history.json")))
            }
        } catch { self.error = "Lecture de l’historique : \(error.localizedDescription)" }
        detect()
    }
    func lines(_ text: String) -> [String] { text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
    func detect() {
        managers = Manager.allCases.map { manager in
            let path = environment.managerPath(manager)
            return ManagerState(manager, path: path, detail: path == nil ? "Non installé / hors PATH" : "Détecté · recherche à effectuer")
        }
        brewURL = environment.brewfile
        if let url = brewURL {
            do { brewText = try String(contentsOf: url, encoding: .utf8) } catch { brewText = ""; self.error = "Brewfile : \(error.localizedDescription)" }
        } else { brewText = "" }
        diskFree = Disk.available()
    }
    func begin(_ title: String, total: Int, silentIfLocked: Bool = false) -> Bool {
        guard !busy else { return false }
        do {
            guard try operationLock.acquire(directory: storage) else { if !silentIfLocked { self.error = "Une opération Upmantle est déjà en cours (interface ou CLI)." }; return false }
            try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let url = logs.appendingPathComponent("\(ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-"))-\(UUID().uuidString.prefix(6)).log")
            guard FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { throw CocoaError(.fileWriteUnknown) }
            sessionHandle = try FileHandle(forWritingTo: url); sessionLogURL = url
        } catch { operationLock.release(); self.error = "Création du journal impossible : \(error.localizedDescription)"; return false }
        busy = true; stopRequested = false; completed = 0; self.total = total; current = title; log = ""; statuses = [:]
        append("\(title) — \(Date())\n")
        return true
    }
    func append(_ text: String) {
        let text = text.replacingOccurrences(of: #"(https?://)[^/\s@]+@"#, with: "$1[identifiants masqués]@", options: .regularExpression)
        log += text
        if log.count > 150_000 { log = String(log.suffix(120_000)) }
        do { try sessionHandle?.write(contentsOf: Data(text.utf8)) } catch { self.error = "Écriture du journal : \(error.localizedDescription)" }
    }
    func stream(_ command: Command, executionEnvironment: ToolEnvironment? = nil) async -> CommandResult {
        append("\n> \(command.display)\n")
        let (events, continuation) = AsyncStream<String>.makeStream()
        let consumer = Task { for await text in events { self.append(text) } }
        let result = await runner.run(command, environment: executionEnvironment ?? environment) { text in continuation.yield(text) }
        continuation.finish()
        await consumer.value
        if result.timedOut { stopRequested = true }
        if result.timedOut { append("\nDélai dépassé. Le processus principal a été arrêté.\n") }
        if result.status != 0 { append("\nCode de sortie : \(result.status)\n\(result.stderr)\n") }
        return result
    }
    func record(title: String, command: String, status: Int32, start: Date, delta: Int64? = nil) {
        let historyURL = storage.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: historyURL), let records = try? JSONDecoder().decode([OperationRecord].self, from: data) { history = records }
        history.insert(OperationRecord(date: start, title: title, command: command, status: status, duration: Date().timeIntervalSince(start), logFile: sessionLogURL?.path ?? "", diskDelta: delta), at: 0)
        do { try JSONEncoder().encode(history).write(to: storage.appendingPathComponent("history.json"), options: .atomic) } catch { self.error = "Sauvegarde de l’historique : \(error.localizedDescription)" }
    }
    func finish(_ title: String, notifyCompletion: Bool = true) {
        operationLock.release()
        current = title; busy = false; diskFree = Disk.available()
        append("\n\(title)\n")
        try? sessionHandle?.close(); sessionHandle = nil
        if notifications && notifyCompletion {
            let content = UNMutableNotificationContent(); content.title = "Upmantle"; content.body = L10n.display(title)
            Task {
                guard self.notifications, await systemPreferences.canDeliverNotifications() else { return }
                try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            }
        }
    }
    private func scanManager(_ manager: Manager) async throws -> ScanResult {
        if let index = managers.firstIndex(where: { $0.manager == manager }) { managers[index].detail = "Recherche en cours…" }
        let (events, continuation) = AsyncStream<String>.makeStream()
        let consumer = Task { for await text in events { self.append(text) } }
        do {
            let result = try await UpdateScanner().scan(manager, environment: environment, brewText: brewText, policy: policy, refreshHomebrew: manager == .brew) { text in continuation.yield("[\(manager.title)] " + text) }
            continuation.finish(); await consumer.value
            return result
        } catch {
            continuation.finish(); await consumer.value
            if (error as NSError).code == 124 { stopRequested = true }
            throw error
        }
    }
    @discardableResult func scan(automatic: Bool = false) async -> Bool {
        guard !busy else { return false }
        detect()
        let available = managers.filter { $0.path != nil }
        guard begin("Recherche des mises à jour", total: available.count, silentIfLocked: automatic) else { return false }
        items = []; selected = []; lastScanFailures = 0; lastScan = nil
        var failures = 0
        current = "Recherche · jusqu’à 4 sources en parallèle"
        await SearchScheduler.run(available.map(\.manager), operation: { manager in
            let start = Date()
            do {
                let result = try await self.scanManager(manager)
                return SearchOutcome(manager: manager, started: start, result: result)
            } catch {
                return SearchOutcome(manager: manager, started: start, error: String(describing: error), errorCode: (error as NSError).code)
            }
        }, shouldStop: { self.stopRequested }, receive: { outcome in
            let title = "Recherche · \(outcome.manager.title)"
            if let result = outcome.result {
                self.items += result.items
                failures += result.failures
                if let index = self.managers.firstIndex(where: { $0.manager == outcome.manager }) { self.managers[index].detail = result.detail }
                self.record(title: title, command: "Recherche \(outcome.manager.rawValue)", status: result.failures == 0 ? 0 : 1, start: outcome.started)
            } else {
                failures += 1
                self.append("\n[\(outcome.manager.title)] Erreur : \(outcome.error ?? "inconnue")\n")
                if let index = self.managers.firstIndex(where: { $0.manager == outcome.manager }) { self.managers[index].detail = "Échec de recherche · voir journal" }
                self.record(title: title, command: "Recherche \(outcome.manager.rawValue)", status: 1, start: outcome.started)
            }
            self.completed += 1
        })
        // Completion order varies; presentation and installation order must not.
        items = available.flatMap { state in items.filter { $0.manager == state.manager } }
        lastScanFailures = failures
        if !stopRequested { lastScan = Date() }
        selected = Set(updatable.map(\.id))
        finish(stopRequested ? "Recherche interrompue" : "Recherche terminée · \(updatesCount) mise(s) à jour · \(failures) erreur(s)", notifyCompletion: !automatic)
        if !stopRequested { notifyAboutAvailableUpdates() }
        if !automatic, backgroundServicesStarted { rescheduleSearch() }
        return true
    }
    func prepareUpdates(all: Bool = false) {
        pending = all ? updatable : items.filter { selected.contains($0.id) && policy.reason($0) == nil }
        pending = pending.filter { $0.manager != .macOS } + pending.filter { $0.manager == .macOS }
        restartAfterUpdates = false
        agreeToAppleLicense = false
        if !pending.isEmpty { confirmUpdates = true }
    }
    func executePending() async {
        let queue = pending
        guard begin("Mises à jour", total: queue.count) else { return }
        var failures = 0
        for item in queue {
            if stopRequested { break }
            let start = Date(); current = item.name; statuses[item.id] = "Vérification"
            if let reason = await Preflight.validate(item, policy: policy, environment: environment, allowSudo: allowSudo) {
                failures += 1; statuses[item.id] = "Bloqué"; append("\n\(item.name) : \(reason)\n")
                record(title: item.name, command: "Précontrôle", status: 125, start: start)
            } else if let command = item.command {
                statuses[item.id] = "En cours"
                let executionEnvironment = allowSudo ? AdministratorExecution.environment(for: item, base: environment) : environment
                var actualCommand = allowSudo ? AdministratorExecution.command(for: item, environment: environment) ?? command : command
                if allowSudo, let appleCommand = AppleSoftwareUpdates.command(for: item,
                    restart: restartAfterUpdates && item.id == queue.last(where: { $0.manager == .macOS })?.id,
                    agreeToLicense: agreeToAppleLicense) { actualCommand = appleCommand }
                let result = await stream(actualCommand, executionEnvironment: executionEnvironment)
                statuses[item.id] = result.succeeded ? "Terminé" : "Échec"
                if result.succeeded { selected.remove(item.id) } else { failures += 1 }
                record(title: item.name, command: actualCommand.display, status: result.status, start: start)
            }
            completed += 1
        }
        lastScan = nil // Inventory is stale until the next search.
        finish(stopRequested ? "File arrêtée après l’opération courante" : "Mises à jour terminées · \(failures) échec(s) ou blocage(s). Relancer la recherche.")
    }
    func refreshMetadata() async {
        guard begin("Actualisation Homebrew et taps", total: 1) else { return }
        let start = Date(), command = Command("brew", ["update"], timeout: 600)
        let result = await stream(command); completed = 1
        record(title: "Homebrew · métadonnées et taps", command: command.display, status: result.status, start: start)
        lastScan = nil
        finish(result.succeeded ? "Métadonnées actualisées ; relancer la recherche" : "Échec de l’actualisation Homebrew")
    }
    func previewCleanup() {
        do { cacheFiles = try BrewDownloadCache.files(home: FileManager.default.homeDirectoryForCurrentUser, deep: cleanupDeep); confirmCleanup = true }
        catch { self.error = "Inspection des caches : \(error)" }
    }
    var cleanupPlan: [Candidate] { CleanupPlanner.plan(deep: cleanupDeep, environment: environment) }
    func clean() async {
        let plan = cleanupPlan, files = cacheFiles
        guard begin("Nettoyage \(cleanupDeep ? "approfondi" : "standard")", total: plan.count + 1) else { return }
        let before = Disk.available(); var failures = 0
        let start = Date(); var fileFailures = 0
        current = "Téléchargements Homebrew"
        for file in files {
            if stopRequested { break }
            do { try BrewDownloadCache.remove(file, home: FileManager.default.homeDirectoryForCurrentUser); append("Cache supprimé : \(file.url.lastPathComponent)\n") }
            catch { fileFailures += 1; append("Cache ignoré : \(error)\n") }
            await Task.yield()
        }
        failures += fileFailures; completed += 1
        record(title: current, command: "Suppression limitée aux fichiers prévisualisés de ~/Library/Caches/Homebrew/downloads", status: fileFailures == 0 ? 0 : 1, start: start)
        for item in plan {
            if stopRequested { break }
            guard let command = item.command else { continue }
            current = item.name
            let start = Date(), result = await stream(command)
            if !result.succeeded { failures += 1 }
            record(title: item.name, command: command.display, status: result.status, start: start)
            completed += 1
        }
        let after = Disk.available()
        recovered = before.flatMap { a in after.map { $0 - a } }
        record(title: "Bilan nettoyage", command: "Mesure du volume (variation observée)", status: failures == 0 ? 0 : 1, start: start, delta: recovered)
        finish(stopRequested ? "Nettoyage interrompu" : "Nettoyage terminé · \(failures) erreur(s)")
    }
    func enableNotifications(_ enabled: Bool) {
        notifications = enabled
        if enabled { Task { await systemPreferences.ensureNotificationPermission() } }
    }
}
