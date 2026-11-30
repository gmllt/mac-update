# Références des commandes

Vérifiées le 27 novembre 2026 dans les documentations officielles et, lorsque disponible, l’aide des outils locaux. Les installations ne sont pas lancées pendant la validation du projet.

| Outil | Référence officielle | Utilisation |
|---|---|---|
| Homebrew | https://docs.brew.sh/Manpage | outdated JSON v2, upgrade ciblé, deps, info JSON, update |
| Brewfile | https://docs.brew.sh/Brew-Bundle-and-Brewfile | emplacement global et déclarations ; lecture littérale sans exécution |
| mas | https://github.com/mas-cli/mas | outdated, upgrade avec identifiant |
| npm | https://docs.npmjs.com/cli/v11/commands/npm-outdated/ | JSON et distinction current / wanted / latest |
| npm install | https://docs.npmjs.com/cli/v11/commands/npm-install/ | paquet global à version explicite |
| npm cache | https://docs.npmjs.com/cli/v11/commands/npm-cache/ | verify, clean --force |
| Go | https://go.dev/ref/mod#go-install | installation par chemin versionné @latest |
| Go clean | https://pkg.go.dev/cmd/go#hdr-Remove_object_files_and_cached_files | cache, testcache, modcache, fuzzcache |
| pipx | https://pipx.pypa.io/latest/reference/json-output.html | list --json : alias historique de l’inventaire |
| pipx CLI | https://pipx.pypa.io/latest/reference/cli.html | upgrade ciblé |
| pip | https://pip.pypa.io/en/stable/cli/pip_cache/ | cache purge |
| uv | https://docs.astral.sh/uv/reference/cli/ | tool list, tool upgrade, cache prune / clean |
| uv cache | https://docs.astral.sh/uv/concepts/cache/ | effets de prune, notamment environnements centralisés |
| Rust | https://rust-lang.github.io/rustup/basics.html | check, update et --no-self-update |
| Cargo update | https://github.com/nabijaczleweli/cargo-update | inventaire et installation ciblée |
| VS Code | https://code.visualstudio.com/docs/configure/command-line | list-extensions --show-versions, install-extension --force |
| Claude Code | https://code.claude.com/docs/en/setup | version, update, distinction des installations Homebrew |
| macOS | aide locale `/usr/sbin/softwareupdate --help` | --list, installation ciblée et authentification propriétaire |

Les gestionnaires n’exposent pas tous une recherche distante stable et structurée. L’interface annonce explicitement ces limites et sépare les actions de maintenance des mises à jour détectées. Les versions de CLI futures peuvent changer les formats ; les erreurs doivent être vérifiées dans les journaux.

## Mises à jour Apple et plugins IntelliJ

- Apple : aide et manuel locaux `softwareupdate(8)` ; recherche `--list`, revalidation `--list --no-scan`, installation **d’un libellé exact** avec `--install`, `--verbose`, `--user` et `--stdinpass`. Aucun `--all`, redémarrage forcé, changement de préférence système ou règle MDM. `--restart` et `--agree-to-license` sont ajoutés uniquement après consentement explicite. L’application reste utilisateur ; l’outil Apple gère l’autorisation du propriétaire du volume. Les restrictions MDM et les incompatibilités restent applicables.
- JetBrains : [UpdatePluginsApp.java, source officielle](https://github.com/JetBrains/intellij-community/blob/master/platform/platform-impl/update-checker/src/com/intellij/ide/plugins/UpdatePluginsApp.java). L’extension `appStarter id="update"` est également présente dans l’IntelliJ local 2026.3. La commande `idea update <plugin-id>` vérifie, télécharge et prépare la mise à jour compatible ; son application se fait au prochain lancement de l’IDE. L’inventaire lit uniquement les plugins supplémentaires du dossier standard de chaque installation IntelliJ IU/IC détectée dans Applications. Il n’exécute pas l’IDE pendant la recherche. Les chemins de plugins personnalisés et les plugins intégrés ne sont pas inventoriés. Les versions distantes ne sont pas comparées : actions de maintenance, comme VS Code.
- Xcode installé depuis le Mac App Store : déjà recherché et mis à jour via `mas`. Les mises à jour des Command Line Tools sont proposées par `softwareupdate` lorsqu’Apple les expose pour ce Mac. Les copies manuelles de Xcode ne sont pas remplacées par le mécanisme App Store.

## Homebrew : recherche et mode greedy

Vérifié avec Homebrew 7.0.17 et son aide locale : la recherche graphique exécute `brew update`, puis `brew outdated --json=v2 --greedy`. L’échec d’actualisation reste une erreur de recherche. Le CLI conserve son actualisation séparée et son option `--no-refresh`.

Les installations restent ciblées : `brew upgrade --formula NOM` ou `brew upgrade --greedy --cask NOM`. `HOMEBREW_NO_ASK=1` désactive l’invite propre à Homebrew (équivalent au `--yes` actuel), après la confirmation gérée par Upmantle. Cette variable est conservée lors de l’authentification administrateur. Aucune commande globale ne contourne les exclusions.

Comparaison consultée : [HomebrewUpdateChecker.swift de Pearcleaner](https://github.com/alienator88/Pearcleaner/blob/main/Pearcleaner/Logic/AppsUpdater/HomebrewUpdateChecker.swift) et [HomebrewController.swift](https://github.com/alienator88/Pearcleaner/blob/main/Pearcleaner/Logic/Brew/HomebrewController.swift). Pearcleaner utilise une détection hybride API/fichiers locaux et compare les versions des bundles pour les applications ; Upmantle conserve la décision d’obsolescence du CLI Homebrew, y compris pour les taps et les casks `latest`. Aucun code de Pearcleaner n’est repris.

### Vérification des dépendances des formules

`brew deps --formula --full-name --include-build NOM` inspecte les dépendances déclarées, récursives par défaut, avec leurs noms complets. Ne pas ajouter `--recursive` : cette option appartient à `brew uses` et est refusée par `brew deps`. Les dépendances sensibles restent bloquantes. Un échec de commande conserve le blocage et affiche désormais commande, code et erreur Homebrew dans le journal.
