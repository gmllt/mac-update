# Interface native

L’interface conserve SwiftUI et les actions existantes. `DesignSystem.swift` centralise la palette, les espacements, les cartes, les badges d’état et le panneau d’exécution. Le bleu reprend l’identité du logo ; les surfaces, séparateurs et textes utilisent les couleurs sémantiques macOS.

L’apparence « Système (automatique) », sélectionnée par défaut, suit les changements du système sans redémarrage. Les choix explicites clair et sombre restent disponibles. Les états associent couleur, symbole et texte ; les journaux restent sélectionnables avec une police système à chasse fixe.

Les boutons principaux utilisent Liquid Glass à partir de macOS 26 lorsque le SDK de compilation le permet. Les versions antérieures utilisent les boutons natifs standards. Les préférences d’accessibilité de réduction des animations et de transparence sont respectées.

## Vérification visuelle

```sh
./scripts/render-ui.sh /tmp/mac-updater-ui
```

Ce script compile une version Debug puis produit les six pages en clair et en sombre avec des données de démonstration en mémoire, sans lancer de recherche, de mise à jour ni de nettoyage. Deux captures supplémentaires réutilisent la même fenêtre lors du changement d’apparence. Le système macOS conserve son thème actuel. Le rendu hors écran peut afficher les contrôles natifs dans leur apparence de fenêtre inactive.

Le générateur de captures est exclu de la version Release.

## Présentation Liquid Glass

L’accueil privilégie les actions usuelles et l’espace libre. Les sources de mises à jour, commandes, codes de sortie et options d’environnement restent disponibles dans des sections dépliables. Les cartes d’accueil ouvrent directement les pages concernées. La barre des menus utilise un panneau SwiftUI compact avec les actions de recherche et de mise à jour.

Les surfaces flottantes et le panneau de barre des menus adoptent `glassEffect` sur macOS 26 et versions ultérieures ; les boutons utilisent les styles `glass` et `glassProminent`. Les pages de contenu restent sur des surfaces sémantiques. Sur macOS 14 et 15, les matériaux et boutons natifs prennent le relais. La réduction de transparence remplace les effets par des surfaces opaques. Une compilation avec Swift 6.2 et le SDK macOS 26 ou ultérieur est nécessaire pour intégrer les effets récents ; les workflows sélectionnent Xcode 26.3 tout en conservant la cible macOS 14.

Référence API : [Applying Liquid Glass to custom views — Apple](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views). Références visuelles fournies : [Mya — AmazingUI](https://dribbble.com/shots/27422828-Mya-AI-Agent-Summarize-Slack-by-AmazingUI) et [Figma menu bar — Alyssa X](https://dribbble.com/shots/17636750-Figma-Mac-menu-bar-app).

Les captures hors écran ne restituent pas toutes les couches du verre. Pour une capture par le compositeur macOS, lancer le binaire Debug avec `--render-ui-previews /tmp/mac-updater-ui --capture-windows`. Cette option affiche brièvement les fenêtres de démonstration et utilise `screencapture` pour capturer uniquement ces fenêtres. Elle peut nécessiter une autorisation de capture d’écran. Aucune opération sur les logiciels n’est déclenchée.
