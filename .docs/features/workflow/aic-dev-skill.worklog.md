# Worklog — workflow/aic-dev-skill

## 2026-10-09 — export sha256, anciennes clés refusées tôt, repli auteur qualifié

- Intention : corriger trois défauts relevés en revue, chacun par un test rouge avant correctif puis vert. Scope primaire workflow ; `adverse-review.sh` et `check-review-evidence.sh` sont des surfaces partagées (`touches_shared`), modifiées dans le cadre du correctif demandé.
- Export de preuve : `aic-dev-export-evidence.sh` validait `--fingerprint` en hexadécimal nu alors que `delta-fingerprint.sh` émet `sha256:<hex>`, et l'awk `-F': *'` coupait `delta: sha256:…` au second deux-points. Correctif : normalisation `sha256:<hex>` des deux côtés, lecture de toute la valeur, nom de destination sur les 8 premiers caractères hexadécimaux. Test rouge→vert : `tests/unit/test-aic-dev-export-evidence.sh` (fixtures au format réel, preuve produite par `adverse-review.sh` puis exportée avec l'empreinte de `delta-fingerprint.sh --staged`).
- Anciennes clés : la sonde rendait 0 avec `selected=…:legacy:legacy` en précondition puis 40 en `--for-adverse`, d'où un cas D après l'implémentation ; la boucle rejetait `--*-effort=legacy` mais transformait `--*-model=legacy` en `-m legacy`. Solution retenue, la plus simple : refuser en code 40 dès la sonde tout niveau sans `debate.review_<niveau>` quand seules les anciennes clés sont posées (sélection `legacy` supprimée), signaler dans `aic.sh dev`, refuser `legacy` sur les quatre options de la boucle. MIGRATION.md, docs/variables.md, dev.md, dev-annexe.md et `_lib.sh` (commentaire) alignés. Tests rouge→vert : `test-aic-dev-probe.sh`, `test-aic-dev-debate-loop.sh`, `test-debate-config.sh`.
- Repli auteur : `select_author_candidate` posait `MODEL=""` sans `--author-model`, donc la CLI auteur partait sur son modèle par défaut. Correctif limité au mode qualifié (`--model` fourni) : `fallback reason=modele-auteur-absent`, code 0 conforme au contrat des replis, aucun appel ni preuve ; usage historique sans `--model` inchangé. En-tête de preuve enrichi de `model:` et `effort:`. Tests rouge→vert : `test-adverse-review.sh` ; `test-check-review-evidence.sh` vérifie la tolérance des nouveaux champs (déjà tolérés, aucun changement du contrôle).
- Configuration du dépôt : `.ai/project/config.yml` reçoit `debate.review_trivial|standard|risky` (codex `gpt-5.5`, `gpt-5.6-sol`, `gpt-6-astra` ; alias claude `haiku`, `sonnet`, `opus`) ; `codex_args` conservé pour le cockpit.
- Gate : `bash tests/run-unit-tests.sh` → `UNIT_TESTS: ok total=87 passed=87 failed=0 jobs=16 duration=61s` ; `check-feature-docs --strict` vert sur les fiches touchées ; `check-feature-freshness --staged --strict` vert ; `check-dogfood-drift` aligné ; miroirs `.sh`/`.jinja` et `.md`/`.md.jinja` au delta identique ; shellcheck sans nouvel avertissement (une note SC2119 de plus, même motif que l'existant). Le commentaire de `debate_review_candidates` dans `_lib.sh`, devenu inexact, n'est pas modifié pour ne pas traverser trois fiches de plus.
- Suites ouvertes, hors périmètre : filtre anti-secrets de l'export (faux positifs/négatifs à revoir) ; faux refus « 401 » de la sonde (le marqueur matche tout « 401 » dans la sortie) ; fiche encore partiellement périmée au-delà des sections touchées (correctif du 2026-10-07 conservé pour l'historique, « Déploiement / rollback ») ; défaut `review_trivial` du template `codex|gpt-5.4-mini|low`, refusé par certains comptes.

## 2026-10-06 — sonde et revue risky sans cockpit

- Intention : permettre `aic-dev` sans installation d'AI Debate, y compris pour un delta `risky`, tout en conservant exactement le chemin cockpit lorsqu'il est exécutable.
- Surfaces : sonde, primitive partagée d'appel CLI et de délai, revue adverse, contrôle de preuve, route et rappel `aic-dev`, workflow, variables, migration, changelog, miroirs Jinja et tests.
- Recherche de réutilisation : `features-search.sh sonde cockpit aic-dev risky` sans candidat ; `features-for-path.sh` sur la sonde, la revue adverse et le contrôle de preuve ; lecture ciblée de `_lib.sh`. Choix **étendre** la racine canonique `.ai/scripts` avec `invoke_readonly_agent` et `run_supervised`, utilisés par la sonde et `adverse-review.sh`, plutôt que recopier leurs arguments et leur supervision.
- Tests dérivés constatés rouges avant le code : sonde sans cockpit, preuve `risky` adverse croisée, contrat du workflow, route et rappel sans cockpit.
- Validation finale : avant l'alignement du descriptif de skill, `tests/run-unit-tests.sh` rendait `87/87` en 54 s. Dans l'état livré, il rend `85/87` en 54 s : les deux seuls échecs (`test-dogfood-drift-extra`, `test-project-overlay`) signalent la copie protégée `.agents/skills/aic-dev/SKILL.md`, dont le gabarit est prêt. `tests/smoke-test.sh` rend `28/28`. ShellCheck ciblé, syntaxe Bash, diff-check, fiche stricte, structure du mesh, couverture `163/163` et fraîcheur worktree sont verts ; le contrôle de dérive nomme uniquement cette copie `.agents`. La preuve de revue liée à l'empreinte n'est pas générée : la mission interdit tout vrai CLI et le bac à sable refuse l'index Git temporaire (`git-add-en-echec`). Aucun commit, push ou changement de branche.

## 2026-10-06 — décision 19 : un agent suffit

- Intent : appliquer la décision 19 de `bob-cadrage/.docs/features/workflow/dev-autonome-revue-par-debat.md` (« un agent est le cas général, deux agents un luxe »).
- Surfaces : sonde et boucle `aic-dev`, workflow/annexe, sélection de configuration, revue adverse, preuve de revue, contrats `aic-review`/`aic-ship`, documentation de variables et migration, miroirs Jinja, tests ciblés.
- Décision : trois listes `debate.review_trivial|standard|risky` ordonnent `agent|modèle|effort`; le premier candidat qui répond est retenu, l'autre fournisseur est utilisé s'il répond, sinon le même agent relit dans un processus neuf et preuve/PR portent « revue non croisée ». Seul aucun agent disponible reste un cas D avec les remédiations exactes. `debate.codex_args` / `debate.claude_args` restent compatibles quand la liste du niveau manque.
- Réutilisation : recherche Feature Mesh « aic dev agent unique sonde revue débat », lecture ciblée de `_lib.sh` et des scripts existants. Choix **étendre** `project_config_list`, `project_config_has` et le cockpit `run --probe-only`; aucune nouvelle racine ni dépendance. Helpers ajoutés sous la racine canonique `aic-shell` pour les défauts et la conversion modèle/effort.
- Validation : tests ciblés verts ; `tests/run-unit-tests.sh` rend 85/87, les deux échecs étant les contrôles de dérive qui voient les copies runtime Codex non modifiables ; `tests/smoke-test.sh` passe ses 28 étapes. Fraîcheur stricte et fiche ciblée passent. Le contrôle de dérive ne liste que `aic-review` et `aic-ship` sous `.agents`.
- Blocage d'environnement : `.agents/**` et `.git/**` sont en lecture seule dans la session. L'écriture directe sous `.agents` rend `operation not permitted`, et l'empreinte non commitée ne peut pas créer les objets Git temporaires.
- Next : avec accès en écriture à `.agents`, lancer `bash .ai/scripts/dogfood-update.sh --apply`, vérifier que seules les deux copies sont mises à jour, puis relancer `tests/run-unit-tests.sh` et `check-dogfood-drift.sh`.

## 2026-10-05 — clé delivery voisine documentée

- `docs/variables.md` sépare désormais les contrôles généraux de livraison de la configuration propre à `aic-dev`.
- `delivery.pr_create_cmd` et le comportement du workflow autonome restent inchangés.

## 2026-10-04 — création
- Feature créée via `.ai/workflows/feature-new.md` en autopilote (mandat de Huy sur le chantier aic-dev).
- Scope : workflow
- Intent initial : skill aic-dev — développement autonome d'une fiche cadrée jusqu'à la PR, revue par débat AI Debate arbitrée par grille.
- Branche empilée sur `feat/review-evidence-gate` (plancher qualité, dont dépend la preuve de revue exportée du débat).
- Cockpit : `ai_debate` main `679db01`, `ai-debate-contract 1` (new, status --json, contract-version, --codex-args).

## 2026-10-04 — implémentation

Worktree `feat/aic-dev-skill` (empilée sur `feat/review-evidence-gate`, HEAD `c9e4e84`), rien de commité.

### Livré
- Procédure `template/.ai/workflows/dev.md.jinja` (rendue `.ai/workflows/dev.md`) : préconditions, configuration, huit étapes (worktree `aic/<scope>-<id>`, `dev-plan`, implémentation, gate et `check-baseline-regression.sh`, débat, lecture de l'issue par `outcome`, preuve puis `aic-ship`, commit, push et PR, cas D), lot, reprise `/aic-dev --resume`, règles non négociables. La grille est citée (`.ai-debate/grids/v1.md` du cockpit), jamais recopiée.
- Skills `aic-dev` : `{template/,}.{claude,agents}/skills/aic-dev/{SKILL,workflow}.md[.jinja]` (wrapper mince, modèle `aic-dev-plan`, sans `disable-model-invocation`, `description` sans « : »), parité vérifiée.
- Route `aic.sh dev` (stable, 11 routes) : préconditions locales et configuration lues, version de contrat si le cockpit est joignable, code 0, ne lance que `ai-debate contract-version` ; aide, second `case`, manifeste de surface, fiche `core/aic-surface-canonical`.
- Configuration : `project_config_scalar` et `debate_max_turns` dans `_lib.sh` (variable > `.ai/project/config.yml` > `.ai/config.yml`) ; clés `debate.cockpit_path|codex_args|claude_args|max_turns` (défaut 10) et `delivery.pr_create_cmd` ; variables `AI_CONTEXT_DEBATE_COCKPIT|CODEX_ARGS|CLAUDE_ARGS` ; documentées dans `docs/variables.md`.
- `initiative-contract` : section « Proposer un lot : la ligne `Exécution` » et exception du `go` (commit, push, PR de ce run ; jamais un merge ; jamais détecté lexicalement).
- Nudge du reminder : une ligne quand le cockpit est configuré, sans `vcs_*` ni stdin.
- Comptes 10 → 11 : GLOSSARY (+ miroir), getting-started, upgrading, WATCH_PROMPT, README, README_AI_CONTEXT (+ miroir), `copier.yml`, `core/aic-surface-canonical`, smoke (skills et 12 workflows).
- Tests : `tests/unit/test-debate-config.sh` (configuration, nudge, route `dev` avec faux cockpit, absence de `/Users/`), `test-pre-turn-reminder-compact.sh` étendu (budget avec nudge), smoke (`aic.sh dev`).
- Décision d'inversion écrite dans `workflow/aic-frame-external-reference` (done) : ligne d'historique et invariant nuancé.

### Écarts et décisions d'implémentation (détail dans la fiche)
- Revue sur l'**index** du worktree (`--staged`), diff joint dans le contexte (les agents du cockpit n'ont pas `git`) ; `--base`/`--head` ne décrivent que les commits déjà faits.
- **Une ronde de correction** par run, non prévue par le cadrage : à confirmer au dogfood.
- Précondition ajoutée : fiche présente dans la base d'intégration. Pas de `--degraded-review`.
- `awaiting_judge`, `not_started`, `human_arbitrated` et toute valeur inconnue traités comme cas D (hors table du brief).
- Calling convention de `delivery.pr_create_cmd` par variables d'environnement `AIC_PR_*`, choisie ici (le cadrage ne la fixait pas).
- `status: draft` conservé sur la fiche.

### Fiches couvrantes tracées (fraîcheur `--worktree` et `--staged` simulé)
`core/aic-shell-frontmatter-scalar`, `core/feature-index-cache`, `workflow/pre-turn-reminder`, `quality/smoke-test`, `workflow/agent-behavior`, `product/readme-positioning`, `core/vcs-provider-abstraction`, `core/template-engine`, `workflow/aic-release`, `product/ai-context-stability-migration`, `workflow/ecosystem-usage-watch` (worklogs) ; `workflow/intentional-skills`, `core/aic-surface-canonical`, `workflow/aic-frame-external-reference` (historique).

### Lignes proposées pour la release v1.8.0 (non écrites : CHANGELOG, MIGRATION, PROJECT_STATE)
- CHANGELOG, Ajouté : « **workflow/aic-dev-skill** — skill `aic-dev` (11e) : développement autonome d'une fiche cadrée jusqu'à la PR (plan, implémentation, gate, revue par débat AI Debate arbitrée par grille, commit, push, PR ; liste fermée de cas D rendue par une PR brouillon ; jamais de merge). Route `aic.sh dev`, clés `debate.*` et `delivery.pr_create_cmd`, variables `AI_CONTEXT_DEBATE_*`. »
- CHANGELOG, Modifié : « **workflow/aic-dev-skill** — `initiative-contract` : ligne `Exécution : aic-dev | en session` dans toute proposition de lot, `go` valant accord pour commit, push et PR de ce run ; reminder : nudge d'une ligne quand `debate.cockpit_path` est configuré ; `_lib.sh` : `project_config_scalar`, `debate_max_turns`. »
- MIGRATION `## v1.7 → v1.8` : « Aucune migration obligatoire. `copier update` ajoute le skill `aic-dev`, le workflow `dev` et la route `aic.sh dev` (ajout MINOR de la surface gelée : 11 skills, 11 routes stables). Pour activer le run autonome, poser dans `.ai/project/config.yml` `debate.cockpit_path` (chemin absolu du dépôt AI Debate, contrat `ai-debate-contract 1`), si besoin `debate.codex_args` / `debate.claude_args`, et `delivery.pr_create_cmd` ; sans eux le skill propose la session. »
- PROJECT_STATE : ligne 64 « `stable` (10 intentions) » → 11 ; version et comptes de skills au tag.

### Vérifications
Smoke vert ; 79 tests unitaires verts (boucle complète) ; shellcheck `-S error` propre ; drift, parité, shims, miroir verts ; `check-features --no-write`, `check-feature-docs --strict` (repo-wide et fiche), `check-feature-coverage --strict`, fraîcheur `--worktree --strict` et simulation `--staged --strict` (index temporaire) verts. Démonstration `aic.sh dev` dans un scaffold temporaire, avec et sans cockpit.
Limite : le checkout local `ai_debate` (`main` 855d889) est en retard sur `origin/main` (679db01) et n'a pas `contract-version` : `aic.sh dev` le déclare « contrat incompatible ». Le contrat 1 se lit dans le worktree `ai_debate.worktrees/contrat-cli`.

## 2026-10-04 — corrections après revue croisée

Revue croisée Codex : `blocked`, six constats vérifiés et endossés. Corrigés dans le même worktree (template puis `dogfood-update --apply`), rien de commité.

1. **Cas D sans commit ni PR brouillon** : `dev.md` étape 8 réécrite. Le travail reste dans le worktree (index conservé), le dossier est écrit dans `<docs_root>/features/<scope>/<id>/decision-requise.md` (date, étape et motif, base figée, enjeu, options et conséquences, recommandation, une question, liens), la fiche passe en `progress.blockers` + `resume_hint`, le rapport de fin de run nomme le fichier. `AIC_PR_DRAFT` retiré (procédure, `docs/variables.md`, fiche). Un push refusé après commit se défait par `git reset --soft "$BASE_SHA"`. Fiche : Comportement attendu, Contrats, Invariants, UX, Décisions mis à jour.
2. **Reprise sur base figée** : le SHA de la branche d'intégration est noté au départ (état du run, worklog, `decision-requise.md`). `--resume` vérifie que `HEAD` vaut la base (sinon cas D « reprise impossible »), supprime `decision-requise.md`, restage tout et recalcule l'empreinte sur l'ensemble du changement ; une nouvelle revue porte sur ce delta complet. Aucun commit avant l'étape 7.
3. **Décision automatique jamais réécrite** : plus de reformulation de la copie ; contradiction entre l'issue et le texte, ou `invalid` de `check-review-evidence.sh`, ⇒ cas D « verdict contradictoire ».
4. **Secrets** : avant `ai-debate new`, scan des lignes ajoutées et supprimées du diff (et de `question.md` / `context.md`) par une commande `grep -E` donnée dans la procédure (`SECRET_RE`, même famille que le cockpit, `Bearer`/`Basic` limités à 16 caractères pour épargner la prose). Correspondance ⇒ cas D « secret dans le delta », rien n'est transmis, jamais de contenu recopié. Le motif est extrait de `dev.md` et testé (8 positifs, 5 négatifs).
5. **Plafond de taille** : plus de résumé de repli ; au-delà de 120 000 octets de diff ⇒ cas D « lot trop volumineux pour une revue autonome, découper la fiche ».
6. **Opt-out des arguments** : `project_config_has` (nouveau, `_lib.sh`) distingue absent et explicitement vide ; `project_config_scalar` fait gagner le premier fichier qui déclare la clé, vide compris. La procédure transmet `--codex-args ""` / `--claude-args ""` quand la clé ou la variable est définie vide, rien quand elle est absente. `aic.sh dev` affiche « vide explicite ». Tests dans `test-debate-config.sh`, `docs/variables.md` aligné.

Vérifications rejouées : voir le rapport de fin de session (smoke seul, boucle unitaire, shellcheck, drift et parité, checks de fiches, démonstration, `git status`).

## 2026-10-04 — seconde passe de revue croisée
- Codex (seconde passe, effort medium) : les six constats de la première passe sont fermés ; un nouveau
  constat élevé — le scan de secrets ne retenait que les lignes `+`/`-` du diff alors que le diff entier
  (lignes de contexte comprises) et la sortie de gate sont transmis au cockpit. Corrigé en session : scan
  de tout `delta.diff`, puis de `question.md` et `context.md` en entier, sans filtre de préfixe ; test
  « ligne de contexte » passé de `miss` à `hit`, cas « sortie de gate » ajouté. Revues archivées sous
  `aic-dev-skill/revues-croisees/`.

## 2026-10-04 — DONE

### Evidence
- Tests : `bash tests/smoke-test.sh` ✅ ; `for t in tests/unit/*.sh` ✅ (79) ; shellcheck `-S error` ✅
- CI GitHub PR #5 : check et smoke-test verts sur ubuntu et macos après le correctif `243a272` (course SIGPIPE de `adverse-review.sh usage`)
- Revue croisée Codex en deux passes, sept constats fermés (`aic-dev-skill/revues-croisees/`)
- Démonstration : `aic.sh dev` contre le cockpit réel lit `ai-debate-contract 1`

### Livraison
- Commits `fdf7fbd`, `243a272`, PR qhuy/ai_context#5 mergée (`0fe8ae4`) ; publiée en v1.8.0. Premier run réel d'`aic-dev` : dogfood à suivre.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`dev.md` : revue proportionnée au risque. Nouvelle section « NIVEAU DE REVUE » et étape 5 « Niveau puis revue » : `risky` garde le débat inchangé (sous-étapes renumérotées 1 à 4, preuve avec `level: risky`), `standard` fait une passe `adverse-review.sh` sans débat, `trivial` une relecture en session déposée ; cas D ajoutés (`REVIEW_LEVEL: error`, repli adverse en `standard`, cockpit injoignable en `risky`) ; le cockpit n'est exigé que pour un delta `risky`.

## 2026-10-04 — correctifs du dogfood

Correctifs des 29 écarts du premier run réel (fiche témoin `quality/ci-windows-yq-install`, PR qhuy/ai_context#6) ; décisions du lead détaillées dans « Correctifs du dogfood » (Décisions) et les Contrats. Livré : `dev.md` (délai par tour `debate.timeout_seconds`, `debate.grid_version`, `agent_unavailable` en cas D, cas D hors du dépôt dans `<worktree>.run.d/`, reprise `--next`/`arbitrate`, plan avec `features-for-path`, index OKF avant empreinte, préconditions en worktree jetable, `--no-track`, gate `--staged`, contexte du débat avec sorties jointes au format « Sortie jointe par l'orchestrateur », ronde de preuve, en-tête de preuve à sept champs, export de la discussion, URL de PR consignée par un commit worklog seul, cases « À vérifier avant merge », extraits sous bash) ; `_lib.sh` (`debate_timeout_seconds`, `debate_grid_version`) ; `aic.sh dev` (affichage) ; `check-baseline-regression.sh --reuse` ; message de remède de `check-feature-freshness.sh` ; `docs/variables.md`. Tests : `test-debate-config.sh`, `test-check-baseline-regression.sh`, `test-check-feature-freshness.sh`, `test-check-review-evidence.sh` étendus.

## 2026-10-04 — corrections après revue croisée

`dev.md` : la preuve (tous niveaux) et la discussion s'écrivent et se scannent hors du dépôt (`$TMP/export/`) avant toute copie dans le dossier des preuves ; une correspondance ne copie rien et mène au cas D ; le cas D n'exécute plus aucun `git add`. Détail des autres corrections (calcul du niveau) dans la fiche `quality/review-depth-by-risk`.

## 2026-10-04 — `--reuse` coupé quand les fiches sont ignorées

Ligne « Outils » complétée : `check-baseline-regression.sh` ne mémorise rien quand le dossier des fiches est ignoré par git (fiches hors empreinte). Porté par `quality/review-evidence-gate` (débat AI Debate 0033).

Écart documentaire consigné (débat 0035, point 5) : `.ai/workflows/dev.md` décrit `--reuse` sans nommer l'exception « fiches ignorées par git ⇒ aucune réutilisation, la suite est rejouée ». Comportement fail-safe (plus de travail, jamais un faux vert) ; la précision dans `dev.md` reste à faire dans un lot du scope `workflow`.

## 2026-10-04 (soir) — révision : préconditions, cas D, conventions, tests dérivés
- Demande : révision du cadrage bob-cadrage (décisions 13 à 17), partie ai_context, après la partie
  ai_debate (branche `feat/budget-par-discussion` : plafond d'itérations par discussion, grille v3).
- Critère « dépôt qui contient du code » mesuré avant d'écrire : le périmètre `coverage` seul classait
  ticketing.apps sans code (racines par défaut `src/app/lib`, code sous `Apps/` et `Services/`), l'extension
  seule classait bob-cadrage avec code (scripts `.py` de skills et de `.docs/`). Critère retenu (union :
  périmètre coverage, ou extension de code hors dossiers exclus, dossiers cachés de premier niveau et racine
  documentaire) : bob-cadrage `absent`, ticketing.apps, fxp.accesscontrol, ai_context et ai_debate
  `present`. Implémenté par `repo_code_presence` (une passe awk ; défauts du périmètre factorisés avec
  `path_in_coverage_scope`) et exposé par le champ `code=` de `BASELINE: skipped`.
- `aic.sh dev` : ligne « non-régression » par `check-baseline-regression.sh --plan` (n'exécute rien).
- `dev.md` (et miroir template) : précondition 8, étape 4 (`skipped` toléré seulement avec `code=absent`,
  gate rouge après correction = « échecs répétés »), étape 3 (tests dérivés avant le code, table de
  couverture, dépendance nouvelle = cas D), étape 2 (référentiel de conventions, `conventions=`), étape 5
  (liste nommée dans `question.md`, déclaration de couverture en (4) de `context.md`), liste D (trois
  ajouts), grille v3 par défaut. `initiative-contract.md` : raison de session ajoutée.
- Tests rouges d'abord : `test-check-baseline-regression.sh` (9 échecs), `test-debate-config.sh`
  (10 échecs), `test-aic-dev-workflow-contract.sh` (32 échecs sur origin/main) ; verts après.
- Hors périmètre, décision ouverte : faire passer à `aic-dev` `new --max-iterations` et `add-context`
  (ronde de correction dans la même discussion) une fois la PR ai_debate tranchée.
- Passe adverse Codex (`adverse-review.sh --staged`, verdict `blocked`, un constat prouvé) : `git ls-files`
  sans `-z` échappe les chemins non ASCII (`core.quotePath`) ; un code rangé sous un dossier accentué
  passait pour absent, donc `aic-dev` restait proposable sans suite complète. Correction : lecture en
  `-z` (awk sans sortie anticipée, pour ne pas faire échouer git en SIGPIPE sous `pipefail`) ; tests
  « dossier accentué » et « guillemet et espace » ; version indexée : `absent`, corrigée : `present`.
- Seconde passe adverse Codex (`blocked`, deux constats prouvés) : chemin avec saut de ligne classé
  documentaire ⇒ `unknown` (test ajouté, version indexée `absent`, corrigée `unknown`) ; trace de
  réutilisation manquante ⇒ fiche de capacité `core/aic-shell-repo-code-presence` (type contract,
  `aic-shell/repo-code-presence`), `depends_on` ajouté ici.
- Troisième passe adverse Codex (`blocked`, un constat prouvé) : un fichier caché à la racine
  (`.application.py`) était traité comme un dossier d'outillage. L'exclusion porte désormais sur les
  chemins sous un dossier caché de premier niveau seulement ; test ajouté.
- Quatrième passe adverse Codex (`go avec réserves`, deux constats majeurs corrigés) : la précondition 8
  et l'étape 4 passent la base annoncée (`--base=origin/<base>`) au lieu de la deviner (une base
  `develop` donnait `base-introuvable`) ; `aic.sh dev` vérifie que la grille choisie existe dans le
  cockpit (raison « grille v3 absente du cockpit ») ; tests ajoutés.
- Cinquième passe adverse Codex (`go avec réserves`, un constat majeur) : l'appel de livraison
  (`aic-ship`, `--reuse`) passe aussi `--base=origin/<base>` ; `aic.sh dev`, qui ne connaît pas la base de
  la proposition, est documenté comme une orientation sur la base par défaut (la précondition lancée
  avec `--base` fait foi). Pas d'option `--base` ajoutée à la route (surface inchangée). Aucune passe
  adverse après cette correction documentaire.

## 2026-10-05 — ronde de correction dans la même discussion (décision 16)

- Contrat du cockpit lu, pas deviné : `bin/ai-debate new --help` (`--max-iterations`, entier ≥ 5,
  `--arbitration auto` requis), `add-context --help` (`--context-file`), `status --help` (`--json`) ;
  `.ai-debate/workflow.md` (« Dépôt complémentaire », « Issue lisible », `iteration` / `max_iterations`) ;
  `tests/test_iteration_budget.py` et `tests/test_deposit.py` (renvoi du juge au tour 5, dépôt
  `before_turn=6`, huit tours dans une discussion, refus = code 2). `lib/ai_debate/runtime.py`
  (`execute_run`) ne s'arrête pas au renvoi du juge : d'où la boucle tour par tour de l'étape 5.3.
- `dev.md` (et miroir) : clé `debate.max_iterations` (table, lecture, précondition 4), `new
  --max-iterations`, boucle `run --max-turns 1` + `status --json` arrêtée au renvoi du juge, ronde de
  correction par `add-context` (refus = cas D `error`), plafond atteint = cas D « budget de tours épuisé »,
  fichier d'état (`round`, `deposit_before_turn`, `fingerprint`), reprise sur la même discussion, export de
  la discussion après dépôt.
- `_lib.sh` : `debate_max_iterations` (défaut 8, illisible ⇒ code 1, jamais le défaut) ; `aic.sh dev`
  l'affiche et fait proposer la session si illisible ; `docs/variables.md`, `MIGRATION.md`.
- Exception « fiches ignorées » de `--reuse` nommée dans `dev.md`, les quatre workflows `aic-ship` et l'aide
  de `check-baseline-regression.sh` (aide affichée jusqu'à la fin de l'en-tête au lieu de la ligne 50).
- Tests rouges d'abord : `test-debate-config.sh` (15 échecs), `test-aic-dev-workflow-contract.sh`
  (20 échecs) ; verts après.
- Passe adverse Codex (`adverse-review.sh --staged`, modèle forcé `gpt-6-astra` par adaptateur, verdict
  `blocked`, deux constats prouvés) : (1) l'empreinte corrigée était notée avant le dépôt, une reprise après
  un arrêt entre les deux relançait le débat sans les preuves du delta corrigé ⇒ `pending_fingerprint`
  jusqu'à la ligne `CONTEXT:`, reprise qui termine le dépôt avant tout tour ; (2) la boucle forçait
  `NEXT="$AUTHOR"`, alors que le cockpit refuse tout autre agent que l'indisponible
  (`lib/ai_debate/prompts.py`) ⇒ `FIRST_AGENT` / `FIRST_PREV` posés par la reprise, `prev_outcome` noté
  après chaque tour. Assertions ajoutées à `test-aic-dev-workflow-contract.sh` (rouges sur l'ancien
  `dev.md`, vertes après) ; boucle extraite de `dev.md` jouée contre un faux cockpit : renvoi du juge
  détecté au tour 5, reprise par le reviewer, consensus sans renvoi.
- Seconde passe adverse Codex (`go avec réserves`, intégrité intacte, un constat majeur prouvé) : la reprise
  après budget épuisé ne restaurait ni l'agent ni l'issue précédente, un renvoi du juge au premier tour
  repris passait inaperçu ⇒ `FIRST_AGENT` = `.next_agent`, `FIRST_PREV` = `.outcome` lus juste avant la
  relance ; assertion ajoutée ; boucle jouée contre le faux cockpit (`FIRST_PREV=awaiting_judge` :
  `RENVOI=1` au premier tour). Pas de troisième passe adverse après cette correction documentaire.

## 2026-10-05 — A2 : workflow aic-dev allégé

- Périmètre : lot A2 du cadrage `workflow/dev-autonome-revue-par-debat`, décisions 13 à 18, sans exécuter `aic-dev`, AI Debate ni passe adverse.
- Recherche de réutilisation : trois recherches Feature Mesh sans candidat (`sonde agents ai-debate probe-only bash`, `boucle débat tour par tour status json`, `export preuve revue discussion ai-debate`) ; recherche documentaire bornée : cette fiche/worklog seulement pour sonde/boucle, rien pour export ; recherche de code ciblée : aucune commande existante. Racine canonique confirmée : `.ai/scripts` (`aic-shell`). Réutilisation de `_lib.sh`; création des trois commandes seulement.
- Mesure avant : `.ai/workflows/dev.md` = 341 lignes, 57 752 octets ; miroir = 341 lignes, 57 792 octets (`wc -l -c`).
- Tests dérivés rouges : `test-aic-dev-probe.sh`, `test-aic-dev-debate-loop.sh`, `test-aic-dev-export-evidence.sh` échouent tous en code 127, scripts absents (`/tmp/a2-derived-red`).
- Implémentation : `aic-dev-probe.sh` exécute la vraie sonde configurée ; `aic-dev-debate-loop.sh` encapsule `run --max-turns 1` + `status --json`, détecte le renvoi et garde `prev_outcome`; `aic-dev-export-evidence.sh` scanne, copie et indexe les preuves. Chaque commande a son miroir Jinja et son test avec chemin nominal et erreur/arrêt.
- Structure : `dev.md` porte le nominal ; `dev-annexe.md` est chargé seulement pour débat risqué, ronde, cas D, lot ou reprise. La table de l'annexe relie chaque obligation ancienne, conservée ou déplacée, à son emplacement.
- Table de couverture : sonde configurée et propagation d'échec → `tests/unit/test-aic-dev-probe.sh`; boucle tour par tour, délai, renvoi, état et status invalide → `tests/unit/test-aic-dev-debate-loop.sh`; export/indexation, blocage secret, arguments couplés → `tests/unit/test-aic-dev-export-evidence.sh`; parité, décisions 13–17, annexe et limite de taille → `tests/unit/test-aic-dev-workflow-contract.sh`; décision 18 → non couverte ici, déjà livrée et validée par le lot performance antérieur selon le cadrage.
- Mesure après auto-relecture : `.ai/workflows/dev.md` = 122 lignes, 13 221 octets ; annexe = 191 lignes, 18 931 octets ; table durable = 85 règles. La cible de moins de 200 lignes porte bien sur le parcours nominal.
- Auto-relecture contre `.ai/review/common.md` : exactitude renforcée par la restitution de `git fetch`, de la raison `--no-track`, de la clé complète de réutilisation de la non-régression, de l'expression exacte de scan et de la matrice exhaustive des issues ; robustesse renforcée par validation de l'identifiant de discussion et des états de reprise, remise à zéro du code de tour, refus d'une empreinte de preuve divergente et refus d'écraser une preuve différente ; aucun constat restant après correction. Aucun vrai agent n'a été lancé, conformément à la mission.
- Tests ciblés finaux : 4/4 verts (`/tmp/a2-targeted-final-2`) ; `shellcheck -S error`, fiche stricte, fraîcheur worktree, parité des skills, shims, maillage des fiches et rendu dogfood des trois profils verts. La gate complète est laissée au coordinateur pour exécution séquentielle dans le worktree partagé.

## 2026-10-05 — validation complète du lot A2

- La suite globale a détecté une assertion textuelle restée sur l’ancien emplacement du motif de secrets. `test-debate-config.sh` lit désormais l’annexe, vérifie le même motif dans le script d’export et contrôle aussi les nouveaux miroirs contre les chemins locaux.
- Le test conserve tous ses cas de détection et de faux positifs ; aucune assertion comportementale n’est retirée. Rejeu de la suite complète et des validations demandé avant le commit.

- Auto-relecture d’intégration : une collision de discussion pouvait refuser après copie/indexation d’une nouvelle preuve. Cas rouge reproduit, puis contrôle des deux destinations placé avant toute mutation ; le test exige aussi l’absence de nouvelle preuve et un index inchangé. Cette correction est incluse dans A2 et son miroir.

## 2026-10-05 — gate finale A1/A2 et auto-relecture

- Delta définitif : suite complète 85/85 en 48 s ; smoke PASS en 61 s ; non-régression `BASELINE: ok reason=suite-verte` en 49 s. ShellCheck comme la CI : 165 fichiers, code 0.
- Parité des skills, shims, rendu dogfood des trois profils, structure du mesh sans écriture, fiches A1/A2 strictes et fraîcheur staged : verts. Journaux complets conservés dans le dossier sibling `gate-logs-aic-dev-allege`.
- Auto-relecture contre `.ai/review/common.md` : les tests gardent les cas de secrets, le scan de l’export est identique à celui de l’annexe, et les collisions de destination refusent avant copie/indexation. Aucun constat restant après ces corrections. Le classement de fraîcheur conserve le propriétaire unique obligatoire ; la trace d’un fichier partagé doit rester juste, ce que la présence documentaire seule ne prouve pas.
- Publication en attente : aucune revue adverse ni débat, conformément à la mission sans Claude ; PR à ouvrir en brouillon avec « Revue adverse à faire par Claude avant merge ». Run témoin et pilote hors mission.

## 2026-10-05 — Complément A1 : co-propriétaires dans la description de PR

- HANDOFF depuis `quality/doc-freshness`, explicitement demandé : l'étape 7 de
  `dev.md` et son miroir reprennent les lignes `CO-OWNER-UNTRACED:` du dernier
  contrôle du delta livré sous « Fiches co-propriétaires non tracées, à confirmer ».
- Aucune rubrique vide ; capture de stdout/stderr par `aic-ship` sans perte du
  code retour. Le script d'export ne construit pas la description et reste inchangé.
- Test dérivé : `test-aic-dev-workflow-contract.sh`, rouge avant (18 assertions),
  résultat après et restriction de la copie `.agents` dans le rapport de
  `quality/doc-freshness`. Aucun commit ni push, conformément à la demande.

## 2026-10-06 — correction P1 des replis qualifiés et des faux renvois

- Mission : corriger uniquement les deux P1 de la revue de cohérence, sans traiter les quatre P2, sans lancer de vraie CLI IA ni de débat. Scope primaire `workflow/aic-dev-skill` ; HANDOFF explicite et autorisé vers `core/aic-review-adverse-ai` pour l'extension compatible du script partagé.
- Réutilisation recherchée avant extension : `features-search.sh` sur le rappel auteur qualifié et la progression d'un tour, puis `docs-search.sh` et `rg` ciblé. Aucun fournisseur Feature Mesh supplémentaire ; réutilisation retenue de `available=` produit par `aic-dev-probe.sh`, de `invoke_readonly_agent` dans `_lib.sh` et du script existant `aic-dev-debate-loop.sh`. Aucune nouvelle racine ni dépendance.
- Contrat cockpit vérifié dans le dépôt `ai_debate` après lecture de son `.ai/index.md` : `status --json` expose `iteration` via `played_iterations` et `last_turn_id` via le dernier événement de tour agent. Un événement `agent_unavailable` n'est pas un tour ; l'issue terminale reste néanmoins lisible dans le statut.
- Rouge conservé hors dépôt : `red-debate-loop.txt` prouve l'ancien faux positif exact, `run_rc=23`, statut inchangé, `played=1 renvoi=1`, code final 0. `red-adverse-review.txt` montre les options auteur refusées en code 2, aucun triple auteur transmis et aucune preuve `risky` non croisée produite.
- Correction : le workflow extrait le triple du fournisseur auteur depuis `available=` et le transmet séparément. La boucle relève le statut avant/après chaque `run` ; un renvoi exige à la fois une hausse d'`iteration` et un changement de `last_turn_id`. Compteur seul, identifiant seul ou statut inchangé rendent `tour-non-progresse`. Une issue terminale valide reste acceptée même si `run` est non nul.
- Couverture : `test-adverse-review.sh` couvre reviewer initial, binaire adverse absent, panne après invocation, séparation stricte des triples, compatibilité sans options et preuve `risky`/`crossed: no`. `test-aic-dev-debate-loop.sh` couvre les trois absences de double progression et un `consensus_auto` après `run_rc=23`. `test-aic-dev-workflow-contract.sh` couvre le câblage, la règle des deux marqueurs et les miroirs.
- Validation ciblée individuelle : les trois tests sont verts. La gate complète et la revue indépendante sont laissées à l'intégrateur ; aucune preuve de gate/revue globale n'est revendiquée ici.

## 2026-10-06 — release v1.12.1

- Entrée CHANGELOG `[1.12.1]` (PATCH) : cockpit AI Debate optionnel à tous les niveaux, sonde directe des CLI, revue `risky` par revue adverse sans cockpit. PR #16.

## 2026-10-06 — validation intégrateur du correctif P1

- Delta relu : `sha256:468d55760c342422a92724be55eb7fb4bf94b2693fa0d1259a40d24c763af2f4`. Relecture Codex indépendante du producteur : `go avec réserves`, aucun nouveau blocage sur les deux P1. Rapport de session dans `workflow/aic-dev-skill/review/2026-10-06-468d5576.md` ; aucune invocation adverse ou débat réelle.
- Gate demandée par la mission : suite complète 87/87 (71 s rapportées), smoke PASS, baseline `ok reason=suite-verte`, parité skills/shims/dogfood, fiches strictes, fraîcheur staged et ShellCheck scope CI (167 fichiers) verts. Les 15 contrôles structurels sont verts ; métadonnées finales revérifiées ensuite.
- Réserves : les quatre P2 précédents restent hors lot. Selon la mission utilisateur, livraison en PR brouillon avec « Revue adverse à faire par Claude avant merge ». La preuve de session ne revendique pas satisfaire le niveau mécanique `risky` ; les fiches restent en `review`.

## 2026-10-06 — reprise autorisée des corrections secondaires

Le go utilisateur après la proposition de poursuivre les remarques secondaires autorise leur correction sur la branche de la PR 17. Exécution en session : la mission exclut les CLI IA et débats réels ; validations par doublures locales, auto-relecture et PR brouillon.

HANDOFF explicite : scope primaire `workflow/aic-dev-skill` conservé ; extension documentaire vers `core/aic-surface-canonical` pour l'orientation de `aic.sh dev`, incluse dans les remarques validées par ce go. Fichiers : `.ai/scripts/aic.sh`, son miroir, test de surface et fiche/worklog core. Objectif : réserver la validation du cockpit au débat effectivement choisi, sans modifier les autres routes. Risque : rendre admissible un débat incompatible ; les préconditions du chemin risqué restent à contrôler au moment de son choix. La fiche core doit être rouverte avant modification de son worklog scellé.

## 2026-10-06 — correction des quatre P2 de cohérence

- Scope primaire `workflow/aic-dev-skill`. HANDOFF autorisé vers `core/aic-surface-canonical` pour l'orientation de la route publique. Aucune CLI IA, revue adverse réelle ni discussion AI Debate lancée.
- Recherche de réutilisation avant extension : Feature Mesh sans candidat pour la persistance atomique de l'état et l'export transactionnel ; recherche documentaire sans utilitaire dédié ; recherche ciblée dans `.ai/scripts` sans rollback réutilisable. Choix : étendre les trois scripts existants sous la racine canonique `.ai/scripts`, réutiliser `project_config_scalar`, les primitives de sonde directe de `_lib.sh` et le stockage natif de l'index par `git ls-files --stage` / `git update-index --index-info`. Aucune nouvelle racine ni dépendance.
- Boucle : parent, lisibilité et capacité d'écriture du fichier d'état sont validés avant le premier tour ; chaque mise à jour est atomique et son échec est propagé avec `played`. Les codes non nuls de `run` restent distincts de la progression et des issues terminales.
- Export : les deux destinations sont prévalidées avant mutation, y compris chemins ignorés et entrées présentes seulement dans l'index. En cas d'échec de copie ou d'indexation, seules les deux entrées d'index sont restaurées et seuls les fichiers créés par l'export sont supprimés. Les marqueurs de création sont armés avant `cp`, donc un fragment écrit avant code non nul est aussi retiré.
- Cockpit : la sonde n'appelle `run 0000` qu'après `contract-version` égal à `ai-debate-contract 1`; sinon elle emploie les CLI directes en lecture seule. `aic.sh dev` affiche la santé sans bloquer l'orientation. Le workflow valide contrat, grille et plafond seulement quand deux fournisseurs et le niveau `risky` conduisent réellement au débat.
- Sorties `risky` : le statut et `consensus_auto` ne concernent que le débat lancé. Une revue adverse en `go|go avec réserves` exporte sa preuve seule. Un `blocked` rejoue gate, non-régression, staging, empreinte, niveau avec plancher `risky`, sonde et revue adverse neuve, sans discussion ni `add-context` ; une seule ronde reste admise.
- Rouge initial : les cinq tests ciblés échouent dans `p2/red-targeted-2` sur état non validé, export partiel, orientation bloquée, contrat incomplet et cockpit incompatible. Rouge complémentaire : `p2/red-export-partial-output.txt` prouve qu'un fragment de discussion survivait à un `cp` partiel.
- Vert final : `p2/green-targeted-final-output.txt`, cinq tests sur cinq ; clarification empreinte/niveau dans `p2/green-contract-clarification-output.txt`, un test sur un. Les assertions comparent le statut complet, toutes les entrées d'index et le diff indexé d'un ajout utilisateur sans rapport.
- Table de couverture : état avant tour, refus d'écriture et échec après tour → `test-aic-dev-debate-loop.sh`; ignore, index-only, copie partielle et second `git add` → `test-aic-dev-export-evidence.sh`; cockpit incompatible sans appel au cockpit → `test-aic-dev-probe.sh`; orientation standard et diagnostics → `test-debate-config.sh`; séquences débat/adverse jusqu'à l'export et plancher `risky` → `test-aic-dev-workflow-contract.sh`.
- Les contrôles complets, la revue indépendante et la revue Claude avant merge restent à produire par l'intégrateur ; aucune gate globale n'est revendiquée ici.
- Relecture ciblée R6 : la liste générale des cas D qualifie désormais « pour un débat, issue autre que `consensus_auto` » ; le verdict `go` d'une revue adverse n'est pas une issue de cockpit. Rouge puis vert conservés dans `p2/red-contract-casd-output.txt` et `p2/green-contract-casd-output.txt`.
- Auto-relecture contre `.ai/review/common.md` : préconditions et erreurs sont explicites ; les mutations partielles de fichiers et d'index ont un rollback ciblé testé ; aucun secret ni nouvelle dépendance ; la compatibilité des appels sans cockpit et des routes reste couverte. Contrôles ciblés finaux : syntaxe bash, ShellCheck niveau erreur, deux fiches strictes, parité des skills, manifeste de surface, rendu dogfood et `git diff --check` verts (`p2/final-checks-summary.txt`).
- Refix R5 après relecture : `debate.codex_args` et `debate.claude_args` sont opaques et découpés par le cockpit ; aucun parseur partiel n'est ajouté. Sans table `review_<niveau>`, ils restent compatibles seulement avec un cockpit au contrat 1. Cockpit absent ou incompatible : code 40 et remédiation `configurer debate.review_<niveau>`, sans appel direct ni remplacement par les défauts. Une table explicite garde la priorité et permet le repli direct. Le rouge de substitution est dans `p2/red-probe-legacy-output.txt`; le vert final des cinq tests est dans `p2/green-targeted-legacy-final-output.txt`.
- Harmonisation normative : la fiche, `dev.md`, l'annexe et `docs/variables.md` décrivent les deux chemins de sonde, l'orientation informative, le refus du legacy opaque hors cockpit compatible, le repli adverse pour grille ou plafond invalides et l'export de discussion réservé au débat. Les formulations historiques datées restent comme trace de leur époque.

## 2026-10-06 — validation intégrateur des corrections secondaires

- Empreinte relue : `sha256:f362346e0d0a08642c12072dbfaddc2e818ce6ebc111d577f886ebb4b513b53f`. Verdict Codex indépendant : go, aucun constat bloquant restant. Rapport de session : `workflow/aic-dev-skill/review/2026-10-06-f362346e.md`.
- Suite complète sur runtime final : 87/87, 100 s rapportées ; smoke PASS ; baseline `ok reason=suite-verte` ; 16 contrôles structurels verts, fraîcheur staged et fiches strictes revérifiées. Ajustements finaux des tests de citation et permissions rejoués avec succès, sans changement du runtime.
- Avertissement documentaire informatif : index Markdown core/global/workflow périmés. La preuve `source: session` reste insuffisante pour la gate mécanique risquée, conformément à l'exception explicite de la mission (auto-relecture, aucun vrai débat ou CLI IA, PR brouillon).
- Les corrections de cohérence sont achevées ; revue Claude et contrôles GitHub restent à confirmer avant fusion. Aucun merge ni déploiement consommateur.


## 2026-10-07 — remplacement de la condition Claude autorisé

- L'utilisateur a signalé l'épuisement de son quota Claude puis validé la proposition précise : revue formelle Codex dans un contexte neuf, avec GPT-6 Astra au niveau high, et mise à jour de la PR #17. Cet accord remplace la condition « Revue adverse à faire par Claude avant merge » de la mission initiale ; aucun débat ni appel Claude n'est requis pour cette reprise.
- Scope primaire : workflow/aic-dev-skill. Les HANDOFF déjà autorisés vers core/aic-review-adverse-ai et core/aic-surface-canonical sont maintenus pour synchroniser uniquement le suivi de livraison. Aucun comportement ni contrat runtime n'est modifié par cette entrée.
- La revue doit couvrir toute la PR depuis origin/main et produire une preuve adverse-review portant « revue non croisée ». Les preuves de session du 2026-10-06 sont conservées comme historique et ne sont pas rebaptisées.
- Les contrôles GitHub restent à confirmer avant fusion. La PR reste en brouillon ; aucune fusion, publication de version ou mise à jour des dépôts consommateurs n'est autorisée par cet accord.


## 2026-10-07 — réserve de la revue formelle corrigée

- Premier appel réel : Codex GPT-6 Astra high, processus neuf, lecture seule, aucune invocation Claude. Empreinte globale `sha256:519744e0ea944a26737699913a34f9c17431f42a0051356b0416cde145c88096`, intégrité intacte, verdict « go avec réserves ». La réserve sur le repli historique est vérifiée contre `dev.md`, la sonde et `invoke_readonly_agent` : un marqueur legacy ne transporte aucun modèle à la CLI adverse. Le rapport initial reste conservé dans `review/2026-10-07-519744e0.md`.
- Extension minimale de la sonde existante : `--for-adverse` refuse les paramètres historiques opaques sans table explicite avant toute sonde d’agent, avec code 40 et remédiation du niveau. Les appels sans cette option gardent la compatibilité cockpit. Procédure, annexe, fiche, variables et miroirs sont alignés. Aucun parseur opaque ni nouvelle dépendance n’est créé.
- Rouge : `legacy-red.log`, le garde demandé n’existait pas. Vert ciblé : `legacy-green.log` et `contract-green.log`. Les scénarios utilisent exclusivement des CLI simulées ; ils couvrent deux fournisseurs historiques, grille absente, plafond invalide, absence d’appel direct ou de resonde historique, puis reprise avec le modèle explicite annoncé. Le garde s’applique aussi aux niveaux standard/trivial.
- Recherche documentaire « legacy » partielle : aucune absence de documentation n’est déduite. Les candidats directs du Feature Mesh et le code de la sonde et de `_lib.sh` ont suffi à justifier l’extension, consignée dans la fiche.
- Une nouvelle revue formelle portera sur l’ensemble du delta de la PR, avec cette correction. Une copie Git temporaire, sans déplacement de branche ni publication, figera les fichiers indexés pour permettre cette revue avant le commit ordinaire soumis aux hooks. Seuls la preuve et les journaux, exclus de l’empreinte par le contrat existant, seront ensuite ajoutés.


## 2026-10-07 — nouvelle revue formelle validée

- 🧐 Relecteur (scripts, Codex GPT-6 Astra, high) : go, aucun constat étayé restant. Processus neuf en lecture seule, intégrité intacte, revue non croisée. Preuve brute sans modification : `review/2026-10-07-c474495a.md`, source adverse-review, niveau risky, empreinte `sha256:c474495aa50a269467d63ec539d03caeded1f3c3574957662fdc409ee6898fcc`.
- La copie de revue `3f93956e04aebc0865e10743a5fa04a03b2a0840`, issue du travail préparé sur `f6cedb6`, a figé les fichiers indexés sans déplacer ni publier la branche. La revue porte sur toute la PR depuis `8f30ada`. Le contrôle de preuve est effectué sur cette copie puis sur le commit ordinaire réel ; toute différence d’empreinte interdit la publication. Seuls preuves et worklogs, exclus par le contrat existant, sont ajoutés ensuite.
- Validation intégrateur après correction : `UNIT_TESTS: ok total=87 passed=87 failed=0 jobs=16 duration=57s logs={worktree}/codex-review-20261007/unit-logs.etbvPM`. BASELINE ok, suite verte, cache revalidé sur le delta inchangé. Distribution : smoke-test PASS. Le journal temporaire précédent a été nettoyé ; la suite complète a été rejouée et ses journaux sont cette fois conservés dans le dossier de preuves. Le relecteur vérifie syntaxe, ShellCheck, diff et miroirs et précise la limite d’écriture de son propre bac à sable.
- Journaux détaillés : dossier local `fix-aic-dev-replis-tours-20261006-evidence/codex-review-20261007`, avec `final-unit-suite.log`, `final-baseline-reuse.log`, `final-smoke.log` et les contrôles dans `final-gate`.
- Contrôles structurels mesurés :
  - `CHECK: name=shims exit=0 duration=0s`
  - `CHECK: name=skills-parity exit=0 duration=1s`
  - `CHECK: name=agent-config exit=0 duration=0s`
  - `CHECK: name=ai-references exit=0 duration=0s`
  - `CHECK: name=features exit=0 duration=20s`
  - `CHECK: name=feature-docs-all exit=0 duration=16s`
  - `CHECK: name=coverage exit=0 duration=6s`
  - `CHECK: name=freshness-worktree exit=0 duration=5s`
  - `CHECK: name=touches-breadth exit=0 duration=3s`
  - `CHECK: name=context-size exit=0 duration=1s`
  - `CHECK: name=feature-docs-workflow exit=0 duration=0s`
  - `CHECK: name=feature-docs-core exit=0 duration=0s`
  - `CHECK: name=feature-docs-surface exit=0 duration=0s`
  - `CHECK: name=dogfood-drift exit=0 duration=3s`
  - `CHECK: name=shellcheck exit=0 duration=20s`
  - `CHECK: name=diff-check exit=0 duration=0s`

- Avertissements conservés : index Markdown core, global et workflow périmés ; deux fiches co-propriétaires de `docs/variables.md` à confirmer. Les contrôles correspondants passent ; ces avertissements ne sont pas masqués.
- Le préalable Claude est remplacé conformément à l’accord utilisateur. Les contrôles GitHub restent à confirmer avant fusion ; la PR demeure en brouillon. Aucune fusion, version ni mise à jour de consommateur.


## 2026-10-07 — fusion et publication demandées par l’utilisateur

- Instruction explicite : « merge et push », après information sur la revue formelle Codex validée et les contrôles GitHub refusés pour paiement échoué ou plafond de dépenses. L’utilisateur autorise la fusion de la PR #17 dans main malgré cette indisponibilité de la CI. Cette décision remplace la restriction de fusion de la mission initiale et le préalable de contrôles GitHub avant fusion pour cette PR ; elle ne déclare pas ces contrôles verts.
- Scope primaire workflow conservé. Impact documentaire B : journal seulement ; aucun code, contrat ni modèle distribué ne change. La preuve formelle reste celle de l’empreinte globale `sha256:c474495aa50a269467d63ec539d03caeded1f3c3574957662fdc409ee6898fcc`.
- Avant intégration : base distante `8f30ada`, code publié `bffcb39`, dossier propre. Les checks de livraison et de non-régression sont revalidés sur le commit de décision avant la fusion. Le commit réel de fusion et son état seront vérifiés sur GitHub et origin/main.
- La fusion suit le mécanisme normal de GitHub, sans changement de protection, sans statut de contrôle fabriqué, sans force. Aucun tag, aucune version ni mise à jour de dépôt consommateur n’est demandé par cette instruction. Le contrôle GitHub indisponible demeure une limite de validation consignée, sans empêcher l’intégration explicitement arbitrée.

## 2026-10-09 — release v1.13.0

- Entrée CHANGELOG `[1.13.0]` (MINOR) : PR #17 (reprise, export et replis fiabilisés) et PR #18 (empreinte `sha256:` à l'export, anciennes clés refusées dès la précondition, repli auteur sans modèle par défaut). Action requise documentée dans MIGRATION.md `v1.12.1 → v1.13.0`. Fusion de la PR #18 sur instruction explicite de Huy (« go »), CI GitHub indisponible (facturation), suite locale verte.

## 2026-10-18 — release v1.15.0 (trace de copropriété)
- `CHANGELOG.md` consolidé sous `[1.15.0]` et `MIGRATION.md` titré `v1.14.0 → v1.15.0` ; aucune entrée ni comportement d'aic-dev modifié.

## 2026-10-28 — release v1.16.0 (surface traversée)

- `CHANGELOG.md` et `MIGRATION.md` : section v1.16.0 (garde-fou du modèle des sous-agents) ajoutée ; le workflow `aic-dev` ne change pas. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-11-06 — lot de tête et famille de constats récurrente

- Intention : quatre lots parallèles d'une migration réelle ont recopié le même mécanisme faute de capacité commune extraite d'avance, puis ont accumulé des revues sur la même famille de constats (pilot `.docs/pilots/2026-11-06-cout-chantier-multi-lots.md`, D3 et D4).
- Surface : `.ai/workflows/dev-annexe.md` § Lot (+ miroir template) : parallèle seulement avec des besoins disjoints, lot de tête pour un besoin partagé, famille récurrente traitée par sa cause commune, renvoi vers `subagent-contract` pour le reste du chantier. Parcours nominal `dev.md` inchangé.
- Porteur principal : `workflow/subagent-contract`.

## 2026-11-07 — release v1.17.0 (surface traversée)

- `CHANGELOG.md` et `MIGRATION.md` : sections v1.17.0 (hooks et index, revue de vérification, chantier en plusieurs lots) ; le workflow `aic-dev` garde sa propre ronde de revue (`dev-annexe.md`). Références : [core/aic-review-adverse-ai](../core/aic-review-adverse-ai.md), [workflow/subagent-contract](subagent-contract.md) ; cette fiche n'évolue pas.

## 2026-11-22 — tests isolés des variables du cockpit

`tests/unit/test-debate-config.sh`, `test-aic-dev-probe.sh` et `test-aic-dev-debate-loop.sh` effacent en tête `AI_CONTEXT_DEBATE_COCKPIT`, `AI_CONTEXT_DEBATE_CODEX_ARGS` et `AI_CONTEXT_DEBATE_CLAUDE_ARGS`. Constat : avec `AI_CONTEXT_DEBATE_COCKPIT` définie sur le poste (nécessaire depuis que `debate.cockpit_path` est vide dans le dépôt public), la variable primait sur la configuration écrite par chaque cas de test, et ces trois tests échouaient (`UNIT_TESTS: fail total=101 passed=98 failed=3`). Même convention que `test-check-review-evidence.sh` ou `test-check-baseline-regression.sh`.

## 2026-11-22 — rappel dédupliqué par défaut (surface traversée)

- `CHANGELOG.md` (entrée « Changé » sous [Unreleased], chemin de configuration corrigé en `.ai/config.yml`), `MIGRATION.md` (section de la version suivante, chemin corrigé) et `docs/variables.md` (défauts de `AI_CONTEXT_REMINDER_SESSION_DEDUP` et `context.reminder_session_dedup`) : le rappel par message est dédupliqué par défaut, sous Claude et Codex ; aucun effet sur aic-dev. Référence : [workflow/pre-turn-reminder](../workflow/pre-turn-reminder.md) ; cette fiche n'évolue pas.

## 2026-11-22 — lecture groupée de l'index (surface traversée)

- `docs/variables.md` : ligne `AI_CONTEXT_INDEX_BATCH` ajoutée ; aucun effet sur aic-dev. Référence : [core/feature-index-cache](../core/feature-index-cache.md) ; cette fiche n'évolue pas.
- `CHANGELOG.md` : entrée « Performance » sous [Unreleased] pour la lecture groupée de l'index ; aucun effet sur aic-dev.

## 2026-11-22 — retrait de la section 5 de `test-debate-config.sh`

La section 5 cherchait `/Users/` dans onze fichiers fixes du template. Elle fait doublon avec `check-text-hygiene.sh` (`quality/ci-guard`), qui lit tous les fichiers suivis, `.jinja` compris, et refuse `/Users/<nom>/` comme `/home/<nom>/` en CI et dans la suite locale. Différence assumée : une mention neutre comme `/Users/...` ou la racine seule n'est plus refusée, seul un vrai chemin personnel l'est. Le test passe de cinq à quatre sections ; le contrat de cette fiche est inchangé.

## 2026-11-23 — `dev.md` étape 4.2 : non-relance de `base-non-creee`

- `inconclusive reason=base-non-creee` (branche rouge, copie de la base impossible à créer) n'exige plus « correction puis rejeu » : NO-GO dit une fois, pas de relance tant que ni le delta ni l'environnement n'ont changé, sinon cas D. Les autres `inconclusive` sont inchangés. Origine : lot 1 de [quality/allegement-regles-fin-de-tache](../quality/allegement-regles-fin-de-tache.md).

## 2026-11-23 — `CHANGELOG.md` : entrée du lot 2 (surface traversée)

- Entrée « États de fin de tâche définis une seule fois » sous [Unreleased] ; aucun effet sur aic-dev. Référence : [quality/allegement-regles-fin-de-tache](../quality/allegement-regles-fin-de-tache.md) ; cette fiche n'évolue pas.

## 2026-11-23 — `CHANGELOG.md` : entrée du lot 3 (surface traversée)

- Entrée « Le contrat de restitution complet ne se charge plus pour un résultat simple » sous [Unreleased] ; aucun effet sur aic-dev. Référence : [workflow/agent-behavior](../workflow/agent-behavior.md) (décision du 2026-11-23) ; cette fiche n'évolue pas.

## 2026-11-23 — CHANGELOG traversé (`quality/allegement-regles-fin-de-tache`, lot 4)

- Entrée CHANGELOG du lot 4 (gate proportionnée) ajoutée sous [Unreleased] > « Changé ». `aic-dev` (`.ai/workflows/dev.md`) n'est pas modifié : c'est une procédure de livraison, qui garde la non-régression comme « Prêt à livrer ».

## 2026-11-23 — variable `AI_CONTEXT_DEV_UNATTENDED` (surface traversée)

- `docs/variables.md` : ligne de la variable qui allume l'option de chantier autonome ; `CHANGELOG.md` : entrée sous [Unreleased] > « Nouveau ». `aic.sh dev` affiche l'état de l'option ; option éteinte, aic-dev se comporte comme avant. Référence : [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 2) ; cette fiche n'évolue pas.

## 2026-11-24 — clé `delivery.pr_draft` et `aic.sh dev launch` (surface traversée)

- `.ai/workflows/dev.md` et son gabarit : une ligne de configuration `delivery.pr_draft` (127 lignes). `docs/variables.md` : clé `delivery.pr_draft` et variable `AIC_PR_DRAFT` ; ligne `AI_CONTEXT_DEV_UNATTENDED` mise à jour. `CHANGELOG.md` : entrée du lot 3. La clé ne sert qu'au lancement d'un chantier autonome ; le développement autonome ordinaire ne la lit pas. Référence : [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) (lot 3) ; cette fiche n'évolue pas.

## 2026-11-24 — CHANGELOG du lot 4b (`quality/allegement-regles-fin-de-tache`, surface traversée)

Entrée CHANGELOG « Modification vérifiée : la gate ne demande plus que ce que l'agent fait lui-même ». `dev.md` d'`aic-dev` inchangé : il garde la non-régression avant livraison. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — gate : garant `aic-ship` reformulé (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

La gate (et son gabarit) dit désormais que `aic-ship` applique les mêmes Phases 1 à 3 qu'elle ; CHANGELOG du lot 4b mis à jour en conséquence. Aucun script modifié. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — planification d'un chantier autonome (surface traversée)

- `docs/variables.md` : la ligne `AI_CONTEXT_DEV_UNATTENDED` décrit `aic.sh dev plan` et le seul arrêt levé (planification sans accord). `CHANGELOG.md` : entrée du lot 4. Le développement autonome ordinaire ne change pas. Référence : [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) (lot 4) ; cette fiche n'évolue pas.

## 2026-11-24 — boucle de correction du chantier autonome (surface traversée)

- `.ai/workflows/dev-annexe.md` (« Ronde de correction ») et `.ai/workflows/dev.md` (une ligne en fin d'étape 5),
  avec leurs gabarits : option de chantier autonome active seulement, la ronde unique devient une boucle sans
  plafond pilotée par `aic.sh dev round` ; sortie « non abouti » en PR en brouillon. Option éteinte, la
  procédure ne change pas (`test-aic-dev-workflow-contract.sh`). Référence :
  [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) (lot 5) ; cette fiche n'évolue pas.

## 2026-11-24 — option de chantier autonome : trancher ou mettre de côté (surface traversée)

- `.ai/workflows/dev.md` (phrase ajoutée à la ligne de routage, aucune ligne décalée) et `dev-annexe.md`
  (paragraphes « Option de chantier autonome » sous « Ronde de preuve », « Cas D », « Lot » et « Reprise »), avec
  leurs gabarits : option active seulement, le nouveau fichier `.ai/workflows/dev-chantier.md` remplace les cas D,
  le `go` et la réponse humaine de la reprise par le classement des situations d'arrêt. Option éteinte, la
  procédure ne change pas (`test-aic-dev-workflow-contract.sh`, section 9 ajoutée, sections existantes
  intactes). CHANGELOG et `docs/variables.md` mis à jour. Référence :
  [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) (lot 6) ; cette fiche n'évolue pas.

- 2026-11-24 — Surface traversée seulement : une entrée CHANGELOG pour la règle de mise en forme du contrat de restitution, portée par [workflow/agent-behavior](agent-behavior.md). Cette fiche n'évolue pas.

- 2026-11-24 — surface traversée : release v1.19.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-24 — option de chantier autonome : compte rendu de chantier (surface traversée)

- CHANGELOG et `docs/variables.md` (nouvelle clé facultative `delivery.pr_update_cmd`, appelée seulement par
  `aic.sh dev finish` en fin de chantier autonome) mis à jour. La procédure `dev.md` et son annexe ne changent pas.
  Référence : [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) (lot 7) ; cette fiche n'évolue pas.

- 2026-11-24 : lot 8 de `workflow/aic-dev-chantier-autonome` (recette) : deux vérifications ajoutées à `test-aic-dev-workflow-contract.sh` section 9 (écriture des états du chantier par le coordinateur, sans forcer) et entrée du CHANGELOG ; le parcours `aic-dev` option éteinte ne change pas.

- 2026-11-24 : décision 7 de `workflow/aic-dev-chantier-autonome` (un geste précis par action du compte rendu) : huit vérifications ajoutées à `test-aic-dev-workflow-contract.sh` section 9 (relance demandée par l'opérateur, section `## Fiche à compléter`, règle 7, adresse de la PR de suivi dans `dev-plan.md`) et entrée du CHANGELOG ; le parcours `dev.md` et son annexe ne changent pas. Référence : [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) ; cette fiche n'évolue pas.

- 2026-11-25 — surface traversée : release v1.20.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-26 — release v1.21.0 (préparation)

- CHANGELOG.md : section 1.21.0 préparée (liens entre fiches et règles métier, index du hub, guillemets échappés) ; aucune modification du skill dans ce commit.

## 2026-11-27 — CHANGELOG v1.21.0 (chantier liens v1.21, lot final)

- Entrée [1.21.0] complétée pour le chantier des liens vers les règles métier ; le skill `aic-dev` y figure par son renvoi d'une ligne (citer les règles liées dans le plan, la PR et le compte rendu). Contrat d'`aic-dev` inchangé.

- 2026-11-27 — surface traversée : release v1.22.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-27 — surface traversée par `workflow/knowledge-rule-copy-campaign`, lot 3 : `CHANGELOG.md`, section non publiée (copies des règles métier) ; aucun changement de comportement du skill `aic-dev`.

- 2026-11-28 — surface traversée par `workflow/knowledge-rule-copy-campaign` (plan de validation) : `CHANGELOG.md`, section non publiée, rubrique « Corrigé » (gros projets, copies restantes plus rapides) ; aucun changement de comportement du skill `aic-dev`.

- 2026-11-29 — surface traversée : release v1.23.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-29 — surface traversée : release v1.24.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-30 — surface traversée : release v1.25.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-30 — Plancher Claude pour les revues mineures

- Candidat par défaut `debate.review_trivial` : `claude|haiku|low` devient `claude|sonnet|low` (`_lib.sh`, `dev.md`, `docs/variables.md`, `.ai/project/config.yml`, miroirs `template/`). Raison : plancher Claude Sonnet 5 (`.ai/agent/response-style.md:238`) ; depuis la v1.26.0, `aic-review` applique aussi ces candidats.
- Garde : `tests/unit/test-debate-config.sh` vérifie la liste trivial par défaut et qu'aucun candidat par défaut, à aucun niveau, ne nomme Haiku.

- 2026-12-01 — surface traversée : release v1.27.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-02 — surface traversée : release v1.27.1 (CHANGELOG, PROJECT_STATE), entrée de `workflow/knowledge-rule-copy-campaign` sur les valeurs-repères des copies d'une règle ; aucun changement de comportement de cette fiche.

- 2026-12-02 — surface traversée : entrée « Unreleased » du CHANGELOG sur les réponses balisées et le plafond d'historique de la délégation (`workflow/agent-behavior`, `workflow/subagent-contract`) ; aucun changement de comportement de cette fiche.

- 2026-12-02 — surface traversée : entrée « Unreleased » du CHANGELOG sur le tableau des processus en cours, le relais après la fin des processus et le relais complet par le coordinateur (`workflow/agent-behavior`, `workflow/subagent-contract`) ; aucun changement de comportement de cette fiche.

- 2026-12-02 — surface traversée : `tests/unit/test-aic-dev-workflow-contract.sh` vérifie aussi le relais complet par le coordinateur dans `subagent-contract.md` et son miroir (`workflow/subagent-contract`, après la relecture croisée de Codex) ; aucun changement de comportement de cette fiche.
## 2026-11-25 — presets techniques par scope (surface traversée)

- `CHANGELOG.md`, `MIGRATION.md`, `docs/variables.md` : entrées et sections des presets techniques par scope. Aucune ligne relative à `aic-dev` modifiée. Référence : [core/tech-stack-presets](../core/tech-stack-presets.md) ; cette fiche n'évolue pas.

- 2026-12-02 — surface traversée : release v1.28.0 (CHANGELOG, MIGRATION, PROJECT_STATE) ; aucun changement de comportement de cette fiche.

- 2026-12-03 — surface traversée : CHANGELOG, entrée « Processus en cours visibles, relais plus propres » (PR #67, fusionnée après l'étiquette v1.28.0) déplacée de la section 1.28.0 vers « Unreleased » ; aucun changement de comportement de cette fiche.

- 2026-12-03 — surface traversée : CHANGELOG, entrée « Références de règles métier plus lisibles » ajoutée sous « Unreleased » (`workflow/knowledge-reference-extraction`) ; aucun changement de comportement de cette fiche.

- 2026-12-06 — surface traversée : CHANGELOG, entrée « Cadrage plus à l'écoute de la demande » ajoutée sous « Unreleased » (`workflow/aic-frame-dialogue-intention`) ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : CHANGELOG, entrée « Décisions de l'agent écrites sous une forme imposée » ajoutée sous « Unreleased » (`workflow/decision-trace-format`) ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : CHANGELOG, entrées « Cadrage plus à l'écoute de la demande » et « Décisions de l'agent écrites sous une forme imposée » raccourcies sous « Unreleased » ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : release v1.29.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-08 — surface traversée : CHANGELOG v1.29.0, section « Corrigé » ajoutée (failles minimatch et cross-spawn des codes de départ React et Expo) ; aucun changement de comportement de cette fiche.

- 2026-12-08 — surface traversée : CHANGELOG, entrée « Unreleased » pour `workflow/knowledge-reference-repo-routing` (déclaration application → dépôt, parts d'une règle) ; aucun changement de comportement de cette fiche.

- 2026-12-08 — surface traversée : release v1.30.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-09 — ronde de correction (`workflow/agent-behavior`, retour de Huy sur les corrections empilées) : le premier paragraphe de « Ronde de correction » de `dev-annexe.md` (+ copie du modèle) renvoie à « Corriger un défaut » de `.ai/agent/posture.md`. Toute correction établit cause, défauts semblables, dépendants et reste avant d'éditer ; la « correction attendue » du relecteur est une piste ; une « famille récurrente », une seconde correction du même défaut ou un défaut révélé par la correction déclenchent le seuil de recul, qui est une étape d'analyse et ne crée aucun arrêt nouveau : la condition « prouvé, dans le périmètre, sans choix produit ni contrat nouveau » reste seule à décider de ce qui se corrige sans humain. La ronde unique, la boucle de l'option de chantier autonome, les sorties de `aic.sh dev round` et la table de conservation ne changent pas ; `test-aic-dev-workflow-contract.sh` PASS. CHANGELOG, entrée « Unreleased ».

- 2026-12-09 — surface traversée : release v1.31.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-10 — surface traversée : release v1.31.1 (CHANGELOG, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-09 17:59 — auto
- Fichiers modifiés :
  - docs/variables.md

- 2026-12-16 — surface traversée : release v1.31.2 (CHANGELOG, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/aic-dev-probe.sh`, `template/.ai/scripts/aic-dev-probe.sh.jinja`, `tests/unit/test-debate-config.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

- 2026-12-18 — surface traversée : release v1.32.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-20 — surface traversée : release v1.33.0 (CHANGELOG, MIGRATION) ; aucun changement de comportement de cette fiche.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (contrôles de livraison en une commande) : entrée du `CHANGELOG.md` ; aucun changement de comportement de cette fiche.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (code de retour de `aic.sh ship`) : entrée du `CHANGELOG.md` ; aucun changement de comportement de cette fiche.

- 2026-12-20 — surface traversée : `CHANGELOG.md`, `MIGRATION.md` (contrôles des règles : ids génériques, hook `Stop`, fiche nommée de `aic.sh ship`) ; sans changement du comportement de cette fiche.
- 2026-12-20 — surface traversée : `CHANGELOG.md`, `MIGRATION.md` (contrôles des règles, lot 2 : clé secrète au commit, hook `pre-push`, deux signalements) ; aucun changement de comportement de cette fiche.


## 2026-12-20 — surface traversée : mode contre-avis

- Porteur `core/aic-review-adverse-ai` : `AIC_DOC_GATE=off` est posé pour le seul contre-avis, jamais pour la sonde ; `test-aic-dev-probe.sh` vérifie désormais qu'elle ne reçoit pas cette variable. La sonde et ses triples sont inchangés.

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `CHANGELOG.md` et `MIGRATION.md` annonce la barrière, qui signale sans refuser ; comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : `CHANGELOG.md` et `MIGRATION.md` annoncent la barrière à l'envoi ; comportement de cette fiche inchangé.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- CHANGELOG et MIGRATION : entrées de la barrière TFVC ; `aic-dev` refuse toujours TFVC, inchangé.

## 2026-12-20 — traversée par `core/aic-review-adverse-ai`, dépôt de la preuve

- 2026-12-20 (traversée par `core/aic-review-adverse-ai`, dépôt de la preuve) : `CHANGELOG.md` annonce la correction ; comportement de cette fiche inchangé.

## 2026-12-21 — traversée par `quality/review-evidence-gate`, correction du guide de migration TFVC

- MIGRATION, entrée « Projet TFVC » : une panne de l'analyse de la commande avec un réglage lisible n'est plus rangée parmi les réglages illisibles ; rien d'autre ne change.

## 2026-12-21 — traversée par `quality/review-depth-by-risk`, configuration illisible

- CHANGELOG : entrée « Corrigé » du niveau de relecture (`review-level.sh` rend `error` sur une configuration illisible) ; aucun changement de comportement d'`aic-dev`, qui traite déjà `REVIEW_LEVEL: error` comme un cas D.

## 2026-12-22 — traversée par `quality/review-evidence-gate`, lot 2 du registre des relectures

- MIGRATION et CHANGELOG : une entrée « relecture non attestée » (attestation par le registre du poste, jamais un refus) ; rien d'autre ne change.

- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (CHANGELOG, MIGRATION, docs/variables.md) ; aucun changement de comportement de cette fiche.

## 2026-12-26 — surfaces partagées et module lots

- `CHANGELOG.md` passe en `touches_shared` : chaque livraison le modifie. Les fichiers de `aic-dev` forment le module `lots` (`core/noyau-et-modules`).

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-debate-config.sh`.

## 2026-12-28 — déléguer et livrer plus court

- (porteur `workflow/subagent-contract`) dev-annexe.md renvoie à `subagent-lots.md` ; le test du contrat y cherche les mêmes phrases.

## 2026-12-29 — noms de modèle par défaut des relectures

- Mesure avant, lecture seule : `codex exec` d'un mot avec chaque nom (Codex 0.154.0, compte ChatGPT). Refusés,
  « not supported when using Codex with a ChatGPT account » : `gpt-5.4-mini`, `gpt-5.5`, `gpt-5.6-sol`, et le modèle par
  défaut du poste de mesure. Acceptés : `gpt-6-astra`, `gpt-5.6-luna`.
- Effet, relecture réelle en dépôt jetable, niveau `standard`, sans `--model` : `gpt-5.6-sol` refusé, relance sur le défaut
  de la CLI refusée, puis Claude : `ADVERSE_REVIEW: ok reviewer=claude crossed=no`, code 0, 73 s ; en-tête avec `model_note`
  et `review_note`. Le niveau `trivial` suit le même chemin, le niveau `risky` non (`gpt-6-astra`).
- Correctif : deux noms dans `debate_review_candidates` (`_lib.sh` et sa copie), la table de `dev.md` et sa copie,
  `test-debate-config.sh` (les deux contrôles des défauts), le réglage `.ai/project/config.yml` d'ai_context.
  `gpt-6-astra` au niveau `standard` : seul modèle dont la qualité en relecture est connue ; plus cher que l'ancien.
  Non mesuré : la qualité d'une relecture par `gpt-5.6-luna`.
- Essai après, mêmes dépôts jetables : niveau `standard`, `reviewer=codex crossed=yes`, `gpt-6-astra`/`medium`, 22 s ;
  niveau `trivial`, `reviewer=codex crossed=yes`, `gpt-5.6-luna`/`low`, 24 s. Registre des relectures du poste inchangé.
- Laissés tels quels : les noms qui servent d'exemple dans des tests (`test-aic-dev-probe.sh`, `test-debate-config.sh`
  hors défauts, `test-knowledge-reference-review.sh`) ; la table de coût de `.ai/agent/response-style.md`, déclaration du
  mainteneur.
- HANDOFF — from_scope: workflow (`workflow/aic-dev-skill`) ; to_scope: core (`core/aic-review-adverse-ai`,
  `core/feature-index-cache`, `core/dogfood-runtime-sync`) ; status: lignes d'historique écrites dans le même
  changement ; pending: aucun.
- Relecture croisée (Codex, `gpt-6-astra`, effort `high`, niveau exigé `risky`) : `review/2026-12-29-e845f4ff.md`, `go avec
  réserves`, aucun constat sur les fichiers. Réserves du relecteur : il n'a rejoué ni les tests ni les essais réels (lecture
  seule), et la qualité d'une relecture par `gpt-5.6-luna` reste non mesurée.
- Mise à jour de la branche, sur le choix du mainteneur (« Mettre à jour — J'intègre main, je déplace l'entrée, une
  relecture, puis j'envoie ; sans fusion ») : la préparation de la version 3.2.0 est entrée dans `main` onze minutes après
  l'ouverture de la demande 123, puis l'étiquette `v3.2.0` a été posée sur ce `main`, sans le correctif. Fusionnée telle
  quelle, la demande rangeait son entrée de `CHANGELOG.md` sous « 3.2.0 », sans conflit ni alerte (vu par
  `git merge-tree --write-tree origin/main HEAD`). `main` est intégré par un commit d'intégration, l'entrée passe sous
  « Unreleased », la section 3.2.0 redevient identique à celle de `main`. Contrôles GitHub du premier envoi, joués sur
  l'ancien `main` : sept verts sur huit, dont la suite complète sous Windows (160 tests sur 160) ; l'essai du gabarit sous
  macOS annulé par GitHub faute de machine, aucune étape jouée.
- Relecture croisée du correctif entier face au nouveau `main` (Codex, `gpt-6-astra`, effort `high`, niveau `risky`,
  plage `origin/main..HEAD`) : `review/2026-12-29-e112d891.md`, `go avec réserves`, aucun constat. Réserves inchangées :
  tests et essais réels non rejoués par le relecteur (lecture seule), qualité d'une relecture par `gpt-5.6-luna` non
  mesurée.
