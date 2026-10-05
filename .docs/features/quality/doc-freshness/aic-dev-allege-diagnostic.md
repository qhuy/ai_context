# Diagnostic des exigences documentaires des PR 10, 11 et 12

Mesure du 2026-10-05. Les frontmatters sont lus aux commits fusionnés, le delta est celui du premier parent. Les correspondances et scores viennent des fonctions du runtime `_lib.sh` ; seules les fiches au rang maximal bloquent, sauf égalité entre plusieurs globs. « Aucun » signifie que le worklog modifié ne découle pas du rang bloquant de ce delta.

## PR 10 — c5b9d18

| Worklog modifié | Fichiers qui l’exigent et motif | Rang | Ex æquo bloquants |
|---|---|---|---|
| `core/aic-shell-frontmatter-scalar` | `.ai/scripts/_lib.sh` (`.ai/scripts/_lib.sh`) | exact (19, 0) | core/aic-shell-frontmatter-scalar, core/aic-shell-repo-code-presence, core/feature-index-cache |
| `core/aic-shell-repo-code-presence` | `.ai/scripts/_lib.sh` (`.ai/scripts/_lib.sh`) | exact (19, 0) | core/aic-shell-frontmatter-scalar, core/aic-shell-repo-code-presence, core/feature-index-cache |
| `core/aic-surface-canonical` | `.ai/scripts/aic.sh` (`.ai/scripts/aic.sh`)<br>`template/.ai/scripts/aic.sh.jinja` (`template/.ai/scripts/aic.sh.jinja`) | exact (18, 0)<br>exact (33, 0) | Aucun |
| `core/feature-index-cache` | `.ai/scripts/_lib.sh` (`.ai/scripts/_lib.sh`)<br>`template/.ai/scripts/_lib.sh.jinja` (`template/.ai/scripts/_lib.sh.jinja`) | exact (19, 0)<br>exact (34, 0) | core/aic-shell-frontmatter-scalar, core/aic-shell-repo-code-presence, core/feature-index-cache |
| `core/template-engine` | `docs/variables.md` (`docs/variables.md`) | exact (17, 0) | core/template-engine, workflow/aic-dev-skill |
| `quality/review-evidence-gate` | `.ai/scripts/check-baseline-regression.sh` (`.ai/scripts/check-baseline-regression.sh`)<br>`template/.ai/scripts/check-baseline-regression.sh.jinja` (`template/.ai/scripts/check-baseline-regression.sh.jinja`)<br>`tests/unit/test-check-baseline-regression.sh` (`tests/unit/test-check-baseline-regression.sh`) | exact (40, 0)<br>exact (44, 0)<br>exact (55, 0) | Aucun |
| `workflow/agent-behavior` | `.ai/agent/initiative-contract.md` (`.ai/agent/**`)<br>`template/.ai/agent/initiative-contract.md.jinja` (`template/.ai/agent/**`) | glob (10, 2)<br>glob (19, 2) | Aucun |
| `workflow/aic-dev-skill` | `.ai/workflows/dev.md` (`.ai/workflows/dev.md`)<br>`docs/variables.md` (`docs/variables.md`)<br>`template/.ai/workflows/dev.md.jinja` (`template/.ai/workflows/dev.md.jinja`)<br>`tests/unit/test-aic-dev-workflow-contract.sh` (`tests/unit/test-aic-dev-workflow-contract.sh`)<br>`tests/unit/test-debate-config.sh` (`tests/unit/test-debate-config.sh`) | exact (17, 0)<br>exact (20, 0)<br>exact (32, 0)<br>exact (35, 0)<br>exact (44, 0) | core/template-engine, workflow/aic-dev-skill |

Fiches exigées par le hook sur le delta sans les documents : **8**. Worklogs modifiés : **8**.

## PR 11 — ff5ad05

| Worklog modifié | Fichiers qui l’exigent et motif | Rang | Ex æquo bloquants |
|---|---|---|---|
| `core/aic-surface-canonical` | `CONTRIBUTING.md` (`CONTRIBUTING.md`) | exact (15, 0) | Aucun |
| `core/dogfood-runtime-sync` | `.ai/project/config.yml` (`.ai/**`) | glob (4, 2) | Aucun |
| `core/feature-index-cache` | `tests/smoke-test.sh` (`tests/smoke-test.sh`) | exact (19, 0) | core/feature-index-cache, quality/smoke-test |
| `quality/agent-config-validation` | `.github/workflows/ai-context-check.yml` (`.github/workflows/ai-context-check.yml`) | exact (38, 0) | quality/agent-config-validation, quality/ci-guard, quality/ci-windows-yq-install, quality/doc-freshness, quality/read-only-checks-contract |
| `quality/ci-guard` | `.github/workflows/ai-context-check.yml` (`.github/workflows/ai-context-check.yml`)<br>`.github/workflows/template-smoke-test.yml` (`.github/workflows/template-smoke-test.yml`) | exact (38, 0)<br>exact (41, 0) | quality/agent-config-validation, quality/ci-guard, quality/ci-windows-yq-install, quality/doc-freshness, quality/read-only-checks-contract<br>quality/ci-guard, quality/ci-windows-yq-install |
| `quality/ci-windows-yq-install` | `.github/workflows/ai-context-check.yml` (`.github/workflows/ai-context-check.yml`)<br>`.github/workflows/template-smoke-test.yml` (`.github/workflows/template-smoke-test.yml`) | exact (38, 0)<br>exact (41, 0) | quality/agent-config-validation, quality/ci-guard, quality/ci-windows-yq-install, quality/doc-freshness, quality/read-only-checks-contract<br>quality/ci-guard, quality/ci-windows-yq-install |
| `quality/doc-freshness` | `.github/workflows/ai-context-check.yml` (`.github/workflows/ai-context-check.yml`) | exact (38, 0) | quality/agent-config-validation, quality/ci-guard, quality/ci-windows-yq-install, quality/doc-freshness, quality/read-only-checks-contract |
| `quality/gate-rapide` | `tests/run-unit-tests.sh` (`tests/run-unit-tests.sh`)<br>`tests/unit/test-run-unit-tests.sh` (`tests/unit/test-run-unit-tests.sh`) | exact (23, 0)<br>exact (33, 0) | Aucun |
| `quality/read-only-checks-contract` | `.github/workflows/ai-context-check.yml` (`.github/workflows/ai-context-check.yml`) | exact (38, 0) | quality/agent-config-validation, quality/ci-guard, quality/ci-windows-yq-install, quality/doc-freshness, quality/read-only-checks-contract |
| `quality/review-evidence-gate` | `tests/unit/test-check-baseline-regression.sh` (`tests/unit/test-check-baseline-regression.sh`) | exact (44, 0) | Aucun |
| `quality/smoke-test` | `tests/smoke-test.sh` (`tests/smoke-test.sh`) | exact (19, 0) | core/feature-index-cache, quality/smoke-test |
| `workflow/aic-release` | `.ai/scripts/aic-release.sh` (`.ai/scripts/aic-release.sh`) | exact (26, 0) | Aucun |

Fiches exigées par le hook sur le delta sans les documents : **12**. Worklogs modifiés : **12**.

## PR 12 — 30250cb

| Worklog modifié | Fichiers qui l’exigent et motif | Rang | Ex æquo bloquants |
|---|---|---|---|
| `core/aic-shell-frontmatter-scalar` | `.ai/scripts/_lib.sh` (`.ai/scripts/_lib.sh`) | exact (19, 0) | core/aic-shell-frontmatter-scalar, core/aic-shell-repo-code-presence, core/feature-index-cache |
| `core/aic-shell-repo-code-presence` | `.ai/scripts/_lib.sh` (`.ai/scripts/_lib.sh`) | exact (19, 0) | core/aic-shell-frontmatter-scalar, core/aic-shell-repo-code-presence, core/feature-index-cache |
| `core/aic-surface-canonical` | `.ai/scripts/aic.sh` (`.ai/scripts/aic.sh`)<br>`template/.ai/scripts/aic.sh.jinja` (`template/.ai/scripts/aic.sh.jinja`) | exact (18, 0)<br>exact (33, 0) | Aucun |
| `core/feature-index-cache` | `.ai/scripts/_lib.sh` (`.ai/scripts/_lib.sh`)<br>`template/.ai/scripts/_lib.sh.jinja` (`template/.ai/scripts/_lib.sh.jinja`) | exact (19, 0)<br>exact (34, 0) | core/aic-shell-frontmatter-scalar, core/aic-shell-repo-code-presence, core/feature-index-cache |
| `core/template-engine` | `docs/variables.md` (`docs/variables.md`) | exact (17, 0) | core/template-engine, workflow/aic-dev-skill |
| `quality/review-evidence-gate` | `.ai/scripts/check-baseline-regression.sh` (`.ai/scripts/check-baseline-regression.sh`)<br>`template/.ai/scripts/check-baseline-regression.sh.jinja` (`template/.ai/scripts/check-baseline-regression.sh.jinja`) | exact (40, 0)<br>exact (55, 0) | Aucun |
| `workflow/aic-dev-skill` | `.ai/workflows/dev.md` (`.ai/workflows/dev.md`)<br>`docs/variables.md` (`docs/variables.md`)<br>`template/.ai/workflows/dev.md.jinja` (`template/.ai/workflows/dev.md.jinja`)<br>`tests/unit/test-aic-dev-workflow-contract.sh` (`tests/unit/test-aic-dev-workflow-contract.sh`)<br>`tests/unit/test-debate-config.sh` (`tests/unit/test-debate-config.sh`) | exact (17, 0)<br>exact (20, 0)<br>exact (32, 0)<br>exact (35, 0)<br>exact (44, 0) | core/template-engine, workflow/aic-dev-skill |
| `workflow/intentional-skills` | `.agents/skills/aic-ship/workflow.md` (`.agents/skills/aic-ship/**`)<br>`.claude/skills/aic-ship/workflow.md` (`.claude/skills/aic-ship/**`)<br>`template/.agents/skills/aic-ship/workflow.md.jinja` (`template/.agents/skills/aic-ship/**`)<br>`template/.claude/skills/aic-ship/workflow.md.jinja` (`template/.claude/skills/aic-ship/**`) | glob (24, 2)<br>glob (33, 2) | Aucun |

Fiches exigées par le hook sur le delta sans les documents : **8**. Worklogs modifiés : **8**.


## Remède et mesure après correction

Les deux capacités de `_lib.sh` possèdent réellement des fonctions du fichier ; les données seules ne peuvent pas les départager. La règle accepte une trace parmi les ex æquo au rang primaire, par fichier. Le classement, le propriétaire unique (même glob), le comportement des globs ex æquo et `touches_shared` restent inchangés.

Le nombre après est le minimum de fiches permettant de documenter tous les fichiers du delta : recherche exhaustive des sous-ensembles de candidates primaires, puis rejeu du véritable contrôle staged. Seule la collecte du delta est remplacée par la liste historique ; index historique injecté par le point d’entrée existant, bibliothèque du runtime courant. Le contrôle avant est celui du commit fusionné, le contrôle après celui du lot.

| PR | Worklogs obligatoires avant | Minimum après | Rejeu avant sans doc | Rejeu après avec le minimum |
|---|---:|---:|---|---|
| 10 | 8 | 5 | Refus, code 1 | Réussite, code 0 |
| 11 | 12 | 7 | Refus, code 1 | Réussite, code 0 |
| 12 | 8 | 5 | Refus, code 1 | Réussite, code 0 |

Ces nombres mesurent la contrainte du hook, pas les documents utiles au contenu du changement. Une feature dont le comportement change doit toujours être tenue à jour.

## Validation et auto-relecture

- `test-freshness-primary-coverer.sh` : le cas exact 1/2 échoue sur la règle précédente (code 1), puis réussit. Couverture de l’égalité dossier, du propriétaire unique exact/glob, d’une doc secondaire seule et des modes staged/worktree/diff.
- `test-check-feature-freshness.sh`, `test-freshness-unsupported-pattern-warning.sh`, `test-stop-turn-doc-gate.sh` (dont core/sample), `test-features-out-of-vcs.sh`, `test-review-delta-shared.sh` : réussites, codes 0.
- `check-feature-docs.sh --strict quality/doc-freshness` et `shellcheck -S error` sur le script et les tests modifiés : réussites, codes 0.
- Auto-relecture selon `.ai/review/common.md` : classement inchangé, documentation du rang secondaire insuffisante, une obligation conservée par fichier ; aucun secret ni dépendance ajouté. Le contrôle garantit une trace primaire, il ne peut pas garantir qu’elle décrit la bonne fonction du fichier partagé. Ce jugement reste une responsabilité de revue.
- Écart explicitement autorisé par la mission : ni débat ni passe adverse puisque Claude est indisponible. La PR reste en brouillon avec « Revue adverse à faire par Claude avant merge ». Les mesures du run témoin et le pilote restent hors mission.
