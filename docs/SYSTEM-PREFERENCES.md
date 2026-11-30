# Intégration aux réglages macOS

## Notifications

`UNUserNotificationCenter` affiche la demande d’autorisation native, puis l’application relit `notificationSettings()` : elle n’infère jamais l’autorisation depuis le simple succès de la demande. Si l’accès a déjà été refusé, Upmantle ouvre Réglages Système au lieu de répéter la demande. Les préférences locales de fin d’opération et de nouvelles mises à jour sont conservées pour que leur activation prenne effet une fois macOS autorisé.

Le bouton Réglages des notifications utilise l’URL du panneau Notifications avec le bundle ID stable `fr.local.mac-updater`. Il prévoit aussi les URLs du panneau général moderne, de l’ancien panneau, puis l’ouverture de Réglages Système si aucune URL ne peut être ouverte. La sélection directe d’une fiche par URL n’est pas une API AppKit contractuelle : sur une version de macOS qui ignore le paramètre `id`, l’utilisateur peut sélectionner Upmantle dans le panneau Notifications. Le statut affiché provient toujours de l’API UserNotifications, et non de l’ouverture du lien.

Le bouton Tester émet une notification à la demande explicite de l’utilisateur, uniquement après une nouvelle lecture de l’autorisation. « Transmise à macOS » ne signifie pas « affichée » : les bannières, le son et Concentration restent gérés par macOS. Les notifications automatiques et de fin d’opération relisent aussi l’autorisation sans ouvrir de dialogue ni forcer les réglages.

## Ouverture de session

`SMAppService.mainApp` inscrit ou désinscrit l’application principale, pour la session de l’utilisateur, sans root, plist LaunchAgent manuel ni helper supplémentaire. Cette option est disponible pour une application installée dans `/Applications` ou `~/Applications` et leurs sous-dossiers, afin de ne pas enregistrer un artefact de compilation ou une application sur un DMG temporaire.

L’état réel est relu après chaque tentative : `enabled`, `notRegistered`, `requiresApproval`, `notFound`. Un succès d’appel ne suffit pas à afficher Activé. Si une validation reste requise ou qu’une modification n’est pas confirmée, `SMAppService.openSystemSettingsLoginItems()` ouvre le panneau natif. Une inscription en attente peut aussi être annulée. Aucun booléen local ne remplace l’état système ; les refus ou restrictions macOS/MDM ne sont jamais contournés.

## Vérification et architecture

Les états sont rafraîchis à l’affichage des paramètres, au retour de l’application au premier plan, via Vérifier l’état et après les demandes. Le contrôleur sérialise les modifications, empêche les demandes simultanées et ignore les réponses de lecture devenues obsolètes.

- `MacUpdaterCore/SystemPreferences.swift` : états, contrôleur observable et protocole de pilote.
- `MacUpdater/MacSystemPreferences.swift` : APIs natives et ouverture des panneaux.
- `MacUpdater/SystemPreferencesViews.swift` : interface bilingue.
- `SystemPreferencesTests` : pilote simulé, sans modifier les permissions, éléments d’ouverture, notifications ou préférences réels.

Références Apple : [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice), [autorisation des notifications](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications), [lecture des réglages](https://developer.apple.com/documentation/usernotifications/unnotificationsettings).
