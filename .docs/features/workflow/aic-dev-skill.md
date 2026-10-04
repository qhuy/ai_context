---
id: aic-dev-skill
scope: workflow
title: Skill aic-dev — développement autonome d'une fiche cadrée jusqu'à la PR, revue par débat
status: done
type: workflow
description: "Un go sur une proposition de lot dont la ligne Exécution vaut aic-dev lance, sans arrêt humain, plan, implémentation, gate, revue par débat AI Debate arbitrée par grille, et ouverture de PR ; une liste fermée de cas rend la main sans commit ni push, par un dossier de décision conservé avec le travail dans le worktree."
depends_on:
  - workflow/dev-plan-skill
  - workflow/intentional-skills
  - quality/review-evidence-gate
  - core/aic-review-adverse-ai
  - workflow/agent-behavior
touches:
  - .ai/workflows/dev.md
  - template/.ai/workflows/dev.md.jinja
  - .claude/skills/aic-dev/**
  - .agents/skills/aic-dev/**
  - template/.claude/skills/aic-dev/**
  - template/.agents/skills/aic-dev/**
  - tests/unit/test-debate-config.sh
  - docs/variables.md
touches_shared:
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
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-10-04, livrée en v1.8.0"
  updated: 2026-10-04
---

# Skill aic-dev — développement autonome d'une fiche cadrée jusqu'à la PR

## Résumé

`aic-dev` enchaîne, sans arrêt humain, les procédures qui existent déjà : `dev-plan`, implémentation,
quality gate (avec le plancher `quality/review-evidence-gate`), revue par débat AI Debate arbitrée par
la grille de décision, puis commit, push et ouverture de PR sur une branche dédiée. Il se déclenche par
un `go` sur une proposition de lot dont la ligne `Exécution :` vaut `aic-dev`. Une liste fermée de cas
(D) arrête le run proprement : ni commit, ni push, ni PR ; le travail reste dans le worktree, un
dossier de décision est écrit dans `decision-requise.md`, fiche en `progress.blockers`. Jamais de merge. La conversation libre reste le mode par défaut hors lot cadré.

## Objectif

Réduire le temps d'administration humain (un `go` par lot, une PR à relire), rendre non sautables les
étapes qui font la fiabilité (revue croisée, non-régression, preuve), et poser chaque question humaine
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
- Sans cockpit joignable, sans contrat compatible ou sans deux agents sondés, pas de revue autonome :
  la proposition dit « en session » avec la raison.
- La gate et le plancher commun sont les mêmes qu'en conversation ; `aic-ship` reste la porte du GO.
- L'issue du débat se lit par `ai-debate status <id> --json` (`outcome`), jamais par le code de retour.
- Les décisions de la liste D ne sont jamais prises par un agent.
- En cas D, rien n'est commité ni poussé, aucune PR n'est ouverte et aucun fichier suivi du dépôt n'est modifié
  par l'arrêt : le travail reste dans le worktree, le dossier de décision et l'état de blocage vivent hors du
  dépôt (`<worktree>.run.d/`).

## Décisions

- **Contrat inversé, dépendance optionnelle** : jusqu'ici « ai_context ne connaît pas AI Debate »
  (`workflow/aic-frame-external-reference`). `aic-dev` l'utilise par sa seule surface CLI versionnée
  (`contract-version`, `new`, `run`, `status --json`, `arbitrate`), désignée par configuration ; absent ⇒
  repli en session, comme `adverse-review.sh` replie.
- **Deux dépôts séparés** (décision du 2026-10-04, challenge Codex « d'accord avec amendements ») :
  frontières sources / distribution / exécution / données documentées ici ; le cockpit garde les
  discussions, le dépôt cible garde fiches, preuves et PR.
- **Preuve de revue = export du débat** : à `consensus_auto`, la section `## Décision automatique` et les
  scores sont copiés dans `<docs_root>/features/<scope>/<id>/review/` avec l'en-tête de
  `quality/review-evidence-gate` (`reviewer: debate`, `source: ai-debate <id>`), puis `aic-ship` décide.
- **Confirmations amendées pour ce mode seulement** : un `go` sur `Exécution : aic-dev` vaut accord pour
  commit, push et PR **de ce run** ; jamais pour un merge ; tout autre usage garde la confirmation.
- **Grille et liste D** : portées par le cockpit (`.ai-debate/grids/v<N>.md`, `debate.grid_version`, défaut 2
  depuis le dogfood) ; la procédure les cite, ne les recopie pas.

- **Configuration project-owned, primitive commune** : `project_config_scalar <section> <clé> [VAR] [racine]` dans `_lib.sh` (variable d'environnement si définie, même vide ; puis `.ai/project/config.yml` ; puis `.ai/config.yml`) et `debate_max_turns` (défaut 10). Une variable **définie mais vide** désactive la clé : opt-out de session du cockpit et du nudge, sans éditer de fichier. Les clés `debate.cockpit_path`, `debate.codex_args`, `debate.claude_args`, `debate.max_turns` et `delivery.pr_create_cmd` sont lues par cette primitive ; aucun chemin `/Users/...` dans le template. *Recherche de réutilisation* (`.ai/rules/utility-reuse.md`) : `features-search.sh` (« lire une clé de configuration project-owned avec surcharge par variable d'environnement », « ouvrir une pull request hébergeur commande ») sans candidat ; lecture de `_lib.sh` (`_read_yaml_scalar`, `read_config` qui exige `yq`) et de `check-baseline-regression.sh` (précédence `quality.full_test_cmd`, recopiée en ligne). **Réutilisé** : `_read_yaml_scalar`. **Créé** : la chaîne de précédence en un seul point (trois appelants : `aic.sh dev`, le reminder, la procédure) ; `check-baseline-regression.sh` garde sa copie locale (hors périmètre, à rapprocher plus tard).
- **Revue sur l'index, pas sur une plage** : le delta relu est l'index du worktree (`delta-fingerprint.sh --staged`), car `aic-ship` vérifie la preuve sur `--staged` et le commit vient après la revue. Les agents du cockpit lisent sans `git` : le diff complet (plafonné à 120 000 octets) est donc joint dans `--context-file`, `--base`/`--head` ne décrivant que les commits déjà faits sur la branche.
- **Une ronde de correction par run** (décision d'implémentation, à confirmer au dogfood) : un défaut de code prouvé, dans le périmètre de la fiche, sans choix produit ni contrat à changer, se corrige puis ouvre une nouvelle discussion (nouvelle empreinte) ; une seconde correction demandée est un cas D. La fiche cadrée ne disait pas comment traiter un constat accepté qui oblige à modifier le delta relu.
- **Issues du débat** : `consensus_auto` seul mène à la preuve ; `human_required`, `blocked`, `agent_unavailable`, `in_progress`, `awaiting_judge`, `error`, `pending_rebase`, `not_started`, `human_arbitrated` et toute valeur inconnue sont des cas D. Le code de retour de `run` ne décide rien. Contrôles supplémentaires avant de croire un `consensus_auto` : `contract` = 1, `arbitration` = `auto`, grille et scores non vides, `escalation` vide, aucun score `A…` hors `ok`.
- **Ouverture de PR** : variables d'environnement `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE` passées à `delivery.pr_create_cmd` (jamais de substitution dans la commande, donc pas d'injection par un titre). Sans commande : branche poussée, fichier de description `<repo>.worktrees/aic-<scope>-<id>.pr.md`, action humaine nommée ; `gh` n'est jamais supposé.
- **Cas D sans commit ni PR brouillon** (décision du lead après revue croisée, 2026-10-04) : le cadrage de référence prévoyait une PR brouillon ; elle est remplacée par `decision-requise.md` dans le dossier de support de la fiche, travail conservé dans le worktree (index conservé). Motif : un commit de sauvegarde ferait un delta déjà commité que la reprise ne saurait pas relire en entier. La base est figée au départ ; `--resume` refuse (cas D « reprise impossible ») tout commit fait depuis, restage tout et recalcule l'empreinte sur l'ensemble du changement.
- **Contrôles du diff joint** : au-delà de 120 000 octets, cas D (pas de résumé de repli : une revue sans le diff complet ne vaut pas revue) ; scan des lignes ajoutées et supprimées avec la famille de motifs du cockpit (`Bearer`/`Basic`, `sk-`/`pk-`/`rk-`, `gh[pousr]_`, JWT, clé: valeur), commande `grep -E` donnée dans la procédure et testée ; motif volontairement large, un faux positif est un cas D levé par l'humain à la reprise.
- **Décision automatique jamais réécrite** : une contradiction entre l'issue et le texte copié en preuve est un cas D, pas une reformulation.
- **Absent ≠ explicitement vide** : `project_config_has` distingue clé absente et clé définie vide ; vide explicite ⇒ option passée vide au cockpit (opt-out de ses variables `AI_DEBATE_*_ARGS`). Le premier fichier de config qui déclare une clé l'emporte, vide compris.
- **Précondition ajoutée** : la fiche doit exister dans la base d'intégration (`git cat-file -e`), sans quoi le worktree ne la contiendrait pas. **Pas de mode dégradé** à un seul agent dans cette version (le cadrage de référence prévoyait `--degraded-review=allow`, hors périmètre ici).
- **Route `aic.sh dev`** : classée `stable` (11 routes), lecture seule, code 0 ; seule commande externe lancée : `ai-debate contract-version`. Elle ne vérifie ni la fiche ni la sonde (propres à chaque run).

## Comportement attendu

Proposition de lancement :

```text
Lancement : bobv3/admin-selecteur-affiche-guid — libellés des sélecteurs admin
Dépôt     : fxp.accesscontrol · branche aic/bobv3-admin-selecteur-affiche-guid depuis main
Exécution : aic-dev (autonome → PR)
            fiche stricte ✓ · scope unique ✓ · cockpit contrat 1 ✓ · sonde claude/codex ✓ · cas D connus : aucun
Sortie    : 1 PR, jamais mergée par le skill · débat borné à N tours
```

Run : worktree et branche ; `dev-plan` ; implémentation et tests ; gate et plancher (non-régression
base/branche) ; `ai-debate new` (source = worktree, base et head, `arbitration: auto`, grille 1) ; `run`
avec arguments d'agent configurés ; `status --json` ; selon `outcome` : `consensus_auto` ⇒ export de la
preuve, `aic-ship`, commit, push, PR ; `human_required` / `blocked` / `agent_unavailable` / `in_progress`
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
- **`agent_unavailable` = cas D** (reprises du cockpit épuisées) : table de l'étape 6 et liste du cas D alignées.
- **Cas D hors du dépôt** : le dossier `decision-requise.md` et l'état de blocage s'écrivent dans
  `<worktree>.run.d/` ; la fiche n'est pas modifiée ; l'empreinte reste identique et la reprise continue la même
  discussion. Remplace `progress.blockers`/`resume_hint` et l'entrée de worklog du cas D. Contrepartie : `aic-status`
  ne voit pas le blocage (dit dans le rapport de fin de run).
- **Reprise** : après `agent_unavailable`, `--next` = l'agent indisponible ; après `human_required`,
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
- **Preuve** : en-tête aligné sur `check-review-evidence.sh` (six champs + `level:`, `mode:` toléré non prescrit) ;
  la discussion complète est aussi exportée dans `review/discussion-<id>.md` (`.md` à profondeur exacte :
  exclue de l'empreinte, sans champ `delta:` donc jamais prise pour une preuve — vérifié par test), après le
  scan de secrets.
- **Après la PR** : URL consignée dans le worklog, commit `docs` du worklog seul poussé sur la même branche (la
  preuve reste valide) ; réserves du juge en cases « À vérifier avant merge » dans la PR et le worklog.
- **Bash** : extraits précisés « sous bash » (l'agent peut être sous zsh).
- **Outils** : `check-baseline-regression.sh --reuse` (résultat mémorisé par empreinte du delta, commande, HEAD et
  base, dans `.ai/.baseline-results`, ignoré par git ; non écrit si le fichier n'est pas ignoré, car il entrerait
  dans le delta, ni quand le dossier des fiches est ignoré, car les fiches seraient hors empreinte) utilisé par `dev.md` et `aic-ship` après la première exécution ; message de remède de
  `check-feature-freshness.sh` : chaque fiche listée doit être tracée.

## Contrats

- Préconditions de `Exécution : aic-dev` : fiche `check-feature-docs --strict` verte, phase `spec` ou
  `implement`, un seul scope, VCS git avec PR possible, `ai-debate contract-version` = 1, sonde
  `run --probe-only` verte, aucun cas D connu.
- Dossier de décision (cas D) : fichier `<repo>.worktrees/aic-<scope>-<id>.run.d/decision-requise.md` (hors du
  dépôt) portant la date, l'étape et le motif, la base figée (SHA de la branche d'intégration au départ), l'enjeu,
  les options et leurs conséquences, une recommandation, **une seule question**, les liens (discussion du
  cockpit, lignes `BASELINE` et `REVIEW_EVIDENCE`) ; état de blocage `.run.d/blocked` (`clé=valeur`). Ni la
  fiche ni son worklog ne sont modifiés. Ni commit, ni push, ni PR en cas D ; le rapport de fin de run nomme le
  chemin.
- Reprise (`/aic-dev --resume`) : `HEAD` du worktree = base figée (sinon cas D « reprise impossible »), tout le
  travail restagé, empreinte recalculée sur le changement complet ; empreinte identique ⇒ même discussion,
  `--next` = l'agent indisponible (`agent_unavailable`) ou `arbitrate --decision … --next` (`human_required`),
  `--timeout-seconds` et budget `--max-turns` neuf ; delta modifié ⇒ nouvelle discussion.
- Configuration du débat : `debate.timeout_seconds` (défaut 900), `debate.grid_version` (défaut 2),
  `debate.max_turns` (défaut 10, par run).
- `check-baseline-regression.sh --reuse` : sortie `BASELINE: <issue> … reused=<horodatage UTC>` quand l'empreinte
  du delta, la commande, HEAD et la base sont identiques à ceux d'une exécution mémorisée (ok, preexisting ou
  regression ; jamais inconclusive ni skipped) ; mémoire `.ai/.baseline-results` (dix entrées au plus).
- Preuve exportée : en-tête `delta`, `base`, `head`, `reviewer`, `verdict`, `source`, `level` ; discussion
  complète dans `review/discussion-<id>.md`.
- Arguments d'agent : absent ⇒ rien n'est transmis (le cockpit applique ses variables) ; défini mais vide ⇒
  `--codex-args ""` / `--claude-args ""` transmis (le cockpit désactive ses variables).
- Contrat de PR : lien de la discussion (et de son export versionné), scores et version de grille, risk ledger,
  preuves (commandes), section « À vérifier avant merge » (cases à cocher), section « Régressions hors cadrage ».

## Validation

- Smoke : skill présent dans les deux arbres, `name: aic-dev`, workflow `dev.md` listé, route `aic.sh dev`
  (manifeste de surface) ; parité ; drift ; budget du reminder.
- Tests unitaires du nudge et de la lecture de configuration du cockpit.
- Dogfood : un run réel d'`aic-dev` sur une fiche témoin d'`ai_debate`, jusqu'à la PR.

## Droits / accès

Sans objet applicatif : le skill n'introduit aucun rôle. Il agit avec les droits déjà en place sur le
poste (identité git, mécanisme de PR du projet, sessions des CLI `claude` et `codex`), n'en stocke aucun,
et traite une session CLI expirée comme un cas D (agent indisponible).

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

v1.8.0 ; activation par configuration du cockpit dans `.ai/project/config.yml` ; sans elle le skill
propose la session. Rollback : rester en v1.7.0.

## Risques

Consensus de complaisance ; angle mort partagé des deux modèles ; fiche sous-cadrée ; coût du débat ;
CLI d'agent mal configurée (modèle refusé) — couverte par la sonde et les arguments d'agent.

## Historique / décisions

- 2026-10-04 : implémentation en worktree `feat/aic-dev-skill` (non commitée) : procédure `dev.md`, skills `aic-dev` (deux miroirs), route `aic.sh dev`, configuration `debate.*` / `delivery.pr_create_cmd`, ligne `Exécution` de l'`initiative-contract`, nudge du reminder, comptes portés à 11 ; décision écrite inversant le contrat de `workflow/aic-frame-external-reference`. Détail en Décisions et dans le worklog.
- 2026-10-04 : corrections après revue croisée Codex (six constats endossés) : cas D sans commit ni PR brouillon (`decision-requise.md`), reprise sur base figée, décision automatique jamais réécrite, scan de secrets et plafond de taille du diff, vide explicite des arguments d'agent. Détail en Décisions et dans le worklog.
- 2026-10-04 : créée en autopilote depuis le cadrage bob-cadrage `workflow/dev-autonome-revue-par-debat`.
