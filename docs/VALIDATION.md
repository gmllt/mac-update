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
