---
id: gate-rapide
scope: quality
title: Gate rapide — suite unitaire parallèle et smoke sans doublon
status: active
type: feature
description: "La suite unitaire complète du template tourne en parallèle avec une sortie par test, le smoke ne rejoue plus les tests unitaires, et une ronde de correction rejoue la suite entière en moins de deux minutes au lieu de treize."
depends_on:
  - quality/smoke-test
  - quality/review-evidence-gate
  - quality/ci-guard
touches:
  - tests/run-unit-tests.sh
  - tests/unit/test-run-unit-tests.sh
touches_shared:
  - .ai/project/config.yml
  - tests/smoke-test.sh
  - tests/unit/test-check-baseline-regression.sh
  - .github/workflows/ai-context-check.yml
  - .github/workflows/template-smoke-test.yml
  - .ai/scripts/aic-release.sh
  - RELEASE.md
  - CONTRIBUTING.md
keywords:
  - la gate est trop longue
  - les tests prennent trop de temps
  - lancer les tests unitaires en parallèle
  - le smoke rejoue les tests unitaires
  - ronde de correction trop lente
  - mémoire des tests par fichier
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: review
  step: "suite parallèle, smoke sans doublon et test SIGINT réparé livrés sur perf/gate-rapide ; mémoire par fichier écartée (A6.2)"
  blockers: []
  resume_hint: "relire la PR empilée sur feat/aic-dev-preconditions-et-conventions ; clôturer après merge"
  updated: 2026-10-05
---

# Gate rapide — suite unitaire parallèle et smoke sans doublon

## Résumé

La gate du dépôt template prenait 11 à 13 minutes et se rejouait entière à chaque ronde de
correction d'`aic-dev` (décision 18 du cadrage `workflow/dev-autonome-revue-par-debat`, côté
bob-cadrage). Trois causes : la suite unitaire tournait en séquentiel (81 scripts), le smoke
rejouait 42 de ces scripts, et un test de la suite attendait 60 s pour rien. La suite tourne
désormais en parallèle (`tests/run-unit-tests.sh`), le smoke ne rejoue plus les tests unitaires,
et le test fautif est réparé.

## Objectif

Une gate complète (contrôles déterministes, suite, smoke) sous 5 minutes et une ronde de
correction sous 2 minutes, sans affaiblir la preuve déposée au débat : la suite complète
configurée reste réellement exécutée.

## Périmètre

### Inclus

- `tests/run-unit-tests.sh` : lanceur parallèle de `tests/unit/*.sh`.
- `quality.full_test_cmd` du dépôt (`.ai/project/config.yml`) : `bash tests/run-unit-tests.sh`.
- Les appelants de la suite : CI `ai-context-check` et `template-smoke-test`, `aic-release.sh`.
- Le retrait des 42 appels unitaires de `tests/smoke-test.sh`.
- La réparation du cas SIGINT de `tests/unit/test-check-baseline-regression.sh`.

### Hors périmètre

- La mémoire des résultats test par test (voir Décisions) : non livrée.
- Le contrat `BASELINE:` de `check-baseline-regression.sh` et son `--reuse` : inchangés.
- Les projets consommateurs : leur `full_test_cmd` (par exemple `dotnet test`) leur appartient.

## Invariants

- Un seul test rouge rend la suite rouge (code 1) ; un test sans code de retour enregistré
  (tué, interrompu) compte comme rouge, jamais comme vert.
- Chaque test garde sa sortie complète (stdout et stderr) dans son propre fichier, dans un dossier
  neuf ou vide : aucun résultat d'une exécution antérieure ne peut être relu comme actuel ; deux
  tests homonymes sont refusés avant lancement.
- Interrompu (INT, TERM, HUP), le lanceur arrête tous ses descendants avant de sortir (130 / 143 /
  129), y compris un descendant qui ignore SIGTERM, sans jamais annoncer un vert. Limite : lancé
  en arrière-plan par un shell non interactif, bash démarre avec SIGINT ignoré et ne peut plus le
  piéger ; TERM et HUP restent pris en compte (`check-baseline-regression.sh` arrête la suite par
  TERM).
- Sans argument, le lanceur joue tous les `tests/unit/*.sh` : c'est la suite complète.
- Compatible bash 3.2 (macOS) et Git Bash (Windows) : `xargs -P`, pas de `wait -n`.

## Décisions

- **Parallèle par processus, un test par processus `bash`.** Audit des 82 tests : chacun lancé
  seul, index du dépôt supprimé avant (pour qu'un test qui le reconstruit se voie),
  `git status --porcelain --ignored --untracked-files=all` et `find . -newer <témoin>` comparés
  avant/après. Deux tests écrivent dans le dépôt réel : `test-context-relevance.sh` (déplace, écrit
  puis supprime `.ai/.context-relevance.jsonl`, reconstruit l'index) et
  `test-matcher-multi-level.sh` (reconstruit l'index). Ils sont inscrits dans `SERIAL_TESTS` et
  tournent seuls, après les autres (1 s à eux deux). Le second a été trouvé par un rouge
  intermittent de `test-project-overlay.sh` : celui-ci recopie le dépôt (`rsync`) et
  `check-dogfood-drift.sh` refuse le fichier temporaire `.ai/.feature-index.json.XXXXXX` qu'une
  reconstruction concurrente laisse le temps d'un renommage ; reproduit en posant ce fichier à la
  main (`test-project-overlay.sh` rend 1). Les autres tests travaillent dans leur propre dossier
  temporaire (`mktemp`) ou lisent le dépôt sans l'écrire.
- **Verrou d'index propre à chaque test.** `with_index_lock` (`_lib.sh`) prend par défaut un verrou
  global à l'utilisateur (`/tmp/.ai-context-<uid>-index-lock`, délai de 3 s, puis code 75), partagé
  par tous les tests (43 d'entre eux construisent un index) et par tout autre dépôt du poste. Le
  lanceur passe à chaque test son propre `AI_CONTEXT_LOCK_DIR` (`<journaux>/.locks/<test>`) ; un
  test qui pose le sien le garde. Le runtime n'est pas modifié.
- **Arrêt des descendants par groupe de processus, sans utilitaire nouveau.** Recherche de
  réutilisation (`features-search.sh` « arbre processus kill descendants » : aucune fiche ;
  `docs-search.sh --term kill_tree` ; code `rg collect_tree|pgrep`) : deux fonctions locales,
  `kill_tree` dans `adverse-review.sh` et `collect_tree` dans `check-baseline-regression.sh`,
  aucune exposée par `_lib.sh` ni déclarée comme capacité. Ni copie de l'une d'elles, ni nouvel
  utilitaire : le lanceur active `set -m`, qui donne à la tâche `xargs` son propre groupe de
  processus, et l'arrête par `kill` sur le groupe (SIGTERM, deux secondes de grâce, SIGKILL). Les
  deux fonctions existantes restent une dette dispersée, hors de ce lot.
- **Le smoke ne rejoue plus les tests unitaires** plutôt que les rejouer en parallèle : la suite
  complète les joue déjà dans chaque chemin qui lance le smoke (gate locale par
  `check-baseline-regression.sh`, CI `template-smoke-test` qui lance la suite avant le smoke avec
  copier installé, `aic-release.sh`). Les rejouer en parallèle aurait gardé un doublon.
- **Pas de mémoire test par test.** La grille v2 du cockpit (A6.2) n'accepte comme preuve que
  « la commande complète configurée pour le projet (pas une sélection) », exécutée réellement. Une
  mémoire qui ne rejoue que les tests dont le script a changé produit une sélection. Elle serait en
  outre fausse ici : un test bash appelle plusieurs scripts et `_lib.sh`, sans graphe de dépendances
  connu ; le seul invalidant sûr serait le dépôt entier, ce que fait déjà `--reuse` (empreinte du
  delta). La ronde de correction rejoue donc la suite entière, en parallèle.
- **Test SIGINT réparé, pas contourné.** Le cas SIGINT de `test-check-baseline-regression.sh`
  lançait le script en arrière-plan : bash y ignore SIGINT (et un SIGINT ignoré à l'entrée d'un
  shell ne peut plus être piégé, y compris quand le test tourne sous un lanceur en arrière-plan) ;
  le script finissait seul après le `sleep 60` de la fausse suite, et les assertions passaient
  sans rien prouver. Le script est désormais lancé par `perl`, qui rétablit la disposition par
  défaut de SIGINT et SIGTERM puis l'exécute sous le même PID ; une assertion exige l'arrêt sur le
  signal (143 / 130). Sans perl, le cas SIGINT est sauté avec un avertissement. `set -m` a été
  essayé puis écarté : il suffit en lancement direct, pas sous la suite elle-même lancée en
  arrière-plan par `check-baseline-regression.sh`.

## Comportement attendu

- `bash tests/run-unit-tests.sh` : une ligne `PASS|FAIL <nom> <durée>s` par test, le journal
  complet de chaque test rouge (la CI ne publie pas le dossier des journaux), puis
  `UNIT_TESTS: <ok|fail> total=<n> passed=<n> failed=<n> jobs=<n> duration=<s>s logs=<dossier>`.
- `--jobs=N` (défaut : `AI_CONTEXT_TEST_JOBS`, sinon le nombre de cœurs), `--logs=<dossier>`
  (neuf ou vide), `--quiet`, et une liste de tests pour un sous-ensemble ; les chemins relatifs
  sont résolus depuis le répertoire de l'appelant, les tests sont lancés depuis la racine du dépôt.
  Code 126 quand la suite n'a pas pu être lancée (argument invalide, `--jobs` hors de 1 à 256,
  test introuvable, tests homonymes, dossier de journaux non vide ou non inscriptible, `xargs`
  absent ou en échec sans qu'aucun test n'ait démarré) : `check-baseline-regression.sh`
  le lit comme une suite non exécutée (`inconclusive`), jamais comme un rouge comparable à la base.
- `bash tests/smoke-test.sh` n'appelle plus aucun `tests/unit/*.sh`.
- Le journal de branche de `check-baseline-regression.sh` montre désormais les tests exécutés et
  leur nombre (il était vide : l'ancienne commande jetait toute sortie).

## Contrats

- Sortie `UNIT_TESTS:` en dernière ligne, machine-lisible ; codes 0 (vert), 1 (un test rouge),
  126 (suite non lancée), 130 / 143 / 129 (interrompue).
- `quality.full_test_cmd: 'bash tests/run-unit-tests.sh'` dans `.ai/project/config.yml`.

## Validation

- `tests/unit/test-run-unit-tests.sh` : un rouge parmi des verts rend la suite rouge, sorties par
  test conservées (stdout et stderr), test interrompu compté rouge, exécution réellement simultanée
  (deux tests qui s'attendent), suite non lançable en 126 et lue `inconclusive` par
  `check-baseline-regression.sh`, aide depuis un sous-répertoire, homonymes et dossier non vide refusés, arrêt des
  descendants sur SIGTERM (y compris un descendant sourd à SIGTERM), câblage de `full_test_cmd` et absence d'appel unitaire dans le smoke.
- `tests/unit/test-check-baseline-regression.sh` : le cas SIGINT exige l'arrêt sur le signal
  (130) ; avec l'ancien lancement il échoue (code 1 obtenu : le script a fini seul), ce qui prouve
  qu'il était vide ; il passe en 9 s en lancement direct comme sous le lanceur en arrière-plan.
- Mesures avant/après chronométrées : worklog.

## Risques

- Un test futur qui écrirait dans le dépôt ou dans un chemin fixe partagé avec un autre test
  casserait la suite de façon intermittente : l'inscrire dans `SERIAL_TESTS` ou l'isoler.
  Deux tests utilisent un chemin `/tmp` fixe qui leur est propre
  (`test-feature-markdown-indexes.sh`, `test-build-feature-index-robust.sh`) : sans collision dans
  une suite, à isoler s'ils sont un jour lancés deux fois en même temps.
- `test-context-relevance.sh` déplace le journal `.ai/.context-relevance.jsonl` du dépôt vers un
  fichier temporaire sans jamais le remettre en place (défaut antérieur, non corrigé ici) : le
  journal local de pertinence est perdu à chaque exécution de la suite.
- Sous Git Bash (Windows), le `kill` sur un groupe de processus n'est pas vérifié ; à défaut le
  lanceur arrête `xargs` seul (À vérifier, la CI Windows est indicative).
- Une exécution parallèle a échoué une fois sur `test-adverse-review.sh` (cas « TFVC : écriture du
  reviewer détectée », `intacte` au lieu de `modifiee`), jamais reproduit ensuite (douze
  exécutions). Cause non établie. Un rouge intermittent reste un rouge : `check-baseline-regression.sh`
  rejoue alors la base, il ne passe jamais pour vert.
- Lanceurs imbriqués (seul cas : `test-run-unit-tests.sh`, qui lance le lanceur sur des tests
  factices pendant environ 3 s) : chacun a son propre groupe de processus ; une interruption de la
  suite pendant cette fenêtre peut laisser un test factice vivre jusqu'à 30 s (réserve de la
  passe adverse, acceptée).
- Un test qui tue son lanceur peut arrêter `xargs` : les tests non lancés n'ont pas de code et sont
  comptés rouges, jamais verts.
- Tant que la base de comparaison ne contient pas `tests/run-unit-tests.sh`, une branche rouge
  donne `BASELINE: inconclusive reason=commande-introuvable-base` : la commande est lue sur la
  branche et rejouée sur la base (constaté le 2026-10-05 pendant la mise au point). Effet
  transitoire, qui disparaît quand ce lot est dans la base ; une branche verte n'est pas touchée.
- La durée de la suite est bornée par le test le plus long (`test-adverse-review.sh`, ~40 s).

## Cross-refs

- `quality/smoke-test` (décision « pas de tests unitaires dans le smoke »).
- `quality/review-evidence-gate` (`check-baseline-regression.sh`, `--reuse`).
- `quality/ci-guard` (workflows).
- Cadrage : décision 18 de `workflow/dev-autonome-revue-par-debat` (dépôt bob-cadrage).

## Historique / décisions

- 2026-10-05 : création et livraison sur `perf/gate-rapide` (PR empilée sur
  `feat/aic-dev-preconditions-et-conventions`).
