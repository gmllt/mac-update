# Autorisations administrateur

## Utilisation

Interface : activer **Paramètres → Autorisations administrateur → Autoriser les demandes sudo pour les applications sélectionnées**. Le dialogue de confirmation signale alors qu’une authentification peut être demandée.

CLI : ajouter explicitement `--allow-sudo`. Le réglage de l’interface n’active pas implicitement sudo dans la CLI. `--yes` confirme les installations, mais ne fournit pas d’autorisation administrateur. Le repli par mot de passe utilise une fenêtre dans la session graphique macOS.

Le processus Mac Updater reste utilisateur. Homebrew n’est jamais lancé avec sudo. Les exclusions sensibles et les autorisations individuelles d’applications s’appliquent avant toute élévation.

## Périmètre

- Casks Homebrew sélectionnés : Homebrew appelle lui-même sudo pour ses sous-opérations privilégiées. Les artefacts `pkg` et `uninstall` deviennent autorisables dans ce mode ; les autres scripts de cask restent soumis au précontrôle existant. Les applications appartenant à root peuvent être traitées seulement si l’utilisateur les a explicitement autorisées et a activé ce mode.
- App Store : seule la commande ciblée `mas upgrade <identifiant numérique>` peut être enveloppée dans `/usr/bin/sudo -- <chemin mas> upgrade <identifiant>`. La version locale de mas indique que cette action exige root. Elle est bloquée si le mode administrateur est désactivé.
- Formulae, NPM, Go, Python, Rust, Cargo, VS Code, Claude et nettoyage : aucune élévation ajoutée. Un échec de permission n’entraîne pas de relance générique de la commande comme root.
- Mode désactivé : `HOMEBREW_NO_SUDO=1` et un askpass qui échoue explicitement pour les opérations Homebrew. Aucun changement de PAM, sudoers, MDM ou des protections macOS.

## Mot de passe et Touch ID

Les opérations autorisées utilisent un pseudo-terminal privé fourni par `/usr/bin/script -q /dev/null <commande> <arguments>`, utilitaire système macOS. Aucun shell intermédiaire n’est ajouté ; le transcript va dans `/dev/null` et les options d’enregistrement des frappes ne sont jamais activées. Le code de sortie de la commande est conservé. Les flux de sortie sont fusionnés dans ce mode interactif ; les recherches JSON continuent d’utiliser le moteur non interactif qui sépare stdout/stderr.

`SUDO_ASKPASS` est retiré de cet environnement et sudo est appelé sans `-A` : le module Apple `pam_tid` désactive explicitement son interface Touch ID en mode askpass. Avec le terminal privé, PAM peut proposer Touch ID s’il est déjà activé et disponible dans la session. L’application ne modifie pas les fichiers PAM pour l’activer et ne simule pas une autorisation root avec LocalAuthentication.

Si sudo demande un mot de passe, un marqueur défini par `SUDO_PROMPT` est reconnu et retiré des journaux, même s’il arrive en plusieurs fragments. Avant d’afficher le champ sécurisé puis avant de transmettre sa valeur, le moteur vérifie qu’un `/usr/bin/sudo` descend de la commande en cours et que l’écho de son terminal est désactivé. Une demande non vérifiable est refusée. Le mot de passe passe uniquement dans le canal d’entrée privé, jamais dans les arguments ou les logs, et n’est enregistré ni sur disque ni dans le Trousseau. Les buffers temporaires sont effacés lorsque possible.

Annuler envoie une interruption au prompt, avant le démarrage de l’action privilégiée. Le dialogue expire après deux minutes. Le compte doit être autorisé par la politique sudo du Mac ; les règles de cache d’authentification restent celles de macOS. Aucun daemon root ou assistant privilégié permanent n’est installé.

## Validation

Tests du périmètre des commandes, des arguments sudo ciblés, des exclusions, des précontrôles d’installateur, du terminal privé, du code de sortie et de l’absence de mot de passe dans la sortie capturée. Le chemin PTY est testé avec un faux prompt et une valeur de test, sans sudo réel. La vérification de compilation n’effectue aucune installation privilégiée. L’authentification macOS réelle doit être vérifiée manuellement avec une mise à jour sélectionnée et autorisée.

Références : aide locale `mas help upgrade`, aide locale `man script`, [module PAM Apple](https://github.com/apple-oss-distributions/pam_modules/blob/main/modules/pam_tid/pam_tid.c), [documentation sudo](https://www.sudo.ws/docs/man/sudo.man/).
