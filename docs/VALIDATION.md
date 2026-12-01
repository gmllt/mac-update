# Validation locale — 27 novembre 2026

## Environnement examiné

- Mac ARM64, Swift Apple 6.4.2, SDK macOS 27.2, Command Line Tools disponibles sans Xcode complet.
- Script source analysé : `~/.local/bin/update-mac`, résolu via `command -v update-mac`. Le script n’a pas été exécuté : il combine mises à jour globales et suppressions.
- Gestionnaires détectés dans le PATH : Homebrew, mas, NPM, Go et Claude Code ; pip3 présent pour son cache. Les autres gestionnaires demandés sont pris en charge mais absents de cet environnement détecté.
- Brewfile global trouvé : `~/.homebrew/Brewfile`.
- Présence d’applications professionnelles VPN, sécurité et gestion observée. Les protections conservatrices ne dépendent pas du résultat de `profiles status`.

## Contrôles réalisés

- Compilation debug et release ARM64 réussie à l’emplacement final `~/Projects/mac-updater`.
- `./scripts/test.sh` : **18 tests réussis, 3 suites**, y compris séparations stdout/stderr, retour non nul, commande absente, timeout, parseurs JSON, noms invalides, sélection de versions NPM, lecture littérale du Brewfile, priorité du fichier global, PATH GUI, persistance des enregistrements, caches par âge, protection des liens symboliques et des chemins hors racine.
- Adaptateurs Go, pipx, uv, Rust, Cargo, VS Code, Claude et macOS testés avec exécutables simulés en répertoire temporaire ; aucune mise à jour réelle pendant les tests.
- Précontrôle Homebrew vérifié avec dépendance sensible, installateur pkg et cask app simple simulés.
- Recherche Homebrew réelle (`outdated --json=v2 --greedy`) : JSON valide, aucune formula ni aucun cask obsolète lors du contrôle. Les index Homebrew peuvent évoluer après cette mesure.
- Commandes vérifiées dans les documentations officielles indiquées dans COMMANDS.md et dans l’aide Homebrew / softwareupdate locale.
- Bundle `dist/Mac Updater.app` créé, exécutable Mach-O arm64, uniquement lié aux frameworks et bibliothèques système.
- Plist valide. Signature ad hoc contrôlée avec `codesign --verify --deep --strict`.
- Archive ZIP vérifiée avec `unzip -t`, sans erreur.
- Ouverture via `open` réussie ; processus MacUpdater constaté actif après le lancement, et répertoire privé Application Support créé.

## Limites de validation

Le contrôle graphique automatisé a expiré sans renvoyer d’état de l’interface. Le rendu visuel, la navigation, le menu et les dialogues ne sont donc pas attestés par une inspection à l’écran. L’application reste ouverte pour vérification manuelle.

Aucun logiciel réel n’a été mis à jour et aucun cache utilisateur réel n’a été supprimé. Le fonctionnement des installations dépend des permissions, du réseau, de l’authentification et de la version de chaque gestionnaire. Les notifications n’ont pas été activées pendant la validation.

Les recherches distantes Go/pipx/uv/VS Code/Claude natif ne sont pas implémentées comme comparaison de versions : ces sources exposent des actions individuelles de maintenance clairement distinguées des mises à jour détectées. La progression interne est indéterminée ; la progression globale compte les opérations terminées.

Les Command Line Tools émettent des avertissements sur des chemins de bibliothèques Developer absents ; ils ne bloquent ni la compilation ni les tests. Le script de test charge explicitement le plugin Swift Testing fourni avec ces CLT. Un package Xcode récent peut aussi être utilisé.

Le bundle n’est pas notarisé. La politique de l’entreprise reste applicable avant toute distribution ou installation dans un emplacement administré.

## Ajout de la ligne de commande

Exécutable natif `mac-updater` compilé en release et ajouté au bundle signé. Lien personnel installé dans `~/.local/bin/mac-updater`, sans remplacement de `update-mac`. Aide du binaire release exécutée avec succès. Vérification des codes de sortie pour aide (0), argument inconnu (64) et mise à jour sans confirmation en entrée non interactive (64).

Tests supplémentaires : validation des options de consentement global, refus des options inconnues, verrou partagé et conservation des protections lors de l’autorisation globale des applications. Aucun lancement réel de `--all --yes` : les mises à jour du Mac restent à déclencher par l’utilisateur. Relancer l’interface graphique déjà ouverte pour utiliser sa nouvelle version avec verrou partagé.

## Packaging DMG

Image `dist/Mac-Updater-arm64.dmg` créée avec `hdiutil` : vérification d’intégrité réussie, montage temporaire en lecture seule, présence de l’application, de la CLI, du lien Applications et des instructions confirmée. Signature du bundle monté vérifiée, disque éjecté après contrôle. Empreintes SHA-256 du ZIP et du DMG vérifiées. YAML et commandes shell des workflows adaptés validés localement ; leur exécution GitHub reste à vérifier après push. Aucun logiciel installé lors de ce contrôle.

## Tap personnel et signature gratuite

Tap local préparé dans `~/Workspace/homebrew-tap`, remote `gmllt/homebrew-tap`, cask `Casks/mac-updater.rb` avec CLI intégrée. ZIP de `v1.0.0` téléchargé depuis le brouillon GitHub, SHA-256 contrôlé : `d0cc6671b4d7f7ab9347952d7e876772bc573e871eea8fc6ca86c464ddf6a67a`. Métadonnées du cask évaluées avec le DSL Homebrew local : URL versionnée, application, binaire et dépendances ARM64/macOS 14 conformes. Aucun cask installé pendant ce contrôle.

18 tests Swift et 3 tests Python de packaging réussis. Générateur testé contre les entrées invalides, les rétrogradations et les changements de checksum d’une même version. Compilation locale de vérification avec `APP_VERSION=1.0.1 SIGN_IDENTITY=-`, signatures de la CLI et du bundle valides, intégrité du DMG et SHA-256 des deux conteneurs vérifiés. Workflows YAML et scripts shell validés localement ; le nouveau workflow de publication/synchronisation n’a pas été exécuté sur GitHub.

Les deux dépôts GitHub sont publics. Lors du contrôle, `v1.0.0` était encore en brouillon et aucun secret Actions n’était configuré sur le projet. La configuration de `HOMEBREW_TAP_TOKEN`, le push des deux dépôts et la publication restent nécessaires pour une installation publique. Aucun tag, secret, asset ni publication distant n’a été créé ou modifié pendant cette préparation.

Homebrew 7.0.17 : `--no-quarantine` absent de l’aide install ; retrait confirmé dans les sources officielles. La documentation l’explique et distingue la confiance du cask (`brew trust`) de Gatekeeper. Aucun attribut de quarantaine ou réglage Gatekeeper/MDM n’a été modifié. Aucun fichier de licence n’a été ajouté sans choix de l’auteur.

## Autorisations sudo à la demande

Ajout d’un mode administrateur explicite pour les casks Homebrew et mises à jour App Store sélectionnés, avec terminal privé natif, authentification PAM/Touch ID et repli par champ de mot de passe sécurisé. L’application reste utilisateur ; aucune configuration PAM, sudoers, MDM ou autre règle système n’a été modifiée.

23 tests Swift et 3 tests de packaging réussis. Les tests supplémentaires couvrent le périmètre d’élévation, les exclusions sensibles, les installateurs autorisables, le maintien du code de sortie, le refus de fausses demandes, l’absence de secret de test dans les sorties et l’annulation avant action. Le terminal et les mots de passe ont été simulés sans sudo réel. La compilation Release et le packaging sont contrôlés localement ; le dialogue réel Touch ID/mot de passe n’a pas été exercé sur une installation privilégiée. Voir ADMINISTRATOR.md pour les conditions et le périmètre.

## Applications Sparkle et documentation xattr

Intégration native Sparkle 2.10.1 dans un helper Swift/AppKit embarqué, archive officielle épinglée par SHA-256, licence incluse dans le bundle. Les signatures des composants Sparkle sont conservées et les bundles propres à Mac Updater sont signés de l’intérieur vers l’extérieur.

27 tests Swift et 3 tests Python réussis. Les nouveaux tests couvrent découverte, exclusions, doublons Homebrew, App Store, flux HTTPS, clé Ed25519, identité par chemin, revalidation avant exécution et séparation des autorisations Sparkle du mécanisme sudo.

Vérifications natives : auto-test des sélecteurs de délégué, recherche sur Rectangle installé (aucune mise à jour compatible), puis recherche sur une copie temporaire de Rectangle avec version abaissée (version détectée 2.0.5, build 112). La copie a été supprimée après le contrôle ; Rectangle installé n’a pas été modifié. Aucune installation Sparkle réelle ni fermeture d’application utilisateur n’a été effectuée.

Release ARM64, signatures, ZIP, DMG et empreintes vérifiés. README complété avec les commandes xattr ciblant uniquement Mac Updater ; leurs options ont été vérifiées dans l’aide locale et leur syntaxe contrôlée. Aucune commande de suppression de quarantaine n’a été exécutée sur le Mac.

## Modernisation de l’interface

Styles SwiftUI centralisés, surfaces sémantiques, accent bleu adaptatif, badges avec symboles et libellés, panneau de progression et journaux harmonisés. Captures natives générées pour les six pages dans les deux thèmes avec données de démonstration. Changement clair/sombre vérifié dans la même fenêtre sans reconstruction ni redémarrage ; aucun thème système global modifié. Voir DESIGN.md pour reproduire les captures.

27 tests Swift et 3 tests Python réussis ; compilation Debug et Release, signature du bundle et intégrité du DMG contrôlées. La modernisation conserve les actions et la logique métier existantes.

## Présentation Liquid Glass et simplification

Accueil réorganisé autour des mises à jour et de l’espace libre, détails techniques dépliables, panneau de barre des menus natif. Contrôles adaptatifs avec APIs Liquid Glass disponibles à partir de macOS 26, repli natif et respect de la réduction de transparence. Compilation locale avec SDK macOS 27.2, cible macOS 14 maintenue. Les chemins de repli ont été relus ; aucun système macOS 14/15 n’est disponible localement pour un contrôle visuel sur ces versions.

27 tests Swift et 3 tests Python réussis. Captures des six pages et du panneau de barre des menus en clair/sombre avec données fictives ; captures supplémentaires par le compositeur macOS pour vérifier les couches de verre. Le changement d’apparence est aussi exercé dans une même fenêtre. YAML des workflows validé ; sélection Xcode 26.3 ajoutée pour inclure les APIs récentes dans les futures publications. Aucun workflow distant déclenché.

## Automatisation Apple et plugins IntelliJ

La limitation de consultation des mises à jour Apple est supprimée. Ajout d’installations ciblées par `softwareupdate`, avec mot de passe propriétaire transmis sur un pipe privé à l’outil Apple, revalidation avant installation, ordonnancement des mises à jour système à la fin de la file et consentements distincts au redémarrage et aux licences. Aucun lancement root de l’application, aucun `--all` ni `--force` dans les commandes Apple.

IntelliJ IU/IC : inventaire local des plugins supplémentaires, métadonnées XML lues sans lancement de l’IDE, commande native `update <id>` après confirmation et vérification que l’IDE est fermé. L’implémentation et l’identifiant de commande ont été vérifiés dans la source officielle JetBrains et le bundle local. Contrôle réel en lecture seule : IntelliJ 2026.3.0.1 détecté, 24 plugins supplémentaires inventoriés, sans exécution du lanceur IntelliJ ni préparation d’une mise à jour réelle. Les extensions VS Code conservent leur parcours existant. Xcode App Store apparaît dans la section Apple ; ses mises à jour passent par mas.

33 tests Swift et 3 tests Python réussis. Les nouveaux tests couvrent les libellés Apple, commandes exactes, options de consentement, absence d’exécution sans autorisation, revalidation d’une mise à jour disparue, transmission privée d’une donnée secrète simulée et inventaire de plugins sur une installation IntelliJ factice. Confirmation Apple contrôlée en clair et sombre avec des données fictives. Compilation Release, signatures, ZIP, DMG et SHA-256 validés.

Aucune installation réelle macOS, Xcode ou IntelliJ, aucun mot de passe utilisateur demandé et aucun redémarrage déclenché pendant ces contrôles. L’authentification propriétaire et l’installation Apple de bout en bout restent à valider lors d’une installation explicitement choisie par l’utilisateur ; les tests ne prétendent pas vérifier ce parcours réel.

## Identité graphique et références fournies

Interface réorganisée avec tableau de bord compact, quatre indicateurs issus des données existantes, liste des sources, filtres des mises à jour et sections de paramètres illustrées. Icône originale en tracés AppKit, génération ICNS multirésolution, symbole 18 points de barre des menus configuré comme template natif et variantes PNG noire/blanche transparentes. Une même source vectorielle alimente ces usages.

33 tests Swift et 3 tests Python réussis. Compilation Debug et Release contrôlée. Rendus clair/sombre vérifiés, y compris la page Mises à jour avec journal ouvert ; correction du débordement vertical observé pendant ce contrôle. Dimensions PNG vérifiées (1024 pixels pour l’application, 36 pixels pour les symboles de 18 points à 2×), ICNS généré avec iconutil et identique à celui embarqué. Signature, intégrité du DMG et SHA-256 contrôlés. Captures d’accueil du README renouvelées depuis l’application compilée dans deux instances temporaires, sans changement du thème système ni lancement d’installation ou de nettoyage.

## Identité Upmantle

Charte PDF fournie examinée sur ses sept pages, avec contrôle visuel des planches, des couleurs et des icônes. Les planches y sont explicitement décrites comme concepts non livrables ; leurs formes ont servi à produire des assets natifs mats en tracés AppKit, sans dégradé décoratif ni ombre. Catalogue `packaging/Assets.xcassets/AppIcon.appiconset` livré : 20 images RGBA, tailles et fichiers référencés vérifiés, dix variantes sombres. ICNS utilisé pour le bundle et variantes Dock gérées par l’apparence native pendant l’exécution. Aucun fichier Icon Composer n’a été généré : actool et Icon Composer ne sont pas disponibles avec les CLT locaux.

Nom visible, notifications, documentation, CLI, bundle et futurs conteneurs renommés Upmantle. Le dépôt GitHub et le cask `gmllt/tap/mac-updater` restent identiques. La commande `mac-updater` demeure un alias de `upmantle`. Bundle ID, préférences, historique, journaux et verrou interprocessus conservés. Les noms internes des exécutables graphique et CLI sont distincts même sur les volumes insensibles à la casse.

Interface mate, trois indicateurs sur l’accueil, informations techniques dépliables et action principale unique par écran. Distinction entre recherche non lancée, en cours, vide et en erreur ; les erreurs partielles ne produisent plus une apparence de vérification complète. Captures Debug des deux thèmes, du changement d’apparence dans la même fenêtre et de la fenêtre compacte vérifiées sans installation ni nettoyage.

33 tests Swift et 4 tests Python réussis. Test supplémentaire du nom public Upmantle et de la conservation du bundle ID, du cask et de l’alias historique. Shell, plist, YAML et catalogue JSON vérifiés. Le package produit Upmantle et upmantle-cli ; le packaging inclut Upmantle.app, l’exécutable upmantle, son alias et le helper Sparkle. Les workflows et modèles ciblent les nouveaux assets Upmantle tout en conservant les anciens tags et releases. Aucune modification ou publication distante pendant le renommage.

### Rapprochement visuel avec la charte — concept 1

- Cartes Cloud en clair et graphite en sombre, pictogrammes bleus, liste de sources compacte avec chevrons à droite et détails dépliables.
- États de maintenance distingués des mises à jour ; aucune version inconnue présentée comme une mise à jour détectée.
- Vérification des fenêtres natives en clair et sombre ; captures du README renouvelées.
- 33 tests Swift passés ; compilation Release et vérification du DMG réussies.

### Accueil orienté tâches et kit de design

- Accueil recentré sur la vérification des mises à jour, le nettoyage et le Brewfile ; sources repliées par défaut.
- Brewfile présenté comme une liste lisible, contenu brut et chemin accessibles par dévoilement progressif.
- Détails des caches repliables ; confirmations et actions métier conservées.
- Boutons de contenu macOS standards ; Liquid Glass réservé au menu et à la navigation système.
- Icônes d’application bleue/graphite avec dégradé discret ; symbole de menu monochrome Template inchangé.
- 33 tests Swift et 4 tests de packaging passés ; maquettes des six destinations dans les deux thèmes, états vides/erreur et petite fenêtre générés sans lancer d’opération.
- Guide UX/UI, tokens et consignes de transmission disponibles dans docs/design ; export reproductible avec scripts/export-design-kit.py.

### Correction de la recherche Homebrew

- Diagnostic local : `outdated --json=v2 --greedy` retournait zéro candidat avec le catalogue en cache ; après `brew update`, une formule et deux casks ont été détectés. Aucun paquet installé n’a été modifié.
- La recherche graphique actualise désormais le catalogue avant de lire les candidats. Un échec d’actualisation est signalé comme erreur ; le CLI conserve son actualisation séparée et `--no-refresh`.
- Casks mis à jour individuellement avec `--greedy` ; invite Homebrew désactivée via `HOMEBREW_NO_ASK=1`, confirmations Upmantle et autorisations ciblées conservées.
- 36 tests Swift passés, dont trois nouveaux tests de régression (ordre update/outdated, échec de refresh, absence de double refresh CLI). Le plugin Testing des CLT locales a nécessité `-Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing`.
- Parseur réel vérifié sur la sortie Homebrew locale capturée : trois candidats, versions et commandes ciblées correctes.
- Application Release et DMG reconstruits ; signature et intégrité du DMG vérifiées.
- Sources publiques Pearcleaner consultées pour comparaison ; aucun code repris.

### Recherches parallèles bornées

- Jusqu’à quatre gestionnaires recherchés en parallèle, GUI et CLI ; résultats, compteurs et historique traités séquentiellement.
- Logs de recherche préfixés par source, progression à chaque résultat, ordre final des candidats stable.
- Arrêt : drainage des recherches actives, sans démarrer les recherches en attente. Installations et nettoyages inchangés, séquentiels.
- 39 tests Swift passés, dont trois tests de concurrence : chevauchement avec limite respectée, arrêt de la file et isolation des erreurs. Les tests utilisent des tâches de démonstration, sans commandes réelles.

### Planification et français/anglais

- Vérification à l’ouverture activée par défaut ; récurrence et notifications disponibles en opt-in. Intervalles libres et créneaux multiples quotidiens/hebdomadaires/mensuels/annuels/ponctuels.
- 47 tests Swift et 6 tests Python passés. Couverture des changements d’heure, 29 février, jours inexistants, créneaux multiples, persistance et déduplication des notifications, y compris après une recherche partielle.
- Vérification d’intégration du vrai coordinateur AppStore via `Upmantle --test-background-services` en Debug : report pendant opération/confirmation/alerte, rattrapage unique, conflit de verrou et nouvelle tentative différée, vérification de lancement sans récurrence. Recherche simulée ; aucune commande, notification, écriture d’historique ou de préférences réelle.
- Six écrans et planificateurs intervalle/calendrier contrôlés dans les deux thèmes ; bascule FR → EN sur la même fenêtre, avec rafraîchissement natif du panneau latéral. Les préférences réelles sont préservées par les aperçus.
- Ressources fr/en embarquées et vérifiées dans le packaging ; aide CLI du binaire empaqueté testée dans les deux langues sans lancer d’opération.
- Notifications natives avec autorisation opt-in, affichage au premier plan et ouverture de la fenêtre au clic ; la livraison effective dépend des autorisations et de la concentration macOS, sans envoi de notification de test.

### Migration vers le dépôt upmantle — 1.3.1

- Historique Git et livrables transférés dans les nouveaux répertoires de l’application et du tap ; remote et liens publics dirigés vers `gmllt/upmantle`.
- Correction du packaging des langues : prise en charge des bundles plats du moteur SwiftPM natif et des bundles macOS structurés de Swift Build. Deux tests couvrent les deux formats et l’absence d’une langue.
- 47 tests Swift et 8 tests de packaging passés depuis le nouveau chemin ; anciens caches absolus régénérés. Les tags précédents restent conservés.

### Cask Homebrew upmantle

- Cask et modèle renommés en `upmantle`, archive publique 1.3.1 et checksum conservés.
- Métadonnée officielle `cask_renames.json` : `mac-updater` → `upmantle`. Les autres renommages sont préservés et les anciens alias vers mac-updater sont aplatis.
- Documentation et workflow de synchronisation mis à jour ; l’alias CLI mac-updater et les identifiants de préférences restent inchangés.
- 11 tests de packaging passés, y compris refus de rétrogradation lors du premier renommage et rejet des métadonnées conflictuelles. Syntaxe Ruby du nouveau cask et cibles JSON de migration validées. La commande `brew info` locale refuse un chemin absolu comme nom de cask ; aucun chargement via cette commande n’est revendiqué. Aucune installation ni migration exécutée sur le Mac.

### Notifications macOS et ouverture de session

- Demande native UserNotifications ; refus dirigé vers les réglages, préférences locales conservées et état relu au retour dans l’app. Test de notification explicite et nouvelle lecture d’autorisation avant chaque envoi.
- Lancement à la connexion via SMAppService.mainApp, désinscription et états système réels. Une validation en attente ne vaut jamais activation. Bouton natif vers les éléments d’ouverture et annulation des demandes en attente.
- 60 tests Swift et 11 tests de packaging passés. Les nouveaux tests utilisent un pilote simulé : refus, retour des réglages, révocation, envois sans permission, demandes simultanées, validations en attente, erreurs, changements non confirmés et application non installée.
- Aperçus français/anglais dans les deux thèmes ; aucune permission ni inscription de lancement réelle modifiée pendant les tests automatisés. L’ouverture de session effective requiert un choix utilisateur dans l’application installée.

- Contrôle visuel natif : le lien Notifications ouvre la fiche Upmantle et SMAppService ouvre Login Items sur le Mac de développement, sans changer les options. Lecture/indicateur périmés également couverts par un test concurrent.

### 1.4.1 — réparation du précontrôle Homebrew

- Cause reproduite : `brew deps --recursive ...` échoue avec `invalid option: --recursive`.
- Commande corrigée : `brew deps --formula --full-name --include-build NOM`. La récursion par défaut est conservée ; le contrôle des dépendances sensibles reste actif.
- Lecture réelle réussie pour fabric-ai, freetds, httrack, luajit et vim, sans installation. Les trois formules freetds/httrack/vim incluent des dépendances cryptographiques/certificats bloquées par la politique existante ; leur refus reste distinct d’un échec de vérification.
- 63 tests Swift et 11 tests de packaging passés. Trois nouveaux tests couvrent les arguments acceptés, les listes vides, les dépendances sensibles transitives et les erreurs explicites.

## Correction des faux blocages Homebrew — 1er décembre 2026

Les bibliothèques officielles `ca-certificates`, `certifi` et `openssl` (y compris les versions numérotées) ne sont plus assimilées à des agents de sécurité. Cette règle vaut pour les formules et leurs dépendances ; les exclusions utilisateur restent prioritaires. Les noms qualifiés de taps tiers et les applications sensibles conservent leurs protections. Aucun paquet installé ou cache utilisateur n’a été modifié pendant la validation.

Validation : 64 tests Swift réussis, avec couverture des dépendances autorisées, des exclusions explicites, des taps tiers et des composants VPN/MDM toujours bloqués.
