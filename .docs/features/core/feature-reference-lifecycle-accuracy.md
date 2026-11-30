---
id: feature-reference-lifecycle-accuracy
scope: core
title: Cycle de vie et exactitude d'une référence de règle métier dans le schéma des fiches
keywords:
  - règle validée à implémenter
  - règle prévue pas encore codée
  - statut planned
  - exactitude d'une règle métier
  - règle en conflit
  - règle à valider par le métier
  - règle à répercuter sur les livrables
  - règle alignée
status: draft
type: feature
description: "Ajoute au schéma des fiches le statut planned (règle décidée, pas encore codée) et le champ accuracy (conflict, to_validate, to_propagate, aligned) pour les références de règles métier, avec leur contrôle, leur affichage et une migration des références existantes."
depends_on:
  - core/okf-strict-profile
  - core/feature-mesh
  - core/aic-shell-knowledge-reference-review
touches:
  - .docs/features/core/feature-reference-lifecycle-accuracy.md
  - .docs/features/core/feature-reference-lifecycle-accuracy.worklog.md
  - .docs/features/core/feature-reference-lifecycle-accuracy/**
  - .ai/scripts/migrate-reference-accuracy.sh
  - template/.ai/scripts/migrate-reference-accuracy.sh.jinja
  - tests/unit/test-reference-lifecycle-accuracy.sh
  - tests/unit/test-reference-accuracy-migration.sh
  - tests/unit/test-reference-validation-trace.sh
touches_shared:
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - .ai/scripts/check-features.sh
  - template/.ai/scripts/check-features.sh.jinja
  - .ai/scripts/_knowledge-review.sh
  - template/.ai/scripts/_knowledge-review.sh.jinja
  - .ai/scripts/features-search.sh
  - template/.ai/scripts/features-search.sh.jinja
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja
  - .ai/scripts/migrate-all.sh
  - template/.ai/scripts/migrate-all.sh.jinja
  - tests/unit/test-build-feature-index-contract.sh
  - tests/unit/test-migration-orchestrator.sh
  - tests/unit/test-surface-manifest.sh
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
product: {}
external_refs: {}
doc:
  level: full
  requires:
    auth: false
    data: true
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: review
  step: ""
  blockers: []
  resume_hint: "Lot 1 livré par aic-dev, PR à relire puis fusionner ; ensuite HANDOFF vers workflow/knowledge-rule-planned-then-verified (lot 2), bloqué jusqu'à la fusion."
  updated: 2026-11-30
---

# Cycle de vie et exactitude d'une référence de règle métier dans le schéma des fiches

## Résumé

Une référence de règle métier porte deux états. Son **cycle de vie**, dans
`status`, gagne une valeur `planned` : la règle est décidée par son
propriétaire mais pas encore codée. Son **exactitude**, dans un nouveau
champ `accuracy`, dit si l'on peut s'y fier et si les livrables la suivent.
Cette fiche ajoute les deux au schéma, les fait contrôler et afficher, lit
la trace de validation, et pose `accuracy` sur les références existantes.
Cadrage : `.docs/frames/2026-11-29-regle-validee-a-implementer.md`.

## Objectif

Décision utilisateur du 2026-11-29 : toute règle métier a sa référence,
même sans code ; une règle nouvelle est validée avant tout développement et
vérifiée contre le code à la clôture. Aucun statut actuel ne le permet :
`draft` interdit `knowledge_applies` (`.ai/scripts/knowledge.sh:925`),
`active` exige une relecture croisée et le bandeau « non relue »
(`knowledge.sh:841-843`). L'utilisateur a aussi décidé de séparer le cycle
de vie de l'exactitude et d'écrire les deux dans la fiche, pour qu'ils
soient lisibles sans outil.

## Périmètre

### Inclus

- Schéma : `planned` dans l'énumération de `status` ; champ `accuracy`
  (`conflict`, `to_validate`, `to_propagate`, `aligned`) ; les deux
  réservés à `type: reference` et `type: contract`.
- `check-features.sh` : énumérations, restriction de type, combinaisons
  refusées, absence d'`accuracy` signalée sans bloquer pendant la fenêtre de
  migration.
- `_knowledge-review.sh` : lecture de la trace de validation (fichier dans
  `<id>/review/`, en-tête, empreinte, validateur qui n'est pas un modèle).
- `features-search.sh` et `aic.sh` (reprise, inventaire) : `planned`
  traité comme ouvert ; statut et exactitude affichés en mots.
- `build-feature-index.sh` : champ `accuracy` additif dans l'index.
- Migration `aic migrate reference-accuracy` (script dédié, enregistré dans
  `migrate-all.sh`) qui pose `accuracy` d'après l'état lisible.
- Gabarit `.docs/FEATURE_TEMPLATE.md` : nouvelles valeurs documentées.

### Hors périmètre

- Contrôle des liens, blocage à la clôture, option `--changed`, worklog et
  progression, procédure métier : `workflow/knowledge-rule-planned-then-verified`.
- Règles du hub de connaissances : contrat inchangé.
- Serveur de consultation : hors dépôt, HANDOFF après le lot workflow.
- Péremption quand le code change : `workflow/knowledge-reference-staleness`.

### Granularité / nommage

L'id nomme ce que la fiche engage : les deux champs d'une référence dans le
schéma des fiches.

## Invariants

- Une fiche de livrable (`type: feature` ou `workflow`) ne porte jamais
  `planned` ni `accuracy`.
- Le statut `planned` ne vaut que si une trace de validation valide existe ;
  le lecteur ne déduit jamais une validation du statut seul.
- La migration ne pose jamais `aligned`.
- Les fiches existantes sans `accuracy` restent valides pendant la fenêtre
  de migration.

## Décisions

- 2026-11-29, utilisateur : nouvelle valeur `planned` plutôt qu'un état
  calculé ; nom choisi pour réserver « validé » à l'exactitude.
- 2026-11-29, utilisateur : `accuracy` écrit dans la fiche, pas calculé :
  les outils ne voient pas l'alignement du code, un état calculé dirait
  « aligné » faute de constat.
- Ordre de gravité d'`accuracy` : `conflict`, `to_validate`,
  `to_propagate`, `aligned` ; une fiche porte la plus grave qui s'applique.
- Pas de champ `freshness` sur les fiches : la vérification contre le code
  reste la relecture qui cite un rapport (`.ai/workflows/business-knowledge.md`,
  « Référence vérifiée »).
- 2026-11-30, plan : la migration a son propre script
  (`migrate-reference-accuracy.sh`, sur le modèle de `migrate-okf-type.sh`),
  enregistré dans `migrate-all.sh` ; `migrate-features.sh` reste réservé aux
  migrations v1 du frontmatter et sort du périmètre.
- 2026-11-30, plan : fenêtre de migration ouverte sans date de fin dans ce
  lot ; l'absence d'`accuracy` reste un avertissement. Rendre le champ requis
  est une décision de version ultérieure, comme pour `type` (« Requis depuis
  v1.0 »).
- Réutilisation : la table des fournisseurs et l'empreinte existent dans
  `_knowledge-review.sh` ; les réutiliser, après lecture de
  `.ai/rules/utility-reuse.md`.

## Comportement attendu

- Une référence `status: planned` avec `accuracy: to_propagate` passe
  `check-features.sh`.
- `status: planned` sur une fiche `type: feature` est refusé.
- `features-search.sh` affiche « prévue, pas encore codée » et « à
  répercuter » sous la référence.
- La reprise (`aic.sh`) liste une référence `planned` comme ouverte.
- `aic migrate reference-accuracy` pose `conflict` si `## Incohérences
  ouvertes` porte une ligne, `to_validate` si le bandeau « non relue » est
  présent, `to_propagate` si une relecture signée valide existe ; une
  fiche sans état lisible, ou dont la valeur serait refusée pour son
  statut, est signalée « à décider » sans être modifiée.

## Contrats

- `status` : `draft | planned | active | done | deprecated | archived` ;
  `planned` seulement pour `reference` et `contract`.
- `accuracy` : `conflict | to_validate | to_propagate | aligned`, seulement
  pour `reference` et `contract`.
- Combinaisons refusées : `draft` avec `to_propagate` ou `aligned` ;
  `planned` avec `to_validate` ou `aligned`. `deprecated` et `archived`
  gardent leur dernière valeur, sans contrôle.
- Trace de validation : fichier `<id>/review/<date>-validation.md`, en-tête
  YAML `kind: validation`, `validator:`, `decision:`, `reference_sha256:` ;
  ligne visible de `## Historique / décisions` qui le cite. Format strict de
  `kind:`, `reference_sha256:`, `validator:` et `decision:` : une seule occurrence de la clé, une chaîne
  simple sans guillemets ou entre guillemets sans antislash ni guillemet
  doublé, commentaire final toléré, au moins une lettre ou un chiffre ASCII ;
  tout le reste (null, `~`, étiquette `!`, collection, bloc, alias, ancre,
  échappement, deux-points suivi d'une espace ou d'une tabulation dans une
  valeur nue, chaîne d'espaces) vaut `entete_incomplet`. L'en-tête est
  en liste blanche : fermé par `---`, chaque ligne non vide et hors
  commentaire s'écrit `clé: valeur` (clé en minuscules, chiffres ou `_`,
  sans guillemets ni espace avant les deux-points), sinon `entete_incomplet`. La valeur ainsi
  lue sert aussi à reconnaître un validateur modèle. Résultat du
  lecteur : présence, validité, motif (`absente`, `entete_incomplet`,
  `empreinte_differente`, `validateur_modele`).
- Index des fiches : champ `accuracy`, chaîne vide si absent.
- Index JSON de `features-search.sh` : champ `accuracy` (null si absent),
  posé sur les mêmes fiches que `review` ; JSON du lecteur de relecture :
  `validation_present`, `validated`, `validated_at`, `validated_by`,
  `validation_path`, `validation_problem`.
- Ligne de validation dans `## Historique / décisions` :
  `- AAAA-MM-JJ : règle validée, à implémenter, par <validateur> — <chemin>`,
  le chemin du fichier de validation étant écrit entre accents graves.

## Validation

- Tests unitaires de `check-features.sh` : valeurs, restriction de type,
  combinaisons refusées, absence d'`accuracy` informative.
- `tests/unit/test-reference-validation-trace.sh` : trace valide, absente,
  en-tête incomplet, valeurs hors format strict, clé dupliquée (`decision`,
  `kind`, `reference_sha256`) ou écrite
  autrement, en-tête non fermé, empreinte
  différente, validateur « claude » y compris entre guillemets suivis d'un
  commentaire.
- Test de migration : chaque cas, jamais `aligned`, relance sans effet.
- `check-dogfood-drift`, `check-feature-docs --strict`.

## Droits / accès

Sans objet : aucun acteur ni permission ; la validation métier est une
trace signée, contrôlée dans sa forme (voir Contrats).

## Données

- Modèle : deux champs de frontmatter, aucun stockage nouveau.
- Migration : `aic migrate`, sur le modèle de `okf-type`
  (`.ai/schema/feature.schema.json`, commentaire du champ `type`).
- Compatibilité : fenêtre de migration pendant laquelle l'absence
  d'`accuracy` est seulement signalée ; durée à fixer au plan.

## UX

Sans objet : affichage en ligne de commande, en mots (« prévue, pas encore
codée », « à répercuter »).

## Observabilité

Sans objet : les erreurs sont rendues par `check-features.sh` et la recherche.

## Déploiement / rollback

- Livré par une version mineure du template (nouvelle valeur et nouveau
  champ) ; les projets consommateurs reçoivent schéma, contrôles et lecteurs
  ensemble par `copier update`.
- Rollback : retirer les deux valeurs du schéma ; les fiches `planned`
  repassent `draft` à la main.

## Risques

- Seize scripts lisent `status` ; ceux qui listent `draft`/`active` en dur
  ignoreraient `planned`. Ceux du scope workflow sont traités par le lot 2.
- Un dépôt voisin non mis à jour lit `planned` comme ni brouillon ni close.

## Cross-refs

- `core/okf-strict-profile`, `core/feature-mesh` : propriétaires du schéma
  et de `check-features.sh`.
- `core/aic-shell-knowledge-reference-review` : propriétaire du lecteur de
  relecture, étendu à la trace de validation.
- `workflow/knowledge-rule-planned-then-verified` : consomme ce contrat
  (HANDOFF à la fin de ce lot).

## Historique / décisions

- 2026-11-29 : fiche créée depuis le cadrage
  `.docs/frames/2026-11-29-regle-validee-a-implementer.md`, sur confirmation
  de l'utilisateur.
- 2026-11-30 : lot 1 implémenté par `aic-dev` (schéma, contrôle, index,
  lecteur de la trace de validation, recherche, reprise, migration) ; en
  revue. Reliquat noté : `audit-features.sh` (propriétaire
  `core/dogfood-runtime-sync`) ne compte que `active` et `draft` dans son
  audit de couverture ; sans effet tant qu'aucune fiche `planned` n'existe.
- 2026-11-30 : reliquat `audit-features.sh` traité par
  `core/dogfood-runtime-sync` (PR 48, livré en v1.25.0) ; la couverture d'un
  scope compte désormais `planned` comme ouvert.
