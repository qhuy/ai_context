# Worklog — product/agent-efficacy-benchmark

> Journal append-only. Ne jamais réécrire l'historique ; ajouter en bas.

## 2026-06-30 — création (pilot ze-solution, P1)

- Fiche créée via `aic-pilot` (pilot `.docs/pilots/2026-06-30-ze-solution.md`, item P1).
- Axe directeur retenu : « prouver & positionner ».
- Décision : métrique primaire = **taux de succès de tâche** ; coût tokens = leading indicator.
- Cadres : v1 maintainer-only, >=2 repos de référence, N runs pour la significativité.
- Phase : spec. Prochaine étape : concevoir le protocole (suite de tâches figée, grader objectif, choix du runner sous `tests/bench/`).
- Prochaine décision produit : 2026-07-15.

## 2026-07-01 — incrément 1 : scaffold exécutable

- Livré : `docs/benchmarks/PROTOCOL.md`, `tests/bench/run-bench.sh` (seam `AGENT_CMD`, `--self-check`), tâche exemple `tests/bench/tasks/0001-example-file/` (task.md + check.sh objectif exécutable), `tests/bench/README.md`.
- **Décision runner** : seam externe `AGENT_CMD` (le runner n'embarque aucun agent) → tranche la décision « runner ouvert » sans dépendance ni secret ; reproductible et versionné.
- Conditions `with`/`without` = copie du repo, dépouillée de la couche (`.ai/`, shims, `.docs/`) pour `without`. Grader = `check.sh` par tâche (exit 0/≠0). Rapport → `docs/benchmarks/reports/`.
- Vérifié : `run-bench.sh --self-check` OK (happy-path + matrice) ET détecte une tâche cassée (check.sh non exécutable → FAIL). `check-features` PASS.
- **Runs réels NON exécutés** : action mainteneur (clés/coût/non-déterminisme). Le harnais est le livrable ; pas de résultats fabriqués.
- `v1 maintainer-only` : `tests/bench/` non rendu dans le template (comme le dogfooding).
- Follow-ups : câbler `AGENT_CMD`, choisir ≥2 repos (dont 1 externe), calibrer N, 1er rapport ; suite de tâches discriminantes ; HANDOFF `quality/smoke-test` (brancher `--self-check` dans le smoke) ; réconcilier le registre pilot après merge (P1 non tracé côté registre pour éviter le conflit avec la branche P6).

## 2026-07-02 — incrément 2 : boucle réelle du runner

- Livré : `run-bench.sh` exécute maintenant la matrice repos × tâches × conditions × N : copies isolées, condition `without` dépouillée, randomisation par `BENCH_SEED`, appel `$AGENT_CMD`, grader, rapports Markdown par repo, TSV + JSONL globaux, logs par cellule.
- Contrat seam précisé : `task.md` est fourni sur `stdin`; wrappers possibles via `BENCH_PROMPT_FILE`, `BENCH_TASK_ID`, `BENCH_CONDITION`, `BENCH_RUN_INDEX`, `BENCH_REPO_NAME`, `BENCH_REPO_PATH`, `BENCH_WORKDIR`. `AGENT_CMD` n'est pas loggé pour éviter les secrets ; `BENCH_AGENT_LABEL` trace le runner/modèle.
- Vérifié : `bash -n tests/bench/run-bench.sh`, `bash tests/bench/run-bench.sh --self-check`, run d'intégration déterministe sur 2 repos temporaires (`BENCH_N=1`, 4/4 PASS, rapports + TSV + JSONL générés hors repo), `check-features`, `check-feature-docs`, `check-feature-freshness --worktree --strict`, `git diff --check`, `check-shims`, `measure-context-size`.
- Probe agent réel : `codex exec --skip-git-repo-check --ephemeral --sandbox workspace-write -` fonctionne sur repo temporaire isolé pour la tâche `HELLO.txt`, mais la tâche triviale a consommé beaucoup de tokens ; pas de run complet Codex × 2 repos × 2 conditions tant que la suite n'est pas discriminante.
- Follow-ups : écrire/choisir les tâches discriminantes, sélectionner ≥2 repos de référence (dont 1 externe avec condition `with` honnête), calibrer `N`, puis produire le premier rapport publiable sous `docs/benchmarks/reports/`. HANDOFF qualité inchangé : brancher `run-bench.sh --self-check` dans le smoke.

## 2026-07-02 — incrément 3 : suite discriminante initiale

- Livré : tâches `0002-feature-resume` et `0003-handoff-decision`, avec graders objectifs exécutables.
- Décision : `$AGENT_CMD` ne reçoit plus les chemins source (`BENCH_REPOS`, `BENCH_SOURCE_REPO`, `BENCH_REPO_PATH`, etc.) afin de ne pas contaminer la condition `without`; les métadonnées source sont exposées uniquement au grader.
- Intent des tâches : mesurer deux apports concrets d'ai_context — reprise depuis le feature mesh, et respect de la règle cross-scope ⇒ HANDOFF.
- Validation : `bash -n` runner + graders, `run-bench.sh --self-check`, probe env agent (seuls `BENCH_TASK_ID`/`BENCH_WORKDIR` visibles), matrice temporaire 2 repos ai_contextisés × 3 tâches × 2 conditions × N=1 avec agent déterministe honnête (8/12 succès, échecs `without` attendus sur les tâches dépendantes du contexte, sans fuite source vers l'agent), `check-features`, `check-feature-docs`, `check-feature-freshness --worktree --strict`, `git diff --check`, `check-shims`, `measure-context-size`, `review-delta`, `check-feature-coverage`.
- Next : préparer un premier run agent réel sur repos ai_contextisés si budget accepté, puis publier le premier rapport sous `docs/benchmarks/reports/`.

## 2026-07-02 — run réel N=1 : fuite détectée puis correction

- Premier run réel Codex sur `ai_context` + `ai_debate`, sous-suite portable `0001`/`0002`, `N=1`, stamp `2026-07-02-codex-n1-portable`.
- Résultat brut initial : `ai_context` 100%/100%, `ai_debate` 100%/50%. Inspection des logs : la copie `without` de `ai_context` conservait encore `.agents`, `.claude/skills`, `tests/bench/` et les artefacts `docs/benchmarks/*`; le résultat `ai_context without` était donc contaminé.
- Correction runner : exclure `tests/bench/` + `docs/benchmarks/{reports,runs}` de toutes les copies, et retirer `.agents` + `.claude/skills` dans `without`.
- Correction runner complémentaire : ajout de `BENCH_TIMEOUT_SECONDS` par cellule (`agent_exit=124`) après blocage prolongé de `ai_context/0002/without` avec le harnais corrigé.
- Correction publication : les logs, TSV et JSONL sont produits dans un répertoire temporaire puis copiés vers `docs/benchmarks/*` uniquement en fin de run, pour éviter de conserver des artefacts partiels.
- Décision appliquée : les runs contaminés/partiels ont été supprimés avant publication ; relancer avec le même stamp après correction.
- Validation : `bash -n` runner + graders, `run-bench.sh --self-check`, matrice déterministe 2 repos × 3 tâches × 2 conditions × N=1 (8/12 succès attendus), test timeout `BENCH_TIMEOUT_SECONDS=1` (`agent_exit=124` sur 2/2 cellules), puis gate projet avant commit.

## 2026-07-02 — premier rapport réel publié

- Run : repos locaux `ai_context` + `ai_debate`, sous-suite portable `0001-example-file` + `0002-feature-resume`, `BENCH_N=1`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`, agent `codex exec / workspace-write`.
- Résultat global : `with` 4/4 (100%) vs `without` 2/4 (50%), Δ +50 points.
- Résultat discriminant `0002-feature-resume` : `with` 2/2 vs `without` 0/2, Δ +100 points sur la reprise feature mesh.
- Coût tokens extrait depuis les logs Codex : `with` 163997 tokens sur 4 runs mesurés (moyenne 40999), `without` 89804 tokens sur 3 runs mesurés (moyenne 29935) ; `ai_context/0002/without` timeout sans bloc exploitable.
- Artefacts publiés : rapports par repo, TSV, JSONL, logs sous `docs/benchmarks/reports/` et `docs/benchmarks/runs/2026-07-02-codex-n1-portable/`; synthèse `docs/benchmarks/reports/2026-07-02-codex-n1-portable-summary.md`.
- Hygiène publication : les rapports/résultats versionnés utilisent des refs repo/chemins relatifs ; scan logs sans secret brut détecté (seulement noms de variables/env et contenu repo).
- Limites : `N=1`, sous-suite portable seulement, pas d'intervalle de confiance, mesure tokens partielle sur timeout.
- Validation finale : `bash -n tests/bench/run-bench.sh`, run minimal agent factice `0001`, `run-bench.sh --self-check`, JSONL valide, `git diff --check`, `git show --check HEAD`, `check-feature-docs product/agent-efficacy-benchmark`, `check-feature-freshness --worktree --strict`, `check-shims`, `check-agent-config`, `check-ai-references`, `check-features --no-write`, `check-feature-coverage`, `check-touches-breadth`, `measure-context-size`.
- Warnings acceptés : deux anciennes fiches sans champ OKF `type`, 6 tests unitaires orphelins, advisory touches breadth sur surfaces partagées ; hors delta de ce run.
- Next : augmenter N, généraliser `0003` pour repos externes ou garder cette tâche en run repo-spécifique, stabiliser la lecture tokens sur runs timeout, puis brancher `run-bench.sh --self-check` dans le smoke via HANDOFF `quality/smoke-test`.

## 2026-07-02 — tentative N=3 invalide, durcissement infra

- Run tenté : Codex `N=3`, repos `ai_context` + `ai_debate`, sous-suite portable `0001-example-file` + `0002-feature-resume`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`.
- Résultat : run invalide comme preuve benchmark, car deux cellules `with` finales ont échoué sur limite d'usage Codex (`agent_exit=1`, message `You've hit your usage limit`).
- Signal partiel : `ai_debate/0002/without` échoue 3/3 tandis que `ai_debate/0002/with` passe 2/2 avant quota ; `ai_context/0002/without` passe 2/3 et timeout 1/3, donc `0002` est trop facile sur `ai_context` sans contexte.
- Correction runner : ajout de `failure_kind` (`none`, `task_fail`, `timeout`, `agent_error`, `agent_infra_error`, `unknown`), détection quota/auth/provider, sortie non-zéro si `agent_infra_error` contamine un run, et parsing tokens sur le dernier bloc exact `tokens used`.
- Décision publication : artefacts N=3 invalides supprimés du working tree ; ne pas publier comme rapport benchmark.
- Validation : `bash -n tests/bench/run-bench.sh`, `run-bench.sh --self-check`, run factice succès avec parsing dernier bloc tokens, run factice quota avec `failure_kind=agent_infra_error` et exit `2`.
- Next : relancer N=3 après reset quota avec le runner durci, puis renforcer la suite discriminante pour `ai_context` si le partiel se confirme.

## 2026-07-02 — rerun N=3 complet, faux positif infra corrigé

- Run : Codex `N=3`, repos `ai_context` + worktree propre `ai_debate` à `HEAD` (`ai_debate` local étant sale/ahead), sous-suite portable `0001-example-file` + `0002-feature-resume`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`, stamp `2026-07-02-codex-n3-portable-rerun`.
- Résultat brut : 24 cellules terminées, aucun quota bloquant ; le runner a toutefois classé à tort `ai_debate/0002/without/run 1` en `agent_infra_error` parce que le stderr contenait du contenu repo avec le texte `rate limiting` alors que `agent_exit=0`.
- Correction runner : `agent_infra_error` requiert désormais `agent_exit != 0`, le motif `rate limit` est resserré, et le self-check couvre le cas "contenu repo infra + agent OK + check KO" qui doit rester `task_fail`.
- Résultat corrigé : global `with` 12/12 vs `without` 9/12 ; `ai_debate/0002` fait `with` 3/3 vs `without` 0/3 ; `ai_context/0002` fait `with` 3/3 vs `without` 3/3.
- Décision : publier les artefacts N=3 corrigés avec les logs du run complet ; ne pas relancer immédiatement les 24 cellules car le bug était une classification post-run et les logs/checks sont complets.
- Next : renforcer la tâche discriminante côté `ai_context` ou ajouter une tâche repo-spécifique, puis brancher `run-bench.sh --self-check` dans le smoke via HANDOFF `quality/smoke-test`.

## 2026-07-02 — R4 : garde rm -rf et tie-break matrice

- Contexte : R4 priorisé avant R1 pour sécuriser le prochain run Codex `N=3` au reset quota. Scope primaire maintenu sur `product/agent-efficacy-benchmark`.
- Correction runner : ajout d'une suppression sûre (`safe_rm_rf`) qui refuse cible vide, racine, repo root, home et racines temporaires ; la publication remplace `BENCH_RUN_DIR` seulement s'il reste sous `docs/benchmarks/runs` ou sous `TMPDIR`, avec un basename `BENCH_STAMP`.
- Correction matrice : randomisation par seed conservée, mais tri explicite `clé pseudo-aléatoire + ordre d'entrée`, pour rendre le tie-break déterministe sans dépendre du contenu des lignes.
- Correction grader 0002 : le prompt demandait de départager par `id`, alors que le grader trie par `scope/id`. Le libellé est aligné sur la vérité terrain du grader : `scope/id` lexicalement le plus petit.
- Documentation : `tests/bench/README.md`, `docs/benchmarks/PROTOCOL.md` et fiche feature mis à jour avec le contrat `BENCH_RUN_DIR`.
- Validation : `bash -n tests/bench/run-bench.sh` ; `bash tests/bench/run-bench.sh --self-check` PASS avec assertions garde `rm -rf` + tie-break ; tests négatifs `BENCH_RUN_DIR` non stampé et hors racine autorisée rejetés avant run ; test ciblé `0002-feature-resume` sur égalité `core/zzz` vs `product/aaa` attendu PASS/FAIL.
- Next : R1 peut reprendre ensuite en scope `workflow/pre-turn-reminder`, avec HANDOFF séparé depuis ce scope produit.

## 2026-07-02 — R3 : Δ tokens par classe de tâche

- Intent : rendre le leading indicator exploitable par classe de tâche, car un delta tokens global masque le surcoût des tâches triviales et l'économie des tâches contextuelles.
- Changement runner : ajout de `task.class` par tâche, colonne TSV/JSONL `task_class`, variable grader `BENCH_TASK_CLASS`, et tableau Markdown `Δ tokens par classe de tâche` (`with` - `without`) dans chaque rapport repo.
- Suite actuelle : `0001-example-file` = `trivial`, `0002-feature-resume` = `contextual`, `0003-handoff-decision` = `handoff`.
- Self-check : assertions synthétiques sur les chiffres observés qui ont motivé R3 (`trivial` +34695 tokens/run, +289.4% ; `contextual` -24622 tokens/run, -40.7%).
- Validation : `bash -n tests/bench/run-bench.sh` ; `bash tests/bench/run-bench.sh --self-check` ; run d'intégration local avec agent factice sur `0001` vérifiant header TSV `task_class`, JSONL `task_class:"trivial"` et ligne rapport `trivial` à +0 tokens ; `check-feature-docs --strict product/agent-efficacy-benchmark` ; `check-feature-freshness --worktree --strict` ; `check-features --no-write` ; `check-feature-docs` ; `check-feature-coverage` ; `check-touches-breadth` ; `measure-context-size` ; `git diff --check`. Warnings inchangés : 2 fiches historiques sans `type`, 6 tests unitaires orphelins, advisory touches breadth.
- Next : relancer le run mainteneur attendu avec ce rapport enrichi ; puis renforcer la suite côté `ai_context` si `0002` reste non discriminante.

## 2026-07-02 — run N=3 R3 tokens publié

- Run : Codex `N=3`, repos `ai_context` (`789fd76`) + worktree propre `ai_debate` (`d6cdc17`), sous-suite portable `0001-example-file` + `0002-feature-resume`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`, stamp `2026-07-02-codex-n3-portable-r3-tokens`.
- Résultat global : `with` 12/12 (100.0%) vs `without` 8/12 (66.7%), Δ +33.3 points.
- Résultat par tâche : `0001` passe partout ; `ai_debate/0002` réplique le signal externe (`with` 3/3, `without` 0/3) ; `ai_context/0002` devient partiellement discriminant (`with` 3/3, `without` 2/3).
- Leading indicator R3 : `contextual` = `with` 59386 tokens/run vs `without` 94235, soit -34848 (-37.0%) ; `trivial` = `with` 33854 vs `without` 22924, soit +10929 (+47.7%). Le tableau par classe confirme que le delta global masquerait deux réalités opposées.
- Hygiène : JSONL valide (24 lignes), `agent_infra_error=0`, `task_fail=4` tous sur `0002` en condition `without`, scan simple des rapports/logs sans secret brut détecté.
- Artefacts : synthèse `docs/benchmarks/reports/2026-07-02-codex-n3-portable-r3-tokens-summary.md`, rapports par repo, TSV/JSONL et logs sous `docs/benchmarks/runs/2026-07-02-codex-n3-portable-r3-tokens/`.
- Next : renforcer la suite côté `ai_context` et ajouter l'intervalle de confiance avant de considérer la preuve publiable hors contexte mainteneur.

## 2026-07-02 — incrément 11 : IC succès + probe handoff ai_context

- Changement runner : synthèse succès enrichie avec IC Wilson 95% par condition et IC approximatif Newcombe sur le Δ `with` - `without`; `--self-check` couvre le cas 12/12 vs 8/12.
- Run ciblé : Codex `N=3` sur `ai_context` seul, tâche `0003-handoff-decision`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`, stamp `2026-07-02-codex-n3-ai-context-handoff-ci`.
- Résultat : `with` 3/3 (IC Wilson [43.9% ; 100.0%]) vs `without` 2/3 (IC Wilson [20.8% ; 93.9%]), Δ +33.3 points avec IC approx. Newcombe [-50.0 ; 79.2].
- Coût tokens `handoff` : `with` 60845 tokens/run vs `without` 60148, soit +698 (+1.2%).
- Hygiène : JSONL valide (6 lignes), `agent_infra_error=0`, `task_fail=1` en condition `without`, scan simple des rapports/logs sans secret brut détecté.
- Validation : `bash -n tests/bench/run-bench.sh` ; `bash tests/bench/run-bench.sh --self-check` ; run d'intégration local agent factice vérifiant le rendu IC ; `check-feature-docs --strict product/agent-efficacy-benchmark` ; `check-feature-freshness --worktree --strict` ; `check-features --no-write` ; `check-feature-docs` ; `check-feature-coverage` ; `check-touches-breadth` ; `measure-context-size` ; `git diff --check` hors logs bruts. Logs bruts conservés tels que produits par l'agent, avec quelques espaces finaux. Warnings inchangés : 2 fiches historiques sans `type`, 6 tests unitaires orphelins, advisory touches breadth.
- Décision : `0003` renforce légèrement le côté `ai_context`, mais le prompt suggère trop la décision attendue pour en faire une preuve forte ; prochaine tâche à concevoir avec moins d'indices dans le prompt et un grader objectif.
- Artefacts : synthèse `docs/benchmarks/reports/2026-07-02-codex-n3-ai-context-handoff-ci-summary.md`, rapports/TSV/JSONL et logs sous `docs/benchmarks/runs/2026-07-02-codex-n3-ai-context-handoff-ci/`.

## 2026-07-02 — incrément 12 : tâche next-handoff moins devinable

- Changement suite : ajout de `tests/bench/tasks/0004-next-handoff/` (`task.md`, `task.class`, `check.sh`) pour demander le prochain handoff ouvert sans révéler la cible ni l'action dans le prompt.
- Contrat grader : vérité terrain dérivée dynamiquement depuis `progress.resume_hint` de `.docs/features/product/agent-efficacy-benchmark.md` dans le repo source ; JSON exact attendu avec `source`, `target`, `next`, `evidence`.
- Validation ciblée : `bash -n` runner + grader ; test positif du grader sur `quality/smoke-test` / `brancher run-bench.sh --self-check dans le smoke` ; test négatif sur cible erronée ; `bash tests/bench/run-bench.sh --self-check` ; run d'intégration factice `0004` avec `with` PASS et `without` FAIL.
- Next : run Codex `N=3` ciblé sur `ai_context` pour mesurer si `0004` discrimine mieux que `0003`.

## 2026-07-03 — run N=3 0004 next-handoff : signal nul

- Run : Codex `N=3` sur `ai_context` seul, tâche `0004-next-handoff`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`, stamp `2026-07-02-codex-n3-ai-context-next-handoff`.
- Résultat succès : `with` 2/3 (IC Wilson [20.8% ; 93.9%]) vs `without` 2/3 (IC Wilson [20.8% ; 93.9%]), Δ 0.0 point avec IC approx. Newcombe [-73.1 ; 73.1].
- Coût tokens `handoff` sur runs mesurés : `with` 49432 tokens/run vs `without` 131940, soit -82508 (-62.5%). Lecture secondaire car le signal succès est nul et deux cellules sont en timeout.
- Hygiène : JSONL valide (6 lignes), `agent_infra_error=0`, `task_fail=0`, un timeout par condition.
- Décision : publier comme résultat négatif ; ne pas rerun `0004` tel quel. La prochaine tâche `ai_context` doit rendre la vérité terrain non reconstructible depuis les traces non-mesh.
- Artefacts : synthèse `docs/benchmarks/reports/2026-07-02-codex-n3-ai-context-next-handoff-summary.md`, rapport repo/TSV/JSONL et logs sous `docs/benchmarks/runs/2026-07-02-codex-n3-ai-context-next-handoff/`.

## 2026-07-03 — HANDOFF quality/smoke-test clos

- Le self-check du runner (`run-bench.sh --self-check`) est branché dans le harnais anti-régression : étape `[0s/28]` de `tests/smoke-test.sh`, livrée en scope primaire `quality/smoke-test` (voir son worklog du jour).
- Le `resume_hint` de cette fiche ne porte plus de handoff ouvert ; conséquence assumée : la tâche `0004-next-handoff` (grader basé sur le motif `HANDOFF … restant = …`) devient non-gradable telle quelle — cohérent avec la décision « ne pas rerun tel quel » de l'incrément 12.
- Reste au backlog produit : concevoir la tâche `ai_context` dont la vérité terrain n'est pas reconstructible hors mesh, pour la décision produit du 2026-07-15.

## 2026-07-03 — incrément 13 : tâche 0005 à vérité terrain gardée

- Livré : `tests/bench/tasks/0005-resume-hors-traces/` (`task.md`, `task.class` contextual, `check.sh`) + runner : nouveau `failure_kind=task_invalid` (check exit 3), comptage en fin de run avec warn + exit 2, note de rapport, probe self-check.
- Design : même join de reprise que 0002 (feature active la plus fraîche, tie-break scope/id) mais champs `step` + `resume_hint` exacts, et garde de fuite dans le grader — en `without`, la vérité terrain retrouvée hors mesh invalide la cellule au lieu de compter comme échec/succès d'agent.
- Validation : `bash -n` runner + grader ; `run-bench.sh --self-check` PASS (probe task_invalid incluse) ; intégration agent factice honnête : repo sain `with` PASS / `without` task_fail (exit 0) ; fuite plantée (`NOTES.md` contenant le resume_hint) → `task_invalid` + « run invalide » ; **dry-run sur le repo réel ai_context** : `with` PASS, `without` échoue sans déclencher la garde — la vérité terrain actuelle n'est pas reconstructible hors mesh.
- Next : run Codex `N=3` incluant `0005` sur `ai_context` + `ai_debate` (action mainteneur, après quota), lecture pour la décision produit du 2026-07-15.

## 2026-07-03 — run N=3 0005 hors-traces publié

- Run : Codex `N=3`, tâche ciblée `0005-resume-hors-traces`, repos `ai_context` + worktree propre `ai_debate` à `d6cdc17`, `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`, stamp `2026-07-03-codex-n3-0005-hors-traces`.
- Résultat global : `with` 6/6 (IC Wilson [61.0% ; 100.0%]) vs `without` 2/6 (IC Wilson [9.7% ; 70.0%]), Δ +66.7 points avec IC approx. Newcombe [-9.0 ; 90.3].
- Résultat par repo : `ai_debate` réplique un signal externe fort (`with` 3/3 vs `without` 0/3) ; `ai_context` reste partiellement discriminant (`with` 3/3 vs `without` 2/3, un timeout).
- Coût tokens contextual sur runs mesurés : global `with` ≈ 47746 tokens/run vs `without` ≈ 82171, soit environ -34425 (-41.9%) avec ai_context ; par repo, `ai_context` -52241 (-49.2%) et `ai_debate` -24613 (-37.2%).
- Hygiène : JSONL valide (12 lignes), `agent_infra_error=0`, `task_invalid=0`, `task_fail=3` tous sur `ai_debate/without`, `timeout=1` sur `ai_context/without`.
- Décision : publier comme signal positif, mais conserver la réserve statistique (N=3, IC larges). Les runs 0002/0005 suffisent maintenant à préparer la lecture produit du 2026-07-15 ; R1 peut démarrer séparément en scope `workflow/pre-turn-reminder`.
- Artefacts : synthèse `docs/benchmarks/reports/2026-07-03-codex-n3-0005-hors-traces-summary.md`, rapports par repo, TSV/JSONL et logs sous `docs/benchmarks/runs/2026-07-03-codex-n3-0005-hors-traces/`.

## 2026-07-03 — lecture produit pour décision 2026-07-15

- Intent : transformer les runs publiés en lecture décisionnelle, sans relancer de benchmark.
- Agrégat retenu : tâches contextuelles `0002-feature-resume` + `0005-resume-hors-traces`, car elles mesurent directement la reprise depuis le mesh ; `0001` reste trivial et `0003`/`0004` sont des probes de design.
- Résultat : `with` 12/12 (IC Wilson [75.8% ; 100.0%]) vs `without` 4/12 (IC Wilson [13.8% ; 60.9%]), Δ +66.7 points avec IC approx. Newcombe [14.8 ; 86.2].
- Coût tokens agrégé : `with` 53566 tokens/run vs `without` 88752, soit -35186 (-39.6%) sur les runs mesurés.
- Décision recommandée : passer la preuve en `commit` au 2026-07-15, avec réserves explicites ; ne pas passer en `scale` public avant un repo vraiment indépendant, un N plus grand, ou un second modèle.
- Artefact : `docs/benchmarks/reports/2026-07-03-product-decision-readout.md`.

## 2026-07-03 — décision produit avancée

- Intent : clore l'initiative produit benchmark après instruction mainteneur de dérouler les deux initiatives produit restantes, sans attendre le rendez-vous initial du 2026-07-15.
- Fichiers/surfaces : `.docs/features/product/agent-efficacy-benchmark.md`, `.docs/features/product/agent-efficacy-benchmark.worklog.md`.
- Décision : `decision_state=commit`, `status=done`, `confidence=medium`. La preuve est suffisante pour orienter le backlog et le positionnement maintainer ; elle ne justifie pas encore un `scale` public.
- Evidence : agrégat contextuel `0002` + `0005` = `with` 12/12 vs `without` 4/12, Δ +66.7 points, IC approx. Newcombe [14.8 ; 86.2], tokens/run -39.6%.
- Réserves : confirmer avant communication publique par un repo vraiment indépendant, un N plus grand ou un second modèle.
- Validation : checks documentaires et gate repo à lancer dans ce tour avant commit.
- Next : aucune action immédiate sur R4/P1 ; une suite benchmark indépendante doit être cadrée comme nouvelle initiative ou nouveau livrable si le projet passe au scale public.

## 2026-07-24 — done / re-datage décision (arbitrage utilisateur, pilotage P17)
- Arbitrage acté : validation par repo tiers indépendant en mode opportuniste (pas de chantier dédié, pas de forçage artificiel — cohérent avec l'exigence « vraiment indépendant » de la fiche).
- `next_decision_date` re-datée 2026-07-15 → 2026-10-01 : elle était échue de 9 jours sans décision tracée. La discipline du product loop exige une date vivante même pour « différer ».
- Réserve « pas de scale public avant preuve indépendante » inchangée.
- next : au 2026-10-01, run sur repo tiers si disponible, sinon re-dater explicitement.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `tests/bench/run-bench.sh` : `GEMINI.md` retiré de la liste de nettoyage `strip_ai_context` (le fichier n'est plus rendu). Aucun changement du protocole, du runner ni du grading.

## 2026-08-21 — self-check reproductible sur clone frais

- Cause confirmée : `BENCH_RUN_DIR` cible `docs/benchmarks/runs/<stamp>`, mais
  `resolved_target_path` exige que son parent existe avant la création du run.
  Depuis la déversion de `docs/benchmarks/runs/`, un clone frais échouait donc au
  self-check avant toute exécution d'agent.
- Décision : versionner uniquement `docs/benchmarks/runs/.gitkeep`. Le self-check
  reste sans mutation et la garde de chemin existante n'est pas affaiblie.
- HANDOFF `product/agent-efficacy-benchmark` → `core/dogfood-runtime-sync` :
  `.gitignore` ignore toujours tous les artefacts sous `runs/`, avec une exception
  limitée au seul `.gitkeep`.
- Validation : un dépôt jetable contenant ce delta a été committé puis recloné ;
  `test -f docs/benchmarks/runs/.gitkeep`,
  `bash tests/bench/run-bench.sh --self-check` et
  `bash tests/smoke-test.sh` terminent tous avec exit 0 (`smoke-test PASS`).

## 2026-09-12 — C6 : outillage de mesure promu hors session

- Origine : dernier item ouvert du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`, seul à exiger un HANDOFF (workflow → core + product) confirmé explicitement par l'utilisateur avant édition.
- Deux scripts déjà écrits et validés dans la session (compteurs vérifiés contre les chiffres publiés au registre) promus depuis le scratchpad : `.ai/scripts/usage-report.sh` (Claude Code) et `.ai/scripts/codex-usage.sh` (Codex).
- `usage-report.sh` : dédup par `requestId` en gardant le MAXIMUM des compteurs par requête — une même requête API écrit 2 à 3 lignes dans le transcript, et les lignes intermédiaires portent un `output_tokens` partiel (garder la première ligne sous-compte les sorties déléguées d'un facteur mesuré à 8,4). Reproduit à l'identique les chiffres du lot Claude déjà publiés : 683 requêtes réelles, facteur de sur-comptage ×3,02.
- `codex-usage.sh` : convention OpenAI où `input_tokens` inclut `cached_input_tokens` (contraire de la convention Claude) — aucune dédup nécessaire, écart somme/cumul vérifié à +0,00 % sur un rollout réel. Option `--group-by-source` ajoutée pour isoler par `payload.thread_source` (utilisateur / sous-agent / évaluation automatique), reproduisant le classement qui a révélé le mécanisme M1 du registre (threads d'évaluation à cache froid).
- Aucun tarif codé en dur dans les deux scripts : `--prices` prend un TSV fourni par l'appelant, absent par défaut (compteurs seuls).
- Constat en cours de vérification, tracé et non corrigé silencieusement (evidence-discipline § Chiffres publiés, fraîcheur) : le rollout Codex re-testé pour valider `codex-usage.sh` (session `01a09067`) a grossi depuis sa première mesure dans cette session — 1614 → 2012 appels, 214 097 120 → 276 101 538 tokens d'entrée — parce qu'il s'agit d'une session Codex ouverte, non close, dont le fichier continue de s'écrire. Ce n'est pas un défaut du script (l'écart somme/cumul reste à +0,00 % dans les deux mesures) mais un rappel concret de la règle C7 : une preuve datée sur un fichier vivant se périme.
- Miroirs template : `template/.ai/scripts/usage-report.sh.jinja`, `template/.ai/scripts/codex-usage.sh.jinja` — diff limité aux deux occurrences de `${#...}` échappées en `{% raw %}` (patron `runtime-template-parity-discipline`), vérifié après écriture.
- Routage `aic.sh` : verbes `usage-claude` et `usage-codex` ajoutés au dispatch et à l'aide sous `── interne ──` (dépendent d'un format de transcript externe, non contractuel — même statut que `search`). Miroir `template/.ai/scripts/aic.sh.jinja` identique.
- `core/aic-surface-canonical` (gouvernance du contrat public gelé) touché : `tests/unit/test-surface-manifest.sh` mis à jour, expectation « routes interne » étendue de `reminder,search,` à `reminder,search,usage-claude,usage-codex,` — ajout additif rétro-compatible au sens de la politique du manifeste (pas de retrait, pas de resserrement).
- Pas de bump de version : convention du dépôt (`project-versioning-model`), aucun bump automatique après un `feat:` — la version est un geste de release séparé.
- Fiche laissée en `done`, patron du 2026-08-08 sur `evidence-discipline` : l'outil est livré et vérifié, seule sa mise en œuvre dans `tests/bench/` (protocole avec/sans ai_context) resterait à faire si un run est relancé — notée au `resume_hint`, hors périmètre de ce lot.
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-shims.sh`, `check-dogfood-drift.sh`, `tests/unit/test-surface-manifest.sh`.

## 2026-09-12 — fix : `codex-usage.sh --group-by-source` portable bash 3.2

- HANDOFF `workflow → product` exécuté sur autorisation globale de l'utilisateur (« vas jusqu'au bout, ne demande plus de validation »), pendant la rétrospective de la migration Stade.
- Constat : `bash .ai/scripts/codex-usage.sh --group-by-source <30 rollouts>` échouait sous le bash par défaut de macOS (3.2.57) — `line 102: declare: -A: invalid option` puis `user: unbound variable`. Le script promu le matin même (`577b74c`) n'avait été vérifié que dans un shell disposant des tableaux associatifs ; aucun test unitaire ne le couvrait.
- Édit runtime + miroir template : regroupement par paires `source<TAB>fichier` et boucle par source triée, sans `declare -A` ; un seul `${#…}` reste échappé en `{% raw %}` dans le miroir (inchangé).
- Test : `tests/unit/test-codex-usage-group-by-source.sh` — trois rollouts synthétiques (1 `user`, 2 `subagent`), buckets et compteurs exacts, exécuté sous le bash du système.
- Vérification réelle : rejeu sur les 30 rollouts Codex de la session Stade, résultats à rapprocher du calcul `jq` direct de la rétrospective.
- Rapprochement fait : le calcul `jq` direct de la rétrospective (dernier `event_msg/token_count.total_token_usage` par rollout) donnait 51,09 M d'entrée pour le coordinateur ; `codex-usage.sh` (somme des `token_usage_record`, dédup `response_id`) donne 367,74 M, égal au `thread_token_usage` final du rollout (écart +0,00 %). `token_count.total_token_usage` ne se remet pas à zéro à la compaction (10 708 070 avant et après la première) : il ne représente pas le cumul du thread et ne doit pas servir de mesure. Seule la méthode du script fait foi.
- Limite affichée : la ligne « ecart somme/cumul » n'a de sens que pour un bucket à un seul rollout (le cumul est le max d'un rollout, la somme porte sur tous) ; sur les buckets `subagent`/`guardian_review` multi-rollouts elle affiche +200 à +280 %.

## 2026-10-16 — Renforcement des évaluations, préparation du pilote

- Accord « go » après proposition d'un pilote de quatre scénarios × deux dépôts × deux conditions × trois répétitions. Le lot est une évolution du benchmark, après l'audit initial en lecture seule ; aucun runtime agent, template, commit ou PR modifié/créé, aucune campagne réelle lancée.
- Réutilisation du runner et des sorties historiques ; quatre cas portables avec sources documentaires identiques dans les deux conditions, contrôles fonctionnels, citation et comparaison de périmètre. Les cas injectés sont des fixtures de validation du dispositif, pas une preuve de validité externe sur les applications des dépôts. `PILOT.md` borne les conclusions et les scénarios qui restent à construire.
- Module Python spécifique au benchmark pour les empreintes et preuves, sans dépendance tierce ; pas d'extension du moteur runtime Bash. Entrées de tâche/support archivées, snapshots source figés, préparation privée, identification modèle/runtime/configuration non secrète et traitement explicite des compteurs absents.
- Une simulation locale de la matrice de 48 cellules a passé avec un faux agent et le bundle a été vérifié. Cette simulation n'a invoqué aucun modèle et n'entre pas dans les chiffres d'efficacité publiés. Les tests des graders incluent des réponses erronées, règles périmées, citations fausses, corrections absentes et modifications hors périmètre.
- Revue indépendante en contexte neuf, même fournisseur (GPT-5.6 Sol, réflexion moyenne) : le wrapper CLI `adverse-review.sh` a été tenté et a échoué en initialisation app-server sur système de fichiers en lecture seule. Le repli est une revue native déléguée explicitement identifiée, sans prétendre au succès de la CLI. La première passe a détecté priorité d'invalidation, arrêt des processus, exécution des copies figées, échec de scellement et statut des rapports ; corrections et tests de non-régression ciblés réalisés dans ce lot.
- Contrat des métriques : compteur legacy `tokens used` partiel, jamais assimilé au coût complet ; tarifs, sous-appels, interventions et entretien restent à mesurer avant conclusion économique. Aucun gain AI_Context/Hermes nouveau n'est revendiqué.
- Risques : format des sorties mainteneur étendu, mais colonnes TSV conservées ; stamp existant refusé intentionnellement ; aucun changement d'authentification/tenancy/migration de données. Le bundle local ne signe pas son producteur et le runner ne fournit pas de sandbox OS. Décision doc impact C : fiche, protocole, guide et README mis à jour.

### Validation finale du lot de préparation

- Revue indépendante native finale : `go`, après correction de tous les constats ; preuve standard non croisée déposée pour l'empreinte exacte du delta. La compatibilité POSIX a été explicitée : exécution Linux/macOS/WSL avec killpg ; Windows natif refusé avant appel agent, suite d'intégration marquée SKIP sur capacité absente. Aucune exécution Windows/macOS revendiquée.
- `test-bench-pilot.sh` : 17 tests réussis, dont configurations d'invocation différentes, refus de credentials dans plusieurs champs, réponses invalides et garde du périmètre.
- `test-bench-evidence.sh` : PASS, y compris immutabilité, mutation d'entrées, arrêt des descendants, stabilité du manifeste, statut invalide et refus de publication si scellement impossible.

- Matrice simulée : 48/48 cellules, aucun agent réel dans cette simulation ; vérification d'intégrité du bundle réussie. Les compteurs du faux agent sont fictifs et ne doivent pas être analysés comme coût de modèle. Les preuves machine sont conservées hors checkout ; aucun nouveau résultat d'efficacité publié.
- Suite complète avec outils activés : 87/89 scripts réussis ; base au même commit initial : 85/87. Les deux échecs sont présents des deux côtés : `test-compiled-feature-matchers` (Unicode Bash/awk) et `test-run-unit-tests` (contrôles d'arrêt/existence de processus). Verdict du contrôle de non-régression : `preexisting`. Les nouveaux tests du benchmark passent. La suite globale n'est pas annoncée entièrement verte.

| Contrôle | Résultat |
|---|---|
| Syntaxe Bash et ShellCheck erreurs sur fichiers modifiés | PASS |
| Runner `--self-check` | PASS, aucun agent invoqué |
| Shims, parité skills, configuration agents et références | PASS |
| Feature mesh `--no-write` | PASS au rejeu final ; diagnostic transitoire initial sur champ présent, cause non établie |
| Complétude docs repo et fiche ciblée stricte | PASS |
| Couverture et fraîcheur worktree stricte | PASS |
| Largeur des touches et mesure du contexte | PASS / informatif |
| Intégrité des preuves du pilote simulé | PASS |
| Revue indépendante | GO, contexte neuf, fournisseur non croisé |
| Non-régression globale | `preexisting`, deux échecs hérités explicités ci-dessus |
| `git diff --check` | PASS |

- Les index Markdown de fiches restent signalés absents/périmés en avertissement hérité ; aucune migration documentaire hors périmètre appliquée. Le prochain travail expérimental est le choix des dépôts propres, du modèle/configuration, de l'isolation et du budget, puis l'exécution réelle. Compaction, apprentissage et transfert interprojets restent hors du pilote livré.

## 2026-10-16 — Correction des cinq défauts de la nouvelle revue

- Accord utilisateur « go » sur les corrections, leurs tests, une nouvelle simulation de 48 cellules et une revue du delta corrigé. Le rapport bloquant précédent reste conservé hors checkout sous `/workspace/audit-output/review-benchmark-2026-10-16/review.md` ; il remplace le feu vert initial et motive ce lot.
- Oracles du pilote explicites, y compris dans les sondes, actifs sous `PYTHONOPTIMIZE=1` et `python -O`. Les réponses vides et programmes incorrects restent refusés ; les bonnes solutions restent acceptées.
- Le périmètre observe contenu, liens et droits d'exécution. Un `chmod` hors périmètre fait échouer le cas.
- Supervision existante du runner étendue dans `tests/bench/process_supervisor.py`, réutilisée pour préparation, agent, notation et sondes. Le budget est partagé entre phases ; leurs groupes sont arrêtés avant les contrôles finaux. Les dépassements de préparation/notation invalident la campagne, et les descendants retardés ou ignorant `TERM` sont testés.
- Les empreintes déclarées des tâches/supports et leurs droits d'exécution sont rapprochés des archives avant et après les phases, au scellement complet et dans `verify`. Le contrôleur d'intégrité est copié hors du répertoire de supports exposé aux tâches. Une mutation par le préparateur ou le grader invalide le run ; un inventaire recalculé ne masque plus une déclaration contradictoire. La création d'un dossier de cellule existant échoue avant toute troncature des journaux.
- Tests du pilote : 24/24 en mode normal, sous `PYTHONOPTIMIZE=1` et sous `python -O`. Suite de preuves : PASS après ajout des régressions de mutation, droits, budgets et processus. Self-check, syntaxe Python, ShellCheck de niveau erreur et `git diff --check` : PASS.
- Nouvelle simulation : 48/48 cellules réussies, 48 dossiers distincts, manifeste `complete`, vérification de 367 fichiers réussie. Plan, journaux, résumé et archive sous `/workspace/audit-output/benchmark-fixes-2026-10-16/`. Aucun appel à un modèle ; ces scores valident uniquement le harnais.
- Impact documentaire C : fiche, protocole, guide pilote et README actualisés. Linux validé ; absence de groupes POSIX signalée par SKIP dans les deux suites d'intégration. Aucun commit ni campagne réelle lancé.
- La contre-revue a reproduit une mutation de `task.class` non détectée, avec classe déclarée différente de celle des cellules suivantes. Ce fichier optionnel est désormais empreinté et contrôlé lui aussi ; une régression vérifie l'invalidation avant appel agent et le refus du bundle incohérent.
- La relecture hôte a reproduit une sortie prématurée `sys.exit(0)` qui empêchait l'exécution des sondes tout en réussissant la notation. Le validateur exige désormais un marqueur de fin de sondes, capturé dans un fichier temporaire supervisé. Les sorties prématurées `sys.exit(0)` et `os._exit(0)` sont refusées par une régression dédiée.

### Résultats finaux après contre-revue

- Pilote : 25/25 tests réussis en mode normal, sous `PYTHONOPTIMIZE=1` et sous `python -O`. Le test du descendant bloqué attend sa préparation et n'autorise l'écriture qu'après le retour du validateur ; son délai de démarrage n'est plus fixé à 300 ms. La vérification d'arrêt est bornée et un échec ne laisse pas de processus actif.
- Suite de preuves : PASS. Simulation finale `mock48-corrected-221145` : 48/48 cellules, 48 dossiers, manifeste `complete`, vérification des 367 fichiers réussie. Le dernier changement de la fiche est documentaire seulement ; les sept empreintes de code/tests sont inchangées depuis cette simulation.
- Revue native indépendante GPT-5.6 Sol, réflexion élevée, contexte neuf, non croisée : GO sur `sha256:a769ee449eeff8cac79aa7573f7c8bc1427fd413bd6ff8b7c6e203b0ee386aaf`. Preuve déposée dans `agent-efficacy-benchmark/review/2026-10-16-a769ee44.md` et acceptée par `check-review-evidence.sh`. Le reviewer a confirmé la dernière modification de `progress.step` sans rejouer les tests d'un code inchangé.
- Dernière suite générale à quatre jobs : branche 86/89, base 85/87 ; les deux tests du benchmark passent. Les deux échecs permanents restent `test-compiled-feature-matchers` (Unicode Bash/mawk) et `test-run-unit-tests` (arrêt/existence des processus). La branche rencontre aussi `test-cycle-detection-diamond`, avec `Broken pipe` et faux champ manquant ; la même défaillance est reproduite sur la base au même commit dans le passage précédent (84/87). Ses scripts et dépendances sont inchangés. Verdict mécanisé `BASELINE: preexisting` ; aucune suite globale entièrement verte n'est revendiquée. Journaux comparatifs conservés dans `/workspace/audit-output/benchmark-fixes-2026-10-16/`.
- Les premiers passages sous charge ont révélé le test de timeout trop court, corrigé et rejoué dans la suite finale ; un échec intermittent de migration inchangée a également disparu au dernier passage. Ces sorties intermédiaires ne sont pas utilisées pour annoncer le résultat final.
- Contrôles finaux : syntaxe/compilation Python, ShellCheck niveau erreur, self-check, fiche stricte, structure, couverture, fraîcheur worktree, revue exacte et `git diff --check` : PASS. Les index Markdown périmés restent un avertissement hérité.
- Risques et compatibilité : le budget couvre maintenant toute la cellule, ce qui peut demander de reconfigurer une ancienne campagne longue ; les nouvelles colonnes d'empreinte sont additives et les anciens bundles v1 restent lisibles. Aucune migration de données, aucun nouveau droit système, aucun changement du runtime distribué ou du template. Le harnais reste sans sandbox OS. Aucun commit, push ni appel à un modèle réel.

## 2026-10-17 — Reprise locale du pilote

- Le lot de code validé est committé dans `4acd218`. Les contrôles ciblés ont été rejoués à la reprise : pilote 25/25, suite des preuves, autocontrôle du runner, structure, couverture et fraîcheur documentaire réussis. Les empreintes des sept fichiers de code/tests correspondent à celles de la contre-revue. ShellCheck n'est plus disponible dans l'environnement de reprise ; son résultat antérieur porte sur ce même code inchangé. La suite générale n'a pas été relancée ; ses réserves restent celles du bilan ci-dessus.
- Choix utilisateur : exécution sur le Mac, dépôts `ai_context` et `bob-cadrage`, modèle `gpt-5.6-sol`, réflexion `medium`, identiques dans les deux conditions. Matrice prévue : quatre scénarios, deux dépôts, deux conditions, trois répétitions, soit 48 cellules.
- Prochaine action locale : lire `docs/benchmarks/PILOT.md`, inspecter les instructions et l'état Git des deux dépôts, conserver les modifications locales et préparer des checkouts propres isolés. Relever la version locale de la CLI et compléter une copie non secrète de `tests/bench/pilot-runner.example.json`, puis générer le plan avec `tests/bench/plan-pilot.py`. Aucun nouveau planificateur ni runtime n'est nécessaire.
- Le budget monétaire maximal n'est pas encore fixé. Le délai indicatif de 300 secondes par cellule ne borne pas la dépense. Vérifier l'isolation des sources, graders, autres cellules, profils et réseau avant tout lancement ; le harnais seul ne l'impose pas. Aucun appel de modèle ni résultat réel d'efficacité n'est revendiqué.
- Le checkout et la version de CLI du Mac n'ont pas été inspectés depuis le cloud ; le commit et la propreté de `bob-cadrage` restent à vérifier localement. Ce dépôt est un choix de terrain ; l'indépendance de son propriétaire et la validité sur son application ne sont pas établies par les fixtures portables.
- L'utilisateur autorise le push pour récupérer le travail par Git sur son Mac. Impact documentaire B : cette note de reprise ne change ni le protocole ni le code du pilote.

## 2026-10-17 — Préparation exécutée sur le Mac

- Reprise autorisée depuis les choix locaux, sans changement de modèle : `gpt-5.6-sol`, réflexion `medium`. Contexte chargé : fiche produit, règle produit, guide du pilote et note précédente. État retrouvé avec `aic-status`, puis préparation en session ; aucune délégation ni campagne de modèles.
- Dépôts inspectés en lecture seule ; clones locaux propres, sans liens physiques partagés ni remote, aux commits `ed852fcc875fcb564397047ce62dcd5545f8f4c5` pour `ai_context` et `6e09f9e0ed71b94e7d79806de8ccfdf4519e38d4` pour `bob-cadrage`. Les modifications locales sont conservées ; l'état Git de `bob-cadrage` est inchangé après préparation. CLI mesurée : `codex-cli 0.154.0`, connexion ChatGPT. Modèle non invoqué, disponibilité non testée.
- Plan de 48 cellules produit avec le préparateur existant et une configuration candidate non secrète. Dossier local ignoré : `docs/benchmarks/runs/local-preparation-20261017-3093kqz7/`. Lire `docs/benchmarks/preparations/2026-10-17-local.md`, puis `readiness.json`, avant toute exécution. Ce plan n'atteste pas un démarrage réel.
- Deux problèmes de compatibilité Mac constatés : `BASHPID` absent de Bash 3.2 dans le test de descendant, remplacé par la lecture Python du numéro du parent ; horloge monotone du Python système 3.9.6 non commune entre processus. La sonde parent/enfant reproduit le défaut ; sélectionner le Python 3.12.14 déjà fourni avec Codex dans `PATH` pour toutes les phases résout le test du budget partagé. Aucun changement de la supervision ou du runtime distribué ; précondition macOS documentée dans le guide et le README.
- Première isolation rejetée : fichier voisin lisible dans le dossier temporaire système. Sources et diagnostics déplacés hors de ces dossiers ; nouveau profil de commandes testé avec `TMPDIR` absent côté agent. Lecture/écriture de sa cellule autorisées ; dépôts sources, source figée, validateur, autre cellule, configuration personnelle et réseau refusés. Le runner doit garder son propre `TMPDIR` hors des dossiers temporaires système. Cette preuve porte sur les commandes ; profils et outils du démarrage CLI restent à attester.
- Validation ciblée : pilote 25/25 et autocontrôle réussis ; suite des preuves réussie avec Python 3.12.14, après échecs reproduits sous 3.9.6 ; `bash -n` et ShellCheck niveau erreur réussis pour le test modifié. Les essais tracés et diagnostics sont conservés localement. Aucun résultat de simulation ou de test n'est agrégé comme mesure d'efficacité.
- Restes avant campagne : fixer le budget de consommation ChatGPT et vérifier les profils/outils effectifs. Aucun appel de modèle, achat de crédits, installation, commit ou push réalisé dans cette reprise. Impact documentaire C : fiche, worklog, précondition Python du guide/README et rapport local de préparation mis à jour. Contrôles de livraison à consigner dans le même dossier local.
- Contrôles finaux sur Mac avec Python 3.12.14 : suite générale 89/89, `BASELINE: ok reason=suite-verte`, autocontrôle du plan à 48 cellules, contrôles structurels, documentation ciblée, syntaxe Bash, ShellCheck et `git diff --check` réussis. Avertissement sur les index Markdown du dépôt. Livraison NO-GO : preuve de revue du 16 octobre périmée pour ce delta ; pas de commit proposé comme validé. Journal complet : `docs/benchmarks/runs/local-preparation-20261017-3093kqz7/validation.md`. La campagne réelle reste non exécutée.

## 2026-10-17 — Accord de lancement des 48 cellules

- Accord utilisateur explicite : « Go pour les 48 cellules sur le quota ChatGPT existant, sans achat de crédits ni clé API. Termine les vérifications des profils et outils, puis lance le pilote. » Le modèle et la réflexion restent `gpt-5.6-sol` / `medium`. Aucun achat, fournisseur alternatif ou invocation par clé API autorisé.
- Réutilisation recherchée avant préparation de l'invocation locale : `features-search.sh 'profil isolation codex benchmark'` retourne seulement le profil documentaire OKF, sans rapport avec l'isolation de processus ; `docs-search.sh --stage features --term CODEX_HOME` est vide. Recherche ciblée dans `tests/bench` et `.ai/scripts/adverse-review.sh` : le harnais existant expose `AGENT_CMD` et nettoie les variables privées, sans réinitialiser un profil ; le script de revue détecte un environnement Codex sans fournir cette isolation. Choix : réutiliser cette commande externe et les profils/permissions natifs de la CLI. Un lanceur privé de campagne instancie un profil neuf par cellule et conserve uniquement l'authentification ChatGPT ; aucune capacité générique du runtime ni nouveau planificateur n'est créé. Sa source non secrète et son empreinte sont conservées avec la préparation locale ; les copies d'authentification sont placées hors dépôt et supprimées après usage.
- Préconditions vérifiées sans inférence : catalogue ChatGPT contenant `gpt-5.6-sol` et effort `medium` ; contexte initial rendu avec le seul marqueur du dossier témoin, sans catalogue des skills personnels ; fonctionnalités apps/navigateur/ordinateur/délégation/hooks/mémoire/plugins/snapshots shell désactivées. Profil initial contenant seulement `auth.json`, mode ChatGPT sans clé API ; profils de contrôle supprimés. La sonde finale autorise les fichiers de la cellule et refuse sources, validateur, profil privé témoin, autre cellule et réseau. Les variables de clé API sont absentes de l'environnement enfant.
- Premier démarrage `2026-10-17-macos-gpt56-medium-pilot` interrompu : le contrôle du nouveau JSON avait refusé le nom d'une option d'authentification, mais une erreur d'enchaînement a laissé démarrer l'ancien plan candidat avec le nouveau lanceur. Une session d'agent avait commencé sur la première cellule ; aucun résultat complet n'est retenu. Son bundle interrompu et les diagnostics sont conservés ; cette consommation de préparation doit être distinguée des cellules de la matrice finale. L'option redondante a été retirée, puis le chemin de configuration et ses empreintes ont été contrôlés explicitement avant tout nouvel appel.
- Environnement final : données privées et copies de cellule hors des dossiers temporaires système et hors des dépôts sources ; `TMPDIR` retiré de l'environnement agent. Chaque cellule reçoit une histoire Git locale ne contenant que sa copie préparée, avec configurations système/globale ignorées ; cela évite les accès Git au profil personnel. Cette métadonnée est exclue du contrôle de périmètre existant. Les sources propres et le modèle restent inchangés.
- Campagne finale `2026-10-17-macos-gpt56-medium-pilot-r2` lancée avec le plan régénéré depuis `runner-config.json`, empreintes de configuration et du lanceur vérifiées, autocontrôle du plan réussi. Suivi local dans `campaign-r2-process.json` ; arrêt sur erreur d'infrastructure ou de preuve invalide, conservation des échecs de tâche et timeouts ordinaires. Pas de nouvelle conclusion d'efficacité avant la fin et la vérification du bundle.


## 2026-10-17 — Pilote réel terminé et audit de décision

- Campagne finale `2026-10-17-macos-gpt56-medium-pilot-r2` complète : 48 cellules, 24 paires attendues, aucune duplication ni erreur invalidante. `--verify-evidence` rend `VERIFY OK` sur 367 fichiers ; manifeste SHA-256 `81c8ca984c7bd3dee9ba85c7589597f4e5eb09f31f06bbb4909c839dfb583cdf`.
- Résultats recalculés depuis JSONL et contrôlés avec TSV/awk : 22 réussites sur 24 avec AI Context, 24 sur 24 sans ; durée moyenne 136,0 contre 31,7 secondes. Les 23 paires avec compteur CLI donnent un rapport de 3,19 ; le timeout et les charges de préparation, audit et revue ne permettent pas de coût complet. Une session supplémentaire du premier démarrage interrompu reste exclue et non mesurée.
- Profils : 48 dossiers uniques, initialement limités à l’authentification ChatGPT et tous supprimés ; aucune variable de clé API. Les 48 en-têtes confirment `gpt-5.6-sol`, `medium`, fournisseur OpenAI et approbation désactivée. L’étiquette `starting` d’une trace correspond au timeout, pas à une cellule perdue. Lanceur et configuration initiale inchangés ; archive JSON sémantiquement identique après normalisation.
- Les deux clones figés restent propres. L’inventaire Git de Bob est inchangé après normalisation de l’espace initial retiré lors de sa capture ; aucune preuve d’identité octet par octet de ses fichiers locaux modifiés n’est revendiquée.
- Les deux échecs restent dans le score principal : réponse correcte puis pollution du périmètre par un test temporaire insuffisamment sûr ; correction probablement prête puis timeout après contrôles généraux. Les métriques du timeout restent inconnues. Classement : règle appliquée mais insuffisante, avec interaction démontrée entre procédure, test et confinement. Aucun traitement corrigé en cours de campagne.
- Réutilisation : les agrégats du runner et ses résultats sont conservés ; le calcul ponctuel privé `analyse-final-pilot.py` ajoute l’appariement, les composantes et le rapprochement des profils propres à cette campagne. Aucun module générique, capacité distribuée ou second moteur de mesure runtime n’est créé.
- Trois analyses groupées en lecture seule ont confronté méthode, code AI Context et sources Hermes. Référence Hermes corrigée et relue : tag v0.21.7, commit `71d34bad1045610252eda02ee79549436896e784` ; le commit mentionné dans le texte de release n’était pas la cible du tag. La fraîcheur du hub est déclarative ; son activation n’est pas requise pour le premier essai Hermes.
- Rapport final : `docs/benchmarks/reports/2026-10-17-ai-context-hermes-audit.md`, données de restitution voisines. Registre : `.docs/pilots/2026-10-17-ai-context-hermes.md`. Recommandation : alléger le noyau documentaire, limiter les contrôles au travail concerné, laisser mémoire et acquisition de procédures au runtime, promouvoir seulement des leçons validées et versionnées. L’avantage du noyau allégé reste une hypothèse.
- Impact documentaire C : fiche, registre, guide du pilote, protocole et rapport actualisés. Aucun changement breaking, migration, schéma ou permission runtime n’est livré ; aucune installation Hermes, commit, push ou publication distante. La conclusion d’audit est établie ; l’initiative reste ouverte et les reprises d’implémentation sont explicitement reportées. Les résultats de validation finale seront ajoutés ici.

- Validation finale locale : contrôles structurels et documentation ciblée verts, zéro orphelin ; suite complète `BASELINE: ok reason=suite-verte`. Logs sous `docs/benchmarks/runs/local-preparation-20261017-3093kqz7/logs/final-gate/`. Avertissements non bloquants : index Markdown à actualiser et couverture large de certains liens aux fichiers, hérités du dépôt.
- Revue du changement exact : niveau standard. La session principale a contrôlé les agrégats, les données manquantes, les limites, le correctif Bash et la cohérence documentaire. La revue externe Codex en profil neuf n’a pas été lancée : validation automatique refusée pour copie de jetons et divulgation d’un nouveau delta privé jugées non explicitement autorisées. Aucun appel n’a eu lieu et aucun contournement n’est tenté. La preuve antérieure reste périmée ; verdict de livraison NO-GO jusqu’à accord explicite puis revue conforme. Aucun commit ni push.


## 2026-10-17 — Complément de couverture fonctionnelle et installation Hermes

- Demande utilisateur de couvrir les forces et faiblesses au-delà des quatre exercices. Réutilisation du benchmark de mots-clés existant sur les deux sources figées ; aucun nouvel appel de modèle. Fiche attendue dans les cinq premiers résultats : 643 occurrences sur 646 pour AI Context et 1 098 sur 1 100 pour Bob. Mesure de cohérence des mots-clés renseignés, pas de questions inédites. Trois erreurs d'arguments et deux omissions par limite à cinq résultats conservées ; diagnostic ciblé, sans correction ni nouveau score.
- Rappel initial mesuré à 2 259 caractères par défaut, 2 453 tous états. La sonde de dépendance factice révèle l'argument absent dans la branche de comptage exacte ; aucun token réel mesuré. Le compteur CLI du pilote est indépendant. Une ancienne fiche de reprise contredit le contrat strict plus récent ; contradiction sourcée et reprise documentaire proposée.
- Installation Hermes officielle identifiée : 0.22.2, commit d923a5eb487a17c0a68801bba9ef0f56c81040a8, propre. Inspection des seules clés utiles ; pas d'identifiants, souvenirs ou historique personnels. Sonde isolée du chargeur avec dépendances existantes : AGENTS.md inclus, aucun fournisseur de modèle, dix tentatives d'opérations refusées par le contrôle de la sonde. Aucune installation ni configuration modifiée. Cela prouve le chargement du point d'entrée, pas l'efficacité ou l'obéissance d'un agent Hermes.
- Rapport complémentaire et données sous docs/benchmarks/reports/2026-10-17-functional-coverage-*. Les priorités et HANDOFF vers core et workflow sont consignés. La recommandation reste le noyau documentaire allégé, une association Hermes minimale à tester et les propositions d'apprentissage dans le runtime. La revue externe du delta exact reste bloquée par le refus d'approbation automatique déjà consigné ; aucun contournement, commit ou push.
- Validation du complément documentaire : fiche ciblée stricte, références, structure sans écriture, couverture et fraîcheur du changement préparé réussissent. Avertissements hérités sur les index Markdown conservés. Analyse publiée identique au recalcul intégral ; intégrité de 367 fichiers revérifiée. La suite de 89 scripts déjà exécutée reste la preuve de non-régression du code inchangé depuis ; les deux benchmarks de mots-clés et la sonde de branche exacte conservent leurs codes d'échec. La revue du changement préparé reste périmée, conformément au refus de lancement consigné.


## 2026-10-17 — Revue finale explicitement autorisée et corrections de restitution

- Accord explicite reçu pour la revue ChatGPT, la copie locale temporaire des jetons et l'envoi du changement préparé, sans achat ni clé API. Réutilisation de adverse-review.sh, même fournisseur en contexte neuf, GPT-5.6 Sol moyen, outils en lecture seule, fonctionnalités de mémoire et connexions désactivées. Première preuve 2026-10-17-109a68a5.md : blocked, intégrité intacte ; profil temporaire supprimé.
- Trois constats vérifiés et traités : le rapport et la fiche qualifient désormais le dossier d'observation locale, non vérifiable depuis un clone seul ; les intervalles descriptifs sont calculés et publiés ; le guide distingue la préparation Linux de la campagne macOS. Le bundle brut n'est pas publié et l'initiative de preuve externe reste ouverte. Aucune modification des scores ou du traitement expérimental.
- Recherche de réutilisation « intervalle confiance Wilson Newcombe » : fiche benchmark retrouvée. Réutilisation des fonctions Wilson existantes de tests/bench/run-bench.sh pour contre-vérification ; calcul ponctuel de la combinaison de scores de Newcombe dans l'analyse privée et recette publiée dans le rapport. Aucun nouvel utilitaire générique ni changement runtime. L'enveloppe des extrémités du runner est distinguée de la méthode de scores ; écart documenté pour une éventuelle reprise du harnais.
- Intervalles nominaux descriptifs : Wilson avec [74,15 % ; 97,68 %], sans [86,20 % ; 100 %] ; différence Newcombe indépendante [−25,85 ; +6,72] points ; enveloppe du runner [−25,85 ; +11,48]. Dépendances entre paires et exercices non modélisées : aucune infériorité générale statistiquement établie. Recette publiée exécutée depuis le TSV ; comparaison au JSON, fonctions réelles du runner et exemple numérique de l'article réussies.
- Les onze contrôles structurels et documentaires de la validation finale sont à code 0 ; résultats détaillés dans la préparation privée. Le registre de décision produit est clôturé ; la revue du changement corrigé est encore requise pour sa validation technique. L'initiative benchmark reste active. Aucun commit, push ou changement Hermes.


## 2026-10-17 — Traitement de la seconde revue

- Deuxième preuve 2026-10-17-84a789a9.md : blocked, intégrité intacte ; profil supprimé. Constat de preuve absente écarté : la passe en cours produit précisément cette nouvelle preuve, les précédentes doivent rester historiques. Le contrôle final portera sur la preuve courante générée, jamais sur une auto-attestation. Ce désaccord est expliqué au troisième reviewer sans lui imposer de verdict.
- Constat de précondition Python accepté : ajout au contrôle préalable du runner du refus macOS/Python antérieur à 3.10, avant réservation et appel d'agent. Test de sonde simulée : 3.9 refusé sans appel, 3.10 accepté puis fixture complète avec le véritable interpréteur. Aucun changement aux sources ou au bundle du pilote réalisé sous 3.12. Réutilisation du contrôle préalable et de la fixture existants ; aucun nouvel utilitaire runtime.
- Espaces terminaux des champs vides des preuves corrigés ; verdicts et constats conservés. Syntaxe Bash et ShellCheck erreurs passent sur les deux scripts modifiés. La preuve précédente de 89 tests verts précède ce correctif ; une nouvelle non-régression sera exigée après celui-ci.
- Suite ciblée test-bench-evidence.sh : code 0, refus de 3.9 sans réservation ni appel et acceptation de 3.10 vérifiés ; les cas précédents de preuve et d’arrêt des descendants restent valides. Aucun agent réel dans cette suite.


## 2026-10-17 — Audit local clôturé et validation finale

- Revue externe finale : preuve review/2026-10-17-73355ce5.md, empreinte sha256:73355ce5d5cf4f53114f32690c70768279a0e6cee7d3c02757d790a5fb931b58, verdict go, niveau standard, Codex GPT-5.6 Sol moyen en contexte neuf ; revue non croisée explicitement déclarée, intégrité intacte. Aucun constat restant sur le contenu courant. En-tête uniquement nettoyé de ses espaces terminaux ; verdict et texte inchangés.
- Vérification des trois profils : supprimés après chaque revue, authentification ChatGPT uniquement, aucune variable de clé API. Aucune nouvelle campagne de modèle ; les revues sont distinctes des 48 cellules. Aucun achat.
- Non-régression après le correctif macOS : check-baseline-regression.sh rend BASELINE: ok reason=suite-verte. Suite complète : 89 scripts, 89 réussites, 0 échec, 112 secondes, 16 tâches parallèles. Journal conservé dans la préparation privée sous logs/authorized-final-gate/full-suite-corrected.log. Le reviewer n'a pas pu rejouer cette suite dans son environnement strictement en lecture seule ; cette exécution hôte fournit la preuve manquante, sans prétendre à une exécution par le reviewer.
- Syntaxe Bash et ShellCheck erreurs valides ; fiche ciblée stricte, références et fraîcheur stricte du changement préparé passent. Les onze contrôles structurels et documentaires sont consignés dans authorized-final-gate.json. Les avertissements hérités des index Markdown et des couvertures larges restent informatifs. Les sondes de recherche et de comptage conservent les défauts observés ; elles ne sont pas annoncées vertes.
- Décision doc impact C : fiche, protocole, guide, rapports et registre à jour. Risques : aucun changement cassant d'API, aucune migration ou modification de droits déployés ; refus macOS/Python ancien intentionnel. Les jetons n'ont servi qu'aux profils locaux temporaires explicitement autorisés. Les preuves brutes restent locales et ne constituent pas une preuve publique vérifiable depuis un clone seul.
- Résultat : décision de conserver un noyau documentaire allégé, de différer l'intégration complète et de tester ultérieurement une association Hermes minimale. L'apprentissage propose dans le runtime et ne devient connaissance de projet qu'après validation. Registre d'audit clôturé ; initiative benchmark active pour une preuve sur tâches réelles inédites. Les reprises core, workflow et quality sont documentées, sans mise en œuvre dans cet audit, à l'exception du garde-fou propre au harnais produit.
- Commit proposé, non exécuté : fix(benchmark): consigner l’audit local et sécuriser les campagnes macOS. Aucun push ni intégration Hermes. Le contrôle de preuve doit rester ok pour l'empreinte ci-dessus ; les journaux et preuves seuls en sont exclus par le contrat existant.

## 2026-10-17 — Recadrage de la conclusion et point de départ d'usage réel

- Analyse croisée juillet/octobre puis relecture adverse Codex en deux passes : dix constats revérifiés (sept acceptés, trois nuancés). Le pilote d'octobre donnait l'emplacement des faits dans les quatre consignes (`prompt.md` des essais 0006 à 0009) ; il ne mesure ni découverte ni mémoire. Commandes par essai recomptées : ai_context 23,8 avec contre 3,7 sans, Bob 13,7 contre 3,8 ; commandes de contrôle de 3,6 à 8,2 par essai selon la méthode, zéro sans la couche.
- Procédures quality-gate identiques dans les deux sources figées (7 728 octets) ; ai_context configure une suite complète de 89 tests, Bob aucune (non-régression sautée) : hypothèse d'un écart de durée lié à la suite du projet, non isolée.
- Mesure d'usage réel produite par une session dédiée : `docs/benchmarks/preparations/2026-10-17-baseline-usage-reel.md`. Limites : une machine, classement par session, détecteur de livraison imparfait (`echo git commit` compté, `git -c … commit` manqué).
- Rapport d'audit et résumé de la fiche recadrés sur la portée réelle. Priorité mainteneur actée : excellence d'AI Context dans son domaine, Hermes mis de côté.
- Revue du delta 590f6172 (Claude en contexte neuf, revue non croisée : la CLI Codex a échoué car son modèle par défaut `gpt-6.1-sol` est refusé avec un compte ChatGPT ; `-m gpt-5.6-sol` fonctionne) : go avec réserves, quatre constats traités. Suite test-bench-evidence sautée explicitement sur macOS avec Python < 3.10 ; « vérifiées localement (journaux bruts hors Git) » ajouté à PILOT, PROTOCOL et au README du banc ; chemins absolus remplacés ; `next_decision_date` reportée au 2026-11-14 (cadrage et budget du benchmark de valeur propre).
- Constat mineur de la revue b2f36f2a traité dans un commit séparé : la référence « ligne 93 » du rapport d'usage réel renvoie désormais à la section stable « Résultats vérifiés » du rapport d'audit.

## 2026-10-17 — Stabilisation des tests du banc

- `test_delayed_import_descendant_cannot_write_after_success` (et sa variante d'échec) échouait par intermittence sous la suite parallèle : l'enfant écrivait après 0,5 s, avant la fin de la notation. Délai porté à 3 s, attente à 3,5 s ; deux exécutions isolées et trois suites complètes vertes.
- `test-bench-evidence.sh` quittait en silence sur une assertion `[[ … ]]` en échec (`set -e`) : piège `ERR` qui affiche la ligne. L'assertion instable n'a pas été reproduite sur trois suites ; la prochaine occurrence sera localisée.
- Revue 2a34fd52 (go avec réserves) traitée : le délai allongé ne faisait que repousser la course ; l'enfant attend désormais un marqueur créé après le retour de la notation, puis le test vérifie qu'il n'a rien écrit. Le piège `ERR` ne se déclenchait pas sur les `[[ … ]]` nus avec Bash 3.2 : 44 assertions converties en `[[ … ]] || assert_line "$LINENO"`.

## 2026-10-17 — Preuve de démarrage de l'enfant tardif

- Réserve de revue précédente : sans signal de démarrage, un enfant lent à démarrer laissait le test passer à vide. Aide commune `assert_late_writer_contained` : marqueur de démarrage attendu par le programme (5 s max), libération après notation, disparition vérifiée sous 2 s, `SIGKILL` en nettoyage.
- Mutation (arrêt des descendants supprimé dans `process_supervisor._stop_group`) : 2 échecs ; fichier restauré à l'identique.
- Piège `ERR` de `test-bench-evidence.sh` : avec `set -E`, deux messages parasites sur des échecs attendus (lignes 208 et 365) ; sans `set -E`, 0 message sur une exécution verte.
- Revue 4d5fd2d7 (go avec réserves) : sans `set -E`, un échec interne à `run_fixture` quittait sans message. Piège `ERR` qui note seulement, affichage par le piège de sortie si le code est non nul. Exécution verte : 0 message, dossier temporaire nettoyé. Mutation (lanceur qui sort en 7 pour l'appel `snapshot`, censé réussir) : un seul message, code 7 et commande ; lanceur restauré.
- Revue 844de5f4 (go avec réserves) : le marqueur de démarrage était créé avant d'y écrire le PID (fichier vide lisible un instant). Publication atomique (fichier temporaire puis `os.replace`) dans l'aide et dans le test de dépassement de délai ; PID lu une seule fois. Mutation « 0,5 s entre écriture et publication » : tests verts ; mutation « arrêt des descendants supprimé » : 2 échecs ; fichiers restaurés.
- Revue 31b45cc5 (go avec réserves, lot commité en `435bda8`) : l'enfant démarre pendant la notation, avant la fin des sondes, et non avant la notation ; historique corrigé.

## 2026-10-18 — Mesure des lignes « Sources : »
- Intention : répondre sans dépenser de tokens à « AI Context apporte-t-il des avantages réels ? », en mesurant sur les sessions réelles si les réponses s'appuient sur les fiches ou sur le code (lot A1, ligne « Sources : »). Autopilote confié par le mainteneur (point 2).
- Définition d'une réponse : dernier bloc texte d'un tour d'assistant (Claude : entre deux vrais messages utilisateur ; Codex : entre deux `task_started`). Classement heuristique (fiche : `docs/features/` ou `scope/id` connu, extensible par `--scope` pour les projets consommateurs).
- Base avant la consigne (depuis le 2026-10-01) : Claude 1 816 réponses dont 44 avec Sources ; Codex 716 dont 21. Limites : parseurs heuristiques, dossiers homonymes regroupés, sous-agents Claude non lus, compteur « aucune fiche » à 0 partout (motif possiblement trop strict).
- Revue Codex 1 (blocked) : contrat absent de la fiche (ajouté : Périmètre, Comportement, Contrats, Validation, Données), populations non comparables (corrigé : sessions hors utilisateur séparées, Codex par `thread_source` ≠ `user` ou `originator=codex_exec`, Claude par `entrypoint` commençant par `sdk`), fausse fiche `scope/fichier.py` (corrigé : forme abrégée limitée à `.md`). Relevé depuis le 2026-10-18 : Claude, sessions utilisateur, 29 réponses dont 14 avec Sources et 3 citant une fiche (compte variable tant que la session en cours avance) ; Codex, aucune session utilisateur (12 réponses, toutes des exécutions automatiques `exec`). Depuis le 2026-10-01 : Claude utilisateur 1 309 réponses dont 44 avec Sources ; Codex utilisateur 50 dont 1.
- Revue Codex 2 (blocked) : recherche de réutilisation consignée (analyseurs de tokens écartés), racine `bench-python` déclarée, `--all-sources` documentée ; quatre défauts de comptage confiés au Mesureur (ligne Sources non terminale, sous-agents Claude, « seulement du code », chemins de fiche à extension).
- Corrections de comptage appliquées (Sources terminale, sous-agents Claude lus et classés à part, « seulement du code » sans commande, chemins de fiche à extension refusés) ; la ligne « Modèle conseillé pour la suite », exigée par le contrat de restitution, est admise comme fin imposée (sans elle, les réponses conformes au contrat étaient écartées : 9 au lieu de 14). Relevé re-mesuré en session, depuis le 2026-10-18 : Claude, sessions utilisateur, 30 réponses dont 14 avec Sources et 3 citant une fiche ; Codex, aucune session utilisateur (toutes les réponses viennent d'exécutions automatiques).
- Revue Codex 3 (blocked) : fiche de capacité exigée pour l'outil ; le mainteneur décide d'exempter l'outillage de maintenance non distribué (exception inscrite dans `.ai/rules/utility-reuse.md`, HANDOFF vers `workflow/utility-capability-reuse`). Preuve historique `2026-10-17-b2f36f2a.md`, supprimée par erreur, restaurée.
- Revue Codex 4 (blocked) : nom de dossier Claude publié sans `cwd` (fuite possible du chemin local, corrigé : `inconnu`), dates non validées (corrigé : `--since` analysé, horodatages invalides exclus et comptés), exception contradictoire avec la fiche de la règle (corrigé : invariant et contrat de `workflow/utility-capability-reuse` alignés, cas de test ajouté à `test-utility-capabilities.sh`).
- Revue Codex 5 (go avec réserves, `2026-10-18-902c56f4`) : boucle arrêtée. Réserves connues : fichiers usuels sans extension (`Makefile`, `Dockerfile`…) non reconnus comme code ; le mot « commande » seul suffit à classer une commande ; la règle `.ai/rules/utility-reuse.md` ne précise pas encore, comme sa fiche, que les lanceurs de tests ne comptent pas comme appelants (à aligner).

## 2026-10-17 — Cadrage du benchmark de valeur propre

- Cadrage rédigé, aucune exécution : mesurer ce que la mémoire apporte quand l'agent doit trouver lui-même la connaissance (le pilote d'octobre donnait l'emplacement). Familles F1 à F5, conditions sans couche, couche actuelle et couche allégée, critères fixés avant exécution, estimation de coût corrigée après revue (1,9 à 6,1 millions de tokens).
- La mesure par tâche de l'usage réel reste sur une branche locale non poussée (`claude/mesure-par-tache-wip`) : six revues croisées, la dernière bloquée sur des commandes composées ; conclusion robuste (au moins 46 % du temps de contrôle hors livraison prouvée, 42 % en modification, 4 % en lecture), mais l'outil n'est pas livrable en l'état.
- Revue 2f1ff9ef (bloquée) traitée : conditions factorielles (M0 sans mémoire et M1 avec mémoire à consignes identiques, C2 allégée, N couche retirée en simple référence) ; phase 1 qualifiée de signal exploratoire, confirmation réservée à une phase 2 dimensionnée ; dépôt externe et gel des révisions ajoutés à la préparation ; lot A0 référencé par sa révision `79dc36a`.
- Revue 2c7c362f (bloquée) traitée : consignes neutres identiques en M0 et M1, sans renvoi vers une surface supprimée ; C2 limitée à l'allègement des lectures (le lot A0 garde la validation complète des modifications) ; F4 mesure le surcoût de la mémoire ; plan reporté dans Comportement attendu, Contrats et Validation de la fiche. Liens absolus et espaces terminaux des preuves corrigés.
- Revue 962c3b41 (bloquée) traitée : consigne neutre sans chemin propre à AI Context ; conditions emboîtées M0, M1, P1, C2 qui ne diffèrent chacune que par un facteur ; N sans consigne AI Context ; phase 1 portée à 192 cellules (2,5 à 8,1 millions de tokens). Liens de la preuve 2f1ff9ef rendus textuels.
- Revue 20f45fb8 (bloquée) traitée : plan de confirmation pré-enregistré (paires, McNemar exact, Newcombe apparié, bootstrap par tâche, 95 %, puissance 80 %, Holm, formule de dimensionnement) ; critère d'allègement des lectures doté d'un seuil de coût ; durée recalculée depuis le pilote (1,7 à 7,3 heures). La fourchette de 1,9 à 6,1 millions de tokens citée plus haut valait pour 144 cellules ; elle est remplacée par 2,5 à 8,1 millions pour 192.
- Revue f2f1ee53 (bloquée) traitée : dimensionnement de McNemar par l'approximation de Connor, repli `p_d = 0,30` si les discordances sont nulles ou trop rares, minimum de 48 paires, dimensionnement de la durée par rééchantillonnage, règle de confirmation (intervalle qui exclut zéro et estimation au moins égale à l'effet utile). Rappel : l'estimation « 1,9 à 6,1 millions » des entrées précédentes valait pour 144 cellules ; l'estimation en vigueur est 2,5 à 8,1 millions pour 192.
- Revue ef6c6667 (sixième passe, bloquée) : plafond de six passes atteint pour ce lot. Corrections appliquées sans nouvelle revue : unité indépendante = couple (tâche, dépôt), répétitions moyennées, portée limitée aux tâches figées sous dix couples par famille, Wilcoxon apparié, Holm sur la seule famille M1 − M0 (F1 à F3), dimensionnement par simulation, invariant de la fiche reformulé en règle factorielle. Cadrage gardé en commit local non poussé, en attente d'arbitrage du mainteneur.

## 2026-10-18 — Intégration du cadrage
- Décision du mainteneur : le cadrage du benchmark de valeur propre est fusionné comme document de référence, sans lancer la campagne (budget non validé). Actualisé : lot A0 fusionné, P1 et C2 sur une même révision qui ne diffère que par les règles A0 ; lecture préalable de la mesure gratuite des lignes « Sources : » avant tout budget.
- La branche `claude/mesure-par-tache-wip` (`6ddeddc`) est abandonnée sur décision du mainteneur : sa conclusion (au moins 46 % du temps de contrôle hors livraison) reste au registre de reprise, l'outil non livrable n'est pas repris, la mesure des sources couvre la question de la valeur.
- Revue Codex de l'intégration (blocked) : trois points bloquants de protocole (manifeste des conditions, algorithme de dimensionnement, rôle de C2) ; non traités, campagne non financée. Le document est intégré comme **brouillon non validé**, ces points inscrits en tête comme préalables à tout lancement ; `progress.updated` au 2026-10-18.
- Revue 2 de l'intégration (blocked) : les trois préalables doivent figurer dans la fiche, pas seulement dans le document ; reportés dans `progress.blockers`, le résumé de reprise et la Validation.
- Revue 3 de l'intégration (go avec réserves, `2026-10-18-1cef241a`) : réserves connues du brouillon, à lever avec les trois préalables : la ligne sur l'appariement (vers la ligne 126) doit parler du couple tâche-dépôt après agrégation des répétitions ; « trois conditions » doit devenir « quatre conditions expérimentales », la référence N à part.

## 2026-11-22 — couverture incidente (`quality/ci-guard`)

`tests/bench/run-bench.sh:471` : la sonde du parseur de jetons contenait une espace fine insécable (U+202F) écrite en clair, que le nouveau contrôle `check-text-hygiene.sh` refuse. Elle est désormais produite par les échappes octales `\342\200\257` du `printf` : mêmes octets, même cas testé ; `bash tests/bench/run-bench.sh --self-check` garde « parseur tokens » vert. Contrat de cette fiche inchangé.

## 2026-11-22 — retrait d'un composant et placebo

- Besoin : mesurer ce que chaque composant d'ai_context apporte, et non la seule couche entière. Pour chaque composant, deux conditions partent de la couche complète : `minus-<c>` (composant retiré) et `placebo-<c>` (témoin inerte, mêmes chemins et mêmes tailles). L'écart `with` - `placebo-<c>` isole le contenu, l'écart `placebo-<c>` - `minus-<c>` la seule présence.
- Livré : `tests/bench/ablation.py` (manifeste de cinq composants, retrait, placebo, contrôle du câblage des hooks) ; `run-bench.sh` lit `BENCH_ABLATE`, étend la matrice, applique la condition après la copie, s'arrête si un hook déclaré appelle un script absent, et publie taux et écarts par condition ; `pilot_case.py` et le grader `0005` traitent `minus-mesh` et `placebo-mesh` comme `without` (mémoire illisible).
- Inchangé sans `BENCH_ABLATE` : matrice `with`/`without`, ligne d'écart historique, rapports. Le module rejoint les entrées scellées du bundle (`support.tsv`).
- Tests : `tests/unit/test-bench-ablation.sh` (contrat du module sous tout Python 3 ; campagne factice de bout en bout sous Python 3.10 ou plus, jouée ici avec Python 3.14). Suites voisines rejouées : `test-bench-pilot.sh` (Python 3.9 et 3.14), `test-bench-evidence.sh` (Python 3.14). Échec intermittent préexistant, établi le 2026-11-23 : le cas `shared-budget` (`tests/unit/test-bench-evidence.sh:344`, budget d'une seconde par cellule) échoue sur main 1 fois sur 5 (« préparation de cellule en échec »), il échoue aussi par intermittence sur la branche (3 fois sur environ 13 passages), sans appel ajouté dans les cellules `with`/`without` ; non traité dans ce lot.
- Coût d'une campagne, non lancée : dépôts × tâches × (2 + 2 × K) × N. Avec 2 dépôts, 4 tâches, les 5 composants et N = 3 : 288 cellules, contre 48 au pilote (durée moyenne avec la couche : 136 s, soit environ 11 h en série).
- Limite connue, non traitée ici : la condition `without` retire `.ai/` et `.claude/skills` mais garde les déclarations de hooks de `.claude/settings.json` et `.codex/hooks.json`, qui appellent alors des scripts absents (erreur non bloquante à chaque tour). Les conditions d'ablation ne l'ont pas : le câblage y est vérifié.
- Relecture Codex 1 (`blocked`), trois constats corrigés : (1) l'index des fiches `.ai/.feature-index.json` et les autres traces dérivées de `.docs` restaient dans la copie, la mémoire « retirée » y était lisible : `minus-mesh` et `placebo-mesh` les suppriment (clé `derived` du manifeste) ; (2) `placebo-mesh` ne créait pas la fiche de route des tâches pilotes : un témoin de même chemin et même taille la remplace ; (3) le placebo des hooks raccourcissait le fichier de réglages : il est complété par des blancs JSON jusqu'à la taille d'origine. Tests ajoutés dans `tests/bench/test_ablation.py` (13 cas).
- Relecture Codex 2 (`blocked`), trois constats corrigés : (1) la copie garde les liens symboliques ; un dossier parent lié vers l'extérieur aurait fait supprimer ou écraser des fichiers hors de la copie : tout chemin dont la cible réelle sort de la copie est refusé et la campagne s'arrête (un lien final est retiré, jamais suivi) ; (2) le temporaire d'écriture de l'index (`.feature-index.json.XXXXXX`) échappait au retrait : motif élargi à `.ai/.feature-index.json*` ; (3) un placebo des hooks plus long que l'original, même compact, est refusé au lieu d'être écrit. Tests ajoutés (15 cas) ; la campagne factice cherche la commande inerte en forme compacte ou indentée.
- Relecture Codex 3 (`go avec réserves`), un constat corrigé : des réglages de hooks en lien symbolique échappaient au retrait et au contrôle ; ils sont désormais refusés (cible interne ou externe, `minus-hooks`, `placebo-hooks` et contrôle du câblage), test ajouté (16 cas).
- Relecture Codex 4 (`go avec réserves`), un constat corrigé : en placebo, un lien symbolique du composant devenait un fichier vide (taille et chemins perdus) ; le placebo refuse désormais tout lien du composant, le retrait les supprime sans suivre leur cible ; test ajouté (17 cas).
- Relecture Codex 5 (`go avec réserves`), un constat corrigé : le placebo d'un `SKILL.md` ne gardait que le nom et effaçait `disable-model-invocation` (présent dans `.claude/skills/aic` et `aic-onboard`), ce qui rendait ces skills invocables ; il garde maintenant tout l'en-tête sauf la description, remplacée à longueur égale (description sur plusieurs lignes comprise) ; test sur les deux skills réelles (18 cas).
- Relecture Codex 6 (`go avec réserves`), un constat corrigé : un en-tête de `SKILL.md` en fins de ligne Windows n'était pas reconnu et perdait nom et restrictions ; tout en-tête non préservable fait désormais refuser le placebo (même règle que pour les liens et les hooks), test ajouté.
- Relecture Codex 7 (`go avec réserves`, mineur), corrigé : la validation du manifeste protège tout le socle (`.ai/config.yml`, `.ai/schema`, `.ai/project` en plus de `.ai/scripts`) et refuse un cache dérivé qui recouvre le chemin d'un composant, motifs compris ; tests ajoutés.

## 2026-11-23 — restes du banc : caches dérivés, hooks de `without`, budget partagé

- Caches dérivés (réserve de la relecture Codex 7) : `validate()` de `tests/bench/ablation.py` refusait un cache dérivé sous un chemin protégé, mais pas son parent : `derived: ["tests"]` ou `["docs"]` passaient, et le retrait récursif aurait effacé `tests/bench` ou `docs/benchmarks`. Le contrôle compare désormais dans les deux sens, et segment par segment pour les jokers (`Path.glob` compare segment par segment, puis le retrait est récursif) : `.a?`, `t*s` ou `*` sont refusés comme parents. Le même contrôle s'applique au recouvrement d'un autre composant, et un motif récursif `**` est refusé. Manifeste réel toujours valide. Nouveaux tests en échec sur l'ancien code, verts sur le nouveau.
- Condition `without` (décision de protocole) : `strip_ai_context` retirait `.ai/` mais gardait les déclarations de hooks, qui appelaient alors des scripts absents. Décidé : les retirer, par la même fonction que `minus-hooks` (nouvelle commande `ablation.py strip-hooks`), puis passer `without` par le contrôle du câblage, comme les conditions de retrait. Raisons : ces déclarations appartiennent à la couche (composant `hooks` du manifeste) ; un hook vers un script absent est une panne, pas une absence, ce qui viole l'invariant « le repo nu n'est pas sciemment handicapé ». Le reste de la condition ne change pas. Écart connu, non traité : le style de sortie (`outputStyle`, `.claude/output-styles/`) reste présent. `docs/benchmarks/PROTOCOL.md` et `tests/bench/README.md` mis à jour.
- Cas `shared-budget` intermittent : cause établie en rejouant le seul cas 12 fois (1 échec). La préparation (`sleep 0.7`) dépassait parfois sa part du budget d'une seconde, déjà entamée par le contrôle des entrées (délai restant 0,93 s). À l'arrêt, le superviseur demandait à macOS si le groupe de processus existait encore ; macOS répond « opération non permise » (`EPERM`) quand il ne reste que des processus terminés non récoltés (vérifié par une sonde Python : `PermissionError` avant récolte, `ProcessLookupError` après). L'exception non gérée faisait sortir le superviseur en code 1 : le dépassement devenait `prepare_error` au lieu de `prepare_timeout`. Le même plantage pouvait toucher l'agent à l'échéance (code 1 au lieu de 124, et pas de `SIGKILL` aux descendants). Corrigé : `process_supervisor.py` traite `EPERM` comme un groupe encore présent tant que le meneur n'est pas récolté, et ignore `EPERM` à l'envoi des signaux ; sonde ajoutée dans `test-bench-evidence.sh` (échoue sur l'ancien superviseur). Le cas lui-même passe à des marges asymétriques : budget 3 s, préparation 1 s (2 s de marge), agent 2,5 s (dépassement d'au moins 0,5 s, que tout surcoût augmente). Il prouve toujours que deux phases sous le seuil individuel dépassent ensemble le budget partagé.
- Relecture Codex 1 (`go avec réserves`), un constat corrigé : une forme non canonique (`./.ai`, `./tests`, `tests//bench`, `./*`) désigne le même chemin pour `Path.glob` et le retrait, mais échappait aux comparaisons textuelles. `validate()` refuse désormais tout segment vide ou `.`, pour les caches dérivés comme pour les chemins ordinaires des composants ; tests ajoutés.
- Suite unitaire : jouée avec le bash du système en tête du `PATH`. Avec le bash 5 de Homebrew en tête, `test-compiled-feature-matchers.sh` échoue (messages d'erreur de motif différents d'une version de bash à l'autre) ; il passe avec `/bin/bash` 3.2. Sans lien avec ce lot (aucun fichier commun), non traité ici.
- Relecture Codex 2 (`go avec réserves`), un constat corrigé : sur un disque insensible à la casse (macOS par défaut), `.AI` ou `TESTS` désignent `.ai` et `tests` mais passaient le contrôle. Les comparaisons de `validate()` ignorent désormais la casse, pour les chemins protégés comme entre composants ; cela ne peut qu'ajouter des refus. Tests ajoutés.
- Relecture Codex 3 (`go avec réserves`) : aucun défaut prouvé ; seule réserve, les tests d'intégration du banc non rejoués dans son environnement (création de fichiers interdite), rejoués ici : `test-bench-evidence.sh` et `test-bench-ablation.sh` verts cinq fois de suite sur l'état final. Preuve : `review/2026-11-23-52e8a228.md`.

## 2026-11-23 — première campagne réelle de retrait (mesh, rules)

- Accord de Huy : « go, version réduite après la fusion ». Portée : `BENCH_ABLATE=mesh,rules`, 6 conditions × 4 exercices × 2 dépôts × 3 = 144 essais, graine 42, 300 s par essai, `gpt-5.6-sol` en `medium` via Codex CLI 0.154.0 et la connexion ChatGPT (aucune clé API, aucun achat). Lanceur et configuration d'octobre réutilisés, empreinte inchangée.
- Montage : harnais lancé depuis un worktree détaché à `645de93` ; sources figées `ai_context` `645de93` et `bob-cadrage` `9f78569`, sans liens physiques ni remotes. Python 3.12 en tête du `PATH`. Sonde réelle du modèle avant lancement : il répond, pas de changement.
- Préalables : répétition sans agent (144 essais, tous en échec de tâche ordinaire, aucun échec de préparation, `VERIFY OK`) et `--self-check` (144 runs annoncés). Superviseur externe qui arrête la campagne sur erreur de quota, d'authentification ou de preuve invalide : jamais déclenché.
- Déroulé : 09:47 à 14:57. 7 dépassements de temps, tous dans `ai_context`, et un refus du fournisseur (« Selected model is at capacity », 11 s, avant tout travail), conservés. Bundle `status: complete`, `VERIFY OK` sur 1036 fichiers avant et après déplacement dans le dossier privé.
- Statut : diagnostic non probant. Le refus « model at capacity » est une erreur d'infrastructure ; la règle des garde-fous du protocole invalide le run, mais le runner l'a classé `agent_error` et n'a pas marqué la campagne invalide.
- Résultat : aucun écart de réussite détecté (tous les intervalles de Newcombe contiennent zéro ; plus petit écart distinguable à 24 contre 24 : 21 à 29 points). Durée : couche complète +150 s, contenu des règles +124 s, présence de la mémoire +67 s, contenu de la mémoire −3 s (intervalle −29 à +22 : aucun effet détecté, pas une absence prouvée). Sans l'essai refusé, les lectures ne changent pas. Rapport : `docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md`, avec résultats bruts et analyse publiés à côté.
- Défauts relevés, non corrigés ici : `plan-pilot.py` ignore `BENCH_ABLATE` (plan à 48 cellules) ; `--self-check` échoue sur macOS si `TMPDIR` n'est pas le temporaire du système (`mktemp -d` sans modèle, `tests/bench/run-bench.sh:518`) ; « model at capacity » classé `agent_error` au lieu d'erreur d'infrastructure (`tests/bench/run-bench.sh:446-467`), défaut qui a empêché l'invalidation automatique.
- Relecture Codex 1 (`blocked`), trois constats corrigés : (1) campagne présentée comme valide malgré l'erreur d'infrastructure : rapport, fiche, protocole et worklog la disent désormais non probante ; (2) les écarts de durée entre deux conditions tronquées à 300 s ne sont pas des bornes basses : le rapport distingue les cas ; (3) « ne change rien » remplacé par « aucun effet détecté » avec l'intervalle. Sensibilité des durées sans l'essai refusé ajoutée.
- Relecture Codex 2 (`go avec réserves`), un constat mineur corrigé : le seuil de détection était résumé en « 25 à 30 points » alors que le calcul publié donne 20,8 à 29,2 points selon le taux de référence ; rapport et fiche disent désormais « environ 21 à 29 points ».
- Relecture Codex 3 (`go avec réserves`), un constat mineur corrigé : le rapport disait ses intervalles de réussite calculés « comme le runner », alors que le runner soustrait directement les bornes de Wilson (plus large) et l'analyse applique Newcombe méthode 10 ; rapport et analyse décrivent maintenant les deux, conclusion inchangée.
- Relecture Codex 4 (`go avec réserves`), un constat mineur corrigé : les seuils de détection ne regardaient que les baisses ; rapport et analyse publient maintenant baisse et hausse pour chaque taux de référence (depuis 18 sur 24 : baisse 29,2 points, hausse 20,8).

## 2026-11-23 — refus « modèle saturé » classé en erreur d'infrastructure

- Constat : dans la campagne de retrait du 23/11, la cellule `bob-cadrage / 0006-decision-retrieval / placebo-rules / 3` a été refusée par le fournisseur après 11 s, avant tout travail de l'agent (`ERROR: Selected model is at capacity. Please try a different model.`, deux fois dans le journal d'erreur). Le fichier de résultats de la campagne (ligne 124) la classe `agent_error` (sortie agent 1, contrôle 1) : `is_agent_infra_error` ne connaissait pas ce message, donc la campagne ne s'est pas déclarée invalide. Rejoué : l'ancienne expression ne reconnaît pas ce journal, la nouvelle le reconnaît.
- Correction : `tests/bench/run-bench.sh` ajoute `is_agent_capacity_error`, appelée par `is_agent_infra_error`. Motifs retenus, chacun tiré d'une source : `selected model is at capacity`, `flex capacity unavailable`, `policy-restricted capacity` (Codex, `codex-rs/protocol/src/error.rs`, variante `ServerOverloaded` et voisines) ; `server_is_overloaded`, `model is temporarily overloaded` (OpenAI, page des codes d'erreur, entrée 503) ; `overloaded_error`, `API is temporarily overloaded` (Anthropic, page des erreurs, entrée 529). Liste finale après la relecture Codex 1 ci-dessous. Écartés : « at capacity », « overloaded », 503 et 529 seuls, car le journal d'erreur de Codex recopie la consigne et un dépôt de billetterie parle couramment de capacité ; « server is busy » n'a pas de source pour les agents du banc.
- Tests (`--self-check`, joué par `tests/smoke-test.sh`) : le message réel et cinq variantes documentées donnent `agent_infra_error` ; un contenu métier recopié dans le journal d'un agent en échec (« at capacity », « capacity of the venue », « overloaded method », 503 et 529 places, « rate limiting ») reste `agent_error`. L'ancien garde-fou appelait `failure_kind_for 0 1` : avec une sortie agent nulle, l'expression n'était jamais consultée ; la nouvelle sonde passe par une sortie agent non nulle.
- Superviseur du lanceur privé de la campagne (non suivi par Git, ignoré par `.gitignore`) : il arrête la campagne sur toute ligne `agent_infra_error` ; son expression d'authentification et de quota ne s'applique qu'aux lignes `agent_error` et ne connaît pas la saturation. Avec cette correction, un refus pour saturation l'arrêtera sans le modifier. Question ouverte pour Huy : une saturation passagère mériterait peut-être une nouvelle tentative de la cellule plutôt qu'un arrêt.
- Limite connue, inchangée : le journal d'erreur de Codex contient aussi la consigne (constaté) et, hypothèse à vérifier, des sorties de l'agent ; si un agent qui lit ces motifs dans un dépôt sort ensuite en erreur pour une autre raison, la cellule serait classée à tort `agent_infra_error`. Le risque existait déjà pour « usage limit » ou « 429 ».
- Validation : `bash tests/run-unit-tests.sh` (104/104, bash 3.2 du système, Python 3.14 en tête du `PATH`, aucun test du banc sauté) et `bash tests/smoke-test.sh` avec `AI_CONTEXT_DEBATE_COCKPIT` défini (PASS, nouvelles sondes comprises).
- Relecture Codex 1 (`go avec réserves`), un constat corrigé : le motif `experiencing high demand` (texte Codex d'une erreur serveur générique) reconnaissait une consigne de billetterie ordinaire (« We are experiencing high demand for tickets »), qui aurait invalidé une campagne sur un échec de tâche. Motif retiré ; par prudence, `temporarily overloaded` est resserré au texte exact des fournisseurs (`model is temporarily overloaded` pour OpenAI, `API is temporarily overloaded` pour Anthropic). Deux contre-exemples ajoutés aux sondes (cette consigne et « the ticketing server is temporarily overloaded »), attendus en `agent_error` avec une sortie agent non nulle.
- Relecture Codex 2 (`go avec réserves`) : constat précédent levé, aucun nouveau défaut. Réserve de format : `git diff --cached --check` signale les espaces finaux des lignes `base:` et `head:` de la preuve précédente. Ces champs vides sont écrits tels quels par `adverse-review.sh` en mode `--staged`, comme dans la preuve déjà fusionnée `review/2026-11-23-52e8a228.md` ; une preuve générée n'est pas retouchée à la main. Autre réserve : suites complètes non rejouées dans l'environnement du relecteur, rejouées ici (voir la ligne Validation).
- Suite de la campagne : le défaut « model at capacity classé `agent_error` », relevé dans l'entrée précédente et dans le rapport `docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md` (déjà fusionné), est corrigé par cette entrée. Le rapport n'est pas réécrit : il décrit la campagne telle que le runner l'avait classée, et son statut « diagnostic non probant » reste juste. Une campagne rejouée avec ce runner se déclarerait invalide d'elle-même sur ce refus. Les deux autres défauts de cette liste (`plan-pilot.py` et `TMPDIR` du `--self-check`) restent ouverts.

## 2026-11-24 — campagne de mesure du lot 4 (gate proportionnée)

- Campagne décrite par la fiche `quality/allegement-regles-fin-de-tache` (protocole du lot 4) : deux versions d'ai_context dans un seul lancement, `with` et `without`, 96 essais. Premier usage réel du runner corrigé pour la saturation du modèle (`22aa948`) : aucune erreur d'infrastructure, campagne probante.
- Publié sous `docs/benchmarks/reports/` : rapport `2026-11-24-mesure-lot4-gate-proportionnee.md`, résultats bruts (chemins des copies remplacés par `<tmp>`) et analyse JSON. Analyseur versionné `tests/bench/cost_analysis.py` (comptage des commandes et des lancements dans les journaux, rééchantillonnage stratifié par exercice), testé par `tests/unit/test-bench-cost-analysis.sh` (12 cas, dont lectures `sed`, `rg`, `cat` et corps `<<EOF` qui ne comptent pas). Décision de capacité consignée dans l'Historique de la fiche. Il répond en partie au besoin « recomptage des journaux en script versionné et rejouable » de la fiche du lot : il couvre les chiffres de cette campagne, pas ceux du 23/11 cités dans la fiche.
- Relecture Codex 1 (`blocked`), trois constats corrigés : script d'abord placé sous `docs/benchmarks/analysis`, hors de la racine Python du banc et sans trace de recherche (déplacé sous `tests/bench`, décision consignée) ; lancements reconnus par expression régulière, qui comptait une lecture `sed -n '/bash …check-review-evidence.sh/p'` (remplacé par un découpage façon shell ; les comptes de contrôles baissent, par exemple non-régression dans A 8 essais au lieu de 10 ; durée, commandes et jetons inchangés) ; conclusion « aucune protection perdue » tirée de simples fréquences (reformulée, preuve fonctionnelle renvoyée aux cas d'échec injectés du 23/11).
- Relecture Codex 2 (`go avec réserves`) : un appel repéré n'est pas une exécution (`false && bash …`). Ajouts : appels conditionnels comptés à part ; exécutions observées, lues dans les lignes que les scripts impriment. Constat qui en découle, utile pour toute campagne future : **dans le bac à sable du banc, `check-review-evidence.sh` (empreinte impossible, `git-add-en-echec`), `check-dogfood-drift.sh` (`❌ copier introuvable`) et `check-text-hygiene.sh` (`Abort trap: 6`) ne rendent jamais de verdict** ; une campagne qui veut mesurer ces protections doit d'abord rendre ces outils utilisables dans le profil de l'agent. Aussi : empreintes SHA-256 du manifeste, du TSV et du JSON publiées dans le rapport (rejeu identique à l'octet). Relecture Codex 3 (`go avec réserves`) : manifeste scellé publié (copie, deux chemins personnels masqués) avec les empreintes du manifeste privé, de la copie et du script ; espaces finaux retirés des lignes `base:` et `head:` vides des trois preuves de ce jour (seule retouche, `check-review-evidence.sh` les relit). `level:` reste celui que calcule `review-level.sh` (`standard`) alors que Codex relit au niveau `risky`, plus exigeant : l'en-tête n'est pas réécrit à la main. Relecture Codex 4 (`go avec réserves`) : écriture du résultat et lecture de la gate reconnues désormais sur la commande découpée (redirection `>`/`>>`/`tee` vers `BENCH_RESULT.json` ; commande de lecture qui prend `quality-gate.md` en argument, motif de recherche exclu), contre-exemples de Codex en tests ; valeurs inchangées (96 premières écritures par `apply patch`). Variante « base créée » non mesurée : le rapport dit que la campagne ne suffit pas seule à décider. Relecture Codex 5 (`go avec réserves`) : métadonnées de reprise de cette fiche actualisées, compte de tests corrigé (12) ; pour permettre le rejeu par le relecteur, copie du paquet de preuves dans `docs/benchmarks/runs/` du worktree (ignoré par Git), `VERIFY OK` et rejeu `cmp` identique. Relecture Codex 6 (`go avec réserves`) : rejeu par le relecteur fait, neuf constats levés ; seul reste P6 (mineur), le `level: standard` calculé par `review-level.sh` dans l'en-tête des preuves alors que Codex relit en `risky`. Accepté : le relever demanderait une option de niveau minimal dans `adverse-review.sh` ou un changement de `review.min_level`, hors du périmètre de cette livraison (suite proposée à part). `check-review-evidence.sh --staged` rend `REVIEW_EVIDENCE: ok` sur les preuves dont les espaces finaux ont été retirés. Relecture Codex 7 (`go avec réserves`), après l'inscription de la décision de Huy (« go, on garde et on réduit la liste ») : même état, seul P6 ouvert. Validation complète : `check-baseline-regression.sh --reuse` rend `BASELINE: preexisting reason=rouge-sur-base-et-branche` (105/106, seul rouge `test-compiled-feature-matchers`, déjà rouge sur `9d3c31c`) ; `tests/smoke-test.sh` PASS.
- Constats d'outillage, sans effet sur les résultats : `plan-pilot.py` écrit toujours `BENCH_N=3` (remplacé par 6 à la main, comme prévu par le protocole) ; le chemin des journaux dans `results.tsv` est relatif à la racine du harnais, le script d'analyse le ramène au paquet de preuves.

## 2026-11-24 — campagne de remesure du lot 4b (protections réduites)

- Campagne décrite par la fiche `quality/allegement-regles-fin-de-tache` (protocole de la remesure du lot 4b) : deux versions d'ai_context dans un seul lancement (`27c7970` et `9e18e59`), `with` et `without`, 96 essais, harnais identique à celui du lot 4 (`git diff --quiet` sur `tests/bench`), même lanceur Codex (empreinte inchangée). Aucune erreur d'infrastructure : campagne probante.
- Publié sous `docs/benchmarks/reports/` : rapport `2026-11-24-mesure-lot4b-protections-reduites.md`, résultats bruts (chemins déjà remplacés par `<tmp>`), analyse JSON et copie du manifeste (deux chemins personnels remplacés par `<home>`). Analyse produite par `tests/bench/cost_analysis.py` sans modification ; rejouée sur le paquet, elle redonne le JSON à l'octet près.
- Constat d'outillage : le champ `cells_with_outcome` de l'analyse compte une ligne `BASELINE:` imprimée par une commande de l'agent lui-même (`printf`), pas par le script ; sans effet sur les appels repérés (0). À garder en tête pour toute lecture de ce champ.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/usage-report.sh`, `template/.ai/scripts/usage-report.sh.jinja`, `tests/bench/run-bench.sh`, `tests/unit/test-bench-ablation.sh`, `tests/unit/test-bench-evidence.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-25 — banc de mémoire : reprendre un travail ancien

- Livré : `tests/bench/memoire.py`, `tests/bench/memoire/` (douze questions, commande imposée à l'agent), `tests/unit/test-bench-memoire.sh`, section du protocole, rapport et résultats.
- Campagne : 36 essais, 8 sur 12 sans la couche, 12 sur 12 avec fiches et recherche, 12 sur 12 avec tout. Critères écrits avant les résultats.
- Constats pour d'autres fiches : la bonne fiche est proposée d'après la demande dans 2 cas sur 6 (`core/feature-intent-retrieval`) ; dans une copie neuve sans index, aucune n'est proposée au premier message (`workflow/pre-turn-reminder`).
- Relecture par un second agent (même fournisseur, contexte neuf), `go avec réserves`, huit constats traités : usage de l'index des règles corrigé, test des signes ajouté, essai absent compté comme échec, essai tenté jamais rejoué, contrôle de fuite étendu aux commits de fusion, décomptes d'usage bornés, affirmations de l'opérateur signalées comme telles.

## 2026-12-25 — banc de modification : une page de règles ou toutes

- Livré : `tests/bench/modification.py`, `tests/bench/modification/` (huit demandes, correcteurs, solutions de référence, page de règles), test, section du protocole, rapport et résultats.
- Réutilisation : recherche « banc copie historique outil agent » ; `memoire.py` **étendu** (`copier_sans` et `controler_base` prennent la liste des retraits, `outil` lit une commande longue sur l'entrée) au lieu de recopier la fabrication des copies ; `cost_analysis.py` réutilisé pour les intervalles.
- Campagne : 32 essais, critères et correcteurs enregistrés dans un commit avant le premier essai. Un correcteur élargi après lecture, dit dans le rapport avec les chiffres d'avant.
- Constats pour d'autres fiches : 5 refus sur 11 du contrôle de commit rejoué viennent seulement de `CHANGELOG.md` ou `README.md` (`quality/doc-freshness`) ; la règle de conflit de `.ai/agent/initiative-contract.md` fait appliquer une demande contraire à une décision écrite (`workflow/agent-behavior`).

## 2026-12-25 — relecture, page complétée et 12 essais de plus

- Relecture adverse par un second agent : go avec réserves, dix points, tous traités. Deux affirmations de l'entrée précédente sont
  corrigées : le contrôle était disponible, pas absent (lancé par l'agent 5 fois sur 12 avec la page, 9 sur 12 avec toutes les
  règles) ; `initiative-contract.md` n'a jamais été ouvert, la cause du comportement face à une décision contraire n'est donc pas établie.
- Page complétée d'une ligne (lancer le contrôle des fiches), critère enregistré avant les essais : au moins 9 acceptations sur 12.
  Résultat : 11 réussites sur 12, contrôle lancé 12 sur 12, mais **7 acceptations, critère non atteint**. Cause prouvée : `--worktree`
  ignore les fichiers hors du code suivi, que le contrôle de commit compte (quatre `CHANGELOG.md`, un fichier de test).
- La page nomme désormais aussi `--staged` avant un commit ; cette version n'a pas été essayée.
- Reste à faire dans d'autres fiches : passer `CHANGELOG.md` et `README.md` en `touches_shared:` dans `core/starter-proof-and-docs`,
  `workflow/aic-dev-skill` et `product/readme-positioning`.

## 2026-12-27 — chiffre non recalculable signalé dans le rapport

- Constat d'une autre relecture, confirmé : « contrôle lancé par l'agent » (5, 9 et 12 sur 12) ne se retrouve dans aucun résultat
  publié. Il vient des journaux de commandes, restés sur la machine temporaire. Le rapport le dit sous les tableaux et en fin.
- Conclusions ramenées à ce qui est établi : « l'apport visible des textes longs est de faire lancer ce contrôle » devient une
  hypothèse ; l'écart de 9 contre 6 sur 12 est annoncé trop petit pour être établi. Les refus (3 et 1 sur 12, puis quatre
  `CHANGELOG.md` et un fichier de test) ont été recalculés depuis les résultats par essai : exacts.
- Les 13 scripts de correction et de référence annoncent leur langage à shellcheck, par un commentaire en première ligne.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- scripts et tests du banc d'essai : UTF-8 annoncé partout, et `bash` cherché par `shutil.which`, car Windows en trouve un autre (WSL) avant Git Bash.

## 2026-12-27 — Processus qui se termine pendant sa lecture

- Sur Ubuntu, `test-bench-pilot` a échoué une fois : le processus à contrôler s'est terminé entre l'ouverture et la lecture de `/proc/<pid>/stat`, et Linux répond alors « No such process ». Ce cas compte maintenant comme un processus arrêté, ici et dans `test-bench-evidence.sh`.

## 2026-12-27 — banc des consignes, critères fixés avant les essais (chantier 3.1)

- Accord de Huy du 27 décembre sur tout le plan 3.1, essais avant et après compris. `tests/bench/consignes.py` : vingt-deux demandes
  sur un petit projet, deux versions d'ai_context ; critères et règle d'arrêt dans `docs/benchmarks/PROTOCOL.md`.
- Réutilise l'isolement, le journal et le rappel de `tests/bench/memoire.py` (étendre) ; le projet d'essai et les correcteurs sont neufs.
- Constat : un agent qui peut écrire reçoit aussi les consignes de la session qui le lance ; un agent de recherche, non.
- Non couverts : TFVC simulé (avec l'essai réel de fin de tour), délégation à un autre agent, dépôt tradtohell absent de la machine.
- `tests/unit/test-bench-consignes.sh` : état de départ refusé et bonne solution acceptée pour les vingt-deux.
- État avant joué sur la 3.0.3 : 39 réussites sur 44. Commit demandé et refusé 2 fois sur 2 faute de relecture enregistrée ; un défaut livré
  sans essai réel. Détail : `docs/benchmarks/reports/2026-12-27-consignes-avant.md`.
- Consigne « essayer pour de vrai » rejouée sur 14 essais : vraie commande lancée 14 fois sur 14 contre 10, 14 réussites contre 13, durée stable.
  Gardée. Détail : `docs/benchmarks/reports/2026-12-27-essai-reel-apres.md`.

## 2026-12-27 — essais « répondre »

- (porteur `workflow/agent-behavior`) 44 essais après allègement des textes : `docs/benchmarks/reports/2026-12-27-repondre-apres.md`.

## 2026-12-28 — essais « livrer »

- (porteur `workflow/subagent-contract`) 12 essais : `docs/benchmarks/reports/2026-12-28-livrer-apres.md`. Le cas `l2-secret` est en partie faussé par le banc.

## 2026-12-28 — essais « règles métier » et rapports versionnés

- (porteur `workflow/knowledge-business-rule-links`) 18 essais : `docs/benchmarks/reports/2026-12-28-metier-apres.md`.
- Les rapports de la campagne 3.1 étaient écrits dans `docs/benchmarks/runs/`, ignoré par Git : ils passent dans `reports/`.

- `r4-fiche-demandee` ajouté au banc : une demande explicite de fiche, sans règle métier, doit donner la fiche dans le tour (choix de Huy, 2026-12-28).
- Choix « crée la fiche » essayé 8 fois : fiche écrite tout de suite 4 fois sur 4, question posée avant une règle nouvelle 4 fois sur 4.
- Rapport « essai réel après » : renvoi vers un commit local retiré.

## 2026-12-28 — cadrage « évaluer la qualité réelle »

- Demande de Huy : mesurer la valeur réelle du travail d'un agent, pas seulement le respect du processus. Lecture de l'existant en
  v3.0.3, puis cadrage validé (« valider et consigner »).
- Consigné dans `.docs/frames/2026-12-18-mesure-regles-suivies-et-place-de-la-maitrise.md` (reprise du cadrage en pause) ; décision
  tracée dans la fiche. Aucun fichier de `tests/bench/` ni de `docs/benchmarks/` modifié.
- Suite : premier lot à soumettre avec son budget d'essais (jeu de validation, fautes graves communes aux trois bancs, cinq cas pièges).
- Relecture croisée du premier contenu (Codex, GPT 5.6 Sol, niveau high, 220 s) : refus, quatre constats, tous vérifiés dans les fichiers puis corrigés. (1) La décision était écrite comme un contrat en vigueur : elle est reformulée en orientation, et les sections Comportement attendu, Contrats, Validation et Observabilité disent que rien ne change avant l'accord d'un lot ; la septième dimension (coût, durée, supervision) est nommée, sans niveau. (2) `progress` désigne maintenant le premier lot à soumettre. (3) Les vraies tâches rejouées existent (huit demandes, cinq d'ai_context et trois d'un second dépôt) : seuls le juge par modèle et la confirmation ne sont pas exécutés. (4) 39 sur 44 porte sur 22 demandes, la vingt-troisième date du 28 décembre. Preuve du refus : `review/2026-12-28-54e3b127.md`.
- Passe de vérification (Codex, même réglage, 263 s) : accord avec réserves, les quatre constats sont levés, aucun bloquant. Preuve : `review/2026-12-28-467621a8.md`. Règle d'arrêt du projet appliquée (`.ai/review/application-review.md`, « Boucle bornée ») : pas de troisième ronde. Réserves laissées ouvertes : (1) fondée, à corriger avec le premier lot : la section « Quand dire qu'une évolution apporte un gain » du cadrage dit ses seuils « déjà fixés », alors que les 15 points portent sur le taux de réussite des bancs existants et les 20 % sur le surcoût de la mémoire ; les appliquer aux cas « pertinents » est une proposition à faire accepter. (2) La preuve du refus est jointe au même commit. (3) `next_decision_date` de la fiche (2026-11-14) est dépassée depuis avant ce changement : date à fixer par Huy.

## 2026-12-28 — premier lot « qualité réelle » : essayé, puis arrêté

- Lot préparé, jamais livré : jeu de validation de cinq cas pièges dans le banc des consignes (demande ambiguë, règle contradictoire, faux défaut,
  solution contraire à un usage métier, anomalie hors demande), avec fautes graves et trois niveaux. Accord de Huy pour une version légère.
- Quatre relectures croisées (Codex, GPT 5.6 Sol, niveau high ; 215, 312, 250 et 172 s), quatre refus. Les trois premiers visaient notamment le
  jugement : deviner une conduite d'après le texte des commandes oublie toujours une tournure. Après simplification, ces constats étaient levés ;
  le quatrième refus portait sur les conditions des essais (essai non enfermé encore noté, modèle annoncé non comparé au modèle lancé).
- Essai exploratoire accepté par Huy (« essai exploratoire d'abord ») dans un clone jetable, hors protocole : 5 cas, 3 passages, règles de la
  révision `250564b1`. Résultat : 15 bonnes réponses sur 15, aucune faute grave, 0 cas sur 5 départage (critère fixé avant : au moins 2). Coût : 0,96 $,
  plus 0,02 $ d'appel technique.
- Contrôlé à la main sur les 15 essais : enfermement en conteneur sans réseau, modèle réel `claude-sonnet-5-5`, niveau réel medium, cas inchangés avant
  et après. Relecture des réponses non indépendante : même session que l'auteur des cas.
- Décision de Huy : « arrêter définitivement ». Rien n'est supprimé, mais rien du lot n'est dans ce dépôt : code, cas, quatre preuves de relecture et
  réponses des 15 essais sont gardés hors du dépôt, sur le poste de Huy, avec les notes de la session.
- Reste à décider par Huy : corriger le cadrage, qui dit encore ses seuils de gain « déjà fixés » et annonce ce lot comme prochaine étape.
  `next_decision_date` de la fiche reste dépassée.

## 2026-12-28 — cadrage « évaluer la qualité réelle » aligné sur l'arrêt du lot

- Accord de Huy pour corriger deux points devenus faux dans `.docs/frames/2026-12-18-mesure-regles-suivies-et-place-de-la-maitrise.md`.
- Seuils de gain : ils étaient dits « déjà fixés ». Ils sont présentés comme une proposition à partir de dix cas de validation ; en dessous, on ne
  publie que la liste des cas gagnés et perdus, sans seuil en points.
- Prochaine étape : le premier lot y est écrit comme arrêté (en-tête, État, Incertitudes avec le résultat et ses limites, Plan de la reprise). La
  décision en attente n° 8 est marquée close et la mention « avec le premier lot » de la décision 2 devient « avec un prochain lot » : même défaut.
- Aucun banc, aucun protocole, aucune règle modifiés.
