# Worklog — workflow/project-overlay-onboarding

## 2026-06-19 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Skill aic-onboard — init/sync/migrate de l'overlay projet
- HANDOFF `core → workflow` confirmé par l'utilisateur
- Prérequis livré : `core/project-overlay-scope-registry` (contrat de forme, committé 0b6e685)
- `touches: []` au départ (fichiers du skill pas encore créés) — à figer en `aic-dev-plan`
- Source : cadrage `aic-frame` → `.docs/frames/2026-06-19-project-overlay-scope-registry.md`

## 2026-06-19 — implémentation (autopilote)
- Procédure canonique `template/.ai/workflows/project-overlay-sync.md.jinja` : modes init/sync/migrate, détection inférable, interview du non-inférable, garde-fous migrate (préserver/proposer/idempotent), durable vs volatile.
- Skill `aic-onboard` (mince → pointe vers la procédure) en parité Claude (`template/.claude/skills/aic-onboard/`) + Codex (`template/.agents/skills/aic-onboard/`).
- Runtime régénéré via `dogfood-update.sh --apply` ; `.claude/skills/aic-onboard/`, `.agents/skills/aic-onboard/`, `.ai/workflows/project-overlay-sync.md` générés.
- Smoke-test étendu : `aic-onboard` ajouté à la liste des skills publics, `project-overlay-sync` à la liste des workflows internes.
- Catalogues mis à jour : `workflow/claude-skills`, `core/aic-surface-canonical`.
- Bug détecté hors scope : `dogfood-update.sh --apply` supprime les frames datés de `.docs/frames/` (restaurés via git) → tâche flaggée pour `core/dogfood-runtime-sync`.
- Checks verts : drift ✅, shims ✅, check-features ✅, smoke-test ✅.
- `touches` figés sur les paths réels ; phase → done.

## 2026-06-19 — correctif statut
- `status: draft → active` : oubli au commit 39c0fa2, la feature est implémentée et live (incohérent avec `phase: done`). Aligné sur `core/project-overlay-scope-registry`.

## 2026-07-03 — metadata OKF
- Intent : backfill metadata `type: feature` signalée par le profil OKF warn-only.
- Fichiers/surfaces : `.docs/features/workflow/project-overlay-onboarding.md`, `.docs/features/workflow/project-overlay-onboarding.worklog.md`.
- Décision : ajout metadata uniquement ; aucun changement du skill `aic-onboard` ni de la procédure `project-overlay-sync`.
- Validation : `bash .ai/scripts/aic.sh migrate okf-type` ne doit plus signaler cette fiche ; `bash .ai/scripts/check-features.sh --no-write` ne doit plus émettre de warning `type` absent.
- Next : aucune action immédiate.

## 2026-07-07 — audit statut
- Intent : corriger l'incohérence auditée `status: active` + `progress.phase: done`.
- Preuve locale : worklog du 2026-06-19 indique `phase → done`; la fiche décrit un skill livré et validé.
- Décision : `status: done`, sans changement de comportement ni de surface.
- Validation prévue : `check-features --no-write` et `check-feature-docs --strict workflow/project-overlay-onboarding`.

## 2026-09-07 — questions une par une

- Propagation du contrat workflow/agent-behavior : les informations manquantes restent préparées par scope, mais l'utilisateur reçoit une seule question expliquée à la fois.
- Aucun changement du contrat d'overlay, des modes ou de la confirmation avant écriture. Validation de parité et de rendu portée par la refonte de restitution.

## 2026-09-23 — Réouverture (status: active, phase review) : invocation réservée à l'utilisateur
- Raison : piste 4 de l'analyse des skills `fxp/sdk` ; `aic-onboard` écrit sous `.ai/project/**`, une auto-invocation par le modèle sur une intention voisine (« configure le projet ») serait un effet non voulu. Réouverture au titre de `feature-done.md` § NON-NEGOTIABLE.

## 2026-09-23 — Travaux
- `disable-model-invocation: true` dans `.claude/skills/aic-onboard/SKILL.md` et son jinja ; copies Codex inchangées ; en-tête de `check-skills-parity.sh` (+ jinja) documente l'exception pour `aic` et `aic-onboard` et rappelle que les autres `aic-*` restent invocables par intention.

## 2026-09-23 — Revue adverse Codex
- Constat fondé : la normalisation retirait le marqueur pour tout skill, une désactivation accidentelle d'un skill intentionnel aurait passé la CI → exception bornée à `aic/SKILL.md` et `aic-onboard/SKILL.md` dans `check-skills-parity.sh` (+ jinja), test : les deux passent, `aic-foo` diverge.

## 2026-09-23 15:08 — DONE (re-clôture, retour status: done)

### Evidence
- `rg -c 'disable-model-invocation: true'` → 1 dans la copie Claude et son jinja, 0 dans les copies Codex ; `bash .ai/scripts/check-skills-parity.sh` ✅ ; `bash .ai/scripts/check-shims.sh` ✅ ; `bash .ai/scripts/check-dogfood-drift.sh` ✅ ; `bash tests/unit/test-check-skills-parity.sh` ✅ (cas 3 : exception tolérée) ; `check-feature-docs.sh --strict workflow/project-overlay-onboarding` ✅.

### Résumé livré
- `aic-onboard` ne se déclenche plus que sur `/aic-onboard` côté Claude ; parité Claude/Codex conservée.

### Commit suggéré
`feat(workflow): réserver aic-onboard à l'invocation explicite (disable-model-invocation)`
