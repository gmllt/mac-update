# Identité Upmantle

L’identité suit la charte Upmantle fournie : utilitaire macOS natif, mat, minimaliste et rassurant. Le dépôt reste `gmllt/upmantle`.

## Interface

- SwiftUI, police système et SF Symbols pour les fonctions.
- Accueil orienté tâches : vérification des mises à jour, accès au nettoyage et au Brewfile. Les sources sont dépliables ; l’espace récupéré reste consultable dans Nettoyage.
- Une action principale par écran. Les options et informations techniques sont dépliables ; le journal conserve les sorties détaillées.
- Couleurs sémantiques macOS ; le bleu système correspond à l’accent de marque. Surfaces neutres, sans dégradé décoratif ni ombre.
- Apparence Système par défaut, réactive sans redémarrage. Les choix manuels existants restent disponibles dans Paramètres.
- Liquid Glass limité aux contrôles et à la navigation sur macOS 26+, avec repli natif et prise en compte de la réduction de transparence. Le contraste et la réduction des animations restent pris en compte.
- Une recherche non lancée, en cours, terminée et partiellement en échec sont distinguées. Un résultat vide après erreur n’annonce pas que le Mac est à jour.

Les styles sont centralisés dans `Sources/MacUpdater/DesignSystem.swift`. Les changements graphiques préservent la sélection, les confirmations, l’authentification et les contrôles de sécurité.

## Icônes et assets

Les planches du PDF sont des concepts, pas des fichiers de production. `Sources/MacUpdater/BrandArtwork.swift` réalise leur symbole en tracés AppKit, sans reprendre un SF Symbol pour la marque : boucle de renouvellement et flèche montante. Les versions d’application sont bleue (`#007AFF`) et graphite (`#18202B`), avec un dégradé discret réservé à l’icône, sans texte ni effet glossy.

```sh
./scripts/build-icons.sh
```

Le générateur produit :

- `packaging/Assets.xcassets/AppIcon.appiconset` : catalogue macOS avec variantes claire et sombre, de 16 à 1024 pixels.
- `scripts/AppIcon.icns` : icône embarquée par le packaging compatible macOS 14+.
- `packaging/artwork/AppIcon.png` et `AppIcon-Dark.png` : masters 1024 pixels.
- `packaging/artwork/MenuBar-Template.png` et variantes noire/blanche : glyphes transparents Retina.

La barre des menus utilise un NSImage vectoriel de 18 points avec `isTemplate = true`. macOS adapte sa teinte au fond et à la sélection. Le Dock suit l’apparence effective de macOS pendant l’exécution, grâce à l’icône native claire/sombre ; l’ICNS reste la représentation par défaut hors exécution. Le catalogue est fourni pour Xcode ; le packaging local utilise l’ICNS sans nécessiter actool. Icon Composer et actool n’étant pas disponibles dans les Command Line Tools locaux, aucun fichier `.icon` n’est présenté comme validé ou livré.

## Compatibilité du renommage

Le nom affiché est Upmantle, le bundle est `Upmantle.app`, la commande principale est `upmantle`. L’alias CLI `mac-updater` reste disponible. Le cask `gmllt/tap/upmantle` remplace `mac-updater`, avec la migration déclarée dans `cask_renames.json`.

Le bundle ID `fr.local.mac-updater`, le domaine des préférences, les dossiers historiques `Library/Application Support/MacUpdater` et `Library/Logs/MacUpdater`, ainsi que le verrou partagé GUI/CLI sont conservés. Cela évite une perte de réglages ou d’historique et garde la protection contre des exécutions concurrentes avec l’ancienne application. Les modules Swift internes conservent leurs noms.

## Vérification visuelle

```sh
./scripts/render-ui.sh /tmp/upmantle-ui
```

Le binaire Debug produit les six pages, le panneau de barre des menus et la confirmation Apple dans les deux thèmes avec des données de démonstration. Les captures de changement d’apparence réutilisent une même fenêtre. Il ne lance aucune recherche, installation ou suppression. Le générateur est exclu de Release.

Pour les couches natives de verre, utiliser le binaire Debug avec `--render-ui-previews /tmp/upmantle-ui --capture-windows` : cette option affiche brièvement les fenêtres et capture uniquement celles-ci avec `screencapture`. Le thème global de macOS n’est pas modifié.

L’accueil privilégie désormais les tâches : vérification des mises à jour, nettoyage et Brewfile. Les sources sont dépliables. La direction actuelle et les consignes de transmission figurent dans [design/UX-UI.md](design/UX-UI.md). Les variantes Cloud et graphite sont centralisées dans `AppDesign` ; le texte et les contrôles utilisent les couleurs sémantiques macOS.
