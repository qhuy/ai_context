---
id: stop-turn-doc-gate
scope: workflow
title: Forcer la fraîcheur documentaire en fin de tour (gate Stop)
status: active
type: feature
description: "Hook Stop bloquant qui force la mise à jour de la fiche feature impactée avant de clore un tour, pas seulement au commit."
depends_on:
  - quality/doc-freshness
  - quality/read-only-checks-contract
  - quality/review-delta-uncommitted-coverage
  - workflow/stop-hook-idempotence
  - workflow/auto-worklog
  - workflow/codex-hooks-parity
touches:
  - .ai/scripts/stop-doc-gate.sh
  - template/.ai/scripts/stop-doc-gate.sh.jinja
  - .ai/scripts/stop-sequence.sh
  - template/.ai/scripts/stop-sequence.sh.jinja
  - .claude/settings.json
  - template/.claude/settings.json.jinja
  - .ai/scripts/essai.sh
  - template/.ai/scripts/essai.sh.jinja
  - tests/unit/test-stop-turn-doc-gate.sh
  - tests/unit/test-essai-reel.sh
  - tests/unit/test-stop-sequence-visible-writes.sh
touches_shared:
  - .ai/scripts/check-feature-freshness.sh
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/auto-worklog-flush.sh
  - .ai/scripts/auto-progress.sh
  - .ai/scripts/context-relevance-log.sh
  - .ai/quality/QUALITY_GATE.md
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - .ai/workflows/quality-gate.md
  - tests/unit/test-read-only-checks-contract.sh
  - tests/smoke-test.sh
product: {}
keywords:
  - le tour ne peut pas se clore
  - AIC_DOC_GATE=off désactive le blocage
  - chemin substantiel non couvert
  - avertissement orphelin non bloquant
  - stop_hook_active évite la boucle
  - code modifié sans fiche à jour
  - message decision block reason
external_refs: {}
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
  step: "tests rapides déclarés par le projet lancés en fin de tour, rouge bloquant une fois par contenu"
  blockers: []
  resume_hint: "Rouverte le 2026-10-17 (objectif O4, écritures automatiques visibles). Vérifier en conditions réelles l'affichage du systemMessage dans Claude Code ; Codex n'exécute pas l'archivage en fin de tour, donc rien à afficher côté Codex."
  updated: 2026-12-25
---

# Forcer la fraîcheur documentaire en fin de tour (gate Stop)

## Résumé

Le gate de fraîcheur documentaire ne tournait qu'au `git commit` (`PreToolUse(Bash)` → `check-commit-features.sh` → `--staged --strict`). La fenêtre « édité → vérifié → *done* annoncé, mais ni commité ni doc à jour » — exactement le moment où l'agent rend la main — n'avait aucun garde-fou. Cette feature ajoute un hook `Stop` bloquant qui force la mise à jour de la fiche/worklog impactée avant qu'un tour puisse se clore, en réutilisant le moteur de fraîcheur existant via un nouveau mode **working-tree**.

## Objectif

Rendre déterministe la promesse « avant DONE, la doc de la feature impactée est à jour ; tout chemin touché est couvert par une feature ». Ne plus dépendre de la vigilance humaine (« pas de doc impactée ? ») pour déclencher la mise à jour.

## Périmètre

### Inclus

- Mode `--worktree` de `check-feature-freshness.sh` : logique **présence-based** comme `--staged`, mais sur tout le working tree (`collect_uncommitted_paths` = staged ∪ non-stagé ∪ untracked non-ignorés), restreinte aux chemins **substantiels** (périmètre `coverage`).
- `stop-doc-gate.sh` : orchestrateur read-only qui traduit l'échec de fraîcheur en `{"decision":"block","reason":…}` (mécanisme de blocage Claude Code), gère `stop_hook_active` (anti-boucle) et l'échappatoire `AIC_DOC_GATE=off`. Signale les **orphelins** (chemin substantiel couvert par aucune feature) en **avertissement non bloquant**.
- `stop-sequence.sh` : hook `Stop` unique qui **sérialise** le gate read-only AVANT l'archivage (`auto-worklog-flush` → `auto-progress` → `context-relevance-log summary`). Nécessaire car les hooks Stop tournent en parallèle.
- Câblage `Stop` dans `.claude/settings.json` (+ jinja) ramené à un seul hook (`stop-sequence.sh`).
- Tests rapides déclarés par le projet (`quality.fast_test_cmd`, facultatif) : lancés en fin de tour, rouge bloquant.
- Essai réel (`quality.try_cmd`, facultatif) : `aic.sh essai` lance le produit et garde la trace du contenu essayé ; en fin de tour, un
  changement sans trace est signalé une fois par contenu, sans bloquer (`essai.sh`).
- Helper `_lib.sh` `path_in_coverage_scope` (+ readers `coverage`) pour la définition « substantiel ».
- Documentation : `QUALITY_GATE.md` (section dédiée) + jinja.

### Hors périmètre

- La garantie **bloquante stable** reste `commit-msg` (`--staged --strict`) + CI, agent-agnostique. Ce gate Stop est une couche de forcing branchée par défaut côté Claude (`stop-sequence.sh`) et, depuis le 2026-08-07, côté Codex quand cet agent est sélectionné (`.codex/hooks.json`, opt-out `enable_codex_hooks=false`, protocole `decision:block` partagé — voir `workflow/codex-hooks-parity`) ; le warn orphelins reste un canal Claude.
- La refonte du modèle `touches:`/`touches_shared:` (ex. reclasser `_lib.sh` en partagé pour alléger l'obligation multi-features). Noté en Risques.
- La factorisation du parseur de config `coverage` (dupliqué entre `check-feature-coverage.sh` et `_lib.sh`). Noté en Risques.
- L'idempotence du Stop sur tour non structurel (`workflow/stop-hook-idempotence`, livrée).

### Granularité / nommage

Surface = wiring `Stop` + orchestrateur. Scope primaire `workflow` (famille `stop-hook-idempotence`, `pre-turn-reminder`, `auto-worklog`). HANDOFF `quality` pour le moteur (`doc-freshness`) et le contrat read-only (`read-only-checks-contract`).

## Invariants

- **Présence-based, jamais timestamp** : le mode `--worktree` ne compare jamais des dates de commit (contrairement au mode historique). Il regarde uniquement si la fiche/worklog est présente dans le change set, comme `--staged`. Évite le « treadmill staleness » refusé par `doc-freshness` (audit U4).
- **Read-only** : index temporaire via `mktemp`, jamais d'écriture de `.ai/.feature-index.json` (contrat `read-only-checks-contract`). Le gate (`stop-doc-gate.sh`) ne mute rien ; seul l'archivage (déclenché par `stop-sequence.sh` après le gate) mute, comme avant.
- **Sévérité différenciée** : fraîcheur = bloquant ; orphelin/couverture = avertissement (créer/rattacher une fiche est un jugement scope/id non automatisable).
- **Gate AVANT archivage** : `stop-sequence.sh` observe le working tree avant que `auto-worklog-flush` ne touche le worklog. Sinon l'entrée worklog auto satisferait le gate.
- **Fail-open** : git/jq absents, timeout du hook, ou erreur d'archivage ⇒ le tour se termine (best-effort). La garantie dure reste git/CI.
- Le gate commit existant (`--staged --strict`) est inchangé : aucune régression.

## Décisions

- **Correction de la cause racine** : le mode sans `--staged` (historique) compare des timestamps de commits et est aveugle aux édits non commités. Vérifié empiriquement. Il fallait un nouveau mode `--worktree`, pas un re-câblage de l'existant.
- **Blocage Claude Code** : un `Stop` hook ne bloque pas avec `exit 1` (traité comme erreur non bloquante). Le gate émet `{"decision":"block","reason":…}` (exit 0). `stop_hook_active` relâche pour éviter la boucle.
- **Parallélisme des hooks Stop** (doc officielle : « All matching hooks run in parallel ») ⇒ on ne peut pas garantir l'ordre par position dans le tableau. D'où `stop-sequence.sh` qui sérialise gate → archivage dans un seul process. Sans cela, `auto-worklog-flush` (qui auto-appende au worklog des features dont le code a changé) neutraliserait le gate.
- **Anti-bruit (« substantiel »)** : réutilise `coverage.roots` + `coverage.extensions` (override `.ai/project/config.yml`). Zéro nouveau concept de config. Un chemin ne déclenche la fraîcheur que s'il est sous une racine de code avec une extension de code.
- **Échappatoire** : `AIC_DOC_GATE=off` (WIP multi-tour, refactor pur), tracée et documentée.
- **Parité runtime** : Claude et Codex réutilisent `stop-doc-gate.sh` et son protocole `decision:block`; Claude l'orchestre dans `stop-sequence.sh`, Codex l'appelle depuis `.codex/hooks.json`. Pour tout agent sans hooks ou en opt-out, l'événement universel reste le commit couvert par `.githooks/commit-msg`.

- 2026-10-17 — écritures automatiques visibles, recherche de réutilisation (`.ai/rules/utility-reuse.md`). Requêtes : `features-search.sh` « fichiers modifiés depuis un marqueur », « écritures automatiques visibles fin de tour » (aucune fiche) ; code : `rg -- -newer .ai/scripts/*.sh`. Candidats examinés : `feature_docs_newer_than` et `feature_mesh_dirs_newer_than` (`.ai/scripts/_lib.sh:234-296`, `core/feature-index-cache`). Choix : **réutiliser** la définition canonique du dossier des fiches (`AI_CONTEXT_FEATURES_DIR` de `_lib.sh`, `docs_root` rendu par Copier) ; **comparaison locale** d'empreintes dans `stop-sequence.sh`, car les deux candidats comparent des dates (précision du système de fichiers, horloge), rendent un booléen, se limitent aux fiches canoniques de profondeur 2 ou aux dossiers et n'énumèrent ni journaux ni annexes ; un seul appelant, donc pas de nouvelle capacité commune.

- 2026-12-25 — Vérifier le résultat, pas seulement la doc (demande de Huy, « réparer les vérifications »). Le gate bloquait sur une fiche oubliée, jamais sur un test rouge. Choix : une commande **déclarée** par le projet, jamais devinée ; absente, rien ne change. Déclencheur : le contenu hors documentation diffère de la branche par défaut, commits de la branche compris, car un agent commite souvent avant de finir son tour. Verdict mémorisé par contenu dans le dossier Git, hors du dépôt versionné. Un même rouge ne bloque qu'une fois : un échec étranger au travail ne doit pas enfermer l'agent. Il est rejoué à chaque fin de tour, car la réparation peut être hors du dépôt (dépendance installée, service démarré) ; un vert et un dépassement de délai ne sont pas rejoués. Le rouge est mémorisé avec les fichiers que les tests viennent d'écrire ; un rapport qui change à chaque tour sans être ignoré par Git relance donc les tests. Les processus lancés par les tests sont arrêtés à la fin et si le hook est interrompu. Sans dépôt distant, la base est la branche locale `main` ou `master` ; en travaillant directement dessus, un rouge déjà commité n'est pas vu.
- 2026-12-25 — Réutilisation (`.ai/rules/utility-reuse.md`) : `content_tree` de `check-baseline-regression.sh` calcule déjà l'arbre du contenu courant, mais reste interne à ce script et inclut la documentation. La partager demanderait de modifier `_lib.sh`, donc sept fiches ; copie locale de cinq lignes retenue. À factoriser si un troisième appelant apparaît.

## Comportement attendu

1. Fin de tour Claude → `stop-sequence.sh` (hook `Stop` unique).
2. Lit `stop_hook_active` ; si vrai → relâche (archivage normal).
3. `AIC_DOC_GATE=off` → relâche.
4. Lance `stop-doc-gate.sh` (read-only) : `check-feature-freshness.sh --worktree --strict` sur les chemins substantiels. Si un chemin couvert a changé sans fiche/worklog dans le change set → `decision:block` avec le motif (features + fichiers + action + échappatoire + orphelins éventuels). Le tour ne peut pas se clore.
5. Sinon : exécute l'archivage (flush → progress → relevance) puis relaie l'éventuel avertissement orphelin (`additionalContext`).

- Écritures automatiques visibles (2026-10-17) : après l'archivage de fin de tour, `stop-sequence.sh`
  liste les fichiers du dossier des fiches apparus ou modifiés pendant cet archivage (au plus 20),
  repérés par comparaison d'empreintes `cksum` avant et après, dans un `systemMessage` affiché au
  développeur. Coût mesuré : environ 30 ms par empreinte sur 224 fichiers (2,8 Mo), deux par fin de tour.
  Le message décrit une différence observée pendant l'archivage, sans attribution certaine : une
  écriture concurrente dans cet intervalle (une fraction de seconde, tour de l'agent terminé) serait
  aussi listée. Sans écriture, aucune sortie supplémentaire ; un
  avertissement du gate est conservé et complété ; un blocage reste relayé tel quel, sans archivage.

## Contrats

- Variable d'env : `AIC_DOC_GATE=off|0|false|no` désactive le blocage (relâche tout).
- Entrée : payload Stop JSON sur stdin (`stop_hook_active`).
- Sortie blocage : `{"decision":"block","reason":<str>}` sur stdout, exit 0.
- Sortie warn orphelin : stderr + `{"hookSpecificOutput":{"hookEventName":"Stop","additionalContext":<str>}}`, exit 0.
- Configuration : `quality.fast_test_cmd` (absente = pas de tests) et `quality.fast_test_timeout` (secondes, 60 par défaut, 90 au plus), lues dans `.ai/project/config.yml` puis `.ai/config.yml` ; `AI_CONTEXT_FAST_TEST_CMD` surcharge la commande ; `AIC_TEST_GATE=off` coupe ce seul contrôle. Git seulement.
- Tests rouges : blocage avec la fin du journal. Même contenu déjà rouge, relance après blocage ou délai dépassé : `systemMessage`, sans blocage.
- Code retour toujours 0 (le blocage passe par le JSON, pas l'exit code).
- Nouveau mode CLI réutilisable : `check-feature-freshness.sh --worktree [--warn|--strict]`.

## Validation

`tests/unit/test-stop-turn-doc-gate.sh` (enregistré dans `tests/smoke-test.sh`) :

1. Working tree propre → pas de block.
2. Code couvert modifié sans doc → `--worktree --strict` échoue ; gate émet `decision:block` nommant la feature.
3. `stop_hook_active=true` → jamais de block (anti-boucle).
4. `AIC_DOC_GATE=off` → jamais de block.
5. Worklog de la feature aussi modifié → gate passe.
6. Orphelin substantiel → avertissement (stderr), pas de block.
7. Sequencer : block → archivage sauté ; pass → archivage exécuté.
8. Tests rapides : rien sans changement ou pour la seule documentation ; vert réutilisé ; rouge bloquant une fois ; relance non bloquante ; délai dépassé signalé ; rouge déjà commité détecté.

Read-only : `tests/unit/test-read-only-checks-contract.sh` étendu (`--worktree --warn` et `stop-doc-gate.sh` ne créent pas l'index).

Preuve attendue : `bash tests/smoke-test.sh` PASS + `bash .ai/scripts/check-dogfood-drift.sh` aligné.

Preuve de clôture 2026-07-03 :

- `bash tests/unit/test-stop-turn-doc-gate.sh` PASS.
- `bash tests/unit/test-read-only-checks-contract.sh` PASS.
- `bash -n .ai/scripts/stop-doc-gate.sh .ai/scripts/stop-sequence.sh .ai/scripts/check-feature-freshness.sh template/.ai/scripts/stop-doc-gate.sh.jinja template/.ai/scripts/stop-sequence.sh.jinja template/.ai/scripts/check-feature-freshness.sh.jinja` PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- `bash tests/smoke-test.sh` PASS.

- `tests/unit/test-stop-sequence-visible-writes.sh` : écriture listée sans attente, aucune sortie sans
  écriture, avertissement conservé avec ou sans écriture, blocage relayé sans archivage, dossier `docs`
  personnalisé, chemin de dépôt contenant `#` et `[`, changement de phase par fichier temporaire puis `mv`.

## Risques

- **Coverage multi-features de `_lib.sh`** : `_lib.sh` est dans le `touches:` direct de ~8 features. Toute édition déclenche l'obligation de toucher leurs docs (déjà vrai au commit gate ; le gate Stop le rend visible plus tôt). Atténuation : le filtre « substantiel » et l'échappatoire ; reclassement `touches_shared:` à envisager (hors périmètre).
- **`additionalContext` sur Stop non bloquant** : la prise en compte côté agent n'est pas garantie par tous les runtimes ; le warn orphelin reste émis sur stderr en complément.
- **Fail-open au timeout** : le correctif v1.3.1 ramène le dépôt consommateur de
  référence de 28,27 s à 7,96 s sous la borne de 20 s. La garantie stable reste
  git/CI ; surveiller encore la croissance des meshes plus grands.
- **Duplication du parseur `coverage`** entre `check-feature-coverage.sh` et `_lib.sh` : bénigne, à factoriser ultérieurement.

## Cross-refs

- `quality/doc-freshness` : moteur réutilisé (`check-feature-freshness.sh`) ; ajout du mode `--worktree`. HANDOFF : respecte la politique `--warn` historique (le `--worktree` présence-based est d'une autre nature).
- `quality/read-only-checks-contract` : le gate honore le contrat read-only ; test étendu.
- `quality/review-delta-uncommitted-coverage` : réutilise `collect_uncommitted_paths` pour le change set working-tree.
- `workflow/stop-hook-idempotence` : interaction critique avec `auto-worklog-flush` (raison du sequencer).
- `workflow/auto-worklog` / `workflow/auto-progress-file-filter` : archivage désormais invoqué par `stop-sequence.sh` (logique inchangée).
- `workflow/codex-hooks-parity` : la garantie agent-agnostique reste `commit-msg`/CI.

## Historique / décisions

- 2026-12-27 — **Essai réel signalé en fin de tour** (accord de Huy sur le plan 3.1) : un essai sur six livrait un défaut avec des tests verts, celui
  où la vraie commande n'avait pas tourné. Signalement seul ; bloquer attend une mesure sans demande à tort. L'empreinte de contenu des tests rapides
  passe dans `_lib.sh` (réutilisée, pas recopiée) et sait ignorer les dossiers de tests. Écarté : un skill de plus, qui dépendrait du bon vouloir de l'agent.
  Lu dans les documentations officielles : chez Claude Code, `additionalContext` en fin de tour renvoie l'agent au travail une fois ; chez Codex,
  seul `systemMessage` est documenté pour cet événement. À vérifier sur un vrai Codex et sous Windows. TFVC : non couvert, comme les tests rapides.

- 2026-09-08 : Stop construit une seule fois l'index et le plan des matchers,
  puis les partage avec fraîcheur et détection des orphelins. Sur un dépôt
  consommateur de référence, le temps passe de 28,27 s à 7,96 s ; sortie, code
  0 et décision `block` restent strictement identiques.
- 2026-08-07 : alignement post-review sur le nouveau défaut — `.codex/hooks.json` est généré quand `codex` est sélectionné, sauf opt-out `enable_codex_hooks=false`. Le protocole et le fallback git/CI ne changent pas.
- 2026-07-06 : requalification — le protocole du gate (`stop_hook_active` + `decision:block`) est partagé Claude/Codex (doc officielle vérifiée) ; `.codex/hooks.json` généré opt-in le branche sur `Stop` côté Codex. Le warn orphelins (`hookSpecificOutput`) reste Claude-only. Livré par `workflow/codex-hooks-parity`.

- 2026-06-26 : création. Cause racine corrigée (working-tree vs historique). Découverte du parallélisme des hooks Stop → design sequencer (confirmé avec l'utilisateur). 3 décisions de cadrage tranchées : cross-scope workflow+quality, blocage jusqu'à résolution, anti-bruit via `coverage`.
- 2026-07-03 : DONE. Gate Stop livré et validé par tests ciblés, contrat read-only, dogfood drift et smoke complet.
- 2026-10-17 (réouverture, objectif O4 « écritures automatiques visibles ») : la mesure par tâche et l'incident d'une entrée de journal ajoutée sans demande montrent que le développeur ne voit pas ce que la fin de tour écrit. `stop-sequence.sh` liste désormais ces fichiers dans un `systemMessage`. Repérage par comparaison d'empreintes avant/après (indépendante de l'horloge et de la précision des dates, couvre les remplacements par `mv`) ; aucun changement du gate ni de l'ordre gate puis archivage.
- 2026-10-17 (lot des résidus de revue, après fusion dans main) : sans `jq`, le message des écritures automatiques est construit à la main (antislash et guillemet échappés, caractères de contrôle retirés) ; un avertissement du gate est alors relayé sur la sortie d'erreur (réserve de la revue O4) ; test sans `jq` ajouté.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `stop-doc-gate.sh` (+ jinja) relit l'index en cache s'il est frais au lieu d'en reconstruire un à chaque fin de tour ; décision de blocage inchangée. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `stop-doc-gate.sh` gagne l'étape « déclaration des règles métier » : si une fiche figure dans le changement, `knowledge check-links --declaration --created --changed` tourne et un refus (`RULE_DECLARATION: blocked`) bloque la fin de tour avec la même échappatoire `AIC_DOC_GATE=off`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : une erreur du contrôle de déclaration bloque la fin de tour au lieu de l'autoriser en silence (même échappatoire `AIC_DOC_GATE=off`).
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la fin de tour décide sur le code de retour du contrôle de déclaration (0, 10, 11) ; une lecture de git qui échoue compte comme « une fiche peut figurer » et mène à un contrôle impossible, bloquant.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/stop-doc-gate.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
