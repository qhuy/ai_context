# Workflow — aic-dev

**Goal** : mener une fiche cadrée de `spec` ou `implement` jusqu'à une PR ouverte, sans arrêt humain : plan, implémentation, gate, revue proportionnée au risque du delta (débat AI Debate arbitré par une grille, une passe adverse ou une relecture en session), puis commit, push et PR. Une liste fermée de cas (D) rend la main sans rien commiter ni pousser : le travail reste dans le worktree et un dossier de décision est écrit dans `.docs/features/<scope>/<id>/decision-requise.md`.

**Role** : Exécutant autonome borné. L'agent déroule les procédures existantes (`dev-plan`, `quality-gate`, `aic-ship`) dans un worktree dédié ; il ne décide jamais un cas D, ne merge jamais, ne pousse jamais sur la branche d'intégration.

Cadrage de référence : fiche `workflow/aic-dev-skill` (ce dépôt). La grille de décision (critères A–D, liste D) vit dans le cockpit AI Debate, `.ai-debate/grids/v<debate.grid_version>.md` (défaut v3) : la lire là, ne pas la recopier ici ni dans les discussions.

## INPUT

- `<scope>/<id>` d'une fiche (`.docs/features/<scope>/<id>.md`), ou un lot de fiches (voir « Lot »).
- `--resume <scope/id>` : reprise d'un run arrêté (voir « Reprise »).
- Déclenchement : un `go` sur une proposition qui porte `Exécution : aic-dev` (`.ai/agent/initiative-contract.md`, « Proposer un lot »). Jamais un mot-clé détecté, jamais sans proposition préalable. Sans fiche cadrée : STOP, rediriger vers `aic-frame`.

## CONFIGURATION

Lue par `bash .ai/scripts/aic.sh dev` (affichage seul, rien n'est lancé). Précédence : variable d'environnement, puis `.ai/project/config.yml`, puis `.ai/config.yml`.

| Clé | Variable | Rôle |
|---|---|---|
| `debate.cockpit_path` | `AI_CONTEXT_DEBATE_COCKPIT` | racine du dépôt AI Debate (`bin/ai-debate`) ; absent ou vide : pas de débat (un delta `risky` reste en session) |
| `debate.codex_args` | `AI_CONTEXT_DEBATE_CODEX_ARGS` | arguments opaques passés à `codex` (ex. choix du modèle accepté par le compte) |
| `debate.claude_args` | `AI_CONTEXT_DEBATE_CLAUDE_ARGS` | idem pour `claude` |
| `debate.max_turns` | — | budget de tours **par run** (nombre de tours que joue la boucle de l'étape 5.3, chacun par `run --max-turns 1`), défaut 10 ; chaque reprise a son propre budget |
| `debate.max_iterations` | — | plafond d'itérations **par discussion** (`new --max-iterations`), défaut 8 (parcours nominal de cinq tours plus une ronde de correction de trois tours) ; entier de 5 à 9999 ; valeur illisible (non entière, inférieure à 5, zéro initial, vide) : erreur, jamais le défaut (`debate_max_iterations` rend un code non nul et `aic.sh dev` fait proposer la session) ; l'atteindre sans consensus est le cas D « budget de tours épuisé » |
| `debate.timeout_seconds` | `AI_CONTEXT_DEBATE_TIMEOUT` | délai par tour, défaut 900, passé à **tout** `run` (`--timeout-seconds`), reprises comprises ; le délai par défaut du cockpit (120 s) est trop court pour un vrai tour de revue |
| `debate.grid_version` | `AI_CONTEXT_DEBATE_GRID_VERSION` | version de la grille de décision (`new --grid`), défaut 3 (la v3 du cockpit porte la liste D de cette procédure ; un cockpit sans `grids/v3.md` fait tomber la précondition 4) |
| `quality.full_test_cmd` | `AI_CONTEXT_FULL_TEST_CMD` | commande de la suite complète (non-régression, `check-baseline-regression.sh`) ; exigée sur un dépôt qui contient du code (précondition 8) |
| `delivery.pr_create_cmd` | — | commande qui ouvre la PR (voir étape 7) ; absente : pas de PR automatique |

Clés de revue, lues par `.ai/scripts/review-level.sh` (non affichées par `aic.sh dev`), project-owned (`.ai/project/config.yml`, puis `.ai/config.yml`) : `review.risky_paths` (liste de globs, un `- motif` par ligne, qui rendent un delta `risky`), `review.trivial_max_lines` (entier, défaut 40 : volume maximal d'un delta trivial) et `review.min_level` (`trivial`, `standard` ou `risky` : plancher du projet). Ces clés ne font que durcir la revue ou régler le seuil du trivial ; aucun agent ne peut abaisser le niveau calculé.

**Tous les extraits de cette procédure sont du bash** : les exécuter sous `bash` (script ou `bash -c '…'`), jamais collés tels quels dans zsh, le shell de l'agent pouvant en être un (une variable non citée n'y est pas découpée en mots, les tableaux s'y indicent autrement).

La sonde (précondition 5) ne mesure pas un vrai tour : verte en quelques secondes, elle n'empêche pas un tour réel de dépasser un délai trop court. D'où `debate.timeout_seconds`, passé à chaque `run`.

Lire les valeurs en shell, depuis la racine du dépôt (chaque appel shell est indépendant : recharger ce bloc à chaque fois, ou garder le résultat dans le fichier d'état du run) :

```bash
. .ai/scripts/_lib.sh
COCKPIT="$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT .)"
CODEX_ARGS="$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS .)"
CLAUDE_ARGS="$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS .)"
AGENT_ARGS=()   # absent : rien n'est passé ; défini, même vide : l'option est passée telle quelle
if project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS .; then AGENT_ARGS+=(--codex-args "$CODEX_ARGS"); fi
if project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS .; then AGENT_ARGS+=(--claude-args "$CLAUDE_ARGS"); fi
MAX_TURNS="$(debate_max_turns .)"
MAX_ITERATIONS="$(debate_max_iterations .)" || MAX_ITERATIONS=""   # illisible : vide, jamais le défaut (précondition 4)
TIMEOUT="$(debate_timeout_seconds .)"
GRID="$(debate_grid_version .)"
PR_CMD="$(project_config_scalar delivery pr_create_cmd "" .)"
```

`COCKPIT` commençant par `~` est développé, un chemin relatif se lit depuis la racine du dépôt (préférer un chemin absolu). Toute commande `ai-debate` s'exécute **depuis le cockpit** : `(cd "$COCKPIT" && bin/ai-debate …)`, car il écrit ses discussions dans son propre dépôt. Les arguments d'agent se transmettent par `"${AGENT_ARGS[@]+"${AGENT_ARGS[@]}"}"` (valable en bash 3.2 sous `set -u`). On distingue **absent** et **explicitement vide** : clé ou variable absente, rien n'est passé et le cockpit applique ses propres variables `AI_DEBATE_CODEX_ARGS` / `AI_DEBATE_CLAUDE_ARGS` ; clé ou variable définie mais vide, `--codex-args ""` / `--claude-args ""` est passé et le cockpit désactive alors ces variables (opt-out voulu).

Fichier d'état du run (hors worktree, pour la reprise et pour passer les valeurs d'un appel shell à l'autre) : `<repo>.worktrees/aic-<scope>-<id>.run`, une ligne `clé=valeur` par information : `step`, `round` (`0`, puis `1` dès que la ronde de correction du run est engagée), `discussion` (la même avant et après une ronde de correction dans la discussion), `deposit_before_turn` (tour du dernier dépôt `add-context`, absent sinon), `fingerprint` (empreinte du delta dont la discussion porte les preuves : celle du delta corrigé seulement une fois le dépôt fait), `pending_fingerprint` (empreinte d'un delta corrigé pas encore déposé), `prev_outcome` (issue lue avant le dernier tour joué), `base`, `level`, `conventions` (règles techno lues au plan, étape 2). À côté, le dossier `<repo>.worktrees/aic-<scope>-<id>.run.d/` (créé au besoin) reçoit tout ce qu'un arrêt en cas D doit conserver (dossier de décision, état de blocage) : **hors du dépôt**, pour que l'arrêt ne modifie aucun fichier suivi et que l'empreinte du delta reste celle de la discussion en cours. Le worklog de la fiche reste le journal durable des étapes abouties.

## PRÉCONDITIONS

Toutes doivent tenir avant de proposer ou de lancer `aic-dev`. Une seule fausse : la ligne devient `Exécution : en session (raison : <la précondition>)`, et rien ne démarre.

1. Dépôt git, avec un mécanisme de PR possible (TFVC, `none` : refus, proposer la session).
2. Fiche : `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` vert (`--strict` exige les sections que `doc.level` et `doc.requires` imposent : au minimum `Comportement attendu`, `Contrats` et `Validation`, plus les sections conditionnelles quand `doc.level` vaut `full` ou qu'un module est requis, et aucun placeholder) ; `progress.phase` ∈ `spec`, `implement` ; un seul scope primaire.
3. Fiche présente dans la base d'intégration : `git cat-file -e origin/<base>:.docs/features/<scope>/<id>.md` (la base est celle que la proposition annonce, sinon `origin/HEAD`). Une fiche seulement locale n'existerait pas dans le worktree.

   Les points 2 et 3 se vérifient dans un **worktree jetable créé depuis `origin/<base>`** (`git fetch origin`, puis `git worktree add --detach "$TMPCHECK" "origin/<base>"`, supprimé ensuite), jamais dans le checkout principal : il peut être en retard sur la base, en avance ou porter le travail d'un autre.
4. Cockpit joignable (exigé quand la revue annoncée est `risky` ; à l'étape 5, un delta qui se révèle `risky` l'exige aussi, sinon cas D) : `$COCKPIT/bin/ai-debate` exécutable, `ai-debate contract-version` = `ai-debate-contract 1` exactement (autre version : refus), `$COCKPIT/.ai-debate/grids/v$GRID.md` présent, et `debate.max_iterations` lisible (`debate_max_iterations .` rend 0 ; sinon `Exécution : en session (raison : debate.max_iterations illisible)`). La grille v3 et `new --max-iterations` / `add-context` arrivent dans le même contrat du cockpit (`ai-debate-contract 1`, clés `iteration` et `max_iterations` de `status --json`).
5. Sonde verte (mêmes conditions que le point 4) avec les arguments d'agent configurés : `(cd "$COCKPIT" && bin/ai-debate run 0000 --probe-only --allow-real-agents "${AGENT_ARGS[@]+"${AGENT_ARGS[@]}"}")`, code 0 (`PROBE claude: ok` et `PROBE codex: ok`). `command -v` ne prouve rien : un CLI présent peut répondre 401. Code 40 : la ligne `PROBE` donne la remédiation à relayer.
6. Aucun cas D connu d'avance (voir « Cas D »).
7. La branche `aic/<scope>-<id>` n'existe pas encore (sinon c'est une reprise).
8. Non-régression configurée sur un dépôt qui contient du code. Dans le même worktree jetable que les points 2 et 3 : `bash .ai/scripts/check-baseline-regression.sh --plan --base=origin/<base>` (rien n'est exécuté ; la base est celle de la proposition, jamais devinée : sans elle le script ne cherche que `origin/HEAD`, `main` et `master`). `BASELINE: planned` : tenue. `BASELINE: skipped … code=absent` : dépôt documentaire, tenue, comportement antérieur (la non-régression non vérifiée est dite dans la PR). `BASELINE: skipped` avec `code=present` ou `code=unknown` : fausse ; la ligne devient `Exécution : en session (raison : commande de suite complète absente)` pour `reason=quality.full_test_cmd-absent`, `en session (raison : non-régression non vérifiable, <raison>)` pour toute autre raison. `bash .ai/scripts/aic.sh dev` affiche le même contrôle (ligne « non-régression ») pour la base trouvée par défaut (`origin/HEAD`, `main`, `master`) : c'est une orientation ; sur une autre base d'intégration, la précondition lancée avec `--base` fait foi.

   **Dépôt qui contient du code** (`repo_code_presence` de `.ai/scripts/_lib.sh`, champ `code=` de toute ligne `BASELINE: skipped`) : au moins un fichier versionné (`git ls-files`) est dans le périmètre `coverage` du dépôt (racines, extensions et dossiers exclus, `.ai/project/config.yml` puis `.ai/config.yml`), ou porte une extension de code de ce périmètre hors des dossiers exclus, des dossiers cachés de premier niveau (outillage d'agent et de CI : `.ai/`, `.claude/`, `.agents/`, `.github/`…) et de la racine documentaire. `code=unknown` (provider non git, liste illisible) vaut `present` : jamais un dépôt documentaire par défaut.

## NIVEAU DE REVUE

Le plancher est commun à tout run : aucun `GO` sans une preuve de revue liée à l'empreinte exacte du delta. Sa profondeur suit le risque, calculé par `bash .ai/scripts/review-level.sh` à partir du delta (mêmes modes que `delta-fingerprint.sh`) :

| Niveau | Quand | Revue exigée | `source` de la preuve admise |
|---|---|---|---|
| `trivial` | uniquement de la documentation, petit volume, aucun signal de risque | relecture en session | `session`, `adverse-review`, `ai-debate` |
| `standard` | tout le reste sans signal de risque, consignes d'agent comprises (`.ai/rules/**`, `.ai/agent/**`, shims : jamais de la documentation) | une passe `adverse-review.sh`, sans débat | `adverse-review`, `ai-debate` |
| `risky` | un seul signal de risque (outillage d'un GO ou d'un push : scripts de gate, `delta-fingerprint`, `review-level`, `adverse-review`, `dev.md`, skills `aic-ship` et `aic-dev` ; hooks, authentification, droits, chiffrement, secrets, migration, contrat déclaré par une fiche couvrante, `review.risky_paths`) | débat AI Debate arbitré par la grille | `ai-debate` |

- **Annonce.** La ligne `Exécution :` d'une proposition porte `revue <niveau> (raisons)`. Avant tout delta, le niveau est estimé depuis les `touches` de la fiche et les signaux ci-dessus, et la ligne le dit (« estimé ») ; l'étape 5 le calcule sur le delta réel.
- **Jamais abaissé.** Le niveau calculé à l'étape 5 fait foi. Il peut dépasser l'annonce (le rapport le dit) ; aucun agent ne le descend, ni sous le calcul ni sous un niveau déjà exigé dans ce run : tout recalcul après une ronde de correction passe `--min-level=<niveau déjà exigé>`. Un humain peut le relever (`--min-level`, `review.min_level`).
- **Même contrôle partout.** `check-review-evidence.sh` recalcule le niveau et refuse (`insufficient`) une preuve dont la `source` ou le `level:` ne couvre pas le delta ; une preuve sans `level:` vaut `trivial`.

## DÉROULÉ

Une étape non terminée n'est jamais sautée. Après chaque étape, mettre `step` à jour dans le fichier d'état. L'agent auteur (`AUTHOR`) est celui qui exécute cette procédure : `claude` sous Claude Code, `codex` sous Codex ; le reviewer est l'autre.

### 1. Worktree et branche

```bash
git fetch origin
git worktree add --no-track -b "aic/<scope>-<id>" "../<repo>.worktrees/aic-<scope>-<id>" "origin/<base>"
```

`--no-track` : sans lui, la branche suivrait `origin/<base>` et un `git push` sans argument viserait la base.

Convention de `.ai/rules/workflow.md` (« Isolation des tâches concurrentes ») : une vraie branche `aic/<scope>-<id>`, jamais le checkout partagé. Travailler ensuite **uniquement** dans ce worktree (`WT`). Figer la base : `BASE_SHA="$(git -C "$WT" rev-parse HEAD)"` (le SHA de la branche d'intégration au départ). Le noter dans le fichier d'état et dans la première entrée de worklog de la fiche : il sert à la reprise et à `decision-requise.md`. **Aucun commit n'est fait sur la branche avant l'étape 7** : tout le travail vit dans le worktree et son index.

### 2. Plan

Exécuter `.ai/workflows/dev-plan.md` sur la fiche (plan seulement). Avant d'implémenter, pour **chaque chemin** des `touches` de la fiche et du plan : `bash .ai/scripts/features-for-path.sh <chemin> --with-docs`, puis lire les `Invariants` des fiches voisines (couvrantes ou liées par `depends_on`) ; un invariant que le plan contredirait : cas D. **Référentiel de conventions** : lister les règles techno présentes du dépôt, depuis le worktree et sous bash, `ls .ai/rules/back.md .ai/rules/front.md .ai/rules/architecture.md .ai/rules/security.md .ai/rules/tech-*.md .ai/rules/stack-*.md 2>/dev/null` (un motif sans correspondance est seulement signalé sur stderr), les lire avant de planifier et les appliquer au plan (couches, nommage, erreurs, tests). Noter la liste des chemins, vide comprise, dans le fichier d'état (`conventions=`) et dans l'entrée de worklog du plan : c'est la liste nommée au débat (étape 5), la même pour le producteur et le juge. Rien n'en est recopié dans cette procédure ni dans une discussion : des chemins seulement. Écrire le plan résumé (surfaces, ordre, contrats traversants, conventions appliquées, checks par étape) dans une entrée de worklog de la fiche. Un `BLOQUER`, un passage cross-scope (bloc HANDOFF) ou un contrat traversant inconnu : cas D (étape 8), avant toute écriture de code.

### 3. Implémentation

- **Tests dérivés de la fiche, avant le code** : traduire chaque comportement de la section `Comportement attendu` et chaque contrôle de la section `Validation` en tests automatisés, au niveau que la techno du dépôt permet (unitaire, intégration, contrat) et selon les conventions de l'étape 2 ; les lancer **avant** d'implémenter et constater qu'ils échouent pour la raison attendue (sortie conservée hors du dépôt, `$TMP/derived-tests-red.txt`, commande et code de sortie compris) ; puis implémenter jusqu'au vert. Un comportement que la techno ne permet pas de tester (documentation, procédure, interface sans harnais de test) est déclaré « non couvert » avec sa raison, jamais passé sous silence. Tenir la **table de couverture de la fiche** (un comportement par ligne : le test qui le couvre, `fichier::nom`, ou « non couvert : raison ») dans l'entrée de worklog de l'implémentation ; le producteur la joint au débat (étape 5), et la grille s'appuie sur elle (contrôle A6.2 : comportements que la suite n'exerce pas).
- Suivre la fiche : comportement attendu, contrats, non-goals. Appliquer `.ai/rules/utility-reuse.md` avant toute mécanique générique.
- Tests proportionnés au risque, selon la section `Validation` de la fiche (les tests dérivés en sont le plancher).
- **Doc d'abord, revue ensuite** : avant de figer l'empreinte (étape 5), la fiche est complète et à jour (`touches`, `Décisions`, `progress.phase: review`, `progress.blockers: []`, `resume_hint` sans URL de PR) ; toute modification de la fiche après la revue la périmerait. Seul le worklog échappe à l'empreinte. Contrôles : `check-feature-docs.sh --strict <scope/id>` et `check-feature-freshness.sh --worktree --strict` (le `--staged --strict` de l'étape 4 est le contrôle réel, celui du commit). Si une fiche a changé de statut (ou une fiche a été ajoutée), régénérer les index Markdown avant l'empreinte : `bash .ai/scripts/aic.sh migrate okf-indexes --apply` (ils sont dans le delta).
- Aucun commit à ce stade : le delta relu est l'index du worktree, ce que `aic-ship` vérifie ensuite (`--staged`).
- Tout besoin d'un cas D (risk ledger coché, contrat partagé ou public à changer sans que la fiche le demande, choix produit, dépendance ou paquet nouveau que la fiche ne prévoit pas) : arrêt, étape 8.

### 4. Gate et non-régression

1. Indexer le travail (`git -C "$WT" add -A`), puis `.ai/workflows/quality-gate.md` avec `<scope/id>` (phases 1 à 3) **et** `bash .ai/scripts/check-feature-freshness.sh --staged --strict` : c'est ce que le commit exigera, et chaque fiche couvrante listée doit être tracée (fiche voisine comprise) ; `--worktree` seul ne les voit pas. La phase 3 bis, preuve de revue, répond `missing` à ce stade : normal, elle est rejouée à l'étape 7. **Rejouer la gate dès que la fiche (hors worklog) change** entre la gate et le débat. Une correction qui ne touche que des worklogs (exclus de l'empreinte) s'applique sans nouvelle revue.
2. `bash .ai/scripts/check-baseline-regression.sh --base=origin/<base>` (la première fois ; ensuite avec `--reuse` en plus, qui rend le résultat mémorisé tant que l'empreinte du delta, la commande de suite, HEAD et la base sont identiques : la suite complète n'est pas rejouée sur un delta inchangé ; la sortie porte alors `reused=<horodatage>` ; **Exception « fiches ignorées »** : quand le dossier des fiches est ignoré par git (fiches hors VCS, même si certaines y sont suivies par ajout forcé), rien n'est mémorisé ni réutilisé, la suite complète tourne à chaque appel et la ligne ne porte jamais `reused=`). `ok` ou `preexisting` (nommer le rouge hérité pour la PR) : continuer. `skipped` : selon le champ `code=` de la ligne ; `code=absent` (dépôt documentaire) : continuer en retenant « non-régression non vérifiée » avec sa raison, à écrire dans la PR ; `code=present` ou `code=unknown` : cas D « non-régression non vérifiable sur un dépôt qui contient du code », jamais une note tolérée dans la PR. `regression` ou `inconclusive` : corriger puis rejouer (voir « Ronde de correction »), sinon cas D.
3. Gate non verte : corriger puis rejouer, une fois ; encore rouge : cas D « échecs répétés ». Conserver les sorties pour la PR (commandes et périmètre).

### 5. Niveau puis revue

1. Indexer le delta voulu : `git -C "$WT" add -A` après `git -C "$WT" status --short` (vérifier qu'il ne contient que le travail attendu).
2. Empreinte : `FP="$(bash .ai/scripts/delta-fingerprint.sh --staged)"` depuis le worktree. `DELTA: empty` ou `DELTA: error` : arrêt, cas D. Noter `FP` dans le fichier d'état.
3. Niveau : `bash .ai/scripts/review-level.sh --staged` depuis le worktree, avec `--min-level=<niveau déjà exigé dans ce run>` s'il y en a un (après une ronde de correction). `REVIEW_LEVEL: error` : arrêt, cas D. Noter `level` dans le fichier d'état et le rapporter (un niveau supérieur à l'annonce est dit tel quel). Puis, selon le niveau :
   - `risky` : le débat (sous-étapes « Débat » ci-dessous), étapes 6 et 7 inchangées ;
   - `standard` : une passe adverse, sans débat. Depuis le worktree : `bash .ai/scripts/adverse-review.sh --adverse=<l'autre agent que AUTHOR> --staged --out="$TMP/export/proof.md"` (hors du dépôt : la preuve est scannée puis copiée au point 7.2). `ADVERSE_REVIEW: ok` avec `verdict=go` ou `go avec réserves` : lire la revue, vérifier chaque constat contre le code, puis étape 7 (la preuve écrite par le script est la preuve, son en-tête porte `level:` ; elle est dans `$TMP/export/proof.md` ; `integrite=modifiee` ou un delta changé : cas D) ; `verdict=blocked` : constats prouvés corrigeables, ronde de correction, sinon cas D ; `ADVERSE_REVIEW: fallback` (adverse absent, délai, sortie inexploitable) : jamais une preuve, cas D ;
   - `trivial` : relecture en session par `AUTHOR` du delta indexé, notée en fichier de preuve `$TMP/export/proof.md` (hors du dépôt, copié au point 7.2) : en-tête `delta: <FP>`, `base: <BASE_SHA>`, `head: HEAD`, `reviewer: <AUTHOR>`, `verdict: go|go avec réserves|blocked`, `source: session`, `level: trivial` (les sept champs du contrat de `check-review-evidence.sh` ; `mode:` toléré, non prescrit), puis ce qui a été relu et ce qui a été constaté (jamais vide). `blocked` : correction puis nouvelle relecture ; ensuite étape 7 (sans 7.2).

#### Débat (niveau `risky`)

Le delta indexé et l'empreinte `FP` sont acquis (points 1 et 2).

1. Générer, **hors du worktree** (répertoire temporaire), deux fichiers :
   - `question.md` : la fiche (chemin) ; le delta relu (index du worktree, empreinte `FP`, plage `BASE_SHA...HEAD`) ; la grille (`.ai-debate/grids/v$GRID.md`, version `$GRID`) ; la consigne A6, « régressions hors cadrage » : *qu'est-ce qui a changé que la fiche ne demande pas, et qui d'autre lit ce que le delta a touché ? Pour chaque fichier hors du `touches` de la fiche et chaque structure partagée modifiée, énumérer les lecteurs et vérifier chacun* ; la règle que le delta est figé pendant un tour (un défaut prouvé est une objection ; l'orchestrateur le corrige après le renvoi du juge et dépose les sorties rejouées dans la même discussion, « Ronde de correction ») ; l'interdiction de recopier la moindre valeur de secret ; le **référentiel de conventions** : la liste `conventions=` du fichier d'état (chemins lisibles dans la source, liste vide dite telle quelle) avec la consigne « producteur, reviewer et juge lisent ces mêmes fichiers dans le worktree, en lecture seule, et jugent la cohérence avec l'existant (B9) contre eux ; aucun n'est recopié dans la discussion » ; et **la phrase** : « les sorties des contrôles de gate et le résultat de non-régression sont joints dans `context.md` ; vous n'avez pas à les rejouer (vous n'avez accès à aucune commande) : jugez-les comme des preuves produites par l'orchestrateur ».
   - `context.md` : **toujours** (1) la sortie brute des contrôles de gate de l'étape 4 (phases 1 à 3 et `check-feature-freshness.sh --staged --strict`, sorties complètes et non résumées), (2) le résultat de `check-baseline-regression.sh` avec la règle de lecture « la base n'est rejouée que si la branche est rouge : un test vert sur la branche ne peut pas être une régression » (une ligne `reused=` est une exécution mémorisée du même delta, à dire telle quelle), (3) la liste des fichiers du delta, `git diff --cached --stat`, puis le diff complet, (4) la **déclaration de couverture du producteur** : la table de couverture de la fiche (étape 3), un comportement de `Comportement attendu` et de `Validation` par ligne, couvert par un test nommé ou « non couvert : raison », suivie de la sortie rouge des tests dérivés d'avant implémentation quand elle existe (format ci-dessous). Les agents du cockpit n'ont qu'un accès en lecture aux fichiers, sans commande : le diff, la gate et la non-régression doivent donc figurer dans le contexte.

     **Format imposé** de chaque sortie jointe par l'orchestrateur (une par contrôle de gate, une pour `check-feature-freshness.sh --staged --strict`, une pour `check-baseline-regression.sh`, une pour les tests dérivés rouges quand elle existe). Les grilles v2 et v3 ne reconnaissent comme « Prouvé » qu'un bloc complet : un bloc absent, tronqué ou sans code de sortie laisse le critère rouge.

     ````text
     ### Sortie jointe par l'orchestrateur — <contrôle>
     - commande : `<commande exacte>`
     - code de sortie : <n>
     ```text
     <sortie brute, non tronquée>
     ```
     ````

     (Les quatre accents graves englobants ne sont là que pour l'affichage de cette procédure : dans `context.md`, le bloc commence à `###`.) Le code de sortie est celui lu en lançant la commande, jamais déduit du texte.

   Avant de créer la discussion, deux contrôles bloquants sur le diff, `git -C "$WT" diff --cached > "$TMP/delta.diff"` (code lu : non nul ⇒ cas D `error`) :
   - **Taille** : `wc -c < "$TMP/delta.diff"` au plus 120 000. Au-delà : cas D « lot trop volumineux pour une revue autonome, découper la fiche ». Aucun résumé de repli : une revue sans le diff complet ne vaut pas revue.
   - **Secrets** (tout le diff : lignes ajoutées, supprimées **et de contexte**, puisque le diff entier est transmis), même famille de motifs que le cockpit (`Bearer`/`Basic`, `sk-`/`pk-`/`rk-`, `gh[pousr]_`, JWT `eyJ…`, `token|secret|password|api_key|authorization` en clé: valeur) :
     ```bash
     SECRET_RE='(bearer|basic)[[:space:]]+[A-Za-z0-9._~+/=-]{16,}|(^|[^[:alnum:]])(sk|pk|rk)-[A-Za-z0-9_-]{8,}|gh[pousr]_[A-Za-z0-9]{20,}|eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}|(api[_-]?key|access[_-]?token|refresh[_-]?token|token|secret|password|passwd|authorization)[^[:alnum:][:space:]:=]?[[:space:]]*[:=][[:space:]]*[^[:space:]]'
     grep -EiI -e "$SECRET_RE" "$TMP/delta.diff" > "$TMP/secrets.txt"; rc=$?
     ```
     `rc` 0 : au moins une correspondance ⇒ cas D « secret dans le delta » ; `rc` 2 ou plus : scan impossible ⇒ cas D `error`. `rc` 1 : aucune correspondance, continuer. Rien n'est transmis au cockpit tant que le contrôle n'est pas passé. Ne jamais afficher ni recopier le contenu de `secrets.txt` : donner seulement le nombre de lignes et les fichiers (relancer la commande fichier par fichier). Le motif est volontairement large : un faux positif est aussi un cas D, que l'humain lève en nommant les correspondances comme fausses à la reprise.
     Joindre ensuite le diff complet à `context.md`, puis relancer le même `grep -EiI -e "$SECRET_RE"` sur `question.md` et `context.md` **en entier**, sans filtre de préfixe (sortie de gate comprise) ; une correspondance ⇒ cas D « secret dans le delta », la discussion n'est pas créée.
2. Créer la discussion :
   ```bash
   (cd "$COCKPIT" && bin/ai-debate new --title "aic-dev <scope>/<id> — revue du delta" \
     --question-file "$TMP/question.md" --context-file "$TMP/context.md" \
     --source-path "$WT" --base "$BASE_SHA" --head HEAD \
     --arbitration auto --grid "$GRID" --max-iterations "$MAX_ITERATIONS" --type quality)
   ```
   `MAX_ITERATIONS` vide (`debate.max_iterations` illisible) : cas D `error`, la discussion n'est pas créée (jamais le défaut). La sortie `NEW: id=<DID> path=<chemin dans le cockpit>` donne l'identifiant ; code 2 : arrêt (`ERROR:` sur stderr), cas D `error`. Aucun commit n'ayant été fait depuis `BASE_SHA`, la plage `--base`/`--head` est vide : le delta relu est l'index, joint dans le contexte.
3. Lancer le débat, producteur = `AUTHOR`, **tour par tour**, en arrière-plan avec journal hors worktree (un tour dure des minutes). `run` ne s'arrête pas de lui-même quand le juge renvoie au producteur (`needs_response`) : il lancerait le tour producteur, qui ne peut pas corriger le delta (accès en lecture seule). La boucle joue donc un tour par `run --max-turns 1`, lit `status --json` après chaque tour et s'arrête au **renvoi du juge** (tour joué alors que l'issue valait `awaiting_judge`, issue suivante `in_progress` avec `next_agent` = `AUTHOR`), point d'entrée de la « Ronde de correction » :
   ```bash
   NEXT="${FIRST_AGENT:-$AUTHOR}"; PREV="${FIRST_PREV:-}"; PLAYED=0; RENVOI=0
   while [ "$PLAYED" -lt "$MAX_TURNS" ]; do
     (cd "$COCKPIT" && bin/ai-debate run "$DID" --next "$NEXT" --max-turns 1 \
       --timeout-seconds "$TIMEOUT" --context-mode read-only --allow-real-agents \
       "${AGENT_ARGS[@]+"${AGENT_ARGS[@]}"}")
     PLAYED=$((PLAYED + 1))
     (cd "$COCKPIT" && bin/ai-debate status "$DID" --json) > "$TMP/status.json" || break
     OUTCOME="$(jq -r .outcome "$TMP/status.json")"; NEXT="$(jq -r .next_agent "$TMP/status.json")"
     if [ "$PREV" = awaiting_judge ] && [ "$OUTCOME" = in_progress ] && [ "$NEXT" = "$AUTHOR" ]; then
       RENVOI=1; break
     fi
     case "$OUTCOME" in in_progress|awaiting_judge) PREV="$OUTCOME" ;; *) break ;; esac
   done
   ```
   `FIRST_AGENT` et `FIRST_PREV` ne sont posés que par une reprise ou une ronde (premier agent du run, issue lue avant le tour à rejouer) : vides pour une discussion neuve, la boucle part de `AUTHOR`. Après chaque tour, noter l'issue lue **avant** ce tour dans le fichier d'état (`prev_outcome=`) : une reprise après `agent_unavailable` sur le tour du juge en a besoin pour reconnaître le renvoi.
   `--timeout-seconds "$TIMEOUT"` figure sur **tout** `run`, y compris les reprises. `MAX_TURNS` est un budget **par run** de la procédure (chaque reprise repart d'un budget plein) ; le plafond `max_iterations` de la discussion (posé par `new`) s'applique en plus : l'atteindre rend la main (`human_required`, `run` suivant refusé en code 2) quel que soit le budget restant. **Le code de retour de `run` ne décide rien** : il rend 0 aussi quand le budget est atteint ; seule l'issue lue compte. `RENVOI=1` : « Ronde de correction » ; sinon étape 6.
4. Lire l'issue : `(cd "$COCKPIT" && bin/ai-debate status "$DID" --json)`, avec `jq`. Exiger `.contract == 1` (sinon cas D `error`). L'issue se lit par `.outcome` uniquement.

### 6. Lire l'issue (niveau `risky`)

Table exhaustive, par `.outcome` :

| `outcome` | Suite |
|---|---|
| `consensus_auto` | étape 7, après les contrôles listés ci-dessous |
| `human_required` | plafond de la discussion atteint (`.iteration` égal à `.max_iterations`, `.stop_reason` « plafond d'iterations atteint (k/N) ») : cas D « budget de tours épuisé » ; sinon « Ronde de preuve » si la demande est une preuve que l'auteur peut produire sans toucher au delta, et cas D dans tous les autres cas ; la demande est dans `.question` et `.escalation` |
| `blocked` | cas D ; `.escalation` ou `.stop_reason` |
| `agent_unavailable` | **cas D** (le cockpit a déjà épuisé ses reprises transitoires) ; `.unavailable` (`agent`, `cause`, `kind`, `remediation`) ; la reprise relance le `run` avec `--next` = l'agent indisponible (voir « Reprise ») |
| `in_progress`, `awaiting_judge` | renvoi du juge détecté par la boucle de l'étape 5.3 (`RENVOI=1`) : « Ronde de correction » ; sinon cas D « budget de tours épuisé » (`debate.max_turns`) |
| `error` | cas D ; `.error_reason` |
| `pending_rebase` | cas D ; un pending de conflit de hash est à intégrer à la main |
| `not_started`, `human_arbitrated`, toute autre valeur | cas D ; jamais traité comme un consensus |

Contrôles avant d'accepter `consensus_auto` : `.arbitration == "auto"`, `.grid_version` non vide, `.scores` non vide, `.escalation` vide, `.error_reason` vide, aucune entrée de score `A…` différente de `ok`. Un manquement : cas D. Lire ensuite la section `## Décision automatique` de la discussion (désaccords résiduels compris) :

```bash
awk '/^## Décision automatique/{f=1;next} /^## /{f=0} f' "$COCKPIT/<chemin NEW>"
```

Des désaccords résiduels qui touchent un critère A : cas D. Des corrections acceptées pendant le débat et pas encore faites : « Ronde de correction ».

#### Ronde de preuve

Quand le débat (`human_required`, ou un constat « non vérifiable ») réclame une **preuve que l'auteur peut produire sans toucher au delta** (sortie d'un contrôle, résultat d'une commande de lecture, lecture d'un fichier hors diff) : la produire, la contrôler contre le motif de secrets, la joindre à la discussion (`(cd "$COCKPIT" && bin/ai-debate arbitrate "$DID" --decision "<preuve jointe : contenu ou chemin lisible en lecture seule>" --next <agent>)`, qui garde les tours), puis relancer le `run` **une seule fois**. Si la demande persiste ou si elle exige de modifier le delta, c'est un cas D (ou la « Ronde de correction »). Une preuve jointe ne remplace jamais une décision humaine sur un choix produit.

#### Ronde de correction

Un constat est corrigeable sans humain quand c'est un défaut de code **prouvé**, dans le périmètre de la fiche, sans choix produit ni changement de contrat (sinon cas D). Le corriger modifie le delta : les sorties déposées avant la correction ne prouvent plus rien pour lui (grille v3). Une seule ronde de correction par run (`round=1` dans le fichier d'état dès qu'elle est engagée) : si une revue demande encore une correction, cas D « ronde de correction épuisée » (la revue ne converge pas sur un delta stable).

**Niveau `risky`, renvoi du juge (`RENVOI=1`, étape 5.3) : la ronde reste dans la même discussion.**

1. Lire le dernier tour de la discussion (celui du juge). Constats prouvés et corrigeables : noter `round=1` dans le fichier d'état (la ronde est engagée, même si la suite échoue), puis les corriger dans le worktree. Un constat qui exige un choix produit ou un changement de contrat : cas D. Une demande qui n'exige pas de modifier le delta : relancer la boucle de l'étape 5.3 avec `FIRST_AGENT="$AUTHOR"` (le producteur répond), sans consommer la ronde.
2. Reprendre l'étape 4 (gate et non-régression ; `--reuse` ne rend rien sur un delta changé), puis l'étape 5, points 1 à 3 : restager, nouvelle empreinte `FP`, notée dans le fichier d'état comme `pending_fingerprint=` (pas encore `fingerprint=` : la discussion ne porte pas encore les preuves de ce delta), niveau recalculé avec `--min-level=risky`.
3. Préparer, hors du worktree, `$TMP/context-ronde-2.md` : en tête, « empreinte du delta corrigé : `<FP>` » et la plage `BASE_SHA...HEAD` ; puis les quatre blocs de `context.md` (étape 5, sous-étape 1 du débat), rejoués sur le delta corrigé et au même format imposé : sorties de gate, `check-baseline-regression.sh`, liste des fichiers, `--stat` et diff complet, déclaration de couverture mise à jour. Mêmes contrôles bloquants qu'avant `new` : taille du diff (au plus 120 000 octets), secrets sur le diff puis sur le fichier entier ; une correspondance : cas D « secret dans le delta », rien n'est déposé.
4. Déposer dans la même discussion :
   ```bash
   (cd "$COCKPIT" && bin/ai-debate add-context "$DID" --context-file "$TMP/context-ronde-2.md")
   ```
   Sortie `CONTEXT: id=<DID> before_turn=<k> path=<chemin>` : alors seulement, noter `deposit_before_turn=<k>` et `fingerprint=<FP>` dans le fichier d'état et retirer `pending_fingerprint`. Aucun tour n'est lancé tant que cette ligne n'a pas été lue. Code 2 (ligne `ERROR:`, discussion inchangée : tour suivant qui n'est pas celui du producteur, plafond atteint, discussion close ou éditée entre-temps) : cas D `error` ; jamais une nouvelle discussion pour contourner un refus.
5. Relancer la boucle de l'étape 5.3 avec `FIRST_AGENT="$AUTHOR"` et un budget `MAX_TURNS` neuf : le producteur présente la correction au tour `<k>`, le juge lit le dépôt le plus récent, qui seul prouve A3 et A6.2. Puis étape 6. Un second renvoi du juge : cas D « ronde de correction épuisée ». Le plafond par défaut (`debate.max_iterations` = 8) couvre exactement cette ronde ; l'atteindre sans consensus est le cas D « budget de tours épuisé » (étape 6).

**Autres cas.** Une correction demandée après la clôture du débat (`consensus_auto` avec des corrections acceptées non faites, `NO-GO` d'`aic-ship`, non-régression à l'étape 7) ne peut pas rester dans la discussion : le cockpit refuse tout dépôt sur une discussion close. Reprendre à l'étape 4 puis l'étape 5, niveau recalculé (jamais sous le niveau déjà exigé, `--min-level`) et, pour `risky`, une **nouvelle** discussion (même `--max-iterations`) qui cite la précédente dans `context.md`. Pour `standard` ou `trivial`, une nouvelle passe ou relecture sur le delta corrigé. Ces cas consomment aussi la ronde.

### 7. Preuve, ship, commit, push, PR (revue acquise : `consensus_auto`, passe adverse ou relecture `go`)

1. **Delta inchangé** : `bash .ai/scripts/delta-fingerprint.sh --staged` doit rendre `FP`. Sinon, ou en cas d'erreur : cas D (delta modifié pendant la revue).
2. **Exporter la preuve** (tous niveaux). **Tout s'écrit d'abord hors du dépôt**, dans `$TMP/export/` (répertoire temporaire du run, `mkdir -p "$TMP/export"` ; jamais sous le worktree) : `proof.md` (aux niveaux `standard` et `trivial`, déjà écrit à l'étape 5) et, au niveau `risky`, `discussion-<DID>.md`. En-tête puis corps de `proof.md` :
   ```text
   ---
   delta: <FP>
   base: <BASE_SHA>
   head: HEAD
   reviewer: debate
   verdict: go                      (go avec réserves si la décision liste des désaccords résiduels)
   source: ai-debate <DID>
   level: risky
   ---
   ```
   Ce sont les champs du contrat de `check-review-evidence.sh` (`delta`, `base`, `head`, `reviewer`, `verdict`, `source`, plus `level`) ; `mode:` est toléré mais non prescrit.
   Corps : version de la grille, scores (`.scores`), `.stop_reason`, la section `## Décision automatique` copiée telle quelle, l'identifiant et le chemin de la discussion, et, après une ronde de correction dans la discussion, la ligne `CONTEXT:` du dépôt (`before_turn=<k>`). **Ne jamais reformuler, tronquer ni réécrire** le texte de la décision automatique. Une ligne du corps qui commence par `VERDICT:` doit s'accorder avec l'en-tête ; une contradiction entre l'issue (`consensus_auto`) et le texte, ou un retour `invalid` de `check-review-evidence.sh` (`verdict-contradictoire`, `verdict-illisible`), est un cas D « verdict contradictoire ». Aucune valeur de secret (le diff a déjà été scanné). Puis `git -C "$WT" add` de ce fichier.
   **Niveau `risky` : exporter aussi la discussion complète** (copie du fichier `<chemin NEW>` du cockpit, vers `$TMP/export/discussion-<DID>.md`), pour qu'elle se lise depuis la PR. Après `add-context`, elle porte le contexte initial et le dépôt `### Dépôt de l'orchestrateur — avant le tour <k>`, tous deux dans sa section `## Contexte` ; son frontmatter (celui du cockpit) n'a pas de champ `delta:`, donc `check-review-evidence.sh` l'ignore : seule `proof.md` lie la revue à une empreinte, celle du delta corrigé (`FP` du fichier d'état, vérifiée au point 1).

   **Scanner avant toute copie dans le dépôt** : `grep -EiI -e "$SECRET_RE"` sur `$TMP/export/proof.md` et, au niveau `risky`, `$TMP/export/discussion-<DID>.md` (le `SECRET_RE` de l'étape 5, fichiers entiers). `rc` 0 (correspondance) ou `rc` 2 et plus (scan impossible) : **rien n'est copié dans le dépôt** et rien n'est indexé, cas D « secret dans le delta » (ou `error`) ; ne jamais afficher les correspondances. `rc` 1 : copier le ou les fichiers dans `.docs/features/<scope>/<id>/review/` (créer le dossier ; `date +%F` pour la date ; la preuve sous `<AAAA-MM-JJ>-<8 premiers caractères hexadécimaux de FP>.md`, la discussion sous `discussion-<DID>.md`), puis `git -C "$WT" add` de ces fichiers seulement. Un `.md` directement sous `review/` est exclu de l'empreinte (comme la preuve) et ne porte pas de champ `delta:` : `check-review-evidence.sh` l'ignore.
3. **Entrée de worklog** (« aic-dev : PR ouverte ») : étape, niveau de revue et raisons, discussion (niveau `risky`) ou revue, preuve, et la section **« À vérifier avant merge »** : une case à cocher (`- [ ] …`) par réserve ou désaccord résiduel de la décision du juge (ou du reviewer adverse), sans reformuler son texte ; aucune réserve, la section dit « aucune ». Sans URL de PR, qui n'existe pas encore. Le worklog est exclu de l'empreinte.
4. **`aic-ship`** : dérouler les étapes 1 à 7 du workflow du skill `aic-ship` (`.claude/skills/aic-ship/workflow.md` ou `.agents/skills/aic-ship/workflow.md`) : checks, `check-review-evidence.sh <scope/id> --staged --require-delta`, non-régression (`check-baseline-regression.sh --reuse --base=origin/<base>`, même base qu'à l'étape 4 : le résultat de l'étape 4 est réutilisé tant que le delta est identique), verdict. `NO-GO` : si le correctif modifie le delta, ronde de correction (une seule ; déjà consommée : cas D « ronde de correction épuisée ») ; sinon cas D. L'étape 8 d'`aic-ship` (attendre confirmation) est satisfaite par le `go` donné sur la proposition `Exécution : aic-dev` ; l'étape 9 (revérification de la preuve juste avant le commit, liste du périmètre prévu) s'applique telle quelle.
5. **Commit puis push**, en s'arrêtant au premier échec (chaque commande est exécutée seule, sans pipe, et son code est lu) :
   ```bash
   git -C "$WT" diff --cached --name-only > "$TMP/perimetre.txt"
   printf '%s\n' "<message de commit en français, type choisi par intention (.ai/index.md)>" > "$TMP/commit-msg.txt"
   git -C "$WT" commit -F "$TMP/commit-msg.txt"; rc=$?
   ```
   Le message passe par un fichier : un heredoc placé après un pipe part dans le mauvais processus. `rc` non nul (hook refusé, fiche, fraîcheur) : STOP, cas D `commit-refuse` (rien n'est commité), jamais `--no-verify`, jamais un second commit pour contourner. Sinon :
   ```bash
   EXPECTED_HEAD="$(git -C "$WT" rev-parse HEAD)"
   bash .ai/scripts/check-commit-perimeter.sh --expected "$TMP/perimetre.txt" --commit HEAD
   ```
   (depuis le worktree). Avant le push, contrôler **explicitement** : `git -C "$WT" rev-parse HEAD` vaut `EXPECTED_HEAD`, et `git -C "$WT" rev-parse --abbrev-ref HEAD` vaut `aic/<scope>-<id>` ; sinon STOP. Base avancée : `git fetch origin`, puis si `git diff --name-only $BASE_SHA origin/<base>` recoupe le delta, cas D (conflit de rebase potentiel) ; ne jamais rebaser ni fusionner la base sans accord.
   ```bash
   git -C "$WT" push -u origin "aic/<scope>-<id>"; rc=$?
   ```
   Jamais `--force`, jamais une autre référence que cette branche. `rc` non nul : STOP, cas D `push-refuse`. Le commit est celui du run et n'est pas poussé : remettre le travail dans l'index par `git -C "$WT" reset --soft "$BASE_SHA"` pour que la reprise retrouve le worktree sans commit.
6. **Description de PR** (fichier hors worktree `<repo>.worktrees/aic-<scope>-<id>.pr.md`), contrat : niveau de revue et ses raisons ; lien de la discussion (niveau `risky` : identifiant, chemin dans le cockpit, et le fichier `review/discussion-<DID>.md` versionné sur la branche) ; version de grille et scores (idem) ; risk ledger (`.ai/quality/QUALITY_GATE.md`, § Risk Ledger) ; preuves avec commandes et périmètre (gate, ligne `BASELINE`, ligne `REVIEW_EVIDENCE`, fichier de preuve) ; section **« À vérifier avant merge »** (les cases à cocher du worklog, mêmes réserves) ; section **« Régressions hors cadrage »** (fichiers hors `touches` et justification, différences des surfaces partagées, lecteurs vérifiés) ; fiche et worklog touchés. Si l'hébergeur plafonne la description (Azure DevOps : 4 000 caractères), condenser et renvoyer vers le fichier de preuve versionné de la branche.
7. **Ouvrir la PR**, jamais en la mergeant :
   - `delivery.pr_create_cmd` configurée : l'exécuter depuis le worktree, dans un `bash -c`, avec ces variables d'environnement : `AIC_PR_BRANCH` (`aic/<scope>-<id>`), `AIC_PR_BASE` (la base), `AIC_PR_TITLE`, `AIC_PR_BODY_FILE` (le fichier de l'étape 6). Exemple de valeur : `gh pr create --base "$AIC_PR_BASE" --head "$AIC_PR_BRANCH" --title "$AIC_PR_TITLE" --body-file "$AIC_PR_BODY_FILE"`. Un code non nul : STOP, la branche est poussée, nommer l'action humaine.
   - Sans commande configurée, ou mécanisme inconnu : ne **jamais supposer `gh`**. S'arrêter avec la branche poussée, le fichier de description prêt, et l'action humaine nommée : « ouvrir une PR de `aic/<scope>-<id>` vers `<base>`, titre `<…>`, description = `<fichier>` ».
8. **URL de la PR consignée** (après l'ouverture, pas avant ; seulement si une URL existe) : ajouter l'URL à l'entrée de worklog de la fiche, puis un commit `docs` qui ne contient **que ce worklog** (`git -C "$WT" add <worklog>`, `git -C "$WT" commit -F "$TMP/commit-msg.txt"`, message français `docs(<scope>): consigne l'URL de la PR d'aic-dev`) poussé sur la même branche (`git -C "$WT" push origin "aic/<scope>-<id>"`, sans `--force`). La preuve reste valide : le worklog est exclu de l'empreinte. Échec du commit ou du push : le dire dans le rapport (la PR est ouverte et complète sans lui), pas de cas D.
9. Rapport final : URL de la PR (ou chemin du fichier de description et action humaine), fiche, discussion, scores, `BASELINE` et `REVIEW_EVIDENCE`, les cases « À vérifier avant merge ». Rien d'autre à faire : le merge est humain.

### 8. Cas D : dossier de décision

La liste est fermée ; aucune décision n'est prise par un agent ni par l'écoulement d'un délai. Cas D :

- risk ledger coché (breaking change, migration de données, sécurité/auth/tenancy, compatibilité arrière) ;
- contrat partagé ou public à changer sans que la fiche le demande ; passage cross-scope ;
- choix produit : plusieurs directions plausibles, aucune ne domine ;
- la grille ne tranche pas : critère A rouge après la ronde de correction, budget de tours épuisé (`debate.max_turns` du run, ou plafond `debate.max_iterations` de la discussion), issue du débat autre que `consensus_auto` (dont `agent_unavailable`, reprises du cockpit épuisées), verdict contradictoire, `BASELINE` `regression` ou `inconclusive` non levé ;
- non-régression non vérifiable sur un dépôt qui contient du code : `BASELINE: skipped` avec `code=present` ou `code=unknown` (étape 4 ; en amont, la précondition 8 fait proposer la session) ;
- dépendance ou paquet nouveau que la fiche ne prévoit pas (manifeste de paquets ou lockfile modifié, import d'une bibliothèque absente du dépôt) ;
- ronde de correction épuisée ou échecs répétés : une revue (débat, passe adverse, relecture) ou `aic-ship` demande une nouvelle correction du delta alors que la ronde de correction du run est consommée (une seule par run), ou une gate reste rouge après sa correction (étape 4) ;
- secret dans le delta, lot trop volumineux pour une revue autonome (plus de 120 000 octets de diff) ;
- `REVIEW_LEVEL: error` (niveau de revue incalculable), `ADVERSE_REVIEW: fallback` pour un delta `standard`, cockpit injoignable pour un delta `risky` ;
- agent indisponible de façon structurelle (y compris `agent_unavailable`), conflit de rebase sur une surface partagée, commit ou push refusé, reprise impossible ;
- merge, push sur la branche d'intégration, publication : jamais dans un run.

Procédure d'arrêt. **En cas D, rien n'est commité, rien n'est poussé, aucune PR n'est ouverte** (ni brouillon ni commit de sauvegarde), et **aucun fichier suivi du dépôt n'est modifié par l'arrêt** : le dossier de décision et l'état de blocage s'écrivent hors du dépôt, dans `<repo>.worktrees/aic-<scope>-<id>.run.d/`. La fiche (statut, `progress`, contenu) et son worklog ne sont pas touchés : l'empreinte du delta reste identique, donc la discussion en cours reste celle de la reprise.

1. **Conserver le travail dans le worktree, tel quel** : ne rien indexer, ne rien modifier, ne rien copier dans le dépôt (le cas D n'exécute aucun `git add`). L'index et les fichiers non suivis restent dans l'état où ils sont ; les commandes d'état de `git` restent la preuve de ce qui est conservé. La reprise restage tout (« Reprise », point 5).
2. **Écrire le dossier** `<repo>.worktrees/aic-<scope>-<id>.run.d/decision-requise.md`, forme du contrat de restitution (`.ai/agent/response-style.md`) : date ; étape arrêtée et cas D (motif) ; **base figée** (`BASE_SHA`), branche, worktree ; **l'enjeu** ; **les options viables et leurs conséquences** ; **une recommandation** ; **une seule question** ; liens : identifiant et chemin de la discussion du cockpit, lignes `BASELINE` et `REVIEW_EVIDENCE`, fichiers de preuve. Aucune valeur de secret : un cas « secret dans le delta » nomme les fichiers et le nombre de correspondances, jamais leur contenu.
3. **État de blocage** : `<repo>.worktrees/aic-<scope>-<id>.run.d/blocked` (une ligne `clé=valeur` par information : `date`, `case` (le cas D), `step`, `outcome`, `discussion`, `fingerprint`, `base`, `question` en une phrase), et `step` mis à jour dans le fichier d'état. Rien dans la fiche.
4. **La discussion reste garée** sur la même question (ne pas la clore, ne pas arbitrer à la place de l'humain).
5. **Rapport de fin de run** : résultat d'abord (arrêt en cas D, aucune PR, travail conservé dans le worktree), le **chemin de `decision-requise.md`** (dans `.run.d/`), puis la même question unique avec « Modèle conseillé pour la suite : … ». Sans réponse, rien ne se décide ; l'état de blocage se lit dans `.run.d/blocked` (`aic-status` ne le voit pas : il est hors du dépôt).

## LOT

Plusieurs fiches : un run par fiche, une PR par fiche, dans l'ordre des `depends_on` et contrat-first ; la proposition est une table (une ligne par fiche avec son mode d'exécution) et un seul `go` la valide. Jamais en parallèle sur un même dépôt sans worktrees séparés à write-sets disjoints. Un cas D sur une fiche n'arrête pas les fiches indépendantes ; il bloque celles qui en dépendent.

## REPRISE

`/aic-dev --resume <scope/id>` reprend un run arrêté en cas D, sans refaire le développement. Rien n'ayant été commité ni poussé, la reprise s'appuie sur le worktree conservé.

1. Retrouver le contexte : worktree `<repo>.worktrees/aic-<scope>-<id>`, dossier `<repo>.worktrees/aic-<scope>-<id>.run.d/` (`decision-requise.md`, `blocked`), fichier d'état (`discussion`, `round=`, `fingerprint`), dernière entrée « aic-dev » du worklog. Worktree absent : cas D « reprise impossible » (rien n'a été poussé, relancer un run depuis le début).
2. **Base figée** : relire `BASE_SHA` (fichier d'état, `blocked`) et vérifier qu'aucun commit n'a été fait sur la branche depuis : `git -C "$WT" rev-parse HEAD` doit valoir `BASE_SHA`. Sinon cas D « reprise impossible » : un delta déjà commité ne se relit pas comme l'ensemble du changement.
3. Exiger la réponse de l'humain à la question du dossier (dans le chat). Sans réponse : le dire et s'arrêter ; aucun délai ne tranche. Une réponse qui désigne les correspondances d'un cas « secret dans le delta » comme faux positifs lève ce cas (à écrire dans le worklog) ; sinon retirer le secret du delta.
4. Appliquer la décision au delta (code, fiche) si elle en demande une. Le dossier `.run.d/` ne touche pas au dépôt : l'archiver (`decision-requise.md` renommé avec la date) plutôt que de le laisser lu comme une demande ouverte ; la trace durable de la décision va dans le worklog.
5. **Restager tout le travail** (`git -C "$WT" add -A`) et **recalculer l'empreinte sur l'ensemble du changement** (`delta-fingerprint.sh --staged`). Toute nouvelle revue porte sur ce delta complet. Reprendre selon la cause :
   - **ronde de correction interrompue avant le dépôt** (`pending_fingerprint` présent dans le fichier d'état) : aucun tour avant le dépôt ; reprendre la « Ronde de correction » au point 2 (gate, contrôles, `add-context`) sur le delta restagé, même si son empreinte vaut `pending_fingerprint` ;
   - **delta inchangé** (empreinte identique à `fingerprint` du fichier d'état, et pas de `pending_fingerprint`), même discussion : repasser la sonde (elle ne mesure pas un vrai tour) puis relancer la boucle de l'étape 5.3 sur `"$DID"` avec les mêmes arguments, **`--timeout-seconds "$TIMEOUT"` compris** et un budget `MAX_TURNS` neuf (le budget est **par run**). Le `round=` du fichier d'état est conservé : une ronde déjà consommée le reste, un nouveau renvoi du juge est alors le cas D « ronde de correction épuisée ». Premier agent (`FIRST_AGENT`, jamais remplacé par `AUTHOR`) :
     - après `agent_unavailable` : `FIRST_AGENT` = **l'agent indisponible** (le tour interrompu est rejoué par lui ; le cockpit refuse tout autre `--next`) et `FIRST_PREV` = `prev_outcome` du fichier d'état (`awaiting_judge` si c'était le tour du juge) ;
     - après `human_required` : enregistrer d'abord la décision humaine par `(cd "$COCKPIT" && bin/ai-debate arbitrate "$DID" --decision "<décision de l'humain, en une phrase>" --next <agent>)`, qui garde les tours déjà joués, au lieu d'ouvrir une nouvelle discussion ; `<agent>` est celui que la décision désigne, sinon l'autre agent que celui du dernier tour ; `FIRST_AGENT` = ce même `<agent>`. Le plafond `max_iterations` de la discussion s'applique aussi (`status --json`) : atteint, le cockpit refuse tout `run` ; poursuivre la même discussion exige qu'un humain relève `max_iterations` dans son frontmatter, sinon c'est une nouvelle discussion ;
     - budget épuisé (`in_progress` ou `awaiting_judge`) : le nombre de tours supplémentaires est donné par l'humain ; `FIRST_AGENT` = `.next_agent` et `FIRST_PREV` = `.outcome` de `status --json` lu juste avant la relance (sans `FIRST_PREV` = `awaiting_judge`, un renvoi du juge au premier tour repris passerait inaperçu) ;
   - delta modifié, ou tout autre cas : rejouer à partir de l'étape 4 (gate, contrôles de taille et de secrets) avec une **nouvelle** discussion (même `--max-iterations`) dont `context.md` cite la décision humaine et l'ancienne discussion ;
   - échec de gate, de commit ou de push : rejouer cette étape.

## NON-NEGOTIABLE RULES

- Jamais de merge, jamais d'auto-complete, jamais de push sur la branche d'intégration, jamais de `--force` ni de `--no-verify`. En cas D : ni commit, ni push, ni PR, et aucun fichier du dépôt modifié par l'arrêt (le dossier de décision vit dans `<worktree>.run.d/`). Seul commit après l'ouverture de la PR : le worklog seul, pour y consigner l'URL (étape 7.8).
- Le `go` n'est jamais détecté lexicalement : il valide la proposition qui le précède, mode d'exécution compris, et vaut accord pour le commit, le push et la PR **de ce run** uniquement.
- Un delta `risky` sans cockpit joignable, contrat `ai-debate-contract 1` et deux agents sondés : pas de revue autonome, la proposition dit « en session » avec la raison (et à l'étape 5 : cas D). Aucun mode dégradé à un seul agent. Un delta `standard` ou `trivial` n'a pas besoin du cockpit.
- Le niveau de revue est calculé (`review-level.sh`), annoncé et jamais abaissé : ni par l'agent, ni par une preuve plus légère (`check-review-evidence.sh` la refuse en `insufficient`).
- L'issue du débat se lit par `status --json`, champ `outcome` ; le code de retour de `run` ne vaut rien. Une sortie vide, tronquée ou en erreur ne vaut jamais `go`.
- Une preuve ne vaut que pour l'empreinte exacte qu'elle porte : toute modification du delta après la revue impose de refaire gate et revue (une seule ronde de correction par run ; après un renvoi du juge, dans la même discussion par `add-context`).
- Les décisions de la liste D ne sont jamais prises par un agent.
- Un seul scope primaire par run ; cross-scope : HANDOFF et cas D.
- `aic-dev-plan`, `aic-review` et `aic-ship` gardent leur contrat et restent invocables seuls.
- Ne jamais supposer `gh` (ni un autre hébergeur) : la PR s'ouvre par `delivery.pr_create_cmd`, sinon par un humain.
- Aucune valeur de secret ni donnée client dans une discussion, une preuve ou une PR.

## RESTITUTION

Résultat d'abord : URL de la PR ou action humaine nommée, ou arrêt en cas D avec le chemin de `decision-requise.md` (dans `<worktree>.run.d/`) et sa question unique. Puis ce qui sert l'objectif : fiche et étape, discussion et scores, lignes `BASELINE` et `REVIEW_EVIDENCE`, points de vigilance. Mots courants et précis, selon `.ai/agent/response-style.md` (le charger avant la clôture).
