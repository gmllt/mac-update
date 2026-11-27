# Distribution gratuite via GitHub Releases et Homebrew

Mac Updater : application graphique native Swift/SwiftUI et CLI ARM64. Projet : https://github.com/gmllt/mac-update ; tap : https://github.com/gmllt/homebrew-tap. macOS 14 minimum. Aucun certificat Apple payant n’est utilisé par cette chaîne.

## 1. Compiler, signer ad hoc et empaqueter

Depuis le dépôt du projet :

```sh
./scripts/test.sh
python3 -m unittest discover -s Tests/Packaging -v
APP_VERSION=1.0.1 SIGN_IDENTITY=- ./scripts/build-app.sh
(cd dist && shasum -a 256 -c SHA256SUMS)
```

Le script compile en Release ARM64, signe explicitement la CLI imbriquée, signe le bundle puis vérifie les signatures. Les commandes de signature sont :

```sh
codesign --force --sign - "dist/Mac Updater.app/Contents/MacOS/mac-updater"
codesign --force --sign - "dist/Mac Updater.app/Contents/Helpers/MacUpdaterSparkle.app"
codesign --force --sign - "dist/Mac Updater.app"
codesign --verify --deep --strict "dist/Mac Updater.app"
```

Le packaging produit :

- `dist/Mac Updater.app`
- `dist/Mac-Updater-arm64.zip`
- `dist/Mac-Updater-arm64.dmg`
- `dist/SHA256SUMS`

Pour recréer les conteneurs après ces signatures et afficher leurs empreintes :

```sh
ditto -c -k --sequesterRsrc --keepParent "dist/Mac Updater.app" "dist/Mac-Updater-arm64.zip"
./scripts/build-dmg.sh
shasum -a 256 dist/Mac-Updater-arm64.zip dist/Mac-Updater-arm64.dmg
```

Les composants Sparkle signés en amont sont conservés ; le helper puis le bundle parent sont signés de l’intérieur vers l’extérieur. Utiliser le script complet pour inclure tous les composants. Le ZIP et le DMG doivent être créés **après** la signature. Les empreintes sont calculées sur les conteneurs finaux, pas sur l’exécutable. Le DMG est compressé et en lecture seule, avec l’application, un raccourci Applications et des instructions ; il ne lance aucun installateur. `./scripts/build-dmg.sh` peut le recréer depuis le bundle existant.

Ne pas réutiliser le checksum d’une compilation locale pour un ZIP compilé sur GitHub : les octets peuvent différer. Le workflow calcule lui-même celui de son artefact.

## 2. Structure du tap

Le dépôt `gmllt/homebrew-tap` est déjà créé et cloné localement dans `~/Workspace/homebrew-tap`. Son nom donne le raccourci `gmllt/tap` ; il n’est pas nécessaire de créer `homebrew-mac-updater`.

```text
homebrew-tap/
├── Casks/
│   └── mac-updater.rb
├── .github/workflows/validate.yml
└── README.md
```

Le cask déclare le ZIP versionné, son SHA-256, Apple Silicon, macOS Sonoma minimum, l’application et le lien de la CLI incluse. Aucune formule séparée n’est nécessaire pour installer les deux. Pas de hook `postflight`, suppression d’attribut de quarantaine ou helper privilégié.

Le modèle maintenu dans le projet est `packaging/homebrew/mac-updater.rb.in`. Pour générer le cask, fournir le SHA-256 **réel** du ZIP de la release :

```sh
python3 scripts/update-homebrew-cask.py \
  --version 1.0.0 \
  --sha256 d0cc6671b4d7f7ab9347952d7e876772bc573e871eea8fc6ca86c464ddf6a67a \
  --output ../homebrew-tap/Casks/mac-updater.rb
```

Cette empreinte correspond exclusivement au ZIP de la release initiale `v1.0.0`, téléchargé et contrôlé pendant la préparation. Elle ne doit pas être réutilisée pour une autre compilation. Le générateur refuse les entrées invalides, les rétrogradations et un nouveau checksum pour un numéro de version existant.

## 3. Configurer une seule fois l’accès au tap

Le `GITHUB_TOKEN` du projet permet de créer ses releases, mais pas de pousser dans un autre dépôt. Créer un jeton GitHub **fine-grained**, limité à `gmllt/homebrew-tap`, avec **Contents: Read and write**, puis l’ajouter comme secret `HOMEBREW_TAP_TOKEN` dans le dépôt `gmllt/mac-update` :

https://github.com/gmllt/mac-update/settings/secrets/actions

Créer le jeton dans les paramètres GitHub avec une expiration adaptée. Ne pas le coller dans le code, un commit, une issue ou une conversation. Une GitHub App avec les mêmes permissions peut remplacer le PAT. La branche `main` du tap doit autoriser les commits de cette identité ; le workflow ne force aucun push et ne contourne pas les protections de branche.

Les deux dépôts et les assets doivent être accessibles aux utilisateurs ciblés. Pour une distribution publique sans authentification, rendre les deux dépôts publics. GitHub Actions doit être activé. Aucun secret de signature Apple n’est requis.

## 4. Première version et démarrage

Lors de la préparation, `v1.0.0` existe déjà **en brouillon**, avec le ZIP et son checksum ; elle ne contient pas encore de DMG. Ne pas déplacer ce tag ni remplacer son ZIP.

1. Envoyer les commits du projet et du tap après revue.
2. Configurer le secret `HOMEBREW_TAP_TOKEN`.
3. Publier le brouillon `v1.0.0` depuis la page Releases, après vérification. Une archive de brouillon n’est pas accessible anonymement par Homebrew.
4. Dans Actions, ouvrir **Release and Homebrew tap**, choisir **Run workflow**, puis fournir `v1.0.0`. Cela synchronise le tap depuis l’archive publiée, sans recompilation.

Pour produire la prochaine version complète, après une CI verte sur le commit à diffuser :

```sh
git tag v1.0.1
git push origin v1.0.1
```

Ne pas recréer `v1.0.0`. Si `v1.0.1` existe déjà au moment de publier, choisir un nouveau numéro.

## 5. Workflow de release

`.github/workflows/release.yml` :

1. Valide le tag stable `vX.Y.Z` et la présence du secret d’accès au tap.
2. Exécute les tests Swift et ceux du générateur de cask.
3. Compile en Release, signe ad hoc, crée et vérifie ZIP/DMG et empreintes.
4. Crée une release en brouillon, transfère tous les fichiers, puis **la publie automatiquement**. Le brouillon initial sert seulement à éviter de publier avant la fin des transferts.
5. Dans un second job, clone `gmllt/homebrew-tap`, génère le cask avec l’URL versionnée et le checksum du ZIP, puis commit/push uniquement ce fichier.

Permissions : `contents: read` par défaut ; `contents: write` uniquement pour le job de publication sur le projet. Le PAT dédié est utilisé pour checkout/push du tap. Les paramètres transmis aux scripts passent par des variables d’environnement et sont validés. Les versions sont sérialisées ; aucun push forcé et aucun remplacement d’asset déjà publié.

La CI normale conserve ses artefacts de test pendant 14 jours. Le workflow du tap vérifie la syntaxe Ruby ; il ne prétend pas que le cask passe un audit Gatekeeper.

## 6. En cas d’échec

- Secret absent : le workflow s’arrête avant publication, avec un message explicite.
- Release publiée mais tap non mis à jour : corriger le jeton/les permissions puis relancer uniquement le job échoué, ou utiliser **Run workflow** avec le tag publié. Cette synchronisation vérifie le ZIP contre `SHA256SUMS` et n’altère aucun asset.
- Une release de ce tag existe lors d’un nouveau push de tag : le workflow refuse de remplacer ses fichiers. Utiliser la synchronisation manuelle, ou un nouveau numéro pour un nouveau binaire.
- Transfert interrompu et brouillon incomplet : vérifier le brouillon, retirer uniquement ce brouillon incomplet si approprié, puis relancer. Ne jamais supprimer une release publiée pour la reconstituer sous le même numéro.
- Le générateur refuse une rétrogradation ou un checksum changé : conserver les assets immuables et choisir une nouvelle version si le binaire change.

## 7. Signature gratuite et limites Gatekeeper

Une signature ad hoc est gratuite et adaptée aux exécutables ARM64 locaux ; elle n’établit pas une identité Apple de développeur et n’équivaut pas à la notarisation. Un tap personnel peut référencer ce bundle, mais Gatekeeper ou la politique du Mac peut empêcher son ouverture. L’app n’est donc pas annoncée comme une installation graphique sans avertissement.

L’ancien `--no-quarantine` a été déprécié puis retiré de Homebrew. Il est absent de `brew install --help` sur Homebrew 7.0.17. La documentation ne fournit pas une commande devenue invalide, et aucun hook ne retire la quarantaine automatiquement. Ne pas désactiver Gatekeeper ou contourner le MDM. Si le Mac n’autorise pas l’application, privilégier la compilation locale ou le canal de distribution validé par l’organisation.

Ce tap ne vise pas une inclusion dans `homebrew/cask` officiel, qui impose ses propres contrôles Gatekeeper. Une distribution sans avertissements Apple nécessiterait une autre stratégie, typiquement Developer ID et notarisation ; elle n’est pas utilisée ici.

## 8. Licence du projet

Aucun fichier de licence open source n’a été trouvé dans le projet lors de cette préparation. Le choix d’une licence reste à faire par l’auteur ; le fait qu’un dépôt soit public ou gratuit ne définit pas à lui seul les droits de redistribution. Aucune licence n’a été ajoutée sans ce choix.

## Références officielles

- https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap
- https://docs.brew.sh/Cask-Cookbook
- https://github.com/Homebrew/brew/issues/23362
- https://docs.github.com/en/actions/tutorials/authenticate-with-github_token
- https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens
- https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution

Sur Homebrew 7, le chargement d’un cask d’un tap tiers peut aussi nécessiter `brew trust --cask gmllt/tap/mac-updater` après examen du cask. Cette autorisation limitée au cask permet à Homebrew de lire sa définition ; elle ne modifie ni Gatekeeper ni le MDM. Elle n’est pas ajoutée comme commande exécutée automatiquement par le cask.
