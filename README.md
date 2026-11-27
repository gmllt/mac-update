# Mac Updater

**Les mises à jour de vos logiciels et un Mac plus léger, au même endroit.**

Mac Updater est une application macOS native pour rechercher les mises à jour, choisir celles à installer et nettoyer les caches inutiles. Tout fonctionne localement sur votre Mac.

- **Mettez à jour vos logiciels** individuellement ou en une seule fois.
- **Libérez de l’espace** avec un nettoyage standard ou approfondi, confirmé avant suppression.
- **Gardez le contrôle** avec la progression, l’historique et un accès rapide depuis la barre des menus.

L’application rassemble notamment Homebrew, le Mac App Store, les applications Sparkle et vos outils de développement. Son interface suit automatiquement le thème clair ou sombre de macOS.

**Mac Apple Silicon · macOS 14 ou version ultérieure**

## Un aperçu

| Mode clair | Mode sombre |
| :---: | :---: |
| ![Accueil de Mac Updater en mode clair](docs/images/dashboard-light.png) | ![Accueil de Mac Updater en mode sombre](docs/images/dashboard-dark.png) |

## Installer

### Télécharger le DMG

**[Télécharger Mac Updater pour Apple Silicon](https://github.com/gmllt/mac-update/releases/latest/download/Mac-Updater-arm64.dmg)**

1. Ouvrez le DMG téléchargé.
2. Glissez **Mac Updater** dans **Applications**.
3. Éjectez le disque, puis ouvrez l’application.

### Avec Homebrew

Ajoutez le dépôt, autorisez son contenu, puis installez l’application :

```sh
brew tap gmllt/tap
brew trust --tap gmllt/tap
brew install --cask gmllt/tap/mac-updater
```

L’application et la commande `mac-updater` sont installées ensemble.

### Si macOS bloque l’ouverture

Après avoir téléchargé l’application depuis ce projet, retirez sa quarantaine puis ouvrez-la :

```sh
xattr -dr com.apple.quarantine "/Applications/Mac Updater.app"
open "/Applications/Mac Updater.app"
```

Cette commande concerne uniquement Mac Updater. Sur un Mac professionnel, les règles de votre organisation restent applicables.

## Au quotidien

Cliquez sur **Rechercher les mises à jour**, puis choisissez les logiciels à installer ou **Tout mettre à jour**. Pour récupérer de l’espace, ouvrez **Nettoyage** et vérifiez l’aperçu avant de confirmer.

Retrouvez les résultats dans **Historique**. Fermer la fenêtre laisse l’application accessible dans la barre des menus.

## Mettre à jour l’application

```sh
brew update
brew upgrade --cask gmllt/tap/mac-updater
```

Avec le DMG, téléchargez la dernière version et remplacez l’application dans **Applications**.

[Signaler un problème](https://github.com/gmllt/mac-update/issues) · [Contribuer au projet](docs/DEVELOPMENT.md)
