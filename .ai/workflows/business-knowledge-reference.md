# Règles métier : écrire une référence

> Annexe de `.ai/workflows/business-knowledge.md`, à ouvrir pour créer, extraire, rédiger ou rapatrier la référence d'une règle, puis suivre son cycle de vie.
> Une section citée « … » et absente d'ici est dans le tableau « Où lire la
> suite » de ce guide.

## Quand créer une fiche métier

Toute règle métier a sa référence (« Règles métier derrière une intention »).
Elle est rangée dans le dépôt dont le code porte la règle, comme fiche
`reference` (« Créer la référence d'un projet »), même quand d'autres
projets sans dépôt commun l'appliquent. Toute nouvelle règle métier va dans
une fiche `reference` (décision du 2026-12-01) : le hub de connaissances n'en
reçoit plus. Une règle qui s'y trouve encore est un cas hérité : elle reste
lisible et citable, mais sa migration vers une fiche `reference` n'a pas de procédure : si elle
devient nécessaire (campagne de reprise, changement de la règle), le cadrage
s'arrête et demande à l'utilisateur. Une fiche
`contract` qui porte déjà une règle reste citable (« La référence existe déjà
comme fiche ») ; elle ne reçoit pas de nouvelle règle métier. Une règle que plusieurs dépôts sans dépôt commun codent
chacun de leur côté n'est pas couverte : le cadrage s'arrête et demande à
l'utilisateur où ranger la référence (décision du 2026-12-01). Si une
référence fiable existe déjà, la citer : ne jamais créer une
deuxième source de vérité. Quand plusieurs versions se contredisent lors de
la reprise de l'existant, le code les arbitre (« Qui fait foi ») : la
référence est extraite du code (« Extraire une règle du code ») ; seul un
point que le code ne permet pas de trancher attend une décision métier (voir
« Agents et routines automatiques », étape 4).

Ne jamais transformer en fiche métier un suivi quotidien, un worklog, une
décision de mise en œuvre ou un compte rendu.

## Contenu minimal d'une règle

Cette section décrit une règle héritée du hub ; une fiche `reference` suit
« Créer la référence d'un projet ».

Frontmatter du contrat core (`core/knowledge-source-contract`), avec :

- `summary` : la règle en une phrase ;
- corps : `## Règle`, `## Périmètre`, `## Exceptions` (seulement les utiles) ;
- `status` : `draft` (proposée), `published` (en vigueur), `deprecated`, `retracted` ;
- `source_refs` : d'où vient la règle ;
- `freshness.status: verified` **et** `freshness.evidence` : seulement après
  une vérification réelle. Une règle importée reste `unknown` : la date
  d'import n'est pas une preuve. `knowledge publish` refuse le type
  `business_rule` : une nouvelle règle métier va dans une fiche `reference`.

Une copie locale d'une règle porte `canonical_ref: knowledge://<projet>/<id>` :
elle n'est jamais applicable, et la recherche renvoie à la source en signalant
tout écart de résumé.

## Créer la référence d'un projet

Une règle a sa référence dans le dépôt dont le code la porte, pas dans un
dépôt de cadrage. Quand un projet applique une règle codée dans un autre dépôt (une
procédure ou un service d'un autre projet), la référence vit dans ce dépôt-là
(décision du 2026-12-01) : la fiche du projet qui l'applique s'y relie par
`feature://<dépôt>/reference/<id>` (« Plusieurs dépôts ») et ne la recopie
pas. Si plusieurs dépôts en codent une partie, la référence va au dépôt dont
le code produit le résultat de la règle (le refus renvoyé, la date ou l'état
enregistré) ; un contrôle qui, dans un autre dépôt, ne fait que le redoubler
en amont y est cité. Quand chaque dépôt code une part distincte de la règle
(chacun produit son propre résultat), chaque part a sa référence dans le
dépôt qui la code (précision du 2026-12-08) : chaque part nomme les autres
dans `external_refs.knowledge_parts` (liens `feature://<dépôt>/<scope>/<id>` ;
champ lu seulement sur une fiche `reference` ou `contract`),
la fiche de cadrage vise chaque part par `knowledge_proposes`, et aucune part
n'est recopiée dans un autre dépôt. La tâche
courante n'écrit pas dans l'autre dépôt : le cadrage inscrit la référence
« à créer dans <dépôt> » comme préalable, traité dans ce dépôt selon son propre
circuit (enregistrement par un humain sous TFVC, par exemple). Une campagne (« Campagne de reprise
d'une famille ») suppose cette référence : la créer d'abord, par extraction ou
par rapatriement ; une règle que l'intention pose elle-même est rédigée
(« Rédiger une règle nouvelle »).

### Rédaction

Une référence est relue par le métier, puis citée des mois plus tard par des
fiches qui n'ont plus le contexte. Qu'elle soit extraite, rédigée ou
rapatriée, elle suit le langage et la mise en forme des réponses
(`.ai/agent/response-style.md`, « Langage imposé » et « Mise en forme »),
décision du 2026-12-03 :

- **Règle d'abord** : `## Règle` s'ouvre par la règle en une phrase, en
  vocabulaire métier, compréhensible sans connaître le code.
- **Tableau des conditions** : dès que la règle compte au moins deux
  conditions, cas ou seuils, ils vont dans un tableau sous `## Règle`, une
  ligne par élément, avec sa source dans la dernière colonne.
- **Tableau des exceptions** : dès deux exceptions, elles vont dans un
  tableau de même forme sous `## Exceptions`. Une exception n'est écrite
  qu'à cet endroit, jamais reprise dans le tableau de la règle.
- **Élément seul** : une condition seule ou une exception seule reste écrite
  en une phrase, sans tableau.
- **Langue** : les phrases sont complètes et portent une idée chacune. Aucune
  flèche ni symbole ne remplace un mot.
- **Identifiants** : un nom issu du code (procédure, table, paramètre) est
  expliqué en mots courants avant d'être cité.
- **Puces** : une puce porte une seule idée. Un paragraphe qui en enchaîne
  plusieurs devient plusieurs puces ou un tableau.

Exemple d'une règle à plusieurs conditions et deux exceptions :

```markdown
## Règle

Au-delà d'un seuil de reventes, le vendeur doit fournir son pays de résidence
fiscale.

| Élément | Ce que dit la règle | Source |
|---|---|---|
| Seuil en nombre | 30 annonces sur l'année civile | `seuil.sql:42` |
| Seuil en montant | 2 000 € nets sur l'année civile | `seuil.sql:57` |
| Blocage | la mise en vente est refusée si le paramètre de blocage est actif | `vente.cs:118` |

## Exceptions

| Exception | Ce que dit la règle | Source |
|---|---|---|
| Vendeur professionnel | l'identifiant fiscal est exigé dès la première annonce | `seuil.sql:71` |
| Annonce annulée | elle ne compte dans aucun des deux seuils | `seuil.sql:48` |
```

Ce qui ne s'applique pas à une référence : le plafond de cinq constats, les
émojis et l'interdiction du récit. Une référence reste complète et garde tout
son historique.

Ce qui ne change pas : les titres de section, que les contrôles lisent tels
quels ; le frontmatter ; l'écriture des valeurs-repères (« Extraire une règle
du code », étape 2) ; la mention « Hypothèse » pour un doute.

Références déjà écrites : elles ne sont pas remises en forme en masse. La
rédaction s'applique aux nouvelles références, et aux anciennes quand leur
règle est reprise. Remettre en forme une référence vérifiée change son
empreinte : son rapport est périmé et une nouvelle vérification est due
(« Référence vérifiée »).

### Extraire une règle du code

1. **Rédiger en brouillon** (`status: draft`, `doc.level: brief`) : les
   sections de fiche attendues par `check-feature-docs` (`## Résumé`,
   `## Objectif`, `## Décisions`, `## Validation`,
   `## Historique / décisions`), plus `## Règle`, `## Périmètre`,
   `## Exceptions`, chaque élément sourcé par le code lu (`fichier:ligne`) ;
   un doute reste écrit « Hypothèse ». La section `## Règle` nomme la
   version lue : dépôt, branche et révision (commit, changeset), cette
   dernière sur une ligne `Révision du code lue : <révision>`, et dit si
   elle a été comparée à ce qui tourne en production. Le code fait foi : une
   fiche ou une ancienne référence qui le contredit ne change pas la règle
   extraite ; ses copies sont reprises ensuite par la campagne. Seul ce que
   le code ne permet pas de trancher (code illisible, chemins
   contradictoires, production différente de la révision lue) va en
   `## Incohérences ouvertes`, une ligne par écart (« Référence non relue et
   incohérences ouvertes »).
2. **Déclarer les signatures** : `copy_terms` dès l'extraction (« Retrouver
   les copies d'une référence »), puis vérifier l'inventaire :
   `aic.sh knowledge copies <référence>`. `copy_values` peut attendre la
   préparation de la campagne :
   - une valeur-repère est la valeur du code, écrite comme la référence la
     note (décision du 2026-12-02), jamais comme les copies. Une copie qui
     l'écrit autrement (`2000` pour `2 000`) ou qui la tait sort
     « divergente » du contrôle : ce verdict demande de comparer le sens, il
     ne dit pas que la copie est fausse (« Campagne de reprise d'une
     famille », étape 6). On ne retire jamais une valeur parce que les
     copies l'écrivent de plusieurs façons ;
   - `copy_values` sert de garde-fou, jamais de preuve : un contrôle à 0
     dit seulement qu'aucune valeur déclarée ne manque. La fidélité se juge
     en comparant la copie à la règle, élément par élément (période,
     opérations comptées, seuil, exceptions) ; une copie qui omet un
     élément sans valeur déclarée reste une divergence.
3. **Relier sans appliquer** : les fiches qui portent la règle peuvent la
   viser par `knowledge_proposes`. `knowledge_applies` vers un brouillon est
   signalé (`applies_draft`).
4. **Faire vérifier contre le code** : une relecture indépendante de
   l'extraction (une autre personne, ou un autre modèle que celui qui a
   extrait) reprend chaque élément de la règle et le confronte aux lignes de
   code citées, à la même révision, que son rapport nomme. Son rapport est
   conservé à côté de la référence, dans `<id>/review/`, avec l'en-tête de
   « Rapport de vérification » (lignes `revision:` et `reference_sha256:`
   données par `aic.sh knowledge fingerprint <fiche>`, prises sur la règle
   telle qu'elle a été relue). Tant qu'un constat
   bloquant reste ouvert, ou que la révision lue est inconnue ou n'a pas été
   comparée à la production, la référence reste en brouillon ; un point que
   le code ne permet pas de trancher va en `## Incohérences ouvertes`. La
   relecture métier seule ne suffit pas : lors du
   premier essai, elle avait validé une période et des opérations comptées
   fausses.
5. **Publier** : la fiche passe en `active` par l'un des deux parcours.
   - **Signée** : la relecture signée de « Référence vérifiée » est ajoutée
     par le propriétaire de la règle ou sur sa décision écrite, jamais par
     l'agent seul, et cite le rapport de l'étape 4 dans sa preuve.
   - **Non relue**, pour migrer en masse sans humain : le rapport de
     l'étape 4, fait par un autre modèle, vaut relecture croisée ; la
     référence porte le bandeau et ses incohérences ouvertes (« Référence
     non relue et incohérences ouvertes »). Une signature ultérieure retire
     le bandeau.
6. **Lancer la campagne** sur cette référence.

### Rapatrier une référence hébergée ailleurs

Seulement pour une référence hébergée hors du dépôt dont le code porte la
règle (un dépôt de cadrage, par exemple), ou quand ce code est réellement
transféré vers le projet. Si le code reste dans un autre dépôt, le projet
garde le lien inter-dépôts vers la référence de ce dépôt, sans la copier
(« Créer la référence d'un projet »).

1. **Recréer** la référence dans le dépôt dont le code porte la règle, nommée selon « Nommage et
   rangement », avec la même règle et ses signatures, en brouillon
   (`draft`), plus une ligne d'historique qui cite l'ancienne. Elle ne passe
   `active` qu'après les étapes 4 et 5 d'« Extraire une règle du code »,
   faites sur le code de ce projet, par l'un des deux parcours de l'étape 5 :
   une signature de l'ancienne ne se reprend que si elle cite déjà un
   rapport de vérification qui porte sur ce code, à une révision nommée, et
   que le propriétaire confirme qu'elle vaut pour cette copie ; sinon, la
   référence est publiée non relue (bandeau, incohérences ouvertes,
   relecture croisée valide). `check-links --reviews` signale une référence
   active sans aucune de ces relectures (`unreviewed_reference`).
2. **Relier** : dans ce dépôt, chaque fiche remplace le lien
   `feature://<autre-dépôt>/…` par `feature://reference/<id>`.
3. **Recenser les autres projets** qui visent l'ancienne : demander la liste
   aux mainteneurs du dépôt d'origine et chercher son lien dans chaque projet
   connu. Chacun remplace son lien par
   `feature://<dépôt du code>/reference/<id>`, sans recopier la référence ;
   la mise à jour est consignée dans le fichier de pilotage. Un `check-links` strict d'un projet oublié bloquerait dès le
   retrait (`retired`).
4. **Retirer l'ancienne**, seulement quand plus aucun projet recensé ne la
   vise, dans son dépôt d'origine : `status: deprecated` et un renvoi d'une
   phrase vers la nouvelle. Ce dépôt reste écrit par ses mainteneurs, jamais
   automatiquement. Une référence `deprecated` sort de l'inventaire des
   copies : ses signatures ne font plus doublon.
5. **Contrôler** : `aic.sh knowledge check-links` signale `retired` chaque
   fiche qui vise encore l'ancienne (dès que le dépôt d'origine est indiqué
   sur le poste, « Plusieurs dépôts »).

## Cycle de vie et exactitude d'une référence

Une référence de règle métier (`type: reference` ou `contract`) porte deux
états distincts dans son frontmatter :

- son **cycle de vie**, `status` : `draft` (en rédaction), `planned`
  (validée par son propriétaire, pas encore codée), `active` (vérifiée
  contre le code et publiée), puis `deprecated` ou `archived` ;
- son **exactitude**, `accuracy` : `conflict` (une incohérence ouverte
  attend une décision), `to_validate` (le métier doit la valider),
  `to_propagate` (décidée, les livrables doivent la suivre), `aligned` (le
  propriétaire affirme que les livrables la suivent).

L'agent ne pose jamais `aligned` et ne sort jamais seul de `conflict` : ces
passages sont des décisions du propriétaire, consignées dans
`## Historique / décisions`. Les contrôles ne jugent pas l'alignement du
code ; ils relèvent seulement les contradictions certaines.

Reprise d'une règle existante : `active`/`to_validate`. Pendant la reprise,
le code fait foi (« Qui fait foi ») : une copie que le code contredit est une
copie périmée, pas un désaccord sur la règle ; elle est remplacée par le
renvoi sans ouvrir d'incohérence (« Reprise des fiches existantes »). Une
référence que le code contredit est corrigée d'après lui, avec un nouveau
rapport de vérification scellé, et repasse `to_validate`. Seul un code qui ne
permet pas de trancher ouvre une incohérence et fait passer la règle
`conflict` ; la décision signée du propriétaire la fait alors passer
`to_propagate`. La campagne
(« Campagne de reprise d'une famille ») mène la règle à `aligned`, que seul
le propriétaire déclare.

### Contrôles

`aic.sh knowledge check-links --reviews`, lancé par la gate :

| Problème | Quand | Bloquant |
|---|---|---|
| `validation_invalid` | règle `planned` sans trace valide : absente, en-tête incomplet, texte modifié depuis la validation, validateur modèle | oui ; avec `--changed`, seulement si la référence est dans le changement |
| `applies_unverified` | livrable en phase `review` ou `done`, ou au statut `done`, qui applique une règle encore `planned` | toujours |
| `accuracy_mismatch` | incohérence ouverte avec `aligned` ou `to_propagate` ; `aligned` avec une proposition ouverte ou un statut `planned` ; `aligned` ou `to_propagate` sans relecture signée ni décision consignée ; bandeau « non relue » avec `to_propagate` ou `aligned`, ou absent avec `to_validate` sur une règle `active` | oui ; avec `--changed`, seulement si la référence est dans le changement |

Le changement en cours réunit les fichiers indexés, modifiés et non suivis ;
une référence y entre par sa fiche ou par un fichier de son dossier
`<id>/`. Hors du changement, le problème est signalé sans bloquer. La gate
passe `--changed` ; `knowledge.reviews_strict: false` rend toute la famille
informative. Une référence `planned` n'est pas contrôlée comme une
publication non relue. Une exactitude absente reste informative pendant la
fenêtre de migration (`aic.sh migrate reference-accuracy`).
`aic.sh knowledge impacts feature://<scope>/<id>` affiche le statut et
l'exactitude de la référence et marque les livrables dont la clôture est
bloquée.

Un dépôt voisin dont le gabarit n'est pas à jour ne connaît pas `planned` et
ne bloque pas une clôture sur une règle prévue : risque accepté ; mettre son
gabarit à jour (`copier update`) avant d'y valider une règle partagée.

## Exemple 1 — référence partagée par plusieurs features

La règle « seuls les produits en vente libre sont éligibles à la relance de
panier ; les billets nominatifs sont exclus » sert à la feature CRM
« Reprendre un panier depuis un e-mail » et à la feature front « Bandeau de
reprise du panier ». Elle est codée dans le dépôt du CRM ; le front ne fait
que l'appliquer. Sa référence est donc une fiche `reference` du dépôt du CRM
(« Créer la référence d'un projet »).

`.docs/features/reference/relance-eligibilite-produits.md`, dans le dépôt du
CRM :

```markdown
---
id: relance-eligibilite-produits
scope: reference
type: reference
title: "Éligibilité des produits à la relance de panier"
status: active
---

# Éligibilité des produits à la relance de panier

## Règle
Seuls les produits en vente libre sont éligibles à la relance.

## Périmètre
Paniers abandonnés du site public, relance par e-mail ou bandeau.

## Exceptions
Billets nominatifs : jamais relancés.

## Historique / décisions
- 2026-11-20 : règle relue par metier-crm — rapport `relance-eligibilite-produits/review/2026-11-19-codex.md`, ticket CRM-412.
```

La feature CRM porte
`knowledge_applies: [feature://reference/relance-eligibilite-produits]` ; la
feature front, dans son dépôt, porte
`knowledge_applies: [feature://<dépôt du CRM>/reference/relance-eligibilite-produits]`.
Aucune ne recopie la règle. La feature billetterie « Autoriser la relance des
billets nominatifs » porte `knowledge_proposes` sur la même référence et
décrit le changement voulu. Dans le dépôt du CRM,
`knowledge impacts feature://reference/relance-eligibilite-produits` liste les
livrables liés, avec leur relation ; ceux d'un dépôt voisin y figurent quand
le poste indique son chemin (« Plusieurs dépôts »).

## Exemple 2 — règle appliquée par un seul livrable : sa propre référence

La feature « Export comptable mensuel » arrondit les montants au centime
supérieur. Aucune autre feature n'utilise cet arrondi aujourd'hui, mais c'est
une règle métier : elle reste vraie quel que soit l'export qui l'applique. Elle
a donc sa référence, une fiche `reference` du dépôt qui code
l'export (`export-comptable-arrondi-montants`), et la fiche de l'export la lie sans la
recopier :

```markdown
external_refs:
  knowledge_applies: [feature://reference/export-comptable-arrondi-montants]

## Comportement attendu
Exporte les ventes du mois. Applique la règle « Arrondi des montants de
l'export comptable », voir le lien.
```

Ce qui reste dans la fiche de l'export : son comportement propre (format du
fichier, découpage par mois, colonnes). Le jour où une deuxième feature reprend
l'arrondi, elle lie la même référence, et `knowledge impacts` nomme les deux
livrables.
