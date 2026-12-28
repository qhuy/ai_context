# Règles métier : reprendre les copies

> Annexe de `.ai/workflows/business-knowledge.md`, à ouvrir pour retrouver et reprendre les copies d'une règle dans les fiches existantes.
> Une section citée « … » et absente d'ici est dans le tableau « Où lire la
> suite » de ce guide.

## Retrouver les copies d'une référence

Une copie sans lien est invisible pour `check-links`. Pour la retrouver, le
propriétaire de la référence (fiche `reference` ou `contract`, ou règle héritée du hub)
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
- Choisir les termes tels qu'ils sont écrits dans les copies, pas seulement
  dans la référence : un terme absent des copies ne les trouve pas. Pour les
  valeurs, c'est l'inverse : la valeur du code, écrite comme la référence la
  note, jamais comme les copies. Une copie qui l'écrit autrement ou la tait
  sort « divergente » : elle est examinée, pas jugée fausse.

`bash .ai/scripts/aic.sh knowledge copies <référence> [--json]` liste, en
lecture seule, les fiches du dépôt courant dont le corps porte un terme, avec
pour chacune les passages, les termes et valeurs trouvés et manquants.
`<référence>` est `feature://<scope>/<id>`, `feature://<dépôt>/<scope>/<id>`
(dépôt voisin indiqué dans `.ai/neighbors.local`, lu sans y écrire) ou une
règle héritée du hub de type `business_rule` ; une copie locale du hub
(`canonical_ref`) est refusée : lancer la commande sur sa source. Sont
exclues, et listées à part avec leur motif : la référence elle-même, les
fiches déjà liées à elle (quelle que soit la relation), les fiches liées à
une autre part de la même règle (`knowledge_parts`, « Créer la référence
d'un projet » ; motif `part`) et les fiches closes (`deprecated`,
`archived`) ; une fiche `done` reste inventoriée. Une part n'est reconnue
que si les parts se nomment depuis une fiche `reference` ou `contract` :
sans `knowledge_parts` sur l'une d'elles, l'inventaire est inchangé.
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
| Copie conforme au code (identique à la référence) | Remplacer le texte par un renvoi d'une phrase et le lien `knowledge_applies` |
| Copie de même sens que la référence, écrite autrement (valeur notée différemment, ou tue sans rien affirmer de contraire) | Poser le lien `knowledge_applies` sans retoucher le texte |
| Copie qui contredit le code | Remplacer aussi par le renvoi, qui cite l'écart, et le lien ; consigner avant l'ancien texte et les lignes de code (`fichier:ligne`) ; aucune question métier préalable |
| Référence qui contredit le code | La corriger d'après le code ; un nouveau rapport de vérification scellé est exigé avant toute autre reprise sur elle |
| Code qui ne permet pas de trancher (illisible, chemins contradictoires, production différente de la révision lue) | Seul cas ouvert : laisser la copie, consigner l'écart en incohérence ouverte et au fichier de pilotage, poursuivre |
| Référence absente | Proposer une référence dans le fichier de pilotage : fiche `reference` du dépôt dont le code porte la règle |

Pendant la reprise, la vérité vient du code, pas de la référence ni du
métier (décision du 2026-11-29). Aucune question n'arrête une reprise
automatique : chaque écart est consigné, et la question qu'il soulève est
posée à qui consulte la fiche ou la référence.

Fichier de pilotage : `.docs/pilots/<AAAA-MM-JJ>-reprise-<famille>.md`, une
famille par ensemble de règles (exemple : `reprise-eligibilite`), copié du
gabarit `.docs/pilots/0000-template-reprise.md`. Ce registre porte, pour
chaque copie contredite par le code, la fiche, la plage, le texte exact
d'avant, les lignes de code qui font foi et l'écart inscrit dans la
référence ; pour chaque cas que le code ne permet pas de trancher, les deux
formulations, la raison et la question, rédigée pour un décideur non
technique. Consigner le temps humain passé à chaque réponse : c'est la mesure
du coût réel de la reprise.

## Campagne de reprise d'une famille

Une campagne reprend en une fois les copies d'une référence qui déclare ses
signatures. Un agent la conduit, en session ou en routine ; un humain relit
son delta avant tout commit.

1. **Préparer.** Copier le gabarit du fichier de pilotage (« Reprise des
   fiches existantes »). La référence doit être vérifiée contre le code pour
   son contenu actuel : c'est ce qui permet de remplacer une copie, même
   divergente. `copies --check` (étape 4) le contrôle lui-même, pour une
   fiche du dépôt courant ou d'un dépôt voisin
   indiqué dans `.ai/neighbors.local`, relue par le métier (signature) ou
   publiée non relue avec une relecture croisée valide (« Référence non relue
   et incohérences ouvertes »), rapport de vérification scellé par
   l'empreinte, sans aucun problème de relecture
   (mêmes règles que `knowledge check-links --reviews`, appliquées dans le
   dépôt de la référence), au statut `active` ou `done`. La campagne ne part jamais d'une
   règle héritée du hub : `copies --check` la refuse toujours (code 3,
   motif `hub_rule_to_migrate`), même publiée et vérifiée. Sa migration n'a
   pas de procédure : la campagne de cette famille s'arrête et demande à
   l'utilisateur. Un brouillon ou une règle prévue n'est jamais applicable. Vérifier les signatures sur deux ou trois copies
   connues : les termes `copy_terms` doivent les retrouver. Les valeurs
   `copy_values` sont celles du code, écrites comme la référence les note
   (décision du 2026-12-02) : ne jamais en retirer une, ni la réécrire comme
   les copies, parce qu'une copie fidèle l'écrit autrement ou la tait (un
   décompte comme « 3 critères »). Cette copie sortira « divergente » à
   l'étape 4 et son sens sera comparé à celui de la référence à l'étape 6.
2. **Inventorier** : `aic.sh knowledge copies <référence> --json`.
3. **Classer chaque passage candidat**, un par un : une fiche qui porte une
   copie porte souvent, à côté, des règles qui lui sont propres.
   - Copie fidèle : même règle, mêmes seuils, durées, dates et exceptions.
   - Divergence : même règle, mais un élément diffère ou manque ; elle se
     juge contre le code (étape 6).
   - Faux positif : le terme désigne autre chose (une colonne exportée, une
     règle voisine).

   Chaque classement va au tableau « Classement des candidates » du fichier de
   pilotage.
4. **Contrôler chaque copie, fidèle ou divergente.** Délimiter la plage exacte de la
   copie en passages entiers (une copie peut tenir dans une phrase puis une
   ligne de tableau) et lancer
   `aic.sh knowledge copies <référence> --check <fiche>:<début>-<fin>`
   (`<fiche>` : chemin depuis la racine du dépôt ; `<fiche>:<ligne>` pour un
   passage d'une ligne). Les valeurs sont cherchées passage par passage, puis
   réunies sur la plage.
   - Code 0, `fidèle` : toutes les valeurs déclarées sont dans la plage.
   - Code 2, `divergente` : une valeur manque dans la plage, parce que la
     copie l'écrit autrement, la tait ou dit autre chose. Le contrôle compare
     des écritures, pas le sens : la copie n'est jamais remplacée comme une
     copie fidèle (étape 5), et son sens reste à comparer à celui de la
     référence (étape 6). Ce n'est ni une erreur, ni la preuve d'une copie
     fausse.
   - Code 3 : référence non vérifiée contre le code (étape 1), quel que soit
     le verdict ; `next` vaut `vérifier la référence` et le champ
     `reference_verification` dit pourquoi. Ne rien écrire : vérifier
     d'abord la référence, puis relancer le contrôle. Pour une règle héritée
     du hub, `next` vaut `s'arrêter et demander` : aucune vérification ne la
     débloque, et sa migration n'a pas de procédure ; demander à
     l'utilisateur.
   - Code 1 : erreur (plage qui coupe un passage, fiche exclue ou inconnue,
     référence sans `copy_values`, vérification de la référence impossible) ;
     ne rien écrire.

   Avec `--json`, le champ `before` rend le texte exact de la plage, à
   recopier tel quel au registre, `reference_verification` l'état de la
   référence (`type` `local`, `neighbor` ou `hub`, `verified`, `problems`), et
   `next` la suite (`confirmer puis remplacer` : le contrôle ne
   voit que les valeurs déclarées, l'agent confirme d'abord qu'aucune condition
   ni exception ne diffère ; `comparer au code` ; `vérifier la référence` ; ou
   `s'arrêter et demander` pour une règle héritée du hub).
5. **Copie fidèle : écrire, seulement après un code 0, et seulement ceci dans la fiche :**
   - la plage contrôlée, et elle seule, remplacée par la phrase « Applique la
     règle <titre de la référence>, voir le lien. » ;
   - la référence ajoutée à `external_refs.knowledge_applies` (forme de
     « Relier une feature à une règle »), une seule fois par fiche.

   Rien d'autre : ni statut, ni avancement, ni mots-clés, ni autre passage,
   même sur une fiche `done`. Tracer ensuite la reprise au tableau « Copies
   fidèles reprises » : fiche, plage, référence, texte avant, renvoi après,
   code du contrôle.
6. **Divergence (code 2)** : comparer la copie au code cité par la
   référence et son rapport ; le code fait foi.
   - **Même sens, autre écriture** : à constater d'abord, en comparant la
     copie à la référence. La copie dit la même chose ; seule l'écriture
     d'une valeur diffère (`2000` pour `2 000`), ou la copie tait une valeur
     sans rien affirmer de contraire. La référence est ajoutée à
     `external_refs.knowledge_applies`, comme à l'étape 5, et le texte de la
     fiche reste tel quel : la copie est liée sans retouche. Tracer au
     tableau « Classement des candidates » : classement `fidèle`, contrôle
     `code 2`, suite « liée sans retouche ». Lier plutôt que remplacer : une
     copie qui porte une documentation propre à sa fiche (tableau d'erreurs,
     exemple, détail d'implémentation) reçoit de même le lien seul.
   - **Le code contredit la copie** : sans question préalable, consigner
     d'abord au tableau « Copies contredites par le code » du fichier de
     pilotage le texte exact d'avant (`before`, dans un bloc délimité repéré
     par l'ID, jamais dans une cellule) et les lignes de code qui
     font foi (`fichier:ligne`), et ajouter à `## Copies remplacées` de
     la référence une ligne `R<n>` avec la question de consultation ; puis écrire, et seulement ceci : la plage remplacée par
     « Applique la règle <titre de la référence>, voir le lien. L'ancien
     texte de cette fiche contredisait le code : écart <ID> de la
     référence. », et la référence ajoutée à
     `external_refs.knowledge_applies`, comme à l'étape 5.
   - **Le code contredit la référence** : corriger la référence d'après le
     code ; son empreinte change, le rapport précédent ne vaut plus. Un
     nouveau rapport de vérification scellé, d'un autre modèle que celui qui
     corrige, est exigé avant toute autre reprise sur cette référence ; une
     routine le produit elle-même, sans attendre un humain. Tracer la
     correction au tableau « Références corrigées d'après le code ».
   - **Le code ne permet pas de trancher** (code illisible, chemins
     contradictoires, production différente de la révision lue) : seul cas
     ouvert. La fiche reste intacte ; inscrire l'écart au tableau « Cas que
     le code ne permet pas de trancher » et dans `## Incohérences ouvertes`
     de la référence (nature `copie`), puis passer à la copie suivante.

   Aucune de ces issues n'arrête la campagne : la question est posée à qui
   consulte la fiche ou la référence, pas à un humain avant la reprise.
7. **Faux positif** : la fiche reste intacte ; le classement suffit. Pour
   qu'il ne soit plus signalé, un humain, ou l'agent avec son accord, déclare
   sur la fiche `external_refs.knowledge_not_copy: [<référence>]` (« Copies
   restantes »).
8. **Dépôt voisin** : une référence d'un dépôt voisin se lit sans y écrire ;
   seules les fiches du dépôt courant sont reprises. Sa vérification se lit
   dans le dépôt voisin (étape 1) : un rapport périmé ou absent y donne le
   code 3.
9. **Clore** : relancer `copies`. Les fiches reprises n'y figurent plus, ou
   sont exclues `linked` si un terme subsiste hors de la plage ; restent les
   cas que le code ne permet pas de trancher et les faux positifs.
   `check-links --copies` ne signale plus que ces cas et les faux positifs
   non déclarés ;
   `check-links --reviews` confirme que la référence a une relecture métier
   ou une relecture croisée valide.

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
