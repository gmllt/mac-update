# Développement

Application Swift/SwiftUI native et CLI, avec un moteur partagé dans `Sources/MacUpdaterCore`. Le projet est un package Swift ouvrable dans Xcode via `Package.swift`.

## Compiler et tester

Prérequis : Command Line Tools Apple avec Swift 6 ou Xcode récent.

```sh
./scripts/test.sh
python3 -m unittest discover -s Tests/Packaging -v
./scripts/build-app.sh
open "dist/Upmantle.app"
```

Le packaging prépare aussi le framework natif Sparkle, épinglé par version et SHA-256, et compile son helper Swift. Ce téléchargement intervient à la compilation, pas lors du lancement chez l’utilisateur.

Les livrables sont créés dans `dist/`, exclu du dépôt. Pour installer la CLI depuis le bundle local :

```sh
./scripts/install-cli.sh
```

## Organisation

- `Sources/MacUpdaterCore` : modèles, environnement, parseurs, commandes, scanner et protections.
- `Sources/MacUpdater` : application SwiftUI, état, vues et barre des menus.
- `Sources/MacUpdaterCLI` : interface en ligne de commande.
- `Tests` : tests Swift et tests Python du packaging Homebrew.
- `scripts` : compilation, packaging et génération du cask.
- `packaging/homebrew` : modèle du cask.

## Documentation complémentaire

- [Commandes et références officielles](COMMANDS.md)
- [Compilation, distribution et Homebrew](RELEASING.md)
- [Validation locale](VALIDATION.md)
- [Autorisations administrateur](ADMINISTRATOR.md)

- [Intégration Sparkle](SPARKLE.md)
- [Composants tiers](THIRD_PARTY.md)

## Identité et compatibilité

Voir [l’identité Upmantle](DESIGN.md) pour les assets, le suivi des thèmes et les identifiants conservés. Le produit CLI SwiftPM s’appelle `upmantle-cli` ; le packaging l’installe comme `upmantle` et maintient l’alias `mac-updater`. Les chemins des modules internes et des données existantes ne sont pas renommés.

### Recherches concurrentes

`SearchScheduler` lance au maximum quatre sources indépendantes et transmet les résultats sur le MainActor. L’application et le CLI partagent cet ordonnanceur. L’ordre final des candidats reste celui des gestionnaires, indépendamment de l’ordre de fin des recherches. Les journaux identifient chaque fragment par sa source ; l’historique et les compteurs sont modifiés séquentiellement.

L’arrêt n’interrompt pas les processus déjà lancés : il empêche le démarrage des recherches en attente. Un délai dépassé conserve cette politique d’arrêt. L’actualisation Homebrew précède toujours son propre `outdated` (dans le CLI, l’actualisation séparée précède la phase concurrente). Les installations et nettoyages restent séquentiels.

Le calcul des échéances, les langues et les contraintes de fonctionnement sont décrits dans [SCHEDULING.md](SCHEDULING.md). Pour exercer le coordinateur graphique sans recherches réelles après un build Debug : `.build/out/Products/Debug/Upmantle --test-background-services`. Pour des aperçus en langue explicite sans modifier les préférences : `UPMANTLE_PREVIEW_LANGUAGE=fr ./scripts/render-ui.sh /tmp/upmantle-fr` (ou `en`).
