# Mac Updater

Centralisez les mises à jour de vos logiciels et le nettoyage de vos caches dans une application macOS native, avec accès depuis la barre des menus et une commande pour tout lancer depuis le Terminal.

**Prérequis :** Mac Apple Silicon et macOS 14 ou version ultérieure.

## Installation

### Avec Homebrew

```sh
brew tap gmllt/tap
brew install --cask gmllt/tap/mac-updater
```

Si Homebrew demande d’autoriser le cask après consultation de son contenu :

```sh
brew trust --cask gmllt/tap/mac-updater
brew install --cask gmllt/tap/mac-updater
```

L’application et la commande `mac-updater` sont installées ensemble.

### Avec le DMG

Téléchargez le fichier **Mac-Updater-arm64.dmg** depuis les [versions disponibles](https://github.com/gmllt/mac-update/releases), ouvrez-le puis glissez **Mac Updater.app** dans **Applications**. Éjectez le disque avant de lancer l’application.

## Fonctionnalités

- Tableau de bord avec l’état des gestionnaires, les mises à jour et l’espace disque disponible.
- Recherche des mises à jour et sélection des logiciels à mettre à jour.
- Actions de maintenance pour vos outils de développement.
- Nettoyage standard ou approfondi des caches, avec prévisualisation et mesure de l’espace récupéré.
- Consultation du Brewfile global.
- Progression des opérations, journaux en direct, historique et notifications.
- Accès depuis la barre des menus et interface adaptée aux modes clair et sombre.

Mac Updater rassemble Homebrew, le Mac App Store via mas, NPM, Go, pipx, uv, Rust, Cargo, les extensions VS Code et Claude Code. Les gestionnaires présents sur votre Mac sont détectés automatiquement.

## Premiers pas

1. Ouvrez **Mac Updater** et consultez le **Tableau de bord**.
2. Dans **Mises à jour**, actualisez Homebrew si nécessaire, puis lancez la recherche.
3. Sélectionnez les logiciels souhaités ou choisissez **Tout mettre à jour**, puis confirmez les opérations.
4. Consultez les journaux en direct ou retrouvez les résultats dans **Historique**.
5. Pour libérer de l’espace, ouvrez **Nettoyage**, choisissez un mode puis prévisualisez et confirmez les suppressions.

Les actions de maintenance à la demande sont présentées séparément des mises à jour détectées. Les mises à jour macOS se consultent depuis l’application et s’installent dans les Réglages Système.

Fermer la fenêtre laisse Mac Updater accessible dans la barre des menus. **Arrêter après l’opération** permet d’annuler la suite de la file tout en laissant l’installation courante se terminer.

## Utilisation dans le Terminal

Prévisualiser les opérations :

```sh
mac-updater --dry-run
```

Mettre à jour tous les éléments autorisés sans confirmation interactive :

```sh
mac-updater --all --yes
```

Inclure également les applications Homebrew et App Store pour cette exécution :

```sh
mac-updater --all --yes --allow-applications
```

Cette option conserve les exclusions et les contrôles de sécurité. Les commandes de mise à jour ne lancent pas de nettoyage des caches.

Pour afficher toutes les options :

```sh
mac-updater --help
```

## Paramètres et nettoyage

Dans **Paramètres**, choisissez l’apparence, activez les notifications, configurez les exclusions et autorisez les applications dont vous souhaitez gérer les mises à jour. Si un outil installé n’est pas détecté, ajoutez son dossier au PATH supplémentaire.

Le nettoyage standard entretient les caches de développement. Le mode approfondi libère davantage d’espace, mais peut nécessiter de nouveaux téléchargements et compilations lors des prochains usages. Vérifiez la prévisualisation avant de confirmer.

Sur un Mac professionnel, renseignez les exclusions de votre organisation avant les premières mises à jour. Les composants sensibles disposent de protections dédiées.

## Mettre à jour Mac Updater

```sh
brew update
brew upgrade --cask gmllt/tap/mac-updater
```

## Désinstallation

```sh
brew uninstall --cask gmllt/tap/mac-updater
```

Vos paramètres, votre historique et vos journaux sont conservés.

## Aide

En cas d’erreur, consultez **Historique** et le journal de l’opération. Vous pouvez signaler un problème dans les [issues du projet](https://github.com/gmllt/mac-update/issues).

Pour contribuer ou compiler le projet, consultez la [documentation technique](docs/DEVELOPMENT.md).
