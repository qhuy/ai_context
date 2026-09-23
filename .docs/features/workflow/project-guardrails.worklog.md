# Worklog — workflow/project-guardrails

## 2026-04-28 — création
- Feature créée par décision utilisateur (question conversationnelle « manque-t-il un skill pour le contexte général projet ? »).
- Scope : workflow.
- Intent initial : skill `/aic-project-guardrails` (non-goals + glossaire métier) pour orienter l'agent sans dupliquer le README.
- Décisions clés :
  - Resserrage du périmètre original (Vision/Users écartés, redondants avec README).
  - Fichier généré sous `.ai/guardrails.md` (orientation agent), pas `{{ docs_root }}/` (doc métier).
  - Pas d'injection runtime — référencement Pack A uniquement (1 lecture/session, coût tokens nul).
  - Skill exposé utilisateur (pas interne), idempotent.

## 2026-04-28 11:57 — auto
- Fichiers modifiés :
  - template/.ai/index.md.jinja
  - template/.claude/skills/aic-project-guardrails/SKILL.md.jinja
  - template/.claude/skills/aic-project-guardrails/workflow.md.jinja
  - template/README_AI_CONTEXT.md.jinja

## 2026-04-28 12:04 — auto
- Fichiers modifiés :
  - copier.yml
  - tests/smoke-test.sh

## 2026-05-04 — freshness
- Impact indirect : `copier.yml` évolue pour les skills Codex, sans changer la procédure project-guardrails.
- Validation associée : smoke-test complet PASS.
## 2026-05-05 — freshness
- Impact transversal : l'overlay projet clarifie la migration des règles locales et garde les guardrails génériques on-demand.
- Validation associée : `check-shims.sh` et smoke-test PASS.

## 2026-05-06 — freshness
- Impact indirect : `README_AI_CONTEXT.md`, son template et `copier.yml` mentionnent le nouveau skill documentaire sans changer la procédure guardrails.
- Les règles projet restent dans `.ai/project/**` et chargées via `.ai/project/index.md` seulement.
- Validation associée : `check-ai-references.sh`, smoke-test PASS.
## 2026-05-06 — freshness
- Intent : tracer l'impact des messages README/Copier sur le cadrage `aic-frame` et les guardrails on-demand.
- Validation : couvert par `check-shims` et `tests/smoke-test.sh`.

## 2026-05-06 22:50 — freshness
- Impact indirect : `copier.yml` mis à jour pendant le durcissement post-cross-check (round 4 workflow/intentional-skills).
- Aucun changement sur la procédure project-guardrails ni sur `.ai/guardrails.md`.
- Validation associée : `check-feature-freshness.sh` (staged) PASS attendu.

## 2026-05-08 — freshness
- Impact indirect : nettoyage drift README runtime/template + note mainteneur PROJECT_STATE (driver core/dogfood-runtime-sync).
- Aucun changement de contrat propre a cette feature.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : README runtime/template mentionnent les politiques MCP et subagents sans charger `.ai/guardrails.md` par defaut.
- Aucun changement sur la procedure project-guardrails.
- Validation : `check-shims`, `check-features` et smoke-test PASS.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/index.md
  - template/.ai/index.md.jinja

## 2026-07-03 — done
- Intent : clôturer `project-guardrails` après vérification que `.ai/guardrails.md` reste hors Pack A et on-demand.
- Fichiers/surfaces : `.docs/features/workflow/project-guardrails.md`, `.docs/features/workflow/project-guardrails.worklog.md`.
- Décision : statut `done`; réouverture seulement si guardrails.md devient contexte obligatoire ou si le contrat non-goals/glossaire change.
- Validation : relecture `.ai/index.md`; `bash .ai/scripts/check-shims.sh`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash .ai/scripts/check-feature-docs.sh --strict workflow/project-guardrails`; `bash .ai/scripts/check-features.sh --no-write`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-08 — couverture audit strict
- Surfaces couvertes touchées dans le delta d'audit strict : `.ai/index.md` et `template/.ai/index.md.jinja`.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-09-07 — questions une par une

- Propagation du contrat workflow/agent-behavior : remplacer le questionnaire initial groupé par une question expliquée à la fois, avec attente de réponse.
- Aucun changement du contrat non-goals/glossaire ou du chargement à la demande. Validation de parité et de rendu portée par la refonte de restitution.

## 2026-09-23 — Réouverture (status: active, phase review) : anti-synonymes du glossaire
- Raison : piste 2 de l'analyse des skills `fxp/sdk` ; un glossaire sans synonymes proscrits décrit mais n'oriente pas. Réouverture au titre de `feature-done.md` § NON-NEGOTIABLE.

## 2026-09-23 — Travaux
- `.ai/workflows/project-guardrails.md` (+ jinja, édition ciblée identique) : Phase 3 demande les synonymes à proscrire, Phase 4 les affiche, le gabarit porte `_Éviter_`. `.ai/guardrails.md` (dogfood, source-only) : `_Éviter_` sur Feature mesh, Frame, Worklog.

## 2026-09-23 — Revue adverse Codex
- Contrat précisé : ligne `_Éviter_` obligatoire dès qu'un synonyme trompeur existe, omise sinon ; exemple dogfood complété sur les six termes (Scope, Pack A, Dogfood drift ajoutés).

## 2026-09-23 15:07 — DONE (re-clôture, retour status: done)

### Evidence
- `bash .ai/scripts/check-dogfood-drift.sh` ✅ ; `bash .ai/scripts/check-feature-docs.sh --strict workflow/project-guardrails` ✅ ; `diff` des passages ajoutés runtime/jinja identiques.

### Résumé livré
- Glossaire métier avec anti-synonymes, du recueil au gabarit.

### Commit suggéré
`feat(workflow): anti-synonymes (_Éviter_) dans le glossaire métier des guardrails`
