# GitHub Actions et distribution

Dépôt : https://github.com/gmllt/mac-update

## Validation continue

Le workflow CI s’exécute sur les push vers `main`, les pull requests et à la demande. Il teste le moteur, compile l’application et la CLI ARM64, vérifie l’aide de la CLI puis conserve le ZIP, le DMG et leurs SHA-256 pendant 14 jours.

Runner `macos-15` ARM64 avec Swift fourni par Xcode. Aucun gestionnaire de paquets utilisateur n’est mis à jour pendant les tests. Les workflows n’exécutent jamais `mac-updater --all`.

## Préparer une version

Après succès de la CI sur le commit à distribuer :

```sh
git tag v1.0.0
git push origin v1.0.0
```

Le workflow Draft release vérifie le tag `vX.Y.Z`, exécute les tests et compile le bundle avec cette version dans Info.plist. Il crée une **release en brouillon**, avec `Mac-Updater-arm64.zip`, `Mac-Updater-arm64.dmg` et `SHA256SUMS`. Il ne publie pas la release automatiquement. Si une release de ce tag existe déjà, la création échoue au lieu d’écraser ses fichiers : examiner l’exécution avant toute relance.

Aucun secret personnel n’est nécessaire pour ces workflows : le token GitHub temporaire a seulement `contents: read` pour la CI et `contents: write` pour la création du brouillon. GitHub Actions doit être activé dans les paramètres du dépôt et les actions checkout/upload-artifact doivent être autorisées par la politique de l’organisation.

## Signature Apple avant diffusion publique

Le packaging utilise actuellement une signature locale ad hoc. Ces artefacts ne sont pas notarisés. Avant une distribution publique simple via Homebrew, ajouter une chaîne de signature Developer ID et de notarisation Apple, avec hardened runtime, signature des exécutables imbriqués, soumission `notarytool`, agrafage du ticket et nouvelle création du ZIP, du DMG et des SHA-256 après agrafage.

Le certificat, sa clé privée et les identifiants Apple ne doivent jamais être ajoutés au dépôt. Une automatisation de signature pourra employer un environnement GitHub protégé et des secrets dédiés. Ce premier workflow n’importe pas de certificat et ne prétend pas faire de notarisation. `SIGN_IDENTITY` du script local ne remplace pas toute cette chaîne.

## Homebrew

Une fois une release signée/notarisée publiée, un dépôt distinct `homebrew-tap` pourra contenir `Casks/mac-updater.rb`, référençant l’URL versionnée du ZIP, son SHA-256, l’application et le binaire inclus. Le présent dépôt ne crée ni tap distant ni publication Homebrew automatique.

Le numéro du tag doit être unique : ne pas remplacer les fichiers d’une version déjà diffusée. Mettre à jour le cask avec le nouveau numéro et le nouveau checksum à chaque release.

Références :

- https://docs.github.com/en/actions/reference/runners/github-hosted-runners
- https://github.com/actions/checkout
- https://github.com/actions/upload-artifact
- https://cli.github.com/manual/gh_release_create
- https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap
- https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution


## Image disque DMG

`./scripts/build-app.sh` produit aussi `dist/Mac-Updater-arm64.dmg`. Le script `./scripts/build-dmg.sh` permet de le recréer sans recompiler le bundle. Il vérifie la signature du bundle, prépare un dossier temporaire limité aux fichiers de distribution, crée une image HFS+ compressée UDZO avec `hdiutil`, vérifie son intégrité et recalcule les SHA-256.

Le DMG contient `Mac Updater.app`, un lien `Applications` et `Installation.txt`. Il n’exécute aucun installateur. Les utilisateurs glissent l’application dans un emplacement autorisé puis éjectent le disque. La signature ad hoc actuelle et l’absence de notarisation sont indiquées dans les instructions. Une future distribution signée devra refaire les conteneurs et checksums après les étapes de notarisation/agrafage appropriées.

Référence Apple : https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution
