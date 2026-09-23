# Worklog — workflow/aic-frame-external-reference

## 2026-05-11 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Rendre aic-frame exploitable comme cadrage durable référençable
- Contraintes initiales : ne pas modifier AI Debate, ne pas importer ses workflows, préserver la confirmation humaine avant création de feature.

## 2026-05-11 — implémentation
- Rédaction `aic-frame` resserrée sur les workflows Claude/Codex runtime et templates.
- Ajout du challenge IA, du routage `feature|doc|adr|manual|diagnose|dropped`, des critères terminé/bloqué et du mode durable `execution_ref`.
- Garde-fous conservés : pas de code, pas de feature sans confirmation humaine, pas d'import de workflow externe.
- Validation : `check-features`, `check-feature-docs workflow/aic-frame-external-reference`, `check-dogfood-drift`, `git diff --check` PASS.
- Smoke complet : PASS sur copie temporaire avec index Git propre.
- Note : le smoke complet lancé directement depuis le repo courant échoue au test `[6/28]` parce que l'index Git contient déjà des fichiers staged hors de cette feature ; je n'ai pas unstaged ces changements.

## 2026-05-11 — questions de cadrage
- Correction post-review : une intention trop vague doit déclencher toutes les questions nécessaires au cadrage, pas une seule question bloquante.
- Les questions sont bornées aux décisions utiles, groupées par thème et séparées entre `Bloquant maintenant` et `À valider plus tard`.

## 2026-05-12 — arbitrage AI Debate 0015 appliqué
- Décision humaine : validation du cahier des charges et du plan A1-A5.
- Ajout du cadrage adaptatif automatique `low|standard|high`, avec justification visible et override humain explicite.
- Ajout de la table d'incertitudes pour distinguer blocage immédiat, hypothèse de travail, risque accepté et validation différée.
- Création du template durable `.docs/frames/0000-template.md` et de sa version Copier.
- Vérification du schéma : `external_refs.frame` est déjà autorisé par `.ai/schema/feature.schema.json`.
- Repositionnement de `aic.sh frame` comme bootstrap de contexte, avec alias explicites `frame-bootstrap` et `frame-context`.
- Documentation utilisateur clarifiée dans `README.md`, `README_AI_CONTEXT.md` et le template README.
- Validations PASS : `bash -n .ai/scripts/aic.sh`, `bash -n template/.ai/scripts/aic.sh.jinja`, `bash .ai/scripts/aic.sh frame "test cadrage"`, `check-features`, `check-feature-docs --strict workflow/aic-frame-external-reference`, `check-dogfood-drift`, `check-agent-config`, `check-ai-references`, `check-feature-coverage`, `check-shims`, `measure-context-size`, `tests/smoke-test.sh`.

## 2026-06-19 11:47 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-19-project-overlay-scope-registry.md
## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - template/.ai/scripts/aic.sh.jinja

## 2026-06-25 — impact OKF (additif, hors comportement)
- `aic.sh(.jinja)` étendu par `core/okf-strict-profile` : sous-dispatch `migrate okf-type` ; le défaut `migrate` et la commande `frame` restent inchangés.
- Aucun impact sur le cadrage `aic frame` / `execution_ref` : extension rétro-compatible. Feature reste `done`.

## 2026-06-28 — couverture incidente (frame remédiation : avancement A1/A2)
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` mis à jour (avancement Phase 1). Aucun changement de comportement.

## 2026-06-28 — couverture incidente (frame remédiation : avancement 2e vague + A9)
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` mis à jour. Aucun changement de comportement.

## 2026-06-28 23:10 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-28-audit-strategique-remediation.md

## 2026-06-28 — couverture incidente (frame remédiation : C1 cadré + fiche)
- `.docs/frames/2026-06-28-audit-strategique-remediation.md` mis à jour (C1 cadré, fiche créée). Aucun changement de comportement.

## 2026-06-29 — couverture incidente (frame remediation : C1 core livre)
- Frame mis a jour (C1 implemente). Aucun changement de comportement.

## 2026-06-29 11:39 — auto
- Fichiers modifiés :
  - .docs/frames/2026-06-28-audit-strategique-remediation.md

## 2026-06-29 — couverture incidente (frame remediation : C2c livre)
- Frame mis a jour (C2c fait, C2a/b routes vers feature-mesh). Aucun changement de comportement.

## 2026-06-29 — couverture incidente (frame remediation : C2b livre)
- Frame mis a jour (C2b fait, C2a = enhancement a cadrer). Aucun changement de comportement.

## 2026-06-29 — couverture incidente (clôture frame : C2a-doc + A7)
- Frame mis a jour (C2a resolu, cloture session). Aucun changement de comportement.

## 2026-06-29 — couverture incidente (finding #6 : fraîcheur du frame)
- Frame remediation : `updated_at` 2026-06-28 → 2026-06-29 + `next_hint` aligné (A8/C2/finding #3 sortis de la todo, items mineurs conservés). Aucun changement de comportement.

## 2026-06-30 — débrayage vers aic-pilot
- `aic-frame` ajoute `route=pilot` pour les audits, suivis transverses et demandes trop larges pour une intention unique.
- Les templates de frames acceptent désormais `pilot` comme décision de routage.
- Reclassification freshness `(a')` : `aic-frame` et les templates `.docs/frames` restent propriétaires exacts de `workflow/aic-frame-external-reference`; `workflow/aic-pilot` référence ces surfaces en `touches_shared`.

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- workflow.md des skills d'analyse (aic-review/diagnose/pilot/frame, Claude+Codex+templates) : une règle non négociable « discipline de preuve » ajoutée — toute affirmation prouvée (source citée) ou étiquetée Hypothèse / À vérifier. Aucun changement du contrat propre de cette fiche. Validation portée par `workflow/evidence-discipline`.

## 2026-07-08 — couverture audit strict
- Surfaces couvertes touchées dans le delta d'audit strict : `.agents/skills/aic-frame/workflow.md`, `.claude/skills/aic-frame/workflow.md` et leurs miroirs template.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - .agents/skills/aic-frame/workflow.md
  - .claude/skills/aic-frame/workflow.md
  - template/.agents/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-frame/workflow.md.jinja

## 2026-09-07 — HANDOFF depuis core/feature-intent-retrieval

- Les quatre workflows `aic-frame` recherchent désormais une fiche existante via la séquence commune avant d'en proposer une nouvelle.
- La logique reste référencée depuis `.ai/index.md` et les scripts core ; aucune duplication du moteur ni modification du format `execution_ref`.
- Validation ciblée : parité Claude/Codex et `test-context-retrieval-guidance.sh` PASS.

## 2026-09-23 — Réouverture (status: active, phase review) : pistes 2-3 de l'analyse des skills fxp/sdk
- Raison : reprise du workflow `aic-frame` pour trois idées retenues de `mattpocock/skills` (anti-synonymes du glossaire, « explorer avant de demander », critères d'ADR). Réouverture au titre de `feature-done.md` § NON-NEGOTIABLE ; `workflow/feature-id-naming-guard` (actif) déclare le même fichier en `touches:`, entrée posée dans son worklog.

## 2026-09-23 — Travaux
- Quatre copies du workflow (`.claude`, `.agents`, jinja ×2) : CONTEXT LOADING (section Glossaire seule, sur signal lexical), Phase 2 (conflit de vocabulaire, explorer avant de demander), route `adr` (trois conditions cumulatives, forme frame `route: adr`, pas de dossier séparé). Les jinja gardent `{{ docs_root }}/frames`.

## 2026-09-23 — Revue adverse Codex (pistes 2-3-4, une passe)
- Deux constats fondés corrigés : le chargement du glossaire « sur terme métier » était circulaire (on ne reconnaît pas un alias sans le glossaire) → section Glossaire chargée systématiquement, seule et bornée ; le repli hors ADR supposait une fiche existante → sinon la décision reste dans la frame courante. Quatre constats « Standards » écartés : artefacts d'un instantané antérieur au commit des correctifs core (`4edddf3`).

## 2026-09-23 15:07 — DONE (re-clôture, retour status: done)

### Evidence
- `bash .ai/scripts/check-skills-parity.sh` ✅ ; `bash .ai/scripts/check-dogfood-drift.sh` ✅ ; `bash .ai/scripts/check-shims.sh` ✅ ; `bash .ai/scripts/check-feature-docs.sh --strict workflow/aic-frame-external-reference` ✅ ; les trois clauses présentes dans les quatre copies (`rg -c`).
- Non prouvé ici : acceptation comportementale (à observer sur les prochains cadrages réels, comme pour `feature-id-naming-guard`).

### Résumé livré
- `aic-frame` challenge le vocabulaire contre le glossaire métier, tranche par le dépôt ce qui peut l'être, et n'ouvre un ADR que sur trois conditions cumulatives.

### Commit suggéré
`feat(workflow): challenge lexical, exploration avant question et critères d'ADR dans aic-frame`
