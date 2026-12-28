# Référence des variables du template

Les questions posées par `copier copy` et leurs effets.

Cette page distingue deux familles :

- variables Copier : réponses persistées dans `.copier-answers.yml` et utilisées au rendu du template ;
- variables runtime `AI_CONTEXT_*` : overrides d'exécution lus par les scripts générés, non posés par Copier.

| Variable | Type | Défaut | Effet |
|---|---|---|---|
| `modules` | multiselect | `[]` (projet neuf), les six (projet existant) | Modules ajoutés au noyau : `regles`, `contrats`, `procedures` (demande `contrats`), `relectures` (demande `procedures`), `inter-depots`, `lots` (demande `relectures`). « Projet existant » : les réponses `docs_root` et `agents` sont déjà connues quand la question est posée ; une copie neuve qui les passe toutes deux par `--data` ou `--data-file` reçoit donc aussi les six, sauf à passer `modules` |
| `project_name` | str | — (requis) | Nom injecté dans les shims et `.ai/index.md` |
| `project_description` | str | "" | Description 1 ligne dans l'index |
| `scope_profile` | choice | `fullstack` | Détermine la liste `scopes` (voir profils) |
| `adoption_mode` | choice | `standard` | Module l'enforcement scaffoldé : `lite`, `standard` ou `strict` |
| `vcs_provider` | choice | `git` | Provider source-control pour les checks de delta/freshness : `git`, `tfvc`, `auto` ou `none`. TFVC est couvert end-to-end en test (scaffold + gate de fraîcheur sur pending changes, `tests/unit/test-tfvc-e2e.sh`) ; la validation sur un serveur TFS réel reste une étape mainteneur — voir `docs/upgrading.md` pour l'update d'un workspace TFVC |
| `back_tech` | choice | `none` | Techno du scope back, une seule : `none`, `dotnet`, `go`, `python`. Ajoute `.ai/rules/tech-<techno>.md` et `.ai/rules/stack-auth.md` |
| `front_tech` | choice | `none` | Techno du scope front, une seule : `none`, `react`, `expo`, `flutter`. Ajoute `.ai/rules/tech-<techno>.md` et `.ai/rules/stack-auth.md` |
| `starter_code` | bool | `false` | Posée seulement si `back_tech` ou `front_tech` n'est pas `none`. `true` génère le code de départ une seule fois (voir « Code de départ : `starter_code` ») ; `copier update` ne le réécrit jamais |
| `tech_profile` | choice | `generic` | **Déprécié**, remplacé par `back_tech` et `front_tech`. Posé seulement aux projets qui en portent déjà une valeur ; sert alors de défaut aux deux nouvelles questions. Retrait prévu dans une version majeure ultérieure |
| `commit_language` | choice | `fr` | Langue des commits imposée par les règles |
| `docs_root` | str | `.docs` | Dossier racine de la doc métier (`.docs` ou `docs`) |
| `agents` | multiselect | `[claude, codex]` | Shims / hooks générés |
| `enable_codex_hooks` | bool | `true` | Si `codex` sélectionné : génère `.codex/hooks.json` (hooks Codex natifs — reminder par tour + gate de fraîcheur fin de turn). Par défaut depuis 2026-08-07 (parité restitution Claude/Codex) ; `false` pour l'exclure |
| `enable_copilot_shim` | bool | `false` | Si `copilot` sélectionné : génère `.github/copilot-instructions.md` en plus d'`AGENTS.md` (canal optionnel de consignes spécifiques à Copilot ; les règles communes restent lues nativement depuis `AGENTS.md`) |
| `enable_ci_guard` | bool | `true` | Ajoute `.github/workflows/ai-context-check.yml` |

## Variables runtime `AI_CONTEXT_*`

Ces variables ne sont pas des questions Copier. Elles peuvent être exportées ponctuellement dans le shell ou préfixer une commande pour ajuster le comportement des scripts.

| Variable | Défaut | Surface | Effet |
|---|---|---|---|
| `AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT` | vide | `.ai/scripts/_lib.sh` | Ajoute des extensions à exclure du filtre d'auto-progression structurelle, au format liste séparée par virgules, par exemple `.md,.txt`. |
| `AI_CONTEXT_CONFIG_FILE` | `.ai/config.yml` | `.ai/scripts/_lib.sh` | Force le fichier de configuration lu par `read_config`. |
| `AI_CONTEXT_DEBATE_CLAUDE_ARGS` | vide | `.ai/scripts/_lib.sh`, `aic.sh dev` | Surcharge `debate.claude_args` (arguments passés à `claude` par la revue par débat d'`aic-dev`). Définie mais vide : `--claude-args ""` est transmis et le cockpit ignore alors `AI_DEBATE_CLAUDE_ARGS`. |
| `AI_CONTEXT_DEBATE_CODEX_ARGS` | vide | `.ai/scripts/_lib.sh`, `aic.sh dev` | Surcharge `debate.codex_args`. Définie mais vide : `--codex-args ""` est transmis et le cockpit ignore alors `AI_DEBATE_CODEX_ARGS`. |
| `AI_CONTEXT_DEBATE_COCKPIT` | vide | `.ai/scripts/_lib.sh`, `aic.sh dev` | Surcharge `debate.cockpit_path` (racine du dépôt AI Debate). Définie mais vide : pas de débat ; la sonde et la revue adverse directes restent disponibles. |
| `AI_CONTEXT_DEBUG` | `0` | `_lib.sh`, `features-for-path.sh`, `features-search.sh`, `pre-turn-reminder.sh`, `build-feature-index.sh`, `resume-features.sh` | Active les logs debug des scripts qui l'exposent. |
| `AI_CONTEXT_DEV_UNATTENDED` | absente (option éteinte) | `aic.sh dev`, `aic.sh dev launch`, `aic.sh dev plan`, `aic.sh dev finish` | Allume l'option de chantier autonome d'`aic-dev` (`workflow/aic-dev-chantier-autonome`). Seule la valeur exacte `1` l'allume ; toute autre valeur, vide comprise, la laisse éteinte et `aic.sh dev` l'affiche comme ignorée. Posée par celui qui lance la session, pour une commande ou héritée d'un terminal qui l'exporte. Lue seule dans l'environnement : aucune clé de configuration ne lui correspond, et ni `.ai/project/config.yml`, ni `.ai/config.yml`, ni `AI_CONTEXT_CONFIG_FILE` ne peuvent l'allumer. Allumée, elle autorise `aic.sh dev launch <nom-court> <scope/id>...`, qui annonce le mode, l'identifiant `<AAAA-MM-JJ>-<nom-court>` et la branche de suivi `aic/batch-<identifiant>`, puis vérifie les conditions d'activation sans rien créer, dont la présence de yq v4 (codes : 0 conditions réunies, 2 usage invalide, 3 option éteinte, 4 condition non réunie). Elle autorise aussi `aic.sh dev plan <nom-court> <plan.md>` (`dev-batch.sh`), qui revérifie ces conditions, valide le plan puis crée le dossier du chantier sur sa branche de suivi, la pousse et ouvre sa PR en brouillon (code 5 : blocage pendant la création). Arrêts levés à ce jour : la planification d'un chantier ne demande pas d'accord ; la ronde unique de correction devient une boucle sans plafond (`aic.sh dev round`), et un lot qui ne progresse plus deux rondes de suite part en PR en brouillon avec une preuve « non abouti », que `check-review-evidence.sh` n'accepte qu'option allumée et avec `AIC_PR_DRAFT=1` ; les cas D, le `go` et les passages de relais suivent le classement des situations d'arrêt de `.ai/workflows/dev-chantier.md` (`aic.sh dev base`, `dev complement`, `dev relaunch`, en lecture seule) ; en fin de chantier, `aic.sh dev finish` dépose le compte rendu (`report.md`) sur la branche de suivi et sort sa PR du brouillon par `delivery.pr_update_cmd`, sans accord ; `aic.sh dev report` le montre sans rien écrire. |
| `AI_CONTEXT_DOCS_ROOT` | valeur rendue de `docs_root` (`.docs` par défaut) | `.ai/scripts/_lib.sh`, `check-commit-features.sh` | Override runtime du dossier racine documentaire. Sert notamment à dériver `AI_CONTEXT_FEATURES_DIR`. |
| `AI_CONTEXT_FEATURES_DIR` | `${AI_CONTEXT_DOCS_ROOT}/features` | scripts feature mesh | Override runtime du dossier contenant les fiches features. Utilisé par les checks, l'index, l'audit, la reprise et les rapports. |
| `AI_CONTEXT_FEATURES_STRICT` | `0` | `features-for-path.sh` | Rend l'absence de feature correspondante bloquante sans passer `--strict`. |
| `AI_CONTEXT_FEATURES_TOP_K` | `3` | `features-for-path.sh` | Nombre maximal de fiches injectées après ranking. |
| `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` | `10000` | `features-for-path.sh` | Budget total des extraits de fiches injectés avec `--with-docs`. En mode hook, ramené à la place restante pour que la sortie entière reste sous 9 500 octets (au-delà de 10 000 caractères, Claude Code remplace la sortie d'un hook par un aperçu de 2 Ko). |
| `AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS` | `3000` | `features-for-path.sh` | Budget maximal par fiche injectée avec `--with-docs`. |
| `AI_CONTEXT_FOCUS` | vide | `pre-turn-reminder.sh` | Limite l'inventaire du reminder à un scope et ses voisins, équivalent à `--focus=<scope>`. |
| `AI_CONTEXT_INJECT_FEATURE_DOCS` | `1` | `features-for-path.sh` | Mettre à `0` pour désactiver l'injection des extraits de fiches, même avec un hook qui demande les docs. |
| `AI_CONTEXT_INDEX_BATCH` | `1` | `build-feature-index.sh` | `0` : force le traitement fiche par fiche au lieu de la lecture groupée des frontmatters (yq présent). Sert aux tests d'équivalence ; la sortie est identique. |
| `AI_CONTEXT_LOCK_DIR` | `/tmp/.ai-context-<uid>-index.lock` | `.ai/scripts/_lib.sh` | Override du chemin du verrou utilisé par `with_index_lock`. |
| `AI_CONTEXT_REMINDER_SESSION_DEDUP` | `1` | `pre-turn-reminder.sh` | `1` (défaut) : le rappel par tour part en entier au premier tour de la session puis tous les `context.reminder_full_every` tours (10 par défaut), une ligne courte entre-temps ; `0` : texte complet à chaque tour. Vaut pour Claude et Codex (identité de session lue dans le JSON du hook). Surcharge `context.reminder_session_dedup`. |
| `AI_CONTEXT_RELEVANCE_DISABLED` | `0` | `context-relevance-log.sh` | Mettre à `1` pour désactiver le logging de pertinence contexte. |
| `AI_CONTEXT_RELEVANCE_ROTATION_MB` | `10` | `context-relevance-log.sh` | Taille de rotation du fichier de logs de pertinence, en Mo. |
| `AI_CONTEXT_SCHEMA_FILE` | `.ai/schema/feature.schema.json` | `.ai/scripts/_lib.sh` | Override du schéma utilisé pour lire les enums de validation. |
| `AI_CONTEXT_SHOW_ALL_STATUS` | `0` | `_lib.sh`, `pre-turn-reminder.sh`, `measure-context-size.sh` | Affiche ou mesure aussi les features `done`, `deprecated` et `archived`. |

Les variables `AI_CONTEXT_DOCS_ROOT`, `AI_CONTEXT_FEATURES_DIR` et `AI_CONTEXT_SCHEMA_FILE` sont initialisées par `_lib.sh` et héritées par les scripts qui le sourcent. Les autres variables sont lues directement par les scripts indiqués.

## Configuration de la fraîcheur documentaire

`freshness.shared_exact_policy` est lue par `freshness_shared_exact_policy`
dans `_lib.sh`, via `project_config_has` et `project_config_scalar` :
`.ai/project/config.yml` est prioritaire sur `.ai/config.yml`.

| Clé | Défaut | Valeurs et effet |
|---|---|---|
| `freshness.shared_exact_policy` | `primary` | `primary` : pour des propriétaires exacts ou dossiers ex æquo au rang le plus précis, une fiche ou un worklog tracé suffit par fichier. Chaque autre fiche est signalée sans bloquer, même en `--strict`. `all` : chaque fiche de ce rang doit être tracée ; le cas « une sur deux » bloque en `--strict`. Une valeur déclarée mais illisible, y compris vide, est une erreur explicite, jamais un repli sur le défaut. |

Un dépôt client qui veut garder l'ancienne garantie pose `all` :

```yaml
freshness:
  shared_exact_policy: all
```

En `primary`, le contrôle écrit sur stderr une consigne humaine et une ligne
stable `CO-OWNER-UNTRACED: <fichier> <scope/id>` par fiche non tracée et par fichier.
Les modes staged, worktree, base/head et fiches hors VCS partagent cette règle.
Une fiche unique reste obligatoire, même par glob, dans les deux politiques ;
les globs multiples strictement ex æquo restent non bloquants. Le contrôle
historique par dates de commits ne change pas.

`aic-ship` et la description de PR d'`aic-dev` reprennent ces lignes sous
« Fiches co-propriétaires non tracées, à confirmer ». Si aucune ligne n'est
émise, aucune rubrique ni mention vide n'est écrite.

## Configuration des contrôles de livraison

Les clés suivantes sont optionnelles et se lisent dans `.ai/project/config.yml` en priorité, puis dans `.ai/config.yml`.

| Clé | Défaut | Effet |
|---|---|---|
| `delivery.required_commit_trailers` | liste vide | Préfixes littéraux qui doivent chacun commencer une ligne du message complet reçu par le hook Git `commit-msg`. Une clé absente ou une liste vide ne change rien. Un préfixe contenant `:` doit être mis entre guillemets YAML, par exemple `'Co-Authored-By:'`. |

```yaml
delivery:
  required_commit_trailers:
    - 'Co-Authored-By:'
    - 'Ticket:'
```

## Configuration du développement autonome (`aic-dev`)

Le skill `aic-dev` (`.ai/workflows/dev.md`) peut piloter un cockpit AI Debate externe pour la revue du delta. Tout est project-owned et optionnel : sans `debate.cockpit_path`, ou si son exécutable est introuvable ou incompatible, la sonde appelle directement les candidats `debate.review_<niveau>` et `aic-dev` reste disponible à tous les niveaux. Les anciennes clés d'arguments opaques (`debate.codex_args`, `debate.claude_args`) ne suffisent plus : sans table `debate.review_<niveau>` explicite pour le niveau, la sonde rend le code 40 dès la précondition (avec ou sans `--for-adverse`) et demande cette table, car la revue adverse exige un modèle qualifié ; `aic.sh dev` le signale et propose `en session`. Aucun modèle par défaut ne remplace un modèle qualifié. Clés lues dans `.ai/project/config.yml` (prioritaire) puis `.ai/config.yml`, par la même primitive que `quality.full_test_cmd` (`project_config_scalar` dans `_lib.sh`) ; une variable d'environnement définie l'emporte sur les deux fichiers.

| Clé | Défaut | Variable | Effet |
|---|---|---|---|
| `debate.cockpit_path` | absent | `AI_CONTEXT_DEBATE_COCKPIT` | Racine optionnelle du dépôt AI Debate. Quand `bin/ai-debate` est exécutable, le contrat attendu est `ai-debate-contract 1` (`ai-debate contract-version`) et une revue `risky` utilise le débat si les deux fournisseurs répondent. Sinon, les candidats `debate.review_<niveau>` sont sondés directement puis `adverse-review.sh` est utilisé ; un seul fournisseur suffit et la preuve porte « revue non croisée ». Une table absente avec des arguments historiques opaques rend le code 40 et demande cette table, même avec un cockpit compatible. Chemin absolu recommandé ; `~` développé ; un chemin relatif se lit depuis la racine du dépôt. |
| `debate.codex_args` | absent | `AI_CONTEXT_DEBATE_CODEX_ARGS` | Arguments opaques insérés dans la commande `codex exec` du cockpit, découpés comme par un shell, par exemple un modèle accepté par le compte. **Absent** : rien n'est transmis et le cockpit applique sa propre variable `AI_DEBATE_CODEX_ARGS`. **Défini mais vide** (`codex_args: ""` ou variable vide) : `--codex-args ""` est transmis, ce qui désactive cette variable du cockpit. Ces arguments restent transmis au cockpit pour un fournisseur dont la boucle ne reçoit pas de modèle qualifié, mais ne suffisent plus à aic-dev : configurer `debate.review_<niveau>` pour chaque niveau. |
| `debate.claude_args` | absent | `AI_CONTEXT_DEBATE_CLAUDE_ARGS` | Idem pour `claude` (variable du cockpit : `AI_DEBATE_CLAUDE_ARGS`). |
| `debate.review_trivial` | voir ci-dessous | — | Liste YAML ordonnée de candidats `agent|modèle|effort`. Défaut : `codex|gpt-5.4-mini|low`, puis `claude|sonnet|low`. |
| `debate.review_standard` | voir ci-dessous | — | Défaut : `codex|gpt-5.6-sol|medium`, puis `claude|sonnet|medium`. |
| `debate.review_risky` | voir ci-dessous | — | Défaut : `claude|opus|high`, puis `codex|gpt-6-astra|high`. Une liste ne contient que les fournisseurs disponibles pour l'utilisateur. Sans cockpit, l'autre fournisseur relit via `adverse-review.sh` s'il répond ; sinon le fournisseur retenu est rappelé en contexte neuf. |
| `debate.max_turns` | `10` | — | Budget de tours **par run** (nombre de tours joués un par un par `run --max-turns 1`, étape 5.3 de `dev.md`) ; chaque reprise repart d'un budget plein. Valeur non numérique ou nulle : 10. |
| `debate.max_iterations` | `8` | — | Plafond d'itérations **par discussion** (`new --max-iterations`) : parcours nominal de cinq tours plus une ronde de correction de trois tours, qui reste ainsi dans la même discussion (`add-context`). Entier de 5 à 9999. Valeur illisible (non entière, inférieure à 5, zéro initial, vide) : **erreur, jamais le défaut** ; `aic.sh dev` l'affiche sans bloquer l'orientation ; si le débat `risky` est choisi, l'invalidité fait utiliser la revue adverse. Plafond atteint sans consensus : cas D « budget de tours épuisé ». |
| `debate.timeout_seconds` | `900` | `AI_CONTEXT_DEBATE_TIMEOUT` | Délai par tour (`run --timeout-seconds`), passé à tout `run`, reprises comprises. La sonde directe, qui attend seulement une réponse minimale, est bornée séparément à 120 s. Valeur non numérique ou nulle : 900. |
| `debate.grid_version` | `3` | `AI_CONTEXT_DEBATE_GRID_VERSION` | Version de la grille de décision du cockpit (`new --grid`). Valeur non numérique ou nulle : 3. La v3 du cockpit porte la liste D de `dev.md` ; une grille absente est signalée à l'orientation et fait utiliser la revue adverse avec des modèles qualifiés si le chemin `risky` est retenu ; des arguments historiques seuls sont refusés dès la sonde. |
| `delivery.pr_create_cmd` | absent | — | Commande qui ouvre la PR, exécutée par `bash -c` depuis le worktree du run avec `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE` et `AIC_PR_BODY_FILE`. Le template ne suppose aucun hébergeur : sans cette clé, la branche est poussée, le fichier de description est préparé et l'ouverture reste humaine. |
| `delivery.pr_draft` | absent | — | Déclare que `delivery.pr_create_cmd` sait ouvrir une PR en brouillon : seule la valeur `true` compte, à poser seulement si la commande ouvre la PR en brouillon quand la variable `AIC_PR_DRAFT=1` lui est passée. Condition de lancement d'un chantier autonome (`aic.sh dev launch`, `workflow/aic-dev-chantier-autonome`, décision 27 du cadrage) ; sans effet sur le développement autonome ordinaire. Exemple GitHub : `gh pr create ${AIC_PR_DRAFT:+--draft} …`. |
| `delivery.pr_update_cmd` | absent | — | Commande qui met à jour la description de la PR de suivi d'un chantier autonome et la sort du brouillon, exécutée par `bash -c` depuis la copie de travail de la branche de suivi avec `AIC_PR_BRANCH` (branche de suivi), `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE` (description, au plus 4 000 octets) et `AIC_PR_READY=1`. Appelée une fois, par `aic.sh dev finish` (`workflow/aic-dev-chantier-autonome`, lot 7) ; sans cette clé, le compte rendu est déposé et la mise à jour de la PR devient une action de l'opérateur, inscrite en tête du compte rendu. Facultative, pas une condition de lancement. Exemple GitHub : `gh pr edit "$AIC_PR_BRANCH" --body-file "$AIC_PR_BODY_FILE" && gh pr ready "$AIC_PR_BRANCH"`. |

Exemple pour GitHub, à poser dans `.ai/project/config.yml` (entre guillemets simples) :

```yaml
debate:
  cockpit_path: "/chemin/absolu/vers/ai_debate"
  review_trivial:
    - codex|gpt-5.4-mini|low
    - claude|sonnet|low
  review_standard:
    - codex|gpt-5.6-sol|medium
    - claude|sonnet|medium
  review_risky:
    - claude|opus|high
    - codex|gpt-6-astra|high
  max_turns: 10
  max_iterations: 8
  timeout_seconds: 900
  grid_version: 3
delivery:
  pr_create_cmd: 'gh pr create --base "$AIC_PR_BASE" --head "$AIC_PR_BRANCH" --title "$AIC_PR_TITLE" --body-file "$AIC_PR_BODY_FILE"'
```

`bash .ai/scripts/aic.sh dev` affiche ces valeurs et leur origine, lit la version de contrat du cockpit, et ne lance rien d'autre.

La sonde appelle réellement les candidats dans l'ordre et retient le premier
qui répond ; elle annonce aussi les refus précédents. Un seul agent suffit. Si
le second fournisseur ne répond pas, la relecture rappelle le premier dans un
contexte neuf et la preuve comme la PR portent « revue non croisée ». Seul
« aucun agent disponible » arrête le run avec les remédiations de la sonde.
Quand la liste d'un niveau est absente mais que `debate.codex_args` ou
`debate.claude_args` est posé, la sonde refuse ce niveau en code 40 avec la
remédiation « `configurer debate.review_<niveau>` » : ces arguments opaques ne
qualifient aucun modèle pour la revue adverse. `aic-dev-debate-loop.sh` refuse
de même toute valeur `legacy` en modèle ou en effort (code 2).

Sur un dépôt qui contient du code (champ `code=present` des lignes `BASELINE: skipped`), `aic-dev` exige aussi `quality.full_test_cmd` : sans elle, la proposition dit `en session (raison : commande de suite complète absente)` et `aic.sh dev` le signale (ligne `- non-régression`, déterminée par `check-baseline-regression.sh --plan`, qui n'exécute rien). Un dépôt documentaire garde le comportement antérieur.

## Tests rapides de fin de tour

À poser dans `.ai/project/config.yml`. Sans `fast_test_cmd`, rien ne tourne.

```yaml
quality:
  fast_test_cmd: 'python -m pytest -q'
  fast_test_timeout: 60   # secondes, 90 au plus
```

La commande tourne en fin de tour, sous Git, quand le contenu hors documentation
diffère de la branche par défaut. Un échec bloque la fin de tour une fois par
contenu ; un succès est réutilisé tant que rien ne change. Au-delà du délai, elle
est arrêtée et l'absence de verdict est affichée. `AIC_TEST_GATE=off` coupe ce
contrôle, `AI_CONTEXT_FAST_TEST_CMD` surcharge la commande.

Sous TFVC, cette commande ne se lance jamais et aucun message ne le dit : lancer les tests
à la main avant `tf checkin`.

## Essai réel d'un changement

À poser dans `.ai/project/config.yml`. Sans `try_cmd`, rien n'est demandé.

```yaml
quality:
  try_cmd: 'bin/caisse'   # comment lancer le produit ; les arguments de l'essai suivent
```

`bash .ai/scripts/aic.sh essai total` lance alors `bin/caisse total` et note que ce code a été essayé.
`aic.sh essai --non "<raison>"` note qu'il n'a pas pu l'être. En fin de tour, sous Git, un changement sans trace est
signalé une fois, sans bloquer. `AIC_TRY_GATE=off` coupe la demande, `AI_CONTEXT_TRY_CMD` surcharge la commande.

## Configuration de la recherche documentaire

`context.retrieval.additional_roots` déclare les dossiers documentaires à
interroger après le Feature Mesh et le reste de `docs_root`. Les chemins sont
relatifs au dépôt et peuvent viser des dossiers cachés. Ils restent explicites et
bornés : la racine du dépôt, les globs, les chemins sortants et les liens
symboliques sont refusés.

La clé est optionnelle et vaut `[]` dans la configuration générique. Si elle est
présente dans `.ai/project/config.yml`, sa liste remplace entièrement celle de
`.ai/config.yml` ; une liste vide désactive les racines complémentaires. Si elle
est absente du fichier projet, la valeur générique s'applique. Une forme invalide
produit un résultat `partial` visible, sans fallback silencieux.

Le point d'entrée est :

```bash
bash .ai/scripts/docs-search.sh --json --stage features --term <terme>
bash .ai/scripts/docs-search.sh --json --stage other-docs --term <terme>
```

Le script retourne seulement des extraits bornés et le périmètre effectivement
parcouru dans des fichiers Markdown `.md` et `.mdx`. Codes : `0` avec résultats,
`1` recherche complète vide, `2` erreur fatale, `3` recherche partielle ou
tronquée.

## Mode « fiches hors VCS » — `features.vcs_tracked`

| Clé | Défaut | Fichier | Rôle |
|---|---|---|---|
| `features.vcs_tracked` | `true` | `.ai/project/config.yml` (prioritaire) sinon `.ai/config.yml` | `false` : les gates de fraîcheur lisent les fiches sur disque et non dans le delta VCS. |
| `AI_CONTEXT_FEATURES_VCS_TRACKED` | *(vide)* | `_lib.sh` | Override d'environnement de la clé ci-dessus (tests, diagnostic). |
| `AI_CONTEXT_DOCS_BASELINE_FILE` | `.ai/.docs-baseline.json` | `_lib.sh`, `docs-baseline.sh` | Emplacement de la baseline d'empreintes des docs feature. |

À `false`, ai_context est utilisable dans un dépôt où `.ai/`, `.docs/`, les shims
et les hooks sont exclus par `.git/info/exclude` — jamais par `.gitignore`, qui
révélerait l'outillage au dépôt distant. Une fiche exclue n'étant ni « staged »
ni « pending », le critère « fiche présente dans le delta git » est remplacé par
« empreinte différente de `.ai/.docs-baseline.json` ».

Ce que le mode change, précisément :

- `check-commit-features.sh` sur un `feat:` exige qu'une fiche présente sur
  disque **couvre** (`touches:`) un fichier non-doc stagé, au lieu d'exiger une
  fiche stagée ;
- `check-feature-freshness.sh` (`--staged`, `--worktree`, `--base/--head`) et
  donc `stop-doc-gate.sh` utilisent la baseline ;
- `doctor.sh` affiche le mode et signale une baseline absente.

Entretien de la baseline :

```bash
bash .ai/scripts/docs-baseline.sh --write     # (re)génère
bash .ai/scripts/docs-baseline.sh --changed   # docs modifiées depuis
bash .ai/scripts/docs-baseline.sh --status    # résumé
```

Le hook `post-commit` la resynchronise automatiquement : `git config
core.hooksPath .githooks` est donc requis pour que le mode se tienne à jour.
Baseline absente : les gates considèrent qu'aucune doc n'a bougé — ils restent
mordants plutôt que muets — et affichent le remède.

Limites connues :

- Provider `tfvc` : hors périmètre. La clé n'y a pas d'usage prévu et ne change
  pas le comportement des checks TFVC.
- Profils `adoption_mode=lite` et `vcs_provider=tfvc` : le rendu Copier ne
  contient pas `.githooks/`, donc pas de `post-commit`. La baseline doit y être
  resynchronisée par un autre biais (`docs-baseline.sh --write` après commit,
  ou un hook propre au projet).
- `review-delta.sh`, `pr-report.sh` et `adverse-review.sh` listent le delta de
  code via le provider VCS : en mode hors VCS, les fiches n'apparaissent pas
  dans leurs rapports. Ce sont des rapports, pas des gates — rien n'est bloqué.

## Profils `scope_profile`

| Profil | Scopes |
|---|---|
| `minimal` | core, quality, workflow, product |
| `backend` | core, quality, workflow, product, back, architecture, security, handoff |
| `fullstack` | backend + front |
| `custom` | minimal (tu ajoutes tes scopes à la main après scaffold) |

## Presets techniques : `back_tech` et `front_tech`

Une seule techno par scope. Les deux questions sont indépendantes : un dépôt peut porter un back et un front.

| Question | Valeur | Règles générées |
|---|---|---|
| `back_tech` | `none` | aucune |
| `back_tech` | `dotnet` | `.ai/rules/tech-dotnet.md` |
| `back_tech` | `go` | `.ai/rules/tech-go.md` |
| `back_tech` | `python` | `.ai/rules/tech-python.md` |
| `front_tech` | `none` | aucune |
| `front_tech` | `react` | `.ai/rules/tech-react.md`, `docs/design-system-registry.md`, `docs/atomic-design-map.md` |
| `front_tech` | `expo` | `.ai/rules/tech-expo.md`, `docs/design-system-registry.md`, `docs/atomic-design-map.md` |
| `front_tech` | `flutter` | `.ai/rules/tech-flutter.md`, `docs/design-system-registry.md`, `docs/atomic-design-map.md` |

Règles ajoutées par combinaison :

- dès qu'une techno est choisie : `.ai/rules/stack-auth.md`, le protocole d'authentification que le back implémente et auquel le front se branche ;
- `back_tech=dotnet` avec `front_tech=react` : `.ai/rules/stack-fullstack-dotnet-react.md`, le contrat back/front de cette paire.

Chaque question est posée quand le profil de scopes porte le scope (`backend`, `fullstack`) ou peut le porter (`custom`), quand l'ancien `tech_profile` impliquait cette techno, ou quand une valeur est fournie par `--data`.

### Socle commun des presets

Tout fichier `tech-*.md` suit les mêmes dix sections, dans cet ordre : Stack déclarée, Architecture, Structure des dossiers, Modularité, Réutilisabilité, Maintenabilité, Sécurité, Performance, Interdits explicites, Quality gate. `tests/unit/test-tech-stack-presets.sh` refuse un preset qui en omet une. Ajouter une techno : voir `CONTRIBUTING.md`, « Ajouter un preset technique ».

## Code de départ : `starter_code`

Avec `starter_code=true` (posée dès qu'une techno est choisie, défaut `false`), `copier copy` génère une arborescence fixe :

| Chemin | Quand | Rôle |
|---|---|---|
| `apps/api/` | `back_tech` choisi | back de la techno ; `apps/api/openapi.yaml` (contrat OpenAPI 3.1) est aussi rendu, seul, quand seul un front est choisi |
| `apps/web/` | `front_tech=react` | front web |
| `apps/mobile/` | `front_tech=expo` ou `flutter` | front mobile |
| `packages/api-client/` | un front choisi | client généré depuis `apps/api/openapi.yaml` (`make gen-client`) |
| `infra/` | toujours | `compose.yaml` : PostgreSQL et fournisseur d'identité de développement, données d'essai, valeurs `dev-only-` |
| `Makefile`, `starter.mk`, `.env.example`, `.gitignore`, `docs/starter.md` | toujours | point d'entrée (`Makefile` inclut `starter.mk` : `make dev`, `make check`, `make lint`, `test`, `build`, `audit`, `migrate`, `gen-client`, `remove-example`), variables de développement, documentation ; services Docker propres au projet (nom du dossier ou `COMPOSE_PROJECT_NAME`) |
| `.github/workflows/app-ci.yml`, `.github/dependabot.yml` | Git et CI activés | contrôle, tests, construction, audit, dérive du contrat, détection de secrets ; mises à jour de dépendances |
| fiches `starter-platform`, `starter-back`, `starter-front` | toujours / selon la techno | `touches` sur ces chemins (scope `back` ou `front` quand le profil le porte, sinon `core`) |

Le projet reçoit aussi `quality.full_test_cmd: "make -f starter.mk check"` dans `.ai/config.yml` (la suite de `make check`, exécutée même si le projet a gardé son propre `Makefile`), cité par `.ai/quality/QUALITY_GATE.md`, et les règles `back.md`, `front.md` et Cursor ciblent ces chemins.

**Généré une seule fois.** Dès la génération, `.copier-answers.yml` porte `starter_code_generated: true` (à ne pas retirer) : `copier update` ne réécrit plus ces chemins, ne recrée pas un fichier supprimé et ne produit aucun `.rej` dessus. Un projet sans code qui active `starter_code` à l'update (`copier update --data starter_code=true`) le reçoit ; un fichier que le projet possède déjà (son propre `Makefile`, par exemple) est conservé : ajouter alors `include starter.mk` au `Makefile` et `.env`, `.env.*`, `!.env.example` au `.gitignore` (signalé par Copier ; `make check` refuse tant que `.env` n'est pas ignoré par git). Repasser `starter_code` à `false` ne retire rien. Copier 9.14.3 minimum.

### `tech_profile` (déprécié)

| Ancienne valeur | Équivalent |
|---|---|
| `generic` | `back_tech=none`, `front_tech=none` |
| `dotnet-clean-cqrs` | `back_tech=dotnet` |
| `react-next` | `front_tech=react` |
| `fullstack-dotnet-react` | `back_tech=dotnet`, `front_tech=react` |

Un projet existant n'a rien à faire : sa réponse `tech_profile` reste stockée et fournit le défaut des deux nouvelles questions à chaque `copier update`. Une réponse explicite à `back_tech` ou `front_tech` l'emporte.

## Agents disponibles

| Agent | Fichiers générés |
|---|---|
| `claude` | `CLAUDE.md`, `.claude/settings.json`, `.claude/skills/aic-*` |
| `codex` | `AGENTS.md` (toujours généré) + `.agents/skills/aic-*` si `codex` est sélectionné |
| `cursor` | `.cursor/rules/back.mdc` / `front.mdc` scopés par globs, si les scopes existent (sinon rien — AGENTS.md est lu nativement) |
| `copilot` | `.github/copilot-instructions.md` seulement si `enable_copilot_shim=true` (sinon rien — le coding agent et Code Review lisent `AGENTS.md` nativement ; le fichier opt-in ajoute des consignes spécifiques à Copilot) |

`gemini` est **déprécié** en v1.0 : aucun usage constaté (Gemini CLI grand public
arrêté par Google le 2026-06-18) et plus aucun artefact généré. La valeur reste
volontairement dans `choices` — la retirer ferait réinitialiser la réponse `agents`
entière au défaut chez un consommateur existant (vérifié). Retrait prévu dans une version majeure ultérieure.
Après `copier update`, un `GEMINI.md` pré-v1.0 est supprimé automatiquement.

`AGENTS.md` est toujours généré : c'est l'entrée canonique cross-agent (standard émergent).

## Fichiers toujours générés

- `AGENTS.md`
- `.ai/index.md`
- `.ai/OWNERSHIP.md`
- `.ai/reminder.md`
- `.ai/context-ignore.md`
- `.ai/quality/QUALITY_GATE.md`
- `.ai/rules/core.md`, `quality.md`, `workflow.md`, `product.md` (scopes minimum)
- `.ai/scripts/pre-turn-reminder.sh`, `docs-search.sh`, `check-shims.sh`, `check-ai-references.sh`, `check-feature-docs.sh`
- `.ai/templates/project-overlay/README.md` (exemple, pas un overlay actif)
- `README_AI_CONTEXT.md`
- `{{docs_root}}/.gitkeep`
- `.copier-answers.yml` (tracking du template appliqué ; doit être versionné pour permettre `copier update`)

## Clés `context.*` de coût de session

Lues par `pre-turn-reminder.sh` (hook `UserPromptSubmit`), dans `.ai/config.yml` :

| Clé | Défaut | Effet |
|---|---|---|
| `context.session_warn_tokens` | `250000` | Taille de contexte au-delà de laquelle le rappel ajoute une ligne invitant à passer le relais à une session neuve, puis à chaque palier de 50 000 jetons. `0` désactive. Lecture bornée aux 300 dernières lignes du journal de session. |
| `context.prompt_candidates` | `3` | Nombre de fiches proches de la demande ajoutées au rappel, de `0` (désactivé) à `9`. Trouvées par les mots du message (au moins deux), classées par rareté des mots, citées une seule fois par session. Rien n'est ajouté quand aucune fiche n'est assez proche. |
| `context.reminder_session_dedup` | `true` | Dédup du rappel par tour (voir `AI_CONTEXT_REMINDER_SESSION_DEDUP`). Active par défaut depuis l'arbitrage du 2026-11-22 ; `false` rétablit le texte complet à chaque tour. |
| `context.reminder_full_every` | `10` | Période de réinjection du texte complet quand la dédup est active. |
