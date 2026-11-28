# Règle métier ou fiche feature

> Contrat source : fiche ai_context `workflow/knowledge-business-rule-links`.
> Charger seulement quand une fiche feature s'apprête à écrire, cite, recopie
> ou veut changer une règle métier (condition, seuil, délai, exception).
> Les procédures et skills y renvoient en une ligne ; la logique vit ici seule.

## Deux questions différentes

| Fiche | Question à laquelle elle répond | Où elle vit |
|---|---|---|
| Feature (OKF) | Qu'est-ce qu'on livre, qu'est-ce que ça change, comment sait-on que ça marche ? | `.docs/features/<scope>/<id>.md` |
| Règle métier | Quelle règle s'applique, dans quel périmètre, avec quelles exceptions ? | hub de connaissances, `knowledge/<projet>/<id>.md`, `type: business_rule` |

Une feature reste une seule fiche par intention livrable, même si elle touche
plusieurs métiers. Ne jamais la découper par domaine.

## Agents et routines automatiques

Cette section vaut pour toute écriture de fiche, par un humain, un agent en
session ou une routine automatique (documentation planifiée, reprise de
masse).

Avant d'écrire une condition, un seuil, un délai, une exception ou un
périmètre métier dans une fiche :

1. Chercher la référence : `bash .ai/scripts/features-search.sh -- <termes>`
   (fiches `reference` ou `contract`), puis `bash .ai/scripts/aic.sh knowledge
   search <termes>` (hub).
2. Si une référence existe, écrire un renvoi d'une phrase (« Applique la règle
   <titre>, voir le lien ») et le lien `knowledge_applies` ; jamais un résumé
   de la règle, même court, même « pour contexte ».
3. Si la fiche change la règle, décrire le changement voulu et poser
   `knowledge_proposes` ; lancer `aic.sh knowledge impacts <lien>` et citer les
   livrables impactés.
4. Si aucune référence n'existe, appliquer « Quand créer une fiche métier » :
   - aucune condition remplie : la règle reste dans la fiche ;
   - condition 1 ou 2 (règle partagée, ou qui évolue à part) : la règle reste
     écrite et applicable dans la fiche ; proposer la référence (fiche
     `reference` au statut `draft`, ou règle du hub non publiée) et la lier par
     `knowledge_proposes`, jamais `knowledge_applies` ; quand son propriétaire
     la valide, suivre « Cycle d'une proposition » ;
   - condition 3 (versions contradictoires) : ne rien trancher et ne créer
     aucune référence ; inscrire la contradiction au fichier de pilotage
     (« Reprise des fiches existantes ») : la référence naîtra de la décision
     métier.

Cette consigne prime seulement sur une consigne locale de niveau inférieur
qui demande de résumer, recopier ou reformuler la règle d'une autre fiche :
prompt de routine automatique, gabarit ou procédure du projet. Appliquer alors
le renvoi et le lien, puis signaler l'écart dans le compte rendu de la tâche.
Elle ne remplace jamais une instruction de niveau supérieur (système,
développeur, utilisateur ou session) : en cas de conflit, signaler le conflit
avant d'écrire, sans l'ignorer ni le trancher en silence.

## Quand créer une fiche métier

Créer une règle dans le hub seulement si au moins une condition est vraie :

1. la règle est réutilisée par plusieurs features ou plusieurs projets ;
2. elle évolue indépendamment du livrable (autre propriétaire, autre rythme) ;
3. elle existe déjà en plusieurs versions contradictoires qu'il faut arbitrer.

Sinon, la règle reste dans la fiche feature. Si une référence fiable existe
déjà, la citer : ne jamais créer une deuxième source de vérité. Pour la
condition 3, la règle est créée seulement après la décision métier qui
arbitre les versions ; un agent ne la crée pas lui-même (voir « Agents et
routines automatiques », étape 4).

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
  vise un autre dépôt, vérifiable quand le poste indique son chemin
  (« Plusieurs dépôts »).
- Ces liens s'écrivent à la main : `knowledge link --relation` ne vise que le hub.
- `knowledge check-links` signale une fiche absente (`unknown`), obsolète ou
  archivée (`retired`), en brouillon appliquée (`applies_draft`), ou de type
  livrable citée comme source de règle (`not_reference`). Une fiche d'un dépôt
  sans chemin sur le poste est signalée `external`. En mode strict, tout problème bloque,
  celui-ci compris.

## Référence vérifiée

Une fiche `reference` ou `contract` est **vérifiée** quand sa section
`## Historique / décisions` porte une ligne de relecture datée et signée :

```markdown
- 2026-11-20 : règle relue par metier-crm — ticket CRM-412, comportement du code conforme.
```

Date, auteur (personne ou équipe propriétaire) et preuve sont requis ; la
relecture la plus récente fait foi. Une référence sans cette ligne reste
citable, mais une divergence avec elle ne se tranche jamais par l'agent (voir
« Reprise des fiches existantes »). Pour une règle du hub, la vérification est
`freshness.status: verified` avec `freshness.evidence` (voir « Contenu minimal
d'une règle »).

## Créer la référence d'un projet

Chaque projet porte ses propres fiches de référence : une règle appliquée par
un projet a sa référence dans le dépôt de ce projet, pas dans un dépôt de
cadrage ou dans celui d'un autre projet. Une campagne (« Campagne de reprise
d'une famille ») suppose cette référence : la créer d'abord, par extraction ou
par rapatriement.

### Nommage et rangement

- Un seul dossier : `.docs/features/reference/<id>.md`, avec
  `scope: reference` et `type: reference`. Lien :
  `feature://reference/<id>` (ou `feature://<dépôt>/reference/<id>`).
- `<id>` = `<domaine>-<objet>-<aspect>`, en vocabulaire métier :
  `billet-beneficiaire-modifiable`, `commande-annulation-delai`. Les domaines
  forment une liste courte et fermée, déclarée une fois dans le glossaire du
  projet ; ne pas en créer un synonyme (`billet` et `ticket`).
- Jamais un identifiant du code dans l'id : il va dans `copy_terms`. Les
  formulations métier vont dans `keywords`.
- Règle qui concerne plusieurs domaines (protection des données, par
  exemple) : une seule référence, rangée sous le domaine de l'équipe qui
  décide la règle (`conformite-donnees-client-effacement`) ; les fiches des
  autres domaines s'y relient par `knowledge_applies`. Une exception propre à
  un domaine fait l'objet d'une petite référence qui ne décrit que l'écart et
  porte la règle générale en `depends_on`. Jamais une référence fourre-tout
  par thème.

### Extraire une règle du code

1. **Rédiger en brouillon** (`status: draft`, `doc.level: brief`) : les
   sections de fiche attendues par `check-feature-docs` (`## Résumé`,
   `## Objectif`, `## Décisions`, `## Validation`,
   `## Historique / décisions`), plus `## Règle`, `## Périmètre`,
   `## Exceptions`, chaque élément sourcé par le code lu (`fichier:ligne`) ;
   un doute reste écrit « Hypothèse ». La section `## Règle` nomme la
   version lue : dépôt, branche et révision (commit, changeset), et dit si
   elle a été comparée à ce qui tourne en production. L'agent ne tranche aucune
   contradiction entre le code et une fiche : il la consigne en
   `## Questions métier`, une ligne par écart.
2. **Déclarer les signatures** : `copy_terms` dès l'extraction (« Retrouver
   les copies d'une référence »), puis vérifier l'inventaire :
   `aic.sh knowledge copies <référence>`. `copy_values` peut attendre la
   préparation de la campagne ; on la vérifie alors sur toutes les
   candidates de l'inventaire, pas seulement sur les copies connues :
   - une valeur n'y entre que si toute copie fidèle l'écrit de la même
     façon ; une valeur écrite de plusieurs façons (`2 000`, `2000`,
     `seuil_CA`) classerait divergente une copie fidèle : la retirer ;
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
   conservé à côté de la référence. Tant qu'un constat bloquant reste
   ouvert, ou que la révision lue est inconnue ou n'a pas été comparée à la
   production, la référence reste en brouillon ; un
   écart entre le code et une fiche va en `## Questions métier`, jamais
   tranché par l'agent. La relecture métier seule ne suffit pas : lors du
   premier essai, elle avait validé une période et des opérations comptées
   fausses.
5. **Faire signer** : la relecture signée de « Référence vérifiée » est
   ajoutée par le propriétaire de la règle ou sur sa décision écrite, jamais
   par l'agent seul, et cite le rapport de l'étape 4 dans sa preuve ; la
   fiche passe alors en `active`.
6. **Lancer la campagne** sur cette référence.

### Rapatrier une référence hébergée ailleurs

1. **Recréer** la référence dans le projet, nommée selon « Nommage et
   rangement », avec la même règle et ses signatures, en brouillon
   (`draft`), plus une ligne d'historique qui cite l'ancienne. Elle ne passe
   `active` qu'après les étapes 4 et 5 d'« Extraire une règle du code »,
   faites sur le code de ce projet : une signature de l'ancienne ne se
   reprend que si elle cite déjà un rapport de vérification qui porte sur
   ce code, à une révision nommée, et que le propriétaire confirme qu'elle
   vaut pour cette copie.
2. **Relier en local** : chaque fiche du projet remplace le lien
   `feature://<autre-dépôt>/…` par `feature://reference/<id>`.
3. **Recenser les autres projets** qui visent l'ancienne : demander la liste
   aux mainteneurs du dépôt d'origine et chercher son lien dans chaque projet
   connu. Chacun la rapatrie à son tour ou garde un lien vers une référence
   qui reste valable ; la décision est consignée dans le fichier de
   pilotage. Un `check-links` strict d'un projet oublié bloquerait dès le
   retrait (`retired`).
4. **Retirer l'ancienne**, seulement quand plus aucun projet recensé ne la
   vise, dans son dépôt d'origine : `status: deprecated` et un renvoi d'une
   phrase vers la nouvelle. Ce dépôt reste écrit par ses mainteneurs, jamais
   automatiquement. Une référence `deprecated` sort de l'inventaire des
   copies : ses signatures ne font plus doublon.
5. **Contrôler** : `aic.sh knowledge check-links` signale `retired` chaque
   fiche qui vise encore l'ancienne (dès que le dépôt d'origine est indiqué
   sur le poste, « Plusieurs dépôts »).

## Cycle d'une proposition

1. Cadrage : la fiche qui veut changer une règle porte `knowledge_proposes` vers
   la référence, décrit le changement voulu et cite `aic.sh knowledge impacts
   <lien>`. La référence ne change pas.
2. Livraison (`feature-done`) : la référence est mise à jour dans le même
   changement (texte de la règle et ligne de relecture), ou par la fiche qui la
   porte si elle vit ailleurs ; une règle du hub est republiée.
3. Le lien de la fiche livrée passe de `knowledge_proposes` à
   `knowledge_applies`. Une proposition abandonnée retire son lien.

Une référence nouvelle, proposée faute de référence existante (« Agents et
routines automatiques », étape 4), suit le même cycle : à sa validation, le
texte local de la règle est remplacé par un renvoi et le lien passe en
`knowledge_applies`.

Une proposition livrée sans mise à jour de la référence laisse deux vérités :
c'est un constat de revue, pas une option.

## Constats de revue

Les modules de revue (`.ai/review/business.md`, `.ai/review/documentation.md`)
relèvent comme constat :

- une règle recopiée dans une fiche ou dans le code alors qu'une référence
  existe (au lieu d'un renvoi et de `knowledge_applies`) ;
- une règle changée sans `knowledge_proposes` vers sa référence ;
- une proposition livrée sans mise à jour de la référence (« Cycle d'une
  proposition ») ;
- une divergence entre une copie et sa référence tranchée par un agent ;
- un lien signalé par `aic.sh knowledge check-links`.

## Plusieurs dépôts

La référence vit souvent dans un autre dépôt que la fiche qui l'applique. Le
lien s'écrit `feature://<dépôt>/<scope>/<id>`, où `<dépôt>` est le nom court
du dépôt de la référence. Chercher la référence dans ce dépôt avec l'outil
documentaire dont dispose le projet (checkout local, base documentaire) ; ne
jamais écrire dans l'autre dépôt depuis la tâche courante : une proposition de
changement y passe par une fiche de ce dépôt.

Pour vérifier ces liens, chaque poste indique où sont les dépôts voisins, dans
`.ai/neighbors.local` : ce fichier n'est pas versionné, les chemins dépendent
du poste.

```text
# .ai/neighbors.local — une ligne « nom=chemin » (nom du lien, checkout local)
autre-depot=../autre-depot
```

- Chemin relatif à la racine du dépôt, absolu ou `~/`, sans guillemets. La
  variable `AI_CONTEXT_NEIGHBOR_REPOS` (`nom=chemin;nom=chemin`) prime sur le
  fichier, en intégration continue par exemple. Toute autre forme ou un nom en
  double arrête `check-links` et `impacts` en erreur.
- La configuration partagée ne garde que `knowledge.links_strict` et
  `knowledge.copies_strict` ; une clé `neighbor_repos` qui y resterait est
  refusée.
- Un dépôt indiqué et présent est lu en lecture seule : `check-links` y
  vérifie la fiche citée (absente, retirée, brouillon appliqué, type) et
  `impacts` liste aussi les livrables de ce dépôt qui citent la même fiche,
  étiquetés par son nom.
- Un dépôt indiqué mais absent du poste est signalé (`neighbor_unavailable`),
  un dépôt sans chemin reste `external`. En mode strict, un lien non vérifiable
  bloque : indiquer le chemin de chaque dépôt cité et en avoir une copie sur le
  poste qui lance le contrôle. Hors mode strict, il est informatif.
- `check-links --gate` (Phase 1 de la gate) est informatif, sauf si
  `knowledge.links_strict: true` : il se comporte alors comme `--strict`.
- Un worktree ou un clone neuf n'a pas le fichier : le recopier ou poser la
  variable. Hors Git (TFVC), l'exclure du contrôle de source.

## Retrouver les copies d'une référence

Une copie sans lien est invisible pour `check-links`. Pour la retrouver, le
propriétaire de la référence (fiche `reference` ou `contract`, ou règle du hub)
déclare ses signatures, deux listes du frontmatter :

```yaml
copy_terms:      # repérage : un seul terme dans le corps d'une fiche suffit à la proposer
  - NB_MOD_BENEF
  - bénéficiaire modifiable
copy_values:     # fidélité : une copie fidèle les porte toutes
  - 48 h
  - 2 changements
```

- Une valeur par ligne `  - texte`, sans guillemets ; la forme en ligne
  `[a, b]`, une clé en double ou une liste vide sont refusées. Chaque valeur a
  de 3 à 80 caractères : lettres latines (accentuées de `À` à `ÿ`, plus `Œ`,
  `œ` et `Ÿ`), chiffres, espace et `' . , % / ( ) + _ -`, en commençant par
  une lettre ou un chiffre ; tout autre caractère (`€`, apostrophe
  typographique `’`, emoji) est refusé.
- La recherche porte sur le texte exact, dans le corps des fiches (jamais le
  frontmatter), passage par passage : lignes consécutives non vides, chaque
  ligne de tableau, élément de liste ou titre ouvrant un nouveau passage ; les
  retours à la ligne et blancs répétés comptent pour une espace. La casse
  n'est ignorée que pour les lettres sans accent : déclarer chaque variante
  accentuée utile. Une valeur `copy_values` n'est trouvée que délimitée : ni
  précédée ni suivie d'une lettre (accents compris), d'un chiffre ou d'un `_`
  collé à elle, même quand elle finit par une ponctuation, et un nombre ne se
  prolonge pas par `.` ou `,` suivi d'un chiffre (« 48 h » n'est ni dans
  « 148 h », ni dans « 48 heures », ni dans « 0,48 h » ; « version 2. » n'est
  pas dans « version 2.1 »). Hors ASCII, tout caractère compte comme lettre
  (« 48 h » n'est pas dans « 48 h中 »), sauf ces bornes : espace insécable et
  espace fine insécable, guillemets « », apostrophes et guillemets ‘ ’ “ ”,
  tirets – —, points de suspension …. Un symbole hors de cette liste (×, °,
  €) collé à la valeur la fait classer divergente : le doute coûte un examen,
  jamais une reprise à tort.
- Choisir les termes et les valeurs tels qu'ils sont écrits dans les copies,
  pas seulement dans la référence : un terme absent des copies ne les trouve
  pas, une valeur absente d'une copie fidèle la fera classer divergente.

`bash .ai/scripts/aic.sh knowledge copies <référence> [--json]` liste, en
lecture seule, les fiches du dépôt courant dont le corps porte un terme, avec
pour chacune les passages, les termes et valeurs trouvés et manquants.
`<référence>` est `feature://<scope>/<id>`, `feature://<dépôt>/<scope>/<id>`
(dépôt voisin indiqué dans `.ai/neighbors.local`, lu sans y écrire) ou une
règle du hub de type `business_rule` ; une copie locale du hub
(`canonical_ref`) est refusée : lancer la commande sur sa source. Sont
exclues, et listées à part avec leur motif : la référence elle-même, les
fiches déjà liées à elle (quelle que soit la relation) et les fiches closes
(`deprecated`, `archived`) ; une fiche `done` reste inventoriée.
Le résultat est une liste de candidates, pas un verdict : chaque passage reste
à classer copie fidèle, divergence ou règle propre, selon « Campagne de
reprise d'une famille ».

## Reprise des fiches existantes

La reprise est opportuniste : à chaque passage sur une surface (création,
mise à jour, audit d'une fiche qui recopie une règle). Pour reprendre d'un coup
les copies d'une référence qui déclare ses signatures, conduire une campagne
(« Campagne de reprise d'une famille »).
Les copies d'une référence qui déclare ses signatures se retrouvent par
`aic.sh knowledge copies` (« Retrouver les copies d'une référence »).

| Constat | Geste |
|---|---|
| Copie identique à la référence | Remplacer le texte par un renvoi d'une phrase et le lien `knowledge_applies` |
| Copie qui diverge de la référence | Ne jamais trancher ; laisser la copie, l'inscrire dans le fichier de pilotage de la famille |
| Référence absente, règle partagée | Proposer une référence (fiche `reference` ou règle du hub) dans le fichier de pilotage |

Fichier de pilotage : `.docs/pilots/<AAAA-MM-JJ>-reprise-<famille>.md`, une
famille par ensemble de règles (exemple : `reprise-eligibilite`), copié du
gabarit `.docs/pilots/0000-template-reprise.md`. Chaque divergence y porte la fiche, la référence,
les deux formulations, la différence de comportement constatée dans le code
s'il y en a une, et la question métier à poser, rédigée pour un décideur non
technique. Consigner le temps humain passé à chaque décision : c'est la mesure
du coût réel de la reprise.

## Campagne de reprise d'une famille

Une campagne reprend en une fois les copies d'une référence qui déclare ses
signatures. Un agent la conduit, en session ou en routine ; un humain relit
son delta avant tout commit.

1. **Préparer.** Copier le gabarit du fichier de pilotage (« Reprise des
   fiches existantes »). Vérifier les signatures sur deux ou trois copies
   connues : une valeur `copy_values` doit figurer, telle qu'elle y est
   écrite, dans toute copie fidèle. Une valeur que la référence détaille mais
   qu'une copie fidèle peut taire (un décompte comme « 3 critères ») ferait
   classer divergente une copie fidèle : la retirer, ou l'écrire comme les
   copies l'écrivent.
2. **Inventorier** : `aic.sh knowledge copies <référence> --json`.
3. **Classer chaque passage candidat**, un par un : une fiche qui porte une
   copie porte souvent, à côté, des règles qui lui sont propres.
   - Copie fidèle : même règle, mêmes seuils, durées, dates et exceptions.
   - Divergence : même règle, mais un élément diffère ou manque.
   - Faux positif : le terme désigne autre chose (une colonne exportée, une
     règle voisine).

   Chaque classement va au tableau « Classement des candidates » du fichier de
   pilotage.
4. **Contrôler chaque copie jugée fidèle.** Délimiter la plage exacte de la
   copie en passages entiers (une copie peut tenir dans une phrase puis une
   ligne de tableau) et lancer
   `aic.sh knowledge copies <référence> --check <fiche>:<début>-<fin>`
   (`<fiche>` : chemin depuis la racine du dépôt ; `<fiche>:<ligne>` pour un
   passage d'une ligne). Les valeurs sont cherchées passage par passage, puis
   réunies sur la plage.
   - Code 0, `fidèle` : toutes les valeurs déclarées sont dans la plage.
   - Code 2, `divergente` : une valeur manque ; la copie est une divergence,
     quel que soit le jugement de l'agent.
   - Code 1 : erreur (plage qui coupe un passage, fiche exclue ou inconnue,
     référence sans `copy_values`) ; ne rien écrire.
5. **Écrire, seulement après un code 0, et seulement ceci dans la fiche :**
   - la plage contrôlée, et elle seule, remplacée par la phrase « Applique la
     règle <titre de la référence>, voir le lien. » ;
   - la référence ajoutée à `external_refs.knowledge_applies` (forme de
     « Relier une feature à une règle »), une seule fois par fiche.

   Rien d'autre : ni statut, ni avancement, ni mots-clés, ni autre passage,
   même sur une fiche `done`. Tracer ensuite la reprise au tableau « Copies
   fidèles reprises » : fiche, plage, référence, texte avant, renvoi après,
   code du contrôle.
6. **Divergence** : la fiche reste intacte ; l'inscrire aux tableaux
   « Divergences » et « Questions métier ». L'agent ne tranche jamais.
7. **Faux positif** : la fiche reste intacte ; le classement suffit. Pour
   qu'il ne soit plus signalé, un humain, ou l'agent avec son accord, déclare
   sur la fiche `external_refs.knowledge_not_copy: [<référence>]` (« Copies
   restantes »).
8. **Dépôt voisin** : une référence d'un dépôt voisin se lit sans y écrire ;
   seules les fiches du dépôt courant sont reprises.
9. **Clore** : relancer `copies`. Les fiches reprises n'y figurent plus, ou
   sont exclues `linked` si un terme subsiste hors de la plage ; restent les
   divergences en attente et les faux positifs. `check-links --copies` ne
   signale plus que ces divergences et les faux positifs non déclarés.

## Copies restantes

Une copie sans lien reste visible tant qu'elle n'est pas traitée :
`aic.sh knowledge check-links --copies` ajoute aux problèmes de liens une
ligne `unlinked_copy` par candidate de l'inventaire de chaque référence
signée (`copy_terms`) du dépôt courant, des dépôts voisins indiqués sur le
poste et du hub, avec ses passages (`l.<début>-<fin>`).

- Trois issues pour une copie signalée : la reprendre (campagne), la lier
  (`knowledge_applies` ou `knowledge_proposes`), ou déclarer qu'elle n'en est
  pas une.
- Exception « pas une copie » : `external_refs.knowledge_not_copy`, même forme
  que `knowledge_applies`, posée sur la fiche repérée à tort. La fiche sort de
  l'inventaire de cette référence (motif `not_copy`) et du contrôle ;
  `--check` la refuse. Ce n'est pas une règle appliquée : ni le plan, ni le
  statut, ni la recherche ne la citent. L'exception vaut pour toute la fiche :
  la déclarer seulement quand aucun passage n'est une copie.
- Une référence dont l'inventaire échoue (signatures refusées) donne une ligne
  `copies_unavailable` avec le motif : la corriger, sinon ses copies ne sont
  pas contrôlées.
- Les références d'un dépôt voisin non indiqué sur le poste, ou indiqué mais
  illisible, ne sont pas lues : aucune ligne de copie, rien ne bloque, et leurs
  copies ne sont pas contrôlées. Un voisin illisible reste signalé
  `neighbor_unavailable` dès qu'une fiche le cite. Un dépôt indiqué sous
  plusieurs noms n'est lu qu'une fois, sous le premier.
- Sans `--copies`, la sortie de `check-links` est inchangée. En gate
  (`--gate --copies`), les copies restent informatives sauf si
  `knowledge.copies_strict: true` ; `knowledge.links_strict` ne règle que les
  liens. `--strict --copies` rend 1 dès qu'un problème, lien ou copie,
  subsiste.

## Retrouver

| Question | Commande |
|---|---|
| Quelle règle s'applique ? | `aic.sh knowledge search <termes>` (la règle applicable vient en tête ; brouillon, obsolète et copie sont étiquetés non applicables ; une règle retirée n'est jamais proposée) |
| Que livre cette évolution ? | `features-search.sh -- <termes>` (inchangé) |
| Quels livrables sont impactés si la règle change ? | `aic.sh knowledge impacts <règle>` ou `<feature://...>` pour une règle portée par une fiche (calculé depuis les liens, rien à maintenir) |
| Liens douteux ? | `aic.sh knowledge check-links [--strict]` |
| Copies restantes sans lien ? | `aic.sh knowledge check-links --copies` |
| Où cette règle est-elle recopiée sans lien ? | `aic.sh knowledge copies <référence>` (signatures déclarées sur la référence, voir « Retrouver les copies d'une référence ») |
| Cette copie peut-elle devenir un renvoi ? | `aic.sh knowledge copies <référence> --check <fiche>:<début>-<fin>` (code 0 seulement ; voir « Campagne de reprise d'une famille ») |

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
