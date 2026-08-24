---
id: project-overlay-stable
scope: core
title: Overlay projet stable
status: done
depends_on: []
touches:
  - "template/.ai/OWNERSHIP.md.jinja"
  - "template/.ai/templates/project-overlay/README.md.jinja"
  - ".ai/OWNERSHIP.md"
  - ".ai/templates/project-overlay/README.md"
  - "tests/unit/test-project-overlay.sh"
touches_shared:
  - "template/.ai/index.md.jinja"
  - ".ai/index.md"
  - "docs/upgrading.md"
  - "copier.yml"
  - "template/README_AI_CONTEXT.md.jinja"
  - ".ai/scripts/check-dogfood-drift.sh"
  - ".ai/scripts/dogfood-update.sh"
  - "README.md"
keywords:
  - garde-fou anti-écrasement _skip_if_exists
  - absent du scaffold par défaut
  - drift dogfood ignore les fichiers locaux
  - règles locales survivent à la mise à jour Copier
  - lu après les règles générales avant le scope
  - exemple vit sous templates pas sous project
  - check-shims passe sans le fichier overlay
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: done
  step: "overlay projet stable, optionnel et project-owned validé"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir si _skip_if_exists, l'ownership .ai/project/** ou le chargement Pack A changent"
  updated: 2026-07-03
type: feature
---

# Overlay projet stable

## Résumé

Ajouter un overlay projet optionnel sous `.ai/project/**` pour isoler les règles locales des fichiers gérés par le template.

## Objectif

Permettre aux repos consommateurs de conserver durablement leurs règles locales lors des mises à jour Copier, sans déplacer les règles génériques existantes.

## Périmètre

### Inclus

- Chargement minimal de `.ai/project/index.md` depuis l'index principal si le fichier existe.
- Documentation ownership template/project.
- Exemple de structure project overlay.
- Checks adaptés pour ne pas signaler `.ai/project/**` comme dérive template.

### Hors périmètre

- Migration automatique de règles existantes.
- Obligation de créer `.ai/project/index.md`.
- Déplacement des règles génériques `.ai/rules/**`.

## Invariants

- `.ai/project/**` est project-owned.
- Les agents ne chargent pas récursivement `.ai/project/**`.
- Un repo sans overlay garde le comportement actuel.

## Décisions

- L'exemple vit sous `.ai/templates/project-overlay/README.md`, pas directement sous `.ai/project`, pour éviter de rendre l'overlay présent par défaut.
- Copier est configuré avec `_skip_if_exists` sur `.ai/project/**` comme garde-fou anti-écrasement.

## Comportement attendu

Si `.ai/project/index.md` existe, l'agent le lit après les règles générales et avant les règles de scope. Sinon, aucune action ni erreur.

## Contrats

- Entrée overlay : `.ai/project/index.md`.
- Ownership projet : tout `.ai/project/**`.
- Ownership template : `.ai/index.md`, `.ai/rules/**`, `.ai/workflows/**`, `.ai/scripts/**`, `.ai/templates/**`.

## Validation

- `check-shims` passe sans `.ai/project/index.md`.
- `check-ai-references` accepte des liens vers des fichiers existants sous `.ai/project/**`.
- Le drift dogfood ignore les fichiers projet sous `.ai/project/**`.

## Historique / décisions

Créé pour stabiliser les règles locales des repos consommateurs pendant `copier update`.

- 2026-07-03 : fiche clôturée en `done`. Le contrat socle est validé : `.ai/project/**` reste absent du scaffold par défaut, project-owned via `_skip_if_exists`, chargé seulement si `.ai/project/index.md` existe, et ignoré par le drift dogfood. L'extension registre de scopes est portée séparément par `core/project-overlay-scope-registry`, déjà clôturée. Doc Impact Decision : C — fiche feature et worklog mis à jour.
