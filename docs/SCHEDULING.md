# Recherches automatiques et langues

Les préférences se trouvent dans Paramètres. La vérification à l’ouverture est activée par défaut ; la récurrence et les notifications de mises à jour sont opt-in. L’app doit rester en cours d’exécution, même fenêtre fermée. Le lancement à l’ouverture de session est optionnel via le mécanisme natif SMAppService. Aucun service root, réveil matériel ou installation automatique n’est ajouté.

## Planification

- Intervalle libre, en secondes/minutes/heures/jours, y compris valeurs décimales ; minimum une seconde. Le délai repart après une recherche terminée ou une modification de configuration.
- Calendrier : plusieurs règles indépendantes, activables individuellement, quotidiennes, hebdomadaires (jours multiples), mensuelles, annuelles ou ponctuelles. Les créneaux simultanés produisent une seule recherche.
- Les heures récurrentes suivent le calendrier/fuseau local. Les dates ou heures inexistantes sont ignorées ; une heure répétée au changement d’heure ne produit qu’une occurrence. Une échéance manquée pendant la veille est rattrapée une fois au réveil ; aucune file de rattrapages n’est accumulée.
- Une recherche attend la fin des opérations en cours, des confirmations et des alertes. Si le CLI détient le verrou partagé, l’app réessaie après une minute, sans afficher d’alerte répétée.
- Les recherches conservent leur concurrence bornée à quatre sources et l’actualisation du catalogue Homebrew. Les installations restent exclusivement explicites et séquentielles.

`SearchSchedule` et `CalendarSearchRule` contiennent le calcul des échéances, testé indépendamment de macOS UI. `Scheduling.swift` gère le minuteur et l’intégration à `AppStore`. Le paramétrage JSON reste dans les préférences du même bundle, sans déplacer historique ni autorisations.

## Notifications

L’autorisation native macOS est demandée lorsque l’utilisateur active les notifications. Si elle a déjà été refusée, Upmantle ouvre les réglages des notifications et conserve le choix local de l’utilisateur. L’état réel est relu au retour dans l’application, au clic sur Vérifier l’état et avant chaque envoi. Un bouton Tester envoie une notification uniquement sur action explicite. Une liste identique, un ordre différent, une maintenance sans version comparée ou la suppression d’un candidat ne déclenchent pas une nouvelle notification. Les versions/identifiants déjà notifiés sont conservés lors d’une recherche partielle. Cliquer une notification ouvre Upmantle ; les bannières peuvent aussi apparaître lorsque l’application est au premier plan. La livraison reste soumise à l’autorisation macOS et aux réglages de concentration.

## Localisation

Le réglage Système choisit la première langue prise en charge dans les préférences macOS : français ou anglais, avec repli anglais. Le choix manuel s’applique sans redémarrage. Les écrans, états, confirmations, demandes de mot de passe, notifications et aide CLI utilisent les ressources `fr.lproj` et `en.lproj` de MacUpdaterCore. Les noms de logiciels, identifiants de sécurité, commandes, données techniques et sortie brute des outils ne sont pas traduits.

Le script de packaging embarque `Upmantle_MacUpdaterCore.bundle` et vérifie les deux catalogues. Les tests contrôlent les clés, placeholders, résolutions de langue et traductions. Les aperçus utilisent `AppStore(preview: true)` : configuration de démonstration non persistée, aucun minuteur ni recherche lancé.

Références Apple : [Calendar.nextDate](https://developer.apple.com/documentation/foundation/calendar/nextdate(after:matching:matchingpolicy:repeatedtimepolicy:direction:)), [autorisations de notification](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications).
