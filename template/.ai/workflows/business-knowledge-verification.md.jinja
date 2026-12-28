# Règles métier : vérifier une référence

> Annexe de `.ai/workflows/business-knowledge.md`, à ouvrir pour relire une référence contre le code, la signer ou la publier non relue.
> Une section citée « … » et absente d'ici est dans le tableau « Où lire la
> suite » de ce guide.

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
