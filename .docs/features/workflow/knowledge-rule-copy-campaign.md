---
id: knowledge-rule-copy-campaign
scope: workflow
title: Campagne de reprise des règles métier recopiées dans les fiches
keywords:
  - reprendre les règles recopiées dans les fiches
  - inventaire des copies d'une règle métier
  - fiche qui recopie une règle sans lien
  - migrer les fiches vers les liens de règles
  - campagne de reprise par famille de règles
status: draft
type: feature
description: "Inventorie les copies d'une règle métier par des signatures déclarées sur sa référence, reprend seules les copies fidèles (renvoi et lien), remonte les divergences en questions métier groupées et signale les copies restantes sans lien."
depends_on:
  - workflow/knowledge-business-rule-links
  - workflow/knowledge-publish-search-link
  - core/knowledge-source-contract
touches:
  - .docs/features/workflow/knowledge-rule-copy-campaign.md
  - .docs/features/workflow/knowledge-rule-copy-campaign.worklog.md
  - tests/unit/test-knowledge-rule-copies.sh
  - tests/fixtures/knowledge-copies-corpus.sh
touches_shared:
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - .ai/schema/knowledge.schema.json
  - template/.ai/schema/knowledge.schema.json
  - .docs/pilots/0000-template-reprise.md
  - tests/fixtures/business-knowledge-corpus.sh
product:
  initiative: product/knowledge-federation
  contribution: "Rend la reprise des règles recopiées praticable sur tout un projet, au lieu d'attendre qu'un agent repasse sur chaque fiche."
  evidence: "Lot 1 mesuré le 2026-11-27 : corpus fictif conforme aux réponses figées ; famille « bénéficiaire » de bobv2 en lecture seule, les deux fiches qui portaient la règle retrouvées, 4 faux positifs expliqués, 3 s pour 437 fiches (worklog)."
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: implement
  step: "lot 1 (inventaire) implémenté et vérifié hors commit : signatures copy_terms/copy_values, knowledge copies, corpus et mesure bobv2"
  blockers: []
  resume_hint: "Lot 2 (campagne) : section du guide, contrôle mécanique de fidélité passage par passage, gabarit de pilotage enrichi ; tenir compte des enseignements de la mesure bobv2 (worklog)."
  updated: "2026-11-27"
---

# Campagne de reprise des règles métier recopiées dans les fiches

## Résumé

La v1.21.0 apprend aux agents à citer une règle métier au lieu de la
recopier, mais ne reprend une fiche existante que lorsqu'un agent repasse
dessus. Cette feature rend la reprise praticable sur tout un projet : on
retrouve les copies d'une règle, les copies fidèles deviennent un renvoi et
un lien sans intervention humaine fiche par fiche, les copies divergentes
deviennent des questions métier groupées, et une copie restante reste
visible tant qu'elle n'est pas traitée.

## Objectif

Une copie sans lien est invisible pour les contrôles actuels, qui ne voient
que les liens déclarés (`.ai/workflows/quality-gate.md:38`). Mesure bobv2 du
2026-11-26 : 4 copies de la règle « bénéficiaire », dont 3 divergentes,
trouvées à la main. Objectif : les trouver, les reprendre ou les remonter de
façon outillée, tracée et bornée.

## Périmètre

### Inclus

- Signatures déclarées sur une référence (fiche `reference`/`contract` ou
  règle du hub) : termes et valeurs qui trahissent une copie.
- Inventaire en lecture seule des copies probables d'une référence, y compris
  d'un dépôt voisin dont le poste indique le chemin (`.ai/neighbors.local`).
- Campagne par famille conduite par un agent : copie fidèle reprise (renvoi +
  `knowledge_applies`), divergence remontée, faux positif noté ; trace avant
  et après au fichier de pilotage.
- Contrôle des copies restantes dans la gate (informatif) et exception
  explicite « pas une copie ».
- MIGRATION : brancher une routine existante sur la campagne.

### Hors périmètre

- Trancher une divergence : toujours une décision métier.
- Lancer une campagne depuis `copier update`.
- Écrire dans un dépôt voisin.
- Similarité sémantique ou textuelle automatique.
- Adapter les prompts des routines des projets consommateurs.

### Granularité / nommage

L'id nomme le livrable : la campagne de reprise des copies. Les liens eux-mêmes
restent dans `workflow/knowledge-business-rule-links`.

## Invariants

- Une copie dont un seuil, une durée, une date ou une signature diffère de la
  référence n'est jamais reprise automatiquement.
- Aucune écriture hors du dépôt courant.
- Sans signature déclarée, les sorties v1.21 sont identiques.
- Toute reprise automatique laisse au fichier de pilotage la fiche, le texte
  avant, le renvoi après et la référence.

## Décisions

- Détection par signatures déclarées sur la référence, pas par ressemblance
  libre : précise, explicable, maîtrisée par le propriétaire de la règle.
  Écarté : similarité textuelle (bruit, non explicable, coûteuse).
- Jugement « fidèle » à double barrière : jugement de l'agent et contrôle
  mécanique des éléments déclarés ; au moindre écart, la copie est divergente.
- Inventaire sans `docs-search.sh`, constat du lot 1 : il est borné par
  conception (état `partial` au-delà de 10 documents ou 20 extraits) alors
  qu'un inventaire doit être exhaustif. Réutilisés : index des fiches, lecture
  des liens et des dépôts voisins de `knowledge.sh`.
- Signatures en deux listes plates (décision utilisateur du 2026-11-27).
  Écartés : liste unique (copies fidèles partielles classées divergentes),
  objet imbriqué (extension du lecteur YAML écrit à la main).
- Procédure dans le guide `.ai/workflows/business-knowledge.md` (source
  unique), pas dans une nouvelle procédure.
- Contrôle des copies restantes informatif, jamais bloquant par défaut.

## Comportement attendu

1. Le propriétaire d'une règle déclare ses signatures sur la référence.
2. `aic.sh knowledge copies <référence>` liste les fiches candidates (hors
   fiches liées, closes et la référence), avec passage, signatures trouvées et
   manquantes.
3. Un agent conduit la campagne d'une famille : chaque candidat est classé
   fidèle, divergent ou faux positif ; seules les copies fidèles sont écrites.
4. La gate signale les fiches qui portent une signature sans lien vers la
   référence ; une fiche peut déclarer qu'elle n'est pas une copie.

## Contrats

- Signatures sur une référence (schémas feature et knowledge) : deux listes
  de premier niveau, `copy_terms` (repérage) et `copy_values` (fidélité), une
  valeur par ligne `  - texte`, liste blanche de caractères (lettres sans
  accent, lettres latines accentuées U+00C0 à U+00FF hors `×` et `÷`, `Œ`,
  `œ`, `Ÿ`, chiffres, espace et `' . , % / ( ) + _ -` ; même liste dans le
  lecteur et les deux schémas), 3 à 80 caractères ; forme en ligne, clé en
  double et liste vide refusées. Lues par un lecteur dédié, jamais par
  l'index des fiches ni par le lecteur du hub.
- Exception « pas une copie » sur une fiche ; forme exacte au lot 3.
- Commande `knowledge copies <référence> [--json]` : lecture seule ; code 1 si
  la référence est inconnue, n'est pas une `reference`/`contract` (fiche) ou
  une `business_rule` (hub), est une copie locale du hub (`canonical_ref` :
  la commande se lance sur la source), est retirée, ne déclare aucun terme ou
  des signatures refusées, si son dépôt voisin n'est pas indiqué ou illisible,
  ou si l'index est indisponible. Recherche dans le corps seul, passage par
  passage (lignes consécutives non vides ; une ligne de tableau, d'élément de
  liste ou de titre ouvre un passage ; blancs normalisés), chaque passage
  rendu avec `line` et `end_line` ; exclusions listées à part avec leur motif
  (`reference`, `linked`, `closed` = `deprecated`/`archived`, jamais `done`).
- Option de contrôle des copies de `check-links` ; jamais bloquante sans
  réglage explicite.

## Validation

- Réponses attendues figées avant chaque essai.
- Corpus fictif : 100 % des copies connues trouvées ; aucune fiche liée ni
  close proposée ; chaque faux positif explicable par une signature.
- Une copie à seuil différent n'est jamais reprise.
- Après campagne, le contrôle ne signale plus que les divergences en attente
  et les faux positifs non déclarés.
- Non-régression : sorties v1.21 identiques sans signature.
- Mesure en lecture seule sur la famille « bénéficiaire » de bobv2.

## Risques

- Risques connus : jugement « fidèle » d'un agent trop permissif (atténué par
  la double barrière et la relecture humaine du delta de campagne) ; rappel
  insuffisant des signatures (mesuré sur bobv2).
- Décisions ouvertes : forme exacte de l'exception « pas une copie » (lot 3).
- Rappel bobv2 porté par un seul terme technique et précision de 2 fiches sur
  6 : le choix des signatures décide de la qualité de l'inventaire.
- Points à revalider : coût de l'inventaire sur un projet de plusieurs
  centaines de fiches.

## Cross-refs

- `workflow/knowledge-business-rule-links` : liens, guide, `check-links`,
  fichier de pilotage ; la campagne les utilise sans les changer.
- `workflow/knowledge-publish-search-link` : commandes du hub (`knowledge`).
- `core/knowledge-source-contract` : contrat des règles du hub (signatures).

## Historique / décisions

- 2026-11-27 : créée après cadrage (`.docs/frames/2026-11-27-campagne-reprise-regles.md`), cible v1.22, trois lots : inventaire, campagne, contrôle des copies restantes.
- 2026-11-27 : lot 1 (inventaire) implémenté hors commit : signatures `copy_terms`/`copy_values` (schémas feature et knowledge), commande `knowledge copies`, corpus figé (`tests/fixtures/knowledge-copies-corpus.sh`), mesure bobv2 en lecture seule conforme aux six réponses figées (worklog).
- 2026-11-27 : corrections après le passage 1 de relecture adverse (bloquant) : référence du hub limitée aux `business_rule` qui ne sont pas des copies locales, liste blanche explicite des lettres accentuées (lecteur et schémas), aide `--json`, recherche par passage, manifeste de surface à 8 motifs (ajout MINOR).
