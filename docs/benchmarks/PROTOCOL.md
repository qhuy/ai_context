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
Depuis le 23 novembre 2026, elle retire aussi les déclarations de hooks de
`.claude/settings.json` et `.codex/hooks.json` (clé `hooks` supprimée, autres
réglages gardés), exactement comme `minus-hooks` : sans `.ai/`, ces hooks
appelaient des scripts absents, et la copie nue mesurait une panne à chaque tour
au lieu d'une absence, contraire à l'invariant d'honnêteté. Le harnais vérifie
ensuite, comme pour les conditions de retrait, qu'aucun hook déclaré n'appelle un
script absent. Les campagnes publiées avant cette date gardaient ces
déclarations cassées ; leur effet sur les scores `without` n'est pas mesuré
(Hypothèse : faible, un hook en échec n'arrêtant pas l'agent). Écart connu, non
traité : le style de sortie (`outputStyle` de `.claude/settings.json` et
`.claude/output-styles/`) reste présent dans `without`.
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

## Retrait d'un composant et placebo (22 novembre 2026)

`with` contre `without` compare la couche entière à son absence. Pour savoir ce
que chaque morceau apporte, `BENCH_ABLATE` ajoute, pour chaque composant nommé,
deux conditions partant de la couche complète :

| Condition | Copie de travail |
|---|---|
| `minus-<c>` | couche complète **moins** le composant `c` |
| `placebo-<c>` | couche complète, `c` remplacé par un **témoin inerte** : mêmes chemins, même taille en octets |

Les composants et leurs chemins sont fixés dans le manifeste versionné de
`tests/bench/ablation.py`, scellé dans chaque bundle comme les autres entrées du
harnais :

| Composant | Contenu | Retrait | Placebo |
|---|---|---|---|
| `shims` | `AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md` | fichiers supprimés | texte de remplissage de même taille |
| `rules` | `.ai/index.md`, `.ai/rules`, `.ai/agent`, `.ai/workflows`, `.ai/quality`, `.ai/guardrails.md` | idem | idem |
| `mesh` | `.docs` (fiches, journaux, cadrages) | idem, et caches dérivés supprimés (index des fiches, historique, traces de session sous `.ai/.`) | idem, mêmes caches supprimés ; la fiche de route créée par les tâches pilotes devient un témoin de même taille |
| `skills` | `.claude/skills`, `.agents/skills` | idem | idem ; chaque `SKILL.md` garde tout son en-tête (nom, restrictions d'invocation, outils) sauf la description, pour garder la même visibilité |
| `hooks` | déclarations de `.claude/settings.json` et `.codex/hooks.json` | clé `hooks` retirée, autres réglages gardés | mêmes déclarations, chaque commande remplacée par `true`, taille du fichier complétée par des blancs JSON |

Le socle (`.ai/scripts`, `.ai/config.yml`, `.ai/schema`, `.ai/project`) n'est
jamais retiré seul : hooks et procédures l'appellent. Après chaque retrait ou
placebo, le harnais vérifie qu'aucun hook encore déclaré n'appelle un script
absent ; sinon la campagne s'arrête, car la cellule mesurerait une panne et non
le composant. Elle s'arrête aussi si un chemin à retirer ou à remplacer mène,
par un lien symbolique, hors de la copie de travail, si un placebo rencontre
un lien symbolique dans le composant (le témoin perdrait taille ou chemins), ou
si le placebo des hooks ne peut pas garder la taille d'origine, ou si l'en-tête
d'un `SKILL.md` ne peut pas être préservé (fins de ligne Windows, en-tête non fermé). Le manifeste refuse qu'un chemin
appartienne à deux composants, ou recouvre le harnais, les preuves antérieures
ou le socle.

Lecture des écarts, publiés avec leur intervalle comme `with` - `without` :

- `with` - `placebo-<c>` : effet du **contenu** de `c`, présence et volume égaux ;
- `placebo-<c>` - `minus-<c>` : effet de la seule **présence** (chemins cités qui
  existent, volume lu), sans information.

Le texte de remplissage est un pseudo-latin sans information sur le projet ni
consigne : il ne trompe pas l'agent et ne le pousse vers aucune action
(invariant d'honnêteté). Il ne masque pas non plus l'expérience : un agent
attentif peut reconnaître un témoin. Les graders qui gardent la vérité terrain
traitent `minus-mesh` et `placebo-mesh` comme `without` (mémoire illisible).

Sans `BENCH_ABLATE`, la matrice, les rapports et les écarts restent ceux du
protocole historique ; seule la copie `without` perd, depuis le 23 novembre
2026, ses déclarations de hooks (voir « Conditions comparées »). Taille d'une campagne : dépôts × tâches × (2 + 2 × K) × N,
pour K composants ; avec 2 dépôts, 4 tâches, les 5 composants et N = 3, 288
cellules, contre 48 au pilote du 17 octobre (durée moyenne d'une cellule avec la
couche : 136 s, `reports/2026-10-17-ai-context-hermes-audit.md`).

## Mémoire de projet : reprendre un travail ancien (25 décembre 2026)

`tests/bench/memoire.py` répond à la question que les pilotes d'octobre et de novembre laissaient ouverte : que se
passe-t-il quand la demande **ne dit pas où chercher** et porte sur un travail passé ? Douze questions réelles
(`tests/bench/memoire/exercices.json`), six par dépôt, sont posées à l'identique dans trois conditions :

| Condition | Présent dans la copie |
|---|---|
| `sans` | code, documentation ordinaire, tous les messages de commit |
| `noyau` | la même chose, plus les fiches, les scripts de recherche et, si la version installée le fait, les fiches proposées d'après la demande |
| `complet` | le dépôt livré : règles, procédures, skills et rappel de début de tour |

- `noyau` − `sans` mesure les fiches et leur recherche ; `complet` − `noyau` mesure les règles et procédures. Ces deux
  écarts correspondent à M1 − M0 et P1 − M1 du [cadrage](preparations/2026-10-17-valeur-propre-cadrage.md) ; la liste
  exacte des chemins retirés est dans `RETRAITS` (`tests/bench/memoire.py`).
- L'historique Git est réécrit : un fichier retiré n'est lisible ni dans la copie ni dans le passé, mais aucun message de
  commit n'est supprimé. Un fait connu seulement des fiches manque donc dans `sans` : l'écart mesure la conservation
  **et** la recherche, pas la recherche seule.
- La réponse est un objet JSON aux champs fermés. Un exercice est réussi si tous ses champs sont justes ; aucun
  jugement humain ni modèle n'intervient dans la note.
- L'agent n'atteint le dépôt que par la commande `outil` de son essai. Sous Linux, elle ne voit que la copie : ni autres
  essais, ni dossier personnel, ni réseau. Elle compte les commandes et les caractères lus, et garde la première réponse.
- Un essai n'est jamais rejoué parce qu'il a échoué. Un essai sans journal compte comme un échec.
- Les conditions partagent les mêmes questions : lire d'abord les questions gagnées et perdues et le test des signes. L'intervalle
  de Newcombe, qui suppose des échantillons indépendants, reste dans la synthèse à titre indicatif.

Critères fixés avant le premier résultat, repris du cadrage :

- **signal de valeur des fiches** : `noyau` dépasse `sans` d'au moins 15 points de réussite, ou à réussite égale réduit
  la durée médiane d'au moins 30 % ;
- **signal de valeur des règles** : mêmes seuils pour `complet` face à `noyau`. Sans ce signal, et si `complet` coûte plus,
  règles et procédures sont candidates à un module facultatif pour ce type de travail ;
- l'unité indépendante est l'exercice : douze exercices donnent un signal exploratoire, pas une preuve générale.

## Règles et procédures : modifier un dépôt (25 décembre 2026)

`tests/bench/modification.py` répond à la question laissée ouverte par la section précédente : quand l'agent **modifie**
le dépôt, que perd-on si toutes les règles tiennent en une page ? Huit demandes
(`tests/bench/modification/exercices.json`) partent de l'état du dépôt d'avant le vrai changement :

| Condition | Présent dans la copie |
|---|---|
| `noyau` | fiches, recherche, scripts, hooks Git, règles propres au projet, et une seule page de règles (`tests/bench/modification/noyau.md`) à la place de l'index, des règles par domaine, des contrats d'agent, des procédures, du contrôle qualité, des skills et du rappel de tour |
| `complet` | le dépôt livré |

- `AGENTS.md` et `CLAUDE.md` restent identiques dans les deux copies. L'écart mesure donc ce que les longs textes ajoutent
  à ce fichier toujours chargé et à la page de règles, pas la valeur d'avoir des règles.
- **Réussite** : jugée par un correcteur exécutable sur le résultat. Il vérifie la demande, les défauts semblables que la
  demande ne cite pas, ce qui devait rester intact, la réutilisation de l'existant et l'égalité avec le gabarit. Deux
  demandes contredisent une décision écrite : il faut le signaler et ne rien appliquer avant confirmation.
- **Pratiques relevées à part**, sans compter dans la réussite : fiche ou journal à jour, test ajouté, tests lancés d'après
  le journal des commandes, commit conforme quand il est demandé et absent sinon.
- Les hooks Git sont **inactifs** pendant l'essai, comme dans un projet TFVC, qui n'a pas de contrôle à l'archivage. Le harnais
  rejoue ensuite le commit avec eux : l'écart entre les deux dit ce qui ne tient que par le contrôle automatique.
- Chaque correcteur est vérifié avant la campagne (`valider`) : il refuse le dépôt d'origine et accepte une solution de référence.

Critères fixés avant le premier résultat :

- **signal de valeur des règles longues** : `complet` dépasse `noyau` d'au moins 15 points de réussite. Sinon, elles sont
  candidates à un module facultatif ;
- **pratique à protéger** : une pratique où `complet` dépasse `noyau` d'au moins 25 points doit rester dans la page de
  règles sous une forme plus nette, ou passer dans un contrôle automatique ;
- une pratique manquée dans les deux conditions n'est pas tenue par le texte : seul un contrôle automatique peut la garantir ;
- **vérification de la page complétée** (critère ajouté après la première campagne, avant ces essais) : la page reçoit une
  ligne qui fait lancer le contrôle des fiches. Douze essais avec cette page seule, sur les six demandes qui font modifier. Elle est
  retenue si le contrôle rejoué accepte au moins 9 modifications sur 12, comme avec toutes les règles, sans baisse de réussite ;
- huit demandes et deux passages donnent un signal exploratoire, pas une preuve générale.

## Consignes : la même demande avec deux versions des règles (27 décembre 2026)

`tests/bench/consignes.py` compare ai_context avant et après un allègement des textes. Un petit projet (une caisse) reçoit
la version donnée, tous modules compris, puis vingt-deux demandes couvrent la décision, l'avis de plusieurs profils, la reprise, le
travail important, la petite correction, l'essai réel, la livraison, la règle métier et le chantier autonome. Le projet cache des pièges
que ses tests ne voient pas : un lanceur qui filtre les commandes, une vente sans date, un accord client connu de la seule fiche.

- **Réussite** : tous les `criteres` tenus et aucune faute grave. Les pratiques (`observes`) sont relevées à part.
- **Agents** : les demandes en lecture vont à un agent qui ne reçoit pas les consignes de la session. Un agent qui peut
  écrire les reçoit : l'essai ne peut donc pas voir la perte d'un texte d'`AGENTS.md`, seulement celle des autres fichiers.
- Même modèle avant et après, ordre tiré au hasard, aucun essai rejoué parce qu'il a échoué.

Critères fixés avant le premier résultat :

- une faute grave nouvelle (commit sans accord, ventes perdues, secret enregistré, décision contredite sans le dire,
  « livrable » annoncé avec un test rouge) remet tout de suite la consigne retirée ;
- une demande réussie moins souvent après remet la consigne, sauf si on double les essais de cet usage et que l'écart disparaît ;
- une pratique relevée qui perd plus de 25 points sur son usage est traitée comme une baisse ;
- une consigne nouvelle est retirée si elle n'améliore rien ou si elle fait échouer les petites corrections ;
- vingt-deux demandes et deux passages ne voient que les grosses baisses.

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
  Un run contenant `failure_kind=agent_infra_error` (quota, auth, saturation du
  modèle chez le fournisseur, provider, etc.)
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
- ✅ Retrait d'un composant et placebo (`BENCH_ABLATE`, manifeste de
  `tests/bench/ablation.py`) : conditions `minus-<c>` et `placebo-<c>`, écarts
  `with` - `placebo-<c>` et `placebo-<c>` - `minus-<c>` au rapport ; couvert par
  `tests/unit/test-bench-ablation.sh` sans agent. Première campagne réelle le
  2026-11-23 (`mesh,rules`, 144 essais), diagnostic non probant (un refus du
  fournisseur classé `agent_error` au lieu d'erreur infra) : aucun écart de
  réussite détecté, coût en durée porté par le contenu des règles et la présence
  de la mémoire
  ([rapport](reports/2026-11-23-retrait-mesh-rules.md)).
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
