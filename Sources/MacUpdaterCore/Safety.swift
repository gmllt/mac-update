import Foundation

public struct SafetyPolicy: Sendable {
    public var approvedApplications: Set<String>
    public var exclusions: [String]
    public init(approvedApplications: Set<String> = [], exclusions: [String] = []) { self.approvedApplications = approvedApplications; self.exclusions = exclusions }
    public static let protectedTerms = ["vpn", "cisco", "ivanti", "defender", "crowdstrike", "sentinel", "santa", "jamf", "intune", "mdm", "munki", "company-portal", "company portal", "safenet", "zscaler", "netskope", "globalprotect", "forti", "security", "sophos", "carbonblack", "falcon", "supportcompanion", "orange", "opensc", "pkcs11", "p11-kit", "ca-certificates", "certifi", "openssl", "gnutls", "kerberos", "krb5"]
    public func protected(_ name: String) -> Bool {
        let lower = name.lowercased()
        return (Self.protectedTerms + exclusions.map { $0.lowercased() }).contains { !$0.isEmpty && lower.contains($0) }
    }
    /// Common core libraries are not managed security agents. Keep this exception
    /// specific to official Homebrew formulae; custom taps and user exclusions win.
    public func protectedHomebrewFormula(_ name: String) -> Bool {
        let lower = name.lowercased()
        if exclusions.contains(where: { !$0.isEmpty && lower.contains($0.lowercased()) }) { return true }
        let parts = lower.split(separator: "/").map(String.init)
        let isCore = parts.count == 1 || (parts.count == 3 && parts[0] == "homebrew" && parts[1] == "core")
        if isCore, let token = parts.last {
            if token == "ca-certificates" || token == "certifi" || token.range(of: #"^openssl(?:@[0-9]+(?:\.[0-9]+)*)?$"#, options: .regularExpression) != nil { return false }
        }
        return protected(name)
    }
    public func reason(_ item: Candidate) -> String? {
        if item.manager != .macOS && (item.manager == .brew && item.kind == "formula" ? protectedHomebrewFormula(item.name) : protected(item.name)) { return "Composant sensible ou exclusion : gestion réservée à l’administrateur." }
        if item.manager == .macOS {
            if exclusions.contains(where: { !$0.isEmpty && item.name.localizedCaseInsensitiveContains($0) }) { return "Mise à jour exclue dans Paramètres." }
            if !AppleSoftwareUpdates.supports(item) { return "Commande de mise à jour Apple non vérifiable." }
        }
        if item.command == nil { return item.note.isEmpty ? "Action indisponible." : item.note }
        if (item.kind == "cask" || item.manager == .mas || item.manager == .sparkle) && !approvedApplications.contains(item.id) {
            return "Application à autoriser dans Paramètres après vérification de sa gestion par l’entreprise. Identifiant : \(item.id)"
        }
        return nil
    }
}
public enum CleanupPlanner {
    public static func plan(deep: Bool, environment: ToolEnvironment) -> [Candidate] {
        var result: [Candidate] = []
        func add(_ manager: Manager, _ tool: String, _ name: String, _ args: [String]) {
            if environment.resolve(tool) != nil { result.append(Candidate(manager, name, kind: "cache", command: Command(tool, args, timeout: 900), note: "Cache de développement uniquement", maintenance: true)) }
        }
        // Never brew cleanup: it also removes old installed kegs and may run cask hooks.
        add(.npm, "npm", "Cache NPM", deep ? ["cache", "clean", "--force"] : ["cache", "verify"])
        add(.go, "go", "Caches Go", deep ? ["clean", "-cache", "-testcache", "-modcache", "-fuzzcache"] : ["clean", "-cache", "-testcache"])
        add(.pipx, "pip3", "Cache pip", ["cache", "purge"])
        add(.uv, "uv", "Cache uv", deep ? ["cache", "clean"] : ["cache", "prune"])
        return result
    }
}
