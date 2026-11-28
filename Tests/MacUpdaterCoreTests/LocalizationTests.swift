import Testing
@testable import MacUpdaterCore

struct LocalizationTests {
    @Test func languageFollowsSupportedSystemPreferencesAndAllowsOverrides() {
        #expect(L10n.language(preference: "system", preferredLanguages: ["fr-FR", "en-US"]) == "fr")
        #expect(L10n.language(preference: "system", preferredLanguages: ["en_GB", "fr"]) == "en")
        #expect(L10n.language(preference: "system", preferredLanguages: ["de-DE", "fr-CA"]) == "fr")
        #expect(L10n.language(preference: "system", preferredLanguages: ["de-DE"]) == "en")
        #expect(L10n.language(preference: "en", preferredLanguages: ["fr-FR"]) == "en")
        #expect(L10n.language(preference: "fr", preferredLanguages: ["en-US"]) == "fr")
    }
    @Test func localizedResourcesCoverTheInterfaceAndKeepArgumentsLiteral() {
        #expect(L10n.text("Paramètres", language: "en") == "Settings")
        #expect(L10n.text("Paramètres", language: "fr") == "Paramètres")
        #expect(L10n.text("Recherches automatiques", language: "en") == "Automatic checks")
        #expect(L10n.text("%@ sur %@ opérations terminées", "50%@", "100%", language: "en") == "50%@ of 100% operations completed")
        #expect(L10n.text("Unknown tool output", language: "en") == "Unknown tool output")
        #expect(L10n.display("Recherche terminée · 3 mise(s) à jour · 1 erreur(s)", language: "en") == "Check complete · 3 update(s) · 1 error(s)")
        #expect(L10n.display("Nettoyage terminé · 2 erreur(s)", language: "en") == "Cleanup complete · 2 error(s)")
        #expect(L10n.display("brew upgrade --greedy --cask example", language: "en") == "brew upgrade --greedy --cask example")
    }
}
