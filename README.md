# Mac Updater

Application macOS native SwiftUI, Apple Silicon, macOS 14 minimum. Aucune dépendance externe, aucun serveur, aucun runtime à installer. Les gestionnaires de paquets restent des outils indépendants déjà présents sur le Mac ; les recherches et téléchargements utilisent naturellement le réseau.

## Compilation et installation

Prérequis : Command Line Tools Apple avec Swift 6 ou Xcode récent. Le projet est un package Swift, ouvrable dans Xcode via `Package.swift`.

```sh
cd ~/Projects/mac-updater
./scripts/test.sh
./scripts/build-app.sh
open "dist/Mac Updater.app"
```

Le script construit en release ARM64, crée le bundle, vérifie sa signature et produit `dist/Mac-Updater-arm64.zip`, `dist/Mac-Updater-arm64.dmg` et leurs empreintes dans `dist/SHA256SUMS`. Glisser l’application dans `~/Applications` pour une installation personnelle. Aucune installation automatique ni modification des applications existantes pendant la compilation. Ne pas lancer avec sudo.

Signature locale ad hoc par défaut, sans certificat Apple payant ni notarisation. Un tap personnel peut distribuer ce bundle ; Gatekeeper ou la politique du Mac peut toutefois empêcher son ouverture. Aucun contournement de Gatekeeper ou MDM n’est inclus.

## Premier usage

1. Vérifier les gestionnaires dans Tableau de bord. Compléter le PATH dans Paramètres si nécessaire.
2. Renseigner les exclusions propres à votre entreprise. Les noms sensibles connus sont bloqués indépendamment de ces réglages.
3. Actualiser Homebrew / taps, puis Rechercher. La recherche seule ne met aucun logiciel à jour. `brew update` actualise les index et les dépôts de taps ; il ne correspond pas à une mise à jour de paquet.
4. Sélectionner les logiciels ou utiliser Tout mettre à jour. La confirmation présente les commandes exactes. Les actions de maintenance ne sont jamais incluses automatiquement dans Tout mettre à jour.
5. Consulter le journal en direct et Historique. Une nouvelle recherche après mise à jour actualise les résultats.
6. Prévisualiser le nettoyage et confirmer séparément les suppressions de caches.

Fermer la fenêtre conserve l’accès dans la barre des menus. Quitter est refusé pendant une opération. « Arrêter après l’opération » annule la suite, sans interrompre brutalement l’installation courante.

## Couverture et limites explicites

| Source | Recherche | Action individuelle |
|---|---|---|
| Homebrew Formulae | `outdated --json=v2 --greedy` | `upgrade --formula <nom>` avec contrôle des dépendances |
| Homebrew Casks | même recherche, y compris auto-updates | `upgrade --cask <nom>` après autorisation et inspection des artefacts |
| Taps | index Homebrew | `brew update`, pas de numéro de version de paquet attribué à un tap |
| App Store | `mas outdated` | `mas upgrade <id>`, session App Store requise |
| NPM global | `outdated --global --json` | installation du paquet à la version `latest` affichée (peut changer de version majeure) |
| Go | déclarations littérales `go` du Brewfile | `go install <chemin>@latest` à la demande |
| pipx | inventaire JSON des environnements | `pipx upgrade <nom>` à la demande |
| uv | inventaire `uv tool list` | `uv tool upgrade <nom>` à la demande |
| Rust | `rustup check` | toolchain sélectionnée, sans auto-update de rustup |
| Cargo | `cargo-install-update --list` | crate sélectionnée, extension cargo-update requise |
| VS Code | extensions et versions installées | installation de la dernière version de l’extension choisie, profil par défaut |
| Claude Code | version locale | `claude update` pour installation native/npm ; Homebrew passe par le cask |
| macOS | `softwareupdate --list` | ouverture des Réglages Système uniquement |

Go, pipx, uv, extensions VS Code et Claude natif sont présentés comme **maintenance à la demande**, pas comme mises à jour confirmées : le programme n’invente ni version distante ni résultat de comparaison. Go couvre les chemins littéraux du Brewfile global, pas tous les binaires du disque. Les profils VS Code supplémentaires ne sont pas agrégés. Les outils absents ne sont jamais installés. Les formats textuels Rust/Cargo/mas dépendent de leur CLI ; une évolution peut nécessiter une adaptation du parseur.

Le Brewfile global est lu selon `HOMEBREW_BUNDLE_FILE_GLOBAL`, `XDG_CONFIG_HOME/homebrew/Brewfile`, `~/.homebrew/Brewfile`, puis `~/.Brewfile`. Le contenu et les déclarations sont visibles ; le fichier reste modifiable dans l’éditeur externe. Le Ruby, les conditions et hooks ne sont jamais exécutés. Pas de `brew bundle install` aveugle ni de `bundle cleanup`.

## Protection du Mac professionnel

L’application et son moteur refusent uid 0. Aucun appel explicite à sudo, aucun helper privilégié. Entrée standard fermée, pas de saisie de mot de passe. Les paquets peuvent exécuter leurs propres scripts : ce programme n’est pas un bac à sable pour code de tiers. L’approbation des éditeurs et gestionnaires reste nécessaire.

Les noms VPN, Cisco, Ivanti, Defender, Santa, Jamf, Intune, Munki, SafeNet, MDM et plusieurs composants de confiance sont bloqués. Les dépendances sensibles Homebrew entraînent aussi un refus conservateur. Les casks et applications App Store sont bloqués par défaut : autoriser leur identifiant exact dans Paramètres uniquement après avoir établi qu’ils ne sont pas gérés par l’entreprise. Les installateurs de casks avec scripts, `pkg` ou désinstallateurs sont refusés ; les applications cask appartenant à root le sont également. Les mises à jour automatiques et nettoyages implicites de Homebrew sont désactivés dans l’environnement du processus.

Une liste de noms ne permet pas de reconnaître tous les logiciels administrés. **Ajouter les exclusions de l’organisation avant les premières mises à jour**. La déclaration locale d’absence d’enrôlement ne désactive aucune protection. Les outils eux-mêmes, leurs dépendances, leurs scripts et les applications autorisées doivent provenir de sources approuvées par l’entreprise.

Le PATH est construit explicitement à partir des dossiers courants des gestionnaires et des chemins supplémentaires saisis ; `.zshrc` et `.zprofile` ne sont pas exécutés. Les arguments sont transmis directement à `Process`, sans shell. Le PATH effectif est affichable dans Paramètres.

## Nettoyage

Homebrew : seulement les fichiers ordinaires du dossier fixe `~/Library/Caches/Homebrew/downloads`, âgés de plus de 7 jours en standard ou tous en approfondi. Les liens symboliques et racines redirigées sont refusés ; aucune récursion dans d’autres dossiers. **Pas de `brew cleanup`**, qui peut aussi supprimer des kegs installés.

NPM : vérification en standard, suppression forcée du cache en approfondi. Go : cache de compilation/tests ; modcache/fuzzcache en approfondi. pip : cache purge. uv : prune en standard, clean en approfondi. `uv cache prune` peut aussi retirer ses environnements de projet centralisés régénérables. Les caches des gestionnaires utilisent leur propre configuration ; la prévisualisation affiche les commandes mais n’estime pas leur volume. Les caches génériques des applications, Yarn/PNPM/Bun, Docker, Colima, VM et modèles LLM ne sont pas supprimés. Les données personnelles ne sont pas ciblées.

La taille Homebrew prévisualisée est une taille logique. La variation d’espace libre du volume est mesurée avant/après le nettoyage, indépendamment des mises à jour ; l’activité du système, APFS et les autres applications peuvent affecter cette mesure.

## Exécution, journaux et historique

Une seule file séquentielle. Les sorties standard et erreur sont capturées séparément pour ne pas corrompre le JSON. Journaux diffusés pendant l’exécution ; mémoire d’affichage limitée, fichiers complets privés en `~/Library/Logs/MacUpdater`. L’historique JSON atomique est dans `~/Library/Application Support/MacUpdater/history.json`. Les erreurs sont conservées avec le code de sortie et la durée ; la suite continue, sauf arrêt demandé ou délai dépassé. Les journaux peuvent contenir des détails locaux et doivent être relus avant partage. Les identifiants intégrés aux URL HTTP sont masqués.

Délais : 5 min pour une recherche, jusqu’à 60 min pour Homebrew et 30 min pour les autres installations. Un délai tue le processus principal puis arrête la file ; un outil peut avoir lancé des enfants indépendants : vérifier le journal et l’activité avant de relancer. Aucun pourcentage interne artificiel : barre globale par opérations terminées et état individuel « Vérification / En cours / Terminé / Échec / Bloqué ».

Notifications macOS facultatives avec demande d’autorisation. Aucun compte, télémétrie ou service tiers propre à Mac Updater.

## Organisation

- `Sources/MacUpdaterCore` : modèles, environnement, parseurs, commandes, scanner, sécurité et nettoyage.
- `Sources/MacUpdater` : application SwiftUI, état, vues et menu macOS.
- `Tests/MacUpdaterCoreTests` : tests Swift Testing sans réseau ni mises à jour réelles.
- `scripts` : compilation, packaging, tests et icône AppKit.
- `docs/COMMANDS.md` : références officielles des commandes.
- `docs/VALIDATION.md` : validation locale et limites de ce livrable.

L’adaptateur d’un nouveau gestionnaire s’ajoute dans `Manager` et `UpdateScanner`, avec parseur/test dédié ; la politique et le précontrôle s’appliquent au moment de l’exécution.

## Ligne de commande

Le packaging inclut un second exécutable natif, sans interface graphique. Pour installer la commande personnelle (sans sudo) :

```sh
./scripts/build-app.sh
./scripts/install-cli.sh
mac-updater --help
mac-updater --dry-run
mac-updater --all --yes
```

`--all --yes` recherche puis exécute toutes les mises à jour autorisées, y compris les maintenances Go, pipx, uv, extensions VS Code et Claude natif sans comparaison distante. Homebrew et les taps sont actualisés au début. Il ne supprime aucun cache et n’installe jamais de mise à jour macOS.

Pour autoriser aussi tous les casks et apps App Store non sensibles pour cette seule exécution :

```sh
mac-updater --all --yes --allow-applications
```

Ce dernier mode vaut confirmation explicite pour les applications : il conserve les exclusions d’entreprise, les noms protégés, la vérification des dépendances, le refus des casks avec installateurs/scripts et des applications cask appartenant à root. Il ne transforme pas les composants gérés en logiciels autorisés.

Sans `--yes`, le terminal demande une confirmation globale après affichage du plan. Sans terminal interactif, fournir `--yes` est obligatoire. `--no-refresh` évite l’actualisation préalable Homebrew. `--dry-run` affiche le plan sans installation ni actualisation des index ; les recherches réseau et journaux des gestionnaires restent possibles. Les précontrôles de dépendances/artefacts sont refaits lors de l’exécution, donc un élément du plan peut encore être bloqué.

Le PATH supplémentaire, les exclusions et les autorisations enregistrées dans l’interface sont repris. Historique et journaux sont partagés. Un verrou commun empêche l’interface et la CLI de lancer deux files simultanément. Le lien de commande vise le bundle du projet : relancer le script d’installation après déplacement du projet, en retirant vous-même l’ancien lien si nécessaire. Le script refuse de remplacer une commande existante et laisse `update-mac` intact.

Codes de sortie : `0` succès, `1` erreur, `2` éléments exclus ou bloqués, `64` arguments/interaction invalides, `75` opération déjà en cours, `126` exécution root refusée.

## GitHub Actions et releases

Le dépôt de développement est [gmllt/mac-update](https://github.com/gmllt/mac-update). Les workflows valident les push/PR, publient une release sur un nouveau tag `vX.Y.Z` avec ZIP, DMG et SHA-256, puis mettent à jour le cask du tap `gmllt/homebrew-tap`. Le secret `HOMEBREW_TAP_TOKEN` doit être configuré au préalable. Aucun logiciel de la machine n’est mis à jour par les workflows. Voir [le guide de distribution](docs/RELEASING.md) pour les commandes, les permissions et les étapes de signature/notarisation restant à configurer avant diffusion publique.


Pour recréer uniquement le DMG à partir du bundle déjà compilé :

```sh
./scripts/build-dmg.sh
open dist/Mac-Updater-arm64.dmg
```

Le DMG contient l’application, un raccourci vers Applications et des instructions d’installation. Copier l’application hors du disque avant de la lancer. Il est compressé et en lecture seule. La création utilise uniquement `hdiutil` et `ditto`, fournis par macOS. Le format DMG ne remplace pas la signature Developer ID ni la notarisation.


## Installation via Homebrew

Prérequis : Mac Apple Silicon, macOS 14 ou plus récent, Homebrew. La release référencée doit être **publiée** ; le brouillon initial `v1.0.0` n’est pas accessible anonymement. Le tap préparé doit également être poussé sur GitHub.

```sh
brew tap gmllt/tap
# Homebrew 7 : après examen du cask, autoriser son chargement
brew trust --cask gmllt/tap/mac-updater
brew install --cask gmllt/tap/mac-updater
open -a "Mac Updater"
mac-updater --help
```

Le cask installe aussi la CLI native ; `./scripts/install-cli.sh` n’est pas nécessaire pour une installation Homebrew. Si Homebrew demande de déclarer votre confiance dans le tap, examiner son contenu puis suivre la procédure proposée par Homebrew. Cette confiance ne remplace pas l’approbation Gatekeeper.

```sh
brew update
brew upgrade --cask gmllt/tap/mac-updater
brew uninstall --cask gmllt/tap/mac-updater
```

**Signature gratuite :** l’application est signée ad hoc, sans identité Apple Developer ID ni notarisation. Gatekeeper ou les règles de votre entreprise peuvent empêcher son ouverture. Ne pas exécuter Homebrew avec sudo et ne pas désactiver les protections du Mac.

**À propos de `--no-quarantine` :** cet ancien argument a été retiré de Homebrew ; il n’est pas accepté par la version 7.0.17 vérifiée pour ce projet. Il n’est donc pas inclus dans la commande d’installation. Aucun script du cask ne supprime la quarantaine. Voir la [décision Homebrew](https://github.com/Homebrew/brew/issues/23362). Une compilation locale depuis les sources reste disponible si elle est autorisée sur votre Mac.

Pour configurer le jeton du tap, publier la première release et automatiser les suivantes, suivre [le guide étape par étape](docs/RELEASING.md).
