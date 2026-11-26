# Règle métier ou fiche feature

> Contrat source : fiche ai_context `workflow/knowledge-business-rule-links`.
> Charger seulement quand une fiche feature cite, recopie ou veut changer une
> règle métier.

## Deux questions différentes

| Fiche | Question à laquelle elle répond | Où elle vit |
|---|---|---|
| Feature (OKF) | Qu'est-ce qu'on livre, qu'est-ce que ça change, comment sait-on que ça marche ? | `.docs/features/<scope>/<id>.md` |
| Règle métier | Quelle règle s'applique, dans quel périmètre, avec quelles exceptions ? | hub de connaissances, `knowledge/<projet>/<id>.md`, `type: business_rule` |

Une feature reste une seule fiche par intention livrable, même si elle touche
plusieurs métiers. Ne jamais la découper par domaine.

## Quand créer une fiche métier

Créer une règle dans le hub seulement si au moins une condition est vraie :

1. la règle est réutilisée par plusieurs features ou plusieurs projets ;
2. elle évolue indépendamment du livrable (autre propriétaire, autre rythme) ;
3. elle existe déjà en plusieurs versions contradictoires qu'il faut arbitrer.

Sinon, la règle reste dans la fiche feature. Si une référence fiable existe
déjà, la citer : ne jamais créer une deuxième source de vérité.

Ne jamais transformer en fiche métier un suivi quotidien, un worklog, une
décision de mise en œuvre ou un compte rendu.

## Contenu minimal d'une règle

Frontmatter du contrat core (`core/knowledge-source-contract`), avec :

- `summary` : la règle en une phrase ;
- corps : `## Règle`, `## Périmètre`, `## Exceptions` (seulement les utiles) ;
- `status` : `draft` (proposée), `published` (en vigueur), `deprecated`, `retracted` ;
- `source_refs` : d'où vient la règle ;
- `freshness.status: verified` **et** `freshness.evidence` : seulement après
  une vérification réelle. Une règle importée reste `unknown` : la date
  d'import n'est pas une preuve (`knowledge publish --type business_rule`
  l'applique par défaut).

Une copie locale d'une règle porte `canonical_ref: knowledge://<projet>/<id>` :
elle n'est jamais applicable, et la recherche renvoie à la source en signalant
tout écart de résumé.

## Relier une feature à une règle

```yaml
external_refs:
  knowledge_applies: [knowledge://crm/relance-eligibilite-produits]   # applique la règle en vigueur
  knowledge_proposes: [knowledge://crm/relance-eligibilite-produits]  # propose de la changer
```

- Produire l'extrait : `bash .ai/scripts/aic.sh knowledge link --relation applies|proposes <règle>`.
- Les deux formes sont lues, en ligne `[...]` ou en liste de blocs, avec ou sans
  `yq` : `knowledge.sh` complète l'index des fiches pour ces trois clés.
- Une proposition ne remplace pas la règle : le changement proposé est décrit
  dans la feature ; la règle du hub change seulement quand elle est publiée.
- L'ancien lien `external_refs.knowledge` reste lu, comme relation non qualifiée.

## La référence existe déjà comme fiche

Si une fiche `reference` ou `contract` porte déjà la règle, la citer par
`feature://` et ne pas la recopier dans le hub : ce serait une seconde source
de vérité. Le hub sert quand aucune fiche ne porte la règle, ou quand la règle
est partagée entre projets qui ne partagent pas de dépôt.

```yaml
external_refs:
  knowledge_applies: [feature://crm/conditions-beneficiaire]        # fiche du dépôt courant
  knowledge_proposes: [feature://autre-depot/crm/conditions-x]      # fiche d'un autre dépôt
```

- `feature://<scope>/<id>` vise le dépôt courant ; `feature://<depot>/<scope>/<id>`
  vise un autre dépôt (non vérifiable ici).
- Ces liens s'écrivent à la main : `knowledge link --relation` ne vise que le hub.
- `knowledge check-links` signale une fiche absente (`unknown`), obsolète ou
  archivée (`retired`), en brouillon appliquée (`applies_draft`), ou de type
  livrable citée comme source de règle (`not_reference`). Une fiche d'un autre
  dépôt est signalée `external` sans faire échouer `--strict`.

## Retrouver

| Question | Commande |
|---|---|
| Quelle règle s'applique ? | `aic.sh knowledge search <termes>` (la règle applicable vient en tête ; brouillon, obsolète et copie sont étiquetés non applicables ; une règle retirée n'est jamais proposée) |
| Que livre cette évolution ? | `features-search.sh -- <termes>` (inchangé) |
| Quels livrables sont impactés si la règle change ? | `aic.sh knowledge impacts <règle>` ou `<feature://...>` pour une règle portée par une fiche (calculé depuis les liens, rien à maintenir) |
| Liens douteux ? | `aic.sh knowledge check-links [--strict]` |

## Exemple 1 — référence partagée par plusieurs features

La règle « seuls les produits en vente libre sont éligibles à la relance de
panier ; les billets nominatifs sont exclus » sert à la feature CRM
« Reprendre un panier depuis un e-mail » et à la feature front « Bandeau de
reprise du panier ». Elle est réutilisée : elle va dans le hub.

`knowledge/crm/relance-eligibilite-produits.md` :

```markdown
---
id: relance-eligibilite-produits
type: business_rule
title: "Éligibilité des produits à la relance de panier"
summary: "Seuls les produits en vente libre sont éligibles à la relance de panier ; les billets nominatifs sont exclus."
source_project: crm
owner: metier-crm
confidence: high
freshness:
  status: verified
  checked_at: 2026-11-20
  evidence: "Revue CRM du 2026-11-20, ticket CRM-412"
sensitivity: internal
source_refs:
  - crm:/regles/relance-panier
usable_by:
  - tous
status: published
---

# Éligibilité des produits à la relance de panier

## Règle
Seuls les produits en vente libre sont éligibles à la relance.

## Périmètre
Paniers abandonnés du site public, relance par e-mail ou bandeau.

## Exceptions
Billets nominatifs : jamais relancés.
```

Les deux features portent `knowledge_applies: [knowledge://crm/relance-eligibilite-produits]`
et ne recopient pas la règle. La feature billetterie « Autoriser la relance des
billets nominatifs » porte `knowledge_proposes` sur la même règle et décrit le
changement voulu. `knowledge impacts crm/relance-eligibilite-produits` liste
les trois livrables, avec leur relation.

## Exemple 2 — règle propre à une feature, qui reste dans l'OKF

La feature « Export comptable mensuel » arrondit les montants au centime
supérieur. Aucune autre feature n'utilise cet arrondi, il n'a pas d'autre
propriétaire et n'existe qu'en une version. Il reste dans la fiche feature :

```markdown
## Comportement attendu
Exporte les ventes du mois. Règle propre à cet export : montants arrondis au
centime supérieur.
```

Aucun lien, aucune fiche dans le hub. Si une deuxième feature reprend un jour
cet arrondi, alors seulement on le publie dans le hub et on remplace le texte
des deux fiches par un lien.
