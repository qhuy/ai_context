# Worklog — workflow/feature-granularity

## 2026-05-04 — création
- Feature créée par /aic-feature-new
- Scope : workflow
- Intent initial : formaliser une règle de granularité anti fourre-tout pour les fiches feature

## 2026-05-04 — implémentation
- Fichiers modifiés :
  - `.ai/workflows/feature-new.md`
  - `.agents/skills/aic-feature-new/workflow.md`
  - `.docs/FEATURE_TEMPLATE.md`
- Check anti fourre-tout ajouté avant le check de collision d'id.
- Note de granularité et exemples `passage` ajoutés au template.
- Pas de quality gate automatisée ajoutée.

## 2026-05-04 — correction gate
- Fiche nettoyée des placeholders conditionnels du template.
- Modules non requis explicités comme non applicables.

## 2026-05-04 19:12 — DONE

### Evidence
- Build : `bash .ai/scripts/check-shims.sh && bash .ai/scripts/check-ai-references.sh && bash .ai/scripts/check-features.sh` ✅
- Tests : `bash .ai/scripts/check-feature-docs.sh --strict workflow/feature-granularity && bash .ai/scripts/check-feature-coverage.sh` ✅
- Observabilité lean context : `bash .ai/scripts/measure-context-size.sh` ✅

### Résumé livré
- Check anti fourre-tout ajouté à `.ai/workflows/feature-new.md`.
- Workflow du skill `/aic-feature-new` aligné avec la même règle.
- Template feature enrichi avec note de granularité, exemples OK et slugs à éviter.
- Aucun quality gate automatisée fragile ajoutée.

### Commit suggéré
docs(workflow): formaliser la granularité des fiches feature

(Respecte Conventional Commits — fr.)

## 2026-05-06 — freshness
- Impact indirect : le wrapper Codex `aic-feature-new` a été resynchronisé depuis le rendu Copier minimal.
- Aucun changement de règle de granularité ; la procédure canonique reste `.ai/workflows/feature-new.md`.

## 2026-05-06 22:46 — auto
- Fichiers modifiés :
  - .agents/skills/aic-feature-new/workflow.md

## 2026-07-07 — couverture incidente (workflow/intentional-skills, P3)
- Retrait du wrapper `.agents/skills/aic-feature-new/workflow.md` de `touches` : fichier supprimé (chantier P3), jamais propriétaire de la règle anti fourre-tout — `.ai/workflows/feature-new.md` la porte seule. Aucun changement de comportement.

## 2026-07-24 — couverture incidente (v1.0, type requis)
- `.docs/FEATURE_TEMPLATE.md` : `type` documenté comme requis depuis v1.0 (commentaire inline + liste « Frontmatter obligatoire »). Aucun changement des règles de granularité/nommage.

## 2026-08-21 — HANDOFF depuis core / starter keywords

- Le starter expose `keywords: []` afin de forcer une décision de vocabulaire au moment de rédiger
  une fiche. Les règles de granularité, de nommage et de split restent inchangées.
- Freshness uniquement ; aucun comportement workflow ajouté. Retour au scope primaire
  `core/feature-intent-retrieval` après validation stricte.

## 2026-09-01 — couverture incidente (workflow/feature-id-naming-guard)
- La clause post-go de `feature-new` Phase 2 (propriété `feature-id-naming-guard`) est élargie aux éléments structurants de la proposition (scope, périmètre, touches). La règle anti fourre-tout reste inchangée.

## 2026-09-07 — HANDOFF depuis core/feature-intent-retrieval

- `feature-new` remplace la lecture du dossier par une recherche progressive et un contrôle exact du chemin.
- Décision : compléter une fiche existante lorsque son objectif et son DONE correspondent ; la granularité anti fourre-tout reste inchangée.
- Validation ciblée : `test-context-retrieval-guidance.sh` PASS. Retour au scope primaire `core` pour la gate complète.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.docs/FEATURE_TEMPLATE.md`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.
