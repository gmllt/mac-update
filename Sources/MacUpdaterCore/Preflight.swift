import Foundation
public enum Preflight {
    public static func validate(_ item: Candidate, policy: SafetyPolicy, environment: ToolEnvironment, allowSudo: Bool = false) async -> String? {
        if let reason = policy.reason(item) { return reason }
        if item.manager == .intellij { return await JetBrainsPlugins.validate(item, environment: environment) }
        if item.manager == .macOS {
            guard allowSudo else { return "Activez les demandes de droits administrateur pour installer les mises à jour Apple." }
            guard AppleSoftwareUpdates.supports(item) else { return "Commande Apple non vérifiable." }
            let inventory = await CommandRunner().run(Command("softwareupdate", ["--list", "--no-scan"]), environment: environment)
            guard inventory.succeeded, AppleSoftwareUpdates.parse(inventory.stdout).contains(where: { $0.id == item.id }) else { return "Cette mise à jour Apple n’est plus disponible ; relancez la recherche." }
            return nil
        }
        if item.manager == .mas && !allowSudo { return "Activez les autorisations administrateur pour les mises à jour App Store." }
        if item.manager == .sparkle {
            guard let path = item.applicationPath, let bridge = SparkleSupport.bridge(environment: environment), item.command?.executable == bridge, item.command?.arguments == ["--install", path],
                  let app = SparkleSupport.applications(roots: [URL(fileURLWithPath: path).deletingLastPathComponent()], policy: policy).first(where: { $0.url.path == path }), app.name == item.name else { return "Application Sparkle déplacée ou non vérifiable ; relancer la recherche." }
            if !allowSudo && (!FileManager.default.isWritableFile(atPath: path) || !FileManager.default.isWritableFile(atPath: URL(fileURLWithPath: path).deletingLastPathComponent().path)) { return "Cette application nécessite une autorisation administrateur." }
            return nil
        }
        guard item.manager == .brew else { return nil }
        let runner = CommandRunner()
        if item.kind == "formula" {
            // deps is recursive by default. --recursive is a uses option, not a deps option.
            let command = Command("brew", ["deps", "--formula", "--full-name", "--include-build", item.name])
            let deps = await runner.run(command, environment: environment)
            guard deps.succeeded else {
                let detail = String(deps.stderr.trimmingCharacters(in: .whitespacesAndNewlines).suffix(800))
                return "Impossible de vérifier les dépendances Homebrew (code \(deps.status)). \(command.display) : \(detail)"
            }
            if let protected = deps.stdout.split(separator: "\n").first(where: { policy.protectedHomebrewFormula(String($0)) }) { return "Dépendance sensible : \(protected). Mise à jour réservée à l’administrateur." }
        }
        if item.kind == "cask" {
            let result = await runner.run(Command("brew", ["info", "--json=v2", "--cask", item.name]), environment: environment)
            guard result.succeeded, let data = result.stdout.data(using: .utf8), let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let cask = (json["casks"] as? [[String: Any]])?.first, let artifacts = cask["artifacts"] as? [[String: Any]] else { return "Métadonnées du cask non vérifiables." }
            var permitted: Set<String> = ["app", "font", "binary", "manpage", "completion", "zap"]
            if allowSudo { permitted.formUnion(["pkg", "uninstall"]) }
            if artifacts.isEmpty || artifacts.contains(where: { !Set($0.keys).isSubset(of: permitted) }) { return "Cask avec installateur ou scripts : utiliser le canal de l’entreprise." }
            for artifact in artifacts {
                if let apps = artifact["app"] as? [String] {
                    for app in apps {
                        let path = "/Applications/" + URL(fileURLWithPath: app).lastPathComponent
                        if !allowSudo, let attrs = try? FileManager.default.attributesOfItem(atPath: path), (attrs[.ownerAccountID] as? NSNumber)?.intValue == 0 { return "Application détenue par root : gestion réservée à l’administrateur." }
                    }
                }
            }
        }
        return nil
    }
}

public struct CacheFile: Sendable {
    public let url: URL
    public let size: Int64
}
public enum BrewDownloadCache {
    public static func files(home: URL, deep: Bool, now: Date = Date()) throws -> [CacheFile] {
        let root = home.appendingPathComponent("Library/Caches/Homebrew/downloads").standardizedFileURL
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        guard root.resolvingSymlinksInPath().path == root.path else { throw ParseError.invalid("Cache Homebrew redirigé : nettoyage refusé") }
        return try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .contentModificationDateKey, .fileSizeKey]).compactMap { url in
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .contentModificationDateKey, .fileSizeKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true, let date = values.contentModificationDate, now.timeIntervalSince(date) >= (deep ? 0 : 7 * 86400) else { return nil }
            return CacheFile(url: url, size: Int64(values.fileSize ?? 0))
        }
    }
    public static func remove(_ file: CacheFile, home: URL) throws {
        let root = home.appendingPathComponent("Library/Caches/Homebrew/downloads").standardizedFileURL
        guard root.resolvingSymlinksInPath() == root, file.url.deletingLastPathComponent().standardizedFileURL == root else { throw ParseError.invalid("Chemin de cache refusé") }
        let values = try file.url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw ParseError.invalid("Entrée de cache refusée") }
        try FileManager.default.removeItem(at: file.url)
    }
}
