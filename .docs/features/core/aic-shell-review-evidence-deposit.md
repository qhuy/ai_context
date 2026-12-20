---
id: aic-shell-review-evidence-deposit
scope: core
title: Déposer la preuve de relecture, normalisée (capacité aic-shell)
status: active
type: contract
capabilities:
  - aic-shell/review-evidence-deposit
description: "Capacité shell qui dépose la preuve d'une relecture adverse à côté de sa fiche, crée son dossier review/ à l'endroit canonique seulement, rend relatifs les chemins de la copie de travail et retire les blancs refusés par git diff --check, sans toucher au verdict ni à l'en-tête."
depends_on: []
touches:
  - .ai/scripts/adverse-review.sh
touches_shared:
  - template/.ai/scripts/adverse-review.sh.jinja
  - tests/unit/test-adverse-review.sh
product: {}
keywords:
  - dossier review absent preuve perdue
  - chemin absolu dans la preuve de relecture
  - espaces en fin de ligne dans la preuve
  - normaliser le texte du relecteur
  - créer le dossier review d'une fiche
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
  step: "deux fonctions et la garde du dossier review/ livrées dans adverse-review.sh, en attente de relecture et de livraison"
  blockers: []
  resume_hint: "troisième relecture croisée du lot core/aic-review-adverse-ai sur la base donnée par le pilote"
  updated: 2026-12-20
---

# Déposer la preuve de relecture, normalisée (capacité aic-shell)

## Résumé

Dans `.ai/scripts/adverse-review.sh`, l'étape `--out` écrit la preuve d'une relecture : en-tête machine, puis texte du
relecteur passé par `deposit_review_text`, qui s'appuie sur `review_roots`. Une garde crée le dossier `review/` de la
première preuve d'une fiche, et seulement là.

## Objectif

Qu'une preuve déposée passe les contrôles du dépôt (`check-text-hygiene.sh`, `git diff --cached --check`) sans retouche
à la main, et qu'elle ne soit jamais perdue après une relecture de 25 à 45 minutes.

## Périmètre

### Inclus

- `review_roots` : racines de la copie de travail à rendre relatives.
- `deposit_review_text <fichier>` : texte du relecteur tel que déposé, sur la sortie standard.
- La garde qui crée `<racine des fiches>/<scope>/<id>/review/`, et le message qui nomme la preuve complète si
  l'écriture échoue.

### Hors périmètre

- Choisir et lancer le relecteur, lire son verdict, écrire l'en-tête : `core/aic-review-adverse-ai`.
- Vérifier une preuve déposée : `quality/review-evidence-gate` (`check-review-evidence.sh`).
- Sceller ou signer le texte d'une preuve.

## Invariants

- Le verdict est lu sur la sortie brute du relecteur, avant toute retouche ; l'en-tête ne passe pas par ces fonctions.
- Aucun chemin n'est inventé : seul un chemin qui commence par la racine de la copie de travail est réécrit.
- Aucune destination n'est créée hors de l'endroit canonique.
- Dépendances autorisées : `awk`, `dirname`, `basename`, `mkdir`, `git rev-parse`, et `vcs_root` de `_vcs.sh`.

## Comportement attendu

- Transformé : `<racine>/chemin` devient `chemin` ; la racine seule, suivie d'une ponctuation ou de la fin de ligne,
  devient `.` ; les blancs en fin de ligne, les espaces placés avant une tabulation d'indentation et les lignes vides
  finales sont retirés ; un retour à la ligne final est ajouté s'il manque. Un saut de ligne Markdown (deux espaces)
  devient une fin de ligne simple.
- Non transformé : une racine collée derrière un nom ou une URL (`https://exemple.invalid<racine>/f`) ; un dossier
  voisin (`<racine>-b`, `<racine>.suffixe`) ; un chemin absolu d'ailleurs, laissé tel quel avec un avertissement, car
  `check-text-hygiene.sh` le refusera ; tout le reste du texte.
- Le dossier `review/` est créé seulement si la preuve vise `<racine des fiches>/<scope>/<id>/review/<nom>.md`, à côté
  d'une fiche `<id>.md` existante qui n'est pas un lien, chemin réel vérifié : ni remontée `..`, ni lien qui sort de
  la racine des fiches (`AI_CONTEXT_FEATURES_DIR` sous `vcs_root`).

## Contrats

- Point d'entrée : `bash .ai/scripts/adverse-review.sh … --out=<fichier>` ; les deux fonctions sont locales à cette
  étape et n'ont pas d'autre appelant.
- Exemple : `--out=.docs/features/core/x/review/2026-12-20-1234abcd.md`, à côté de `.docs/features/core/x.md`, crée
  `x/review/` puis dépose la preuve ; un lien `[f](<racine>/a.sh:3)` y devient `[f](a.sh:3)`.
- Erreurs : destination impossible à écrire, ou absente hors de l'endroit canonique : code 2, rien n'est créé, et le
  message nomme la preuve complète, en-tête compris, gardée dans le répertoire temporaire.
- Fournisseur unique de `aic-shell/review-evidence-deposit` ; racine `aic-shell` = `.ai/scripts`.
- Consommateur relié par `depends_on` : `core/aic-review-adverse-ai`.

## Décisions

- 2026-12-20 — **créer plutôt que réutiliser** (trace `.ai/rules/utility-reuse.md`) : requêtes et candidats consignés
  dans `core/aic-review-adverse-ai`, section Décisions. `_vcs_relativize_path` rend relatif un argument qui est tout
  entier un chemin, pas un chemin au milieu d'un texte.
- Une capacité et non deux : les fonctions et la garde servent un seul dépôt et n'ont pas de sens séparément.
- Fiche demandée par la relecture croisée (`aic-review-adverse-ai/review/2026-12-20-335f538f.md`, constat N1) et
  accordée par le mainteneur le 2026-12-20.

## Validation

- `tests/unit/test-adverse-review.sh`, section « Dépôt de la preuve » et fin de la section « Contre-avis » : dossier
  absent, trois refus hors de l'endroit canonique, chemins et frontières, blancs, contre-avis.
- `bash .ai/scripts/check-features.sh --no-write` (racine, unicité et type de la capacité).

## Risques

- Une racine écrite autrement que par le système (casse différente, chemin Windows) n'est pas reconnue : elle reste
  absolue et le contrôle d'hygiène peut la refuser.
- Retirer les blancs change le rendu d'un saut de ligne Markdown ; le sens du texte reste le même.

## Cross-refs

`core/aic-review-adverse-ai` (producteur de la relecture), `quality/review-evidence-gate` (lecteur de la preuve),
`core/aic-shell-decision-counter-opinion` (autre capacité du même script, pour le contre-avis).

## Historique / décisions

- 2026-12-20 : création, exigée par la relecture croisée du lot « dépôt de la preuve » et accordée par le mainteneur.
