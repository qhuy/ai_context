# Worklog — core/dogfood-runtime-sync

## 2026-10-09 — tables de revue du dépôt dogfood

- `.ai/project/config.yml` reçoit `debate.review_trivial|standard|risky` (codex `gpt-5.5`, `gpt-5.6-sol`, `gpt-6-astra` ; alias claude `haiku`, `sonnet`, `opus`), requis depuis le refus des anciennes clés seules par `aic-dev-probe.sh` (workflow/aic-dev-skill, 2026-10-09). `check-dogfood-drift.sh` reste vert (`.ai/project/` hors drift).

## 2026-10-06 — synchronisation de la décision 19

- Les scripts, workflows et skills modifiés pour `workflow/aic-dev-skill` ont été reportés dans leurs gabarits distribués.
- Écart d'environnement restant : les copies runtime `.agents/skills/aic-review` et `aic-ship` sont en lecture seule dans ce worktree ; leurs gabarits sont à jour.

## 2026-05-04 — freshness
- Impact documentaire : `.ai/workflows/feature-new.md` et `.docs/FEATURE_TEMPLATE.md` restent compatibles avec le runtime dogfood.
- Changement porté par `workflow/feature-granularity`.
- Validation associée : quality gate `workflow/feature-granularity` PASS.

## 2026-05-04 — freshness
- Impact documentaire : `.ai/workflows/feature-new.md` ajoute une validation explicite avant écriture sans changer les invariants dogfood.
- Changement porté par `workflow/feature-new-approval-step`.
- Validation associée : `check-features.sh` et `check-feature-docs.sh workflow/feature-new-approval-step` PASS.

## 2026-05-04 — dogfood
- `bash .ai/scripts/dogfood-update.sh --apply` exécuté après propagation des règles feature-new dans le template Copier.
- Drift initial détecté sur `.ai/workflows/feature-new.md` et `.docs/FEATURE_TEMPLATE.md`, puis résolu après mise à jour des fichiers `template/...`.
- Validations associées : `check-dogfood-drift.sh`, `check-shims.sh`, `check-features.sh` PASS.

## 2026-05-05 — freshness
- Impact transversal : l'overlay projet stable ajoute `.ai/OWNERSHIP.md`, `.ai/templates/project-overlay/README.md` et adapte les scripts dogfood pour préserver `.ai/project/**`.
- Validation associée : dogfood-update appliqué puis `check-dogfood-drift.sh`, `check-shims.sh`, `check-features.sh` PASS.

## 2026-05-06 — dogfood
- `bash .ai/scripts/dogfood-update.sh --apply` exécuté après ajout de `document-feature` au template.
- Runtime synchronisé : `.ai/workflows/document-feature.md`, `.claude/skills/aic-document-feature/**`, `.agents/skills/aic-document-feature/**`, `README_AI_CONTEXT.md`.
- Validation prévue : `check-dogfood-drift.sh`, `check-shims.sh`, `check-features.sh`.

## 2026-05-06 — freshness commit
- Impact couvert : runtime `.ai/workflows/**`, `.claude/skills/**`, `.agents/skills/**` et `README_AI_CONTEXT.md` synchronisés.
- Aucun changement sur le contrat source-only de dogfood.
- Validation associée : `check-dogfood-drift.sh`, `check-shims.sh`, smoke-test PASS.
## 2026-05-06 — freshness
- Intent : documenter l'impact du renommage runtime `ai-context.sh` -> `aic.sh` sur les surfaces dogfoodées.
- Validation : couvert par `check-shims`, `check-features` et `tests/smoke-test.sh`.

## 2026-05-06 — retours review
- Intent : garder le runtime dogfoodé aligné avec les corrections staged-delta et surface `aic`.
- Fichiers/surfaces : `.ai/scripts/aic.sh`, `.ai/scripts/review-delta.sh`, `.ai/scripts/check-feature-freshness.sh`.
- Décision : les suppressions et renommages staged restent visibles dans les rapports et contrôles du runtime source.
- Validation : prévue via `bash -n`, `check-shims`, `check-feature-freshness --staged --strict`.

## 2026-05-06 21:46 — dogfood skills
- Audit skills relu côté runtime dogfoodé : wrappers Codex/Claude minces, workflows canoniques sous `.ai/workflows/`, Pack A toujours lean.
- Derniers commits vérifiés : surfaces runtime/template touchées (`aic.sh`, `review-delta.sh`, `check-feature-freshness.sh`, `document-feature`, skills Claude/Codex, `README_AI_CONTEXT.md`).
- Validation : `dogfood-update.sh` dry-run PASS, `check-dogfood-drift.sh` PASS, `check-shims.sh` PASS, `check-features.sh` PASS, `measure-context-size.sh` à 2627 chars.
- Décision : pas de `dogfood-update.sh --apply` nécessaire, le runtime source est déjà aligné avec le rendu Copier minimal ; les écarts `*.jinja` vs fichiers rendus sont des substitutions attendues (`{{ docs_root }}`, raw Jinja, variables projet).
- Dette hors scope primaire : `workflow/intentional-skills` reste à remettre au format documentaire strict (`Résumé`, `Périmètre`, `Invariants`, `Décisions`, `Validation`).

## 2026-05-06 21:57 — dogfood skills
- Impact runtime/template : workflows `aic` et `aic-frame`, wrappers Codex procéduraux, templates `.agents/.claude` et message Copier.
- Décision : garder runtime et template synchronisés pendant le resserrage de la surface skills.
- Validation : `check-dogfood-drift.sh` et `dogfood-update.sh` dry-run à relancer après édition.

## 2026-05-06 22:46 — auto
- Fichiers modifiés :
  - .agents/skills/aic-feature-done/SKILL.md
  - .agents/skills/aic-feature-done/workflow.md
  - .agents/skills/aic-feature-handoff/SKILL.md
  - .agents/skills/aic-feature-handoff/workflow.md
  - .agents/skills/aic-feature-new/SKILL.md
  - .agents/skills/aic-feature-new/workflow.md
  - .agents/skills/aic-feature-resume/SKILL.md
  - .agents/skills/aic-feature-resume/workflow.md
  - .agents/skills/aic-feature-update/SKILL.md
  - .agents/skills/aic-feature-update/workflow.md
  - .agents/skills/aic-frame/workflow.md
  - .agents/skills/aic-quality-gate/SKILL.md
  - .agents/skills/aic-quality-gate/workflow.md
  - .agents/skills/aic-ship/SKILL.md
  - .agents/skills/aic-status/SKILL.md
  - .claude/skills/aic-frame/workflow.md
  - .claude/skills/aic-ship/SKILL.md
  - .claude/skills/aic-status/SKILL.md

## 2026-05-07 — freshness
- Impact indirect : `_lib.sh` et `review-delta.sh` (runtime + templates) étendus pendant l'implémentation de `quality/review-delta-uncommitted-coverage`.
- Aucun changement sur le dogfood-update.sh ni la sémantique de drift. `check-dogfood-drift` PASS.

## 2026-05-06 23:57 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/review-delta.sh

## 2026-05-07 00:06 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/review-delta.sh

## 2026-05-07 00:11 — auto
- Fichiers modifiés :
  - .ai/scripts/review-delta.sh

## 2026-05-07 — freshness
- Impact indirect : `_lib.sh` et `features-for-path.sh` (runtime + templates) étendus
  pour matcher path-aware + ranking (livraison Phase 2 #2).
- Validation : check-dogfood-drift PASS.

## 2026-05-07 01:00 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/features-for-path.sh

## 2026-05-07 01:10 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/features-for-path.sh

## 2026-05-07 01:16 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh

## 2026-05-07 — freshness
- Impact direct : 2 nouveaux scripts (`context-relevance-log.sh`, `context-relevance-report.sh`) + templates correspondants + modifs hooks `features-for-path.sh`, `auto-worklog-log.sh`, `.claude/settings.json` + `.ai/.gitignore` + exclusions `check-dogfood-drift.sh` (livraison Phase 2 #3).
- Validation associée : `check-dogfood-drift.sh` PASS.

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .ai/.gitignore
  - .ai/scripts/auto-worklog-log.sh
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/scripts/context-relevance-log.sh
  - .ai/scripts/context-relevance-report.sh
  - .ai/scripts/features-for-path.sh
  - .claude/settings.json

## 2026-05-07 14:45 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh

## 2026-05-07 14:53 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh

## 2026-05-07 — freshness
- Impact direct : `.ai/scripts/auto-progress.sh` modifié pour utiliser `is_structural_feature_edit` (livraison Phase 2 #4).
- Parité template appliquée : `_lib.sh.jinja` + `auto-progress.sh.jinja`.
- Validation : check-dogfood-drift PASS.

## 2026-05-07 17:33 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/auto-progress.sh

## 2026-05-07 18:04 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/auto-progress.sh

## 2026-05-07 — freshness
- Impact direct : `auto-worklog-log.sh` modifié pour filtrer via `is_structural_feature_edit` (livraison Phase 2 #5). Parité template.

## 2026-05-08 — stabilisation drift README
- Intent : retirer le drift runtime cause par une note locale dans `README_AI_CONTEXT.md`.
- Changement : note mainteneur deplacée vers `PROJECT_STATE.md`; le README runtime redevient strictement aligne avec le rendu Copier.
- Ajustement template : whitespace de la boucle `agents` dans `template/README_AI_CONTEXT.md.jinja` resserre pour produire le meme rendu que le dogfood runtime.
- Validation : `check-dogfood-drift.sh` PASS local.

## 2026-05-11 — aic-frame durable
- Intent : dogfooder la nouvelle sortie `aic-frame` durable dans les wrappers runtime et templates.
- Changement : runtime Claude/Codex et templates alignes sur challenge IA, routage enum et `execution_ref`.
- Validation : `check-dogfood-drift.sh` PASS ; smoke complet PASS sur copie Git propre.

## 2026-05-12 — alignement README dogfood
- Impact : `README_AI_CONTEXT.md` reste synchronise avec le rendu template apres retrait du drift local.
- Validation : `check-dogfood-drift.sh` PASS.

## 2026-05-12 — impact partagé contrat lock index

- Fichiers/surfaces : `.ai/scripts/_lib.sh`.
- Contexte : `quality/index-lock-contract` corrige `with_index_lock` pour echouer explicitement au timeout au lieu d'executer sans verrou.
- Impact : le runtime dogfood conserve une ecriture d'index protegee et verifiee par `check-dogfood-drift`.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-12 — impact Q4 régressions ciblées

- Surface : `.ai/scripts/check-commit-features.sh`.
- Impact : correction minimale du parsing heredoc revelee par la couverture ciblee Q4 ; le guard runtime reste aligne avec le template.
- Validation : `bash .ai/scripts/check-dogfood-drift.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : synchronisation dogfood runtime/template des nouveaux contrats workflow, du check `check-agent-config.sh`, du branchement `doctor`, de la quality gate et des workflows CI.
- HANDOFF : changements `workflow` et `quality` propages dans `template/` via le scope `core`.
- Validation : `check-dogfood-drift.sh`, `doctor` et smoke-test PASS avant revue finale.

## 2026-05-12 — frames dogfood
- Impact direct : `.docs/frames/**` rejoint les surfaces synchronisees et comparees par le dogfood runtime.
- Test : `tests/unit/test-dogfood-drift-extra.sh` detecte maintenant un drift sur `.docs/frames/0000-template.md`.
- Validation prévue : test unitaire dogfood, `check-dogfood-drift`, `check-shims`, `check-features`.
# Worklog — core/dogfood-runtime-sync

## 2026-05-14 — implement / frames locaux source-only

- Ajustement du drift check pour ignorer les frames locaux datés `.docs/frames/YYYY-MM-DD-*.md`.
- Le frame template `0000-template.md` reste comparé au rendu Copier, donc le contrat de dogfooding du runtime est conservé.
- Ajout d'une assertion dans `tests/unit/test-dogfood-drift-extra.sh`.
- Contexte : l'officialisation du cadrage `product/ai-context-stability-migration` crée un frame durable repo-local qui ne doit pas être rendu dans les projets downstream.

## 2026-06-01 — HANDOFF depuis quality (audit U1) : rsync dans test-dogfood-drift-extra

- HANDOFF reçu depuis le batch quality/test-infra. `tests/unit/test-dogfood-drift-extra.sh` (possédé par cette feature) : clone `cp -R .` → `rsync --exclude=.git`. Assertions de drift inchangées.
- Aucun changement de `check-dogfood-drift.sh` ni du contrat de dogfooding.
- Validation : `test-dogfood-drift-extra.sh` PASS (3s).

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - tests/unit/test-dogfood-drift-extra.sh

## 2026-06-01 14:22 — auto
- Fichiers modifiés :
  - .ai/scripts/review-delta.sh

## 2026-06-01 — HANDOFF depuis quality : pr-report runtime/template

- HANDOFF reçu depuis `quality/pr-report`.
- Surface dogfood : `.ai/scripts/pr-report.sh` et `template/.ai/scripts/pr-report.sh.jinja` restent synchronisés sur la correction perf/json.
- Aucun changement du contrat global de drift ; validation portée par les checks dogfood et le test pr-report.

## 2026-06-01 — HANDOFF depuis quality : ownership .gitignore runtime

- HANDOFF reçu depuis l'audit `pr-report` du delta journalier.
- `.gitignore` rejoint les surfaces directes de `core/dogfood-runtime-sync` pour couvrir les exclusions locales du runtime dogfoodé, notamment les verrous `.claude/*.lock`.
- Aucun changement fonctionnel du runtime ; correction de traçabilité feature mesh.

## 2026-06-01 22:26 — auto
- Fichiers modifiés :
  - .ai/scripts/pr-report.sh

## 2026-06-01 22:47 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/pr-report.sh

## 2026-06-02 00:27 — auto
- Fichiers modifiés :
  - .agents/skills/aic/SKILL.md
  - .claude/skills/aic/SKILL.md

## 2026-06-02 10:13 — auto
- Fichiers modifiés :
  - .agents/skills/aic-ship/SKILL.md
  - .claude/skills/aic-ship/SKILL.md

## 2026-06-19 11:47 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-19-project-overlay-scope-registry.md

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/OWNERSHIP.md
  - .ai/index.md
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/templates/project-overlay/README.md

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/templates/project-overlay/README.md

## 2026-06-19 — fix frames préservés par --apply
- Bug : `dogfood-update.sh --apply` supprimait `.docs/frames/AAAA-MM-JJ-*.md` (rsync `--delete`, rendu ne fournit que `0000-template.md`). Asymétrie avec le drift check qui les ignore. Détecté pendant le chantier overlay (frames restaurés via git).
- Fix : `--exclude='[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-*.md'` sur la sync des frames (ligne ~99 de dogfood-update.sh).
- Test : `tests/unit/test-dogfood-update-preserves-frames.sh` (exerce le vrai `--apply` sur copie jetable, skip si copier absent) ; enregistré dans `tests/smoke-test.sh` ([0d2]) ; CI le globe déjà via `tests/unit/*.sh`.

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - .ai/scripts/dogfood-update.sh
## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - .ai/scripts/check-features.sh

## 2026-06-26 11:17 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/check-feature-freshness.sh

## 2026-06-26 11:34 — auto
- Fichiers modifiés :
  - .ai/quality/QUALITY_GATE.md
  - .ai/scripts/stop-doc-gate.sh
  - .ai/scripts/stop-sequence.sh
  - .claude/settings.json

## 2026-06-26 11:43 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-06-26 — couverture incidente (workflow/codex-hooks-parity)
- Édition de `.ai/workflows/codex-hooks-parity.md` (+ jinja mirroir) — couvert par le glob `.ai/**` / `template/**` de cette feature. Parité runtime↔template préservée (recette parité fraîcheur Codex). Aucun changement du contrat dogfood.

## 2026-06-26 15:03 — auto
- Fichiers modifiés :
  - .ai/workflows/codex-hooks-parity.md

## 2026-06-26 — couverture incidente (workflow/auto-worklog fix churn date)
- Surface partagée touchée (tests/smoke-test.sh, gabarit flush, ou tests/unit) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 16:56 — auto
- Fichiers modifiés :
  - .ai/scripts/auto-worklog-flush.sh

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - .ai/scripts/fiche-consolidation-nudge.sh
  - .ai/workflows/feature-update.md
  - .claude/settings.json

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - .ai/scripts/check-touches-breadth.sh
  - .ai/workflows/quality-gate.md

## 2026-06-26 — couverture incidente (core/feature-index-cache fix robustesse)
- Surface partagée touchée (build-feature-index.sh + jinja, tests, ou tests/smoke-test.sh) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 20:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh

## 2026-06-28 22:05 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-28-audit-strategique-remediation.md

## 2026-06-28 — guardrails.md projet-spécifique + exclusion drift (Phase 0 audit : B0 + A4)
- Création `.ai/guardrails.md` (runtime, projet-spécifique) : non-goals ai_context, glossaire, et règle de gouvernance **B0** (budget méta-process) décidée dans le frame 2026-06-28. Corrige A4 (fichier référencé par l'index Pack A mais absent).
- `check-dogfood-drift.sh` : `.ai/guardrails.md` ajouté aux exclusions (projet-spécifique, même catégorie que `.ai/project/**`) + ligne de transparence en sortie. Drift ✅ aligné.
- Squelette template couvert par core/template-engine (`template/.ai/guardrails.md.jinja`).
- Fichiers : .ai/guardrails.md, .ai/scripts/check-dogfood-drift.sh

## 2026-06-28 — frame remédiation : avancement Phase 0
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` : section Avancement + next_hint mis à jour (Phase 0 close). Aucun changement runtime.

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- `build-feature-index.sh.jinja` touché via glob `touches:`. Aucun changement propre à cette feature. (Taxe sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (frame remédiation : avancement A1/A2)
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` mis à jour (avancement Phase 1). Aucun changement de comportement.

## 2026-06-28 — couverture incidente (A9 : anti-churn auto-worklog)
- Surface partagée touchée (auto-worklog-log/flush, .ai/.gitignore ou tests/unit/**) via glob/touches:. Aucun changement de comportement propre à cette feature. (Taxe sur-couverture — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (frame remédiation : avancement 2e vague + A9)
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` mis à jour. Aucun changement de comportement.

## 2026-06-28 23:10 — auto
- Fichiers modifiés :
  - .ai/scripts/auto-worklog-flush.sh
  - .ai/scripts/auto-worklog-log.sh
  - .docs/frames/2026-06-28-audit-strategique-remediation.md

## 2026-06-29 10:46 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh

## 2026-06-28 — couverture incidente (frame remédiation : C1 cadré + fiche)
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` mis à jour (C1 cadré, fiche créée). Aucun changement de comportement.

## 2026-06-29 — couverture incidente (C1 : shims derives d AGENTS.md)
- Surface partagee touchee (shims AGENTS.md/CLAUDE.md ou gabarits). Aucun changement de comportement propre a cette feature.

## 2026-06-29 — couverture incidente (frame remediation : C1 core livre)
- Frame mis a jour (C1 implemente). Aucun changement de comportement.

## 2026-06-29 11:39 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-28-audit-strategique-remediation.md
  - AGENTS.md

## 2026-08-07 — HANDOFF restitution : output styles dans le dogfood
- Intent : fermer le trou où `.claude/output-styles/**` était rendu par Copier mais absent de `dogfood-update` et de `check-dogfood-drift`.
- Fichiers/surfaces : `.ai/scripts/dogfood-update.sh`, `.ai/scripts/check-dogfood-drift.sh`, `tests/unit/test-dogfood-drift-extra.sh`, fiche `core/dogfood-runtime-sync`.
- Décision : synchronisation avec `rsync --delete` comme les autres arbres runtime ; comparaison destination/source complète dans le drift.
- Validation : test négatif ajouté (dérive volontaire de `aic-restitution.md`) et PASS ; `check-dogfood-drift` et smoke complet PASS.
- Next : aucune action core immédiate.
  - CLAUDE.md

## 2026-06-29 — couverture incidente (frame remediation : C2c livre)
- Frame mis a jour (C2c fait, C2a/b routes vers feature-mesh). Aucun changement de comportement.

## 2026-06-29 11:57 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-28-audit-strategique-remediation.md

## 2026-06-29 — couverture incidente (C2b : reconciliation id schema/checker)
- Surface partagee touchee (check-features.sh via .ai/** ou touches:, ou tests/unit/**). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (frame remediation : C2b livre)
- Frame mis a jour (C2b fait, C2a = enhancement a cadrer). Aucun changement de comportement.

## 2026-06-29 — fix regression : .session-docs.log dans les exclusions drift
- Le marqueur volatil .ai/.session-docs.log (introduit par A9/auto-worklog) etait gitignore mais PAS dans les exclusions de check-dogfood-drift → drift le flaguait extra-runtime, cassant test-dogfood-drift-extra ET test-project-overlay (qui rsync le repo + lancent drift).
- Fix : ajout .session-docs.log au rsync --exclude ET a is_ignored_runtime_extra de check-dogfood-drift.sh (a cote des autres .session-*).
- Verif : 27/27 unit PASS, drift aligne. (Bug de mon propre A9 — aligne les exclusions partout : gitignore + drift.)
- Fichiers : .ai/scripts/check-dogfood-drift.sh

## 2026-06-29 — couverture incidente (C2a-doc : role du schema)
- Surface partagee touchee (feature.schema.json via .ai/** ou touches:). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (clôture frame : C2a-doc + A7)
- Frame mis a jour (C2a resolu, cloture session). Aucun changement de comportement.

## 2026-06-29 — couverture runtime/template (P0 audit hebdo)
- Runtime et miroirs `.jinja` synchronises pour `check-features.sh` et `check-commit-features.sh` dans les commits P0.
- Ajout de tests unitaires et branchement smoke ; `check-dogfood-drift.sh` repasse vert apres patch.

## 2026-06-29 — couverture runtime/template (finding #3 : YAML strict)
- `check-features.sh` + miroir `.jinja` durcis : validation YAML stricte du frontmatter (yq, parité `build-feature-index.sh`). Parité runtime↔template vérifiée, `check-dogfood-drift` aligné. Aucun changement propre au contrat de sync ; couverture via `.ai/**`.

## 2026-06-29 — couverture parité incidente (finding #6 : docstring auto-worklog-flush)
- Correction commentaire-seul de `auto-worklog-flush.sh` + miroir `.jinja` (parité maintenue). Couverture via `.ai/**` / `template/**` ; aucun changement de contrat de sync propre.

## 2026-06-29 — couverture incidente (finding #6 : fraîcheur du frame)
- `updated_at` + `next_hint` du frame de remédiation rafraîchis. Aucun changement de contrat de sync propre.

## 2026-06-29 — couverture parité incidente (A13 : Kahn dans check-features)
- Détection de cycles `check-features.sh` : DFS récursive exponentielle → tri topologique de Kahn (O(V+E)). Runtime + miroir `.jinja` (parité maintenue). Aucun changement de contrat de sync propre.

## 2026-06-29 18:56 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-06-30 — pilots préservés par dogfood
- `dogfood-update.sh` préserve les registres datés `.docs/pilots/YYYY-MM-DD-*.md` sous `--delete`.
- `check-dogfood-drift.sh` compare le template pilot `0000-template.md` et ignore les registres datés project-owned.
- Reclassification freshness `(a')` : `dogfood-update.sh` et `check-dogfood-drift.sh` deviennent des propriétaires exacts de `core/dogfood-runtime-sync`; les features consommatrices passent en `touches_shared`.

## 2026-06-30 17:55 — auto
- Fichiers modifiés :
  - .ai/scripts/check-features.sh

## 2026-07-02 — couverture runtime pre-turn-reminder R1

- Surface dogfoodée : `.ai/scripts/pre-turn-reminder.sh`, `.ai/scripts/measure-context-size.sh` et leurs miroirs `.jinja`.
- Changement fonctionnel porté par `workflow/pre-turn-reminder` : les reverse deps sortent du hook `UserPromptSubmit`; `measure-context-size.sh` garde une ligne `reverse_deps` pour prouver `chars=0`.
- Validation attendue : `check-dogfood-drift.sh` doit rester vert après mise à jour du miroir `.jinja`.

## 2026-07-02 — validation runtime/template R1

- `check-dogfood-drift.sh` PASS : runtime dogfood aligné avec le rendu Copier minimal.
- `tests/smoke-test.sh` PASS : le rendu template embarque le reminder allégé et la compensation JIT.

## 2026-07-02 — couverture runtime/template R2

- Surface dogfoodée : `.ai/scripts/features-for-path.sh` et son miroir `.jinja`.
- Changement fonctionnel porté par `quality/features-for-path-ranking-and-matcher-correctness` : ajout d'une pénalité de ranking issue du tracker local.
- Validation : `check-dogfood-drift.sh` PASS après miroir template.

## 2026-07-03 — garde raw Jinja pour expansions Bash

- Ajout de `tests/unit/test-template-jinja-raw-braces.sh` : scan portable Bash/AWK de `template/**/*.jinja`, échec si une expansion Bash `${#...}` apparaît hors bloc `{% raw %}`.
- Branchement dans `tests/smoke-test.sh` via `quality/smoke-test` pour rejouer la garde avant les assertions de scaffold.
- Objectif A11 : détecter au plus tôt les templates capables de casser Copier quand Jinja interprète `{#` comme début de commentaire.
- Validation : `test-template-jinja-raw-braces` PASS, shellcheck PASS, `check-feature-docs --strict core/dogfood-runtime-sync` PASS, `check-dogfood-drift` PASS, `tests/smoke-test.sh` PASS, `check-features --no-write` PASS, `check-feature-freshness --worktree --strict` PASS, `git diff --check` PASS.

## 2026-07-03 — A12 : exclusions dogfood centralisées + drift multi-profil

- Ajout de `.ai/scripts/dogfood-runtime-lib.sh` (source-only) : source unique des exclusions `rsync` et des ignores runtime pour `dogfood-update.sh` et `check-dogfood-drift.sh`.
- `dogfood-update.sh --apply` exclut désormais les mêmes fichiers source-only/volatils que le drift, notamment `.ai/guardrails.md`, `.ai/.session-docs.log` et le helper dogfood lui-même.
- `check-dogfood-drift.sh` garde la comparaison stricte du profil dogfood minimal, puis rend le profil conditionnel `fullstack-cursor` (`fullstack`, `strict`, `fullstack-dotnet-react`, agents Claude/Codex/Cursor/Gemini/Copilot) pour attraper les erreurs Jinja hors profil minimal.
- Tests renforcés : `test-dogfood-drift-extra.sh` exige le rendu `fullstack-cursor`; `test-dogfood-update-preserves-frames.sh` prouve que les frames/pilots datés, `.ai/guardrails.md`, `.ai/.session-docs.log` et `dogfood-runtime-lib.sh` survivent à `--apply`.
- Validation : `bash -n` PASS ; `shellcheck -S error` PASS ; `test-dogfood-drift-extra` PASS ; `test-dogfood-update-preserves-frames` PASS ; `check-feature-docs --strict core/dogfood-runtime-sync` PASS ; `check-dogfood-drift` PASS (`dogfood-minimal` + `fullstack-cursor`) ; `check-features --no-write` PASS avec warnings OKF historiques ; `check-feature-freshness --worktree --strict` PASS ; `git diff --check` PASS ; `tests/smoke-test.sh` PASS.

## 2026-07-03 — done
- Intent : clôture documentaire de `core/dogfood-runtime-sync`.
- Fichiers/surfaces : `.docs/features/core/dogfood-runtime-sync.md`, `.docs/features/core/dogfood-runtime-sync.worklog.md`.
- Décision : statut `done` ; la synchronisation runtime, les exclusions source-only, la garde raw Jinja et le drift multi-profil sont livrés et validés.
- Doc Impact Decision : C — fiche feature et worklog mis à jour.
- Validation prévue : `check-feature-docs --strict core/dogfood-runtime-sync`, checks dogfood/shims/features/références/contexte et freshness avant commit.
- Next : aucune action immédiate ; rouvrir si le contrat dogfood-update/check-dogfood-drift ou le miroir template change.

## 2026-07-06 12:03 — auto
- Fichiers modifiés :
  - .ai/scripts/check-agent-config.sh
  - .ai/workflows/codex-hooks-parity.md

## 2026-07-06 14:33 — auto
- Fichiers modifiés :
  - .ai/scripts/check-agent-config.sh
  - .ai/workflows/codex-hooks-parity.md

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2)
- `check-dogfood-drift.sh` (source-only) : `render_profile` accepte des `--data` supplémentaires ; le profil `fullstack-cursor` rend désormais avec `enable_copilot_shim=true` pour continuer d'exercer le rendu conditionnel du shim compat Copilot (opt-out par défaut). Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2 commit ③)
- `check-dogfood-drift.sh` : le profil fullstack-cursor n'attend plus `.cursor/rules/protocol-reminder.mdc` (shim retiré). Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 15:08 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/scripts/check-shims.sh
## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- `.ai/reminder.md`, `AGENTS.md` (+ miroirs jinja) : hard rule « aucune supposition » ajoutée, paragraphe Shim lean condensé. Parité runtime/template vérifiée (check-dogfood-drift PASS). Validation portée par `workflow/evidence-discipline`.

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- workflow.md des skills d'analyse (aic-review/diagnose/pilot/frame, Claude+Codex+templates) : une règle non négociable « discipline de preuve » ajoutée — toute affirmation prouvée (source citée) ou étiquetée Hypothèse / À vérifier. Aucun changement du contrat propre de cette fiche. Validation portée par `workflow/evidence-discipline`.

## 2026-07-07 09:15 — auto
- Fichiers modifiés :
  - .ai/workflows/evidence-discipline.md

## 2026-07-07 — couverture incidente (workflow/intentional-skills, P3)
- Les 6 wrappers Codex procéduraux `aic-feature-{new,done,handoff,resume,update}` et `aic-quality-gate` (racine `.agents/skills/` + miroirs `template/.agents/skills/`) sont supprimés — surface skills réduite (chantier P3). Aucun canal externe ne les référençait ; zéro perte de capacité (`.ai/workflows/*` reste la source canonique). `copier.yml` (message après copy) et `tests/smoke-test.sh` (étape [19/28], assertion d'absence) alignés. Aucun changement du contrat propre de cette fiche.
- Validation portée par `workflow/intentional-skills`.

## 2026-07-07 — audit 2026-07-07
- Changement : `check-dogfood-drift.sh` rend un profil conditionnel supplémentaire `codex-hooks` avec `enable_codex_hooks=true` et vérifie `.codex/hooks.json`.
- Test : `test-dogfood-drift-extra` exige le rendu `profile-render: codex-hooks`.
- Validation prévue : `test-dogfood-drift-extra`, `check-dogfood-drift`.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - .ai/quality/QUALITY_GATE.md
  - .ai/scripts/build-feature-index.sh
  - .ai/scripts/check-commit-features.sh
  - .ai/scripts/check-feature-freshness.sh
  - .ai/scripts/check-shims.sh
  - .githooks/README.md
  - .githooks/pre-commit
## 2026-07-17 — miroir du cockpit de migration
- Nouveau runtime `.ai/scripts/migrate-all.sh` et miroir `template/.ai/scripts/migrate-all.sh.jinja` ajoutés avec contenu identique et mode exécutable.
- Le dispatcher `aic.sh` et son miroir exposent les mêmes routes `migrate plan/all`.
- Validation prévue : `check-dogfood-drift.sh` sur les profils rendus avant clôture.

## 2026-07-24 — couverture incidente (pilotage P3)
- `.gitignore` racine reçoit une entrée `/docs/benchmarks/runs/` (hygiène repo, propriété `product/agent-efficacy-benchmark`). Aucun changement des exclusions dogfood existantes ; `check-dogfood-drift` reste vert.

## 2026-07-24 — couverture incidente (pilotage P13, glob `.ai/**`)
- `.ai/index.md` (+ miroir `template/.ai/index.md.jinja`) reçoit un pointeur vers le nouveau `GLOSSARY.md`, propriété de la fiche glossaire (voir pilotage). Couvert ici uniquement via le catch-all `touches: .ai/**`. `check-dogfood-drift` reste vert après ajout du miroir jinja identique.

## 2026-07-24 — couverture incidente (pilotage P10a, glob `.ai/**`)
- `check-features.sh` (+ miroir) durci sur l'enum `status`, propriété substantielle de `quality/feature-schema-validator`. Couvert ici uniquement via le catch-all `touches: .ai/**`. `check-dogfood-drift` reste vert.

## 2026-07-24 — nouveau script source-only (pilotage P18a)
- `.ai/scripts/check-release-coherence.sh` ajouté (couvert par `touches: .ai/**`) et déclaré source-only dans `dogfood-runtime-lib.sh` (exclusions rsync + `dogfood_is_ai_runtime_extra_ignored`), aux côtés de `dogfood-update.sh`/`check-dogfood-drift.sh`. Propriété substantielle : `quality/ci-guard`. `check-dogfood-drift` reste vert.

## 2026-07-24 — comblement des 3 trous du dispositif de parité (pilotage P7)
- **Trou 1 — drift content-check limité au profil minimal.** `check-dogfood-drift.sh` ne comparait le contenu octet-à-octet qu'au profil `dogfood-minimal` ; les fichiers scopés (rules back/front/architecture/security/handoff/tech-*/stack-*, `.cursor/rules/*.mdc`, `GEMINI.md`, `.github/copilot-instructions.md`, `.codex/hooks.json`) n'étaient vérifiés qu'en existence via `check_profile_sanity`. **Prémisse corrigée en cours de route** : ce repo dogfoode `scope_profile=minimal` — il n'existe **aucune copie runtime** de ces fichiers scopés contre laquelle comparer un contenu (ni `.ai/rules/back.md`, ni `.cursor/`, ni `GEMINI.md`, ni `.codex/` n'existent ici). Une comparaison octet-à-octet est donc structurellement impossible pour ces fichiers, pas seulement non implémentée. Fix honnête livré à la place : `check_rendered_file_sanity()` — sur les rendus `fullstack-cursor` et `codex-hooks`, vérifie non-vide + absence de Jinja non résolu (`{{`/`{%` littéral), ce qui attrape une vraie régression de rendu (variable mal nommée, conditionnelle cassée) que la seule vérification d'existence laissait passer.
- **Trou 2 — aucun guard contre l'édition directe déséquilibrée.** Nouveau `check-runtime-template-mirror.sh` (source-only, advisory) : signale un fichier `.ai/scripts/*.sh` ou `.ai/workflows/*.md` staged (ou dans un diff `--base/--head`) sans son miroir `template/*.jinja` correspondant, et l'inverse. Portée volontairement limitée à ces 2 classes en correspondance 1:1 exacte (vérifié `diff` avant implémentation) ; `.ai/rules/*.md` explicitement exclu car PAS 1:1 pour la même raison que le trou 1. Testé positif (détection réelle) et négatif (aucun faux positif) avant intégration. Câblé en CI (`ai-context-check.yml`, mode `--base/--head` sur PR) — pas dans les hooks git ni Claude, qui sont templatés et casseraient pour tout consommateur (le script n'existe pas côté template).
- **Trou 3 — discipline « deux copies » encore purement manuelle.** `PROJECT_STATE.md` référence désormais le nouveau check mécanique en complément de la règle écrite.
- Validation : `check-dogfood-drift.sh` PASS (nouveaux sanity checks verts), `check-runtime-template-mirror.sh` testé sur tout l'historique de la session (`--base=1c6faaa --head=HEAD`) : 0 déséquilibre — confirme la discipline manuelle tenue jusqu'ici.

## 2026-07-24 — copie unique des skills : parité vérifiée par CI plutôt que restructurée (pilotage P8)
- Prémisse initiale du registre reformulée après inspection : `diff -rq .claude/skills .agents/skills` ne montre qu'**une seule divergence** sur toute la surface (`aic/SKILL.md`, ligne `disable-model-invocation: true`, intentionnelle — contrôle l'auto-invocation par le modèle Claude, sans équivalent Codex) ; les `workflow.md` sont déjà des stubs de pointeur vers `.ai/workflows/*.md`. Restructurer `SKILL.md` en « un seul fichier + pointeurs » aurait donc un gain marginal pour un risque réel (format frontmatter Claude pas pleinement documenté, dont cette exception intentionnelle est la preuve).
- Fix livré à la place, conforme à l'objectif réel de l'item (« check CI d'égalité inter-arbres ») : nouveau `check-skills-parity.sh` (**templaté**, contrairement à `check-release-coherence.sh`/`check-runtime-template-mirror.sh` — la parité claude/codex concerne aussi tout projet consommateur qui sélectionne les deux agents, pas seulement ce repo). Compare `.claude/skills` ↔ `.agents/skills` récursivement, neutralise l'exception documentée avant diff, bloquant (pas advisory) car une divergence silencieuse ici est un vrai bug du contrat `workflow/intentional-skills`.
- Câblé dans `.ai/workflows/quality-gate.md` (+ miroir template) Phase 1, dans les deux CI (`ai-context-check.yml` + miroir template), et smoke-test `[2/28]`.
- Testé positif (divergence réelle détectée), négatif (arbres identiques et exception documentée tolérée), et cas asymétrique (fichier présent d'un seul côté) via `tests/unit/test-check-skills-parity.sh`.

## 2026-07-24 — couverture incidente (pilotage P9b)
- `dogfood-runtime-lib.sh` : `aic-release.sh` ajouté à l'ignore-list source-only (même traitement que `check-release-coherence.sh`), suite à la découverte que ce nouveau script dépend de tooling lui-même source-only et ne doit donc jamais être rendu aux consommateurs. Détail complet dans `workflow/aic-release`.

## 2026-07-24 — v1.0 / retrait gemini des profils de rendu (pilotage P16 Bloc A)
- `check-dogfood-drift.sh` : profil `fullstack-cursor` ne rend plus `gemini` dans `agents` (le rendu échouerait — valeur retirée des `choices`) ; `GEMINI.md` retiré des deux listes de sanity (existence + contenu) puisqu'il n'est plus rendu ; commentaire d'exemple mis à jour.
- `.ai/guardrails.md` : liste d'agents alignée (Codex / Cursor / Copilot).
- Vérifié : `check-dogfood-drift.sh` PASS après le changement (les 3 profils rendent sans erreur).

## 2026-07-24 — couverture incidente (v1.0, type requis)
- `.docs/FEATURE_TEMPLATE.md` + `.ai/schema/feature.schema.json` mirrorés vers `template/` (le schéma est livré en `.json` brut, sans Jinja — le drift l'a détecté immédiatement après l'édition runtime seule, gate faisant son travail). `check-dogfood-drift` PASS après mirroring.

## 2026-07-28 15:51 — auto
- Fichiers modifiés :
  - .ai/scripts/aic.sh
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/scripts/check-shims.sh

## 2026-08-06 19:05 — auto
- Fichiers modifiés :
  - .ai/scripts/check-product-links.sh
  - .ai/scripts/check-shims.sh
  - .ai/scripts/check-skills-parity.sh
  - .ai/workflows/quality-gate.md

## 2026-08-06 20:16 — auto
- Fichiers modifiés :
  - .ai/scripts/check-features.sh

## 2026-08-07 12:35 — auto
- Fichiers modifiés :
  - .agents/skills/aic-review/workflow.md
  - .agents/skills/aic-ship/workflow.md
  - .ai/agent/response-style.md
  - .claude/skills/aic-review/workflow.md
  - .claude/skills/aic-ship/workflow.md

## 2026-08-07 14:27 — auto
- Fichiers modifiés :
  - .ai/reminder.md
  - .ai/rules/workflow.md
  - .ai/scripts/check-shims.sh
  - .ai/workflows/codex-hooks-parity.md
  - .claude/settings.json
  - AGENTS.md

## 2026-08-20 — nouvel état volatile `.ai/.session-injected-docs`

- `core/session-injection-dedup` introduit `.ai/.session-injected-docs/<session>/` (marqueurs de dédup d'injection, gitignoré).
- `dogfood-runtime-lib.sh` mis à jour : entrée dans `DOGFOOD_VOLATILE_AI_FILES` + motif dans `dogfood_is_ai_runtime_extra_ignored`. Sans ça, `check-dogfood-drift.sh` remontait les marqueurs en `extra-runtime`.
- Miroirs alignés : `template/.ai/scripts/features-for-path.sh.jinja` (byte-identique au runtime) et `template/.ai/.gitignore`.
- Validation : `bash .ai/scripts/check-dogfood-drift.sh` ✅ ; `bash tests/unit/test-dogfood-drift-extra.sh` PASS.

## 2026-08-20 12:27 — auto
- Fichiers modifiés :
  - .ai/scripts/dogfood-runtime-lib.sh
  - .ai/scripts/features-for-path.sh

## 2026-08-20 — réduction de la sur-couverture freshness

- Le glob `.ai/**` passe de `touches` à `touches_shared` : le dogfood reste lié à tout le runtime
  pour les rapports, mais ne force plus un worklog à chaque changement métier d'un script `.ai`.
- Les scripts propriétaires du dogfood (`dogfood-update`, `check-dogfood-drift`,
  `dogfood-runtime-lib`) restent en `touches` directs et conservent la garantie de fraîcheur.
- Validation attendue : `check-touches-breadth`, gate freshness staged et dogfood drift.

## 2026-08-20 — correction après gate de couverture

- Le reclassement précédent est annulé : `check-feature-coverage.sh --strict` ne considère que
  `touches` pour établir une propriété et a révélé 8 scripts `.ai` orphelins (108/116 couverts).
- Décision : conserver provisoirement `.ai/**` en `touches` direct. La taxe de freshness et
  l'avertissement de largeur restent visibles, mais ils valent mieux qu'une couverture fictive.
- Limite : retirer ce catch-all exige une tâche dédiée qui attribue d'abord chaque script
  historique à une feature propriétaire ; ce refactor de gouvernance sort du présent intent.
- Validation à relancer : couverture stricte, freshness staged/worktree et gate complète.

## 2026-08-21 — miroir du nudge keywords

- `check-features.sh`, `build-feature-index.sh` et `FEATURE_TEMPLATE.md` ont été modifiés avec leurs
  miroirs Copier dans le même delta.
- Aucun changement du mécanisme de dogfood ; cette entrée satisfait la propriété historique large
  du starter. `check-dogfood-drift.sh` PASS sur les profils dogfood-minimal, fullstack-cursor et
  codex-hooks.

## 2026-08-20 — HANDOFF workflow/resume-index-freshness

- Surface incidente : `.ai/scripts/resume-features.sh`, rattachée au catch-all `.ai/**`, et son
  miroir `template/.ai/scripts/resume-features.sh.jinja`.
- Le comportement de dogfood update/drift ne change pas ; le workflow de reprise ajoute seulement
  la détection d'une fiche plus récente que le cache.
- Parité maintenue par la même édition sur le runtime et le template ; validation attendue via
  `check-dogfood-drift.sh`.
- L'ownership fonctionnel reste `workflow/resume-index-freshness` ; cette entrée satisfait la
  traçabilité du catch-all core sans rouvrir `dogfood-runtime-sync`.

## 2026-08-21 — HANDOFF product/agent-efficacy-benchmark

- `.gitignore` remplace l'exclusion du dossier `docs/benchmarks/runs/` par une
  exclusion de son contenu et réinclut uniquement `.gitkeep`.
- Objectif : rendre le dossier présent dans un clone frais pour le self-check du
  benchmark, sans recommencer à versionner les résultats de runs.
- Aucun contrat de synchronisation dogfood ne change ; ownership fonctionnel et
  validation du comportement restent dans `product/agent-efficacy-benchmark`.

## 2026-08-21 — HANDOFF core/feature-index-cache

- `.ai/.feature-index.checked` rejoint les artefacts runtime volatils exclus de la copie et du
  contrôle de drift, au même titre que `.ai/.feature-index.json`.
- Le fichier est produit par `build-feature-index.sh --write`, gitignoré dans le runtime et son
  miroir Copier, puis intégralement reconstructible ; il ne doit jamais être synchronisé vers ou
  depuis le rendu dogfood.
- Ownership fonctionnel : `core/feature-index-cache`. Validation attendue : smoke Copier et
  `check-dogfood-drift.sh`.

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - .agents/skills/aic-frame/workflow.md
  - .ai/workflows/document-feature.md
  - .ai/workflows/feature-new.md
  - .claude/skills/aic-frame/workflow.md
  - .docs/FEATURE_TEMPLATE.md

## 2026-09-01 11:44 — auto
- Fichiers modifiés :
  - .ai/workflows/feature-new.md

## 2026-09-01 11:54 — auto
- Fichiers modifiés :
  - .ai/native-context-support.tsv

## 2026-09-01 — resynchronisation après le correctif du checkpoint
- Cross-ref sans impact sur cette feature : `dogfood-runtime-lib.sh` a été régénéré par
  `dogfood-update.sh --apply` pour propager le balayage des checkpoints abandonnés ajouté au
  template (`core/feature-index-cache`, propriétaire réel du changement).
- Aucun comportement de synchronisation modifié ; `check-dogfood-drift.sh` vert après application.

## 2026-09-07 — couverture incidente (core/feature-intent-retrieval)

- Les paires runtime/template du script, de la configuration, de l'index et des workflows sont modifiées ensemble pour le repli lexical documentaire.
- Aucun changement du mécanisme de dogfood ; sa validation reste `check-dogfood-drift.sh` et le rendu Copier du smoke.

## 2026-09-07 — HANDOFF workflow/agent-behavior : modèles délégués

- Contrats de style/initiative et condensés session mis à jour avec leurs templates pour le choix des modèles délégués et la préconisation après chaque question, selon l'accord utilisateur.
- Aucun comportement de synchronisation modifié. Validation du rendu par `check-dogfood-drift.sh` portée par le lot `workflow/agent-behavior`.
- Travail préparé sur `codex/reponses-modeles`, puis intégré sans commit au checkout principal après la fin de la tâche concurrente ; son entrée de worklog est préservée.

## 2026-09-07 — HANDOFF workflow/agent-behavior : restitution adaptative

- Contrats, workflows, condensés session et ancre reminder mis à jour avec leurs templates ; aucune consigne de clôture rigide ne doit rester dans les copies.
- Aucun mécanisme de synchronisation changé. Validation du rendu et de la parité portée par le lot de restitution ; changements préexistants de recherche documentaire préservés.

## 2026-09-08 — HANDOFF quality : runtime matcher v1.3.1

- Les paires runtime/template de `_lib.sh`, freshness, Stop et coverage évoluent
  ensemble ; aucun mécanisme de dogfood n'est modifié.
- Validation attendue avant tag : drift dogfood et smoke complet de release.

## 2026-09-11 11:16 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-09-11 11:26 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-09-11 11:34 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-09-12 — couverture incidente (workflow/agent-behavior)

- Propagation mécanique du condensé après refonte de la frontière de délégation sur trois grandeurs mesurées : une ligne remplacée, 12 lignes inchangées. Aucun contrat de shim, mécanisme dogfood ou déclenchement conversationnel modifié ; validation suivie dans `workflow/agent-behavior`.

## 2026-09-12 — couverture incidente (workflow/agent-behavior, C2)

- Propagation mécanique du condensé après ajout de l'échelle des niveaux de réflexion : la ligne de délégation porte le niveau à côté du barreau, 12 lignes inchangées. Aucun contrat, mécanisme dogfood, déclenchement conversationnel ou template de registre modifié ; validation suivie dans `workflow/agent-behavior`.

## 2026-09-12 — HANDOFF workflow → core : bornage des sorties (C3)

- Item C3 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`, au strict nécessaire documentaire : `.ai/reminder.md` et `.ai/index.md` (invariants Pack A) gagnent la consigne de borner une sortie de commande avant de la lire, avec leurs miroirs template. Aucun mécanisme dogfood, script ou contrat de parité modifié.
- Coût re-mesuré après édition : injection par tour 1606 → 1739 caractères (`measure-context-size.sh`), soit +133 caractères par appel — amorti dès le premier dump non borné évité. Plafond du smoke (5000) respecté.
- `check-shims.sh`, `check-dogfood-drift.sh` et `check-ai-references.sh` PASS, codes capturés séparément.

## 2026-09-12 — HANDOFF workflow → core + product : outillage de mesure (C6)

- Deux scripts diagnostiques ajoutés sous `.ai/scripts/` avec miroirs `template/` : `usage-report.sh` (Claude), `codex-usage.sh` (Codex). Suivi principal dans `product/agent-efficacy-benchmark` (le leading indicator qu'ils implémentent).
- Wiring `aic.sh` (dispatch + aide `── interne ──`) et son miroir template, propriété de `core/aic-surface-canonical` (manifeste de surface mis à jour séparément).
- Aucun mécanisme dogfood existant modifié ; parité runtime/template vérifiée par `check-dogfood-drift.sh`.

## 2026-09-12 08:50 — auto
- Fichiers modifiés :
  - .ai/scripts/aic.sh

## 2026-09-12 — cross-ref sans impact sur cette feature (rétrospective Stade)
- Surfaces dogfoodées éditées par `workflow/git-hooks`, `workflow/intentional-skills`, `workflow/aic-pilot` et `workflow/evidence-discipline` : `.githooks/pre-commit`, `.ai/scripts/check-commit-perimeter.sh` (nouveau), skills `aic-ship` et `aic-pilot`, `.ai/workflows/evidence-discipline.md`, chacun avec son miroir template identique. Aucun changement du contrat dogfood-update / check-dogfood-drift.

## 2026-09-12 09:38 — auto
- Fichiers modifiés :
  - .ai/scripts/check-commit-perimeter.sh
  - .githooks/pre-commit

## 2026-09-12 09:58 — auto
- Fichiers modifiés :
  - .ai/scripts/codex-usage.sh

## 2026-09-15 11:49 — auto
- Fichiers modifiés :
  - .ai/review/application-review.md
  - .ai/scripts/adverse-review.sh
  - .claude/skills/aic-review/workflow.md

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/index.md`, `.docs/FEATURE_TEMPLATE.md`, `.ai/quality/QUALITY_GATE.md`, `.ai/review/common.md`, `.ai/rules/utility-reuse.md`, `.ai/schema/feature.schema.json`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-17 — Drift dogfood insensible aux fins de ligne (Windows)

Constat : sur un poste Windows + Git Bash, `check-dogfood-drift.sh` remontait
141 drifts sur HEAD (133 sur le working tree de la v1.6.0), y compris sur des
fichiers jamais modifiés. Cause établie : `core.autocrlf=true` (défaut de Git
for Windows) rend le working tree en CRLF (`git ls-files --eol` → `w/crlf`)
alors que Copier/Jinja rend en LF. Mesure sur `.ai/` : 90 fichiers différents
octet à octet, 0 après suppression des `CR`.

Correctif : `compare_file` compare `cmp -s <(tr -d CR < src) <(tr -d CR < dst)`
au lieu de `diff -q`. Script source-only, pas de miroir template, aucun effet
sur les projets consommateurs. `dogfood-update.sh` n'est pas touché : `rsync`
recopie le rendu tel quel et Git renormalise à l'index.

Validation locale, poste sans `rsync` : un shim `rsync` minimal hors dépôt
(copie récursive avec `--exclude`/`--delete`, jamais commité) a permis
d'exécuter `check-dogfood-drift.sh` → ✅ aligné (les trois profils rendus),
`tests/unit/test-dogfood-drift-extra.sh` → PASS et
`tests/unit/test-dogfood-update-preserves-frames.sh` → PASS, sur HEAD comme
sur le working tree. L'échec « --apply a échoué » observé par le mainteneur
n'a donc pas été rejoué : sa cause tient probablement au `rsync` alors
utilisé (Hypothèse) et reste **À vérifier** en CI. Limite assumée et
documentée dans `docs/getting-started.md` : sans `rsync`, le smoke test complet
ne s'exécute qu'en CI.


## 2026-09-22 14:21 — auto
- Fichiers modifiés :
  - .ai/review/application-review.md
  - .ai/review/smells.md
  - .ai/scripts/adverse-review.sh

## 2026-10-04 — mémoire de non-régression tolérée

`.ai/.baseline-results` (mémoire locale de `check-baseline-regression.sh --reuse`, ignorée par git, arrivée en v1.9.0) était signalée `extra-runtime` par `check-dogfood-drift.sh` : le smoke échouait dès qu'une non-régression avait tourné dans le dépôt (constaté le 2026-10-04 en préparant le correctif hors VCS). Ajoutée à la liste des fichiers locaux tolérés de `dogfood-runtime-lib.sh` ; cas ajouté à `test-dogfood-drift-extra.sh` (rouge sans la correction).

Passe adverse Codex (niveau standard, `go avec réserves`) : la synchronisation `dogfood-update.sh --apply` (rsync `--delete`) effaçait encore la mémoire, contraire à l'invariant « exclusions communes ». `.baseline-results` ajouté aussi à `DOGFOOD_VOLATILE_AI_FILES` ; contrôle ajouté à `test-dogfood-update-preserves-frames.sh`, rouge sans l'ajout.

## 2026-10-04 — aic-dev : PR ouverte (correctif mémoire de non-régression)

Niveau de revue `standard` (raisons : `non-doc` sur `dogfood-runtime-lib.sh` et le test), passe adverse Codex : `go`, preuve `review/2026-10-04-d2fc2d7c.md`. Validation locale (CI GitHub bloquée par la facturation) : suite unitaire 80/80, smoke, shellcheck `-S error`, non-régression `ok`, contrôle de dérive vert avec `.ai/.baseline-results` présent.

À vérifier avant merge : aucune.

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`.ai/project/config.yml` : `quality.full_test_cmd` passe de la boucle séquentielle muette à `bash tests/run-unit-tests.sh` (suite parallèle, une sortie par test, ligne `UNIT_TESTS:`). Fichier project-owned, hors drift runtime/template ; aucun changement de logique de synchronisation.

## 2026-10-28 — garde-fou du modèle des sous-agents (surface traversée)

- `.claude/settings.json` : entrée `PreToolUse` à matcher `Agent` (garde-fou du modèle des sous-agents) ajoutée des deux côtés (dogfood et modèle) avec le script `agent-model-guard.sh` ; `check-dogfood-drift.sh` reste aligné. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-11-22 — chemin du cockpit hors du dépôt public

`.ai/project/config.yml` : `debate.cockpit_path` passe d'un chemin absolu du poste à une valeur vide. La racine du cockpit vient désormais de la variable `AI_CONTEXT_DEBATE_COCKPIT`, définie sur le poste et lue avant la clé (`project_config_scalar`, `.ai/scripts/_lib.sh`). Sans la variable, le développement autonome sonde directement les CLI et ne lance pas de débat (`template/.ai/workflows/dev.md.jinja`, table Configuration).

## 2026-11-22 — couverture incidente (`workflow/pre-turn-reminder`)

`.ai/scripts/measure-context-size.sh` (et son gabarit) appelle `pre-turn-reminder.sh` avec `</dev/null`, et `.ai/config.yml` passe `context.reminder_session_dedup` à `true`, des deux côtés (dogfood et modèle). Détail et décision : worklog de `workflow/pre-turn-reminder`.

## 2026-11-22 — couverture incidente (`quality/ci-guard`)

`.ai/scripts/dogfood-runtime-lib.sh` : `check-text-hygiene.sh` rejoint les trois listes de l'outillage source-only (exclusion rsync, filtre du `case`, note « source-only ignored »). Le script n'est pas livré par le gabarit : il vise le dépôt public, pas les projets consommateurs. `check-dogfood-drift.sh` reste vert ; contrat de cette fiche inchangé.

## 2026-11-23 — couverture incidente (`quality/allegement-regles-fin-de-tache`, lot 2)

`.ai/index.md` et son gabarit : la ligne des trois états de fin de tâche devient un résumé avec renvoi à `.ai/workflows/quality-gate.md` ; runtime et gabarit modifiés ensemble, `check-dogfood-drift.sh` vert. Cette fiche n'évolue pas.

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

`AGENTS.md`, `.ai/index.md`, `.ai/reminder.md`, `.ai/quality/QUALITY_GATE.md`, `.ai/workflows/quality-gate.md`, `.ai/workflows/evidence-discipline.md` et leurs gabarits modifiés ensemble ; `check-dogfood-drift.sh` vert. La gate lance désormais `check-dogfood-drift.sh` en Phase 1, gardé par l'existence du script (il n'existe que dans le dépôt source). Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. Surfaces rendues et gabarits modifiés ensemble ; `check-dogfood-drift.sh` vert. La dérive n'est plus lancée en « Modification vérifiée » : la gate de « Prêt à livrer », `feature-done` et désormais `aic-ship` la lancent (échec, y compris sans Copier, ⇒ NO-GO). Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` aligné sur la validation complète (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (quatre copies identiques) : ajout de `check-skills-parity.sh`, `check-agent-config.sh` et `check-feature-docs.sh --strict <scope/id>` (fiche principale du delta), constat de la deuxième relecture Codex : ces protections, retirées de « Modification vérifiée », n'étaient pas garanties sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` applique les Phases 1 à 3 de la gate (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Troisième relecture Codex : une liste partielle de contrôles dans `aic-ship` laissait passer des cas que la validation complète refuse (fiche `done` incomplète, orphelin en mode strict, blocages déclarés). L'étape 2 applique maintenant les Phases 1 à 3 de `.ai/workflows/quality-gate.md` avec `<scope/id>`, comme `feature-done` ; la liste ajoutée plus tôt le même jour est retirée (doublon). Les entrées précédentes du jour qui parlaient d'« alignement » sont dépassées par celle-ci.

## 2026-11-25 — presets techniques par scope (surface traversée)

- `.ai/scripts/check-dogfood-drift.sh` : un profil rendu de plus, `go-expo` (`back_tech=go`, `front_tech=expo`), et contrôle de `.ai/rules/stack-auth.md` sur ce profil et sur `fullstack-cursor`. Comparaison runtime ↔ rendu minimal inchangée. Référence : [core/tech-stack-presets](../core/tech-stack-presets.md) ; cette fiche n'évolue pas.

## 2026-11-26 — PR en brouillon pour le chantier autonome

- `.ai/project/scripts/github-pr-create.sh` : `AIC_PR_DRAFT=1` ouvre la PR en brouillon (champ `draft` de l'API GitHub) ; sans cette variable, PR ordinaire comme avant. `.ai/project/config.yml` déclare `delivery.pr_draft: true`, condition exigée par `aic.sh dev launch` (fiche `workflow/aic-dev-chantier-autonome`).
- Vérifié hors réseau : le payload porte `draft: true` avec `AIC_PR_DRAFT=1` et `draft: false` sans. Ouverture réelle constatée au lancement du chantier « socles techniques ».
- Revue Codex (`risky`, `crossed: yes`) : go avec réserves. Réserve : `.docs/features/workflow/aic-dev-chantier-autonome.md` (décision 27) dit encore qu'ai_context ne déclare pas le brouillon. HANDOFF vers le périmètre `workflow`, non modifié ici (un scope par tâche) : remplacer cette phrase par « ai_context déclare `delivery.pr_draft: true` depuis le 2026-11-26 ».

## 2026-11-26 — PR : JSON envoyé depuis un fichier (Windows)

- Constat : `aic.sh dev plan` du chantier « socles techniques » a poussé la branche de suivi puis échoué à ouvrir la PR (« Problems parsing JSON »). Cause prouvée sur un serveur local : passé en argument à `curl.exe`, « é » part en `e9` (page de code Windows) au lieu de `c3 a9`.
- Correction : `github-pr-create.sh` écrit le JSON dans un fichier temporaire (supprimé en sortie) et l'envoie par `--data-binary @fichier`.
- Preuve : ancienne version contre un faux serveur local qui décode en UTF-8 ⇒ `UnicodeDecodeError`, curl code 52 ; nouvelle version ⇒ URL rendue, code 0.
- Revue Codex ronde 0 (blocked) : contrat absent de la fiche, aucun test. Corrigé : comportement, contrat et validation dans la fiche ; `tests/unit/test-github-pr-create.sh` (vert sur la correction, rouge « Problems parsing JSON » sur l'ancienne version).
- Revue Codex ronde 1 (go avec réserves) : transport réel par `curl.exe` non protégé. Corrigé : volet 5 du test, vrai `curl` contre un serveur local Python qui décode strictement en UTF-8 (vert sur la correction ; « utf8-invalide » sur l'ancienne version) ; sauté si Python ou curl manque.
- Revue Codex ronde 2 (go avec réserves) : volet transport réel facultatif. Corrigé : obligatoire sous Windows (Python et curl requis, sinon échec), nettoyage vérifié après ce volet, validité UTF-8 toujours contrôlée (iconv, sinon Python). Vert sous Git Bash, seul et par `tests/run-unit-tests.sh`.
- Revue Codex ronde 3 (go avec réserves) : saut possible sous Windows si `jq` manque ; fiche périmée. Corrigé : `jq` requis sous Windows comme Python et curl ; Validation de la fiche alignée.
- Revue Codex ronde 4 : go avec réserves, aucun défaut ouvert. Réserve : exécution Windows non rejouable par Codex (lecture seule, création de dossier temporaire refusée). Exécutions du coordinateur sous Git Bash : test vert seul et par `tests/run-unit-tests.sh` ; échec « Windows : jq est requis » quand jq est masqué ; volet transport réel « utf8-invalide » sur l'ancienne version. À vérifier avant merge : rejouer `bash tests/unit/test-github-pr-create.sh` sous Git Bash.

## 2026-11-26 — preset Python (surface traversée)

- `.ai/scripts/check-dogfood-drift.sh` : profil conditionnel `python-react` ajouté (`back_tech=python`, `front_tech=react`) ; mécanique de dérive inchangée. Référence : [core/tech-python-preset](../core/tech-python-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — preset Flutter (surface traversée)

- `.ai/scripts/check-dogfood-drift.sh` : profil conditionnel `go-flutter` ajouté (`back_tech=go`, `front_tech=flutter`) ; mécanique de dérive inchangée. Référence : [core/tech-flutter-preset](../core/tech-flutter-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — code de départ (surface traversée)

- `tests/unit/test-template-jinja-raw-braces.sh` : second volet qui rend un fichier d'essai plein d'accolades dans les dossiers de techno du code de départ ; le contrôle des `${#…}` non protégés est inchangé. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/audit-features.sh`, `.ai/scripts/check-runtime-template-mirror.sh`, `tests/unit/test-check-skills-parity.sh`, `tests/unit/test-dogfood-drift-extra.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
