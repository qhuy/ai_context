---
id: feature-new-approval-step
scope: workflow
title: Validation explicite avant création et développement feature
status: active
depends_on:
  - workflow/feature-granularity
touches:
  - .ai/workflows/feature-new.md
  - template/.ai/workflows/feature-new.md.jinja
touches_shared: []
product: {}
keywords:
  - proposition avant écriture
  - synthèse actionnable
  - dire go ok oui
  - STOP tant que non validé
  - pas de développement automatique
  - correction ramène au cadrage
  - accord humain avant d'écrire
  - tâches logiques et risques
external_refs: {}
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
  phase: review
  step: "demande explicite de créer la fiche = accord, sauf règle métier nouvelle, modifiée ou ambiguë"
  blockers: []
  resume_hint: "livrer avec le module « fiches et règles métier » de la 3.1, puis clôturer"
  updated: 2026-12-28
type: feature
---

# Validation explicite avant création et développement feature

## Résumé

Modifier le workflow de création de feature pour qu'il propose d'abord une synthèse actionnable, puis attende validation humaine avant d'écrire la fiche ou d'orienter vers le développement.

## Objectif

Éviter que la création de feature donne l'impression de partir directement en développement. La procédure doit cadrer l'intention, exposer les tâches logiques, impacts, risques et conseils éventuels, puis demander une validation explicite.

## Périmètre

### Inclus

- Procédure canonique `.ai/workflows/feature-new.md`, consommée en interne par les skills qui créent une fiche (`aic-frame` après confirmation, `aic-document-feature`).
- Format de synthèse avant écriture.
- Règle de STOP tant que l'utilisateur n'a pas validé.

### Hors périmètre

- Modification de la quality gate.
- Automatisation de la validation utilisateur.
- Changement des scripts de génération d'index ou de checks.
- Exécution automatique du développement après création.

### Granularité / nommage

- Cette fiche couvre le comportement du workflow `feature-new`, pas les autres skills de livraison.

## Invariants

- Lean context conservé : la proposition s'appuie sur les lectures déjà obligatoires et des recherches ciblées si nécessaire.
- Pas d'écriture de fiche sans accord : demande explicite de la créer, ou proposition validée.
- Une règle métier nouvelle, modifiée ou ambiguë demande toujours une proposition validée.
- Pas de développement applicatif dans la procédure `feature-new`.
- Les règles anti fourre-tout restent appliquées avant la proposition.

## Décisions

- Ajouter une phase `Proposition avant écriture` entre le cadrage et la création de fiche.
- La proposition doit contenir : cible feature, tâches logiques, impacts, risques, validations et conseils éventuels.
- La validation doit être explicite (`go`, `ok`, `oui`, ou correction utilisateur).
- « Crée la fiche » vaut accord pour l'écrire en brouillon (accord de Huy, 2026-12-28). Une fiche ne concerne que sa feature et se corrige à la relecture ; la page d'une règle métier sert à toutes les features, une erreur s'y propage : elle garde la question.

## Comportement attendu

Quand l'utilisateur demande de créer la fiche et qu'aucune règle métier n'est nouvelle, modifiée ou ambiguë, l'agent l'écrit en brouillon et rend compte. Dans les autres cas, il propose d'abord ce qu'il va créer et pourquoi. Il attend ensuite la validation avant de créer `.docs/features/<scope>/<id>.md` et son worklog. Après création, il indique la suite sans démarrer le développement applicatif.

## Contrats

- `feature-new` ne crée rien sans demande explicite de créer la fiche ou proposition validée.
- Le format de proposition est stable et court.
- Une correction utilisateur ramène à la phase de cadrage, puis génère une nouvelle proposition.

## Validation

- `bash .ai/scripts/build-feature-index.sh --write`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh workflow/feature-new-approval-step`

Preuve de clôture 2026-07-03 :

- Relecture `.ai/workflows/feature-new.md` et `template/.ai/workflows/feature-new.md.jinja`.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/feature-new-approval-step` PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash tests/smoke-test.sh` PASS.

## Droits / accès

Non requis : workflow documentaire uniquement.

## Données

Non requis : aucune donnée applicative impactée.

## UX

Non requis : aucune interface applicative impactée.

## Observabilité

Non requis : aucun signal runtime impacté.

## Déploiement / rollback

Rollback par revert documentaire des deux workflows modifiés.

## Risques

- Proposition trop lourde : le skill redeviendrait pénible pour les petites features.
- Validation trop floue : l'agent pourrait interpréter un échange comme un feu vert.

## Cross-refs

- `workflow/feature-granularity` : la proposition doit inclure la vérification anti fourre-tout.

## Historique / décisions

2026-05-04 : création pour ajouter une étape de proposition validable à `feature-new`.
2026-05-04 : phase de proposition avant écriture ajoutée au workflow canonique et au skill.
2026-05-04 : phase propagée au template Copier et dogfood runtime aligné.
2026-07-03 : DONE. Contrat relu côté runtime/template/wrapper Codex ; validation explicite conservée avant toute écriture.
2026-07-07 : le wrapper Codex `aic-feature-new` (couverture incidente, jamais propriétaire du contrat) est retiré par `workflow/intentional-skills` (P3) — la procédure canonique `.ai/workflows/feature-new.md` reste inchangée et porte seule le contrat, consommée en interne par les skills.
2026-09-01 : contrat de validation étendu par `workflow/feature-id-naming-guard` (id modifié après un go ⇒ la validation tombe, re-présentation obligatoire) ; la proposition avant écriture reste inchangée.
2026-09-07 : le check-before-create devient progressif et précède toujours la proposition ; aucune écriture ni implémentation n'est autorisée avant le même accord explicite.
2026-12-28 : la proposition porte une ligne « Règles métier » (référence appliquée, changée ou à créer d'abord) ; aucune écriture avant l'accord explicite (porteur `workflow/knowledge-business-rule-links`).
2026-12-28 : réouverture. Une demande explicite de créer la fiche vaut accord ; l'accord reste demandé pour une règle métier nouvelle, modifiée ou ambiguë.
