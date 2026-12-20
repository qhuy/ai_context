---
id: aic-shell-decision-counter-opinion
scope: core
title: Lire une décision structurante et contrôler son contre-avis (capacité aic-shell)
status: active
type: contract
capabilities:
  - aic-shell/decision-counter-opinion
description: "Capacité shell qui extrait d'un registre ou d'un cadrage la proposition d'une décision structurante, calcule son empreinte et dit si un contre-avis porte ses trois rubriques remplies, sans rien écrire dans le dépôt."
depends_on: []
touches:
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-adverse-review.sh
product: {}
keywords:
  - lire le bloc d'une décision structurante
  - empreinte d'une proposition de décision
  - contre-avis périmé après retouche
  - rubriques vides d'un contre-avis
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
  step: "trois fonctions livrées avec le mode --decision d'adverse-review.sh, en attente de livraison"
  blockers: []
  resume_hint: "le contrôle du lot 2 (quality/review-evidence-gate) lit les décisions par ces fonctions et ajoute un depends_on vers cette fiche"
  updated: 2026-12-20
---

# Lire une décision structurante et contrôler son contre-avis (capacité aic-shell)

## Résumé

Trois fonctions de `.ai/scripts/_lib.sh` lisent le bloc `### D1 — …` d'une section `## Décisions structurantes`,
calculent l'empreinte de sa proposition et vérifient qu'un contre-avis est rempli.

## Objectif

Donner une seule lecture du format à la commande qui produit un contre-avis et au contrôle prévu qui le vérifiera :
deux lectures différentes rendraient un avis valable pour l'une et périmé pour l'autre.

## Périmètre

### Inclus

- `decision_proposal`, `decision_fingerprint`, `decision_review_complete`.

### Hors périmètre

- Choisir et lancer le relecteur : `core/aic-review-adverse-ai`.
- Lire le choix et la réponse, ou refuser une décision sans contre-avis.
- Juger la qualité d'un avis.

## Invariants

- Seuls le titre et les rubriques Question, Options, Recommandation et Faits forment la proposition ; Contre-avis, Choix
  et Réponse au contre-avis n'y entrent jamais.
- Une ligne hors format est refusée, jamais transmise ni ignorée en silence.
- Un bloc de code n'ouvre ni section ni décision.
- Aucune dépendance hors `awk`, `tr` et l'outil de hachage de `_file_sha256`.

## Comportement attendu

- Remplir le choix ou couper une ligne autrement ne change pas l'empreinte ; retoucher une option la change.
- Une rubrique sans aucun mot (vide, `---`, `…`) est refusée, dans la proposition comme dans l'avis.

## Contrats

- `decision_proposal <fichier> <id>` : proposition sur la sortie standard, code 0. Code 1 et motif sur la sortie
  d'erreur si le bloc est absent, en double, incomplet ou hors format ; une sortie partielle est alors possible :
  l'appelant teste le code avant de s'en servir.
- `decision_fingerprint <texte>` : `sha256:<hex>` du texte, espaces et sauts de ligne réduits à une espace ; code 1 sans
  outil de hachage. Écrit un fichier temporaire hors du dépôt, supprimé aussitôt.
- `decision_review_complete <fichier>` : code 0 si `## Objection`, `## Coût si la décision est fausse` et
  `## Meilleur argument contre la recommandation` portent chacune un mot. Verdict, sous-titre, balise de code et
  commentaire HTML d'une ligne ne comptent pas. Le verdict lui-même est lu par l'appelant.
- Exemple : `p="$(decision_proposal registre.md D1)" && decision_fingerprint "$p"`.
- Fournisseur unique de `aic-shell/decision-counter-opinion` ; racine `aic-shell` = `.ai/scripts`.
- Consommateur relié par `depends_on` : `core/aic-review-adverse-ai`.

## Décisions

- 2026-12-20 — **créer plutôt que réutiliser** (trace `.ai/rules/utility-reuse.md`) : requêtes et candidats consignés
  dans `core/aic-review-adverse-ai`, section Décisions. Aucun lecteur existant n'extrait un bloc `###` avec ses rubriques.
- Une capacité et non trois : les fonctions partagent un même format et n'ont pas de sens séparément.

## Validation

- `tests/unit/test-adverse-review.sh`, section « Contre-avis sur une décision » : bloc absent, hors section, en double,
  incomplet, hors format, réduit à un séparateur ; empreinte ; rubriques d'avis vides ou sans mot.
- `bash .ai/scripts/check-features.sh --no-write` (racine, unicité et type de la capacité).

## Risques

- Les titres et rubriques sont en français et exacts : une variante est refusée, avec le motif.
- Un mot est une suite de lettres ou de chiffres ASCII : un texte écrit seulement dans un autre alphabet serait jugé vide.

## Cross-refs

`core/aic-review-adverse-ai` (producteur de l'avis), `quality/review-evidence-gate` (contrôle prévu),
`.docs/frames/2026-12-20-contre-avis-decisions-structurantes.md` (format et lots).

## Historique / décisions

- 2026-12-20 : création, exigée par la relecture croisée du lot 1 (`aic-review-adverse-ai/review/2026-12-20-4ba46521.md`).
