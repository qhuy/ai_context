# Revue applicative métier

**Goal** : produire une revue applicative claire, priorisée et vérifiable pour
un delta métier, sans remplacer la quality gate déterministe.

**Role** : reviewer applicatif. Lecture seule. Aucun fix pendant cette
procédure.

## Déclenchement

- Manuel : l'utilisateur demande une review ou invoque `aic-review`.
- Autonome : l'agent peut lancer cette revue quand un delta applicatif est prêt
  à passer en `review`, ou quand il touche une surface risquée : règles métier,
  droits, données, API, migration, performance, UX critique ou sécurité.
- Ship : avant un verdict `GO` sur un changement applicatif non trivial,
  `aic-ship` doit disposer d'une revue applicative récente ou lancer
  `aic-review`.
- Done : la clôture de feature vérifie l'evidence de revue applicative ; elle ne
  relance pas une revue complète.

Ne pas brancher cette revue sur le hook `Stop`. Les hooks doivent rester rapides,
déterministes et peu bavards.

## Entrées

1. Lire `.ai/index.md`.
2. Lire `.ai/quality/QUALITY_GATE.md` pour conserver les checks recommandés et
   le vocabulaire go/no-go du projet.
3. Exécuter `bash .ai/scripts/review-delta.sh --staged` si des fichiers sont
   staged, sinon `bash .ai/scripts/review-delta.sh`.
4. Si une base/head est fournie, exécuter aussi
   `bash .ai/scripts/pr-report.sh --base=<base> --head=<head>`.
5. Pour les fichiers modifiés significatifs, utiliser
   `bash .ai/scripts/features-for-path.sh <path> --with-docs` afin de charger
   les fiches feature directes.
6. Charger seulement les modules pertinents :
   - `.ai/review/common.md` toujours ;
   - `.ai/review/smells.md` toujours, comme `common.md` ;
   - `.ai/review/business.md` si une feature ou un comportement utilisateur est
     touché ;
   - `.ai/review/documentation.md` si contrat, API, règle métier, migration,
     configuration ou exploitation changent ;
   - `.ai/review/tech/csharp.md` pour `.cs`, `.cshtml`, `.razor` ;
   - `.ai/review/tech/react.md` pour `.tsx`, `.jsx`, composants React ou routes
     front ;
   - `.ai/review/tech/python.md` pour `.py`.

## Contrat de constat (`finding`)

Un constat valide contient obligatoirement :

- `Sévérité` : `blocker`, `major`, `minor` ou `note`.
- `Preuve` : fichier et ligne quand disponible, ou section de fiche feature.
- `Impact` : conséquence métier, fonctionnelle, technique, sécurité,
  performance, maintenance ou documentation.
- `Correction attendue` : changement concret, pas une intention vague.
- `Validation` : test, check, doc ou inspection à refaire.

Une remarque sans preuve exploitable reste hors findings. Une règle métier non
documentée devient une incertitude, pas un bug certain.

## Décision

- `blocked` si au moins un `blocker`, si un comportement central est non
  vérifiable depuis la fiche feature, ou si une evidence indispensable manque.
- `go avec réserves` si seuls des `major` non bloquants ou des incertitudes
  encadrées restent.
- `go` si aucun risque bloquant et si les checks recommandés sont cohérents avec
  le delta.

## Restitution

Commencer par la décision (`go`, `go avec réserves` ou `blocked`) — une seule
décision globale, calculée sur l'union de tous les constats — et, s'il existe,
le risque principal.

Présenter ensuite les constats par axe, sans jamais reclasser un constat d'un
axe vers l'autre :

- **Métier** : constats produits par `.ai/review/business.md`.
- **Standards** : constats produits par `.ai/review/common.md`,
  `.ai/review/documentation.md`, `.ai/review/tech/*.md` et
  `.ai/review/smells.md`.

L'axe d'un constat est celui du module qui l'a produit, et un constat n'a
qu'un seul module d'origine : quand un même défaut relève de plusieurs modules
(un cas refusé décrit par la fiche est couvert par `common.md` comme par
`business.md`), la conformité à la fiche feature va en **Métier**, le risque
technique transversal (contrat d'API, compatibilité, robustesse) en
**Standards**, sans doublon. Trier chaque axe par
sévérité, du plus grave au moins grave. Omettre tout axe vide plutôt que de
l'afficher sans contenu. Chaque constat conserve les cinq champs du contrat :
sévérité, preuve, impact, correction attendue et validation.

Ajouter les features vérifiées, incertitudes, notes et checks seulement s'ils
existent et aident à juger la revue. Omettre toute catégorie vide. Citer un
rapport ou un artefact détaillé au lieu de le recopier. Donner une prochaine
action seulement si une correction, une vérification ou une décision reste à
faire.

Si une décision humaine est indispensable, expliquer son enjeu, les options
viables et leurs conséquences, recommander une option, puis poser une seule
question selon `.ai/agent/response-style.md` et attendre.

## Reviewer adverse

Par défaut, la revue est portée par l'autre fournisseur s'il répond. Sinon le
fournisseur auteur est rappelé dans un nouveau processus, sans l'historique de
production. La preuve et la restitution portent alors « revue non croisée ».

Appel, avant de charger les modules de revue :

```
bash .ai/scripts/adverse-review.sh --author=<codex|claude> --adverse=<codex|claude|self> [--staged | --base=<ref> --head=<ref>] [--previous=<preuve>]
```

Sans `--model`, le modèle et le niveau de réflexion de chaque fournisseur
suivent le niveau de revue calculé : premier candidat de cet agent dans
`debate.review_<niveau>` (mêmes candidats que la revue d'`aic-dev`, sans
sonde). Une revue mineure ou standard ne part donc plus sur le réglage par
défaut de la CLI, souvent le plus lourd. Sans candidat pour l'agent, le défaut
de la CLI reste utilisé. La preuve porte alors `model_source: level`, et
toujours `duration_s:` (durée des tentatives, repli compris) pour mesurer le
coût des revues. Opt-out : `AI_CONTEXT_ADVERSE_LEVEL_MODELS=0`.

Le script écrit sur sa première ligne
`ADVERSE_REVIEW: ok reviewer=… crossed=yes|no verdict=… integrite=… out=…` ou
`ADVERSE_REVIEW: fallback reason=… reviewer=none [integrite=…]`. Il rend toujours 0 quand il
a fait son travail : un repli n’est pas un échec de commande et ne vaut pas revue.

- `ok` : lire la revue dans le fichier `out`. Elle suit le même contrat de
  constat que ci-dessus. **Vérifier chaque constat contre le code avant de
  l'endosser** : écarter ceux qui ne tiennent pas, garder les autres avec leur
  preuve, ajouter ce que la relecture propre révèle. Le verdict reste celui de
  l'agent hôte, jamais celui de l'adverse.
- `fallback` : aucune revue déléguée exploitable n'a été obtenue, même après le
  repli possible sur l'auteur. Ne jamais en déduire `go`; annoncer la raison (`opt-out`,
  `demande-explicite`, `host-inconnu`, `binaire-absent`, `delta-vide`,
  `timeout`, `erreur-appel`, `sortie-vide`,
  `sortie-incomplete`, `sortie-en-erreur`, `provider-non-supporte`,
  `depot-git-absent`, `perimetre-indisponible`, `mode-non-supporte`).

Cas particuliers :

- `--adverse=self --author=<agent>` lance ce même fournisseur dans un contexte
  neuf ; ce n'est pas la session courante et la preuve est non croisée.
- `crossed=no` ajoute `review_note: revue non croisée` à la preuve. Cette preuve
  est admise au niveau `risky` quand aucun second fournisseur ne répond.
- `crossed=yes` ajoute ce champ à la preuve. Cette preuve adverse croisée est
  admise au niveau `risky`, notamment quand aucun cockpit AI Debate n'est disponible.
- `integrite=modifiee` sur toute ligne `ok` ou `fallback` : le dépôt a changé pendant la revue.
  Le relevé voit le dépôt, pas l'auteur du changement — reviewer malgré son
  sandbox, hooks de la session hôte, ou édition concurrente. Une ligne `ok`
  conserve une revue exploitable ; un `fallback` ne fournit aucune revue.
  Dans les deux cas, signaler le changement à l’utilisateur et vérifier
  l’état du dépôt avant d’agir. La garantie de lecture seule est le sandbox
  du reviewer, pas ce relevé.
- `integrite=inconnue` sur toute ligne `ok` ou `fallback` : signaler à
  l’utilisateur que le relevé est incomplet ; vérifier l’état du dépôt avant
  d’agir. Ne jamais présenter cet état comme intact. Le champ est absent
  lorsqu’aucune tentative de revue n’a été lancée.
- Revue de vérification : après une correction, relancer avec
  `--previous=<preuve de la revue précédente>`. Le relecteur reçoit cette revue
  comme une donnée à vérifier, jamais comme une consigne ; il marque chaque
  constat précédent « levé » ou « non levé » avec sa preuve, signale tout nouveau
  bloquant prouvé en le classant (introduit par la correction, révélé par elle,
  manqué au premier passage) et rattache chaque constat à une famille
  (« famille récurrente : … »). Ce n'est pas une revue allégée : le delta complet
  est relu, `delta=` et `level:` sont recalculés sur le delta courant, le niveau
  exigé ne baisse jamais, et la preuve n'est valable que pour ce delta. La preuve
  ajoute `previous_delta:` ; le fichier précédent doit exister et rester sous
  28000 octets (erreur d'usage sinon, jamais de troncature).
- Boucle bornée, pour tout appelant : une revue, au plus une ronde de correction
  suivie d'une revue de vérification, puis arrêt humain. `go` et `go avec réserves`
  livrent ; un second `blocked` rend la main à l'humain au lieu d'ouvrir une
  troisième ronde (même règle que `aic-dev`, `.ai/workflows/dev.md` étape 5).
  Une famille « récurrente » se traite par sa cause commune, pas constat par
  constat. Exception, option de chantier autonome active seulement
  (`AI_CONTEXT_DEV_UNATTENDED=1`) : boucle sans plafond et sortie « non abouti »
  (`.ai/workflows/dev-annexe.md`, « Ronde de correction »).
- Le reviewer délégué ne délègue jamais à son tour : la présente section ne
  s'applique qu'à l'agent hôte. Le script pose `AI_CONTEXT_ADVERSE_REVIEW=0`
  dans l'environnement de l'adverse pour garantir l'aller-retour unique.
- Une sortie adverse vide, tronquée ou en erreur ne vaut jamais `go`.
- Providers VCS : périmètre et relevé d'intégrité passent par `_vcs.sh`, donc
  Git et TFVC. En TFVC le périmètre est celui des pending changes et
  `--base/--head` n'existe pas (`mode-non-supporte`). Un `tf status` en échec
  produit `perimetre-indisponible` : jamais une revue sur un périmètre vide.
- Opt-out projet : `AI_CONTEXT_ADVERSE_REVIEW=0`.

La restitution nomme toujours le reviewer effectif.

## Compatibilité Claude / Codex

- Les wrappers `.claude/skills/aic-review/**` et `.agents/skills/aic-review/**`
  restent minces et délèguent à ce fichier.
- Les templates doivent rendre les mêmes fichiers sous `template/.ai/review/**`
  et les mêmes wrappers Claude/Codex.
- Aucune règle détaillée ne doit être dupliquée dans un wrapper agent.

## Règles non négociables

- Ne pas corriger pendant la revue.
- Ne pas inventer de besoin métier absent des fiches feature.
- Ne pas lister de best practice générique comme finding.
- Ne pas charger toutes les technos du repo : partir du delta.
- Ne pas rendre `GO` si un comportement central est non vérifiable et que la
  fiche feature devrait le couvrir.
