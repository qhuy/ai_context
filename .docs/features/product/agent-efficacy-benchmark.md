---
id: agent-efficacy-benchmark
scope: product
title: Benchmark d'efficacité agent — preuve de valeur ai_context
status: active
type: feature
description: "Initiative produit : prouver de façon reproductible qu'ai_context améliore le taux de succès des tâches d'un agent vs un repo nu, pour transformer le claim de valeur en preuve."
depends_on: []
touches:
  - .docs/features/product/agent-efficacy-benchmark.md
  - .docs/features/product/agent-efficacy-benchmark.worklog.md
  - tests/bench/**
  - docs/benchmarks/**
  - .ai/scripts/usage-report.sh
  - .ai/scripts/codex-usage.sh
  - template/.ai/scripts/usage-report.sh.jinja
  - template/.ai/scripts/codex-usage.sh.jinja
  - tests/unit/test-codex-usage-group-by-source.sh
  - tests/unit/test-bench-evidence.sh
  - tests/unit/test-bench-pilot.sh
  - tests/unit/test-sources-usage.sh
  - tests/unit/test-bench-cost-analysis.sh
  - tests/unit/test-bench-ablation.sh
  - tests/unit/test-bench-memoire.sh
  - tests/unit/test-bench-modification.sh
  - tests/unit/test-bench-consignes.sh
touches_shared:
  - README.md
  - PROJECT_STATE.md
product:
  type: initiative
  bet: "Avec ai_context, un agent complète correctement davantage de tâches qu'un agent sur repo nu, de façon reproductible et indépendante du repo — la valeur est mesurable, pas seulement affirmée."
  target_user: "Décideurs d'adoption ai_context (tech leads, mainteneurs) et l'auteur lui-même, qui doivent fonder le positionnement 'solution de référence' sur une preuve."
  success_metric: "Δ taux de succès de tâche (% de tâches d'une suite figée complétées correctement, jugé objectivement) entre un agent AVEC ai_context et le même agent sur repo NU, sur >=2 repos de référence et N runs pour absorber la stochasticité."
  leading_indicator: "Δ coût de contexte (tokens chargés par tâche) avec vs sans ai_context — disponible avant le grader complet, valide tôt la direction."
  decision_state: commit
  next_decision_date: 2026-11-14
  kill_criteria:
    - "Aucun Δ de succès significatif après itération du protocole sur >=2 repos réels."
    - "Le gain ne tient qu'à un repo artificiel taillé pour ai_context (pas de validité externe)."
    - "Le protocole n'est pas rejouable par un tiers (résultats non reproductibles)."
  portfolio:
    appetite: medium
    confidence: low
    expected_impact: high
    urgency: high
    strategic_fit: high
keywords:
  - comparer un repo nu et un repo équipé
  - grader objectif du succès de tâche
  - intervalle de confiance Wilson Newcombe
  - protocole rejouable par un tiers
  - coût de contexte en tokens par tâche
  - significativité statistique du nombre de runs
  - repo de référence externe indépendant
  - retirer un composant pour mesurer son apport
  - témoin placebo de même taille
  - reprendre un travail ancien sans savoir où chercher
  - une page de règles contre toutes les règles
external_refs:
  pilot: ".docs/pilots/2026-06-30-ze-solution.md"
  audit: "docs/benchmarks/reports/2026-10-17-ai-context-hermes-audit.md"
  audit_registry: ".docs/pilots/2026-10-17-ai-context-hermes.md"
  coverage_audit: "docs/benchmarks/reports/2026-10-17-functional-coverage-audit.md"
  ablation_report: "docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md"
  memory_report: "docs/benchmarks/reports/2026-12-25-memoire-reprise.md"
  rules_report: "docs/benchmarks/reports/2026-12-25-regles-modification.md"
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: true
progress:
  phase: review
  step: "banc de modification (tests/bench/modification.py) joué le 2026-12-25 : 32 essais, huit demandes ; 14 réussites sur 16 avec une page de règles, 13 sur 16 avec toutes (16 sur 16 si signaler une décision contraire suffit) ; pas de gain de réussite mesuré des règles longues ; 12 essais de plus avec la page complétée : 11 réussites, 7 acceptations au contrôle de commit, seuil de 9 non atteint ; cadrage « évaluer la qualité réelle » validé et consigné le 2026-12-28 ; premier lot (cinq cas pièges) essayé à titre exploratoire puis arrêté définitivement par Huy le même jour : aucun cas sur cinq ne départage, aucun banc modifié"
  blockers: []
  resume_hint: "Depuis le 2026-12-28, ne pas reproposer le lot des cinq cas pièges, arrêté définitivement par Huy (voir la décision du même jour dans cette fiche) ; le cadrage le présente encore comme prochaine étape, c'est périmé. Aucun autre lot « qualité réelle » n'est accepté : ne rien lancer sans demande de Huy ; piste non décidée, partir de vraies erreurs passées. Reste à décider par Huy : corriger dans le cadrage les seuils de gain dits « déjà fixés ». Chantier antérieur toujours ouvert : lire docs/benchmarks/reports/2026-12-25-regles-modification.md, tableau « Règle par règle », puis reclasser CHANGELOG.md et README.md en touches_shared dans les fiches qui les possèdent, puis construire le noyau avec la page tests/bench/modification/noyau.md à la place de l'index, le reste en modules facultatifs, puis l'essayer sur un projet externe et sur TFVC. À trancher par l'utilisateur : confirmer avant d'aller contre une décision écrite (page) ou appliquer en le signalant (règle actuelle)."
  updated: 2026-12-28
---

# Benchmark d'efficacité agent — preuve de valeur ai_context

## Résumé

`ai_context` repose sur un pari : un agent travaille plus fiablement quand le repo
porte la couche de contexte (mesh, worklogs, règles, gates). Les mesures de juillet
2026 donnent un signal sur des tâches de reprise ; elles n'établissent pas une
supériorité générale. Le pilote du 17 octobre a exécuté les 48 cellules à faits égaux et vérifié leurs
preuves. Il ne montre aucun gain : 22 réussites sur 24 avec la couche, contre
24 sur 24 sans, pour une durée moyenne 4,29 fois plus élevée. Le rapport
d’audit distingue ces exercices des applications réelles, de Hermes et de
l’apprentissage. Ces exercices donnaient l'emplacement des faits : ils ne
mesurent ni la découverte ni la mémoire de projet, et leurs deux échecs viennent
des contrôles de fin de travail lancés hors livraison. Le succès de tâche reste
la métrique principale ; la valeur propre reste à mesurer.

La campagne de retrait du 23 novembre (mémoire et règles, 144 essais) est un
diagnostic non probant : un refus du fournisseur, mal classé par le runner,
l'invalide selon le protocole. Elle ne détecte aucun écart de réussite : tous
les intervalles contiennent zéro, et seuls des écarts d'environ 21 à 29 points,
selon le taux de référence, auraient pu se voir. Les autres échecs sont tous des dépassements de temps. Le coût est
net en durée : le contenu des règles ajoute environ deux minutes par essai, la
présence de la mémoire s'accompagne d'environ une minute, et aucun effet de son
contenu sur la durée n'est détecté ([rapport](../../../docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md)).

La campagne du 25 décembre pose douze vraies questions de reprise sans dire où chercher. Les fiches et leur recherche font
passer de 8 à 12 réussites sur 12 et divisent la durée médiane par deux ; les règles et procédures n'ajoutent rien de mesurable
en lecture. Signal exploratoire (quatre questions gagnées, aucune perdue, p = 0,125), qui ne dit rien des modifications ([rapport](../../../docs/benchmarks/reports/2026-12-25-memoire-reprise.md)).

La campagne suivante, le même jour, mesure les règles sur huit demandes de modification. Une page de règles donne 14 réussites sur
16, toutes les règles 13, ou 16 si signaler une décision contraire suffit. Les tests sont lancés partout, mais les
textes longs feraient lancer plus souvent le contrôle des fiches (9 sur 12 contre 5, relevé non recalculable depuis ce dépôt). Complétée
d'une ligne, la page le fait lancer 12 fois sur 12, d'après le même relevé ; le contrôle de commit n'accepte pourtant que 7 modifications sur 12, sous le seuil de 9 fixé d'avance, car la ligne nommait la
variante qui ignore les tests et le `CHANGELOG.md`. Les règles longues sont candidates à des modules facultatifs, pas à la suppression ([rapport](../../../docs/benchmarks/reports/2026-12-25-regles-modification.md)).

## Objectif

Donner une preuve défendable, externe et rejouable de la valeur d'ai_context, pour :
fonder le positionnement, prioriser objectivement les autres chantiers (un gain nul
sur un axe = signal d'arrêt), et offrir aux décideurs d'adoption un chiffre plutôt
qu'un argument d'autorité.

## Périmètre

### Inclus

- Définition d'une **suite de tâches figée** représentative (lecture-pour-agir, reprise
  inter-session, édition+doc, navigation de contexte).
- Protocole **avec vs sans ai_context**, sur **>=2 repos de référence**, **N runs** pour
  la significativité.
- **Grader objectif** du succès de tâche (assertions automatiques quand possible ;
  LLM-judge cadré sinon, avec critères explicites).
- **Leading indicator** : coût de contexte en tokens par tâche et par classe de tâche.
- Harnais **maintainer-only** sous `tests/bench/`, rapport publiable sous `docs/benchmarks/`.

### Hors périmètre

- Livrer le harnais aux projets consommateurs (v1 maintainer-only ; packaging = décision ultérieure).
- Benchmarker la vitesse des hooks ou des checks (perf interne, pas efficacité agent).
- Comparer ai_context à d'autres outils (Linear/BMAD/Spec Kit) — hors sujet.
- Optimiser le moteur (P4) ou la cérémonie (P6) ; ce benchmark les *informe*, ne les traite pas.

### Granularité / nommage

Initiative produit unique. Les livrables exécutables seront des features distinctes si
besoin (ex. `quality/bench-task-suite`, `workflow/bench-runner`), pas une feature
fourre-tout. Ne pas confondre avec un test de non-régression du template (`smoke-test`).
- **Mesure des lignes « Sources : »** (2026-10-18) : `tests/bench/sources_usage.py`, source-only, lit les transcripts Claude Code (`~/.claude/projects/*/*.jsonl`) et les rollouts Codex (`~/.codex/sessions/**/*.jsonl`) de la machine pour compter les réponses fondées sur le projet qui citent leurs sources. Hors périmètre : toute publication de contenu de session, toute attribution d'une réponse à une personne.

## Invariants

- La comparaison doit être **honnête** : même modèle, mêmes tâches, et chaque comparaison
  ne diffère que par le facteur qu'elle déclare (présence d'ai_context dans les pilotes
  historiques ; mémoire pour M1 − M0, consignes et procédures pour P1 − M1, allègement des
  lectures pour C2 − P1 dans le cadrage de valeur propre) ; aucun témoin n'est sciemment
  handicapé.
- Le protocole doit être **rejouable par un tiers** (données, prompts, graders versionnés).
- Au moins un repo de référence doit être **externe** (non taillé pour ai_context) pour
  la validité externe.
- Un résultat négatif est un résultat valide et doit être publié tel quel.

## Décisions

- **2026-12-28 — Lot des cinq cas pièges arrêté définitivement** (choix de Huy : « arrêter définitivement ») : un essai exploratoire, hors
  protocole, a donné 15 bonnes réponses sur 15 ; aucun cas sur cinq ne départage, alors que le critère fixé avant en demandait au moins deux.
  Le code du banc écrit pour ce lot n'est pas livré : il avait été refusé quatre fois en relecture croisée, et des cas que l'agent réussit déjà
  ne permettent pas de comparer. Limites : un seul modèle (`claude-sonnet-5-5`, niveau medium), trois passages par cas, réponses relues par la session qui a écrit les
  cas, aucun essai sans les règles, donc rien n'est prouvé sur leur effet. L'orientation du cadrage reste valable ; aucun lot n'est en cours.

- **2026-12-28 — Évaluer la qualité réelle, pas seulement le respect des règles** (demande de Huy, « valider et consigner ») : cadrage
  consigné dans `.docs/frames/2026-12-18-mesure-regles-suivies-et-place-de-la-maitrise.md`, section « Évaluer la qualité réelle ».
  C'est une orientation, pas encore un contrat : étendre les trois bancs existants, sans système nouveau ni note globale, par un
  barrage éliminatoire commun, sept dimensions (six classées raté, obéissant ou pertinent ; la septième, coût, durée et supervision
  humaine, publiée en chiffres sans niveau) et un jeu de validation tenu à l'écart du réglage des règles. Aucun banc ni aucun contrat
  de cette fiche n'est modifié par cette décision ; chaque lot reste soumis à accord et écrit alors son contrat dans les sections
  Comportement attendu, Contrats, Validation et Observabilité.

- **2026-12-25 — Mesurer les règles sur des modifications** (demande de Huy, « On peut enchaîner ») : `tests/bench/modification.py`
  **étend** `memoire.py` (copies, commande imposée, rappel, journal) et ne change que la page de règles entre les deux copies.
  Réussite jugée par correcteur exécutable, vérifié contre une solution de référence ; pratiques et contrôle de commit relevés à part.

- **2026-12-25 — Banc de mémoire séparé du runner historique** (demande de Huy, « Ok, on attaque tes préconisations ») :
  `tests/bench/memoire.py` compare `sans`, `noyau` (fiches et recherche) et `complet`, avec un historique Git réécrit et des réponses
  à champs fermés. Recherche de réutilisation : `features-search.sh` (« comparer agent mémoire copies historique filtré »), puis lecture
  de `run-bench.sh`, `ablation.py` et `cost_analysis.py`. **Réutiliser** `wilson` et `newcombe` de `cost_analysis.py` ; **créer** le reste,
  car `run-bench.sh` copie les dépôts sans `.git` et note un fichier écrit par l'agent, alors que le témoin doit garder les
  messages de commit. Le manifeste des conditions M0, M1 et P1 du cadrage est la constante `RETRAITS` ; C2 n'est pas mesuré.

- **2026-10-17 — Sécuriser les futures campagnes macOS** : le contrôle préalable refuse Python antérieur à 3.10 sur macOS avant réservation et appel d'agent ; le délai interprocessus l'exige. Test de refus 3.9 sans appel d'agent et d'acceptation 3.10 par sonde simulée ; les autres étapes utilisent le véritable interpréteur de test. Le pilote figé exécuté sous 3.12 n'est pas modifié. Cette correction reste dans le harnais mainteneur du périmètre produit.

- **2026-10-17 — Pilote local terminé et décision d’audit établie** : 48 cellules sur la connexion ChatGPT existante, sans achat ni clé API ; observation locale avec intégrité de 367 fichiers vérifiée ici, mais bundle brut non versionné et non vérifiable depuis un clone seul. Avec AI Context : 22 réussites sur 24, contre 24 sur 24 sans ; durée moyenne 136,0 contre 31,7 secondes. Dans les 23 paires avec compteur CLI, celui-ci est 3,19 fois plus élevé avec AI Context ; coût total inconnu. Les deux échecs restent comptés. Aucun gain général, Hermes ou apprentissage ne découle de ces exercices synthétiques. Le rapport recommande un noyau documentaire allégé et des procédures proportionnées ; aucune intégration Hermes n’est réalisée. L’initiative reste ouverte pour l’évaluation sur des tâches réelles inédites.

- **2026-10-16 — Corriger les faux positifs avant campagne** : le nouvel accord utilisateur autorise les cinq corrections relevées par la revue bloquante. Les contrôles de notation restent actifs sous optimisation Python ; l'observation du périmètre inclut le droit d'exécution. Le délai d'une cellule est partagé entre préparation, agent et notation, avec arrêt de leurs groupes de processus avant l'observation finale et le scellement. Les empreintes déclarées des tâches/supports sont comparées aux fichiers exécutés avant et après chaque phase, au scellement complet et lors de la vérification du bundle. Une mutation invalide le run ; les diagnostics sont conservés sans devenir une preuve complète.
- **Réutilisation de la supervision du benchmark** : recherche `features-search.sh 'supervision processus timeout benchmark'` sans candidat, puis `docs-search.sh --stage features --term killpg` et recherche ciblée dans `.ai/scripts` et `tests/bench`. La seule supervision par groupes trouvée est celle de `run_agent_command` dans `tests/bench/run-bench.sh`. Elle est étendue et extraite dans `tests/bench/process_supervisor.py` pour les trois phases et les sondes du pilote. Ce module reste une mécanique du harnais mainteneur ; aucun utilitaire du runtime distribué sous `.ai/scripts` ou du template n'est créé. La racine canonique `aic-shell` reste inchangée. Les mécanismes de preuve existants de `tests/bench/evidence.py` sont étendus plutôt que recopiés.
- **2026-10-16 — Renforcer les évaluations avant une nouvelle campagne** : accord utilisateur « go » sur quatre scénarios, deux dépôts, deux conditions et trois répétitions (48 cellules). Le présent lot prépare le protocole, les critères déterministes et la conservation vérifiable des preuves ; il ne lance aucun agent payant et ne modifie pas les runtimes. Réutilisation/extension de `tests/bench/run-bench.sh`, du contrat de tâches et des sorties existantes après recherche `features-search.sh benchmark` et lecture du protocole, des graders et des fonctions de copie/classification. Les opérations de preuve spécifiques au benchmark sont regroupées dans `tests/bench/evidence.py` plutôt que d'étendre le moteur runtime Bash ou de dupliquer les compteurs `.ai/scripts/{usage-report,codex-usage}.sh`. Ce module mainteneur ne crée pas une capacité générique distribuée. Les compteurs historiques restent partiels et identifiés comme tels.
- **Pilote à information équivalente** : les quatre tâches ajoutées fournissent les mêmes faits explicites dans les deux conditions ; le Feature Mesh ajoute un routage vers ces faits, sans retirer la réponse au témoin. Les petits cas injectés testent la validité du dispositif et ne sont pas une preuve d'efficacité sur les applications réelles. Le protocole distingue ce pilote, une comparaison système complète et les scénarios ultérieurs de compaction/apprentissage.
- **Périmètre et autorisation** : l'audit initial était en lecture seule ; le « go » ultérieur autorise ce lot d'amélioration du benchmark. Aucun commit, push, installation de Hermes ni campagne d'agents n'est inclus. Le scope primaire reste `product/agent-efficacy-benchmark` ; aucun changement des scripts runtime ou du template.

- **2026-09-12 — Outillage de mesure promu hors session (item C6 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`)** : les deux scripts qui ont produit les compteurs de cet audit (`usage-report.sh` pour Claude Code, `codex-usage.sh` pour Codex) vivaient dans le scratchpad d'une session et disparaissaient à sa fermeture. Ils implémentent directement le *leading indicator* de cette fiche — coût de contexte en tokens par tâche — mais mesurent une session ou un rollout réel quelconque, pas le protocole avec/sans ai_context de `tests/bench/`. Distinction assumée et tracée ici pour ne pas laisser croire que le harnais du benchmark est livré : cette fiche gagne l'outil de mesure générique, pas le protocole comparatif lui-même. Promus sous `.ai/scripts/` + miroirs `template/`, routés `aic usage-claude` / `aic usage-codex` (niveau **interne** de `core/aic-surface-canonical` : dépendent d'un format de transcript externe, non contractuel).

- **Métrique primaire = taux de succès de tâche** (tranché 2026-06-30, pilot ze-solution).
  Le coût tokens reste *leading indicator*, pas la métrique de titre.
- **v1 maintainer-only** : prouver d'abord dans `ai_context`, packager pour consommateurs ensuite.
- **>=2 repos + N runs** : un seul run/repo = bruit, pas preuve.
- **Runner/grader v1** : harnais local `tests/bench/`, tâches versionnées, graders
  objectifs et rapports `docs/benchmarks/` ; packaging consommateur hors v1.
- **Décision produit 2026-07-03** : passer l'initiative en `commit` avec réserves.
  Le rendez-vous initial du 2026-07-15 est avancé par instruction mainteneur. Le
  signal contextuel (`0002` + `0005`) suffit pour orienter le backlog et le
  positionnement maintainer ; il ne suffit pas encore pour un `scale` public sans
  repo vraiment indépendant, N plus grand ou second modèle.
- **Mesure des sources — réutiliser, étendre ou créer** (2026-10-18, `.ai/rules/utility-reuse.md`). Capacité : lire les transcripts Claude Code et les rollouts Codex locaux pour classer le contenu des lignes « Sources : » et n'en publier que des agrégats. Recherches : `features-search.sh` (« transcripts », « usage », « tokens ») et code de la racine `aic-shell`. Candidats examinés : `.ai/scripts/usage-report.sh` (`aic usage-claude`) et `.ai/scripts/codex-usage.sh` (`aic usage-codex`) : ils lisent les mêmes fichiers mais ne mesurent que des tokens, sont distribués aux projets consommateurs, et leur ajouter la lecture du texte des réponses ferait entrer du contenu personnel dans un outil distribué ; `.ai/scripts/context-relevance-log.sh` mesure l'injection des fiches, pas les réponses. Choix : **créer** `tests/bench/sources_usage.py`, source-only, dans la racine `bench-python` (`tests/bench`, déclarée dans `.ai/project/utility-roots.json` avec ce lot, où vivent déjà `evidence.py`, `pilot_case.py` et `plan-pilot.py`) ; fiche de capacité : cette fiche, en application de l'exception de `.ai/rules/utility-reuse.md` pour l'outillage de maintenance non distribué (décision du mainteneur du 2026-10-18).
- **Retrait d'un composant et placebo — créer** (2026-11-22, `.ai/rules/utility-reuse.md`). Recherche : `features-search.sh` (« benchmark retrait composant placebo ablation ») sans fiche ; `git grep` de `placebo`, `ablation` et `retrait d'un composant` : seule mention, les « ablations Hermes » de `docs/benchmarks/PILOT.md:174`, non outillées ; candidat proche, `strip_ai_context` de `tests/bench/run-bench.sh`, qui retire toute la couche d'un bloc et reste inchangé (la condition `without` historique ne bouge pas). Créé : `tests/bench/ablation.py` (racine `tests/bench`, environnement `bench-python` de `.ai/project/utility-roots.json`), manifeste versionné de cinq composants (`shims`, `rules`, `mesh`, `skills`, `hooks`) scellé dans le bundle avec les autres entrées. Le placebo garde chemins et tailles, avec un pseudo-latin sans information ni consigne ; les hooks y restent déclarés mais inertes (`true`). Le socle `.ai/scripts` n'est jamais un composant retirable : les hooks l'appellent, et une cellule sans lui mesurerait une panne. Avance partielle sur le premier blocage (manifeste versionné) : ce manifeste couvre les fichiers et les hooks, pas les consignes d'amorçage de M0, M1 et P1 ; le blocage reste ouvert. Aucune campagne lancée : son budget relève du mainteneur.

## Comportement attendu

Un mainteneur lance le harnais ; il obtient, pour chaque repo de référence et chaque
condition (avec/sans ai_context), le taux de succès agrégé sur N runs, les artefacts
bruts rejouables et un rapport Markdown avec le Δ observé. À terme, le premier rapport
publiable devra aussi documenter le coût tokens global, le Δ tokens par classe de tâche
et l'intervalle de confiance. Le
verdict alimente directement la décision de positionnement et le tri du backlog
(P2–P7).
- Mesure des sources : une réponse est le dernier bloc texte d'un tour d'assistant (Claude : entre deux vrais messages utilisateur ; Codex : entre deux `task_started`, dernier message hors `commentary`). La ligne « Sources : » retenue doit terminer le texte : après elle, seules ses lignes de continuation, des lignes vides et les fins imposées par un format (`VERDICT:` d'une revue, « Modèle conseillé pour la suite » exigée par le contrat de restitution), chacune au plus une fois ; tout autre texte la fait ignorer. Catégories : au moins une fiche (chemin `docs/features/…` ou `scope/id` d'un scope connu, sans autre extension que `.md`), du code ou un fichier, une commande, seulement du code, « aucune fiche ». Par défaut, seules les sessions de développeurs comptent ; sous-agents (Claude : transcripts `subagents/` et lignes `isSidechain` ; Codex : `thread_source` autre que `user`), évaluateurs et exécutions non interactives (Claude : `entrypoint` `sdk-…` ; Codex : `originator` `codex_exec`) sont publiés à part. « Seulement du code » exclut aussi les réponses qui citent une commande.

- Benchmark de valeur propre (cadrage du 2026-10-17, non exécuté) : conditions M0 et M1 à consigne
  neutre commune (M1 − M0 = effet propre de la mémoire), P1 AI Context actuel (P1 − M1 = effet des
  consignes et procédures), C2 = P1 plus les seules règles du lot A0 (C2 − P1 sur les tâches de
  lecture), N référence nue sans attribution. Phase 1 exploratoire (192 cellules, Codex), phase 2 de
  confirmation dimensionnée sur la variance de la phase 1.
- Qualité réelle (cadrage du 2026-12-28, **proposition non exécutée**) : aucun comportement de cette section ne change tant qu'un
  lot n'est pas accepté. Le cadrage propose, pour les trois bancs de décembre, un barrage éliminatoire commun, sept dimensions (six
  classées raté, obéissant ou pertinent ; la septième, coût, durée et supervision humaine, publiée en chiffres sans niveau) et un
  jeu de validation tenu à l'écart du réglage des règles. Détail : `.docs/frames/2026-12-18-mesure-regles-suivies-et-place-de-la-maitrise.md`,
  section « Évaluer la qualité réelle ».

## Contrats

- **Entrée** : suite de tâches versionnée (prompt + critère de succès objectif par tâche)
  + liste de repos de référence + N.
- **Sortie** : rapport `docs/benchmarks/reports/<stamp>-<repo-slug>.md`, TSV et JSONL
  exposant succès, IC Wilson/Newcombe, Δ observé, conditions exactes, `tokens_used`,
  `task_class` et logs de run.
- **Reproductibilité** : tout ce qui influe sur le résultat est versionné ou loggé.
- `sources_usage.py [--since AAAA-MM-JJ] [--project motif] [--scope a,b] [--all-sources] [--format text|json]` (`--all-sources` ajoute une section « Ensemble » qui additionne les deux populations, sans remplacer leur séparation) : lecture seule, aucune écriture, code 0 même sans données ; sortie en agrégats uniquement (aucun texte de réponse ni extrait), noms de dossiers de projet compris ; ligne illisible comptée comme ignorée, jamais d'échec ; `--since` doit être une date réelle (code 2 sinon), un horodatage de réponse absent ou invalide exclut la réponse et est compté (`ignored_timestamps`) ; sans dossier de travail connu, le projet est publié comme `inconnu`, jamais sous le nom du dossier Claude qui encode le chemin local.

- Cadrage de valeur propre : `docs/benchmarks/preparations/2026-10-17-valeur-propre-cadrage.md` fixe
  familles F1 à F5, conditions, critères (signal de valeur, surcoût acceptable, allègement des lectures,
  alerte, arrêt) et préparation ; un dépôt externe est exigé pour que la campagne serve aux critères
  d'arrêt de l'initiative.
- Cadrage de qualité réelle (2026-12-28) : il ne crée aucun contrat. Le lot qui introduit le barrage commun, les niveaux ou le jeu
  de validation écrit dans le même changement ses entrées, ses sorties et ses invariants ici ; jusque-là, les contrats ci-dessus et
  `docs/benchmarks/PROTOCOL.md` font seuls foi.

## Validation

- Le harnais produit un rapport rejouable sur >=2 repos, conditions avec/sans.
- Le grader est objectif (contrôles explicites, actifs sous optimisation Python) ou cadré (critères LLM-judge explicites + échantillon vérifié à la main).
- DONE = un premier rapport publié montrant le Δ de succès (positif, nul ou négatif) avec son intervalle de confiance, et un protocole qu'un tiers peut relancer.
- Mesure des sources : `bash tests/unit/test-sources-usage.sh` (transcripts factices : avec et sans Sources, Sources avant `VERDICT:`, fiche, code, commande, « aucune fiche », JSON invalide, tour interrompu, date, filtre de projet, scopes ajoutés, séparation des sessions non utilisateur, et preuve qu'aucun mot des textes factices ne sort).

- Avant lancement du benchmark de valeur propre : essai à blanc avec l'agent simulé, une cellule réelle
  par famille pour mesurer coût et durée, budget validé par le mainteneur.
- Cadrage de qualité réelle (2026-12-28) : protocole **provisoire**, aucun contrôle ajouté. Critères qu'un futur lot devra rendre vérifiables (le premier est arrêté), repris du cadrage (« Critères d'acceptation », reprise du 2026-12-28) : cas de validation enregistrés dans un commit antérieur à leur premier essai et nommés dans chaque rapport ; même liste de fautes graves dans les trois bancs ; même modèle et même niveau d'effort dans les deux conditions comparées ; aucune note globale.
- Benchmark de valeur propre : protocole **provisoire**. Avant tout lancement, lever les trois blocages listés dans `progress.blockers` (manifeste des conditions, algorithme de dimensionnement, rôle de C2) et obtenir une revue croisée non bloquante du cadrage.
- Restes du banc (2026-11-23) : `tests/bench/test_ablation.py` refuse un cache dérivé parent d'un chemin protégé ou d'un autre composant, littéralement ou par joker (`tests`, `docs`, `.a?`, `t*s`), et un motif récursif `**` ; `test-bench-ablation.sh` vérifie que la copie `without` n'a plus de hook vers `.ai/scripts` ; `test-bench-evidence.sh` joue le refus macOS sur un groupe de zombies (arrêt sans plantage) et le budget partagé avec des marges asymétriques (budget 3 s, préparation 1 s, agent 2,5 s).
- Retrait d'un composant et placebo (2026-11-22) : `tests/unit/test-bench-ablation.sh` joue le contrat du module (`tests/bench/test_ablation.py` : retrait exact, placebo de même taille sans le texte d'origine, `SKILL.md` encore listé, hooks retirés ou inertes, câblage vérifié, manifeste sans recouvrement) puis, avec Python 3.10 ou plus, une campagne factice : matrice par défaut à deux conditions et une ligne d'écart, matrice d'ablation `mesh,hooks` à six cellules, état vu par le faux agent dans chaque condition, écarts `with` - `placebo-<c>` et `placebo-<c>` - `minus-<c>` au rapport, bundle vérifiable.

## Droits / accès

Non requis (`doc.requires.auth: false`). Harnais maintainer-only, exécution locale ;
aucun secret. Si des clés API de modèle sont nécessaires pour exécuter les runs, elles
restent hors repo (env), jamais commitées.

## Données

Non requis (`doc.requires.data: false`). « Données » = prompts de tâches, repos de
référence et journaux de runs, tous versionnés ou loggés pour la reproductibilité ;
aucune donnée personnelle.
- Mesure des sources : transcripts personnels lus localement ; seuls des comptes agrégés par outil et par projet sont affichés. Les noms de dossiers de projet sont des identifiants, à relire avant toute publication.

## UX

Non requis (`doc.requires.ux: false`). L'« UX » concernée est celle du mainteneur :
une commande lance le harnais et produit un rapport lisible (Δ, tokens, conditions).

## Observabilité

- Métrique primaire : taux de succès de tâche par condition et par repo.
- Leading indicator : tokens de contexte chargés par tâche et par classe de tâche.
- Dispersion : variance / intervalle de confiance sur N runs (sans quoi le Δ n'est pas interprétable).
- Méta : nombre de tâches, repos couverts, part jugée automatiquement vs LLM-judge.
- Qualité réelle (proposition du 2026-12-28, non mesurée à ce jour) : essais avec faute grave publiés à part ; cas gagnés et perdus par dimension ; durée, texte lu, questions posées et relances, comparés à réussite égale seulement.

## Déploiement / rollback

Non requis (`doc.requires.rollout: false`). Pas de déploiement runtime : le harnais
est un outil maintainer. « Rollback » = retirer/itérer le protocole ; les rapports
publiés restent datés et immuables (un résultat n'est pas réécrit, il est complété).

## Risques

- **Conception du grader** : un grader faible rend la preuve creuse → critères explicites + échantillon vérifié humainement.
- **Validité externe** : sur-ajuster les tâches à ai_context → imposer >=1 repo externe.
- **Stochasticité** : N trop petit → résultat non significatif ; calibrer N.
- **Coût** : N runs × repos × conditions peut être cher → commencer petit, élargir si signal.
- Décisions ouvertes : runner (script vs SDK), modèle(s) testé(s), choix des repos de référence.

## Cross-refs

- Pilot directeur : `.docs/pilots/2026-06-30-ze-solution.md` (item P1, axe « prouver & positionner »).
- Informe P6 (calibrage de la cérémonie d'adoption) qui dépend de cette evidence.
- Reliée conceptuellement à `product/readme-positioning` : le résultat alimente le pitch.
- Reprend la piste P3 « Benchmarks publics » de `PROJECT_STATE.md` (roadmap), désormais priorisée.

## Historique / décisions

- 2026-12-25 : banc de mémoire et première campagne (36 essais). Les trois blocages du cadrage de valeur propre sont levés pour la
  phase exploratoire : manifeste écrit, C2 retiré, dimensionnement renvoyé à une éventuelle confirmation.

- 2026-11-23 : la saturation du fournisseur (« Selected model is at capacity » de Codex, `server_is_overloaded` et « model is temporarily overloaded » d'OpenAI, `overloaded_error` et « API is temporarily overloaded » d'Anthropic) est classée `agent_infra_error` et invalide la campagne, comme un quota ou une authentification. Seuls des messages cités par une source sont reconnus ; « capacity », « overloaded », « high demand », 503 et 529 seuls restent ignorés, car le journal d'erreur recopie la consigne et le contenu du dépôt (`tests/bench/run-bench.sh`, `is_agent_capacity_error`).

- 2026-11-23 : première campagne réelle de retrait (`BENCH_ABLATE=mesh,rules`, 144 essais, `gpt-5.6-sol` en `medium`, mêmes exercices et lanceur qu'en octobre), **diagnostic non probant** : un essai refusé par le fournisseur (« Selected model is at capacity ») est une erreur d'infrastructure, que le runner a classée `agent_error` ; la règle des garde-fous du protocole invalide donc le run. Réussite : `with` 21/24, `placebo-mesh` 22/24, `minus-mesh` 22/24, `placebo-rules` 23/24, `minus-rules` 24/24, `without` 24/24 ; aucun écart détecté. Durée : contenu des règles +124 s, présence de la mémoire +67 s, contenu de la mémoire −3 s (intervalle −29 à +22, aucun effet détecté). Rapport : `docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md`.

- 2026-11-23 : changement de protocole, la condition `without` retire aussi les déclarations de hooks (clé `hooks` de `.claude/settings.json` et `.codex/hooks.json`, comme `minus-hooks`) et passe par le contrôle du câblage. Motif : sans `.ai/`, ces hooks appelaient des scripts absents et la copie nue mesurait une panne au lieu d'une absence. Les campagnes publiées avant cette date gardaient ces déclarations ; leur effet sur les scores n'est pas mesuré. Écart connu restant : le style de sortie (`outputStyle`, `.claude/output-styles/`) reste dans `without`.

- 2026-11-22 : conditions `minus-<c>` et `placebo-<c>` ajoutées au harnais par `BENCH_ABLATE` (manifeste `tests/bench/ablation.py`, protocole dans `docs/benchmarks/PROTOCOL.md`). Sans `BENCH_ABLATE`, la matrice et les rapports restent ceux du protocole historique. Aucun agent invoqué.

- 2026-10-16 : correction des cinq défauts confirmés par la nouvelle revue : contrôles de notation explicites, droits d'exécution dans le périmètre, supervision des sondes et des phases préparateur/validateur, budget de cellule partagé et vérification des empreintes déclarées contre les entrées archivées. Le précédent verdict favorable est remplacé par la revue du delta corrigé ; les résultats de simulation restent des preuves du harnais seulement.

- 2026-09-12 — **Outillage de mesure promu** : `.ai/scripts/usage-report.sh` (Claude, dédup par `requestId` en gardant le maximum — la première ligne sous-compte les sorties déléguées d'un facteur mesuré à 8,4) et `.ai/scripts/codex-usage.sh` (Codex, convention `input_tokens` incluant le cache — pas de dédup nécessaire, écart somme/cumul vérifié à +0,00 % ; option `--group-by-source` pour isoler les threads d'évaluation automatique à cache froid). Aucun tarif codé en dur : `--prices` prend un TSV fourni par l'appelant. Miroirs `template/.ai/scripts/{usage-report,codex-usage}.sh.jinja` (échappement `${#...}` en `{% raw %}`, patron `runtime-template-parity-discipline`). Routés dans `aic.sh` sous `── interne ──` avec `usage-claude`/`usage-codex` ; `tests/unit/test-surface-manifest.sh` mis à jour (ajout additif rétro-compatible, patron de la fiche `core/aic-surface-canonical`). `check-shims.sh`, `check-dogfood-drift.sh`, `test-surface-manifest.sh` PASS.

- 2026-07-03 : décision produit avancée — `decision_state=commit`, `status=done`.
  Evidence retenue : tâches contextuelles `0002-feature-resume` + `0005-resume-hors-traces`
  avec `with` 12/12 vs `without` 4/12, Δ +66.7 points, IC approx. Newcombe
  [14.8 ; 86.2], tokens/run -39.6%. Réserve explicite : pas de `scale` public avant
  confirmation par repo vraiment indépendant, N plus grand ou second modèle.
- 2026-07-03 : incr.13 — tâche `0005-resume-hors-traces` (classe `contextual`) : reprise
  `feature/step/next` sur la feature active la plus fraîche, avec **garde de fuite** dans le
  grader : en condition `without`, si `step` ou `resume_hint` exacts sont trouvés hors mesh
  dans la copie de travail (hors `BENCH_RESULT/`), le check sort en exit 3 et le runner classe
  la cellule `failure_kind=task_invalid` + run non-zéro (même sémantique d'invalidation que
  `agent_infra_error`). Répond au constat 0002/0004 (« Δ nul par fuite, pas par capacité »)
  et au kill-criterion « preuve creuse ». Caveat documenté : l'agent peut techniquement
  écrire la réponse hors `BENCH_RESULT/` dans son workdir ; jugé acceptable v1.
- 2026-07-03 : incr.14 — run Codex `N=3` ciblé `0005-resume-hors-traces`,
  repos `ai_context` + worktree propre `ai_debate` (`d6cdc17`), seed `42`,
  timeout 300s, stamp `2026-07-03-codex-n3-0005-hors-traces`. Résultat global :
  `with` 6/6 vs `without` 2/6, Δ +66.7 points, IC approx. Newcombe [-9.0 ;
  90.3]. Signal externe fort sur `ai_debate` (`with` 3/3, `without` 0/3) ;
  `ai_context` reste partiellement discriminant (`with` 3/3, `without` 2/3 +
  un timeout). Hygiène : `agent_infra_error=0`, `task_invalid=0`, donc aucune
  fuite hors mesh détectée par la garde 0005.
- 2026-07-03 : incr.15 — lecture produit préparée pour la décision du 2026-07-15.
  L'agrégat contextuel exploitable (`0002-feature-resume` + `0005-resume-hors-traces`)
  donne `with` 12/12 vs `without` 4/12, Δ +66.7 points, IC approx. Newcombe
  [14.8 ; 86.2]. Les tokens moyens passent de 88752 (`without`) à 53566 (`with`),
  soit -39.6%. Recommandation du readout : `commit` avec réserves, pas `scale`
  public tant qu'un repo réellement indépendant et/ou un N plus grand ne confirme
  pas le signal.
- 2026-06-30 : création via pilotage `aic-pilot` (pilot `2026-06-30-ze-solution`, item P1).
  Axe directeur « prouver & positionner » retenu. Métrique primaire tranchée = **taux de
  succès de tâche** ; coût tokens = leading indicator. Cadres posés : v1 maintainer-only,
  >=2 repos de référence, N runs. Prochaine étape : concevoir le protocole (suite de tâches,
  grader, choix du runner). Prochaine décision produit : 2026-07-15.
- 2026-07-01 : **incrément 1 — scaffold exécutable livré**. `docs/benchmarks/PROTOCOL.md`
  (métrique, conditions with/without, ≥2 repos dont 1 externe, N, grader objectif, garde-fous),
  `tests/bench/run-bench.sh` (orchestrateur, seam `AGENT_CMD`, mode `--self-check`), tâche
  exemple `0001-example-file` (task.md + check.sh objectif), `tests/bench/README.md`. Self-check
  vérifié : happy-path OK + détection d'une tâche cassée. **Runs réels non exécutés** (action
  mainteneur : clés + coût + non-déterminisme) — le harnais est le livrable, pas des résultats
  fabriqués. Le runner reste `v1 maintainer-only` (non templé). Choix du runner = seam externe
  (tranche la décision « runner ouvert » sans embarquer d'agent).
- 2026-07-02 : **incrément 2 — boucle réelle du runner livrée**. `run-bench.sh` orchestre
  désormais la matrice repos × tâches × conditions × N : copies isolées, condition `without`
  dépouillée, randomisation par seed, prompt sur `stdin` de `$AGENT_CMD`, variables `BENCH_*`
  exposées, grader objectif, agrégation Markdown + TSV + JSONL et logs par cellule. Vérifié par
  `bash -n`, `--self-check`, run d'intégration déterministe sur 2 repos temporaires (4/4 PASS) et
  probe `codex exec` isolé. **Pas de rapport benchmark publiable encore** : la tâche `0001` reste
  une fumée non discriminante ; produire le premier rapport public exige une suite réelle et un
  budget d'agent explicite.
- 2026-07-02 : **incrément 3 — suite discriminante initiale**. Ajout des tâches
  `0002-feature-resume` (retrouver la feature active la plus fraîche depuis `.docs/features`) et
  `0003-handoff-decision` (décider le handoff `product/agent-efficacy-benchmark` →
  `quality/smoke-test` avant modification du smoke). Le runner ne fournit plus le chemin du repo
  source à `$AGENT_CMD`, pour éviter qu'un agent en condition `without` lise le repo original ; les
  métadonnées source restent réservées au grader. Prochaine étape : run agent réel sur repos
  ai_contextisés avec `N` calibré petit, puis rapport publiable.
- 2026-07-02 : **incrément 5 — premier run réel publié**. Run Codex `N=1` sur
  `ai_context` + `ai_debate`, sous-suite portable `0001`/`0002`, seed `42`, timeout 300s. Résultat global :
  `with` 4/4 (100%) vs `without` 2/4 (50%), soit Δ +50 points ; sur `0002-feature-resume` seul :
  `with` 2/2 vs `without` 0/2. Rapport résumé :
  `docs/benchmarks/reports/2026-07-02-codex-n1-portable-summary.md`. Limite : calibrage sans
  significativité (`N=1`) ; coût tokens extrait depuis les logs Codex pour 7/8 cellules
  (timeout sans mesure sur `ai_context/0002/without`) ; artefacts publiés avec références de
  chemins relatives/masquées.
- 2026-07-02 : **incrément 6 — run N=3 invalidé par quota agent**. Un run Codex
  `N=3` sur la même sous-suite portable a atteint la limite d'usage Codex sur deux
  cellules `with` finales (`agent_exit=1`), ce qui invalide le run comme preuve
  benchmark. Signal partiel utile : `ai_debate/0002/without` échoue 3/3 tandis que
  `ai_context/0002/without` passe 2/3 et timeout 1/3, donc la tâche `0002` est
  discriminante sur repo externe mais trop facile sur `ai_context`. Le runner sépare
  maintenant `failure_kind` (`task_fail`, `timeout`, `agent_infra_error`, etc.) et
  sort en non-zéro si une erreur infra agent contamine la matrice. Les artefacts N=3
  invalides ne sont pas publiés.
- 2026-07-02 : **incrément 7 — run N=3 complet et faux positif infra corrigé**.
  Rerun Codex `N=3` sur `ai_context` + worktree propre `ai_debate` à `HEAD`,
  sous-suite portable `0001`/`0002`, seed `42`, timeout 300s. Résultat exploitable
  après correction d'un faux positif : le classifieur `agent_infra_error` ne
  s'applique plus quand `agent_exit=0` et un contenu de repo mentionne simplement
  du `rate limiting`. Signal : global `with` 12/12 vs `without` 9/12 (Δ +25 points).
  Sur `ai_debate/0002-feature-resume`, `with` 3/3 vs `without` 0/3 ; sur
  `ai_context/0002`, `with` 3/3 vs `without` 3/3. Conclusion provisoire :
  la tâche portable prouve l'effet sur repo externe, mais elle ne discrimine pas
  le repo porteur ; il faut renforcer ou spécialiser la suite pour `ai_context`.
- 2026-07-02 : **incrément 4 — isolation runner corrigée après run réel contaminé**. Un
  premier run Codex `N=1` a montré que les copies de travail conservaient encore le harnais,
  les artefacts de benchmark et des skills repo-locales. Le runner exclut maintenant
  `tests/bench/` et `docs/benchmarks/{reports,runs}` de toutes les copies, retire `.agents`
  et `.claude/skills` en condition `without`, et borne chaque cellule via
  `BENCH_TIMEOUT_SECONDS` (`agent_exit=124`). Les artefacts contaminés/partiels ont été
  supprimés avant publication ; prochaine étape : relancer un run propre.
- 2026-07-02 : **incrément 8 — durcissement R4 du runner avant relance N=3**.
  Le runner refuse maintenant les cibles `rm -rf` dangereuses, impose que
  `BENCH_RUN_DIR` reste sous `docs/benchmarks/runs` ou sous le répertoire
  temporaire avec un basename `BENCH_STAMP`, et trie la matrice randomisée avec un
  tie-break déterministe par ordre d'entrée. Le prompt de `0002-feature-resume`
  aligne aussi son départage sur le grader : `scope/id` lexicalement le plus petit,
  pas `id` seul. Le `--self-check` et le test ciblé `0002` couvrent ces régressions
  pour éviter un run N=3 invalide par configuration, ordre instable ou faux échec
  du grader.
- 2026-07-02 : **incrément 9 — R3 : Δ tokens par classe de tâche**. Les tâches
  benchmark peuvent déclarer `task.class` (`trivial`, `contextual`, `handoff` dans
  la suite actuelle). Le runner écrit `task_class` dans le TSV/JSONL, expose
  `BENCH_TASK_CLASS` au grader, et ajoute au rapport Markdown un tableau `Δ tokens
  par classe de tâche` calculé sur la moyenne `with` - `without`. Le `--self-check`
  couvre le cas qui a motivé R3 : surcoût massif sur classe triviale et économie
  sur classe contextuelle, afin qu'un delta global ne masque plus deux réalités
  opposées.
- 2026-07-02 : **incrément 10 — run N=3 enrichi R3 tokens publié**. Rerun Codex
  `N=3`, repos `ai_context` (`789fd76`) + worktree propre `ai_debate` (`d6cdc17`),
  sous-suite portable `0001`/`0002`, seed `42`, timeout 300s, stamp
  `2026-07-02-codex-n3-portable-r3-tokens`. Résultat exploitable sans erreur infra :
  global `with` 12/12 vs `without` 8/12, soit Δ +33.3 points. Le signal externe
  `ai_debate/0002` est répliqué (`with` 3/3, `without` 0/3) et `ai_context/0002`
  devient partiellement discriminant (`with` 3/3, `without` 2/3). Coût tokens par
  classe : `contextual` économise -34848 tokens/run (-37.0%) avec ai_context,
  tandis que `trivial` coûte +10929 tokens/run (+47.7%). Synthèse :
  `docs/benchmarks/reports/2026-07-02-codex-n3-portable-r3-tokens-summary.md`.
- 2026-07-02 : **incrément 11 — IC succès + probe handoff ai_context**. Le runner
  enrichit les rapports avec un IC Wilson 95% par condition et un IC approximatif
  Newcombe sur le Δ `with` - `without`, couverts par `--self-check`. Run
  repo-spécifique `ai_context` sur `0003-handoff-decision`, `N=3`, seed `42`,
  stamp `2026-07-02-codex-n3-ai-context-handoff-ci` : `with` 3/3 vs `without` 2/3,
  Δ +33.3 points avec IC très large [-50.0 ; 79.2]. Lecture : tâche utile mais
  trop suggérée par le prompt pour servir seule de renforcement statistique ;
  concevoir ensuite une tâche ai_context moins devinable sans mesh.
- 2026-07-02 : **incrément 12 — tâche next-handoff moins devinable**. Ajout de
  `0004-next-handoff` : le prompt demande la prochaine passation cross-scope
  encore ouverte pour l'initiative benchmark, mais ne donne ni la cible
  `quality/smoke-test`, ni l'action `brancher run-bench.sh --self-check dans le
  smoke`. Le grader dérive la vérité terrain depuis `progress.resume_hint` de
  `product/agent-efficacy-benchmark` dans le repo source et exige un JSON exact.
  Validation ciblée : syntaxe, cas positif/négatif du grader, `run-bench.sh
  --self-check`, et run d'intégration factice `with` PASS / `without` FAIL.
  Run Codex `N=3` stampé `2026-07-02-codex-n3-ai-context-next-handoff` :
  `with` 2/3 vs `without` 2/3, Δ 0 point, IC très large [-73.1 ; 73.1].
  Lecture : la tâche est techniquement valide mais non discriminante, car la
  condition `without` reconstruit aussi la réponse ; ne pas rerun tel quel.
- 2026-07-24 (pilotage P3, hygiène repo) : `docs/benchmarks/runs/` (15 Mo, 246 fichiers — traces brutes `agent.stderr.log`/`agent.stdout.log`/`check.log` des runs passés) retiré du contrôle de version (`git rm -r --cached` + entrée `.gitignore`) ; conservé intact sur disque, non supprimé. `docs/benchmarks/reports/` (200 Ko, synthèses exploitables) et `PROTOCOL.md` restent versionnés à l'identique. Aucun changement du protocole, du runner ni de la logique de grading.
- 2026-07-24 (pilotage P17, arbitrage utilisateur) : validation par repo tiers indépendant actée en mode **opportuniste** — pas de chantier dédié ; le benchmark sera rejoué le jour où un vrai projet externe (non-mainteneur) se présente. `next_decision_date` re-datée 2026-07-15 → 2026-10-01 (elle était échue de 9 jours sans décision tracée — dette de discipline du product loop, pas un choix) : à cette date, soit un repo tiers s'est présenté et le run a eu lieu, soit on re-date à nouveau explicitement. La réserve « pas de scale public avant preuve indépendante » du 2026-07-03 reste inchangée.
- 2026-10-17 (recadrage de la conclusion, Claude en pilotage) : le rapport d'audit et le résumé précisent la portée du pilote — exercices guidés qui donnent l'emplacement des faits, donc ni découverte ni mémoire mesurées ; échecs causés par les contrôles de fin de travail hors livraison ; rappel du signal de juillet et de sa limite (garde par chaînes exactes, retour adverse Codex). Rapport d'usage réel joint : `docs/benchmarks/preparations/2026-10-17-baseline-usage-reel.md` (215 sessions interactives d'une machine, 94 % des contrôles dans les sessions qui livrent, classement par session). Priorité mainteneur : excellence d'AI Context avant Hermes ; prochaine étape = benchmark de valeur propre.
- 2026-10-17 (stabilisation des tests du banc) : `tests/bench/test_pilot.py` synchronise le processus enfant tardif par un marqueur libéré après la notation, au lieu d'un délai de 0,5 s qui échouait sous la charge de seize tests parallèles ; `tests/unit/test-bench-evidence.sh` remplace ses 44 assertions `[[ … ]]` nues par des assertions explicites qui affichent leur ligne (le piège `ERR` ne s'y déclenche pas avec Bash 3.2).
- 2026-10-17 (preuve de démarrage de l'enfant tardif) : les deux tests d'enfant tardif de `tests/bench/test_pilot.py` partagent une aide qui exige que l'enfant ait démarré pendant la notation, avant la fin des sondes (marqueur publié atomiquement) (sinon ils passaient sans rien prouver), vérifie sa disparition après libération et le tue en nettoyage ; une mutation qui supprime l'arrêt des descendants fait échouer les deux tests. `tests/unit/test-bench-evidence.sh` note la dernière commande en échec, fonctions comprises (`set -E`), et ne l'affiche à la sortie que si le script échoue : les échecs attendus restent muets, un échec du lanceur sur un appel censé réussir donne un seul message avec code et commande (vérifié par mutation).
- 2026-10-18 (mesure gratuite de la valeur réelle) : `tests/bench/sources_usage.py`, source-only et en lecture seule, compte dans les transcripts Claude Code et les rollouts Codex de la machine les réponses qui portent une ligne « Sources : », et parmi elles celles qui citent une fiche, du code, une commande ou seulement du code. Sortie en agrégats uniquement (aucun contenu de transcript). Les relevés figurent au journal, sessions de développeurs et exécutions automatiques séparées (revue Codex : les revues adverses automatisées gonflaient le compte Codex). Test `tests/unit/test-sources-usage.sh`. Écriture déléguée à Sonnet, vérifications refaites en session.
- 2026-10-17 (cadrage du benchmark de valeur propre) : `docs/benchmarks/preparations/2026-10-17-valeur-propre-cadrage.md` — familles retrouver, reprendre, garder vrai, coût et vraies tâches ; égalité d'information sous forme naturelle (faits présents dans les deux conditions, indexés seulement avec AI Context) ; trois conditions dont une allégée ; 192 cellules en première phase (environ 2,5 à 8,1 millions de tokens) ; critères de décision fixés avant exécution ; lancement soumis au budget du mainteneur.
- 2026-11-24 (analyseur de coût du banc) : `tests/bench/cost_analysis.py`, source-only et en lecture
  seule, lit un paquet de preuves (`results.tsv` et journaux `agent.stderr.log`) et compare deux versions
  d'un dépôt passées dans le même lancement : durée, jetons, commandes avant et après la première écriture
  de `BENCH_RESULT.json`, lancements de scripts (découpage façon shell, guillemets respectés), Wilson et
  Newcombe pour la réussite, rééchantillonnage stratifié par exercice pour les écarts. Premier usage : la
  mesure du lot 4 de `quality/allegement-regles-fin-de-tache` (rapport
  `docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md`). **Décision de capacité
  (règle `utility-reuse`, exception outil de maintenance non distribué)** : recherches
  `rg -i "wilson|newcombe|bootstrap|percentile"` et `rg "zsh -c|agent.stderr|tokens used"` sur
  `tests/bench` et `.ai/scripts` ; candidats : les calculs Wilson et Newcombe de `run-bench.sh`
  (awk, rapport automatique, écart de réussite par soustraction des bornes), `evidence.py` (scellement et
  vérification, sans lecture des journaux), `analyse-20261123.py` (privé, non versionné, sans comptage de
  commandes). Choix : créer, car aucun candidat ne lit les journaux d'agent ni ne rééchantillonne, et le
  calcul awk du runner n'est pas appelable depuis Python ; racine `tests/bench` (environnement
  `bench-python` de `.ai/project/utility-roots.json`). Le runner copie ce module avec les autres `*.py`
  du banc dans les entrées scellées de chaque campagne (`support.tsv`), sans l'appeler. Test
  `tests/unit/test-bench-cost-analysis.sh`. Un second usage, ou sa distribution, rendrait une fiche de
  capacité obligatoire.
