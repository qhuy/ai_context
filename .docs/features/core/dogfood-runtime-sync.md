---
id: dogfood-runtime-sync
scope: core
title: Synchronisation dogfooding du runtime ai_context
status: done
depends_on:
  - core/template-engine
  - workflow/agent-behavior
touches:
  - .gitignore
  - .ai/scripts/dogfood-update.sh
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/scripts/dogfood-runtime-lib.sh
  - .ai/**
  - .agents/skills/**
  - .claude/settings.json
  - .claude/output-styles/**
  - .claude/skills/**
  - .codex/**
  - .githooks/**
  - .docs/frames/**
  - tests/unit/test-dogfood-drift-extra.sh
  - tests/unit/test-dogfood-update-preserves-frames.sh
  - tests/unit/test-template-jinja-raw-braces.sh
  - tests/unit/test-check-skills-parity.sh
  - tests/unit/test-audit-features-open-status.sh
  - tests/unit/test-github-pr-create.sh
  - AGENTS.md
  - CLAUDE.md
  - .docs/FEATURE_TEMPLATE.md
  - .ai/scripts/check-runtime-template-mirror.sh
touches_shared:
  - README_AI_CONTEXT.md
  - tests/smoke-test.sh
progress:
  phase: done
  step: "runtime dogfood synchronisé ; output styles et .codex/ inclus dans update/drift"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir si le contrat dogfood-update/check-dogfood-drift ou le miroir template change"
  updated: 2026-08-08
type: feature
keywords:
  - asymétrie destructive sous rsync --delete
  - .codex/hooks.json absent du repo source
  - Codex travaillait sans reminder ni gate Stop
  - expansion Bash hors bloc raw casse Jinja
  - frames datés protégés de la suppression
  - dogfood-runtime-lib.sh source unique des exclusions
  - skills project-owned hors contrat de parité
  - output styles entrent dans le drift
---

# Synchronisation dogfooding du runtime

## Résumé

Le repo source doit consommer le runtime qu'il génère pour les projets downstream, afin de détecter rapidement les divergences entre template, scripts, shims, hooks et skills.

## Objectif

Faire consommer au repo source `ai_context` la même couche runtime que celle générée par le template Copier.

## Périmètre

### Inclus

- Synchronisation du runtime `.ai/**`, `.claude/**`, `.agents/**`, `.githooks/**` et shims racine depuis un rendu Copier minimal.
- Contrôle de drift entre le repo source et ce rendu.
- Préservation des fichiers source-only mainteneur.
- Garde de non-régression sur les templates Jinja : les expansions Bash `${#...}` doivent rester protégées par un bloc `{% raw %}`.
- Couverture de rendu conditionnel via au moins un profil Copier supplémentaire au profil dogfood minimal.

### Hors périmètre

- Modifier la logique métier des workflows ou des skills.
- Remplacer les workflows CI source par les workflows downstream quand ils sont volontairement plus stricts.
- Synchroniser les caches runtime locaux.

## Invariants

- Le rendu Copier minimal reste la référence de dogfooding.
- Les fichiers source-only explicitement exclus ne doivent pas être supprimés.
- Les caches `.ai/.feature-index.json`, `.ai/.progress-history.jsonl`, `.ai/.session-edits*` restent jetables et hors synchronisation.
- Claude et Codex doivent exposer les mêmes skills intentionnels quand `agents=["claude","codex"]`.
- Les output styles Claude générés font partie du runtime dogfoodé : `dogfood-update` les synchronise et `check-dogfood-drift` détecte contenu manquant, divergent ou résiduel.

## Décisions

- Utiliser `rsync --delete` sur les dossiers runtime synchronisés pour détecter aussi les fichiers obsolètes.
- Exclure seulement les caches et scripts source-only du miroir `.ai/**`.
- Synchroniser `.agents/**` au même titre que `.claude/skills/**` pour éviter les écarts de dogfooding Codex.
- Synchroniser `.claude/output-styles/**` comme une surface distincte de `.claude/skills/**` ; un nouveau canal Claude ne doit pas rester hors du drift par omission.

## Comportement attendu

- Le repo source dispose des mêmes fichiers `.ai/agent/*`, scripts runtime, skills Claude et shims racine qu'un projet scaffoldé en profil `minimal`.
- Le repo source dispose aussi des mêmes skills Codex `.agents/skills/*` qu'un projet scaffoldé avec `codex`.
- Le repo source dispose du même output style `.claude/output-styles/aic-restitution.md` que le rendu minimal Claude.
- Le repo source dogfoode `.ai/context-ignore.md` et le Pack A lean rendu par Copier.
- Les caches locaux (`.ai/.feature-index.json`, `.ai/.progress-history.jsonl`) restent hors versioning.
- Les adaptations spécifiques au repo source restent possibles quand elles sont plus strictes que le rendu downstream, notamment les workflows CI source.
- L'ouverture de PR du dépôt source (`.ai/project/scripts/github-pr-create.sh`, `delivery.pr_create_cmd`) conserve en UTF-8 le titre et le corps, accents compris, sur Linux, macOS et Windows (Git Bash) ; elle ouvre la PR en brouillon avec `AIC_PR_DRAFT=1`, sinon une PR ordinaire.

## Contrats

- `github-pr-create.sh` envoie le JSON à l'API GitHub depuis un fichier temporaire (`curl --data-binary @fichier`), jamais en argument : sous Windows, un argument passé à `curl.exe` est réencodé dans la page de code locale et casse l'UTF-8. Le fichier est supprimé en sortie. Sortie : l'URL de la PR et code 0, sinon le message de GitHub et code 1.
- Rendu de référence : `copier copy --vcs-ref=HEAD` avec `project_name=ai_context`, `scope_profile=minimal`, `agents=["claude","codex"]`, `commit_language=fr`.
- Ne pas écraser les fichiers mainteneur qui ne font pas partie du runtime consommateur.
- Après sync : `check-shims`, `check-ai-references`, `check-features` et `measure-context-size` doivent passer.
- Le runtime dogfoodé inclut les checks documentaires de feature (`check-feature-docs.sh`) quand ils sont rendus par le template.
- Le drift check doit distinguer runtime synchronisé et fichiers source-only conservés volontairement.
- Les scripts runtime dogfoodés restent alignés avec le template ; une injection hook ajoutée côté source doit être présente côté `template/.ai/scripts/`.
- Les templates `.jinja` ne doivent pas contenir d'expansion Bash `${#...}` hors bloc `{% raw %}` : Jinja interprète sinon `{#` comme début de commentaire et peut casser le rendu Copier avant les tests runtime.
- Les exclusions mainteneur/volatiles utilisées par `dogfood-update.sh` et `check-dogfood-drift.sh` doivent provenir du même helper source-only, afin d'éviter une asymétrie destructive sous `rsync --delete`.
- `audit-features.sh discover` compte comme ouvertes, pour la couverture d'un scope, les fiches `draft`, `planned` et `active` ; son miroir `template/.ai/scripts/audit-features.sh.jinja` reste identique hors balises `{% raw %}`. Sans aucun orphelin, il conclut « Aucun orphelin détecté », y compris sous bash 3.2.

## Validation

- `bash tests/unit/test-github-pr-create.sh` : JSON transmis par fichier, UTF-8 valide, titre et corps accentués conservés, brouillon selon `AIC_PR_DRAFT`, fichier temporaire supprimé en succès et en échec (doublures `curl` et `git`, sans réseau) ; transport réel par le vrai `curl` contre un serveur local qui décode strictement en UTF-8. Sous Windows (Git Bash), aucun volet n'est sauté : `jq`, Python et `curl` sont requis et leur absence fait échouer le test ; sur les autres plateformes, un volet dont l'outil manque est sauté et annoncé.
- `bash .ai/scripts/check-dogfood-drift.sh`
- `bash .ai/scripts/check-shims.sh`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-ai-references.sh`
- `bash .ai/scripts/measure-context-size.sh`
- `bash tests/unit/test-template-jinja-raw-braces.sh`
- `bash tests/unit/test-dogfood-drift-extra.sh`
- `bash tests/unit/test-dogfood-update-preserves-frames.sh`
- `bash tests/unit/test-audit-features-open-status.sh`

## Commandes

- `bash .ai/scripts/dogfood-update.sh` : dry-run de la synchronisation.
- `bash .ai/scripts/dogfood-update.sh --apply` : applique le rendu Copier minimal au runtime du repo source.
- `bash .ai/scripts/check-dogfood-drift.sh` : compare le runtime source avec un nouveau rendu Copier minimal.

## Cross-refs

- `core/template-engine` : source du rendu Copier.
- `workflow/agent-behavior` : couche comportementale appliquée via `.ai/agent/*` et `/aic-diagnose`.

## Historique / décisions

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : nouveau script `tfvc-checkin-guard.sh` et son miroir ; `.ai/.tfignore` n'existe que dans le gabarit (rendu TFVC) ; `check-dogfood-drift.sh` vert.
- 2026-12-09 — surface traversée : `AGENTS.md`, `.ai/agent/posture.md`, `.ai/workflows/dev-annexe.md` et le skill `aic-review` portent la règle « Corriger un défaut » et ses renvois (`workflow/agent-behavior`), à l'identique de leurs copies du modèle ; `check-dogfood-drift.sh` et `check-shims.sh` PASS ; aucun changement de comportement de cette fiche.
- 2026-12-02 — surface traversée : `AGENTS.md` et son rendu runtime portent le déclencheur étendu au lancement d'un processus de fond (`workflow/agent-behavior`) ; `check-dogfood-drift.sh` et `check-shims.sh` PASS ; aucun changement de comportement de cette fiche.
- 2026-12-02 — surface traversée : `AGENTS.md` et son rendu runtime portent le condensé de restitution réécrit par `workflow/agent-behavior` ; `check-dogfood-drift.sh` et `check-shims.sh` PASS ; aucun changement de comportement de cette fiche.
- 2026-09-23 (HANDOFF workflow → core confirmé par l'utilisateur, rendus seulement) : le contrat de réponse, le rappel par tour, l'output style, `AGENTS.md` et le contrat des sous-agents reçoivent la règle « langage imposé » et l'identité des sous-agents (emoji et poste) ; runtime et miroirs template édités à l'identique, `check-dogfood-drift.sh` PASS. Fond porté par `workflow/agent-behavior` et `workflow/subagent-contract`.
- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot piste 4) : miroirs `template/.claude/skills/aic-onboard/SKILL.md.jinja` et `template/.ai/scripts/check-skills-parity.sh.jinja` alignés (éditions identiques) ; `check-dogfood-drift.sh` vert. Ligne dans la fiche, worklog scellé.
- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot pistes 2-3 aic-frame / guardrails) : miroirs `template/.claude/skills/aic-frame/workflow.md.jinja`, `template/.agents/skills/aic-frame/workflow.md.jinja`, `template/.ai/workflows/project-guardrails.md.jinja` (éditions ciblées identiques, `{{ docs_root }}` conservé) ; `.ai/guardrails.md` est source-only. `check-dogfood-drift.sh` vert. Ligne dans la fiche, worklog scellé.
- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot correctifs post-revues) : miroirs `template/.ai/scripts/build-feature-index.sh.jinja` (édition ciblée identique), `check-features.sh.jinja` (édition ciblée identique) et `aic-undo.sh.jinja` (`cp`, identique) ; `check-dogfood-drift.sh` vert. Ligne dans la fiche, worklog scellé.
- 2026-09-22 (HANDOFF core → workflow au strict nécessaire documentaire, lot workflow/auto-worklog « garde scellement », complément post-revue adverse D-H2/D-H3) : `.ai/scripts/auto-progress.sh` / `template/.ai/scripts/auto-progress.sh.jinja` (cp, identiques) ; `.ai/scripts/_lib.sh` / `template/.ai/scripts/_lib.sh.jinja` (édition ciblée identique, nouveau helper `feature_frontmatter_scalar`) ; `check-dogfood-drift.sh` vert. Ligne dans la fiche, worklog scellé. Revue n°6 (2026-09-23) : `check-features.sh` / `template/.ai/scripts/check-features.sh.jinja` (édition ciblée identique : statut vide bloquant).
- 2026-09-22 (HANDOFF core → workflow au strict nécessaire documentaire, lot workflow/auto-worklog « garde scellement ») : `.ai/scripts/auto-worklog-flush.sh` / `template/.ai/scripts/auto-worklog-flush.sh.jinja` (cp, identiques) ; `.ai/workflows/feature-update.md` / jinja et `.ai/workflows/feature-done.md` / jinja (édition ciblée identique) ; `check-dogfood-drift.sh` vert. Ligne dans la fiche, worklog scellé.
- 2026-09-22 (lot `core/aic-review-application-skill`, frame `2026-09-22-revue-smells-axes`) : miroirs `template/.ai/review/smells.md.jinja` (création), `template/.ai/review/application-review.md.jinja` et `template/.ai/scripts/adverse-review.sh.jinja` alignés octet pour octet sur le runtime ; `check-dogfood-drift.sh` OK. Ligne dans la fiche, worklog scellé.
- 2026-08-21 : HANDOFF du lot Copilot. Le registre natif runtime et son miroir sont synchronisés sur la preuve Code Review du 2026-06-18 ; aucun script dogfood ni prédicat de rendu n'est modifié.

- 2026-08-21 : HANDOFF du lot de confinement des sessions. `features-for-path.sh` et son miroir préfixent les seuls composants réservés `.` et `..` ; le rendu dogfood reste identique pour tous les identifiants ordinaires et les tests ciblés sont verts.

- 2026-08-21 : HANDOFF du lot de fraîcheur d'index. Le runtime et les miroirs ajoutent `.feature-index.checked` comme artefact volatil reconstructible ; `check-dogfood-drift.sh` et le smoke multi-profils restent verts.

- 2026-05-03 : correction du drift destination-only. Le drift check signale maintenant les fichiers runtime présents côté repo source mais absents du rendu Copier, et `dogfood-update.sh --apply` utilise `rsync --delete` avec exclusions explicites pour caches et scripts source-only. Ajout d'un test unitaire dédié.
- 2026-05-03 : dogfooding des nouveaux skills intentionnels (`aic-frame`, `aic-status`, `aic-review`, `aic-ship`) dans `.claude/skills/` et mise à jour de `.ai/index.md` / `README_AI_CONTEXT.md`.
- 2026-05-03 : dogfooding de la migration des primitives procédurales vers `.ai/workflows/` ; le runtime source exposait alors 6 skills Claude publics et 8 workflows internes partagés avec Codex.
- 2026-05-06 : dogfooding du skill `/aic-document-feature` ; le runtime source expose le workflow partagé `document-feature` et les wrappers Claude/Codex correspondants.
- 2026-05-03 : application dogfooding de la version courante au repo source. Choix conservateur : synchroniser le runtime généré, mais conserver les workflows CI source quand ils sont plus stricts que le rendu downstream.
- 2026-05-03 : ajout des scripts source-only `dogfood-update.sh` et `check-dogfood-drift.sh`. Ils rendent le template dans `/tmp`, synchronisent ou comparent les fichiers runtime, et ignorent explicitement les fichiers mainteneur source-only.
- 2026-05-03 : `features-for-path.sh` synchronisé runtime/template pour injecter en hook Claude les fiches directes + `depends_on`, et offrir un mode CLI `--with-docs` utilisable par Codex.
- 2026-05-03 : `ai-context.sh status` et `ai-context.sh brief PATH` dogfoodés côté repo source ; `README_AI_CONTEXT.md` documente le workflow quotidien Claude/Codex.
- 2026-05-03 : dogfooding des commandes `mission`, `document-delta`, `repair` et `ship-report` dans `.ai/scripts/ai-context.sh`; `README_AI_CONTEXT.md` documente désormais le cycle cadrage → édition JIT → doc delta → ship.
- 2026-05-03 : dogfood adapté au développement local dirty : `check-dogfood-drift.sh`, `dogfood-update.sh` et le smoke rendent maintenant depuis une copie temporaire sans `.git`, afin de comparer le runtime au template courant avant commit.
- 2026-05-04 : dogfooding de `ai-context.sh first-run` dans le runtime source et le template ; `check-dogfood-drift.sh` confirme l'alignement du rendu minimal.
- 2026-05-04 : dogfooding de `repair-copier-metadata` et `template-diff` dans `.ai/scripts/ai-context.sh` + `README_AI_CONTEXT.md`; `check-dogfood-drift.sh` confirme l'alignement du rendu minimal.
- 2026-05-04 : dogfooding du contexte lean Codex : `.ai/index.md` minimal, `.ai/context-ignore.md`, shims minces et `check-shims.sh` enrichi pour bloquer le retour de charges on-demand dans Pack A.
- 2026-05-04 : dogfooding du check "bible feature" (`check-feature-docs.sh`) et du template de fiche enrichi (`doc.level`, `doc.requires.*`, sections noyau + modules conditionnels).
- 2026-05-06 : `dogfood-update.sh` et `check-dogfood-drift.sh` synchronisent désormais `.agents/**`, afin que les skills Codex intentionnels restent alignés avec les skills Claude et le rendu Copier.
- 2026-05-14 : le drift check ignore les frames locaux datés `.docs/frames/YYYY-MM-DD-*.md`, qui sont des artefacts de cadrage projet et non du runtime rendu. Le template `0000-template.md` reste comparé pour détecter les dérives.
- 2026-06-19 : fix — `dogfood-update.sh --apply` supprimait les frames datés via `rsync --delete` (le rendu ne fournit que `0000-template.md`), incohérent avec l'ignore du drift check (asymétrie destructive sur des fichiers committés project-owned). Ajout de `--exclude='[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-*.md'` à la sync des frames (sous `--delete`, un exclu est protégé de la suppression). Test de non-régression `tests/unit/test-dogfood-update-preserves-frames.sh` qui exerce le vrai `--apply` sur une copie jetable.
- 2026-07-03 : ajout de `tests/unit/test-template-jinja-raw-braces.sh`, branché dans le smoke, pour bloquer toute expansion Bash `${#...}` non protégée par `{% raw %}` dans `template/**/*.jinja`.
- 2026-07-03 : A12 — ajout de `dogfood-runtime-lib.sh` comme source unique des exclusions dogfood ; `check-dogfood-drift.sh` compare le profil dogfood minimal et rend aussi `fullstack-cursor` pour couvrir les templates conditionnels.
- 2026-07-03 : fiche clôturée en `done` après validation du drift dogfood multi-profil, des gardes raw Jinja, des exclusions source-only et de la gate documentaire. Doc Impact Decision : C — fiche feature et worklog mis à jour.
- 2026-08-06 (fix) : `check-skills-parity.sh` resserré au namespace réservé `aic`/`aic-*` — même correction de périmètre que `check-shims [5/5]` (voir `core/agents-md-shim-canonical`). Les skills project-owned d'un consommateur sont hors contrat de parité : comptés dans la sortie, jamais bloquants. `tests/unit/test-check-skills-parity.sh` entre dans `touches` (il n'était couvert par aucune fiche) ; ses fixtures passent de `foo`/`bar` à `aic-foo`/`aic-bar` et 3 cas project-owned sont ajoutés. Miroirs template régénérés depuis le runtime : seules les divergences Jinja connues subsistent (`{% raw %}` sur `${#warns[@]}`, `project_name`, boucle `scopes`).
- 2026-08-07 (correction post-review restitution) : `.claude/output-styles/**` entre explicitement dans la synchronisation `dogfood-update` et la comparaison `check-dogfood-drift`. `test-dogfood-drift-extra.sh` provoque une divergence de l'output style et exige le diagnostic ciblé avant de restaurer la fixture.
- 2026-08-08 (diagnostic R3, Fix B) : **`.codex/**` entre dans le dogfood.** Depuis le flip `enable_codex_hooks: true` (2026-08-07), le profil de rendu minimal produit `.codex/hooks.json` alors que le repo source ne l'avait pas — écart réel mais **invisible**, car `compare_tree` ne couvrait pas `.codex` et le sanity check du profil conditionnel `codex-hooks` ne regarde que le rendu, jamais le runtime. Prouvé par un rendu du worktree (copie rsync hors `.git`, comme `render_profile`) : `.codex/hooks.json` présent côté rendu, absent côté repo. Conséquence pratique au-delà du dogfood : Codex travaillait sur ce repo **sans reminder par tour ni gate Stop**, alors que Claude les avait — asymétrie retenue comme amplificateur causal dans le diagnostic R3. `compare_tree ".codex"` ajouté à `check-dogfood-drift.sh`, `run_rsync` correspondant à `dogfood-update.sh`, et `.codex/hooks.json` versionné au runtime.
- 2026-09-08 (HANDOFF workflow → core, lot transparence de `workflow/agent-behavior`) : rendus runtime `.ai/reminder.md` (+1 ligne « Transparence »), `.ai/agent/response-style.md`, `.ai/agent/initiative-contract.md` et `.ai/workflows/subagent-contract.md` alignés sur leurs miroirs template. Propagation mécanique, aucun mécanisme dogfood modifié ; `check-dogfood-drift.sh` PASS sur les trois profils.
- 2026-09-10 (HANDOFF workflow → core, lot échelle de coût des modèles de `workflow/agent-behavior`) : rendus runtime `.claude/output-styles/aic-restitution.md` et `AGENTS.md` réalignés sur leurs sources après réécriture d'une ligne du condensé (812 → 888 caractères, 11 lignes inchangées). Propagation mécanique, aucun mécanisme dogfood modifié ; `check-dogfood-drift.sh` PASS sur les trois profils et `tests/smoke-test.sh` PASS.
- 2026-09-10 (HANDOFF workflow → core, fix `workflow/agent-behavior` — clarification modèle conseillé) : rendus runtime `.claude/output-styles/aic-restitution.md` et `AGENTS.md` réalignés après correction de la même ligne (formule imposée et clause de non-changement du modèle de session restaurées ; condensé 924 → 1094 caractères, 11 lignes inchangées). Propagation mécanique, aucun mécanisme dogfood modifié ; `check-dogfood-drift.sh` PASS sur les trois profils.
- 2026-09-11 (HANDOFF workflow → core, lot frontière de délégation de `workflow/agent-behavior`) : rendus runtime `.claude/output-styles/aic-restitution.md` et `AGENTS.md` réalignés après la même édition du condensé (11 → 12 lignes). Propagation mécanique, aucun mécanisme dogfood modifié ; `check-dogfood-drift.sh` PASS sur les trois profils.
- 2026-10-04 : `.ai/project/config.yml` reçoit la configuration du dogfood d'`aic-dev` (`debate.*`, `quality.full_test_cmd`, `delivery.pr_create_cmd`) et `.ai/project/scripts/github-pr-create.sh` (ouverture de PR GitHub par l'API) ; project-owned, hors drift.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/context-ignore.md`, `.ai/index.md`, `.ai/reminder.md`, `.ai/rules/quality.md`, `AGENTS.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : `.ai/index.md` et `.ai/reminder.md` emploient `features-search.sh -- <mots>`.
- 2026-10-17 (après la reprise) : `dogfood-runtime-lib.sh` ignore les points de contrôle temporaires de l'index (`.ai/.feature-index.checked.XXXXXX`) laissés par un processus interrompu ; ils provoquaient une fausse dérive jusqu'à leur nettoyage (10 minutes par `build-feature-index.sh`, 60 par `_lib.sh`). Le motif est exclu de la copie source, de la synchronisation `dogfood-update.sh --apply` et de la comparaison. Cas ajoutés à `test-dogfood-drift-extra.sh` (comparaison, échoue sans le correctif) et à `test-dogfood-update-preserves-frames.sh` (le fichier survit à `--apply`).
- 2026-10-18 (HANDOFF depuis `workflow/agent-behavior`, lot sources des réponses, go du mainteneur) : `.ai/reminder.md` et `.ai/agent/response-style.md` reçoivent la règle « Sources : » ; miroirs du modèle alignés dans le même lot ; aucun code de synchronisation modifié.
- 2026-10-18 (HANDOFF depuis `workflow/aic-release`, go du mainteneur sur l'état du parc) : `dogfood-runtime-lib.sh` déclare `scripts/aic-fleet-status.sh` source-only (exclusion de la copie, liste des extras ignorés, note), comme `aic-release.sh` ; aucune autre logique de synchronisation modifiée.
- 2026-10-18 (HANDOFF depuis `product/agent-efficacy-benchmark`) : `.ai/project/utility-roots.json` reçoit la racine `bench-python` ; fichier propre au dépôt source (`.ai/project/` exclu de la copie d'exécution), aucun effet sur la synchronisation.
- 2026-11-26 : pointeur vers `.ai/workflows/business-knowledge.md` ajouté à `.ai/index.md` (ligne Knowledge hub) et à son miroir ; aucun code de synchronisation modifié.
- 2026-11-27 : `test-dogfood-drift-extra.sh` copiait le dépôt avec sa propre liste d'exclusions, recopiée à la main et incomplète : elle n'écartait pas les points de contrôle temporaires de l'index (`.ai/.feature-index.checked.XXXXXX`). Quand un autre test en créait puis en effaçait un pendant la copie, rsync échouait (code 23) et le test tombait par intermittence dans la suite parallèle, puis repassait seul (vu le 2026-11-27). Le test réutilise désormais `DOGFOOD_SOURCE_COPY_RSYNC_EXCLUDES` de `dogfood-runtime-lib.sh`, la liste commune de `check-dogfood-drift.sh` et `dogfood-update.sh` (choix **réutiliser**, `.ai/rules/utility-reuse.md`). Preuve : avec un point de contrôle illisible dans `.ai/`, l'ancienne copie échoue (code 23) et la nouvelle passe, de même que le test complet.
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : `.ai/index.md` (et miroir) cite `knowledge copies` et `check-links --copies` à la ligne Knowledge hub ; aucun code de synchronisation modifié, `check-dogfood-drift` aligné.
- 2026-11-30 (reliquat noté par `core/feature-reference-lifecycle-accuracy`, accord utilisateur) : `audit-features.sh` (et son miroir) compte une fiche `planned` comme ouverte dans la couverture d'un scope, comme `draft` et `active` ; `done`, `deprecated` et `archived` restent exclus. Test `tests/unit/test-audit-features-open-status.sh` (rouge avant, vert après), qui vérifie aussi l'identité du miroir hors balises `{% raw %}`. Défaut distinct relevé puis corrigé à la demande de l'utilisateur : sous bash 3.2 avec `set -u`, le script échouait (« unbound variable ») quand aucun fichier n'était orphelin, car il parcourait la liste vide pour regrouper les orphelins ; le regroupement vient désormais après la sortie « Aucun orphelin détecté », et le test couvre ce cas (rouge avant, vert après).
- 2026-11-27 (HANDOFF depuis `core/starter-go-api`) : `.ai/scripts/check-features.sh` et son miroir `template/.ai/scripts/check-features.sh.jinja` reçoivent la même correction de lecture des listes YAML (le miroir échappe l'exemple par `{% raw %}`) ; `.ai/project/utility-roots.json` reçoit la racine `starter-go`, fichier propre au dépôt source ; `check-dogfood-drift.sh` vert, aucun code de synchronisation modifié.
- 2026-12-03 (traversée par `workflow/knowledge-reference-extraction`) : `.ai/workflows/business-knowledge.md` et son miroir gagnent une sous-section documentaire « Rédaction » des références ; aucun comportement de cette fiche ne change.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/project/config.yml`. Comportement propre à cette fiche inchangé.
- 2026-12-19 (HANDOFF depuis `quality/doc-freshness`, accord utilisateur ; règles contradictoires, sujets 1 et 6, `docs/audit/2026-12-19-inventaire-regles.md`) : `.ai/reminder.md` dit « un scope par tâche » ; `.ai/scripts/audit-features.sh` refuse `--apply` et n'écrit plus aucune fiche, à l'identique de son miroir (`workflow/feature-audit`).
- 2026-12-20 (lot `core/aic-review-adverse-ai`, mode contre-avis) : miroirs `adverse-review.sh.jinja` et `_lib.sh.jinja` alignés ; `check-dogfood-drift.sh` vert.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `check-commit-features.sh` appelle la barrière de livraison en dernier, et `post-commit` l'appelle avant la baseline ; miroirs alignés, comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : miroirs de `check-delivery-barrier.sh`, `check-baseline-regression.sh`, `check-review-evidence.sh`, `docs-baseline.sh`, `aic.sh`, `pre-push` et du README des hooks alignés ; `check-dogfood-drift.sh` vert.
- 2026-12-20 (lot `core/aic-review-adverse-ai`, dépôt de la preuve) : miroir `adverse-review.sh.jinja` aligné ; `check-dogfood-drift.sh` vert.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `compare_tree` (`check-dogfood-drift.sh`, deux boucles), `check-ai-references.sh`, `check-shims.sh` et les autres scripts de la liste. Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
- 2026-12-25 (traversée par `workflow/stop-turn-doc-gate`) : délai du hook `Stop` porté à 120 s dans `.codex/hooks.json` et son gabarit ; `check-dogfood-drift.sh` vert.
- 2026-12-25 (traversée par `quality/gate-rapide`) : `check-dogfood-drift.sh` lance ses six rendus ensemble et compare d'abord octet à octet ; `AIC_DOGFOOD_RENDERS` réutilise les rendus d'un passage à l'autre dans son test. Miroir `response-style.md.jinja` aligné. `test-github-pr-create.sh` : la doublure de Git lit son entrée ; sans cela, le test échouait parfois sur une machine chargée.
- 2026-12-29 (traversée par `workflow/aic-dev-skill`, noms de modèle par défaut des relectures) : `.ai/project/config.yml` remplace deux noms refusés par Codex (`gpt-5.5`, `gpt-5.6-sol`) par `gpt-5.6-luna` et `gpt-6-astra` ; `dev.md` et sa copie du gabarit suivent ; aucun changement de comportement de cette fiche.
