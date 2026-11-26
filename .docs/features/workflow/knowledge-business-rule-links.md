---
id: knowledge-business-rule-links
scope: workflow
title: Relier une fiche feature aux règles métier qu'elle applique ou propose de changer
status: active
type: feature
description: "Distingue la règle métier (hub de connaissances) de l'intention livrable (fiche feature) par des liens additifs « applique » et « propose de changer », une recherche qui signale l'autorité et une recherche inverse des livrables impactés."
depends_on:
  - workflow/knowledge-publish-search-link
  - core/knowledge-source-contract
  - core/okf-strict-profile
touches:
  - .docs/features/workflow/knowledge-business-rule-links.md
  - .docs/features/workflow/knowledge-business-rule-links.worklog.md
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - tests/unit/test-knowledge-business-links.sh
  - tests/unit/test-business-knowledge-pointers.sh
  - tests/fixtures/business-knowledge-corpus.sh
touches_shared:
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
product:
  initiative: product/knowledge-federation
  contribution: "Rend le hub utilisable comme référence métier vérifiée pour les fiches feature, sans second registre."
  evidence: "test-knowledge-business-links PASS ; évaluation comparative sur corpus fictif (voir ## Validation)."
keywords:
  - quelle règle métier s'applique
  - fiche métier ou fiche feature
  - feature applique une règle
  - feature propose de changer une règle
  - livrables impactés si une règle change
  - copie locale contradictoire d'une règle
  - règle vérifiée avec preuve
  - brouillon ou règle retirée non applicable
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: true
    ux: true
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: review
  step: "Chantier liens v1.21 : lot 1 (guide, renvois, revue, gate) implémenté et vérifié."
  blockers: []
  resume_hint: "Lots 2 (dépôts voisins, rappel par chemin, schéma, mode strict) et 3 (renvois P2/P3, recherche, glossaire) puis release v1.21.0 ; cadrage .docs/frames/2026-11-27-liens-regles-metier-v1-21.md."
  updated: 2026-11-27
---

# Relier une fiche feature aux règles métier qu'elle applique ou propose de changer

## Résumé

Une fiche feature (profil OKF) décrit une intention livrable : ce qu'on livre,
ce que ça change et comment on sait que ça marche. Elle peut toucher plusieurs
métiers et n'est jamais découpée par domaine. Une règle métier répond à une
autre question : quelle règle s'applique, dans quel périmètre, avec quelles
exceptions. Quand une règle est partagée, elle vit dans le hub de connaissances
existant (`knowledge/<projet>/<id>.md`, contrat `core/knowledge-source-contract`)
avec `type: business_rule`, et les fiches feature la citent par deux liens
additifs et optionnels :

- `external_refs.knowledge_applies` : la feature applique la règle en vigueur ;
- `external_refs.knowledge_proposes` : la feature propose de changer la règle.
  Une proposition ne remplace jamais la règle en vigueur.

Quand la référence existe déjà comme fiche feature de type `reference` ou
`contract`, les mêmes liens la visent par `feature://<scope>/<id>` (ou
`feature://<dépôt>/<scope>/<id>` pour un autre dépôt) : la règle n'est pas
recopiée dans le hub. Aucun nouveau type de fiche, aucun second registre,
aucun champ obligatoire.

## Objectif

Permettre de répondre à trois questions sans dupliquer la règle :
« quelle règle s'applique ? » (recherche dans le hub, avec l'autorité affichée),
« que livre cette évolution ? » (recherche des fiches feature, inchangée) et
« quels livrables sont impactés si cette règle change ? » (recherche inverse
calculée depuis les liens, jamais maintenue à la main).

## Périmètre

### Inclus

- Convention de liens `knowledge_applies` / `knowledge_proposes` sous
  `external_refs` (objet libre du schéma feature : aucun changement de schéma).
- `knowledge link --relation applies|proposes` produit le bon extrait (hub
  seulement ; un lien `feature://` s'écrit à la main).
- `knowledge search` : tous les termes doivent figurer (au lieu de la phrase
  exacte, ce qui garde tous les anciens résultats), statut d'applicabilité et
  d'autorité par résultat, résultats applicables en tête, propositions de
  changement en cours signalées.
- `knowledge impacts <règle>` : livrables qui appliquent ou proposent de
  changer une règle, calculés depuis l'index des fiches.
- Cible `feature://` dans les mêmes liens : `impacts` la résout dans l'index
  des fiches (type, statut) ; `check-links` contrôle existence, statut et type.
- `knowledge check-links [--strict]` : liens inconnus, retirés, brouillons
  appliqués, copies locales citées à la place de la source, fiches citées
  inconnues, retirées, en brouillon ou qui ne sont pas de type
  `reference`/`contract`.
- `knowledge publish --type business_rule` : non vérifiée par défaut ;
  `verified` exige `--evidence`.
- Copie locale : `canonical_ref: knowledge://<projet>/<id>` ; la recherche
  renvoie à la source applicable et signale l'écart de résumé.
- Guide de rédaction `.ai/workflows/business-knowledge.md` (quand créer une
  fiche métier, quand s'en abstenir, deux exemples complets).
- Consigne des agents et routines automatiques (chercher la référence avant
  d'écrire une condition, un seuil ou un délai ; renvoi et lien, jamais un
  résumé ; priorité sur une consigne locale contraire), reprise opportuniste
  des fiches existantes avec fichier de pilotage des divergences, définition
  d'une référence vérifiée, cycle `proposes` → `applies`, cas multi-dépôts :
  dans le guide seul.
- Renvois d'une ligne vers le guide, au moment de l'action : procédures
  `document-feature`, `feature-new`, `feature-update`, `feature-done`,
  `feature-audit`, skills `aic-document-feature` et `aic-frame`, gabarit de
  fiche, modules de revue `business` et `documentation`, gates
  (`check-links` informatif en Phase 1).

### Hors périmètre

- Réécriture en masse des fiches existantes, nouveau type OKF : la reprise
  est opportuniste, et une divergence n'est jamais tranchée par un agent.
- Porter `freshness.evidence` et `canonical_ref` dans `index.json` et dans
  `knowledge.schema.json` (scope core) : HANDOFF traité le 2026-11-26 dans
  `core/knowledge-source-contract`. Depuis, `knowledge.sh` lit ces deux champs
  dans l'index du hub ; il ne les lit plus dans le Markdown.
- Copie locale et source dans deux hubs différents.
- Résolution d'une fiche d'un autre dépôt (`feature://<dépôt>/...`) : signalée `external`, jamais vérifiée ici.
- MCP et index des projets consommateurs : non modifiés, non validés.
- Détection sémantique d'une contradiction : seul l'écart de texte du résumé
  est détecté.

### Granularité / nommage

Une fiche, scope `workflow`, au-dessus de `workflow/knowledge-publish-search-link`
dont elle étend `knowledge.sh` (déclaré en `touches_shared`).

## Invariants

- Une fiche feature par intention livrable ; les liens métier sont optionnels.
- Une fiche sans lien métier reste valide et ressort de `features-search`
  exactement comme avant (aucun changement de `features-search.sh`, ni du
  schéma feature ; l'index des fiches ne change que sans yq, où il lit depuis
  le 2026-11-26 les listes sous `external_refs` comme yq).
- Une valeur qui porte déjà un schéma `xxx://` n'est jamais préfixée par
  `knowledge://` ; `knowledge://p/id` et `p/id` gardent leur sens.
- Le lien historique `external_refs.knowledge` reste lu, comme relation non
  qualifiée (`references`).
- Une règle n'est « applicable » que si elle est `published` et n'est pas une
  copie locale. Un brouillon, une règle obsolète ou retirée ne l'est jamais.
- Une règle n'est « vérifiée » que si `freshness.status: verified` et
  `freshness.evidence` non vide. La date d'import n'est jamais une preuve.
- Les liens inverses ne sont jamais écrits : `impacts` les calcule.
- Le guide est la source unique de la logique des liens ; ailleurs, un renvoi
  d'une ligne : le déclencheur et la section du guide, jamais la logique
  (`test-business-knowledge-pointers.sh` refuse toute suite de sept mots du
  guide dans une surface de renvoi).
- Une copie qui diverge de sa référence n'est jamais tranchée par un agent :
  elle va au fichier de pilotage, avec la question métier.

## Décisions

- Option retenue : réutiliser le hub de connaissances avec des liens explicites,
  plutôt qu'une convention de rédaction seule (aucune autorité, aucune
  recherche inverse) ou un nouveau type de fiche (second registre, migration).
- Clés plates `knowledge_applies` / `knowledge_proposes` plutôt qu'un objet sous
  `knowledge` : la forme liste de `external_refs.knowledge` produite par
  `knowledge link` reste inchangée pour ses lecteurs actuels.
- Recherche du hub : passage de « la phrase entière doit figurer » à « tous les
  termes doivent figurer ». Toute entrée trouvée avant l'est encore.

- Liens vers une fiche (`feature://`) : la référence d'une règle partagée
  existe souvent déjà comme fiche `reference` ou `contract`, parfois dans un
  autre dépôt (constat sur un projet consommateur réel). Obliger à la recopier
  dans le hub créerait une seconde source de vérité ; les mêmes liens peuvent
  donc viser la fiche existante. Le hub reste pour les règles sans fiche ou
  partagées entre projets qui ne partagent pas de dépôt.

## Comportement attendu

Voir `.ai/workflows/business-knowledge.md` pour la procédure et les exemples.

## Contrats

Liens dans une fiche feature (forme liste en bloc ou en ligne) :

```yaml
external_refs:
  knowledge_applies:
    - knowledge://crm/relance-eligibilite-produits
  knowledge_proposes: [knowledge://crm/remise-fidelite]
```

Champs optionnels d'une entrée du hub (au-delà du contrat core) :

```yaml
freshness:
  checked_at: 2026-11-20
  status: verified
  evidence: "Revue CRM du 2026-11-20, ticket CRM-412"
canonical_ref: knowledge://crm/relance-eligibilite-produits   # copie locale seulement
```

Champs ajoutés aux résultats `knowledge search --json` (additifs) :
`applicable` (booléen), `authority` (`reference`, `local_copy`, `draft`,
`deprecated`), `verification` (`verified`, `claimed_without_evidence`,
`unverified`, `stale`), `canonical_ref`, `divergence`, `pending_proposals`.

`knowledge impacts --json <règle>` : `{uri, known, status, impacts: [{feature,
status, relation, path}]}`.

Cible de lien vers une fiche, admise dans `knowledge_applies`,
`knowledge_proposes` et `knowledge` :

- `feature://<scope>/<id>` : fiche du dépôt courant ;
- `feature://<dépôt>/<scope>/<id>` : fiche d'un autre dépôt, non résolvable
  localement.

`knowledge impacts --json feature://...` : `{uri, known, status, type,
target_kind: "feature"|"external_feature", impacts: [...]}` (`known: null` pour
un autre dépôt). Problèmes de `check-links` pour une fiche locale : `unknown`,
`retired` (`deprecated` ou `archived`), `applies_draft`, `not_reference` (type
ni `reference` ni `contract`) ; pour un autre dépôt : `external`, qui ne fait
pas échouer `--strict`.

Règle unique des URI `feature://` (`check-links` et `impacts`) : 2 segments
(local) ou 3 (autre dépôt), chacun non vide et conforme à
`^[a-z0-9][a-z0-9._-]*$`. Sinon : problème `invalid` (« lien feature mal
formé »), bloquant en `--strict`, et `impacts` refuse la référence.

Si l'index des fiches est indisponible (constructeur en échec), `impacts` et
`check-links` s'arrêtent en code non nul avec « index des fiches indisponible ».
`search` continue avec un avertissement sur stderr et sans propositions en cours.

## Validation

- `tests/unit/test-knowledge-business-links.sh` : compatibilité (ancienne fiche,
  lien historique, recherche du hub par phrase), autorité, impacts, liens
  cassés, publication sans preuve.
- `tests/unit/test-business-knowledge-pointers.sh` : sections du guide citées
  présentes (runtime et miroir), renvoi vers le guide dans chaque procédure,
  skill, module de revue et gate concernés (et leurs miroirs), aucune recopie
  du guide, `check-links` cité par la gate.
- `tests/unit/test-knowledge-workflow.sh` et
  `tests/unit/test-knowledge-source-contract.sh` : non-régression du hub.
- Évaluation comparative existant / classement seul / séparation sur corpus
  fictif (`tests/fixtures/business-knowledge-corpus.sh`) : voir le worklog.
  Résultat : le classement seul laisse la copie contradictoire en tête et
  présente une règle retirée comme source ; la séparation corrige les deux.
- Non validé : MCP et index des projets consommateurs, corpus réel.

## Droits / accès

Aucun changement : `sensitivity` et `usable_by` restent ceux du contrat core.

## Données

Aucune donnée migrée. Les nouveaux champs sont optionnels ; `freshness.evidence`
et `canonical_ref` sont lus dans l'index du hub (contrat
`core/knowledge-source-contract`). L'index des fiches feature est lu en
mémoire, jamais réécrit.

## UX

La sortie texte de `knowledge search` ajoute une étiquette par résultat
(« règle applicable », « brouillon — non applicable », « copie locale —
source applicable : … », « vérification non prouvée ») et liste les
propositions de changement en cours.

## Déploiement / rollback

Runtime et miroir template dans le même changement. Rollback : retirer les
nouvelles sous-commandes ; les fiches qui portent des liens restent valides car
`external_refs` est un objet libre.

## Risques

- Coût : l'index du hub est reconstruit et revalidé à chaque recherche ; depuis
  le 2026-11-26 il est lu en une passe (core) : 2,4 s sur 1 000 règles, contre
  94,2 s avant sur la même machine.
- Sans `yq`, l'index des fiches lit lui-même les listes en bloc et en ligne
  sous `external_refs` (core, 2026-11-26) ; la lecture dédiée de `knowledge.sh`
  est retirée.

## Cross-refs

- HANDOFF workflow → core (`core/knowledge-source-contract`) : porter
  `freshness.evidence` et `canonical_ref` dans `knowledge.schema.json` et
  `index.json`, puis simplifier la lecture faite ici. Traité le 2026-11-26,
  avec l'accélération de la recherche du hub et, dans
  `core/feature-index-cache`, la lecture sans yq des listes sous
  `external_refs`.
- HANDOFF workflow → core (`core/aic-surface-canonical`) : pointer le guide
  depuis `README_AI_CONTEXT.md` et `.ai/index.md`. Traité dans la préparation
  de la v1.21.0 (commit b533859c).

## Historique / décisions

- 2026-11-26 : correction après relecture : échec explicite si l'index des
  fiches est indisponible, règle unique des URI `feature://` (`invalid`),
  lecture dédiée des listes en bloc sans `yq`.
- 2026-11-26 : liens `feature://` vers une fiche de référence existante
  (`impacts`, `check-links`, guide, tests).
- 2026-11-26 : création et V1 (liens, autorité, impacts, contrôle des liens,
  publication sans preuve non vérifiée, guide). Non commitée.
- 2026-11-27 : chantier liens v1.21, lot 1 : sections « Agents et routines
  automatiques », « Référence vérifiée », « Cycle d'une proposition »,
  « Plusieurs dépôts » et « Reprise des fiches existantes » dans le guide ;
  renvois d'une ligne dans les procédures, skills, revue et gates (traces
  dans `workflow/intentional-skills`, `workflow/feature-id-naming-guard`,
  `quality/gate-strict-perimeter`, `core/aic-review-application-skill`,
  `workflow/feature-audit`) ; test des renvois.
- 2026-11-26 : HANDOFF core traité (fiches `core/knowledge-source-contract` et `core/feature-index-cache`) : `knowledge.sh` lit `freshness.evidence` et `canonical_ref` dans l'index du hub et ne relit plus lui-même les listes de liens sans yq ; recherche du hub 94,2 s → 2,4 s sur 1 000 règles. Comportement des tests inchangé.
