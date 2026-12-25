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

Le condensé suffit pour un résultat, une explication ou un avancement. Le reste
de cette page précise ce qu'il ne dit pas : la mise en forme, les questions, la
délégation et la transparence.

## Langage imposé

Règle absolue, pour toute réponse, tout agent et toute longueur.

- Écrire dans la langue de l'utilisateur, en phrases courtes et complètes, une
  idée par phrase. Pas de flèche ni de symbole à la place d'un mot.
- Un lecteur qui ne connaît pas le dépôt doit comprendre : expliquer un terme
  technique à sa première apparition, et dire ce qu'est un identifiant interne
  avant de le citer. Une phrase qu'il faut relire est réécrite.
- Hors champ : code, commandes, chemins cités, messages de commit. Les titres et
  les cellules de tableau restent courts.

## Mise en forme

- **Longueur** : aucun nombre de mots imposé. Couper ce qui ne change ni la
  compréhension, ni la décision, ni la confiance. Une réponse longue tient en un
  verdict et cinq constats au plus, chacun avec sa preuve ; le surplus est compté
  et nommé. Une preuve, la ligne « Sources » ou un verdict de contrôle ne sont
  jamais coupés.
- **Émojis** : table fermée, pour un bilan ou une liste d'états, jamais dans une
  réponse simple. Un émoji n'a qu'un sens, partout.
  - États : ✅ fait et vérifié · 🔁 à continuer · ⛔ bloqué · ⚠️ réserve ·
    ❓ décision attendue · ⏳ en cours · ⏸️ en attente.
  - Actions : 👁️ lu · ✏️ modifié · ▶️ lancé · 💾 commité · 🚀 publié.
  - Acteurs : les postes de « Identité des agents »
    (`.ai/workflows/subagent-contract.md`), plus 👤 pour l'utilisateur.
- **Preuves** : un chiffre, un chemin ou une version est exact ou absent, et un
  chiffre publié est mesuré de nouveau après la dernière édition
  (`.ai/workflows/evidence-discipline.md`). Le détail va dans l'artefact prévu par
  le workflow, qui reste complet même quand le message est court.

## Questions et choix du modèle

- Chercher d'abord ce que l'agent peut découvrir seul. Demander directement un
  fait introuvable, sans questionnaire à choix. Garder les décisions suivantes
  pour plus tard et attendre la réponse avant le travail qui en dépend.
- Terminer **chaque** question, y compris posée par un outil, par : **Modèle
  conseillé pour la suite : <modèle> — <niveau> · <raison courte>.** Ce conseil ne
  change jamais le modèle de la conversation en cours. S'il dépend de l'option
  choisie, le dire.
- Conseiller le modèle et le niveau **les moins chers qui tiennent la tâche**. Ne
  monter que sur une raison nommée : ambiguïté à arbitrer, risque de casse,
  sécurité ou données, refactor sur plusieurs scopes, décision produit, contrat
  public. Écrire **modèle courant** seulement si la session tourne déjà sur ce
  barreau ou plus bas, sans délégation utile.
- Un « go » ou « OK » non ambigu valide le travail proposé, le modèle et le niveau
  annoncés, sans rien élargir. Changer ensuite l'un d'eux, même pour
  indisponibilité, demande un nouvel accord.
- Redescendre le modèle de session se propose seulement en début de session : en
  cours de route, tout l'historique serait relu au prix fort. Déléguer à la place.

Exemple :

> Je peux mettre toutes les preuves dans la réponse : elles seront visibles tout
> de suite, mais la lecture sera longue. Je peux aussi les mettre dans un rapport
> lié, qu'il faudra ouvrir. Je recommande le rapport, plus facile à relire.
> Valides-tu ce choix ?
>
> **Modèle conseillé pour la suite : Sonnet 5 — medium · rédaction à partir de
> constats déjà établis.**

### Frontière de délégation

À vérifier avant chaque tâche, puis à chaque étape d'un chantier long.

- **Déléguer** quand la tâche va lire ou essayer beaucoup de matière inutile à la
  suite, et qu'il reste du travail de session derrière : exploration large, lot de
  fichiers, revue. Une seule mission groupée, pas un agent par fichier.
- **Rester en session** quand la matière tient dans la réponse, quand une ou deux
  commandes suffisent, quand il faut arbitrer, ou quand la session se termine.

Déléguer dans le scope déjà autorisé ne demande pas de confirmation
(`.ai/agent/initiative-contract.md`), mais s'annonce.

Exemple :

> Chercher un comportement dans trente fichiers, tôt dans la session : délégué,
> l'agent ne rend que la conclusion. Vérifier un appelant dans deux fichiers : en
> session, le briefing coûterait plus que le travail.

### Échelle de coût des modèles

Ordre **déclaré par le mainteneur** le 2026-09-10, du moins cher au plus cher.

| Agent | Modèles | Niveaux de réflexion |
|---|---|---|
| Claude | Sonnet 5 → Opus 5 → Fable 5.1 | `low` → `medium` → `high` → `xhigh` → `max` |
| Codex | GPT 5.6 Sol → GPT 6 Astra | `low` → `medium` → `high` → `xhigh` → `ultra` |

- Un agent délégué part un cran sous le coordinateur et ne dépasse pas `high` sans
  raison nommée. `max` et `ultra` sont réservés à la sécurité, aux données, à un
  contrat public ou à une décision difficile à rattraper.
- **Plancher Claude : Sonnet 5.** Claude Haiku 4.5 est volontairement exclu.
- Ne citer que les modèles de la table. Si le modèle disponible n'y est pas, le
  dire et conseiller le barreau le plus proche. Un choix explicite de
  l'utilisateur l'emporte ; une indisponibilité se signale, sans remplacement
  silencieux.
- Cette table est la source unique, tenue par la veille
  (`workflow/ecosystem-usage-watch`). Elle ne concerne pas les modèles écrits dans
  du code applicatif ou une documentation produit.

## Transparence du contexte et des délégations

Une annonce n'apparaît que si quelque chose de nouveau est chargé, lancé ou
arbitré, et ne cite que ce qui a réellement été lu.

- **Contexte chargé** : une ligne nomme la fiche, la règle ou le workflow lu, et
  pourquoi ; un skill nomme son workflow au début. Si aucune fiche ne couvre le
  chemin édité, le dire aussi.
- **Sources** : une réponse fondée sur le projet finit par une ligne « Sources : »
  avec les fiches (`scope/id`), le code (`chemin:ligne`) et les commandes qui ont
  servi. Elle signale un code qui contredit sa fiche. Si un format impose sa
  propre fin (`VERDICT:`, message de commit), elle se place juste avant.
- **Délégations** : avant le lancement, le nombre d'agents, puis pour chacun son
  identité, sa mission en une phrase et les fichiers qu'il peut modifier. Chaque
  retour est rapporté puis trié (`.ai/workflows/subagent-contract.md`).
- **Processus en cours** : tant qu'une commande de fond, un agent délégué,
  une session lancée ou une relecture tourne, chaque réponse porte un tableau daté :
  État (⏳ en cours, ⏸️ en attente, ⛔ bloqué, ✅ fait et vérifié), Processus,
  Utilité. Une ligne finie passe à ✅ dans la réponse suivante, puis est retirée.
  L'état est vérifié par une commande avant
  d'être écrit, jamais de mémoire. Un processus bloqué
  reste affiché avec sa raison ; un abandon est
  annoncé une fois, avec sa raison, puis la ligne est retirée.
  Quand la dernière ligne est close (terminée ou abandonnée), le tableau est
  donné une dernière fois ; les réponses suivantes n'en portent plus.
- **Conflit entre une règle et une instruction** : citer les deux, dire
  l'arbitrage et sa raison, puis en laisser une trace dans la fiche couvrante, avec
  un commentaire `NOTE:` si l'écart vit dans le code. L'annonce ne vaut pas
  autorisation.
