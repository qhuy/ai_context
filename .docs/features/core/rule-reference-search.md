---
id: rule-reference-search
scope: core
title: Retrouver la référence en vigueur d'une règle métier
keywords:
  - quelle règle s'applique
  - retrouver une règle métier
  - référence applicable
  - référence en vigueur
  - recherche des fiches de référence
  - brouillon de règle concurrent
  - terme d'exception d'une règle
  - référence dans un autre dépôt
  - chercher dans les dépôts voisins
status: active
type: feature
description: "Retrouver la référence d'une règle métier avec features-search.sh : l'option --rules cherche dans le texte des références du dépôt ; toute recherche montre aussi les références des dépôts déclarés, avec leur dépôt, leur applicabilité et le lien à recopier."
depends_on:
  - core/feature-intent-retrieval
  - core/aic-shell-knowledge-reference-review
  - core/feature-reference-lifecycle-accuracy
  - core/aic-shell-neighbor-repos
touches:
  - .docs/features/core/rule-reference-search.md
  - .docs/features/core/rule-reference-search.worklog.md
  - .docs/features/core/rule-reference-search/**
  - .ai/scripts/features-search.sh
  - template/.ai/scripts/features-search.sh.jinja
  - tests/unit/test-features-search-rule-references.sh
  - tests/unit/test-features-search-neighbors.sh
touches_shared:
  - .ai/scripts/_knowledge.sh
  - template/.ai/scripts/_knowledge.sh.jinja
  - .ai/scripts/_knowledge-review.sh
  - template/.ai/scripts/_knowledge-review.sh.jinja
product: {}
external_refs:
  knowledge_none: "fiche d'outil, aucune règle métier"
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
  step: "lot 3 : recherche --rules accélérée et reclassée"
  blockers: []
  resume_hint: "lots 1 à 3 du cadrage 2026-12-19 faits ; reste la livraison du lot 3, puis la clôture ; après diffusion, déclarer les voisins dans les projets et refaire la mesure"
  updated: 2026-12-19
---

# Retrouver la référence en vigueur d'une règle métier

## Résumé

`features-search.sh --rules -- <termes>` répond à « quelle règle
s'applique ? » à partir du vocabulaire de la règle. La recherche ne garde que
les fiches `reference` et `contract`, lit le texte de leurs sections
`## Règle`, `## Périmètre` et `## Exceptions`, et classe par nombre de mots
trouvés. À égalité, les références applicables passent devant les brouillons et
les règles prévues, qui restent affichés avec l'étiquette « non applicable ».

Toute recherche, avec ou sans l'option, montre aussi les références des dépôts
que le projet a déclarés : une règle est souvent écrite dans un autre dépôt que
celui où l'on travaille, et l'agent n'a aucune commande de plus à retenir.

## Objectif

Les nouvelles règles métier vivent dans une fiche `reference` du dépôt qui
code la règle (décision du 2026-12-01, `workflow/knowledge-business-rule-links`).
Un agent doit donc pouvoir retrouver à coup sûr la référence en vigueur avant
d'écrire ou de recopier une règle. La recherche par défaut ne le garantit pas
(revue adverse du lot 2, constat N1) :

- elle cherche tous les statuts, sans distinguer une référence applicable d'un
  brouillon (`.ai/scripts/features-search.sh:12-14`) ;
- elle classe toutes les fiches sans priorité de type et coupe le résultat aux
  cinq premières (`features-search.sh:36`, `:258-259`) : cinq fiches de
  livraison peuvent masquer la référence ;
- elle ne lit que l'identifiant, le titre, le scope et les mots-clés
  (`features-search.sh:215-222`), facultatifs
  (`.ai/schema/feature.schema.json:47-50`) : un terme d'exception écrit
  seulement dans le corps est introuvable.

## Périmètre

### Inclus

- L'option `--rules` de `features-search.sh` (runtime et miroir du modèle).
- La lecture, au moment de la recherche, des sections `## Règle`,
  `## Périmètre` et `## Exceptions` des seules fiches `reference` et
  `contract`.
- L'ordre (mots trouvés, puis applicables d'abord), l'étiquette d'applicabilité, le nombre de
  résultats coupés et la ligne de repli vers le hub.
- Un test du cas de la revue.
- Les références et contrats des dépôts déclarés, montrés par toute recherche
  (cadrage `2026-12-19-recherche-references-depots-declares`, lot 1).

### Hors périmètre

- Le texte du guide `.ai/workflows/business-knowledge.md` et des fiches
  `workflow/knowledge-*` : le lot 2, rebasé sur ce lot, y écrira la commande
  exacte et déclarera les termes de l'exemple.
- Rendre les mots-clés obligatoires sur les fiches `reference` (option écartée
  au cadrage, voir Décisions).
- La recherche du hub (`aic.sh knowledge search`), inchangée.
- Les fiches ordinaires d'un dépôt voisin, et toute écriture chez lui.
- Le texte des règles d'un dépôt voisin : la recherche n'y lit que
  l'identifiant, le titre, le scope et les mots-clés.

### Granularité / nommage

L'id nomme le livrable : la recherche des fiches de référence d'une règle.

## Invariants

- Sans `--rules` et sans dépôt déclaré, la sortie de `features-search.sh` est
  identique à l'existant (texte, JSON, classement, code de sortie).
- Un dépôt voisin n'est jamais écrit, et aucun de ses scripts n'est exécuté.
- Un dépôt déclaré mais non lu est toujours nommé : « Recherche incomplète ».
- Avec `--rules`, la fiche qui contient le plus de mots cherchés passe devant ;
  à nombre égal, une fiche au statut `active` ou `done` passe devant toute fiche
  non applicable.
- Une fiche non applicable (`draft`, `planned`, `deprecated`, `archived`)
  n'est jamais présentée comme applicable.
- Un terme présent dans `## Règle`, `## Périmètre` ou `## Exceptions` suffit à
  retrouver la fiche, même absent du titre et des mots-clés.
- Une coupure du résultat n'est jamais silencieuse.

## Décisions

- **2026-12-01 — vocabulaire par lecture des sections (option A, validée par
  l'utilisateur).** Lire les sections de la règle garantit la récupération par
  construction, sans travail pour l'auteur. Les mots-clés obligatoires
  (option B) ne garantissaient pas la couverture d'une exception et
  imposaient la mise à jour de toutes les références existantes, ici et chez
  les projets consommateurs. Les mots-clés restent un complément.
- **Option plutôt que nouvel outil.** `--rules` réutilise l'index, le
  classement, l'état de relecture et l'exactitude déjà rendus par
  `features-search.sh` ; une sous-commande `aic.sh knowledge` les aurait
  dupliqués.
- **Lecture au moment de la recherche, pas dans l'index.** Seules les fiches
  `reference` et `contract` sont lues, en un seul passage `awk` ; le format de
  `.ai/.feature-index.json` et son constructeur ne changent pas.
- **Les non applicables restent affichés.** Un brouillon concurrent est
  montré, étiqueté, pour qu'un agent ne crée pas une seconde référence.
- **Réutilisation** (`.ai/rules/utility-reuse.md`) : extension du script
  existant ; aucun utilitaire créé. Le lecteur de relecture
  (`_knowledge-review.sh`) est réutilisé tel quel pour l'état de relecture.
  Capacité « reconnaître les blocs de code délimités d'une fiche Markdown,
  en awk » : recherches `features-search.sh -- bloc de code markdown clôture`
  (un seul candidat, `workflow/knowledge-rule-planned-then-verified`, sans
  rapport), `docs-search.sh --stage features --term "bloc de code"` (état
  `partial`), recherche de code `fence = 1|fence = !fence` dans `.ai/scripts`.
  Candidats : la lecture du lecteur de relecture
  (`_knowledge-review.sh`, enfouie dans son programme `awk`) et la bascule
  simple de `dev-batch.sh:177` (ne vérifie ni caractère ni longueur). Choix
  (revue adverse 2) : **étendre** la capacité `aic-shell/knowledge-reference-review`
  en extrayant sa règle dans la fonction partagée `md_fence_line`
  (`KNOWLEDGE_MD_FENCE_AWK`), utilisée par le lecteur et par `--rules` ;
  racine canonique `.ai/scripts`, fiche de capacité
  `core/aic-shell-knowledge-reference-review`, déjà en `depends_on`. La
  bascule de `dev-batch.sh` reste hors périmètre.

- **2026-12-19 — les dépôts déclarés entrent dans la recherche ordinaire
  (choix du mainteneur).** Mesure : avant de créer une fiche qui touche une
  règle métier, `--rules` a servi 2 fois sur 24, la recherche ordinaire 17 fois.
  Écarté : une consigne de plus dans la procédure, ou le refus d'une fiche sans
  recherche.
- **Classement ordinaire pour les voisins.** Un brouillon bien trouvé reste en
  tête, étiqueté non applicable. `--rules` montre le même bloc, sans lire le
  texte des règles voisines. La lenteur qui l'empêchait est levée (lot 3) ; les
  lire reste à décider.
- **`--limit` borne chaque liste à part** : `--limit 1` peut rendre une fiche
  locale et une référence voisine. Écarté : une limite commune, qui cacherait la
  référence voisine dès que les résultats locaux remplissent la liste. Sans
  dépôt déclaré, `--limit` garde son sens (relecture croisée 2, constat 4).
- **Index du voisin mémorisé** dans `.ai/.feature-index.json.neighbor-<nom>` et
  son témoin : noms déjà couverts par le `.ai/.gitignore` livré, fraîcheur
  jugée par `feature_index_is_fresh`. Écarté : lire l'index du voisin, souvent
  périmé après une simple mise à jour de son dépôt.
- **Copie de travail Git neuve** : la liste des voisins, non versionnée, est lue
  dans la copie principale. Le repli vaut pour la recherche seulement ;
  `knowledge check-links` et `impacts` ne changent pas.
- **Réutilisation** : la lecture des voisins et de `knowledge.reference_repos`
  quitte `knowledge.sh` pour la bibliothèque `_knowledge.sh`, sans copie ; le
  classement est la même fonction pour le dépôt courant et ses voisins. Pas de
  nouveau script ni de nouvel analyseur (moratoire de `CONTRIBUTING.md`).
  Recherches : `features-search.sh -- capacité lecture dépôts voisins index`
  (aucun candidat), `docs-search.sh --stage features --term "dépôts voisins"`
  (état `partial`). Candidat écarté : `aic-shell/knowledge-frontmatter-records`,
  qui lit le hub et exclut les fiches de fonction. Choix : **étendre** l'existant.
  Fiche de capacité : `core/aic-shell-neighbor-repos`, créée avec l'accord du
  mainteneur.
- **2026-12-19 — le nombre de mots trouvés prime sur l'applicabilité (lot 3,
  accordé par le mainteneur).** Les applicables passaient toujours devant : pour
  « second facteur », le brouillon de ce nom sortait 34e sur 36, sous la coupure,
  et un agent pouvait en créer un second. L'étiquette « non applicable » reste.
  Écarté : le classement ordinaire, où un brouillon passe devant une référence
  applicable qui contient autant de mots.
- **Découpage des textes sans expression régulière.** Cause mesurée de la
  lenteur : sur le texte des règles, la comparaison à la phrase exacte, le
  découpage en mots et le retrait des accents prenaient l'essentiel du temps, qui
  quadruplait quand un texte doublait. Une table par code de caractère les
  remplace, pour tous les champs : une seule écriture, donc un seul
  comportement. Écarté : mémoriser les textes découpés, un fichier de plus à
  tenir à jour.

## Comportement attendu

```bash
bash .ai/scripts/features-search.sh --rules -- billets nominatifs
```

- Résultat : les fiches `reference` et `contract` qui correspondent, par nombre
  de mots trouvés puis les applicables d'abord, chacune avec une ligne `applicable : oui` ou
  `applicable : non (brouillon)` (ou « règle prévue, pas encore codée »,
  « retirée », « archivée »), puis l'état de relecture déjà rendu
  (« relue le … » ou « non relue »).
- Coupure : `… N autre(s) fiche(s) non affichée(s) (--limit pour élargir)`.
- Dernière ligne : le repli `bash .ai/scripts/aic.sh knowledge search <termes>`
  pour une règle héritée du hub. C'est un modèle : la requête n'y est jamais
  recopiée, pour qu'une requête contenant une substitution de commande ne
  devienne pas une commande à copier.
- Aucun résultat : message dédié, repli vers le hub, code 1. En JSON, la
  sortie standard reste `[]` et le repli est écrit sur la sortie d'erreur.
- Dépôts déclarés : après les résultats du dépôt courant, trois références au
  plus (ou `--limit`), avec le chemin complet, le dépôt, le lien
  `feature://<dépôt>/<scope>/<id>`, l'applicabilité et l'exactitude déclarée.
  Sans résultat, les dépôts consultés sont nommés. Référence trouvée seulement
  chez un voisin : l'absence est dite pour ce dépôt, jamais en général.

## Contrats

- Option `--rules`, combinable avec `--json`, `--limit` et `--status`.
- JSON : même tableau que sans l'option, chaque entrée porte en plus
  `applicable` (booléen). Une coupure est signalée sur la sortie d'erreur en
  mode JSON, pour ne pas changer la forme du tableau.
- Une référence voisine porte en plus `repo`, `uri` et `applicable` ; son `path`
  est absolu. Un résultat du dépôt courant n'a jamais `repo`. Coupure et
  lecture incomplète sont signalées sur la sortie d'erreur en JSON.
- `match_kind` vaut `rule_text` quand le meilleur signal vient du texte de la
  règle (sections, titre, id et mots-clés réunis).
- Sections lues : titre de niveau 2 `Règle`, `Périmètre` ou `Exceptions`,
  suivi ou non d'un complément (`## Règle (version lue)`), jusqu'au titre de
  niveau 1 ou 2 suivant. La recherche sert le rappel, pas l'autorité : le
  texte d'un bloc de code ou d'un commentaire compte, mais un titre écrit dans
  un bloc de code délimité ne change pas de section. Les blocs sont reconnus
  par la fonction partagée `md_fence_line` du lecteur des références
  (`KNOWLEDGE_MD_FENCE_AWK`, `.ai/scripts/_knowledge-review.sh`) : une clôture
  du même caractère, au moins aussi longue que l'ouverture, ferme le bloc.
- Lecteur des références absent ou en erreur : `--rules` échoue avec un
  message explicite et le code 1 ; la recherche sans l'option n'en dépend pas. Lire trop de texte peut
  seulement ajouter un candidat, jamais masquer la bonne référence.
- Code de sortie : 0 si au moins une fiche, 1 sinon, 2 pour un argument
  invalide.

## Validation

- `tests/unit/test-features-search-rule-references.sh` : corpus de six fiches
  ordinaires qui correspondent aux termes, une référence active, une référence
  concurrente en brouillon et un terme d'exception absent du titre et des
  mots-clés. La recherche `--rules` rend la référence active en tête, avec
  `applicable : oui` et son état de relecture, le brouillon étiqueté non
  applicable, aucune fiche ordinaire, et la ligne de repli vers le hub. Sans
  `--rules`, la sortie reste celle d'avant. Classement : un brouillon qui
  contient les deux mots passe devant cinq références applicables qui n'en
  contiennent qu'un. Un long texte de règle est lu avant une limite de temps.
- `tests/unit/test-features-search-neighbors.sh` : voisins lisibles, absents,
  sans chemin, hors Git, en double, avec un autre dossier de documentation ;
  index mémorisé, refait ou abîmé ; 260 résultats ; copie de travail neuve ;
  environnement en lecture seule ; voisin jamais modifié.
- Tests existants de `features-search.sh` inchangés et verts.
- `check-dogfood-drift.sh`, `check-feature-docs.sh --strict`,
  `check-feature-freshness.sh --staged --strict`.

## Risques

- Une fiche `contract` sans sections de règle reste trouvable seulement par
  ses métadonnées, comme avant : accepté, les nouvelles règles vont dans une
  fiche `reference`.
- Le seuil de correspondance (la moitié des termes) s'applique au texte
  entier de la règle : une requête de mots courants peut remonter plusieurs
  références. Accepté : le corpus est limité aux règles et l'ordre reste
  celui du score.

- Premier appel plus lent avec des voisins : 3,3 secondes la première fois pour
  deux dépôts (464 et 223 fiches), puis 0,3 seconde au lieu de 0,1 (mesure du
  2026-12-19, lot 3). Un changement chez un voisin relance la lecture de ce
  voisin.
- Plusieurs brouillons qui contiennent plus de mots peuvent repousser une
  référence applicable sous les cinq premiers résultats. Accepté : la coupure est
  annoncée et chaque brouillon est étiqueté.

## Cross-refs

- `core/feature-intent-retrieval` : propriétaire de `features-search.sh` ;
  cette fiche ajoute un mode sans changer le mode par défaut.
- `core/aic-shell-knowledge-reference-review` : lecteur de relecture réutilisé
  pour l'état « relue » ou « non relue ».
- `core/feature-reference-lifecycle-accuracy` : statuts `planned` et champ
  d'exactitude, rendus tels quels.
- `core/aic-shell-neighbor-repos` : lecture des dépôts voisins réutilisée.
- `workflow/knowledge-business-rule-links` : consommateur ; son guide adoptera
  la commande au lot 2.

## Historique / décisions

- 2026-12-01 : création, cadrage validé par l'utilisateur (option A, lecture
  des sections de la règle ; option `--rules` de `features-search.sh`).
- 2026-12-01 : revue adverse 1 (`rule-reference-search/review/2026-12-01-recherche-references-1.md`,
  bloquée) : deux constats vérifiés et corrigés. Un bloc de code n'est plus
  fermé par une clôture d'un autre caractère ou plus courte ; la ligne de
  repli vers le hub n'embarque plus la requête. Tests ajoutés, et vérifiés en
  échec contre l'ancienne lecture des blocs.
- 2026-12-01 : revue adverse 2 (`review/2026-12-01-recherche-references-2.md`,
  bloquée) : la règle des blocs de code, recopiée, est extraite dans la
  fonction partagée du lecteur des références (`md_fence_line`) ; le mode
  JSON sans résultat écrit le repli sur la sortie d'erreur ; `--rules` échoue
  explicitement sans le lecteur. Tests du lecteur de relecture inchangés et
  verts.
- 2026-12-19 : réouverture pour le lot 1 du cadrage
  `2026-12-19-recherche-references-depots-declares` : les références des dépôts
  déclarés sortent avec toute recherche.
- 2026-12-19 : lot 3 du même cadrage : `--rules` classe par nombre de mots
  trouvés puis par applicabilité, et répond en moins d'une seconde.
