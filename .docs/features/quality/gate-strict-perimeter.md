---
id: gate-strict-perimeter
scope: quality
title: Périmètre des checks stricts de la quality gate
keywords:
  - la gate échoue sur des fiches que je ne touche pas
  - FAIL hérité du dépôt et non du travail de la session
  - strict repo-wide sur un projet en adoption standard
  - bloquer seulement sur la fiche que je ferme
  - adoption_mode standard mais gate stricte
  - divergence entre la CI et la procédure locale
status: done
type: feature
description: "Les deux checks stricts repo-wide de la quality gate suivent adoption_mode comme le gabarit CI ; la complétude bloquante porte sur la fiche que la session ferme, pas sur l'état hérité du dépôt."
depends_on:
  - quality/ci-guard
  - quality/read-only-checks-contract
touches:
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .ai/quality/QUALITY_GATE.md
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - tests/unit/test-quality-gate-adoption-mode.sh
  - .docs/features/quality/gate-strict-perimeter.md
  - .docs/features/quality/gate-strict-perimeter.worklog.md
touches_shared:
  - CHANGELOG.md
product: {}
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
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-09-23"
  updated: 2026-09-23
---

# Périmètre des checks stricts de la quality gate

## Résumé

La Phase 1 de `.ai/workflows/quality-gate.md` lançait `check-feature-docs.sh --strict` et `check-feature-coverage.sh --strict` en dur, repo-wide, alors que le gabarit CI conditionne ces deux mêmes `--strict` sur `adoption_mode == 'strict'`. Un dépôt consommateur en `adoption_mode: standard` héritait donc d'un `❌ FAIL` de gate produit par l'état documentaire du dépôt, indépendant du travail de la session. Deux corrections : les `--strict` repo-wide de la Phase 1 suivent désormais `adoption_mode`, et la complétude bloquante passe par le check ciblé sur la fiche fermée, déjà connu de la Phase 3.

## Objectif

Une gate doit rendre un verdict sur le travail de la session, pas sur la dette du dépôt. Mesures rapportées le 2026-09-02 par le mainteneur du consommateur `bobv2-cadrage` (`_commit: v1.1.3`, `adoption_mode: standard`), non ré-exécutées depuis le repo source qui n'a pas accès à ce dépôt : `bash .ai/scripts/check-feature-docs.sh --strict` rendait `❌ FAIL` sur 19 fiches bloquantes — 137 sections manquantes et 3 placeholders, dont 18 fiches en `status: draft` — quand le même script en mode par défaut rendait `⚠️ PASS, 0 bloquant` sur exactement le même ensemble. Le mode strict ne détectait rien de neuf : il promouvait en bloquant ce que le mode par défaut signale déjà. Toute session, quel que soit son scope, héritait de ce FAIL.

L'incohérence était interne au rendu : `.github/workflows/ai-context-check.yml` lançait ces deux checks **sans** `--strict` en `standard` (le renfort strict vit dans un bloc `{% if adoption_mode == 'strict' %}` du gabarit), et `.ai/quality/QUALITY_GATE.md` rattachait déjà les deux `--strict` à « `adoption_mode=strict` côté template ». Seul `quality-gate.md` n'était pas conditionné.

## Périmètre

Inclus : la Phase 1, la Phase 3 et le rapport de Phase 4 de la procédure `quality-gate`, sur les deux faces du miroir runtime/template, plus la ligne correspondante de `.ai/quality/QUALITY_GATE.md`.

Hors périmètre :
- `check-feature-docs.sh` lui-même, dont le mode strict n'est pas assoupli — il détecte de vrais défauts, y compris 3 placeholders chez le consommateur, qui doivent rester bloquants pour la clôture de leur propre fiche ;
- le gabarit CI, déjà correct et pris comme référence d'alignement ;
- l'absence de lecture de `type:` par `check-feature-docs.sh` alors que `.ai/schema/feature.schema.json` en fait un champ requis à quatre natures — aucune règle ne prescrit aujourd'hui de sections différenciées par nature, et ce point ne pesait que 2 des 19 fiches bloquantes du consommateur. Sujet distinct, non traité ici.

## Invariants

- Les deux checks stricts repo-wide de la Phase 1 sont conditionnés sur `adoption_mode`, sur la même clause que le gabarit CI. Un mode d'adoption ne se contredit pas d'un fichier à l'autre.
- La complétude de la fiche fermée reste bloquante dans tous les modes d'adoption : la clause « pas de `status: done` sans check ciblé vert » de `.ai/workflows/feature-done.md` n'est pas affaiblie.
- Hors `adoption_mode: strict`, un constat repo-wide ne devient un fail que pour une fiche `status: done` incomplète — contrat de `check-feature-docs.sh` (sections et placeholders d'une fiche close toujours bloquants, lignes 201-202 et 241), volontairement non assoupli.
- Le runtime dogfoodé reste identique au rendu Copier du profil `standard`, condition vérifiée par `check-dogfood-drift.sh`.

## Décisions

Les deux leviers sont appliqués ensemble, et non l'un ou l'autre. Le conditionnement seul faisait disparaître le symptôme en `standard` mais le laissait entier en `strict`, où une session ne pouvait toujours pas fermer sa fiche sans hériter du dépôt. Le ciblage seul laissait vivre la contradiction avec la CI.

Le check ciblé est placé en Phase 3 plutôt que dans le bloc Bash de la Phase 1 : c'est la phase qui reçoit déjà l'argument scope de la gate, et l'invocation ciblée `--strict` y devient la première étape, alignée sur la formulation déjà utilisée par `.ai/workflows/feature-done.md` et `.ai/workflows/document-feature.md`.

Le repo source ai_context garde, lui, un strict repo-wide inconditionnel dans sa propre CI (`.github/workflows/ai-context-check.yml`) : un mainteneur du template n'a pas les mêmes obligations qu'un consommateur, et cette CI reste le filet contre une fiche non conforme committée depuis une session locale devenue non stricte.

## Comportement attendu

- `adoption_mode` autre que `strict` : la Phase 1 lance les deux checks en mode par défaut. Une fiche legacy `draft`/`active` incomplète ou un orphelin hérité y apparaît en `⚠️` et ne fait pas échouer la gate ; une fiche `status: done` incomplète reste `❌` (contrat du script) : compléter la fiche ou la rétrograder.
- `adoption_mode: strict` : la Phase 1 lance les deux checks en `--strict` repo-wide, contrat assumé de ce mode et identique à celui de la CI.
- Gate invoquée avec un scope : la Phase 3 lance `check-feature-docs.sh --strict` sur la fiche visée, bloquant quel que soit le mode.
- Le rapport de Phase 4 distingue la ligne repo-wide (statut `⚠️` hors mode strict, `❌` réservé à une fiche `done` incomplète) de la ligne ciblée sur la fiche fermée (statut `❌` si la fiche est incomplète).

## Contrats

Procédure : `.ai/workflows/quality-gate.md`, Phases 1, 3 et 4.

Commandes lancées en Phase 1 par `aic.sh ship` (liste `structural_checks`, `.ai/scripts/aic.sh`) hors mode strict :

```bash
bash .ai/scripts/check-feature-docs.sh
bash .ai/scripts/check-feature-coverage.sh
```

Commande bloquante de Phase 1 en `adoption_mode: strict`, et commande ciblée de Phase 3 dans tous les modes :

```bash
bash .ai/scripts/check-feature-docs.sh --strict
bash .ai/scripts/check-feature-docs.sh --strict quality/gate-strict-perimeter
```

Le paramètre de ciblage est celui documenté par le script lui-même (`.ai/scripts/check-feature-docs.sh:13`, résolution du chemin cible aux lignes 171-183) ; `check-feature-coverage.sh` n'accepte, lui, qu'un mode et reste donc repo-wide par construction.

## Validation

`bash tests/unit/test-quality-gate-adoption-mode.sh` — vert. Trois volets :

1. garde statique sur les deux faces du miroir : aucune ligne `check-feature-docs|coverage.sh --strict` inconditionnelle en Phase 1, présence du check ciblé, présence de la clause `adoption_mode` dans le gabarit ;
2. rendu Copier des profils `standard` et `strict` : le premier sans `--strict` repo-wide, le second avec, sans Jinja non résolu ;
3. comportement sur le rendu `standard` porteur d'une fiche `status: draft` incomplète et d'une fiche conforme : la commande de Phase 1 passe, `--strict` repo-wide échoue — le symptôme du consommateur est bien reproduit — le ciblé refuse la fiche incomplète et accepte la complète ; puis, une fiche `status: done` incomplète ajoutée, la même commande de Phase 1 échoue (exit 1), ce qui verrouille l'exception `done` du contrat.

Drift dogfood : rendu Copier `standard` du 2026-09-02 comparé au runtime, `.ai/workflows/quality-gate.md` et `.ai/quality/QUALITY_GATE.md` identiques au rendu.

Baseline repo source au même jour, inchangée par le correctif : `check-feature-docs.sh --strict` `✅ PASS`, `check-feature-coverage.sh --strict` 122 fichiers scannés, 0 orphelin.

## Historique / décisions

- 2026-09-02 — Symptôme remonté depuis `bobv2-cadrage` avec mesures des deux modes du check et relevé de l'incohérence interne au rendu. Hypothèse « gabarit CI conditionné, `quality-gate.md` non conditionné » confirmée par lecture des deux gabarits avant toute écriture. Correctif : conditionnement plus ciblage, test de régression, précision de `.ai/quality/QUALITY_GATE.md` sur la frontière entre bloquant ciblé et repo-wide.
- 2026-09-02 — Revue applicative (`aic-review`) : la prose promettait « jamais de fail repo-wide hors strict », faux pour une fiche `status: done` incomplète (reproduit sur le rendu `standard` : `❌ FAIL`, exit 1). Six emplacements précisés, exception `done` verrouillée par un troisième fixture du test ; provenance des chiffres consommateur explicitée.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `quality-gate.md` gagne une Phase 3 bis (preuve de revue du delta et non-régression, bloquantes dans tous les modes, jamais repo-wide) et deux lignes au tableau de preuve ; `QUALITY_GATE.md` gagne deux lignes à la frontière auto/humain et deux items d'evidence. Aucun `--strict` repo-wide inconditionnel ajouté (`test-quality-gate-adoption-mode.sh` vert). Ligne dans la fiche, worklog scellé.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/quality/QUALITY_GATE.md`, `.ai/workflows/quality-gate.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 1) : `quality-gate.md` Phase 1 lance `aic.sh knowledge check-links` en informatif ; `QUALITY_GATE.md` gagne une ligne « Liens vers les règles métier » à la frontière auto/humain (miroirs template). Aucun `--strict` repo-wide ajouté.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : la Phase 1 lance `aic.sh knowledge check-links --gate` : informatif, bloquant seulement si le projet pose `knowledge.links_strict: true` ; aucun `--strict` repo-wide inconditionnel.
- 2026-11-27 (HANDOFF workflow → quality, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : la Phase 1 de `quality-gate.md` lance `aic.sh knowledge check-links --gate --copies` et `QUALITY_GATE.md` le décrit (et miroirs) : copies restantes informatives, bloquantes seulement avec `knowledge.copies_strict: true` ; périmètre du mode strict de la gate inchangé.
- 2026-11-28 (HANDOFF workflow → quality, décision utilisateur « Bloquant par défaut », traversée par `workflow/knowledge-reference-extraction`, lot 3, non commité) : la Phase 1 de `quality-gate.md` lance `aic.sh knowledge check-links --gate --copies --reviews` ; les règles publiées sans relecture métier ni relecture croisée valide sont bloquantes par défaut, informatives si `knowledge.reviews_strict: false` ; synthèse de `QUALITY_GATE.md`, miroirs et `.ai/config.yml` (commentaire documenté) alignés.
- 2026-11-30 (HANDOFF workflow → quality, décision de la fiche `workflow/knowledge-rule-planned-then-verified`, lot 2) : l'appel `check-links` de `quality-gate.md` (et son miroir) passe `--changed` : une contradiction d'une référence hors du changement en cours est signalée sans bloquer ; une ligne seulement.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/workflows/quality-gate.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : la gate n'exige la déclaration que pour une fiche close ou qu'on clôt ; une simple retouche n'y contrôle que les liens du changement.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la gate ne porte plus l'exigence de déclaration (elle ne distingue pas clôture et retouche) ; `feature-done` seul la porte.
- 2026-12-20 (HANDOFF core → quality, porteur `core/aic-surface-canonical`) : la Phase 1 de `quality-gate.md` (et son miroir) lance `bash .ai/scripts/aic.sh ship` au lieu d'une liste de douze commandes ; le `--strict` repo-wide conditionné par `adoption_mode` vit désormais dans la liste d'`aic.sh` ; périmètre bloquant inchangé, vérifié par `test-quality-gate-adoption-mode.sh`.
- 2026-12-20 (HANDOFF core → quality, porteur `core/aic-surface-canonical`, code de retour) : `aic.sh ship` rend 1 quand un contrôle bloquant échoue, et la Phase 1 de `quality-gate.md` (et son miroir) décide sur ce code ; une fiche `draft` ou `active` incomplète ne fait qu'avertir (code 0), une fiche `done` incomplète bloque, vérifié par `test-quality-gate-adoption-mode.sh`.
