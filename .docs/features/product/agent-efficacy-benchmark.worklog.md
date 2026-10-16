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
