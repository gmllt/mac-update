import Foundation
public enum Preflight {
    public static func validate(_ item: Candidate, policy: SafetyPolicy, environment: ToolEnvironment) async -> String? {
        if let reason = policy.reason(item) { return reason }
        guard item.manager == .brew else { return nil }
        let runner = CommandRunner()
        if item.kind == "formula" {
            let deps = await runner.run(Command("brew", ["deps", "--recursive", "--include-build", item.name]), environment: environment)
            guard deps.succeeded else { return "Impossible de vérifier les dépendances Homebrew." }
            if let protected = deps.stdout.split(separator: "\n").first(where: { policy.protected(String($0)) }) { return "Dépendance sensible : \(protected). Mise à jour réservée à l’administrateur." }
        }
        if item.kind == "cask" {
            let result = await runner.run(Command("brew", ["info", "--json=v2", "--cask", item.name]), environment: environment)
            guard result.succeeded, let data = result.stdout.data(using: .utf8), let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let cask = (json["casks"] as? [[String: Any]])?.first, let artifacts = cask["artifacts"] as? [[String: Any]] else { return "Métadonnées du cask non vérifiables." }
            let permitted: Set<String> = ["app", "font", "binary", "manpage", "completion", "zap"]
            if artifacts.isEmpty || artifacts.contains(where: { !Set($0.keys).isSubset(of: permitted) }) { return "Cask avec installateur ou scripts : utiliser le canal de l’entreprise." }
            for artifact in artifacts {
                if let apps = artifact["app"] as? [String] {
                    for app in apps {
                        let path = "/Applications/" + URL(fileURLWithPath: app).lastPathComponent
                        if let attrs = try? FileManager.default.attributesOfItem(atPath: path), (attrs[.ownerAccountID] as? NSNumber)?.intValue == 0 { return "Application détenue par root : gestion réservée à l’administrateur." }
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
