# Instructions pour une IA de design ou de développement

Lis UX-UI.md et tokens.json, puis examine les maquettes clair/sombre et les assets. Le nom est Upmantle. L’interface existe en SwiftUI natif : adapte les composants du dépôt, sans introduire de moteur web ni remplacer les fonctionnalités par une maquette.

L’accueil doit rester centré sur trois tâches : vérifier les mises à jour, préparer un nettoyage et consulter le Brewfile. Les sources et informations techniques sont accessibles par dévoilement progressif. Préserve les six destinations de la barre latérale et les actions présentes sur leurs écrans.

Points d’entrée :
- Sources/MacUpdater/DesignSystem.swift : tokens, cartes, boutons, statuts et icônes fonctionnelles.
- Sources/MacUpdater/Views.swift : écrans et confirmations.
- Sources/MacUpdater/BrandArtwork.swift : identité vectorielle et symbole Template.
- Sources/MacUpdater/MacUpdaterApp.swift : fenêtre et barre des menus.
- Sources/MacUpdater/DesignPreviewRenderer.swift : jeux de démonstration sans exécution des opérations.

Ne modifie pas la logique métier dans MacUpdaterCore pour obtenir un rendu. Ne supprime aucune confirmation, option, restriction ou commande. Ne présente jamais les exemples des maquettes comme des mesures réelles. Les maquettes montrent plusieurs états, elles ne constituent pas un flux à exécuter automatiquement.

Pour contrôler le résultat : scripts/render-ui.sh /tmp/upmantle-design. Pour inclure les contrôles Liquid Glass dans les captures, lancer le binaire Debug avec --render-ui-previews /tmp/upmantle-design --capture-windows. Cette dernière option affiche brièvement les fenêtres de démonstration. Compiler et tester avant livraison.

Les PNG sont des références visuelles ; les SF Symbols sont choisis par nom dans le code et ne sont pas distribués comme ressources propriétaires. Les assets Upmantle du kit sont générés à partir de BrandArtwork.swift ; conserver le symbole du menu transparent et monochrome.
