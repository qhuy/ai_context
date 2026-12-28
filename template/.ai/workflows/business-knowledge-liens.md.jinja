# Règles métier : liens, déclaration et rangement

> Annexe de `.ai/workflows/business-knowledge.md`, à ouvrir pour lier une fiche à une règle, déclarer sa réponse, livrer une proposition, ranger une fiche, viser un autre dépôt.
> Une section citée « … » et absente d'ici est dans le tableau « Où lire la
> suite » de ce guide.

## Relier une feature à une règle

```yaml
external_refs:
  knowledge_applies: [feature://reference/relance-eligibilite-produits]   # applique la règle en vigueur
  knowledge_proposes: [feature://reference/relance-eligibilite-produits]  # propose de la changer
```

- Formes du lien `feature://` : « La référence existe déjà comme fiche ».
- Règle héritée du hub : lien
  `knowledge://<projet>/<id>`, produit par
  `bash .ai/scripts/aic.sh knowledge link --relation applies|proposes <règle>`.
- Les deux formes sont lues, en ligne `[...]` ou en liste de blocs, avec ou sans
  `yq` : `knowledge.sh` complète l'index des fiches pour ces trois clés.
- Une proposition ne remplace pas la règle : le changement proposé est décrit
  dans la feature ; la règle change seulement quand sa référence est mise à
  jour (« Cycle d'une proposition »).
- L'ancien lien `external_refs.knowledge` reste lu, comme relation non qualifiée.

## Déclarer les règles d'une fiche

Une fiche de type `feature` répond, dans `external_refs`, par l'une des trois
formes, jamais deux :

```yaml
external_refs:
  knowledge_applies: [feature://reference/relance-eligibilite-produits]
  knowledge_proposes: [feature://autre-depot/reference/relance-delai]
  knowledge_none: "fiche d'outil, aucune règle métier"
```

- `knowledge_none` porte un motif en une phrase, toujours entre guillemets
  (sans `yq`, une valeur qui commence par `[` serait lue comme une liste). Il
  ne se combine pas avec un lien : le contrôle refuse la fiche qui porte les
  deux. Il ne produit aucune ligne de règle dans l'index, la recherche ni le
  rappel par chemin.
- La fiche d'un ticket cadré dans un dépôt de cadrage suit la même règle. Une
  règle nouvelle ou changée y est déclarée par `knowledge_proposes` vers
  `feature://<dépôt>/reference/<id>`, le dépôt étant celui qui porte le code
  (« Dépôt de cadrage : application, dépôt et dossier »). Tant que la fiche
  n'est pas close, ce lien est accepté même si la référence n'existe pas encore
  dans ce dépôt, à condition que le dépôt soit déclaré par
  `knowledge.reference_repos` ; la référence est créée dans ce dépôt avant le
  développement. À la clôture, elle doit exister quand le dépôt est lisible sur
  le poste.
- Le contrôle prouve qu'on a répondu, pas qu'on a bien répondu : la relecture
  du lot juge si « aucune règle métier » est juste. Il s'applique à la fiche
  créée (git : fichier ajouté au lot ou à l'arbre de travail ; fiches hors
  gestion de version : fiche absente de la baseline), à la fiche copiée du
  gabarit dont `knowledge_none: ""` est resté vide (seul repère sous TFVC) et
  à la fiche qu'on clôt. Jamais à une simple retouche, y compris d'une fiche
  déjà close. Il ne vise ni les fiches `reference`, `contract` ou `workflow`, ni
  les dépôts qui posent `knowledge.rule_declaration: off` (configuration
  projet, sans effet sur les autres contrôles de règle).
- La clôture n'est jamais devinée : seule `feature-done`, par l'appel explicite
  avec l'identifiant de la fiche, exige la réponse. La gate qualité et le
  contrôle de livraison ne portent pas cette exigence ; une clôture faite hors
  `feature-done` n'est pas contrôlée (limite assumée).
- L'ancien champ `knowledge` reste un lien contrôlé mais ne vaut pas réponse :
  seules `knowledge_applies`, `knowledge_proposes` et `knowledge_none` répondent.
- Les liens des fiches du changement sont contrôlés dans le même passage : un
  lien mal formé ou vers une fiche ou une règle du hub absente bloque ; un dépôt
  voisin illisible sur le poste ne bloque pas. Les fiches du dépôt hors
  changement ne sont jamais concernées.
- Le verdict est le code de retour de la commande (conforme, non conforme,
  contrôle impossible), jamais un texte de sa sortie. Un contrôle impossible
  (lecture, index ou git en échec) bloque comme une non-conformité, avec sa cause.
  Au commit Git, tout ce qui appartient au dépôt courant et sert au verdict est
  lu dans l'index, ce que le commit enregistre : les fiches suivies par Git, les
  références locales, la configuration (y compris `features.vcs_tracked`, qui
  choisit la source des fiches) et les règles du hub du dépôt courant, même quand
  aucun fichier du hub n'est suivi ; une règle présente seulement sur le disque
  n'existe pas pour le commit. Un fichier de configuration que Git ne suit pas
  est lu sur le disque, faute de version indexée. Quand les fiches ne sont pas
  suivies par Git (`features.vcs_tracked: false` dans la configuration du
  commit), le commit les juge sur leurs fichiers de travail comparés à la
  baseline, comme la fin de tour ; une baseline illisible arrête le contrôle.
  Seuls restent lus sur le disque les éléments extérieurs au dépôt courant ou
  propres au poste : un hub extérieur au dépôt, les dépôts voisins et le fichier
  de voisins du poste. À la fin de tour, la version de travail fait foi.

La commande est `knowledge check-links` avec l'option `--declaration` : on lui
passe l'identifiant de la fiche à la clôture, et `--created` avec `--changed` à
la création (`knowledge check-links --help` donne le détail).

Le contrôle tourne aussi à la fin de tour de l'agent et au commit Git (lot
indexé), sans jamais bloquer une fusion, un cherry-pick ou un rebase.

## La référence existe déjà comme fiche

Si une fiche `reference` ou `contract` porte déjà la règle, la citer par
`feature://` et ne pas la recopier dans le hub : ce serait une seconde source
de vérité. Le hub ne reçoit plus de nouvelle règle métier : la référence est
une fiche `reference` du dépôt dont le code porte la règle (« Quand créer une
fiche métier »).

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
  sans chemin sur le poste est signalée `external`. Une incohérence ouverte
  d'une référence qui cite une fiche locale absente ou close est signalée
  `stale_divergence` (« Référence non relue et incohérences ouvertes »). En mode strict, tout problème bloque,
  celui-ci compris.

## Cycle d'une proposition

1. Cadrage : la fiche qui veut changer une règle porte `knowledge_proposes` vers
   la référence, décrit le changement voulu et cite `aic.sh knowledge impacts
   <lien>`. La référence ne change pas.
2. Livraison (`feature-done`) : la référence est mise à jour dans le même
   changement (texte de la règle et ligne de relecture), ou par la fiche qui la
   porte si elle vit ailleurs. Une proposition qui vise une règle héritée du
   hub ne se livre pas ainsi : sa migration n'a pas de procédure, le cadrage
   s'arrête et demande à l'utilisateur (« Quand créer une fiche métier »).
3. Le lien de la fiche livrée passe de `knowledge_proposes` à
   `knowledge_applies`. Une proposition abandonnée retire son lien.

Une référence nouvelle, proposée faute de référence existante pour une règle
déjà écrite dans une fiche (« Agents et routines automatiques », étape 4),
suit le même cycle : à sa publication, le texte local de la règle est remplacé
par un renvoi et le lien passe en `knowledge_applies`. Une règle nouvelle,
posée par l'intention elle-même, ne suit pas ce cycle : son lien passe en
`knowledge_applies` dès le développement, la référence étant `planned`
(« Règle nouvelle, validée avant son code »).

Une proposition livrée sans mise à jour de la référence laisse deux vérités :
c'est un constat de revue, pas une option.

Une proposition vers une référence que personne n'a encore créée suit
« Déclarer les règles d'une fiche » : acceptée au cadrage, référence créée avant
le développement.

## Constats de revue

Les modules de revue (`.ai/review/business.md`, `.ai/review/documentation.md`)
relèvent comme constat :

- une règle recopiée dans une fiche ou dans le code alors qu'une référence
  existe (au lieu d'un renvoi et de `knowledge_applies`) ;
- une règle changée sans `knowledge_proposes` vers sa référence ;
- une proposition livrée sans mise à jour de la référence (« Cycle d'une
  proposition ») ;
- une copie remplacée sans son ancien texte ni les lignes de code consignés,
  ou un point que le code ne permet pas de trancher tranché par un agent ;
- un lien signalé par `aic.sh knowledge check-links` ;
- une fiche de fonction qui répond « aucune règle métier » alors que son
  comportement applique une condition, un seuil ou un délai (« Déclarer les
  règles d'une fiche ») ;
- une fiche close qui garde des décisions numérotées, du texte de ticket
  recopié ou un en-tête de progression de plusieurs phrases (« Ranger une
  fiche »).

## Ranger une fiche

Chaque contenu a une seule place :

| Contenu | Place |
|---|---|
| Ce qui est vrai aujourd'hui du livrable | la fiche |
| Une règle métier | sa fiche de référence ; la fiche garde le lien et au plus son nom |
| Le raisonnement : options écartées, raison d'un choix, décisions numérotées d'origine | le journal (`<id>.worklog.md`), consulté par recherche |
| Le texte d'un ticket ou d'un outil externe | l'outil ; la fiche garde le lien |

- **Décisions numérotées.** Elles servent pendant le cadrage et vivent alors
  dans la fiche. À la fin du cadrage de chaque lot, avant le développement,
  chaque règle métier sort en fiche de référence validée et le numéro devient
  une ligne de renvoi vers elle. Avant la clôture, une entrée de journal
  « Décisions retirées de la fiche » reprend les numéros tels quels, puis la
  fiche close n'en porte plus : la rubrique `## Décisions` reste obligatoire et
  dit en phrases les choix durables du livrable, avec un renvoi vers le journal.
  Aucun script ne cherche les numéros : c'est une règle d'écriture et un constat
  de revue.
- **Champs d'en-tête.** `progress.step` et `progress.resume_hint` tiennent en
  une phrase ; l'état détaillé va au journal. Le hook d'injection lit le début du
  fichier : un en-tête long chasse le corps de la fiche du contexte.
  `check-features.sh` signale plus de 200 caractères.
- **Reprise.** Elle lit la fiche et la dernière entrée du journal ; le reste du
  journal se cherche. La fiche n'a ni seuil ni avertissement de taille : sa
  longueur se justifie par la complexité de ses règles.

## Plusieurs dépôts

La référence vit souvent dans un autre dépôt que la fiche qui l'applique. Le
lien s'écrit `feature://<dépôt>/<scope>/<id>`, où `<dépôt>` est le nom court
du dépôt de la référence. `features-search.sh` rend ce lien, trouvé par titre
et mots-clés ; « Recherche incomplète » n'est jamais une absence. Avant de créer
une référence, lancer aussi `--rules` dans le dépôt qui code la règle. Ne jamais
écrire dans l'autre dépôt depuis la tâche courante : un changement y passe par
une fiche de ce dépôt.

Chaque poste indique où sont les dépôts voisins dans `.ai/neighbors.local`,
fichier non versionné.

```text
# .ai/neighbors.local — une ligne « nom=chemin » (nom du lien, checkout local)
autre-depot=../autre-depot
```

- Chemin relatif à la racine du dépôt, absolu ou `~/`, sans guillemets. La
  variable `AI_CONTEXT_NEIGHBOR_REPOS` (`nom=chemin;nom=chemin`) prime sur le
  fichier, en intégration continue par exemple. Toute autre forme ou un nom en
  double arrête `check-links` et `impacts` en erreur.
- La configuration partagée ne garde que `knowledge.links_strict`,
  `knowledge.copies_strict` et `knowledge.reviews_strict` (contrôle des
  règles non relues bloquant par défaut, `false` pour le rendre informatif) ;
  une clé `neighbor_repos` qui y resterait est refusée.
- Un dépôt indiqué et présent est lu en lecture seule : `check-links` y
  vérifie la fiche citée (absente, retirée, brouillon appliqué, type) et
  `impacts` liste aussi les livrables de ce dépôt qui citent la même fiche,
  étiquetés par son nom.
- Un dépôt indiqué mais absent du poste est signalé (`neighbor_unavailable`),
  un dépôt sans chemin reste `external`. En mode strict, un lien non vérifiable
  bloque : indiquer le chemin de chaque dépôt cité et en avoir une copie sur le
  poste qui lance le contrôle. Hors mode strict, il est informatif.
- Avec `--gate`, les liens ne bloquent que si `knowledge.links_strict` vaut vrai, les copies restantes (`--copies`) que si `knowledge.copies_strict` vaut vrai, et les règles non relues ou prévues (`--reviews`) bloquent sauf si `knowledge.reviews_strict` vaut faux.
  Si la lecture d'un de ces réglages échoue (fichier de configuration présent mais illisible, et variable d'environnement du réglage non définie), `--gate` s'arrête en erreur, code 1.
  Contrat : `workflow/knowledge-publish-search-link`, « Réglages de `check-links --gate` ».
- Clone neuf, ou worktree neuf (sauf pour la recherche) : recopier le fichier
  ou poser la variable. Hors Git (TFVC), l'exclure du contrôle de source.

### Dépôt de cadrage : application, dépôt et dossier

Un dépôt de cadrage décrit des évolutions codées dans d'autres dépôts. Il
peut déclarer une fois quelle application vit dans quel dépôt, pour que
l'agent propose le dépôt d'une référence nouvelle au lieu de le demander à
chaque règle. La déclaration vit dans la couche projet, jamais réécrite par
la mise à jour du modèle :

```yaml
# .ai/project/config.yml
knowledge:
  reference_repos:
    - billetterie|appli-billetterie|docs/regles
    - paiement|appli-paiement
```

- Une ligne `application|dépôt|dossier` par application. `application` et
  `dépôt` sont des noms courts en minuscules (lettres, chiffres, `.`, `_`,
  `-`) ; `dépôt` est le même nom que dans les liens `feature://<dépôt>/…`
  et dans `.ai/neighbors.local`. Ce n'est ni un chemin ni une adresse : un
  dépôt sous TFVC se déclare de la même façon.
- `dossier` est facultatif (« dépôt seul ») : relatif à la racine du dépôt
  cible, sans `.` ni `..`. Inconnu, il est fixé à la création de la première
  référence ; l'agent propose alors de compléter la ligne.
- `bash .ai/scripts/aic.sh knowledge repos [--json]` lit la déclaration en
  lecture seule. Une ligne mal formée, une application déclarée deux fois,
  une liste en ligne (`[a|b]`) ou une déclaration dans `.ai/config.yml` (la
  configuration partagée) l'arrêtent en erreur.
- Sans déclaration, rien ne change : la commande ne rend aucune entrée et
  l'agent demande le dépôt de chaque référence.
- La déclaration propose, elle ne décide pas : le dépôt proposé reste
  confirmé par un humain et la règle reste validée par son propriétaire. Le
  cadrage (fiche, décisions, questions ouvertes) reste dans le dépôt de
  cadrage ; la tâche courante n'écrit jamais dans le dépôt cible.
