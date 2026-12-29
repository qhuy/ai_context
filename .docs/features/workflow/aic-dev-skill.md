---
id: aic-dev-skill
scope: workflow
title: Skill aic-dev — développement autonome d'une fiche cadrée jusqu'à la PR, revue par débat
status: active
type: workflow
description: "Un go sur une proposition de lot dont la ligne Exécution vaut aic-dev lance, sans arrêt humain, plan, implémentation, gate, revue adverse ou débat AI Debate si le cockpit est disponible, et ouverture de PR ; une liste fermée de cas rend la main sans commit ni push, par un dossier de décision conservé avec le travail dans le worktree."
depends_on:
  - workflow/dev-plan-skill
  - workflow/intentional-skills
  - quality/review-evidence-gate
  - core/aic-review-adverse-ai
  - workflow/agent-behavior
  - core/aic-shell-repo-code-presence
touches:
  - .ai/workflows/dev.md
  - template/.ai/workflows/dev.md.jinja
  - .ai/workflows/dev-annexe.md
  - template/.ai/workflows/dev-annexe.md.jinja
  - .ai/scripts/aic-dev-probe.sh
  - template/.ai/scripts/aic-dev-probe.sh.jinja
  - .ai/scripts/aic-dev-debate-loop.sh
  - template/.ai/scripts/aic-dev-debate-loop.sh.jinja
  - .ai/scripts/aic-dev-export-evidence.sh
  - template/.ai/scripts/aic-dev-export-evidence.sh.jinja
  - .claude/skills/aic-dev/**
  - .agents/skills/aic-dev/**
  - template/.claude/skills/aic-dev/**
  - template/.agents/skills/aic-dev/**
  - tests/unit/test-debate-config.sh
  - tests/unit/test-aic-dev-workflow-contract.sh
  - tests/unit/test-aic-dev-probe.sh
  - tests/unit/test-aic-dev-debate-loop.sh
  - tests/unit/test-aic-dev-export-evidence.sh
  - docs/variables.md
  - MIGRATION.md
touches_shared:
  - CHANGELOG.md
  - .ai/scripts/adverse-review.sh
  - template/.ai/scripts/adverse-review.sh.jinja
  - .ai/scripts/check-review-evidence.sh
  - template/.ai/scripts/check-review-evidence.sh.jinja
  - tests/unit/test-adverse-review.sh
  - tests/unit/test-check-review-evidence.sh
  - .ai/quality/QUALITY_GATE.md
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .ai/review/application-review.md
  - template/.ai/review/application-review.md.jinja
  - .ai/workflows/subagent-contract.md
  - template/.ai/workflows/subagent-contract.md.jinja
  - .ai/scripts/check-baseline-regression.sh
  - template/.ai/scripts/check-baseline-regression.sh.jinja
  - .ai/scripts/check-feature-freshness.sh
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - .ai/.gitignore
  - template/.ai/.gitignore
  - tests/unit/test-check-baseline-regression.sh
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-check-review-evidence.sh
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-pre-turn-reminder-compact.sh
  - template/GLOSSARY.md.jinja
  - docs/getting-started.md
  - docs/upgrading.md
  - docs/veille/WATCH_PROMPT.md
  - .ai/agent/initiative-contract.md
  - template/.ai/agent/initiative-contract.md.jinja
  - .ai/scripts/pre-turn-reminder.sh
  - template/.ai/scripts/pre-turn-reminder.sh.jinja
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - tests/smoke-test.sh
  - tests/unit/test-surface-manifest.sh
  - README.md
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - copier.yml
  - GLOSSARY.md
  - PROJECT_STATE.md
keywords:
  - lancer un développement autonome jusqu'à la PR
  - un go sur une proposition de lot déclenche aic-dev
  - revue par débat Claude Codex arbitrée par une grille
  - quand le développement autonome rend la main
  - jamais de merge automatique
external_refs:
  cadrage_reference: "bob-cadrage .docs/features/workflow/dev-autonome-revue-par-debat.md (grille A–D, liste D, contrat de PR)"
  cockpit: "ai_debate : architecture/arbitrage-automatique-par-grille, orchestrateur-reprise-agent-indisponible, contrat-cli-appelant-autonome (ai-debate-contract 1)"
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: true
progress:
  phase: review
  step: "correctif du 2026-10-09 testé (export sha256, anciennes clés refusées tôt, repli auteur qualifié) ; PR ouverte, merge humain"
  blockers: []
  resume_hint: "relire la PR fix/aic-dev-export-legacy-repli puis fusionner ; suites ouvertes listées au worklog du 2026-10-09"
  updated: 2026-10-09
---

# Skill aic-dev — développement autonome d'une fiche cadrée jusqu'à la PR

## Résumé

`aic-dev` enchaîne, sans arrêt humain, les procédures qui existent déjà : `dev-plan`, implémentation,
quality gate (avec le plancher `quality/review-evidence-gate`), revue adverse ou débat AI Debate arbitrée
par la grille de décision quand un cockpit est disponible, puis commit, push et ouverture de PR sur une branche dédiée. Il se déclenche par
un `go` sur une proposition de lot dont la ligne `Exécution :` vaut `aic-dev`. Une liste fermée de cas
(D) arrête le run proprement : ni commit, ni push, ni PR ; le travail reste dans le worktree, un
dossier de décision est écrit dans `decision-requise.md`, fiche en `progress.blockers`. Jamais de merge. La conversation libre reste le mode par défaut hors lot cadré.

## Objectif

Réduire le temps d'administration humain (un `go` par lot, une PR à relire), rendre non sautables les
étapes qui font la fiabilité (revue indépendante, non-régression, preuve), et poser chaque question humaine
avec son contexte et ses preuves à un seul endroit.

## Périmètre

### Inclus

- Procédure `.ai/workflows/dev.md` (source `template/…jinja`) et skills miroirs
  `{template/,}.{claude,agents}/skills/aic-dev/` (wrapper mince vers la procédure).
- Route `aic.sh dev` (orientation et préconditions, comme `dev-plan`).
- Ligne `Exécution :` obligatoire dans toute proposition de lancement de lot
  (`.ai/agent/initiative-contract.md`) et sens du `go` qui la valide.
- Nudge du reminder quand une fiche cadrée existe (sans dépasser le budget).
- Configuration du cockpit AI Debate : clé `debate.cockpit_path` (`.ai/project/config.yml` prioritaire)
  ou `AI_CONTEXT_DEBATE_COCKPIT` ; arguments d'agent `debate.codex_args` / `debate.claude_args`.
- Comptes « 10 skills / routes » portés à 11.

### Hors périmètre

- Le moteur de débat (dépôt `ai_debate`, contrat `ai-debate-contract 1`).
- L'ouverture de PR elle-même : laissée au mécanisme du projet (le template ne suppose pas `gh`).
- BOB V2 / TFVC (ni branche ni PR) : `aic-dev` y refuse et propose la session.
- Le merge, toujours humain.

## Invariants

- Jamais de merge, jamais de push sur la branche d'intégration, jamais d'auto-complete.
- Un `go` n'est jamais détecté lexicalement : il valide la proposition qui le précède, mode compris.
- Un agent sondé suffit à tout le run ; le second fournisseur améliore la revue
  mais son absence n'est ni un repli en session ni un cas D. Aucun agent
  disponible arrête le run avec les remédiations exactes.
- La gate et le plancher commun sont les mêmes qu'en conversation ; `aic-ship` reste la porte du GO.
- L'issue du débat se lit par `ai-debate status <id> --json` (`outcome`), jamais par le code de retour.
- Les décisions de la liste D ne sont jamais prises par un agent.
- En cas D, rien n'est commité ni poussé, aucune PR n'est ouverte et aucun fichier suivi du dépôt n'est modifié
  par l'arrêt : le travail reste dans le worktree, le dossier de décision et l'état de blocage vivent hors du
  dépôt (`<worktree>.run.d/`).

## Décisions

- **Contrat inversé, dépendance optionnelle** : jusqu'ici « ai_context ne connaît pas AI Debate »
  (`workflow/aic-frame-external-reference`). `aic-dev` l'utilise par sa seule surface CLI versionnée
  (`contract-version`, `new`, `run`, `status --json`, `arbitrate`), désignée par configuration. Absent ou incompatible : sonde directe des tables `debate.review_<niveau>` puis revue adverse. Les arguments historiques opaques exigent un cockpit compatible ; sans table explicite, la sonde refuse avec remédiation. L'absence du second fournisseur n'est pas un repli.
- **Deux dépôts séparés** (décision du 2026-10-04, challenge Codex « d'accord avec amendements ») :
  frontières sources / distribution / exécution / données documentées ici ; le cockpit garde les
  discussions, le dépôt cible garde fiches, preuves et PR.
- **Preuve de revue = export du débat** : à `consensus_auto`, la section `## Décision automatique` et les
  scores sont copiés dans `<docs_root>/features/<scope>/<id>/review/` avec l'en-tête de
  `quality/review-evidence-gate` (`reviewer: debate`, `source: ai-debate <id>`), puis `aic-ship` décide.
- **Confirmations amendées pour ce mode seulement** : un `go` sur `Exécution : aic-dev` vaut accord pour
  commit, push et PR **de ce run** ; jamais pour un merge ; tout autre usage garde la confirmation.
- **Grille et liste D** : portées par le cockpit (`.ai-debate/grids/v<N>.md`, `debate.grid_version`, défaut 3
  depuis la révision du 2026-10-04 ; 2 depuis le dogfood auparavant) ; la procédure les cite, ne les recopie pas.

- **Configuration project-owned, primitive commune** : `project_config_scalar <section> <clé> [VAR] [racine]` dans `_lib.sh` (variable d'environnement si définie, même vide ; puis `.ai/project/config.yml` ; puis `.ai/config.yml`) et `debate_max_turns` (défaut 10). Une variable **définie mais vide** désactive la clé : opt-out de session du cockpit et du nudge, sans éditer de fichier. Les clés `debate.cockpit_path`, `debate.codex_args`, `debate.claude_args`, `debate.max_turns` et `delivery.pr_create_cmd` sont lues par cette primitive ; aucun chemin personnel dans le template, garanti pour tout le dépôt par `check-text-hygiene.sh` (`quality/ci-guard`). *Recherche de réutilisation* (`.ai/rules/utility-reuse.md`) : `features-search.sh` (« lire une clé de configuration project-owned avec surcharge par variable d'environnement », « ouvrir une pull request hébergeur commande ») sans candidat ; lecture de `_lib.sh` (`_read_yaml_scalar`, `read_config` qui exige `yq`) et de `check-baseline-regression.sh` (précédence `quality.full_test_cmd`, recopiée en ligne). **Réutilisé** : `_read_yaml_scalar`. **Créé** : la chaîne de précédence en un seul point (trois appelants : `aic.sh dev`, le reminder, la procédure) ; `check-baseline-regression.sh` garde sa copie locale (hors périmètre, à rapprocher plus tard).
- **Revue sur l'index, pas sur une plage** : le delta relu est l'index du worktree (`delta-fingerprint.sh --staged`), car `aic-ship` vérifie la preuve sur `--staged` et le commit vient après la revue. Les agents du cockpit lisent sans `git` : le diff complet (plafonné à 120 000 octets) est donc joint dans `--context-file`, `--base`/`--head` ne décrivant que les commits déjà faits sur la branche.
- **Une ronde de correction par run** (décision d'implémentation, à confirmer au dogfood) : un défaut de code prouvé, dans le périmètre de la fiche, sans choix produit ni contrat à changer, se corrige ; une seconde correction demandée est un cas D. La fiche cadrée ne disait pas comment traiter un constat accepté qui oblige à modifier le delta relu. **Révisé le 2026-10-05** (décision 16 du cadrage bob-cadrage) : après un renvoi du juge, la ronde reste dans la même discussion (voir « Révision du 2026-10-05 ») ; une nouvelle discussion ne reste que pour une correction demandée après la clôture du débat.
- **Issues du débat** : `consensus_auto` mène à la preuve après les contrôles du contrat. `agent_unavailable` déclenche une nouvelle sonde : un agent restant fait une revue adverse en contexte neuf, marquée « revue non croisée » ; aucun agent devient le cas D. Les autres issues gardent leur traitement borné.
- **Ouverture de PR** : variables d'environnement `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE` passées à `delivery.pr_create_cmd` (jamais de substitution dans la commande, donc pas d'injection par un titre). Sans commande : branche poussée, fichier de description `<repo>.worktrees/aic-<scope>-<id>.pr.md`, action humaine nommée ; `gh` n'est jamais supposé.
- **Cas D sans commit ni PR brouillon** (décision du lead après revue croisée, 2026-10-04) : le cadrage de référence prévoyait une PR brouillon ; elle est remplacée par `decision-requise.md` dans le dossier de support de la fiche, travail conservé dans le worktree (index conservé). Motif : un commit de sauvegarde ferait un delta déjà commité que la reprise ne saurait pas relire en entier. La base est figée au départ ; `--resume` refuse (cas D « reprise impossible ») tout commit fait depuis, restage tout et recalcule l'empreinte sur l'ensemble du changement.
- **Contrôles du diff joint** : au-delà de 120 000 octets, cas D (pas de résumé de repli : une revue sans le diff complet ne vaut pas revue) ; scan des lignes ajoutées et supprimées avec la famille de motifs du cockpit (`Bearer`/`Basic`, `sk-`/`pk-`/`rk-`, `gh[pousr]_`, JWT, clé: valeur), commande `grep -E` donnée dans la procédure et testée ; motif volontairement large, un faux positif est un cas D levé par l'humain à la reprise.
- **Décision automatique jamais réécrite** : une contradiction entre l'issue et le texte copié en preuve est un cas D, pas une reformulation.
- **Absent ≠ explicitement vide** : `project_config_has` distingue clé absente et clé définie vide ; vide explicite ⇒ option passée vide au cockpit (opt-out de ses variables `AI_DEBATE_*_ARGS`). Le premier fichier de config qui déclare une clé l'emporte, vide compris.
- **Précondition ajoutée** : la fiche doit exister dans la base d'intégration (`git cat-file -e`). Le repli à un agent est maintenant le défaut ; l'ancien `--degraded-review=allow` n'a plus de raison d'être et reste non accepté.

- **Décision 19 du cadrage bob-cadrage (2026-10-05)** : un agent est le cas général, deux agents un luxe. `debate.review_trivial|standard|risky` ordonne des triples `agent|modèle|effort`; la sonde appelle chaque candidat et retient le premier qui répond, tout en gardant le premier modèle disponible de l'autre fournisseur pour une revue croisée. Sans second fournisseur, le même agent est rappelé sans historique et preuve/PR portent « revue non croisée ». Les anciennes clés `debate.codex_args` / `debate.claude_args` restent actives avec un cockpit compatible quand la table du niveau est absente ; sans cockpit compatible, une table explicite est requise car ces arguments sont opaques. Seul aucun agent disponible est un cas D.
- **Sonde sans cockpit (2026-10-06)** : un cockpit absent ou dont `bin/ai-debate` est introuvable n'est plus une précondition fausse. La sonde réutilise la primitive CLI en lecture seule d'`adverse-review.sh` (`codex exec` avec stdin fermé, sandbox lecture seule, modèle et effort ; `claude -p` avec modèle, effort, mode plan et hooks neutralisés), attend une réponse minimale pendant au plus 120 secondes et refuse erreur, vide, `not supported` ou 401. Pour `risky`, le débat reste prioritaire quand le cockpit et les deux fournisseurs répondent ; sans cockpit, la preuve adverse porte `crossed: yes` ou « revue non croisée ». **Recherche de réutilisation** : la recherche Feature Mesh par intention n'a donné aucun candidat ; `features-for-path.sh` rattache la sonde à cette fiche et l'appel CLI à `core/aic-review-adverse-ai`. Choix **étendre** `_lib.sh` avec `invoke_readonly_agent` et `run_supervised`, puis les réutiliser dans les deux scripts, sans nouvelle racine ni dépendance.
- **P1 rappel qualifié, HANDOFF autorisé vers `core/aic-review-adverse-ai` (2026-10-06)** : `reviewer=` reste le triple de l'agent essayé en premier ; le triple du fournisseur auteur est extrait séparément de `available=` et transmis par `--author-model/--author-effort`. Le script partagé de la fiche core consomme ces options sur tous les rappels auteur. Une option absente garde le contrat historique ; modèle et effort d'un fournisseur ne sont jamais réutilisés pour l'autre.
- **P1 progression d'un tour (2026-10-06)** : lecture du schéma réel `ai_debate` après son `.ai/index.md`. `iteration` compte les tours joués et `last_turn_id` nomme le dernier tour agent ; le renvoi exige que les deux progressent. Une issue terminale de `status --json` reste souveraine même après un code non nul de `run`, notamment quand aucun nouveau tour n'est requis pour représenter l'issue.
- **P2 état de boucle et export atomique (2026-10-06)** : la boucle refuse un fichier d'état dont le parent manque, qui est illisible ou non inscriptible avant le premier tour, puis propage chaque échec d'écriture avec le nombre de tours joués. L'export prévalide les deux destinations, y compris les chemins ignorés et les entrées présentes seulement dans l'index ; après une mutation, il restaure uniquement les entrées d'index ciblées et supprime uniquement les fichiers qu'il a créés. Un ajout utilisateur sans rapport est conservé.
- **P2 orientation indépendante du cockpit (2026-10-06), HANDOFF vers `core/aic-surface-canonical`** : `aic.sh dev` affiche la santé du cockpit sans en faire une condition de l'orientation. La sonde n'utilise un cockpit exécutable qu'après lecture exacte de `ai-debate-contract 1`; sinon elle réutilise l'appel direct en lecture seule. Le contrat, la grille et le plafond ne deviennent bloquants que lorsque le chemin débat `risky` est effectivement retenu.
- **P2 issue `risky` selon le chemin réellement lancé (2026-10-06)** : les contrôles de statut et `consensus_auto` s'appliquent seulement au débat. Une revue adverse `risky` en `go|go avec réserves` exporte sa preuve seule ; `blocked` consomme l'unique ronde par une nouvelle passe adverse après gate, non-régression, restaging, niveau et sonde, sans discussion ni `add-context`.
- **Route `aic.sh dev`** : classée `stable` (11 routes), lecture seule, code 0 ; seule commande externe lancée : `ai-debate contract-version`. Elle ne vérifie ni la fiche ni la sonde (propres à chaque run).
- **Allègement du workflow sans perte de règle** : `dev.md` conserve le parcours nominal et route les chemins conditionnels vers `dev-annexe.md`. L'annexe porte une table atomique de conservation et de déplacement de toutes les règles de l'ancienne version. La sonde, la boucle tour par tour et l'export des preuves deviennent trois commandes testables ; le workflow ne recopie plus leurs blocs bash.
- **Recherche de réutilisation pour les trois scripts** (`.ai/rules/utility-reuse.md`) : `features-search.sh` sur « sonde agents ai-debate probe-only bash », « boucle débat tour par tour status json » et « export preuve revue discussion ai-debate » n'a trouvé aucun fournisseur ; `docs-search.sh` n'a trouvé que cette fiche et son worklog pour la sonde et la boucle, rien pour l'export ; `rg` ciblé dans `.ai/scripts`, `template/.ai/scripts` et `tests/unit` n'a trouvé aucune implémentation réutilisable. Choix **créer** sous la racine canonique `aic-shell` (`.ai/project/utility-roots.json` → `.ai/scripts`) tout en réutilisant `project_config_scalar`, `project_config_has`, `debate_max_turns`, `debate_timeout_seconds` et `AI_CONTEXT_FEATURES_DIR` de `_lib.sh`. Les miroirs Jinja restent de distribution, jamais une seconde implémentation.

## Comportement attendu

### Correctif du 2026-10-09 — export réel, anciennes clés refusées tôt, repli auteur qualifié

- **Export de preuve.** `aic-dev-export-evidence.sh --fingerprint` attend la sortie de `delta-fingerprint.sh` telle quelle (`sha256:<hex>`, valeur de l'en-tête `delta:` écrit par `adverse-review.sh`). Un hexadécimal nu est normalisé en `sha256:<hex>` des deux côtés avant comparaison ; tout autre préfixe est une erreur d'usage (code 2). La valeur `delta:` est lue en entier (le séparateur `: ` ne coupe plus au deux-points de `sha256:`) et la destination est nommée par les 8 premiers caractères hexadécimaux.
- **Anciennes clés seules.** `debate.codex_args` / `debate.claude_args` sans `debate.review_<niveau>` ne qualifient aucun modèle pour la revue adverse. La sonde les refuse en code 40 dès la précondition, avec ou sans cockpit et avec ou sans `--for-adverse` (conservé, désormais équivalent), remédiation « `configurer debate.review_<niveau>` ». `aic.sh dev` nomme les tables manquantes et propose `en session`. Il n'existe plus de sélection `legacy` ; `aic-dev-debate-loop.sh` refuse `legacy` en modèle comme en effort (code 2), avant tout appel au cockpit. Remplace le correctif du 2026-10-07 ci-dessous, qui ne refusait qu'au moment de la revue adverse, après l'implémentation.
- **Repli auteur qualifié.** `adverse-review.sh` appelé avec `--model` (mode qualifié d'aic-dev) refuse de replier vers l'auteur sans `--author-model` : `ADVERSE_REVIEW: fallback reason=modele-auteur-absent`, aucun appel, aucune preuve, cas D côté aic-dev. L'usage historique sans `--model` (`application-review.md`) garde le modèle par défaut de la CLI. La preuve porte `model:` (`cli-default` si aucun) et `effort:` effectivement utilisés ; `check-review-evidence.sh` les tolère.

### Correctif du 2026-10-07 — qualification du repli historique (remplacé le 2026-10-09)

Une sélection `legacy` ne qualifie pas un modèle utilisable par la revue adverse : ses arguments opaques appartiennent au cockpit. Avant tout appel adverse, y compris grille/plafond invalides, un seul fournisseur et perte d’un fournisseur après débat, resonder avec `aic-dev-probe.sh --for-adverse`. Sans table explicite `debate.review_<niveau>`, cette option refuse en code 40 avec remédiation et ne lance aucune sonde d’agent. Après configuration, elle sonde les triples explicites et la revue transmet les mêmes modèles/efforts. Une configuration modifiant le delta impose de reprendre empreinte et gate. Les appels historiques sans cette option restent compatibles avec le débat dans un cockpit valide.

Recherche de réutilisation : Feature Mesh « aic-dev sonde » et « sonde candidats explicites arguments historiques revue adverse », puis recherche documentaire de « legacy ». Lecture de `.ai/scripts/aic-dev-probe.sh`, des primitives `project_config_has`, `debate_review_candidates` et `invoke_readonly_agent` dans `_lib.sh`. Choix : **étendre** la sonde existante dans la racine canonique `.ai/scripts`, sans helper ni parseur d’arguments opaques. Le miroir de distribution reste identique. Validation : cockpit au contrat 1 et deux fournisseurs sondés, puis grille absente ou plafond invalide ; refus explicite sans appel CLI ni nouvelle sonde historique, puis reprise avec un modèle déclaré. Les niveaux standard/trivial sont aussi couverts.

### Révision du 2026-10-05 — plafond par discussion, ronde de correction dans la même discussion

Décision 16 du cadrage bob-cadrage `workflow/dev-autonome-revue-par-debat` (« budget de tours par
discussion, pas par correction ») : un correctif de trois lignes classé `risky` avait coûté cinq débats, le
plafond fixe de cinq itérations forçant une nouvelle discussion à chaque ronde. Contrat du cockpit lu dans
`ai_debate` (`.ai-debate/workflow.md`, `bin/ai-debate new|add-context|status --help`,
`tests/test_iteration_budget.py`, `tests/test_deposit.py`, PR qhuy/ai_debate#7) :

- **Plafond par discussion.** Clé `debate.max_iterations` (défaut 8 : parcours nominal de cinq tours plus
  une ronde de correction de trois tours), lue par `debate_max_iterations` (`_lib.sh`) et passée à
  `ai-debate new --max-iterations`. Entier de 5 à 9999 ; une valeur illisible (non entière, inférieure à 5,
  zéro initial, vide) est une erreur, jamais le défaut : code 1 et raison sur stderr, `aic.sh dev`
  l'affiche (« ATTENTION ») sans bloquer l'orientation. Si le chemin débat `risky` est ensuite choisi, le run
  se replie sur la revue adverse avec des triples qualifiés ; des anciennes clés sans table explicite sont refusées dès la sonde (2026-10-09). Aucune commande `new` n'est lancée avec un plafond illisible.
- **Débat tour par tour.** `run` ne s'arrête pas de lui-même au renvoi du juge (`lib/ai_debate/runtime.py`,
  boucle d'`execute_run`) : il lancerait le tour producteur, en lecture seule, incapable de corriger. L'étape
  5.3 joue donc un tour par `run --max-turns 1`, lit `status --json` après chacun et s'arrête au renvoi du
  juge (tour joué sous `awaiting_judge`, issue suivante `in_progress` avec `next_agent` = l'auteur).
  `debate.max_turns` reste le budget par run de cette boucle.
- **Ronde de correction dans la même discussion.** Au renvoi du juge : correction dans le worktree, gate et
  non-régression rejouées, nouvelle empreinte, puis
  `ai-debate add-context <id> --context-file context-ronde-2.md` (quatre blocs de `context.md` rejoués sur le delta corrigé, empreinte en tête, mêmes
  contrôles de taille et de secrets), sortie `CONTEXT: id=<id> before_turn=<k> path=…`, et relance de la
  boucle avec l'auteur. Un refus du dépôt (code 2) est un cas D `error`, jamais une nouvelle discussion. Une
  seconde ronde reste le cas D « ronde de correction épuisée ». Une correction demandée après la clôture
  (`consensus_auto`, `NO-GO` d'`aic-ship`) ouvre une nouvelle discussion seulement si le chemin initial
  était un débat ; après une revue adverse, elle relance une passe adverse neuve.
- **Plafond atteint** (`status --json` : `iteration` égal à `max_iterations`, issue `human_required` avec
  `stop_reason` « plafond d'iterations atteint ») : cas D « budget de tours épuisé ».
- **Fichier d'état et reprise.** `round` (0 puis 1), `discussion` inchangée pendant la ronde,
  `deposit_before_turn`, `fingerprint` du delta corrigé écrit seulement après un dépôt réussi
  (`pending_fingerprint` entre-temps), `prev_outcome` ; la reprise relance la boucle sur la même discussion,
  `round=` conservé, avec le premier agent qu'elle désigne (`FIRST_AGENT`, jamais remplacé par l'auteur) ;
  un `pending_fingerprint` présent fait terminer le dépôt avant tout tour.
- **Preuve exportée après `add-context`.** La discussion exportée porte les deux dépôts dans sa section
  `## Contexte` ; son frontmatter (écrit par `new`) n'a pas de champ `delta:`, donc `check-review-evidence.sh`
  l'ignore (`header_field` ne lit que l'en-tête) ; seule `proof.md` lie la revue à l'empreinte du delta
  corrigé, et cite la ligne `CONTEXT:` du dépôt.
- **Exception « fiches ignorées » de `--reuse` nommée** dans `dev.md` (étape 4), le workflow d'`aic-ship`
  (étape 5) et l'aide de `check-baseline-regression.sh` : dossier des fiches ignoré par git ⇒ ni
  mémorisation ni réutilisation, la suite tourne à chaque appel, jamais de `reused=` (comportement livré en
  v1.9.1, testé par `test-check-baseline-regression.sh`). L'aide du script s'affiche désormais jusqu'à la fin
  de l'en-tête (elle était coupée à la ligne 50).

### Révision du 2026-10-04 (soir) — préconditions, cas D, conventions, tests dérivés

Décisions 13 à 17 du cadrage bob-cadrage `workflow/dev-autonome-revue-par-debat` :

- **Non-régression configurée ou pas d'autonomie.** Sur un dépôt qui contient du code, sans
  `quality.full_test_cmd`, la proposition dit `Exécution : en session (raison : commande de suite
  complète absente)` (précondition 8, vérifiée par `check-baseline-regression.sh --plan` et affichée par
  `aic.sh dev`, ligne « non-régression ») ; en cours de run, `BASELINE: skipped` y est un cas D. Un dépôt
  documentaire garde le comportement antérieur (`skipped` noté dans la PR).
- **Deux cas D** : dépendance ou paquet nouveau que la fiche ne prévoit pas ; ronde de correction
  épuisée ou échecs répétés (une seule ronde de correction par run, gate encore rouge après correction).
  La liste D nomme aussi la non-régression non vérifiable sur un dépôt de code.
- **Référentiel de conventions** : au plan, les règles techno présentes (`.ai/rules/back.md`, `front.md`,
  `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md`) sont lues et leur liste notée
  (`conventions=` du fichier d'état) ; `question.md` la nomme et demande au producteur, au reviewer et au
  juge de lire ces mêmes fichiers (B9). Des chemins seulement, rien n'est recopié.
- **Tests dérivés de la fiche avant le code** : à l'étape 3, `Comportement attendu` et `Validation`
  deviennent des tests, rouges avant l'implémentation quand la techno le permet ; la table de couverture
  (comportement → test, ou « non couvert : raison ») est jointe à `context.md` comme déclaration du
  producteur, sur laquelle s'appuie A6.2.
- **Capacité** : la détection du code est `repo_code_presence` (`core/aic-shell-repo-code-presence`,
  recherche de réutilisation consignée là).
- **Grille v3 par défaut** (`debate.grid_version`) : la grille du cockpit qui porte cette liste D et le
  plafond d'itérations par discussion au lieu de « cinq tours ».

Proposition de lancement :

```text
Lancement : bobv3/admin-selecteur-affiche-guid — libellés des sélecteurs admin
Dépôt     : fxp.accesscontrol · branche aic/bobv3-admin-selecteur-affiche-guid depuis main
Exécution : aic-dev (autonome → PR)
            fiche stricte ✓ · scope unique ✓ · sonde : au moins un candidat ✓ · cas D connus : aucun
Sortie    : 1 PR, jamais mergée par le skill · débat borné à N tours
```

Run : worktree et branche ; `dev-plan` ; implémentation et tests ; gate et plancher (non-régression
base/branche) ; `ai-debate new` (source = worktree, base et head, `arbitration: auto`, grille 1) ; `run`
avec arguments d'agent configurés ; `status --json` ; selon `outcome` : `consensus_auto` ⇒ export de la
preuve, `aic-ship`, commit, push, PR ; `human_required` / `blocked` / `in_progress`
(budget épuisé) ⇒ arrêt en cas D : rien n'est commité ni poussé, le travail reste dans le worktree
(index conservé), le dossier de décision est écrit dans
`<docs_root>/features/<scope>/<id>/decision-requise.md` et le rapport de fin de run nomme ce fichier ;
relance par `/aic-dev --resume`, qui vérifie qu'aucun commit n'a été fait depuis la base figée, restage
tout le travail et recalcule l'empreinte sur l'ensemble du changement.

Avant `ai-debate new`, le diff est contrôlé : plus de 120 000 octets ⇒ cas D « lot trop volumineux » (pas
de résumé de repli) ; une correspondance de secret (lignes ajoutées et supprimées) ⇒ cas D « secret dans le
delta », rien n'est transmis au cockpit. Un verdict contradictoire entre l'issue et le texte de la décision
automatique est un cas D : le texte n'est jamais réécrit.

### Correctifs du dogfood (2026-10-04, 29 écarts du premier run réel)

Décisions du lead, appliquées à `dev.md` et à l'outillage :

- **Délai par tour** : `debate.timeout_seconds` (défaut 900, `AI_CONTEXT_DEBATE_TIMEOUT`) passé à tout `run`
  (`--timeout-seconds`) ; la sonde ne mesure pas un vrai tour (le défaut du cockpit, 120 s, a été dépassé quatre
  fois par Codex). `debate.max_turns` est un budget **par run** ; la règle des cinq itérations du cockpit
  s'applique en plus. `debate_timeout_seconds` et `debate_grid_version` (défaut 2, `AI_CONTEXT_DEBATE_GRID_VERSION`)
  dans `_lib.sh`, affichés par `aic.sh dev`.
- **`agent_unavailable` révisé par la décision 19** : nouvelle sonde ; un agent restant relit seul en contexte neuf, aucun agent seulement devient cas D.
- **Cas D hors du dépôt** : le dossier `decision-requise.md` et l'état de blocage s'écrivent dans
  `<worktree>.run.d/` ; la fiche n'est pas modifiée ; l'empreinte reste identique et la reprise continue la même
  discussion. Remplace `progress.blockers`/`resume_hint` et l'entrée de worklog du cas D. Contrepartie : `aic-status`
  ne voit pas le blocage (dit dans le rapport de fin de run).
- **Reprise** : après `agent_unavailable`, sonder puis reprendre à deux ou relire avec l'agent restant ; après `human_required`,
  `ai-debate arbitrate <id> --decision … --next <agent>` (garde les tours) plutôt qu'une nouvelle discussion.
- **Plan et préparation** : `features-for-path.sh <chemin> --with-docs` sur chaque chemin des `touches` et lecture
  des Invariants des fiches voisines ; index OKF régénérés avant l'empreinte si une fiche change de statut ;
  préconditions de fiche vérifiées dans un worktree jetable depuis `origin/<base>` ; `--no-track` à la création de
  la branche ; texte de la précondition `--strict` corrigé (sections selon `doc.level`).
- **Gate** : stager puis `check-feature-freshness.sh --staged --strict` (comme le commit) ; gate rejouée quand la
  fiche change ; une correction qui ne touche que des worklogs s'applique sans nouvelle revue.
- **Contexte du débat** : l'orchestrateur joint toujours la sortie brute de la gate et le résultat de
  `check-baseline-regression.sh` (base rejouée seulement si la branche est rouge), dans le format imposé « Sortie
  jointe par l'orchestrateur » (commande, code de sortie, sortie brute) que la grille v2 reconnaît comme
  « Prouvé » ; la question dit aux relecteurs de ne pas les rejouer.
- **Ronde de preuve** : une preuve que l'auteur peut produire sans toucher au delta est produite, jointe
  (`arbitrate`) et le `run` relancé une fois ; ensuite seulement cas D.
- **Preuve** : en-tête aligné sur `check-review-evidence.sh` (six champs + `level:`, `mode:` toléré non prescrit). Après débat, la discussion complète est aussi exportée dans `review/discussion-<id>.md` (`.md` à profondeur exacte : exclue de l'empreinte, sans champ `delta:` donc jamais prise pour une preuve — vérifié par test), après le scan de secrets. Après revue adverse, seule la preuve est exportée.
- **Après la PR** : URL consignée dans le worklog, commit `docs` du worklog seul poussé sur la même branche (la
  preuve reste valide) ; réserves du juge en cases « À vérifier avant merge » dans la PR et le worklog.
- **Bash** : extraits précisés « sous bash » (l'agent peut être sous zsh).
- **Outils** : `check-baseline-regression.sh --reuse` (résultat mémorisé par empreinte du delta, commande, HEAD et
  base, dans `.ai/.baseline-results`, ignoré par git ; non écrit si le fichier n'est pas ignoré, car il entrerait
  dans le delta, ni quand le dossier des fiches est ignoré, car les fiches seraient hors empreinte) utilisé par `dev.md` et `aic-ship` après la première exécution ; message de remède de
  `check-feature-freshness.sh` : chaque fiche listée doit être tracée.

## Contrats

- Préconditions de `Exécution : aic-dev` : fiche stricte, un seul scope, VCS git avec PR possible et au moins un candidat vert. Avec cockpit compatible, la sonde utilise `run --probe-only` sur les candidats de `debate.review_<niveau>` ; sinon elle les appelle directement en lecture seule. Aucun candidat, ou anciennes clés opaques sans table explicite (avec ou sans cockpit, depuis le 2026-10-09), donne le code 40 avec remédiation dès la précondition.
- Dossier de décision (cas D) : fichier `<repo>.worktrees/aic-<scope>-<id>.run.d/decision-requise.md` (hors du
  dépôt) portant la date, l'étape et le motif, la base figée (SHA de la branche d'intégration au départ), l'enjeu,
  les options et leurs conséquences, une recommandation, **une seule question**, les liens (discussion du
  cockpit, lignes `BASELINE` et `REVIEW_EVIDENCE`) ; état de blocage `.run.d/blocked` (`clé=valeur`). Ni la
  fiche ni son worklog ne sont modifiés. Ni commit, ni push, ni PR en cas D ; le rapport de fin de run nomme le
  chemin.
- Reprise (`/aic-dev --resume`) : `HEAD` du worktree = base figée (sinon cas D « reprise impossible »), tout le
  travail restagé, empreinte recalculée sur le changement complet ; empreinte identique ⇒ même discussion,
  après `agent_unavailable`, nouvelle sonde puis débat si deux répondent ou revue non croisée si un seul répond ; après `human_required`, `arbitrate --decision … --next`,
  `--timeout-seconds` et budget `--max-turns` neuf ; delta modifié ⇒ nouvelle discussion.
- Configuration du débat : `debate.timeout_seconds` (défaut 900), `debate.grid_version` (défaut 3),
  `debate.max_turns` (défaut 10, par run), `debate.max_iterations` (défaut 8, par discussion, au moins 5 ;
  illisible ⇒ erreur, jamais le défaut).
- Cockpit utilisé : `new … --max-iterations N`, `run --max-turns 1` en boucle, `status --json` (`iteration`,
  `max_iterations`), `add-context <id> --context-file <f>` (sortie `CONTEXT: id= before_turn= path=`, refus
  en code 2).
- Précondition 8 : `check-baseline-regression.sh --plan --base=origin/<base>` (base de la proposition) ; `planned`, ou `skipped … code=absent` (dépôt
  documentaire) : tenue ; `skipped` avec `code=present|unknown` : session, raison
  `commande de suite complète absente` pour `reason=quality.full_test_cmd-absent`,
  `non-régression non vérifiable, <raison>` sinon. `aic.sh dev` affiche le même contrôle pour la base par défaut (orientation ; la précondition lancée avec `--base` fait foi).
- `aic.sh dev` affiche si la grille choisie existe dans le cockpit (`.ai-debate/grids/v<N>.md`) sans bloquer l'orientation. La grille, le contrat et le plafond deviennent contraignants seulement si le débat `risky` est effectivement choisi ; sinon la revue adverse est utilisée.
- `check-baseline-regression.sh` : toute ligne `BASELINE: skipped reason=<…>` porte `code=present|absent|unknown`
  (`repo_code_presence` de `_lib.sh`). Dépôt qui contient du code : un fichier versionné dans le périmètre
  `coverage`, ou une extension de code de ce périmètre hors des dossiers exclus, des dossiers cachés de
  premier niveau et de la racine documentaire ; `unknown` (provider non git) vaut `present`.
- Fichier d'état du run : clé `conventions` (chemins des règles techno lues au plan). `question.md` nomme
  cette liste ; `context.md` porte en (4) la déclaration de couverture du producteur.
- `check-baseline-regression.sh --reuse` : sortie `BASELINE: <issue> … reused=<horodatage UTC>` quand l'empreinte
  du delta, la commande, HEAD et la base sont identiques à ceux d'une exécution mémorisée (ok, preexisting ou
  regression ; jamais inconclusive ni skipped) ; mémoire `.ai/.baseline-results` (dix entrées au plus).
- Preuve exportée : en-tête `delta`, `base`, `head`, `reviewer`, `verdict`, `source`, `level`. Après débat, la discussion complète est jointe dans `review/discussion-<id>.md`; après revue adverse, la preuve est exportée seule.
- Arguments d'agent : absent ⇒ rien n'est transmis (le cockpit applique ses variables) ; défini mais vide ⇒
  `--codex-args ""` / `--claude-args ""` transmis (le cockpit désactive ses variables).
- Contrat de PR : lien de la discussion (et de son export versionné), scores et version de grille, risk ledger,
  preuves (commandes), section « À vérifier avant merge » (cases à cocher), section « Régressions hors cadrage ».
- Complément A1 : reprendre les lignes `CO-OWNER-UNTRACED:` du dernier contrôle
  de fraîcheur du delta livré sous « Fiches co-propriétaires non tracées, à
  confirmer », avec la consigne de vérifier les comportements de ces fiches.
  Conserver stdout, stderr et le code de retour ; sans ligne, aucune rubrique
  ni mention vide. L'étape 7 assemble la description ; le script d'export
  conserve sa responsabilité de copie/indexation des preuves.

## Validation

- `test-aic-dev-workflow-contract.sh` vérifie la reprise des lignes stables,
  le titre de confirmation et l'absence de rubrique vide dans `dev.md`, son
  miroir et les quatre workflows d'`aic-ship`. Limite locale du complément :
  `.agents/skills/aic-ship/workflow.md` protégé en lecture seule ; patch préparé
  dans `quality/doc-freshness/aic-ship-agents.patch`, validation réelle signalée
  rouge jusqu'à application par le mainteneur.

- Smoke : skill présent dans les deux arbres, `name: aic-dev`, workflow `dev.md` listé, route `aic.sh dev`
  (manifeste de surface) ; parité ; drift ; budget du reminder.
- Tests unitaires du nudge et de la lecture de configuration du cockpit.
- Révision du 2026-10-04 : `test-check-baseline-regression.sh` (champ `code=` : dépôt documentaire,
  code sous `src/`, code hors des racines par défaut, outillage d'agent et racine documentaire seuls,
  dossiers exclus, périmètre du projet, provider non git, base introuvable) ; `test-debate-config.sh`
  (`aic.sh dev` : dépôt documentaire toléré, dépôt de code sans suite ⇒ session, avec suite ⇒ proposable ;
  grille v3 par défaut) ; `test-aic-dev-workflow-contract.sh` (précondition 8, étape 4, liste D, conventions
  par pointeurs, tests dérivés avant le code, miroir template identique).
- Révision du 2026-10-05 : `test-debate-config.sh` (`debate_max_iterations` : défaut 8, 5, 8, 12 lus ; 4, 0,
  abc, -3, 08 et vide en erreur avec raison ; précédence projet ; affichage `aic.sh dev` et session si
  illisible) ; `test-aic-dev-workflow-contract.sh` (table et lecture de la clé, `--max-iterations` à `new`,
  arrêt au renvoi du juge, `add-context` dans la ronde de correction, plafond = cas D « budget de tours
  épuisé », `round=` à la reprise, exception « fiches ignorées » dans dev.md, les quatre workflows
  `aic-ship` et l'aide du script).
- Allègement A2 du 2026-10-05 : `test-aic-dev-probe.sh` vérifie arguments présents/vides et propagation du code 40 par le cockpit ; `test-aic-dev-debate-loop.sh` vérifie deux tours, renvoi du juge, délai, état `prev_outcome` et status illisible ; `test-aic-dev-export-evidence.sh` vérifie copie/indexation, secret bloquant avant copie et paire discussion/id obligatoire ; `test-aic-dev-workflow-contract.sh` vérifie la limite de 200 lignes, le routage, les décisions 13 à 17, les miroirs et la table complète de conservation/déplacement.
- Décision 19 : `test-aic-dev-probe.sh` couvre un seul agent, aucun agent et premier modèle refusé puis second retenu ; `test-adverse-review.sh` couvre le rappel du même fournisseur, la mention « revue non croisée » et la sortie vide jamais `go`; `test-check-review-evidence.sh` réserve l'acceptation `risky` à cette mention.
- Correctifs P1 du 2026-10-06 : `test-adverse-review.sh` couvre reviewer initial, adverse absent, panne après invocation, rappel auteur avec son modèle/effort et preuve `risky` non croisée ; `test-aic-dev-debate-loop.sh` refuse statut inchangé, compteur seul et identifiant seul, mais accepte une issue terminale valide après un code `run` non nul.
- Correctifs P2 du 2026-10-06 : `test-aic-dev-debate-loop.sh` couvre parent d'état absent, refus d'écriture avant tour et échec d'écriture après tour ; `test-aic-dev-export-evidence.sh` couvre destination ignorée, entrée présente seulement dans l'index et échec du second `git add` avec statut et index complets restaurés ; `test-aic-dev-probe.sh` prouve qu'un cockpit incompatible ne reçoit pas `run 0000` et que la CLI directe doublée est utilisée ; `test-debate-config.sh` garde l'orientation proposable ; `test-aic-dev-workflow-contract.sh` couvre les deux sorties `risky` jusqu'à l'export.
- Sonde sans cockpit : `test-aic-dev-probe.sh` couvre Codex direct, un premier modèle `not supported`, le second candidat retenu et aucun candidat en code 40 ; `test-debate-config.sh` couvre la proposition et le rappel sans cockpit ; `test-check-review-evidence.sh` accepte une preuve `risky` adverse seulement avec `crossed: yes` ou la mention « revue non croisée ».
- Correctif du 2026-10-09 : `test-aic-dev-export-evidence.sh` exporte une preuve produite par `adverse-review.sh` avec l'empreinte réelle de `delta-fingerprint.sh --staged`, accepte l'hexadécimal nu et refuse un autre préfixe ; `test-aic-dev-probe.sh` refuse les anciennes clés aux trois niveaux avec et sans `--for-adverse`, et vérifie bout en bout précondition puis `--for-adverse` ; `test-aic-dev-debate-loop.sh` refuse `legacy` sur les quatre options ; `test-debate-config.sh` couvre le refus et les tables manquantes nommées par `aic.sh dev` ; `test-adverse-review.sh` couvre l'arrêt `modele-auteur-absent` (panne et binaire absent) et l'en-tête `model:`/`effort:` ; `test-check-review-evidence.sh` tolère ces champs.
- Dogfood : un run réel d'`aic-dev` sur une fiche témoin d'`ai_debate`, jusqu'à la PR.

## Droits / accès

Sans objet applicatif : le skill n'introduit aucun rôle. Il agit avec les droits déjà en place sur le
poste (identité git, mécanisme de PR du projet, sessions des CLI `claude` et `codex`), n'en stocke aucun,
et traite les sessions CLI toutes indisponibles comme un cas D ; une seule session valide suffit.

## Données

Sans objet : aucun modèle ni migration. Artefacts texte seulement — discussion et sidecar dans le
cockpit, preuve exportée et worklog dans le dépôt cible, description de PR. Aucune donnée client ne doit
être recopiée dans une discussion.

## UX

Pas d'interface. Les deux surfaces visibles sont la proposition de lancement (ligne `Exécution :`) et,
en cas D, le fichier `decision-requise.md` (enjeu, options, conséquences, recommandation, une
question).

## Observabilité

Discussion et sidecar du cockpit, preuve exportée dans le dossier de la fiche, worklog de la fiche, PR.

## Déploiement / rollback

Depuis la prochaine version après v1.12.0, le cockpit est optionnel : sans lui,
la sonde et la revue utilisent directement les CLI. Rollback : configurer un
cockpit compatible pour retrouver le chemin de débat historique.

Révision du 2026-10-04 : la grille v3 est utilisée quand le cockpit compatible permet réellement un débat.
Une grille absente rend ce chemin inutilisable et fait suivre à la revue `risky` le parcours adverse, sans
bloquer l'orientation. Un dépôt de code sans `quality.full_test_cmd` perd la proposition autonome :
poser la commande (`.ai/project/config.yml`) avant de diffuser la version.

## Risques

Consensus de complaisance ; angle mort partagé des deux modèles ; fiche sous-cadrée ; coût du débat ;
CLI d'agent mal configurée (modèle refusé) — couverte par la sonde et les arguments d'agent.

## Historique / décisions

- 2026-11-17 : CHANGELOG 1.18.0 : l'alerte de taille de session demande un prompt de reprise autonome (aucun changement du skill aic-dev).
- 2026-11-17 : v1.18.0 — CHANGELOG et `docs/variables.md` documentent les clés `context.*` et le reviewer allégé ; le contrat d'`aic-dev` est inchangé.
- 2026-10-09 : trois défauts de revue corrigés : empreinte `sha256:<hex>` acceptée à l'export, anciennes clés refusées dès la précondition (sélection `legacy` supprimée, MIGRATION mise à jour), repli auteur sans modèle qualifié arrêté et modèle/effort portés par la preuve. Dépôt dogfood configuré avec `debate.review_<niveau>`.
- 2026-10-06 : correction des quatre P2 de cohérence : état de boucle vérifié et erreurs propagées, export preuve/discussion atomique vis-à-vis des fichiers et de l'index, orientation indépendante du cockpit, sorties et ronde `risky` distinguées entre débat et revue adverse. HANDOFF vers `core/aic-surface-canonical` autorisé par le go utilisateur.
- 2026-10-06 : correction des deux P1 de cohérence post-revue : options auteur séparées pour tous les replis et double preuve `iteration` + `last_turn_id` avant tout renvoi. HANDOFF vers `core/aic-review-adverse-ai` autorisé par le go utilisateur.
- 2026-10-06 : décision 19 du cadrage bob-cadrage appliquée : un répondant
  suffit, sélection modèle/effort par niveau, second fournisseur facultatif,
  revue du même agent en contexte neuf marquée « revue non croisée ».
- 2026-10-06 : cockpit rendu optionnel pour tous les niveaux ; sonde CLI directe et preuve `risky` adverse croisée ou explicitement non croisée.
- 2026-10-05 : allègement A2 de `dev.md` (341 lignes, 57 752 octets avant) : procédure nominale courte, annexe chargée à la demande, trois blocs bash extraits en scripts et tests dédiés ; aucun changement de règle attendu.
- 2026-10-05 : révision (cadrage bob-cadrage, décision 16) : `debate.max_iterations` et `new
  --max-iterations`, débat tour par tour arrêté au renvoi du juge, ronde de correction dans la même
  discussion par `add-context`, exception « fiches ignorées » de `--reuse` nommée.
- 2026-10-04 (soir) : révision (cadrage bob-cadrage, décisions 13 à 17) : précondition 8 et cas D de
  non-régression sur un dépôt de code (`repo_code_presence`, champ `code=`), deux cas D, référentiel de
  conventions, tests dérivés de la fiche, grille v3 par défaut. Fiche rouverte (`active`, phase `review`).
- 2026-10-04 : implémentation en worktree `feat/aic-dev-skill` (non commitée) : procédure `dev.md`, skills `aic-dev` (deux miroirs), route `aic.sh dev`, configuration `debate.*` / `delivery.pr_create_cmd`, ligne `Exécution` de l'`initiative-contract`, nudge du reminder, comptes portés à 11 ; décision écrite inversant le contrat de `workflow/aic-frame-external-reference`. Détail en Décisions et dans le worklog.
- 2026-10-04 : corrections après revue croisée Codex (six constats endossés) : cas D sans commit ni PR brouillon (`decision-requise.md`), reprise sur base figée, décision automatique jamais réécrite, scan de secrets et plafond de taille du diff, vide explicite des arguments d'agent. Détail en Décisions et dans le worklog.
- 2026-10-04 : créée en autopilote depuis le cadrage bob-cadrage `workflow/dev-autonome-revue-par-debat`.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `CHANGELOG.md` — entrée [Unreleased] des trois états de fin de tâche et des avertissements de revue ; contrat de cette fiche inchangé.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : `dev.md` : sur toute issue `ok` ou `fallback`, signaler `integrite=modifiee` ou `inconnue` et vérifier le dépôt ; une intégrité inconnue relève du cas D comme une intégrité modifiée.
- 2026-10-17 (lot C0, porteur `core/vcs-provider-abstraction`) : `CHANGELOG.md` — section Corrigé du lot cœur ; contrat de cette fiche inchangé.
- 2026-10-17 (lot W0, porteur `workflow/knowledge-publish-search-link`) : `CHANGELOG.md` — section Sécurité de la publication de connaissances ; contrat de cette fiche inchangé.
- 2026-10-17 (objectif O4, porteur `workflow/stop-turn-doc-gate`) : `CHANGELOG.md` — entrée des écritures automatiques visibles en fin de tour ; contrat de cette fiche inchangé.
- 2026-10-17 (lot des résidus de revue, après fusion dans main) : `CHANGELOG.md` — entrées des résidus de revue et ligne vide manquante avant « Sécurité » ; contrat de cette fiche inchangé.
- 2026-10-17 (lot déduplication, porteur `core/session-injection-dedup`) : `CHANGELOG.md` — entrée de la déduplication par contenu ; contrat de cette fiche inchangé.
- 2026-11-06 (livraison de la branche des hooks, porteur `core/feature-index-cache`) : `CHANGELOG.md` — entrée des hooks tués à leur délai pendant la reconstruction de l'index ; contrat de cette fiche inchangé.
- 2026-11-07 (fusion de la revue de vérification, porteur `core/aic-review-adverse-ai`) : `CHANGELOG.md` — entrée de l'option `--previous` de la revue adverse ; contrat de cette fiche inchangé.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 3) : le skill `aic-dev` (4 copies) renvoie au guide des règles métier : citer les règles liées dans le plan, la PR et le compte rendu ; procédure `dev.md` inchangée.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, sixième ronde) : `CHANGELOG.md` [1.21.0] — la liste des dépôts voisins s'écrit une entrée par ligne, toute autre forme étant refusée avec une erreur ; contrat de cette fiche inchangé.
- 2026-11-27 (surface traversée, porteur `workflow/aic-dev-chantier-autonome`, lot 9) : `.ai/workflows/dev-annexe.md` et son gabarit, « Ronde de correction », paragraphe de l'option seulement : `aic.sh dev round` prend une option `--review` par revue exigée et livre sur absence de constat `blocker` et `major` ; l'ancien `--open=` est refusé. Option éteinte, contrat de cette fiche inchangé.
- 2026-12-01 (finalisation v1.27.0) : section « Unreleased » de `CHANGELOG.md` remplie avec les quatre nouveautés non publiées depuis v1.26.1 (lots 1 et 2 de la migration vers les fiches de référence, une référence par règle, le code fait foi) et les corrections de finalisation.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `CHANGELOG.md`, `MIGRATION.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : l'entrée du lot décrit le verdict par code de retour et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la section du lot décrit le verdict par code de retour (0, 10, 11) et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `CHANGELOG.md`, `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `CHANGELOG.md`, `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : `CHANGELOG.md` reçoit l'entrée de cet ajout ; procédure inchangée.
- 2026-12-19 (traversée par `core/rule-reference-search`, recherche des règles plus rapide) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-22 (traversée par `quality/doctor`, contrôle des hooks Git) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-22 (traversée par `workflow/git-hooks`, hooks livrés exécutables) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-25 (traversée par `product/product-portfolio-loop`, contrôle des liens produit) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-25 — surface traversée : préparation de la version 2.1.1 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-28 (traversée par `quality/review-evidence-gate`, gestes de contournement notés) : `MIGRATION.md` gagne une entrée « quatre gestes notés » ; aucun changement de comportement de cette fiche.
- 2026-12-29 — défauts des candidats de relecture (choix du mainteneur, mot pour mot : « Défauts et réglage — Je corrige les noms du script, du gabarit et du réglage ») : `debate.review_trivial` passe de `codex|gpt-5.4-mini|low` à `codex|gpt-5.6-luna|low`, `debate.review_standard` de `codex|gpt-5.6-sol|medium` à `codex|gpt-6-astra|medium` (`_lib.sh`, `dev.md`, leurs copies du gabarit, `test-debate-config.sh`, réglage `.ai/project/config.yml` d'ai_context). Cause mesurée : Codex refuse ces noms avec un compte ChatGPT ; sans `--model`, la relecture se repliait sur Claude, `ok`, code 0, `crossed=no`. Limite : un nom écrit en dur périme au prochain refus ; un contrôle des noms contre la liste que le compte accepte a été proposé, non retenu à cette date. Détail au journal.
