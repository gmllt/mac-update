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
| macOS | aide locale `/usr/sbin/softwareupdate --help` | --list uniquement |

Les gestionnaires n’exposent pas tous une recherche distante stable et structurée. L’interface annonce explicitement ces limites et sépare les actions de maintenance des mises à jour détectées. Les versions de CLI futures peuvent changer les formats ; les erreurs doivent être vérifiées dans les journaux.
