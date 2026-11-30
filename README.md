# Upmantle

**Votre Mac, simplement à jour.**

Upmantle est une application macOS native pour rechercher les mises à jour, choisir celles à installer et nettoyer les caches inutiles. Tout fonctionne localement sur votre Mac.

- **Mettez à jour vos logiciels** individuellement ou en une seule fois.
- **Libérez de l’espace** avec un nettoyage standard ou approfondi, confirmé avant suppression.
- **Gardez le contrôle** avec la progression, l’historique et un accès rapide depuis la barre des menus.

L’application rassemble notamment Homebrew, le Mac App Store, les applications Sparkle, les extensions VS Code et IntelliJ, les mises à jour macOS et vos outils de développement. Son interface suit automatiquement le thème clair ou sombre de macOS.

**Mac Apple Silicon · macOS 14 ou version ultérieure**

## Un aperçu

| Mode clair | Mode sombre |
| :---: | :---: |
| ![Accueil d’Upmantle en mode clair](docs/images/dashboard-light.png) | ![Accueil d’Upmantle en mode sombre](docs/images/dashboard-dark.png) |

## Installer

### Télécharger le DMG

**[Télécharger Upmantle pour Apple Silicon](https://github.com/gmllt/upmantle/releases/latest/download/Upmantle-arm64.dmg)**

1. Ouvrez le DMG téléchargé.
2. Glissez **Upmantle** dans **Applications**.
3. Éjectez le disque, puis ouvrez l’application.

### Avec Homebrew

Ajoutez le dépôt, autorisez son contenu, puis installez l’application :

```sh
brew tap gmllt/tap
brew trust --tap gmllt/tap
brew install --cask gmllt/tap/upmantle
```

L’application et la commande `upmantle` sont installées ensemble. Le cask se nomme désormais `upmantle` ; Homebrew dispose d’une migration depuis `mac-updater`.

### Si macOS bloque l’ouverture

Après avoir téléchargé l’application depuis ce projet, retirez sa quarantaine puis ouvrez-la :

```sh
xattr -dr com.apple.quarantine "/Applications/Upmantle.app"
open "/Applications/Upmantle.app"
```

Cette commande concerne uniquement Upmantle. Sur un Mac professionnel, les règles de votre organisation restent applicables.

## Au quotidien

Cliquez sur **Rechercher les mises à jour**, puis choisissez les logiciels à installer ou **Tout mettre à jour**. Pour récupérer de l’espace, ouvrez **Nettoyage** et vérifiez l’aperçu avant de confirmer.

Pour les mises à jour Apple, autorisez l’authentification dans **Paramètres** ; le redémarrage automatique reste un choix explicite. Fermez IntelliJ avant de lancer la mise à jour de ses plugins : les changements s’appliqueront au prochain lancement.

Dans **Paramètres → Recherches automatiques**, activez les vérifications à l’ouverture, choisissez un intervalle ou ajoutez plusieurs créneaux au calendrier. Dans **Notifications macOS**, autorisez Upmantle et activez les alertes souhaitées ; un bouton permet d’ouvrir les réglages système et de tester une notification. Upmantle doit rester ouverte ; aucune installation ne démarre automatiquement.

Dans **Paramètres → Ouverture de session**, activez le lancement automatique. Upmantle vérifie l’état renvoyé par macOS et ouvre ses réglages si une validation est nécessaire.

L’interface suit la langue de macOS, en français ou en anglais. Vous pouvez aussi choisir la langue dans **Paramètres → Application**.

Retrouvez les résultats dans **Historique**. Fermer la fenêtre laisse l’application accessible dans la barre des menus.

Si vous aviez installé le cask `mac-updater`, Homebrew connaît son nouveau nom. Pour déclencher explicitement la migration :

```sh
brew update
brew migrate --cask gmllt/tap/mac-updater
```

## Mettre à jour l’application

```sh
brew update
brew upgrade --cask gmllt/tap/upmantle
```

Avec le DMG, téléchargez la dernière version et remplacez l’application dans **Applications**.

[Signaler un problème](https://github.com/gmllt/upmantle/issues) · [Contribuer au projet](docs/DEVELOPMENT.md)
