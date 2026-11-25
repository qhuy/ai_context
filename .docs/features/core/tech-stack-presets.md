---
id: tech-stack-presets
scope: core
title: Presets techniques par scope (Go, Expo)
keywords:
  - une seule techno par scope back et front
  - preset Go back performant peu cher à héberger
  - preset Expo application mobile App Store Play Store
  - back_tech front_tech remplacent tech_profile
  - tech_profile déprécié sans perte des réponses existantes
  - ajouter une stack sans combinaison par paire
status: active
type: feature
description: "Deux questions Copier back_tech et front_tech (une techno par scope) remplacent tech_profile et ajoutent les presets Go et Expo."
depends_on:
  - core/template-engine
  - core/preset-ds-skeletons
touches:
  - copier.yml
  - template/.ai/rules/tech-go.md.jinja
  - template/.ai/rules/tech-expo.md.jinja
  - template/.ai/rules/tech-dotnet.md.jinja
  - template/.ai/rules/tech-react.md.jinja
  - template/.ai/rules/stack-fullstack-dotnet-react.md.jinja
  - template/.ai/index.md.jinja
  - template/README_AI_CONTEXT.md.jinja
  - examples/*.yml
touches_shared:
  - docs/variables.md
  - README.md
  - MIGRATION.md
  - CHANGELOG.md
  - tests/smoke-test.sh
  - tests/unit/test-surface-manifest.sh
external_refs:
  frame: .docs/frames/2026-11-25-presets-tech-go-expo.md
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: spec
  step: "fiche créée ; presets Go et Expo rédigés et exclus temporairement"
  blockers: []
  resume_hint: "Lancer aic-dev : questions back_tech/front_tech dans copier.yml, défauts dérivés de tech_profile, puis exclusions, index, README consommateur, smoke, exemples, docs."
  updated: 2026-11-25
---

# Presets techniques par scope (Go, Expo)

## Résumé

Un projet généré choisit une techno pour son scope `back` et une pour son scope `front`. Deux presets s'ajoutent : Go pour un back performant et peu cher à héberger, Expo pour une application iOS, iPadOS, Android et web publiable sur les stores. `tech_profile` reste accepté mais déprécié.

## Objectif

`tech_profile` aplatit déjà « une techno back × une techno front » en une liste unique (`copier.yml:200-209`). Chaque nouvelle techno imposerait une valeur par combinaison. Séparer la question par scope rend l'ajout linéaire et explicite la règle « une seule techno par scope ».

## Périmètre

### Inclus

- Questions `back_tech` (`none`, `dotnet`, `go`) et `front_tech` (`none`, `react`, `expo`), posées seulement si le scope correspondant existe.
- Défauts dérivés de `tech_profile` pour ne perdre aucune réponse existante.
- Presets `tech-go.md` et `tech-expo.md`.
- Rendu conditionnel des règles tech, du contrat fullstack (.NET + React) et des squelettes DS (React) sur les nouvelles questions.
- Documentation, exemples, smoke-test et note de migration.

### Hors périmètre

- Preset Python ou autre techno.
- Contrat Go ↔ Expo (équivalent de `stack-fullstack-dotnet-react`).
- Profil de scopes « front seul ».
- Retrait de `tech_profile` (prévu en v2).
- Règles Cursor `.mdc` ou skills spécifiques par techno.

### Granularité / nommage

L'id nomme le livrable : presets techniques sélectionnés par scope.

## Invariants

- Une réponse `tech_profile` existante rend exactement les mêmes fichiers de règles qu'avant, sans réponse supplémentaire.
- Aucune règle tech n'est rendue pour `back_tech=none` et `front_tech=none`.
- Les fichiers tech restent chargés à la demande, jamais en Pack A.

## Décisions

- 2026-11-25 — Une seule techno par scope (décision humaine). Écarte le choix multiple, qui exposait les projets existants à une perte silencieuse : Copier remplace une réponse stockée hors `choices` par le défaut (`copier.yml:229-236`).
- 2026-11-25 — Go : paquet par domaine métier (`cmd/`, `internal/<domaine>/`), bibliothèque standard HTTP, `pgx` + `sqlc`, binaire statique. Clean Architecture + CQRS écartée : couches sans gain en Go.
- 2026-11-25 — Expo : organisation par feature alignée sur `tech-react`, workflow géré, EAS Build/Submit/Update.

## Comportement attendu

- `back_tech=go`, `front_tech=expo` → `.ai/rules/tech-go.md` et `.ai/rules/tech-expo.md` rendus et listés dans `.ai/index.md`.
- `back_tech=dotnet`, `front_tech=react` → rendu identique à l'ancien `fullstack-dotnet-react`.
- Ancien `tech_profile=react-next` sans nouvelle réponse → règles React et squelettes DS rendus.

## Contrats

- Questions Copier publiques : `back_tech`, `front_tech` ; `tech_profile` déprécié mais valide.
- Fichiers rendus : `.ai/rules/tech-{dotnet,go,react,expo}.md`, `.ai/rules/stack-fullstack-dotnet-react.md`, `docs/design-system-registry.md`, `docs/atomic-design-map.md`.

## Validation

- Smoke : matrice `back_tech × front_tech`, cas de compatibilité `tech_profile` seul, cas `none/none`.
- `tests/run-unit-tests.sh` et `tests/smoke-test.sh` complets verts.

## Droits / accès

Sans objet : aucune donnée ni permission d'exécution concernée.

## Données

Sans objet : seules les réponses Copier (`.copier-answers.yml`) sont concernées, voir Déploiement / rollback.

## UX

Sans objet : pas d'interface ; les deux questions Copier sont décrites dans Contrats.

## Observabilité

Sans objet.

## Déploiement / rollback

- Feature flag : aucun.
- Migration progressive : défauts dérivés de `tech_profile` ; note dans `MIGRATION.md`.
- Plan de rollback : revert du commit ; les réponses `tech_profile` restent valides.
- Vérifications post-déploiement : `copier update` d'un projet v1.20.0 `fullstack-dotnet-react` sans changement de règles.

## Risques

- Risques connus : évaluation d'un défaut Jinja pour une question non posée ou nouvelle pendant `copier update` (à prouver par le smoke).
- Décisions ouvertes : aucune.
- Points à revalider : revue adverse non croisée (Codex absent de la session).

## Cross-refs

- `core/template-engine` : questions et exclusions Copier.
- `core/preset-ds-skeletons` : squelettes DS rendus quand le front est React.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-presets-tech-go-expo.md`.
