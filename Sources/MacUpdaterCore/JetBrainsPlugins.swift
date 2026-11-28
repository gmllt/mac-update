import Foundation
import AppKit

public enum JetBrainsPlugins {
    public struct IDE: Sendable {
        public let url: URL
        public let launcher: String
        public let directory: String
        public let version: String
    }
    public static func installations(environment: ToolEnvironment, roots: [URL]? = nil) -> [IDE] {
        let home = environment.values["HOME"] ?? ""
        let roots = roots ?? [URL(fileURLWithPath: "/Applications"), URL(fileURLWithPath: home + "/Applications")]
        var bundles: [URL] = []
        for root in roots {
            let children = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isSymbolicLinkKey], options: .skipsHiddenFiles)) ?? []
            for child in children {
                if child.pathExtension == "app" { bundles.append(child) }
                else { bundles += ((try? FileManager.default.contentsOfDirectory(at: child, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []).filter { $0.pathExtension == "app" } }
            }
        }
        return bundles.compactMap { url in
            guard (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true,
                  let data = try? Data(contentsOf: url.appendingPathComponent("Contents/Resources/product-info.json")),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let code = json["productCode"] as? String, ["IU", "IC"].contains(code),
                  let directory = json["dataDirectoryName"] as? String, directory.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil else { return nil }
            let launcher = url.appendingPathComponent("Contents/MacOS/idea").path
            guard FileManager.default.isExecutableFile(atPath: launcher) else { return nil }
            return IDE(url: url, launcher: launcher, directory: directory, version: json["version"] as? String ?? "")
        }.sorted { $0.url.path < $1.url.path }
    }
    public static func descriptor(_ data: Data) -> (id: String, version: String)? {
        guard data.count < 1_048_576 else { return nil }
        let delegate = PluginXML()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        guard parser.parse(), let id = delegate.fields["id"], id.range(of: #"^[A-Za-z0-9][A-Za-z0-9._-]*$"#, options: .regularExpression) != nil else { return nil }
        return (id, delegate.fields["version"] ?? "")
    }
    public static func inventory(_ ide: IDE, environment: ToolEnvironment) async -> [Candidate] {
        let home = environment.values["HOME"] ?? ""
        let plugins = URL(fileURLWithPath: home + "/Library/Application Support/JetBrains/" + ide.directory + "/plugins")
        let children = (try? FileManager.default.contentsOfDirectory(at: plugins, includingPropertiesForKeys: [.isSymbolicLinkKey], options: .skipsHiddenFiles)) ?? []
        var found: [String: Candidate] = [:]
        for child in children {
            guard (try? child.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { continue }
            let jars = child.pathExtension == "jar" ? [child] : ((try? FileManager.default.contentsOfDirectory(at: child.appendingPathComponent("lib"), includingPropertiesForKeys: [.isSymbolicLinkKey])) ?? []).filter { $0.pathExtension == "jar" }
            for jar in jars {
                guard (try? jar.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { continue }
                let result = await CommandRunner().run(Command("/usr/bin/unzip", ["-p", jar.path, "META-INF/plugin.xml"], timeout: 20), environment: environment)
                guard result.succeeded, let plugin = descriptor(Data(result.stdout.utf8)) else { continue }
                found[plugin.id] = Candidate(.intellij, plugin.id, current: plugin.version, kind: "plugin", command: Command(ide.launcher, ["update", plugin.id], timeout: 1800), note: "IntelliJ \(ide.version) · Recherche et préparation par JetBrains. Fermez l’IDE avant de lancer ; les mises à jour s’appliquent au prochain lancement. Version distante non comparée.", maintenance: true, applicationPath: ide.url.path)
                break
            }
        }
        return found.values.sorted { $0.name < $1.name }
    }
    @MainActor public static func running(_ path: String) -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleURL?.standardizedFileURL.path == URL(fileURLWithPath: path).standardizedFileURL.path }
    }
    public static func validate(_ item: Candidate, environment: ToolEnvironment) async -> String? {
        guard let ide = installations(environment: environment).first(where: { $0.url.path == item.applicationPath }),
              item.command?.executable == ide.launcher, item.command?.arguments == ["update", item.name],
              await inventory(ide, environment: environment).contains(where: { $0.id == item.id }) else { return "Plugin ou installation IntelliJ modifié ; relancez la recherche." }
        if await running(ide.url.path) { return "Fermez IntelliJ IDEA avant de mettre à jour ses plugins, puis réessayez." }
        return nil
    }
}
private final class PluginXML: NSObject, XMLParserDelegate {
    var fields: [String: String] = [:]
    private var stack: [String] = []
    private var text = ""
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String]) { stack.append(elementName); text = "" }
    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if stack.count == 2, stack.first == "idea-plugin", ["id", "version"].contains(elementName) { fields[elementName] = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        _ = stack.popLast(); text = ""
    }
}
