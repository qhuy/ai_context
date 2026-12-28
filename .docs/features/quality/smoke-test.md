---
id: smoke-test
scope: quality
title: Smoke-test end-to-end (28 assertions)
status: done
depends_on:
  - core/template-engine
  - core/feature-mesh
  - workflow/git-hooks
touches:
  - tests/smoke-test.sh
touches_shared:
  - tests/**
progress:
  phase: done
  step: "smoke couvre l'output style AIC actif, la parité du condensé et le défaut/opt-out des hooks Codex"
  blockers: []
  resume_hint: "aucune action immédiate ; relancer après toute évolution Pack A, templates Jinja, check-shims, provider VCS ou runner benchmark"
  updated: 2026-08-07
type: feature
keywords:
  - scaffold Copier jetable dans /tmp jamais le workspace
  - exit non-zéro dès la première étape qui casse
  - idempotent sur deux lancements sans nettoyage manuel
  - script monolithique plutôt qu'une suite éclatée
  - crash de cleanup Copier signature Directory not empty tolérée
  - rendu conditionnel selon le profil technique choisi
  - self-check du harnais benchmark sans agent invoqué
  - AGENTS.md garde ses hard rules inline
---

# Smoke-test

## Résumé

Un script end-to-end (`tests/smoke-test.sh`, 28 assertions) qui scaffolde un projet jetable via Copier et exerce toute la chaîne du framework — des shims au commit-msg Conventional. Sert de filet anti-régression unique rejoué localement et en CI à chaque évolution du Pack A ou des scripts runtime.

## Objectif

Vérifier en un script que la chaîne complète tient : `copier copy` → check-shims → check-features → reminder text+json → commit-msg Conventional → features-for-path → cycles → coverage → focus graph → i18n → auto-worklog.

## Périmètre

### Inclus

- Le script orchestrateur `tests/smoke-test.sh` et ses 28 assertions end-to-end, dont le rendu `docs_root=docs`.
- Les tests unitaires que le smoke appelait jusqu'au 2026-10-05 (étapes `[0a/28]` à `[0s4/28]`) restent des tests de non-régression de ce périmètre, mais c'est la suite complète (`tests/run-unit-tests.sh`, fiche `quality/gate-rapide`) qui les joue, et non plus le smoke. Les quatre suivants y figuraient à ce titre :
- Le lint Jinja raw (`tests/unit/test-template-jinja-raw-braces.sh`) : empêche les expansions Bash `${#...}` non protégées dans les templates.
- Le test AGENTS.md auto-suffisant (`tests/unit/test-agents-md-self-sufficient.sh`) : bloque la régression où `AGENTS.md` redeviendrait un simple pointeur sans hard rules inline.
- Le test check-shims agents dynamiques (`tests/unit/test-check-shims-dynamic-agents.sh`) : vérifie que `.copier-answers.yml` pilote les shims requis, qu'un shim activé manquant échoue, que seule la borne d'`AGENTS.md` monte à 30 lignes et que le condensé reste identique entre source canonique, AGENTS et output style.
- Le test support AGENTS.md natif par agent (`tests/unit/test-agent-native-context.sh`) : vérifie le registre de kill criterion et le blocage `--require-confirmed claude` tant que le statut est `pending`.
- Le self-check du harnais benchmark (`tests/bench/run-bench.sh --self-check`, étape `[0t/28]`) : plumbing seulement, aucun agent invoqué ; la logique du runner reste portée par `product/agent-efficacy-benchmark`.
- L'enchaînement réel des scripts générés sur un scaffold jetable dans `/tmp` : shims, mesh, reminder text+json, commit-msg, features-for-path, cycles, coverage, focus graph, i18n, auto-worklog.
- La couverture des variantes de rendu Copier : profils `tech_profile` (`dotnet-clean-cqrs`, `react-next`, `fullstack-dotnet-react`), `adoption_mode` (`lite`/`strict`), squelettes DS et budget Pack A lean.

### Hors périmètre

- La logique interne de chaque check (portée par leurs propres features : `doctor`, `cycle-detection`, `doc-freshness`…) ; le smoke ne fige que leur comportement observable depuis un scaffold.
- L'exécution en CI elle-même (orchestrée par `quality/ci-guard`) ; le smoke fournit l'assertion, pas le workflow.
- L'enforcement local des hooks (couvert par `workflow/git-hooks`).

## Invariants

- Idempotent : deux lancements consécutifs passent sans nettoyage manuel intermédiaire.
- Exit non-zéro à la première assertion qui casse ; aucune étape suivante n'est masquée par `|| true`.
- Compatible macOS bash 3.2 et Linux bash 5.x (interdit notamment `mapfile` dans les scripts générés vérifiés).
- Toujours exécuté sur un projet jetable sous `/tmp` rendu par Copier, jamais contre le workspace en place.

## Comportement attendu

- Lancement local : `bash tests/smoke-test.sh`.
- 28 étapes, exit non-zéro à la première qui casse.
- Crée un projet jetable dans `/tmp`, applique le template, exerce les scripts.

## Contrats

- Couverture : end-to-end + tests ciblés sur le matching `touches:` dans `_lib.sh` et `docs_root=docs`.
- Idempotent : 2 lancements consécutifs sans nettoyage manuel.
- Exécutable sur macOS bash 3.2 et Linux bash 5.x.

## Décisions

- Un **script monolithique** plutôt qu'une suite éclatée : une seule commande figeant toute la chaîne, exit à la première casse pour un diagnostic CI clair.
- Le scaffold se fait sur une **copie temporaire du workspace courant** dans `/tmp` : on teste le template réellement rendu par Copier, pas une fixture figée qui dériverait.
- Les **modules conditionnels** (`tech_profile`, `adoption_mode`, squelettes DS, Pack A lean) sont couverts par des assertions dédiées dans `[28/28]` et `[19/28]` plutôt que par des fiches isolées, pour fixer en un point les rendus générés/exclus.
- **Pas de tests unitaires dans le smoke** (2026-10-05, décision 18 du cadrage `aic-dev`) : la gate jouait 42 des 81 tests unitaires deux fois, une fois par la suite complète et une fois par le smoke. La suite complète (`tests/run-unit-tests.sh`) les joue seule ; la CI la lance avant le smoke dans `template-smoke-test` (avec copier installé, donc sans court-circuit des tests Copier) et `aic-release.sh` avant le smoke. Le smoke garde le rendu Copier de bout en bout.
- L'assertion `check-feature-docs.sh` couvre le **gradient warning → strict** : warning non bloquant sur legacy, `--strict` bloquant sur section manquante, puis PASS strict sur le noyau minimal — pour verrouiller le contrat de cette CLI sans casser les projets existants.

## Validation

- `bash tests/smoke-test.sh` en local : les 28 étapes passent, et un second lancement confirme l'idempotence.
- Rejeu automatique en CI via `quality/ci-guard` (repo template uniquement) sur `push`/`pull_request`.
- Rendu `docs_root=docs` vérifié dans le script (`check-features`, `features-for-path`, index JSON) ; `path_matches_touch` (matching exact, dossier, glob `**`, faux positifs proches) est vérifié par son test unitaire, joué par la suite complète.
- Garde de compatibilité Bash 3.2 vérifiée sur les scripts générés (ex. absence de `mapfile` dans `pr-report.sh`).
- Clôture 2026-07-03 : `bash tests/smoke-test.sh` PASS deux fois consécutives, dont validation des pré-étapes `[0h1]`, `[0h2]`, `[0h3]`, `[0s2]`, `[0t]`, et du bonus big-mesh.

## Cross-refs

Rejoué automatiquement par `ci-guard` sur push/PR.

## Historique / décisions

- 2026-09-08 : `test-compiled-feature-matchers.sh` est exécuté juste après le
  test canonique `path_matches_touch`. Il verrouille 565 cas de parité et la
  compilation d'un plan unique de 400 motifs sous Bash 3.2.
- 2026-08-21 : le scénario `[9/28]` couvre désormais une édition body-only : un seul des quatre consommateurs reconstruit, le témoin avance, puis le mtime JSON et `generated_at` restent stables. Le smoke complet PASS après les remédiations benchmark, session et Copilot.

- 2026-05-03 : ajout des tests unitaires `[0c]` et `[0d]` dans le smoke-test : freshness multi-feature et drift dogfood destination-only.
- 2026-05-03 : ajout du test unitaire `[0e]` pour vérifier que `touches_shared` ne bloque pas `check-feature-freshness --staged` mais reste visible dans `review-delta.sh`.
- 2026-05-03 : l'assertion skills attend désormais les skills intentionnels `/aic-frame`, `/aic-status`, `/aic-review`, `/aic-ship` en plus des primitives historiques conservées.
- 2026-05-03 : l'assertion skills vérifiait alors 6 skills Claude publics et 8 workflows internes `.ai/workflows/`, et bloquait la réapparition des anciens skills procéduraux exposés.
- 2026-05-06 : l'assertion skills vérifie aussi `/aic-document-feature` côté Claude/Codex et le neuvième workflow interne `document-feature`.
- 2026-05-03 : étape `[7/28]` enrichie pour vérifier que le hook `features-for-path` injecte la fiche directe et une fiche `depends_on`, pas seulement la liste des features.
- 2026-05-03 : smoke-test enrichi pour figer l'UX `ai-context.sh status` (prochaine action minimale) et `ai-context.sh brief <path>` (contexte feature exposé hors hooks Claude).
- 2026-05-03 : smoke-test enrichi pour figer `ai-context.sh mission`, `repair`, `document-delta` et `ship-report` sur un scaffold sans git actif, afin de garantir une UX Codex/Claude utilisable dès le bootstrap.
- 2026-05-03 : smoke-test enrichi pour rendre depuis une copie temporaire du workspace courant, couvrir le scope `product`, `check-product-links`, `product-status`, `product-portfolio`, `product-review` et l'indexation `product.initiative`.
- 2026-05-04 : smoke-test enrichi pour couvrir `ai-context.sh first-run` et éviter la régression où `mission "roadmap produit"` était classé `front` à cause du motif `ui` dans `produit`.
- 2026-05-04 : smoke-test enrichi pour couvrir `ai-context.sh repair-copier-metadata` et `template-diff`, afin de figer la réparation de `.copier-answers.yml` et la preview externe du template.
- 2026-05-04 : étape [19/28] remplacée côté contexte par une assertion Pack A lean : présence de `.ai/context-ignore.md`, budget Pack A, absence de quality gate / `.ai/agent/*` / skills / listings obligatoires dans Pack A.
- 2026-05-04 : ajout de la couverture `check-feature-docs.sh` : aide CLI, warning non bloquant sur legacy, `--strict` bloquant sur section manquante, puis PASS strict quand la fiche contient le noyau minimal et les modules conditionnels requis.
- v0.7.2 : ajout assertion sur escaping JSON (régression).
- v0.9 : ajout assertion sur `AI_CONTEXT_FOCUS` graph + i18n FR/EN.
- 2026-04-24 : ajout [18/27] — vérifie que le pre-commit `auto-progress.sh` bascule `spec → implement`, écrit le snapshot dans `.progress-history.jsonl`, crée la ligne `auto-progress` dans le worklog, et est idempotent (second commit sans re-bump). HANDOFF reçu depuis `workflow/conversational-skills` (chantier 4). Révélé au passage un bug fixé : `auto-progress.sh` ne créait pas le worklog si absent — correctif appliqué dans `.ai/scripts/` + `template/.ai/scripts/`, cross-ref tracée dans `core/template-engine` Historique.
- 2026-04-24 : ajout [26/27] — vérifie le helper `_lib.sh path_matches_touch` sur matching exact, dossier, glob `**` et faux positifs proches.
- 2026-04-24 : ajout [27/27] — scaffold avec `docs_root=docs`, puis vérifie `check-features`, `features-for-path` et l'index JSON sur `docs/features`.
- 2026-04-24 : ajout [28/28] — vérifie les rendus conditionnels `tech_profile` pour `dotnet-clean-cqrs`, `react-next` et `fullstack-dotnet-react` (fichiers générés/exclus + références dans `.ai/index.md`).
- 2026-04-24 : extension [28/28] avec 6 assertions sur les squelettes DS (`docs/design-system-registry.md`, `docs/atomic-design-map.md`) — absents en profil `dotnet-clean-cqrs`, présents pour `react-next` et `fullstack-dotnet-react`. Maintenance portée par la fiche `core/preset-ds-skeletons`.
- 2026-04-25 : assertion [19/28] alignée sur 8 skills (`aic` + `aic-feature-audit` inclus). Assertion [20/28] étendue : vérifie un override simple `coverage.*` via `.ai/config.yml` pour confirmer que `check-feature-coverage.sh` lit la config runtime avec fallback defaults.
- 2026-04-27 : assertions renforcées pour la fondation schema : présence de `.ai/schema/feature.schema.json` dans le scaffold et warning `progress.phase` hors enum dans `check-features.sh` (alignement avec le schema).
- 2026-04-27 : étape [2/28] enrichie avec exécution de `doctor.sh` sur scaffold sain (doit passer).
- 2026-04-27 : étape [12/28] enrichie avec `audit-features.sh discover back` (en-tête, dry-run par défaut, détection `src/orphan.ts`).
- 2026-04-27 : étape [11/28] enrichie avec `migrate-features.sh` (dry-run détecte migration legacy, `--apply` applique `schema_version` + normalisation status).
- 2026-04-27 : étape [2/28] enrichie avec check `pr-report.sh --help` (présence/usage script).
- 2026-04-27 : étape [2/28] renforcée avec garde de compatibilité Bash 3.2 : `pr-report.sh` généré ne doit pas utiliser `mapfile`.
- 2026-04-27 : étape [28/28] enrichie pour valider `adoption_mode=lite` (pas de `.githooks`/workflows) et `adoption_mode=strict` (workflows conservés même avec `enable_ci_guard=false`).
- 2026-04-27 : libellé [28/28] clarifié dans `tests/smoke-test.sh` pour refléter le périmètre réel (`tech_profile` + `adoption_mode`) et améliorer le diagnostic CI.
- 2026-04-28 : étape [11/28] enrichie pour exiger `depends_on` et `touches` comme clés frontmatter obligatoires (acceptent `[]`), aligné sur `feature.schema.json`. Étape [12/28] enrichie avec `audit-features.sh --help` (annonce du périmètre MVP) et un cas `src/with space/file.ts` pour valider la robustesse aux chemins avec espaces. Étape [2/28] enrichie avec `pr-report.sh --format=json` (sortie JSON valide), `--include-docs` (lève les exclusions par défaut), assertion `docs_excluded ≥ 1` quand un README est touché. Étape [2/28] enrichie avec wrapper `ai-context.sh` (`--help` liste les commandes ; routage vers `shims` ; rejet d'une commande inconnue).
- **2026-04-28** : extension historique de [19/28] pour `aic-project-guardrails`. Cette attente est obsolète depuis le lean context : `guardrails.md` ne doit plus être forcé dans Pack A.
- 2026-05-03 : étape [28c/28] rendue compatible Copier 9.14 : le sous-projet d'upgrade est initialisé comme dépôt git-tracké propre, l'answers file local est explicite si Copier ne le matérialise pas, le fichier custom est versionné hors template, et l'échec de `copier update` n'est plus masqué par `|| true`. Le bonus big-mesh relie seulement une partie des features front aux back pour que `AI_CONTEXT_FOCUS=back` teste une vraie réduction au lieu d'un graphe entièrement connexe.
- 2026-07-03 : ajout [0s/28] — `tests/bench/run-bench.sh --self-check` branché dans le smoke (plumbing du harnais benchmark : tâches valides, parseur tokens, classification infra, gardes `rm -rf`, tie-break matrice ; aucun agent invoqué, aucune écriture sous `docs/benchmarks/`). Ferme le HANDOFF reçu de `product/agent-efficacy-benchmark` (ouvert le 2026-07-01).
- 2026-07-03 : ajout [0s/28] — `tests/unit/test-template-jinja-raw-braces.sh` branché dans le smoke pour bloquer les expansions Bash `${#...}` hors `{% raw %}` dans `template/**/*.jinja`. Le self-check benchmark est décalé en `[0t/28]`.
- 2026-07-03 : ajout [0h1/28] — `tests/unit/test-agents-md-self-sufficient.sh` branché dans le smoke. HANDOFF reçu de `core/agents-md-native-collapse-path` : verrouiller que `AGENTS.md` garde ses hard rules inline.
- 2026-07-03 : ajout [0h2/28] — `tests/unit/test-check-shims-dynamic-agents.sh` branché dans le smoke. HANDOFF reçu de `core/agents-md-shim-canonical` : verrouiller que `check-shims` lit les agents activés depuis `.copier-answers.yml` et échoue si un shim dérivé activé manque.
- 2026-07-03 : ajout [0h3/28] — `tests/unit/test-agent-native-context.sh` branché dans le smoke. HANDOFF reçu de `core/agents-md-native-collapse-path` : verrouiller que le kill criterion AGENTS.md natif reste explicite avant de rendre un shim optionnel.
- 2026-06-19 : étape [28c/28] rendue tolérante au crash de *cleanup* post-update de Copier (rmtree du clone temporaire `.git/objects` → `OSError: Directory not empty`, observé sur Copier 9.14.3 + Python 3.14 macOS). L'update lui-même réussit ; seul le teardown de Copier plante. La tolérance ne se déclenche que sur cette signature précise (log contenant « Updating to template version » + `_cleanup`/`Directory not empty`/`copier._vcs.clone`) ; tout autre échec d'`copier update` reste bloquant — la décision 2026-05-03 (pas de masquage par `|| true`) est préservée. Les assertions d'outcome (fichier custom préservé, check-shims, propagation `aic-undo.sh`) restent le verdict réel. Signature vérifiée contre un log de crash réel. La CI n'est pas concernée (elle n'installe pas Copier et ne lance pas le smoke).
- 2026-07-03 : DONE documentaire. Le smoke complet passe deux fois consécutives après les ajouts AGENTS natif, check-shims dynamique, provider VCS, Jinja raw et benchmark self-check.
- 2026-07-24 : étape [2/28] enrichie avec `aic.sh init` — vérifie l'activation `core.hooksPath` au premier passage puis l'idempotence (message « déjà configuré ») au second, avant le `rm -rf` du `.git` de test qui suit. Couvre la nouvelle commande `workflow/aic-init` (pilotage P12).
- 2026-08-07 (chantier restitution, R5) : étape [28d/28] inversée — le scaffold par défaut (codex sélectionné) doit désormais contenir `.codex/hooks.json` valide et conforme (jq structure + timeouts + `check-agent-config` sur `$OUT`) ; le combo dédié teste l'opt-out (`--data enable_codex_hooks=false` ⇒ pas de `.codex/`). Suit le flip `default: true` de copier.yml (contrat `workflow/codex-hooks-parity`).
- 2026-08-07 (correction post-review) : l'étape [2/28] exige l'output style `.claude/output-styles/aic-restitution.md` et son activation `outputStyle: AIC Restitution`; `check-shims` en vérifie le bloc canonique. Le libellé [28d/28] annonce désormais correctement « défaut + opt-out », plus l'ancien opt-in.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : bloc [0s4/28] (trois tests unitaires du plancher qualité + `test-adverse-review.sh`) et assertions du rapport `aic.sh ship` (lignes « revue du delta » et « non-régression », trois scripts présents et exécutables dans le scaffold). Ligne dans la fiche, worklog scellé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`) : le test de fumée vérifie que `check-delivery-barrier.sh` est rendu et exécutable.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : le test de fumée vérifie que `aic.sh ship` affiche la ligne de la barrière.
- 2026-12-28 : le test de fumée vérifie la nouvelle place de `knowledge` dans l'aide (route maintenue) et `frame-bootstrap` en obsolète.
