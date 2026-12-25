# tests/bench — Benchmark d'efficacité agent (maintainer-only)

Harnais pour mesurer le **taux de succès de tâche** et le coût d'un agent avec
et sans `ai_context`, y compris les résultats négatifs. Protocole complet : [../../docs/benchmarks/PROTOCOL.md](../../docs/benchmarks/PROTOCOL.md).

> **v1 maintainer-only** : non rendu dans le template (comme les scripts de
> dogfooding). Les projets consommateurs ne reçoivent pas ce dossier.

## Pilote renforcé

Le [rapport du 17 octobre 2026](../../docs/benchmarks/reports/2026-10-17-ai-context-hermes-audit.md)
restitue les 48 cellules réelles terminées et vérifiées localement (journaux bruts hors Git) : aucun gain démontré sur
ces exercices, avec 22 réussites sur 24 avec AI Context et 24 sur 24 sans.

Sur macOS, le runner et ses phases exigent Python 3.10 ou supérieur pour
partager la même horloge entre processus ; voir les
[préconditions du pilote](../../docs/benchmarks/PILOT.md#préparer-le-plan-sans-appel-dagent).

Le [pilote de 48 cellules](../../docs/benchmarks/PILOT.md) prépare quatre scénarios
à information égale : décision ancienne reformulée, régression, connaissance
périmée et modification dans un périmètre défini. Ses fixtures servent à valider
le protocole, sans prétendre prouver une efficacité générale sur les applications
réelles. Aucun run d'agent n'est lancé par le préparateur :

```bash
python3 tests/bench/plan-pilot.py --help
bash tests/unit/test-bench-pilot.sh
bash tests/unit/test-bench-evidence.sh
```

`pilot-tasks/` est séparé de `tasks/` pour préserver la suite historique.
`prepare.sh`, optionnel par tâche, s'exécute dans la copie après retrait éventuel
d'ai_context ; il reçoit le répertoire privé des preuves, comme le grader.
L'agent ne reçoit pas ces variables privées. Les graders du pilote conservent
les empreintes de périmètre et leurs métriques dans ce répertoire.

## Banc de mémoire

`memoire.py` pose de vraies questions sur un travail ancien, sans dire où chercher, et compare trois copies : sans la
couche, avec les fiches et leur recherche seules, avec tout. Protocole : section « Mémoire de projet » de
[PROTOCOL.md](../../docs/benchmarks/PROTOCOL.md) ; première campagne :
[25 décembre 2026](../../docs/benchmarks/reports/2026-12-25-memoire-reprise.md).

```bash
python3 tests/bench/memoire.py --help
bash tests/unit/test-bench-memoire.sh
```

Pour ajouter une question, l'écrire dans `memoire/exercices.json` telle que l'utilisateur la poserait, puis lancer
`memoire.py valider`, qui refuse une demande contenant un chemin ou le nom de la fiche.

## Banc de modification

`modification.py` donne huit demandes de modification à un agent, une fois avec une page de règles
(`modification/noyau.md`), une fois avec toutes, et juge le résultat par un correcteur exécutable. Protocole : section
« Règles et procédures » de [PROTOCOL.md](../../docs/benchmarks/PROTOCOL.md) ; première campagne :
[25 décembre 2026](../../docs/benchmarks/reports/2026-12-25-regles-modification.md).

```bash
python3 tests/bench/modification.py --help
bash tests/unit/test-bench-modification.sh
```

Pour ajouter une demande : l'écrire dans `modification/exercices.json`, avec un correcteur et une solution de référence du même
nom, puis lancer `modification.py valider`, qui exige un échec avant la solution et un succès après.

## Structure

```
tests/bench/
├── run-bench.sh              # orchestrateur (seam AGENT_CMD ; --self-check)
└── tasks/<id>/
    ├── task.md               # prompt + critère humain-lisible
    ├── task.class            # classe de tâche pour agréger les coûts tokens
    └── check.sh              # grader OBJECTIF (exit 0/≠0), exécuté après l'agent
```

## Valider le plumbing (sans agent)

```bash
bash tests/bench/run-bench.sh --self-check
```

Vérifie que chaque tâche a `task.md` + `check.sh` exécutable, que les repos
(si `BENCH_REPOS`) existent, que les garde-fous de suppression et le tie-break
de matrice fonctionnent, que le calcul de Δ tokens par classe et les intervalles
de confiance de succès sont stables, et affiche la matrice de runs. N'invoque
aucun agent.

## Run réel (action mainteneur)

```bash
export AGENT_CMD='claude -p --output-format json'   # ou codex, ou runner maison
export BENCH_REPOS='/chemin/repo-a /chemin/repo-b'   # ≥2, dont ≥1 externe
export BENCH_N=5                                     # runs par cellule
export BENCH_AGENT_LABEL='libelle-non-secret'
export BENCH_MODEL='identifiant-exact-du-modele'
export BENCH_RUNTIME_VERSION='version-exacte-de-la-cli'
export BENCH_EXPERIMENT_KIND=system  # equal-information pour le pilote
export BENCH_RUNNER_CONFIG='/chemin/configuration-non-secrete.json'
# BENCH_REQUIRE_REPRODUCIBLE=1 exige modèle, version et cette configuration.
export BENCH_TIMEOUT_SECONDS=300                     # timeout par cellule agent
bash tests/bench/run-bench.sh
```

Coûteux + non-déterministe (vraies invocations d'agent). Rapports sous
`docs/benchmarks/reports/`, logs sous `docs/benchmarks/runs/<stamp>/`.
Les artefacts publiés référencent les repos par nom/slug et les logs par chemins
relatifs au repo ; les copies de travail temporaires sont notées `<tmp>/...`.
Si `BENCH_RUN_DIR` est personnalisé, il doit rester sous `docs/benchmarks/runs`
ou sous le répertoire temporaire, et son nom de dossier doit être égal à
`BENCH_STAMP`. Un stamp déjà utilisé est refusé : les preuves ne sont pas remplacées.
Quand le log agent contient un bloc `tokens used`, le runner renseigne aussi
`tokens_used` dans les TSV/JSONL et les rapports Markdown. Chaque tâche peut
déclarer une classe via `task.class` ; le runner écrit alors `task_class` dans
les TSV/JSONL et ajoute au rapport un tableau de Δ tokens/run par classe
(`with` - `without`) pour éviter qu'une moyenne globale masque des tâches de
nature différente. La synthèse succès expose aussi un IC Wilson 95% par condition
et un IC approximatif Newcombe pour le Δ `with` - `without`.
Le champ `failure_kind` distingue `task_fail`, `timeout`, `agent_error`,
`agent_infra_error` et `task_invalid` (check exit 3 : fixture ou vérité terrain invalide ; par exemple
une fuite hors mesh dans la tâche historique 0005 — la cellule ne prouve rien
et le run sort en non-zéro). Une erreur infra agent (quota, auth, saturation du modèle,
provider) invalide le
run comme preuve benchmark ; le runner publie les artefacts de diagnostic puis
sort en non-zéro. La classification `agent_infra_error` requiert une commande
agent sortie non-zéro : un contenu de repo qui mentionne du rate limiting ne doit
pas invalider un run agent réussi. La saturation du fournisseur n'est reconnue que sur
des messages cités par une source (Codex `Selected model is at capacity`, OpenAI
`server_is_overloaded` / `model is temporarily overloaded`, Anthropic `overloaded_error`
/ `API is temporarily overloaded`) : ni « capacity », ni « overloaded », ni « high
demand », ni les codes 503 ou 529 seuls, car le journal
d'erreur recopie la consigne et le contenu du dépôt.

`prepare_timeout`, `prepare_error`, `check_timeout` et `input_mismatch` invalident
également la campagne. Le budget `BENCH_TIMEOUT_SECONDS` est partagé entre
préparation, agent et notation, plus une grâce d'arrêt bornée d'une seconde par
phase. Un timeout agent omet le grader (`check_exit=125`). Les entrées archivées
sont comparées aux empreintes déclarées avant/après les phases et lors du
scellement complet ; la vérification les rapproche à nouveau, droits d'exécution
compris. Un bundle incohérent reste un diagnostic dont la vérification échoue.

Le runner :

- copie chaque repo dans un dossier temporaire en excluant `.git`, le harnais
  `tests/bench/` et les anciens rapports/logs `docs/benchmarks/{reports,runs}` ;
- applique la condition `without` en retirant `.ai/`, `.docs/`, les shims agents
  et les skills repo-locales (`.agents`, `.claude/skills`), puis les déclarations
  de hooks de `.claude/settings.json` et `.codex/hooks.json` (comme `minus-hooks`),
  et vérifie qu'aucun hook déclaré n'appelle un script absent ;
- avec `BENCH_ABLATE=<composants>` (ou `all`), ajoute pour chaque composant du
  manifeste de `ablation.py` les conditions `minus-<c>` (composant retiré) et
  `placebo-<c>` (témoin inerte de même taille), puis vérifie qu'aucun hook
  déclaré n'appelle un script absent ; voir `docs/benchmarks/PROTOCOL.md` ;
- envoie `task.md` sur `stdin` de `$AGENT_CMD` ;
- expose à l'agent uniquement `BENCH_TASK_ID` et `BENCH_WORKDIR` pour éviter de
  fuiter le chemin du repo source dans la condition `without` ;
- exécute ensuite `check.sh` dans la copie de travail ;
- expose au grader `BENCH_PROMPT_FILE`, `BENCH_TASK_DIR`, `BENCH_TASK_ID`,
  `BENCH_TASK_CLASS`, `BENCH_CONDITION`, `BENCH_RUN_INDEX`, `BENCH_REPO_NAME`,
  `BENCH_SOURCE_REPO`, `BENCH_WORKDIR` ;
- marque une cellule en échec si `$AGENT_CMD` épuise le temps restant de la cellule
  (`agent_exit=124`) ;
- marque une erreur quota/auth/saturation/provider sur commande agent échouée comme
  `agent_infra_error`, sans la compter comme un échec métier exploitable ;
- refuse les suppressions dangereuses avant de nettoyer les répertoires de run ;
- agrège Markdown + TSV + JSONL ; conserve aussi les preuves partielles en cas
  d'interruption et distingue leur statut d'une campagne complète ;
- conserve prompts, entrées du harnais et empreintes dans `BENCH_RUN_DIR` ;
  `bash tests/bench/run-bench.sh --verify-evidence <bundle>` vérifie les fichiers
  présents et leur intégrité, sans attester la validité scientifique du run.

Exemple Codex CLI, prompt lu depuis `stdin` et travail dans le `cwd` de la copie :

```bash
export AGENT_CMD='codex exec --skip-git-repo-check --ephemeral --sandbox workspace-write -'
export BENCH_AGENT_LABEL='codex exec / workspace-write'
```

`AGENT_CMD` n'est pas écrit dans les rapports pour éviter de consigner un secret
accidentel ; utiliser `BENCH_AGENT_LABEL` pour tracer le modèle/runner. Pour une
vérification non publiée, rediriger `BENCH_REPORT_DIR` et `BENCH_RUN_DIR` vers un
dossier temporaire.

## Ajouter une tâche

1. `tests/bench/tasks/<id>/task.md` — prompt + critère.
2. `tests/bench/tasks/<id>/task.class` — classe d'analyse courte (`trivial`,
   `contextual`, etc.) ; si absent ou vide, le runner utilise `<id>`.
3. `tests/bench/tasks/<id>/check.sh` (`chmod +x`) — grader objectif (assertions).
4. `bash tests/bench/run-bench.sh --self-check` pour valider.

Préférer un grader par **assertion**. LLM-judge seulement si aucune assertion
possible, avec critères écrits + échantillon vérifié à la main (cf. PROTOCOL).

## Suite actuelle

- `0001-example-file` (`trivial`) : tâche de fumée du format de tâche, non discriminante.
- `0002-feature-resume` : retrouve la feature active la plus fraîche depuis le
  feature mesh et écrit une reprise JSON objective (`contextual`).
- `0003-handoff-decision` (`handoff`) : vérifie la décision de handoff cross-scope
  pour le branchement du benchmark dans le smoke-test.
- `0004-next-handoff` (`handoff`) : retrouve la prochaine passation cross-scope
  encore ouverte dans le feature mesh, sans exposer la cible ni l'action dans le
  prompt. Probe publié comme non discriminant sur `ai_context` (`with` 2/3 vs
  `without` 2/3), utile pour diagnostiquer la difficulté de construction des
  tâches repo-spécifiques.
- `0005-resume-hors-traces` (`contextual`) : même reprise que `0002` (feature
  active la plus fraîche, `step` + `resume_hint` exacts), mais le grader vérifie
  d'abord en condition `without` que la vérité terrain n'apparaît nulle part
  hors mesh dans la copie de travail (exit 3 → `failure_kind=task_invalid`
  sinon). Réponse au constat 0002/0004 : un Δ nul par fuite d'information est
  détecté au lieu d'être compté.
