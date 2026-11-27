# Développement

Application Swift/SwiftUI native et CLI, avec un moteur partagé dans `Sources/MacUpdaterCore`. Le projet est un package Swift ouvrable dans Xcode via `Package.swift`.

## Compiler et tester

Prérequis : Command Line Tools Apple avec Swift 6 ou Xcode récent.

```sh
./scripts/test.sh
python3 -m unittest discover -s Tests/Packaging -v
./scripts/build-app.sh
open "dist/Mac Updater.app"
```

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
