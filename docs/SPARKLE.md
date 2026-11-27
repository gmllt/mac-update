# Applications Sparkle

Mac Updater détecte les applications dans `/Applications` et `~/Applications`, ainsi que dans leurs sous-dossiers directs, et utilise Sparkle pour les recherches et les installations.

## Détection et sélection

Une application est éligible si son bundle contient Sparkle.framework, un flux HTTPS `SUFeedURL`, une clé Ed25519 `SUPublicEDKey` et une version de build. Les liens de bundles, apps App Store, composants sensibles, exclusions de l’utilisateur et Mac Updater lui-même sont écartés. Les applications répertoriées dans les artefacts des casks Homebrew installés sont laissées à Homebrew pour éviter deux chemins de mise à jour.

Les résultats Sparkle utilisent les mêmes sélection, confirmation, journaux et historique que les autres gestionnaires. L’identifiant d’autorisation contient le chemin de l’application pour distinguer deux copies portant le même nom. En CLI, `--allow-applications` inclut les applications Sparkle, sous réserve des exclusions et précontrôles.

## Moteur natif

Le packaging télécharge l’archive officielle Sparkle **2.10.1**, épinglée par SHA-256 dans `scripts/prepare-sparkle.sh`. Le framework et sa licence sont inclus dans `Mac Updater.app`, avec un petit programme Swift/AppKit dans `Contents/Helpers/MacUpdaterSparkle.app`. Aucune installation de runtime ou de serveur n’est nécessaire chez l’utilisateur.

Le programme utilise les API Sparkle `SPUUpdater` et `SPUStandardUserDriver` avec le bundle tiers comme hôte. Le contrôle des versions, de la compatibilité, des archives et des signatures reste réalisé par Sparkle. Mac Updater ne télécharge et ne remplace pas directement les bundles à partir d’un parseur XML maison.

- `--probe <application>` : `checkForUpdateInformation`, sans installation ; JSON de version si une mise à jour compatible est trouvée.
- `--install <application>` : interface standard Sparkle pour confirmer puis effectuer l’installation. L’app concernée peut être fermée et relancée. Les confirmations Sparkle peuvent rester nécessaires même si la CLI Mac Updater utilise `--yes`.
- `--allow-admin` : ajouté seulement si les autorisations administrateur sont activées. Sparkle gère alors ses propres dialogues d’élévation, sans être lancé comme root ni passer dans le terminal sudo de Mac Updater. Sans ce mode, les paquets d’installation et destinations non inscriptibles sont refusés.

Le helper ne déclare un succès d’installation que si le numéro de build sur disque change. Une annulation, une installation différée ou non confirmée ne sont pas présentées comme une installation terminée. La recherche continue après une erreur sur une autre application ; les erreurs sont répercutées dans le bilan.

Les flux construits uniquement par le code de l’application, comparateurs propriétaires ou mécanismes de mise à jour personnalisés ne peuvent pas être reproduits automatiquement. L’implémentation exige un flux statique et une clé Ed25519 ; elle ne prend pas en charge les anciens flux uniquement DSA. Ces cas restent à gérer depuis l’application de l’éditeur.

## Compilation et validation

`./scripts/build-app.sh` prépare le framework, compile le helper ARM64, l’empaquette, signe les bundles de l’intérieur vers l’extérieur et vérifie l’ensemble. Les signatures officielles des composants Sparkle copiés sont conservées. Le test `--self-test` vérifie les sélecteurs des délégués Swift/Objective-C avant de créer les conteneurs.

Tests unitaires : découverte, exclusions, doublons Homebrew, flux non HTTPS, identités par chemin, autorisation et parseur du résultat natif. Une recherche réelle a aussi été exécutée avec `--probe` sur Rectangle, sans installation. Les installations réelles et dialogues d’éditeur n’ont pas été exercés pendant cette validation.

## Références

- https://sparkle-project.org/documentation/api-reference/Classes/SPUUpdater.html
- https://sparkle-project.org/documentation/sparkle-cli/
- https://sparkle-project.org/documentation/security-and-reliability/
- https://github.com/sparkle-project/Sparkle/releases/tag/2.10.1
