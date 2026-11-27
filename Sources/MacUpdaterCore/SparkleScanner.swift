import Foundation

public struct SparkleApplication: Equatable, Sendable {
    public let url: URL
    public let name: String
    public let bundleIdentifier: String
    public let build: String
    public let version: String
}
public enum SparkleSupport {
    public static func bridge(environment: ToolEnvironment) -> String? {
        let executable = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let bundled = executable.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Helpers/MacUpdaterSparkle.app/Contents/MacOS/mac-updater-sparkle")
        if FileManager.default.isExecutableFile(atPath: bundled.path) { return bundled.path }
        return environment.resolve("mac-updater-sparkle")
    }
    public static func applications(roots: [URL] = [URL(fileURLWithPath: "/Applications"), FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")], excluding names: Set<String> = [], policy: SafetyPolicy = SafetyPolicy()) -> [SparkleApplication] {
        let fm = FileManager.default
        var candidates: [URL] = []
        for root in roots {
            let entries = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey], options: .skipsHiddenFiles)) ?? []
            for entry in entries {
                guard (try? entry.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { continue }
                if entry.pathExtension == "app" { candidates.append(entry) }
                else if (try? entry.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                    candidates += ((try? fm.contentsOfDirectory(at: entry, includingPropertiesForKeys: [.isSymbolicLinkKey], options: .skipsHiddenFiles)) ?? []).filter { $0.pathExtension == "app" }
                }
            }
        }
        var seen = Set<String>()
        return candidates.compactMap { url in
            guard seen.insert(url.standardizedFileURL.path).inserted, !names.contains(url.lastPathComponent),
                  url.resolvingSymlinksInPath().path == url.standardizedFileURL.path,
                  fm.fileExists(atPath: url.appendingPathComponent("Contents/Frameworks/Sparkle.framework").path),
                  !fm.fileExists(atPath: url.appendingPathComponent("Contents/_MASReceipt/receipt").path),
                  let data = try? Data(contentsOf: url.appendingPathComponent("Contents/Info.plist")),
                  let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                  let identifier = info["CFBundleIdentifier"] as? String, !identifier.hasPrefix("fr.local.mac-updater"),
                  let feed = info["SUFeedURL"] as? String, let feedURL = URL(string: feed), feedURL.scheme == "https", feedURL.host != nil, feedURL.user == nil, feedURL.password == nil,
                  let key = info["SUPublicEDKey"] as? String, Data(base64Encoded: key.trimmingCharacters(in: .whitespacesAndNewlines))?.count == 32,
                  let build = info["CFBundleVersion"] as? String, !build.isEmpty else { return nil }
            let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? url.deletingPathExtension().lastPathComponent
            guard !policy.protected(name), !policy.protected(identifier), !policy.protected(url.path) else { return nil }
            return SparkleApplication(url: url, name: name, bundleIdentifier: identifier, build: build, version: info["CFBundleShortVersionString"] as? String ?? build)
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    public static func caskApplicationNames(json: String) throws -> Set<String> {
        guard let data = json.data(using: .utf8), let root = try JSONSerialization.jsonObject(with: data) as? [String: Any], let casks = root["casks"] as? [[String: Any]] else { throw ParseError.invalid("Inventaire des applications Homebrew") }
        var names = Set<String>()
        for cask in casks {
            for artifact in cask["artifacts"] as? [[String: Any]] ?? [] {
                for value in artifact["app"] as? [Any] ?? [] {
                    if let source = value as? String { names.insert(URL(fileURLWithPath: source).lastPathComponent) }
                    if let options = value as? [String: Any], let target = options["target"] as? String { names.insert(URL(fileURLWithPath: target).lastPathComponent) }
                }
                if artifact["app"] != nil, let target = artifact["target"] as? String { names.insert(URL(fileURLWithPath: target).lastPathComponent) }
            }
        }
        return names
    }
    public static func candidate(application: SparkleApplication, bridge: String, probeJSON: String) throws -> Candidate {
        guard let data = probeJSON.data(using: .utf8), let result = try JSONSerialization.jsonObject(with: data) as? [String: String], let build = result["version"], !build.isEmpty else { throw ParseError.invalid("Résultat Sparkle") }
        return Candidate(.sparkle, application.name, current: application.version, latest: result["displayVersion"] ?? build, kind: "application", command: Command(bridge, ["--install", application.url.path], timeout: 1800), note: "\(application.url.path) · Confirmation et vérification par Sparkle", applicationPath: application.url.path)
    }
    public static func scan(environment: ToolEnvironment, policy: SafetyPolicy, output: @escaping @Sendable (String) -> Void) async throws -> ScanResult {
        guard let bridge = bridge(environment: environment) else { throw ParseError.invalid("Moteur Sparkle absent du bundle") }
        let runner = CommandRunner()
        var excluded = Set<String>()
        if environment.resolve("brew") != nil {
            let inventory = await runner.run(Command("brew", ["info", "--json=v2", "--installed", "--cask"]), environment: environment)
            guard inventory.succeeded else { throw ParseError.invalid("Impossible de vérifier les applications gérées par Homebrew ; recherche Sparkle arrêtée") }
            excluded = try caskApplicationNames(json: inventory.stdout)
        }
        let apps = applications(excluding: excluded, policy: policy)
        var items: [Candidate] = [], errors = 0
        for application in apps {
            output("\nSparkle · \(application.name)\n")
            let result = await runner.run(Command(bridge, ["--probe", application.url.path], timeout: 45), environment: environment)
            if result.status == 10 { continue }
            if result.succeeded {
                do { items.append(try candidate(application: application, bridge: bridge, probeJSON: result.stdout)) }
                catch { errors += 1; output("Erreur Sparkle : \(error)\n") }
            } else { errors += 1; output("Recherche Sparkle impossible · \(application.name) : \(result.stderr)\n") }
        }
        return ScanResult(items: items, detail: "\(apps.count) application(s) · \(items.count) mise(s) à jour · \(errors) erreur(s)", failures: errors)
    }
}
