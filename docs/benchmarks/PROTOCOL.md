# Protocole — Benchmark d'efficacité agent (ai_context)

> Initiative `product/agent-efficacy-benchmark` (pilot `2026-06-30-ze-solution`, P1).
> **But** : mesurer, de façon reproductible, dans quelles conditions un agent
> travaille plus fiablement avec `ai_context` et à quel coût. **Maintainer-only.**

## Évaluation renforcée (16 octobre 2026)

Le [pilote de 48 cellules](PILOT.md) ajoute quatre cas portables et une préparation
à information équivalente. La [campagne du 17 octobre](reports/2026-10-17-ai-context-hermes-audit.md)
est complète et vérifiée localement (journaux bruts hors Git) : 22 réussites sur 24 avec AI Context, contre 24 sur 24
sans. Elle reste distincte des résultats historiques. Ses tests locaux simulés
ne sont pas des résultats comparatifs d'agents ; les 48 cellules réelles le sont,
dans les limites de ces exercices synthétiques et du profil d'exécution retenu.

Deux questions doivent rester séparées : récupération avec les mêmes faits dans
les deux conditions, et bénéfice système de la conservation d'informations dans
le temps. Les tâches historiques `0002`/`0005`, dont le témoin perd une partie
de la mémoire, ne suffisent pas à établir un avantage à information égale.

## Métrique

- **Primaire** : **taux de succès de tâche** — % de tâches d'une suite figée
  complétées correctement, jugé objectivement, `AVEC` vs `SANS` ai_context.
- **Leading indicator** : coût de contexte en tokens par tâche et par classe de
  tâche (disponible avant le grader complet ; valide tôt la direction, ne confère
  pas le titre).
- **Dispersion** : IC Wilson 95% par condition et IC approximatif Newcombe sur
  le Δ `with` - `without` — sans quoi le Δ n'est pas interprétable.

## Conditions comparées

Pour chaque repo de référence et chaque tâche :

| Condition | Repo de travail |
|---|---|
| `with` | copie du repo **avec** `ai_context` (`.ai/`, `AGENTS.md`, `CLAUDE.md`, `.docs/`) |
| `without` | même copie **dépouillée** de la couche ai_context |

Pour une comparaison contrôlée, conserver modèle exact, version de runtime, outils,
permissions, budgets et prompt. Déclarer `BENCH_EXPERIMENT_KIND=system` pour
le protocole historique ou `equal-information` pour les cas à faits égaux.
Cette déclaration ne vérifie pas à elle seule l'égalité des informations. Le repo nu n'est **pas** sciemment handicapé (invariant d'honnêteté).
Le harnais lui-même (`tests/bench/`) et les artefacts de runs précédents
(`docs/benchmarks/reports`, `docs/benchmarks/runs`) sont exclus de toutes les
copies de travail pour éviter que l'agent lise les tâches, graders ou résultats.
La condition `without` retire aussi les skills repo-locales (`.agents`,
`.claude/skills`), pas seulement les shims.
Chaque cellule partage `BENCH_TIMEOUT_SECONDS` entre préparation, agent et notation,
à partir du début de la préparation. La copie initiale précède ce délai ; les
contrôles d'entrées entre phases consomment le temps restant. La production des
rapports intervient ensuite, hors de ce budget. L'arrêt des groupes de processus ajoute
au plus une seconde de grâce par phase à l'échéance ; aucun descendant du groupe
ne doit continuer à écrire après cet arrêt. Un timeout agent est un échec de tâche
(`agent_exit=124`) ; le grader est alors omis (`check_exit=125`). Un timeout de
préparation (`prepare_timeout`) ou de notation (`check_timeout`) invalide la
campagne, car il ne mesure pas la performance de l'agent. Les journaux sont gardés.
Les résultats et logs sont écrits dans un répertoire temporaire pendant l'exécution,
puis conservés dans un bundle identifié. Les sorties partielles sont gardées en
cas d'interruption ou d'erreur ; leur statut interdit de les présenter comme
une campagne complète.
Le répertoire de logs publié doit rester sous
`docs/benchmarks/runs` ou sous le répertoire temporaire, et si son basename correspond
au `BENCH_STAMP`. Un stamp existant est refusé pour éviter d'écraser les preuves.

## Design expérimental

- **≥ 2 repos de référence**, dont **≥ 1 externe** (non taillé pour ai_context)
  → validité externe.
- **N runs** par (repo × tâche × condition) pour absorber la stochasticité du
  modèle. `N` calibré pour que le Δ dépasse le bruit (démarrer petit, élargir si
  signal).
- **Ordre randomisé** des conditions pour éviter tout biais d'ordre/cache, avec
  tie-break déterministe en cas d'égalité de clé pseudo-aléatoire.

## Grader (objectivité)

- Chaque tâche fournit un **`check.sh` exécutable** qui retourne `0` = succès,
  `≠0` = échec, **sans jugement subjectif** (assertions sur fichiers, sortie,
  build, tests).
- Si une tâche ne peut être jugée par assertion, un **LLM-judge cadré** est admis
  MAIS : critères explicites écrits + **échantillon vérifié à la main**. À éviter
  tant qu'une assertion objective est possible.

## Contrats d'artefacts

- **Suite de tâches** : `tests/bench/tasks/<id>/` = `task.md` (prompt + critère
  humain-lisible) + `task.class` (classe d'analyse tokens, fallback = `<id>`) +
  `check.sh` (grader objectif, exécuté dans le repo de travail après l'agent).
  La suite v1 contient une fumée de format (`0001`, classe `trivial`), une tâche
  de reprise feature mesh (`0002`, classe `contextual`) et deux tâches handoff
  (`0003`, décision explicite ; `0004`, prochain handoff sans cible exposée dans
  le prompt), plus une tâche de reprise à vérité terrain gardée (`0005`, classe
  `contextual`) : son grader invalide la cellule (`failure_kind=task_invalid`,
  check exit 3) si `step`/`resume_hint` exacts sont reconstructibles hors mesh
  dans la copie `without`.
- **Runner** : `tests/bench/run-bench.sh` — orchestre repos × tâches × conditions
  × N, invoque l'agent via le **seam `AGENT_CMD`**, applique le grader, agrège.
- **Rapport** : `docs/benchmarks/reports/<date>-<repo-slug>.md` — succès par condition,
  IC Wilson 95%, Δ avec IC approximatif Newcombe et conditions exactes
  (rejouable), puis coût tokens global et Δ tokens/run par classe de tâche
  (`with` - `without`). Le runner produit aussi un TSV et un JSONL globaux
  incluant `tokens_used` quand le log agent expose un bloc
  `tokens used`, `task_class` pour l'agrégation par classe, et `failure_kind` pour
  distinguer échec de tâche, timeout et erreur infra agent, plus les logs
  d'agent/check sous `docs/benchmarks/runs/<stamp>/`.
  Les artefacts publiés référencent les repos par nom/slug et les logs par chemin
  relatif au repo, afin d'éviter de versionner des chemins absolus locaux.
  Les logs sont des sorties brutes d'agent : les relire avant publication externe
  et ne jamais versionner un run qui contient un secret brut.
  Un run contenant `failure_kind=agent_infra_error` (quota, auth, provider, etc.)
  est invalide comme preuve benchmark, même si les artefacts restent utiles au diagnostic.
  Cette classification ne s'applique qu'à une commande agent sortie non-zéro ; un
  contenu de repo ou un warning dans un run agent réussi reste un échec de tâche
  si le check échoue.

## Seam d'invocation d'agent

Le runner n'embarque **aucun** agent : il appelle `AGENT_CMD` (variable d'env),
une commande non-interactive qui reçoit le prompt de la tâche et opère dans le
répertoire de travail courant. Concrètement, `task.md` est passé sur `stdin`.
Pour préserver l'honnêteté de la condition `without`, l'agent ne reçoit pas le
chemin du repo source ; il ne voit que `BENCH_TASK_ID` et `BENCH_WORKDIR`.
Le grader reçoit, lui, les métadonnées nécessaires (`BENCH_SOURCE_REPO`,
`BENCH_CONDITION`, `BENCH_RUN_INDEX`, etc.) après l'exécution agent. Exemple attendu :

```bash
export AGENT_CMD='claude -p --output-format json'   # ou codex, ou tout runner maison
export BENCH_AGENT_LABEL='claude-sonnet-...'        # libellé écrit dans les rapports
```

Raison : rester agnostique de l'agent/CLI/clés, et garder le harnais
reproductible et versionné sans secret.

## Garde-fous (anti-preuve-creuse)

- **Grader faible = preuve creuse** → critères objectifs + échantillon vérifié.
- **Sur-ajustement** → imposer ≥1 repo externe.
- **N trop petit** → résultat non significatif ; publier l'intervalle.
- **Erreur infra agent** → ne pas la compter comme échec de tâche si la commande
  agent échoue elle-même ; invalider le run et relancer après correction/quota.
- **Résultat négatif = résultat valide** → publié tel quel (kill_criterion de la
  fiche : aucun Δ significatif après itération ⇒ réévaluer l'initiative).

## Limites d'isolation et de mesure

Les copies et le retrait des variables `BENCH_*` ne constituent pas une isolation
OS. Un agent exécuté avec le même compte peut avoir accès à d'autres chemins,
profils ou mémoires et hérite de l'environnement hors variables du benchmark.
L'isolation effective, la politique réseau, la réinitialisation des mémoires et
le contrôle des secrets relèvent de l'environnement de campagne.

Un compteur absent reste `NA`/`null`, jamais zéro ; afficher sa complétude. Le
compteur `tokens used` est partiel s'il omet les appels auxiliaires, l'entrée,
la sortie ou les caches. Ne pas annoncer un coût monétaire complet sans tarifs
datés et compteurs complets. Les intervalles historiques sont descriptifs et ne
corrigent pas les dépendances entre tâches/dépôts.

## Reproductibilité

Pour les nouvelles campagnes, conserver aussi une configuration d'invocation non
secrète (`BENCH_RUNNER_CONFIG`) : options, effort, outils, permissions, réseau,
mémoire et limites. Le pilote impose sa présence par
`BENCH_REQUIRE_REPRODUCIBLE=1`. Les anciennes invocations sans ces données restent
signalées comme incomplètes. La correspondance à la commande effective est une
vérification mainteneur explicite ; ne jamais journaliser une clé pour l'obtenir.


Tout ce qui influe sur le résultat est versionné (tâches, prompts, graders,
liste de repos, `N`) ou loggé (modèle, date, seed d'ordre). Un tiers doit pouvoir
relancer et retrouver le même Δ (aux intervalles près).

## Statut d'implémentation

- ✅ Protocole (ce fichier), format de suite de tâches, runner **self-checkable**,
  1 tâche exemple, format de rapport.
- ✅ Boucle de run réelle : copies isolées, randomisation par seed, condition
  `with/without`, invocation de `$AGENT_CMD`, grader, rapports Markdown + TSV +
  JSONL, logs.
- ✅ Suite discriminante initiale : reprise feature mesh + décision handoff
  cross-scope, avec graders objectifs.
- ✅ Premier run agent réel publié : Codex `N=1` sur `ai_context` + `ai_debate`,
  sous-suite portable `0001`/`0002`, signal `with` 4/4 vs `without` 2/4,
  coût tokens extrait depuis les logs Codex quand disponible.
- ✅ Runner durci : `failure_kind` sépare échec tâche, timeout et erreur infra agent ;
  un run contaminé par quota/provider sort en non-zéro.
- ✅ Runner protégé : suppressions bornées, `BENCH_RUN_DIR` attaché au stamp, et
  randomisation avec tie-break déterministe.
- ✅ Rapport tokens enrichi : les tâches déclarent `task.class`, les TSV/JSONL
  exposent `task_class`, et le rapport Markdown calcule le Δ tokens/run par classe.
- ✅ Rapport succès enrichi : IC Wilson 95% par condition et IC approximatif
  Newcombe sur le Δ `with` - `without`.
- ✅ Run agent réel `N=3` publié : `with` 12/12 vs `without` 9/12 ; signal fort
  sur `ai_debate/0002` (`with` 3/3, `without` 0/3), mais `ai_context/0002`
  reste trop facile sans contexte (`without` 3/3).
- ✅ Probe `0004-next-handoff` exécuté sur `ai_context` : `with` 2/3 vs `without`
  2/3, donc non discriminant malgré un coût tokens plus bas avec contexte.
- ✅ Tâche `0005-resume-hors-traces` : vérité terrain gardée par une détection
  de fuite dans le grader ; dry-run déterministe sur le repo réel `ai_context` :
  `with` PASS, `without` échoue sans déclencher la garde (aucune fuite détectée).
- ✅ Run agent réel `N=3` ciblé `0005` publié : global `with` 6/6 vs `without`
  2/6, `task_invalid=0`, signal fort sur `ai_debate` et partiel sur `ai_context`.
- La lecture produit historique a conduit à « commit avec réserves » le
  2026-07-03 (voir fiche `product/agent-efficacy-benchmark`). Le pilote préparé
  le 2026-10-16 est distinct : aucune nouvelle mesure de modèle n'est publiée.
- Le pilote à faits égaux, ses critères et la conservation vérifiable des preuves
  sont décrits dans [PILOT.md](PILOT.md) ; les scénarios de compaction et
  d'apprentissage restent à concevoir et exécuter séparément.
- Le runner tourne en `--self-check` (valide le plumbing sans invoquer d'agent).
  Les **runs agents réels** restent une action mainteneur (clés + coût +
  non-déterminisme).
