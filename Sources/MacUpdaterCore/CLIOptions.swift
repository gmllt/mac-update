import Foundation
public struct CLIOptions: Equatable {
    public var all = false
    public var yes = false
    public var dryRun = false
    public var refresh = true
    public var allowApplications = false
    public var help = false
    public var allowSudo = false
    public var restart = false
    public var agreeToAppleLicense = false
    public init(arguments: [String]) throws {
        for argument in arguments {
            switch argument {
            case "--agree-to-apple-license": agreeToAppleLicense = true
            case "--restart": restart = true
            case "--allow-sudo": allowSudo = true
            case "--all": all = true
            case "--yes", "-y": yes = true
            case "--dry-run": dryRun = true
            case "--no-refresh": refresh = false
            case "--allow-applications": allowApplications = true
            case "--help", "-h": help = true
            default: throw NSError(domain: "MacUpdaterCLI", code: 64, userInfo: [NSLocalizedDescriptionKey: "Argument inconnu : \(argument)"])
            }
        }
        if (restart || agreeToAppleLicense) && !allowSudo && !help { throw NSError(domain: "MacUpdaterCLI", code: 64, userInfo: [NSLocalizedDescriptionKey: "--restart et --agree-to-apple-license nécessitent --allow-sudo."]) }
        if !help && !all && !dryRun { throw NSError(domain: "MacUpdaterCLI", code: 64, userInfo: [NSLocalizedDescriptionKey: "Utiliser --all pour mettre à jour, ou --dry-run pour prévisualiser."]) }
    }
    public static var usage: String { L10n.text("""
    Usage : upmantle --all [--yes] [--allow-applications] [--allow-sudo] [--restart] [--agree-to-apple-license] [--no-refresh]
            upmantle --dry-run [--allow-applications] [--allow-sudo] [--restart] [--agree-to-apple-license] [--no-refresh]

      --all                 Mettre à jour tous les éléments autorisés, maintenance comprise.
      --yes, -y             Confirmer toutes les installations sans interaction.
      --dry-run             Rechercher et afficher le plan, sans installation.
      --allow-applications  Autoriser les applications Homebrew, App Store et Sparkle
                            non sensibles ; les autres précontrôles restent actifs.
      --allow-sudo          Autoriser les demandes sudo ciblées (Touch ID ou mot de passe).
      --agree-to-apple-license  Accepter les licences Apple des mises à jour système.
      --restart             Autoriser Apple à redémarrer après la dernière mise à jour système.
      --no-refresh          Ne pas actualiser les index Homebrew/taps.
      --help, -h            Afficher cette aide.

    Les mises à jour Apple sont incluses avec --allow-sudo ; mot de passe propriétaire requis.
    Aucun redémarrage automatique sans --restart. Aucun nettoyage de cache.
    Codes : 0 succès, 1 erreur, 2 éléments bloqués, 64 arguments invalides,
            75 autre opération en cours, 126 root interdit.
    """) }
}
