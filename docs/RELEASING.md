# Distribution Upmantle

Le dépôt de l’application est [gmllt/upmantle](https://github.com/gmllt/upmantle), le tap [gmllt/homebrew-tap](https://github.com/gmllt/homebrew-tap). Upmantle cible Apple Silicon et macOS 14+. Le cask se nomme `upmantle`. Le fichier `cask_renames.json` du tap assure la migration depuis `mac-updater` ; l’alias CLI `mac-updater` est conservé.

## Compiler et empaqueter

Choisir un numéro de version inédit, supérieur à la dernière release :

```sh
./scripts/test.sh
python3 -m unittest discover -s Tests/Packaging -v
APP_VERSION=1.2.0 SIGN_IDENTITY=- ./scripts/build-app.sh
(cd dist && shasum -a 256 -c SHA256SUMS)
```

Les livrables sont `dist/Upmantle.app`, `dist/Upmantle-arm64.zip`, `dist/Upmantle-arm64.dmg` et `dist/SHA256SUMS`. Le script génère les icônes, prépare Sparkle avec son empreinte vérifiée, compile le helper, signe les composants puis le bundle, et vérifie l’image disque. La signature ad hoc assure l’intégrité sans Developer ID ni notarisation Apple. La CLI et le helper restent inclus dans l’application native.

```sh
codesign --verify --deep --strict "dist/Upmantle.app"
"dist/Upmantle.app/Contents/MacOS/upmantle" --help
"dist/Upmantle.app/Contents/MacOS/mac-updater" --help
```

L’exécutable graphique interne s’appelle `UpmantleApp`, pour éviter une collision avec `upmantle` sur les volumes insensibles à la casse. Les produits SwiftPM sont `Upmantle` et `upmantle-cli`.

## Publier

La CI et la release sélectionnent Xcode 26.3 pour inclure les contrôles Liquid Glass, en conservant la cible macOS 14. Le workflow de release exige `HOMEBREW_TAP_TOKEN`, limité au dépôt `gmllt/homebrew-tap` avec permission Contents en lecture/écriture. Le GITHUB_TOKEN du projet sert uniquement à publier ses propres releases.

Après commit et CI réussie, créer et pousser un **nouveau** tag `vX.Y.Z`. Ne jamais déplacer un ancien tag ou remplacer les assets d’une ancienne release. Les versions Mac Updater déjà distribuées conservent leurs anciens noms de fichiers ; les nouvelles releases Upmantle utilisent les nouveaux noms.

Le workflow `.github/workflows/release.yml` :

1. Vérifie le tag et la configuration du tap, puis exécute les tests.
2. Compile, signe ad hoc et vérifie les conteneurs et empreintes.
3. Transfère les assets vers une release en brouillon puis la publie.
4. Génère `Casks/upmantle.rb` à partir du checksum du ZIP réellement publié, actualise `cask_renames.json`, retire l’ancien fichier `Casks/mac-updater.rb`, puis commit/push les changements du tap.

Le modèle du cask reste `packaging/homebrew/upmantle.rb.in` ; le générateur interdit les rétrogradations et les changements de checksum pour une version existante. Il ne lance aucun hook d’installation ni suppression automatique de quarantaine. L’action manuelle de synchronisation attend une release **Upmantle** publique avec `Upmantle-arm64.zip`. Pour les anciennes releases Mac Updater, conserver l’ancien workflow et l’ancien modèle : ne pas leur appliquer les nouveaux noms.

Le README du projet contient les commandes utilisateur Homebrew, la validation du tap et les commandes xattr ciblées. Le push d’un tag déclenche la publication : ne le faire que lorsque la version est prête à être distribuée.
