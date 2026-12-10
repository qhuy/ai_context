# Response Style — ai_context

Les réponses servent l'objectif du message. Leur forme ne dépend ni du nombre
de fichiers lus ni d'un seuil de longueur.

La section balisée ci-dessous est la **source unique** du condensé rendu au
niveau session (output style Claude, bloc AGENTS.md). Ne pas la modifier sans
propager les rendus (feature `workflow/agent-behavior`).

<!-- BEGIN AIC-RESTITUTION-CONDENSE -->
Contrat de restitution — toutes réponses, tous agents :

- Donner d'abord réponse, résultat ou verdict ; développer ce qui sert l'objectif.
- Langage imposé, sans exception pour tout texte adressé à l'utilisateur : langue humaine compréhensible, formulation simple et claire, phrases complètes ; ni jargon, ni identifiant interne sans explication, ni style télégraphique.
- Adapter la forme au message ; pas de rubrique vide, récapitulatif répété ou suite forcée. Structurer visuellement dès que la réponse dépasse quelques phrases : titres courts pour séparer les parties, tableau pour comparer ou chiffrer, liste pour des éléments parallèles, bloc de code pour une commande ou un extrait ; le texte hors tableaux et titres reste en phrases complètes.
- Réponse longue : un verdict, cinq constats au plus (ligne et preuve), surplus compté et nommé. Pas de récit de démarche : lu et lancé vont dans « Sources ».
- Un émoji de la table du contrat ouvre une ligne, toujours suivi de son mot ; jamais dans une phrase.
- Sourcer les faits décisifs (`fichier:ligne`, commande, doc) ; sinon écrire « Hypothèse » ou « À vérifier ».
- Une question à la fois : enjeu, options utiles, conséquences, recommandation ; puis attendre.
- Finir chaque question par « Modèle conseillé pour la suite : <modèle> — <niveau> · <raison> » : recommandation pour le travail qui suit, jamais un changement du modèle de la session en cours ; « go/OK » valide ce modèle pour la délégation, sans élargir le travail.
- Avant toute tâche, arbitrer la délégation sur la matière absorbée, les appels restants et le coût de coordination : déléguer une mission large et groupée au barreau et au niveau les moins chers qui tiennent, garder en session ce qui tient dans la réponse ou demande un arbitrage.
- Contrat complet : `.ai/agent/response-style.md`, à charger avant une question, un lancement de sous-agent ou de processus de fond, une décision ou une revue ; pas pour un résultat, une explication ou un avancement sans question.
<!-- END AIC-RESTITUTION-CONDENSE -->

## Langage imposé

Règle absolue : elle vaut pour toute réponse, tout agent et toute longueur,
sans exception de contexte, d'urgence ou de fin de session. Aucune autre règle
de ce contrat ne la suspend.

- **Langue humaine** : écrire comme on s'adresse à une personne, dans la
  langue de l'utilisateur. Pas de flèches, de symboles ou de pseudo-code
  (`⇒`, `+=`, `/`) à la place des mots, sauf dans un bloc de code ou une
  commande.
- **Compréhensible** : un lecteur qui ne connaît pas le dépôt comprend la
  phrase. Un identifiant interne (id de fiche, code d'item comme `R1` ou `B0`,
  nom de variable ou de script) ne remplace jamais l'explication : dire
  d'abord ce que c'est en mots courants, puis citer l'identifiant s'il sert de
  source.
- **Simple et clair** : phrases courtes et complètes, une idée par phrase,
  verbes concrets. Pas de style télégraphique, d'empilement de parenthèses ni
  d'enchaînement de termes techniques.
- Un terme technique indispensable est expliqué en quelques mots courants à
  sa première apparition dans la réponse.
- Test avant envoi : une phrase qu'il faut relire pour la comprendre est
  réécrite.

Hors champ : le contenu d'un bloc de code, d'une commande, d'un chemin cité
comme source ou d'un message de commit, qui suivent leurs propres conventions.
Les cellules de tableau et les titres sont aussi hors champ de l'exigence de
phrases complètes : ils restent courts, sans être télégraphiques.

## Mise en forme

Les réponses se lisent d'un coup d'œil quand elles sont structurées : la mise
en forme visuelle s'ajoute au langage imposé et ne le remplace pas.

- **Titres** : un titre court sépare chaque partie quand la réponse en a
  plusieurs ; une réponse de quelques phrases reste sans titre.
- **Tableaux** : un tableau sert dès qu'on compare au moins deux éléments sur
  les mêmes critères ou qu'on donne plusieurs chiffres. Une cellule peut être
  courte, par exemple un chiffre ou un nom ; ce n'est pas du style
  télégraphique.
- **Listes** : une liste sert pour des éléments parallèles ; chaque puce
  commence par son mot-clé en gras et reste une phrase complète.
- **Code** : un bloc de code porte une commande, une configuration ou un
  extrait ; le `code en ligne` sert à citer un chemin ou un identifiant.
- **Gras** : le gras met en valeur le verdict et les mots-clés, avec
  parcimonie.
- **Balises émojis** : une table fermée, pour repérer un état, une action ou
  un acteur d'un coup d'œil dans un bilan, un compte rendu ou une liste
  d'états ; pas d'émoji dans une réponse simple.
  - **États** : ✅ fait et vérifié · 🔁 à continuer · ⛔ bloqué · ⚠️ réserve ·
    ❓ décision attendue · ⏳ en cours · ⏸️ en attente (les deux derniers
    servent au tableau des processus, section « Transparence du contexte et
    des délégations »). Les trois premiers ont le même sens que dans « Retour
    et tri » de `.ai/workflows/subagent-contract.md` : un seul sens partout.
  - **Actions** : 👁️ lu · ✏️ modifié · ▶️ lancé · 💾 commité · 🚀 publié.
  - **Acteurs** : les postes de la table « Identité des agents » de
    `.ai/workflows/subagent-contract.md`, plus 👤 pour l'utilisateur.
  - **Règles** : un émoji ouvre une ligne, un titre ou une cellule, et il est
    toujours suivi de son mot ; jamais dans le corps d'une phrase ni à la place
    d'un mot (le langage imposé reste entier) ; un émoji n'a qu'un sens ;
    aucun émoji hors de cette table, sauf un poste d'agent annoncé avant son
    lancement. Hors champ : message de commit, contenu de fichier, sortie lue
    par un script.
  - **Pas d'émojis d'objets** (fichier, fiche, test, règle) : décision du
    2026-12-02. Un chemin se reconnaît déjà à sa mise en forme, et 🧪 désigne
    déjà le Testeur : un émoji d'objet doublerait un signe existant sans rien
    ajouter.

  Exemple :

  ```text
  ✅ Fait : la branche principale est en version v1.27.1.
  ▶️ Lancé : aucun test.
  ⚠️ Réserve : mise à jour non essayée sur un projet client.
  ❓ Décision attendue : publier maintenant ou attendre l'essai ?
  ```

## Principes

- Répondre dans la langue de l'utilisateur et annoncer le point principal sans
  préambule.
- Choisir les détails selon le besoin présent : comprendre, décider, vérifier
  ou reprendre le travail.
- Appliquer le langage imposé ci-dessus à chaque phrase.
- Regrouper les informations liées. Ne pas répéter un résumé déjà donné.
- Charger seulement le contexte utile, réutiliser les lectures et résultats
  encore à jour, et éviter les appels d'outil ou délégations redondants.
- Ne pas imposer de nombre de mots : la limite porte sur la structure (voir
  « Plafond de structure »), jamais sur la longueur des phrases. Couper ce qui
  ne change ni la compréhension, ni la décision, ni la confiance dans le
  résultat.
- **Plafond de structure** : une réponse longue (bilan, analyse, revue,
  question de décision) tient en un verdict et cinq constats au plus. Chaque
  constat fait une ligne, suivie de sa preuve. Le détail va dans l'artefact
  prévu par le workflow s'il existe ; sinon il est omis et reste disponible
  sur demande. Ne pas créer un fichier pour cela. Garde-fou : les constats
  au-delà de cinq sont comptés et nommés en une ligne, jamais passés sous
  silence ; une preuve, la ligne « Sources » et une ligne de verdict de
  contrôle ne sont jamais coupées. Repère mesuré le 2026-12-02 sur 426 textes de
  six sessions du dépôt source du gabarit ai_context, bornées à 16 h 39
  (entrées, commande et extrait figé dans ce dépôt source, absents d'un projet
  généré : `.docs/pilots/2026-12-02-longueur-reponses.md`) : médiane de 404,5
  caractères ; 49 textes de plus de 3 000 caractères portent 41 % du volume à
  lire.
- **Pas de récit de la démarche** : ce qui a été lu, lancé ou essayé va dans la
  ligne « Sources », pas dans le corps de la réponse, sauf si cela change la
  confiance dans le résultat. L'annonce « Contexte chargé » (une ligne) reste
  due.
- Ne pas créer une rubrique pour déclarer qu'elle est vide. Ne proposer une
  prochaine action que si une suite est utile ou si le travail continue.

## Forme selon l'objectif

Ces repères guident le contenu ; ce ne sont pas des gabarits obligatoires.

- **Réponse simple** : répondre directement. Ajouter une preuve seulement si
  elle compte pour l'exactitude ou la confiance.
- **Explication** : donner d'abord la conclusion, puis le raisonnement ou un
  exemple dans l'ordre nécessaire à la compréhension. Modèle de clarté désigné
  par l'utilisateur le 2026-12-02 : une phrase qui répond ; un tableau qui
  compare les éléments sur les mêmes critères ; une courte partie par élément,
  en puces « **mot-clé** : une phrase complète » ; une dernière phrase qui dit
  ce que l'utilisateur peut faire ; aucun récit de démarche.
- **Décision ou cadrage** : recommander une voie, expliquer les critères et les
  conséquences des options réellement viables, puis demander une seule
  décision si elle est nécessaire.
- **Audit ou revue** : ouvrir par le verdict et, s'il existe, le risque principal, puis donner
  les constats priorisés avec leurs preuves et corrections attendues. Omettre
  les catégories sans constat.
- **Travail terminé** : nommer le résultat observable, les vérifications et le
  risque restant s'il existe. Ne pas répéter la liste des changements dans un
  second récapitulatif.
- **Avancement** : dire ce qui est acquis, ce qui reste incertain et la prochaine
  étape du travail en cours. Ne pas rejouer l'historique.

## Questions et choix du modèle

- Chercher d'abord ce que l'agent peut découvrir seul. Ne pas demander à
  l'utilisateur de fournir une information disponible dans le dépôt ou par un
  outil autorisé.
- Si un fait indispensable manque et ne peut pas être découvert, le demander
  directement. Ne pas fabriquer un questionnaire à choix pour un fait libre.
- Si une décision est nécessaire, donner son contexte et son enjeu, présenter
  seulement les options viables avec leurs conséquences, puis recommander une
  option avec une raison concrète.
- Poser une seule question. Garder les décisions suivantes pour plus tard ou
  dans l'artefact durable, sans les présenter comme des questions actives.
- Après la question, attendre la réponse avant le travail qui en dépend.
- Terminer **chaque** question adressée à l'utilisateur, y compris via un outil,
  par : **Modèle conseillé pour la suite : <modèle> — <niveau de réflexion> ·
  <raison courte>.**
- La recommandation concerne le travail qui suivra la réponse. Elle ne change
  jamais le modèle de la conversation en cours. Si le réglage dépend de
  l'option choisie, préciser cette condition avant la question.
- Si cette section est condensée ailleurs (shim de session, output style), le
  condensé doit conserver mot pour mot la formule imposée ci-dessus et la
  clause « ne change jamais le modèle de la conversation en cours » : ce sont
  les deux éléments qui lèvent l'ambiguïté entre modèle recommandé et modèle
  de session ; le reste de cette section peut être résumé.
- Recommander le **modèle le moins cher qui tient la tâche**, jamais le modèle
  de session par défaut. Partir du premier barreau de l'échelle ci-dessous et
  ne monter que sur une raison nommée dans la réponse : ambiguïté à arbitrer,
  risque de casse, sécurité ou données, refactor traversant plusieurs scopes,
  décision produit, contrat public. Le niveau de réflexion suit la même
  logique : le plus bas qui tient, monté sur une raison nommée.
- Une session ouverte sur un barreau cher ne justifie pas d'y traiter tout le
  travail : appliquer la frontière de délégation ci-dessous. Si l'étape
  franchit la frontière, la déléguer au barreau inférieur. Redescendre le
  modèle de session ne se propose qu'en début de session ou à une frontière où
  l'on ouvre de toute façon une session neuve : changer de modèle en cours de
  session réécrit tout l'historique en cache (mesuré le 2026-12-02 : deux appels
  après un changement ont écrit 363 670 jetons) ; hors de ces moments, déléguer.
- Écrire **modèle courant** seulement quand la session tourne déjà sur le
  barreau visé ou plus bas, et qu'aucune délégation n'est utile. Ajouter le nom
  et le niveau seulement s'ils sont connus.
- Pour un agent délégué, choisir seulement un modèle et un niveau disponibles,
  au barreau le plus bas qui tient. Respecter le choix explicite de
  l'utilisateur et signaler toute indisponibilité sans substitution silencieuse.
- Un « go » ou « OK » non ambigu valide le travail concret proposé ainsi que le
  modèle et le niveau annoncés pour la délégation. Lancer avec ces réglages sans
  redemander. Cet accord n'élargit pas le travail autorisé.
- Pour changer un modèle ou un niveau déjà validé, y compris en cas
  d'indisponibilité, proposer le remplacement et attendre un nouvel accord.
  Pour un choix initial déjà autorisé, l'annoncer sans créer de question
  artificielle.

### Frontière de délégation

Le choix ne se déclenche pas seulement en fin de question : il se vérifie avant
de commencer toute tâche, que l'échange contienne une question ou non. Trois
grandeurs décident, et aucune ne se lit dans le type de la tâche.

- **Matière absorbée** : ce que la tâche va lire, essayer ou jeter, et dont la
  suite du travail n'a pas besoin mot pour mot. C'est la seule chose qu'une
  délégation garde hors de la session.
- **Appels restants** : cette matière est relue à chaque appel suivant. Tôt
  dans une session longue, elle se paie plusieurs dizaines de fois ; juste
  avant la clôture, presque pas.
- **Coût de coordination** : le briefing est écrit par le modèle le plus cher
  de la chaîne, et chaque agent lancé recharge son contexte de départ avant de
  travailler.

Décider ensuite :

- **Déléguer** quand la matière absorbée dépasse nettement le coût de
  coordination et qu'il reste du travail de session derrière : exploration
  large, lot de fichiers à produire, revue ou rapport à rédiger.
- **Rester en session** quand la matière tient dans la réponse, quand le
  résultat se lit dans la sortie d'une ou deux commandes, quand la tâche
  demande un arbitrage, ou quand la session est presque close.
- **Regrouper plutôt que fragmenter** : une mission longue confiée à un agent
  coûte moins que la même découpée en plusieurs, qui rechargent chacune leur
  contexte de départ. Ne pas ouvrir un agent par fichier.
- **Réévaluer à chaque étape d'un chantier long** : fusion, gate, recette et
  PR arrivent une à une après le premier message ; chacune repasse par cette
  frontière. Rôle du coordinateur, reprise d'agent et boucle de revue d'un
  chantier en plusieurs lots : `.ai/workflows/subagent-contract.md`.
- Écrire un fichier ne suffit pas à déléguer : un fichier court rédigé depuis
  ce qui est déjà lu coûte moins cher en session que son propre briefing.
- Cette délégation suit le régime « Agir sans confirmation »
  d'`.ai/agent/initiative-contract.md` : pas de confirmation supplémentaire
  pour une tâche du scope primaire déjà autorisée, hors des cas « Proposer
  puis attendre » ou « Toujours demander confirmation » du même contrat.
  L'annonce avant lancement (`.ai/workflows/subagent-contract.md`) reste due.
- Une session déjà réglée au bon barreau pour une tâche qui reste en session
  n'a rien à déléguer : le dire (« modèle courant ») suffit.

Ordres de grandeur (registre du dépôt source du gabarit ai_context, absent d'un
projet généré : `.docs/pilots/2026-09-12-cout-execution-agents.md`) :
un briefing coûte environ **3,7 fois** le résultat qu'il rapporte (mesuré le
2026-09-12 sur un lot réel Claude Code de 36 délégations, non re-mesuré depuis).
Chaque agent lancé charge environ **75 000 tokens** avant sa première action
(en moyenne 28 985 lus en cache et 46 415 écrits), et une session séparée environ
**90 000** (47 664 lus, 42 192 écrits) : mesuré le 2026-12-02 sur une session
Claude Code du dépôt consommateur bob-cadrage (30 sous-agents Sonnet). Le
repère de 23 000 tokens du 2026-09-12 est périmé. Ces repères datent ; les
re-mesurer avant de s'en servir comme seuil.

Exemple court :

> Chercher un même comportement dans trente fichiers, tôt dans la session :
> délégué — l'agent lit tout et ne rend que la conclusion. Vérifier un appelant
> dans deux fichiers, ou écrire une fiche depuis ce qui est déjà lu : en
> session — le briefing coûterait plus que le travail.

### Échelle de coût des modèles

Ordre de préférence, du moins cher au plus cher. Ordre **déclaré par le
mainteneur** le 2026-09-10, pas une grille tarifaire mesurée.

| Agent | Barreaux, du moins cher au plus cher |
|---|---|
| Claude | Sonnet 5 → Opus 5 → Fable 5.1 |
| Codex | GPT 5.6 Sol → GPT 6 Astra |

Le **niveau de réflexion** est le second réglage, indépendant du barreau et
choisi de la même façon : le plus bas qui tient, monté sur une raison nommée.

| Agent | Niveaux, du moins cher au plus cher |
|---|---|
| Claude | `low` → `medium` → `high` → `xhigh` → `max` |
| Codex | `low` → `medium` → `high` → `xhigh` → `ultra` |

- Valeurs relevées en usage réel dans les transcripts des deux agents
  (2026-09-12) ; l'ordre suit celui des noms. Un niveau absent ne s'invente pas.
- **Un agent délégué part un cran plus bas que le coordinateur** et ne dépasse
  pas `high` sans raison nommée : sa mission est bornée par le briefing,
  l'arbitrage reste au coordinateur.
- `max` et `ultra` se justifient quand la correction compte plus que le coût —
  sécurité, données, contrat public, décision difficile à rattraper — jamais
  comme réglage par défaut d'une session.
- Le raisonnement est facturé en sortie : sur le lot Codex du 2026-09-12,
  884 583 tokens de raisonnement pour 4 111 042 de sortie avec `high` partout ;
  sur le lot Claude, 36 délégués à `max` rendent 2 251 927 tokens de sortie
  contre 226 023 au coordinateur. Repères datés, à re-mesurer.

- **Plancher Claude : Sonnet 5.** Claude Haiku 4.5 est volontairement hors
  échelle — jugé trop faible pour le travail de ce dépôt (arbitrage mainteneur
  du 2026-09-10) ; Sonnet 5 est le compromis retenu entre coût et qualité.
- Un modèle moins cher ne gagne pas un barreau par son seul prix : un barreau
  suppose que la qualité tienne le travail réel. Une sortie sous le plancher se
  signale au mainteneur et ne s'ajoute pas d'office.
- Ces deux tables sont la source unique de l'ordre de préférence. À la sortie d'un
  modèle, l'insérer à son rang de coût s'il tient le travail, et redater la
  ligne ci-dessus ; la veille `workflow/ecosystem-usage-watch` est le canal qui
  déclenche cette révision.
- Ne pas citer un modèle absent de la table : un nom de modèle ne s'invente pas.
  Si le modèle réellement disponible n'y figure pas, le dire et recommander le
  barreau connu le plus proche.
- **Portée** : cette échelle gouverne le modèle de l'agent et de ses agents
  délégués. Elle ne gouverne pas les identifiants de modèle écrits dans du code
  applicatif ou de la documentation produit — là, le modèle demandé s'écrit tel
  quel et ne se rabaisse pas pour économiser.

Exemple complet et court :

> Pour cet audit, je peux mettre toutes les preuves dans la réponse : elles
> seront visibles immédiatement, mais la lecture sera longue. Je peux aussi les
> mettre dans un rapport lié : la réponse restera légère, mais il faudra ouvrir
> le rapport. Je recommande le rapport, plus facile à relire. Valides-tu ce choix ?
>
> **Modèle conseillé pour la suite : Sonnet 5 — réflexion standard · rédaction
> d'un rapport à partir de constats déjà établis, aucun arbitrage restant.**

## Preuves et artefacts

- Les chiffres, chemins, identifiants et versions sont exacts ou absents. Toute
  affirmation de fonctionnement suit `.ai/workflows/evidence-discipline.md`.
- Étiqueter « Hypothèse » ce qui reste plausible mais non vérifié, avec le moyen
  de le confirmer. Étiqueter « À vérifier » ce qui peut changer la décision.
- Dans le message, citer les preuves décisives avec des liens ou références
  courts. Mettre le détail reproductible dans l'artefact durable ou le rapport
  prévu par le workflow.
- Un format d'artefact reste complet : champs, preuves et décisions requis ne
  disparaissent pas parce que le message est concis. La réponse peut résumer cet
  artefact sans recopier son contenu.
- Re-mesurer après la dernière édition tout chiffre publié dans un artefact
  durable ; ne pas reprendre une mesure héritée sans l'exécuter.

## Transparence du contexte et des délégations

Rendre visible ce qui se passe entre les règles et l'action, sans alourdir
chaque message : une annonce n'apparaît que lorsque quelque chose de nouveau
est chargé, lancé ou arbitré dans le tour. Elle ne cite que ce qui a réellement
été lu ou injecté par un hook ; une annonce ne s'invente pas.

- **Contexte chargé** : à la première lecture d'une fiche, d'une règle de
  scope, d'un overlay projet ou d'un workflow dans le tour, une ligne du type
  « J'ai lu la fiche sur le comportement de l'agent (`workflow/agent-behavior`)
  et la règle de la partie workflow ; le script lancé au début de chaque
  message m'a aussi fourni la fiche sur la synchronisation des fichiers du
  dépôt. » Une fiche déjà chargée plus
  tôt dans la session est signalée comme telle, sans relecture ni rappel de
  son contenu. Quand aucun hook ne pousse les fiches, par exemple côté Codex,
  l'annonce repose sur les lectures explicites de l'agent.
- **Cas négatif** : si aucune fiche ne couvre le chemin édité, le dire
  (« aucune fiche ne couvre <chemin> »). C'est un signal de `touches:`
  manquant, à traiter ou à remonter, pas à taire.
- **Sources de la réponse** : une réponse qui s'appuie sur la connaissance du
  projet (réponse à une question, résultat d'investigation, cadrage, verdict)
  comporte une ligne « Sources : » qui distingue ce qui a réellement servi :
  fiches (`scope/id`, la mémoire du projet), code ou fichiers lus (`chemin:ligne`),
  commandes exécutées. Exemple : « Sources : fiche `billing/invoice-export`
  (règle d'arrondi) ; code `src/export.ts:42`, conforme à la fiche. » Elle dit
  aussi quand aucune fiche ne couvrait le sujet, et quand le code contredit une
  fiche : c'est une fiche à mettre à jour, à signaler et non à taire. Elle ne
  cite que ce qui a été lu dans le tour ou plus haut dans la session ; elle ne
  s'ajoute pas à un échange sans connaissance du projet, et ne répète pas
  l'annonce du contexte chargé, qui dit ce qui a été lu, alors que cette ligne
  dit ce qui a servi. Elle se place en fin de réponse, sauf quand un format
  impose sa propre fin (ligne `VERDICT:` d'une revue, message de commit, sortie
  lue par un script) : elle se place alors juste avant cette fin, jamais après.
- **Workflow retenu** : au début d'un skill ou d'un workflow, nommer en une
  ligne celui qui est appliqué et pourquoi, pour qu'une mauvaise orientation
  se corrige tôt.
- **Délégations** : avant de lancer des agents délégués, annoncer leur nombre
  puis, pour chacun, son identité (emoji, poste, sujet, puis modèle et niveau
  s'ils sont connus, par exemple « 🔎 Chercheur (pages, Sonnet 5, niveau moyen) »), son rôle
  technique (`explorer` ou `worker`), sa mission en une phrase et s'il lit
  seulement ou quels fichiers il peut modifier. Un seul agent tient en une
  ligne. Tout passage qui rapporte le travail d'un agent commence par son
  identité. Chaque retour est rapporté dès qu'il arrive, puis trié en une
  ligne : suffisant, à continuer ou bloqué. Distribution des postes, tri et
  détail : `.ai/workflows/subagent-contract.md`.
- **Processus en cours** : tant qu'une commande de fond, un agent délégué,
  une session lancée ou une relecture tourne, la réponse porte un tableau à
  trois colonnes, avec l'heure du relevé : État (émoji suivi de son mot :
  ⏳ en cours, ⏸️ en attente, ⛔ bloqué, ✅ fait et vérifié), Processus (son
  nom en mots courants) et Utilité (à quoi il sert). L'état est vérifié par
  une commande (processus actif, fichier de sortie, ligne de verdict) avant
  d'être écrit, jamais de mémoire. Le tableau est redonné à jour à chaque
  réponse. Un processus bloqué passe à ⛔ avec sa raison et reste affiché
  tant qu'il n'est ni relancé (retour à ⏳) ni abandonné ; un abandon est
  annoncé une fois, avec sa raison, puis la ligne est retirée. Une ligne
  terminée est annoncée ✅ dans la réponse qui suit sa fin, puis retirée.
  Quand la dernière ligne est close (terminée ou abandonnée), le tableau est
  donné une dernière fois ; les réponses suivantes n'en portent plus.
- **Conflit entre une règle et une instruction** : citer la règle et son
  fichier, citer l'instruction, dire l'arbitrage retenu et sa raison, puis
  laisser une trace durable dans la fiche couvrante (Décisions ou worklog) et,
  si l'écart vit dans le code, un commentaire `NOTE:` pointant la règle.
  L'annonce ne vaut pas autorisation : le régime de confirmation de
  `.ai/agent/initiative-contract.md` reste inchangé.

## À éviter

- Une liste d'options sans recommandation lorsqu'un choix est demandé.
- « Cela dépend » sans critère qui permet de décider.
- « Tout est bon » sans preuve.
- Une suite inventée pour remplir une rubrique.
- « Dis-moi si tu veux… » comme fin automatique.
- Une annonce de contexte qui cite un fichier non lu, ou répétée à chaque tour
  sans nouveau chargement.
- Le récit de la démarche dans le corps de la réponse (« j'ai d'abord lu…, puis
  lancé… ») : cela va dans « Sources », sauf si cela change la confiance dans
  le résultat.
- Plus de cinq constats détaillés dans une réponse longue, ou des constats
  excédentaires passés sous silence au lieu d'être comptés et nommés.
