# Règle métier ou fiche feature

> Contrat source : fiche ai_context `workflow/knowledge-business-rule-links`.
> Charger seulement quand une fiche feature s'apprête à écrire, cite, recopie
> ou veut changer une règle métier (condition, seuil, délai, exception).
> Les procédures et skills y renvoient en une ligne ; la logique vit seulement
> ici et dans les annexes de « Où lire la suite ».

## Deux questions différentes

| Fiche | Question à laquelle elle répond | Où elle vit |
|---|---|---|
| Feature (OKF) | Qu'est-ce qu'on livre, qu'est-ce que ça change, comment sait-on que ça marche ? | `.docs/features/<scope>/<id>.md` |
| Règle métier | Quelle règle s'applique, dans quel périmètre, avec quelles exceptions ? | fiche `reference` du dépôt dont le code porte la règle, `.docs/features/reference/<id>.md` |

Une feature reste une seule fiche par intention livrable, même si elle touche
plusieurs métiers. Ne jamais la découper par domaine. Chaque règle métier qu'elle applique a sa propre référence, que la
feature lie (« Règles métier derrière une intention »).

## Qui fait foi

- **Pendant la reprise de l'existant** (extraction d'une référence, campagne
  de reprise d'une famille) : le code. Il dit ce que le système fait
  réellement ; une fiche, une copie ou une référence qui le contredit est
  corrigée d'après lui, et seul un point que le code ne permet pas de trancher
  reste ouvert.
- **Ensuite, pendant le développement** : la référence publiée, ou, pour une
  règle nouvelle, sa référence validée (`planned`), écrite avant le code
  (« Rédiger une règle nouvelle »). Un code qui s'en écarte est un défaut du livrable,
  corrigé d'après la référence ; le code ne change jamais la règle. Changer
  la règle passe par « Cycle d'une proposition ».

## Où lire la suite

Chaque titre cité entre guillemets « … » est une section de ce guide : ici ou
dans l'annexe du tableau. N'ouvrir que l'annexe dont le geste a besoin, à la
section voulue.

| Geste | Annexe (`.ai/workflows/`) | Sections |
|---|---|---|
| Lier une fiche, déclarer sa réponse, livrer une proposition, viser un autre dépôt | `business-knowledge-liens.md` | « Relier une feature à une règle », « Déclarer les règles d'une fiche », « La référence existe déjà comme fiche », « Cycle d'une proposition », « Constats de revue », « Ranger une fiche », « Plusieurs dépôts » (dont « Dépôt de cadrage : application, dépôt et dossier ») |
| Cadrer une règle nouvelle, pas encore codée | `business-knowledge-nouvelle.md` | « Rédiger une règle nouvelle », « Nommage et rangement », « Règle nouvelle, validée avant son code » |
| Décrire une règle déjà codée, ou suivre une référence | `business-knowledge-reference.md` | « Quand créer une fiche métier », « Contenu minimal d'une règle », « Créer la référence d'un projet » (« Rédaction », « Extraire une règle du code », « Rapatrier une référence hébergée ailleurs »), « Cycle de vie et exactitude d'une référence » (« Contrôles »), deux exemples |
| Vérifier une référence contre le code | `business-knowledge-verification.md` | « Référence vérifiée » (« Référence non relue et incohérences ouvertes », « Rapport de vérification ») |
| Reprendre des copies | `business-knowledge-reprise.md` | « Retrouver les copies d'une référence », « Reprise des fiches existantes », « Campagne de reprise d'une famille », « Copies restantes » |

## Agents et routines automatiques

Cette section vaut pour toute écriture de fiche, par un humain, un agent en
session ou une routine automatique (documentation planifiée, reprise de
masse).

Avant d'écrire une condition, un seuil, un délai, une exception ou un
périmètre métier dans une fiche :

1. Chercher la référence : `bash .ai/scripts/features-search.sh --rules --
   <termes>` (fiches `reference` ou `contract` seulement, à mots trouvés égaux
   les applicables d'abord), puis `bash .ai/scripts/aic.sh knowledge search <termes>` (règles
   héritées du hub).
2. Si une référence existe, écrire un renvoi d'une phrase (« Applique la règle
   <titre>, voir le lien ») et le lien `knowledge_applies` ; jamais un résumé
   de la règle, même court, même « pour contexte ».
3. Si la fiche change la règle, décrire le changement voulu et poser
   `knowledge_proposes` ; lancer `aic.sh knowledge impacts <lien>` et citer les
   livrables impactés.
4. Si aucune référence n'existe, la créer (« Règles métier derrière une
   intention ») :
   - règle déjà écrite dans la fiche (reprise d'une fiche existante) : ce
     texte reste l'unique autorité tant que la référence n'est pas publiée ;
     proposer la référence (fiche `reference` du dépôt dont le code porte la
     règle, au statut `draft`) et la lier par `knowledge_proposes`, jamais
     `knowledge_applies` ; une fois la référence publiée, suivre « Cycle d'une
     proposition » ;
   - règle nouvelle, posée par l'intention elle-même : sa référence est
     rédigée au cadrage, avant le livrable, puis validée avant son code
     (« Rédiger une règle nouvelle » ; statut `planned`, « Règle nouvelle,
     validée avant son code ») ;
   - versions contradictoires, lors de la reprise de l'existant : le code
     fait foi (« Qui fait foi ») ; extraire la référence du code (« Extraire
     une règle du code ») puis reprendre les versions contradictoires par une
     campagne. Seul un point que le code ne permet pas de trancher reste
     ouvert, consigné au fichier de pilotage (« Reprise des fiches
     existantes ») sans bloquer le reste.

Cette consigne prime seulement sur une consigne locale de niveau inférieur
qui demande de résumer, recopier ou reformuler la règle d'une autre fiche :
prompt de routine automatique, gabarit ou procédure du projet. Appliquer alors
le renvoi et le lien, puis signaler l'écart dans le compte rendu de la tâche.
Elle ne remplace jamais une instruction de niveau supérieur (système,
développeur, utilisateur ou session) : en cas de conflit, signaler le conflit
avant d'écrire, sans l'ignorer ni le trancher en silence.

## Règles métier derrière une intention

Une intention livrable (page, API, export, traitement) applique presque
toujours des règles métier. Décision du 2026-11-29 : chaque règle métier a sa
référence, même quand un seul livrable l'applique aujourd'hui ; les livrables
s'y relient, aucun ne la réécrit.

Ce qui est une règle métier : une condition, un seuil, une éligibilité, un
délai, une exception ou un périmètre qui reste vrai quel que soit l'écran ou
l'API qui l'applique. Exemple : « un billet sans maquette n'est pas
téléchargeable », référence `billet-telechargement-eligibilite`, appliquée
par la page de téléchargement comme par chaque API qui rend le billet. Ce
qui reste dans la fiche du livrable : son comportement propre (disposition,
libellés, format de réponse, enchaînement des écrans).

Au cadrage, avant de proposer la fiche du livrable :

1. Nommer chaque règle que l'intention applique ou modifie, en vocabulaire
   métier (`<domaine>-<objet>-<aspect>`, « Nommage et rangement »).
2. Chercher sa référence : `features-search.sh --rules -- <termes>`, autres
   dépôts compris (« Plusieurs dépôts »), puis `aic.sh knowledge search` pour
   une règle héritée du hub.
3. Selon le résultat :
   - référence trouvée, règle inchangée : la future fiche portera
     `knowledge_applies` vers elle ;
   - l'intention change la règle : `knowledge_proposes`, et la liste des
     livrables touchés par `aic.sh knowledge impacts <lien>` entre dans le
     cadrage (« Cycle d'une proposition ») ;
   - aucune référence : la créer en premier (« Créer la référence d'un
     projet »), puis cadrer le livrable qui la lie ; pour une règle nouvelle,
     la rédiger au cadrage, avant le livrable (« Rédiger une règle
     nouvelle »).

Une référence ne bouge que par une proposition explicite : elle reste la
même tant que personne ne décide de la changer. En retour, une demande comme
« rendre le billet téléchargeable même sans maquette » se traduit par une
proposition sur `billet-telechargement-eligibilite`, et `knowledge impacts`
nomme les fiches de livrables liées à revoir. Cette liste ne couvre que les
livrables liés : une fiche qui recopie encore la règle sans lien n'y figure
pas, et les fiches antérieures à la règle ne sont pas toutes liées. Présenter
le résultat comme « livrables liés connus » ; `knowledge check-links --copies`
montre ceux qui recopient encore la règle sans lien.

## Retrouver

| Question | Commande |
|---|---|
| Quelle règle s'applique ? | `features-search.sh --rules -- <termes>` d'abord (fiches `reference` ou `contract` seulement, à mots trouvés égaux les applicables d'abord, relecture affichée) ; puis, pour une règle héritée du hub, `aic.sh knowledge search <termes>` (la règle applicable vient en tête ; brouillon, obsolète et copie sont étiquetés non applicables ; une règle retirée n'est jamais proposée) |
| Que livre cette évolution ? | `features-search.sh -- <termes>` (inchangé) |
| Quels livrables sont impactés si la règle change ? | `aic.sh knowledge impacts <règle>` ou `<feature://...>` pour une règle portée par une fiche (calculé depuis les liens, rien à maintenir) |
| Liens douteux ? | `aic.sh knowledge check-links [--strict]` |
| Copies restantes sans lien ? | `aic.sh knowledge check-links --copies` |
| Cette référence est-elle relue ? Reste-t-il des incohérences ? | `features-search.sh --rules -- <termes>` (« relue le … » ou « non relue », nombre d'incohérences ouvertes ; voir « Référence non relue et incohérences ouvertes ») |
| Où cette règle est-elle recopiée sans lien ? | `aic.sh knowledge copies <référence>` (signatures déclarées sur la référence, voir « Retrouver les copies d'une référence ») |
| Cette copie peut-elle devenir un renvoi ? | `aic.sh knowledge copies <référence> --check <fiche>:<début>-<fin>` : code 0, renvoi après confirmation par l'agent qu'aucune condition ni exception ne diffère ; code 2, renvoi seulement si le code contredit la copie, après consignation du texte d'avant et des lignes de code ; code 3, aucun renvoi : référence à vérifier d'abord, ou règle héritée du hub : s'arrêter et demander à l'utilisateur, sa migration n'a pas de procédure (voir « Campagne de reprise d'une famille ») |
