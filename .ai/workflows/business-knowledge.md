# Règle métier ou fiche feature

> Contrat source : fiche ai_context `workflow/knowledge-business-rule-links`.
> Charger seulement quand une fiche feature s'apprête à écrire, cite, recopie
> ou veut changer une règle métier (condition, seuil, délai, exception).
> Les procédures et skills y renvoient en une ligne ; la logique vit ici seule.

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

## Référence vérifiée

Une fiche `reference` ou `contract` est **vérifiée** quand sa section
`## Historique / décisions` porte une ligne de relecture datée et signée qui
cite le rapport de vérification contre le code (« Rapport de vérification »
ci-dessous) :

```markdown
- 2026-11-20 : règle relue par metier-crm — rapport `<id>/review/2026-11-19-codex.md`, ticket CRM-412.
```

Date, auteur (personne ou équipe propriétaire) et preuve sont requis, l'auteur
séparé de la preuve par « — » ou par une virgule ; une ligne sans auteur ou
sans preuve ne vaut pas relecture. La relecture la plus récente fait foi. La
signature ne vaut que si le premier chemin entre accents graves de sa preuve
désigne un rapport de vérification valide ; sinon `knowledge check-links
--reviews` la signale (`review_invalid`) et la règle est contrôlée comme non
relue. Une référence sans cette ligne reste
citable ; une divergence avec elle se tranche d'après le code, jamais d'après
la seule formulation de la référence ou d'une copie (voir « Reprise des
fiches existantes »). Pour une règle héritée du hub, la vérification est
`freshness.status: verified` avec `freshness.evidence` (voir « Contenu minimal
d'une règle »).

### Référence non relue et incohérences ouvertes

Une référence d'un projet peut être publiée (`active`) sans relecture signée,
pour migrer en masse sans intervention humaine, à une condition : une
**relecture croisée** par un second modèle, autre que celui qui a extrait la
règle, relit la référence contre le code et rend un verdict sans constat
bloquant ouvert. La preuve en est deux lignes de `## Historique / décisions` :

```markdown
- 2026-11-27 : règle extraite du code par claude (sonnet), essai réel.
- 2026-11-28 : relecture croisée par codex — `<id>/review/2026-11-28-codex.md`, verdict go.
```

#### Rapport de vérification

Signature métier et relecture croisée ne valent que par un rapport de
vérification contre le code. Il est valide si :

- le premier chemin entre accents graves de la ligne désigne un rapport
  rangé à côté de la fiche, dans `<id>/review/`, et qui existe (ni chemin
  absolu, ni « .. », ni lien symbolique vers l'extérieur) ;
- ce rapport commence par un en-tête YAML qui porte `reviewer:` et
  `verdict:` (en-tête que `adverse-review.sh` écrit déjà), avec un verdict
  `go` ou `go avec réserves` ; un rapport `blocked` ne vaut pas relecture ;
- l'en-tête porte aussi `revision:`, égale à la révision que la fiche déclare
  par une ligne visible `Révision du code lue : <révision>` ; `production:`
  `identique` ou `différente` (révision comparée à ce qui tourne en
  production ; un écart va en incohérence ouverte) ; et
  `reference_sha256:`, l'empreinte de la règle relue. `aic.sh knowledge
  fingerprint <fiche>` affiche ces deux lignes à recopier. L'empreinte
  couvre le corps de la fiche, sauf le frontmatter, le bandeau et trois
  sections exclues de l'empreinte, liste unique de ce guide :
  `## Historique / décisions`, `## Incohérences ouvertes` et
  `## Copies remplacées`. Toute autre modification de la règle périme le
  rapport (`empreinte_differente`) et demande une nouvelle vérification ;
- si `production: différente`, l'en-tête porte aussi
  `production_incoherence: <ID>`, identifiant d'une incohérence ouverte de la
  fiche qui décrit l'écart ;
- le corps du rapport a une section `## Éléments vérifiés` : une ligne par
  élément de la règle confronté au code, avec au moins une source citée
  entre accents graves sous la forme `<fichier>:<ligne>` ;
- le modèle extracteur est déclaré par une ligne « règle extraite du code
  par » (la plus récente en date fait foi ; deux extracteurs différents à
  cette date rendent la provenance ambiguë), et le fournisseur du relecteur
  de l'en-tête diffère du sien.

La relecture croisée exige en plus que :

- la ligne d'historique annonce le même verdict que le rapport ;
- le relecteur nommé par la ligne et celui de l'en-tête (`reviewer:`, qui
  fait foi) soient du même fournisseur.

L'outil contrôle la forme et le rattachement de la preuve, pas la justesse
de la relecture : celui qui signe ou publie répond du contenu du rapport.
  Fournisseur canonique, lu sur le début du premier mot, variantes
  versionnées comprises (`claude-3-5-sonnet`, `gpt5`, `gemini-2-5-pro`) :
  `claude` (claude, anthropic, opus, sonnet, haiku, fable), `openai` (codex,
  openai, chatgpt, gpt, o1, o3…), `google` (gemini, google, bard), sinon le
  mot lui-même.

Seul compte ce qui reste visible une fois la fiche affichée : une signature,
un bandeau ou une section placés dans un commentaire HTML (`<!-- … -->`) ou
dans un bloc de code, clôturé ou indenté de quatre espaces, sont ignorés.

L'agent qui a extrait la règle ne se relit jamais lui-même. La référence dit
alors à tout lecteur, humain, agent ou base documentaire :

- en tête du corps, avant le titre, le bandeau :
  `> Règle décrite d'après le code, non relue par le métier.` ;
- une section `## Incohérences ouvertes`, un tableau d'une ligne par écart
  consigné, qu'il soit dans la règle ou dans une copie :

```markdown
## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|
| I1 | règle |  | le code compte deux années | une seule année voulue ? |
| I2 | copie | `feature://back/ecran-plafond` l.10-12 | la fiche dit 3 000 €, le code a deux chemins (`plafond.php:12`, `export.php:40`) | lequel fait foi ? |
```

  `Nature` vaut `règle` (point que le code ne permet pas de trancher : code
  illisible, chemins contradictoires, production différente de la révision
  lue) ou `copie` (copie laissée intacte parce que le code ne tranche pas) ;
  `Fiche` cite la copie par son lien `feature://` et sa plage. La question est
  rédigée pour un décideur non technique. Elle n'arrête aucune reprise : elle
  est posée à qui consulte la fiche ou la référence (recherche, serveur MCP),
  qui voit la ligne avec la règle ;
- une section `## Copies remplacées`, trace des copies que le code
  contredisait et qu'une campagne a remplacées par le lien : ce ne sont pas
  des incohérences (« Reprise d'une règle existante ») ; elles ne comptent
  ni parmi les incohérences ouvertes ni dans l'exactitude, et la section est
  l'une des trois sections exclues de l'empreinte (« Rapport de
  vérification », ci-dessus) :

```markdown
## Copies remplacées

| ID | Fiche | Constat | Question |
|---|---|---|---|
| R1 | `feature://crm/vente-guichet` l.8-9 | la fiche disait 24 h, le code applique 48 h (`benef.php:31`) ; ancien texte au fichier de pilotage | les 24 h de l'ancienne fiche étaient-ils voulus ? |
```

  Le renvoi laissé dans la fiche reprise cite l'ID ; la question y est lue
  par qui consulte la référence, sans arrêter la reprise.

Ce qui est calculé, jamais recopié dans le frontmatter :

- `features-search.sh` affiche sous une fiche `reference` (ou `contract`
  dont le corps porte un bandeau, une relecture ou cette section ; un contrat
  technique n'est pas concerné) « relue le <date> par <auteur> » ou « non
  relue par le métier » suivi de « relecture croisée par <relecteur> le
  <date> » ou « sans relecture croisée », et le nombre d'incohérences
  ouvertes avec leurs identifiants (champ JSON `review`) ;
- `knowledge check-links --reviews` signale toute règle publiée (fiche
  `reference`, ou `contract` portant un état de relecture ; ni brouillon ni
  close) sans relecture métier. Une telle publication exige ensemble une
  relecture croisée valide, le bandeau et la section des incohérences ;
  chaque manque est signalé : `review_invalid` (signature dont le rapport
  n'est pas valide, motif indiqué), `cross_review_invalid` (motif indiqué),
  `cross_review_missing`, `banner_missing`, `issues_section_missing`.
  `unreviewed_reference` s'y ajoute en synthèse pour une règle sans
  relecture croisée consignée ni bandeau, sans masquer les manques détaillés ;
  `review_unavailable` signale une relecture que le lecteur n'a pas pu
  calculer (une fiche illisible arrête déjà la construction de l'index des
  fiches : la commande échoue alors en erreur, dans tous les modes) ;
  avec `--gate`, **bloquant par défaut** (un dépôt le rend
  informatif par `knowledge.reviews_strict: false`) ; sans le lecteur
  `_knowledge-review.sh`, `--reviews` s'arrête en erreur ;
- la mention « règle décrite d'après le code » n'est affichée que si le
  bandeau la déclare ;
- `knowledge check-links` signale `stale_divergence` quand une incohérence
  cite une fiche locale absente ou close : la ligne est à relire, puis à
  corriger ou retirer.

L'agent suit le code, consigne tout écart, ne signe jamais et ne retire
jamais le bandeau ; il ne tranche jamais une incohérence ouverte. Un humain
qui y répond la déplace en `## Décisions` (date, choix) ; la ligne de
relecture signée (ci-dessus) retire le bandeau.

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

### Rédiger une règle nouvelle

Pour une règle que l'intention pose elle-même, qu'aucun code n'applique et
qu'aucune référence ne porte encore (« Agents et routines automatiques »,
étape 4), la référence précède le livrable. Son cycle, de la validation à la
vérification contre le code, est celui de « Règle nouvelle, validée avant son
code » ; cette section fixe
seulement sa création et l'ordre des tâches :

1. **Proposer au cadrage** : l'agent présente l'id de la référence
   (« Nommage et rangement »), la règle en une phrase et le dépôt qui la
   codera, puis attend la confirmation humaine explicite. Sans elle, il ne
   crée rien. La référence est créée dans ce dépôt (décision du 2026-12-01),
   même si le cadrage se fait ailleurs : elle y reste quand le code arrive.
   Exception du dépôt de cadrage : la fiche d'un ticket peut précéder la
   référence ; elle porte alors `knowledge_proposes` vers
   `feature://<dépôt>/reference/<id>` (dépôt déclaré par
   `knowledge.reference_repos`) et la référence est créée dans ce dépôt avant le
   développement (« Déclarer les règles d'une fiche »).
   Tant que ce dépôt n'est pas décidé, le cadrage s'arrête là ; il ne range
   pas la référence par défaut dans le dépôt courant. Si le projet déclare
   quelle application vit dans quel dépôt (`bash .ai/scripts/aic.sh
   knowledge repos`, « Dépôt de cadrage : application, dépôt et dossier »),
   l'agent propose le dépôt et le dossier de l'application qui codera la
   règle : la confirmation porte sur cette proposition, et le cadrage ne
   s'arrête plus sur la question du dépôt. Une application non déclarée
   revient au cas sans déclaration. Règle appliquée par plusieurs applications : une référence par
   part distincte, chacune dans le dépôt qui la code (« Créer la référence
   d'un projet »).
2. **Créer la référence d'abord**, dans une tâche à part du scope
   `reference` : `.ai/workflows/feature-new.md` avec `scope: reference` ;
   dans le frontmatter copié du gabarit, remplacer `type: feature` par
   `type: reference` ; `status: draft`, `accuracy: to_validate`,
   `doc.level: brief`.
3. **Rédiger le contenu initial** : les sections attendues par
   `check-feature-docs` et celles de « Contenu minimal d'une règle ».
   `source_refs` cite la décision qui pose la règle (demande, compte rendu,
   décision écrite), jamais un code qui n'existe pas encore ;
   `freshness.status` reste `unknown`. La section `## Règle` écrit
   qu'aucun code ne l'applique encore.
4. **Faire valider la règle** par son propriétaire, selon l'étape 2 de
   « Règle nouvelle, validée avant son code » (fichier de validation et
   ligne d'historique) : la référence passe `planned`. L'agent ne valide
   jamais seul.
5. **Passer le relais** : la tâche de la référence se termine par un bloc
   HANDOFF vers le scope du livrable (`.ai/workflows/dev-plan.md`,
   « Cross-scope ») ; l'agent attend sa confirmation avant d'écrire dans ce
   scope.
6. **Créer ensuite la fiche du livrable**, dans son propre scope, qui vise
   la référence par `knowledge_proposes` ; la suite (passage en
   `knowledge_applies` au développement, vérification contre le code,
   clôture) suit « Règle nouvelle, validée avant son code ».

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

### Règle nouvelle, validée avant son code

1. **Cadrage** : la référence est rédigée en `draft`, `accuracy:
   to_validate` ; le livrable la vise par `knowledge_proposes`.
2. **Validation** du texte par le propriétaire : un fichier
   `<id>/review/<date>-validation.md` (en-tête `kind: validation`,
   `validator:`, `decision:`, `reference_sha256:` donné par
   `aic.sh knowledge fingerprint <fiche>`) et une ligne d'historique :

   ```markdown
   - 2026-11-30 : règle validée, à implémenter, par metier-crm — `<id>/review/2026-11-30-validation.md`.
   ```

   La référence passe `planned`, `accuracy: to_propagate`. Un validateur
   désigné par un nom de modèle est refusé : l'agent ne valide jamais seul.
3. **Développement** : le livrable passe de `knowledge_proposes` à
   `knowledge_applies`, accepté vers une règle `planned`.
4. **Vérification contre le code**, après l'implémentation : étapes 4 et 5
   d'« Extraire une règle du code », par l'un des deux parcours, **signée**
   (relecture signée du propriétaire qui cite le rapport de vérification)
   ou **non relue** (relecture croisée valide, bandeau, section des
   incohérences, `accuracy: to_validate`). La référence passe `active`. La
   validation du texte ne remplace pas cette relecture.
5. **Clôture** : le livrable passe `done` ; le propriétaire décide
   `aligned` quand les livrables et les copies suivent la règle.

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
