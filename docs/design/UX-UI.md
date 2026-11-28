# Upmantle — direction UX et UI

## Intention

Un utilitaire macOS accueillant, précis et calme. Upmantle garde son nom et son dépôt GitHub. La charte Upmantle et les références fournies guident l’identité ; l’accueil privilégie les tâches plutôt qu’une grille de compteurs. L’inspiration AmazingUI concerne la hiérarchie et l’aération, sans reprendre ses assets ou transformer l’app en tableau de bord web.

Référence consultée : https://dribbble.com/shots/27422828-Mya-AI-Agent-Summarize-Slack-by-AmazingUI

## Parcours

- **Accueil** : Bonjour, état de la dernière recherche, une action principale pour vérifier les mises à jour. Les résultats et l’installation globale apparaissent lorsqu’ils sont pertinents. Deux cartes ouvrent le nettoyage et le Brewfile. Les sources sont repliées par défaut, chaque source ouvre ensuite ses détails.
- **Mises à jour** : recherche, filtres et sélection native ; distinguer versions comparées et opérations de maintenance. Les commandes sont dans Détails. Les cas sans recherche, vide, erreur et exécution ont leurs propres libellés.
- **Nettoyage** : espace disponible, résultat précédent, choix standard/approfondi et prévisualisation. Liste des caches et explications dépliables. Confirmation obligatoire avant toute suppression.
- **Brewfile** : liste lisible des déclarations, ouverture dans l’éditeur ; chemin et texte brut dépliables. Aucune synchronisation ou installation fictive : le fichier est lu sans exécuter Ruby.
- **Historique** : liste chronologique, résultat et date ; commande et code de sortie à la demande. Accès aux journaux.
- **Paramètres** : formulaire macOS, langue et apparence système par défaut, notifications, puis recherches automatiques (ouverture, intervalle ou créneaux multiples), autorisations et protection. PATH et environnement dépliables. Aucune installation planifiée.
- **Barre des menus** : raccourcis et état, symbole monochrome Template Image sans fond.

## Système visuel

Police système SF, titres 28 pt gras, titres de carte 17–25 pt, corps 13 pt, informations secondaires 11–12 pt. Alignement à gauche. Espacement 8/12/16/20/24/28 pt. Marges de page 28 pt. Cartes de rayon 12 pt, surfaces mates, bordure fine ; pas d’ombre décorative. Icônes SF Symbols dans de petites tuiles bleu très pâle.

Accent bleu système (#007AFF de référence), bleu ciel #55B8F5 réservé aux variantes d’identité. Surfaces Cloud #F5F5F7 en clair ; fond graphite #1B1D20 et cartes #2A2D30 en sombre. Textes, séparateurs et contrôles sémantiques macOS. Couleurs de statut système avec libellés et symboles : attente gris, activité bleu, succès vert, avertissement orange, erreur rouge.

Une seule action principale par écran. Les raccourcis secondaires naviguent ou préparent une action ; ils ne lancent pas une suppression. Liquid Glass est réservé au popover de menu et à la navigation système sur les versions compatibles, avec repli natif. Les actions de contenu utilisent les boutons macOS standards. Pas de transparence sur les logs. Respect de Réduire les animations, Réduire la transparence et Augmenter le contraste.

Le thème Système reste le réglage par défaut et suit macOS sans redémarrage ; les choix manuels restent disponibles. Les icônes d’application ont une déclinaison bleue et graphite ; le symbole de menu reste transparent et monochrome. Le dégradé discret appartient à l’icône, pas aux surfaces de contenu.

## Fidélité fonctionnelle

Ne jamais inventer un espace récupérable, une dernière synchronisation, un nombre de mises à jour ou un état « à jour ». Une version distante inconnue correspond à une maintenance, pas à une mise à jour détectée. Un scan partiellement échoué ne devient pas un succès global. Ne jamais modifier les préférences ou exécuter une opération pour produire une maquette.

Conserver tous les gestionnaires, CLI, historique, notifications, authentification et confirmations. Préserver les exclusions sécurité/VPN/MDM et les données personnelles. Ne pas renommer les identifiants internes de persistance lors d’une retouche visuelle.

## Vérification

Ouvrir les six écrans en clair et sombre, à 1120×800 et au minimum 940×680. Tester les libellés longs, listes défilantes, source dépliée, état vide, erreur, exécution avec journal et confirmation Apple. Vérifier le changement d’apparence sur la même fenêtre. Les maquettes de ce kit utilisent des données de démonstration ; les fichiers accueil-reel et les captures du README proviennent de l’application réelle. Les fenêtres de démonstration peuvent apparaître inactives : les captures réelles montrent les couleurs des contrôles au premier plan.
