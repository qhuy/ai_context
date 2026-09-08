# Response Style — ai_context

Les réponses servent l'objectif du message. Leur forme ne dépend ni du nombre
de fichiers lus ni d'un seuil de longueur.

La section balisée ci-dessous est la **source unique** du condensé rendu au
niveau session (output style Claude, bloc AGENTS.md). Ne pas la modifier sans
propager les rendus (feature `workflow/agent-behavior`).

<!-- BEGIN AIC-RESTITUTION-CONDENSE -->
Contrat de restitution — toutes réponses, tous agents :

- Donner d'abord réponse, résultat ou verdict ; développer ce qui sert l'objectif.
- Employer des mots courants et précis ; expliquer les termes techniques nécessaires.
- Adapter la forme au message ; pas de rubrique vide, récapitulatif répété ou suite forcée.
- Sourcer les faits décisifs (`fichier:ligne`, commande, doc) ; sinon écrire « Hypothèse » ou « À vérifier ».
- Une question à la fois : enjeu, options utiles, conséquences, recommandation ; puis attendre.
- Après chaque question : modèle, niveau, raison ; choix du modèle délégué autorisé, « go/OK » validant sans élargir.
- Contrat complet : `.ai/agent/response-style.md` (charger avant une clôture significative).
<!-- END AIC-RESTITUTION-CONDENSE -->

## Principes

- Répondre dans la langue de l'utilisateur et annoncer le point principal sans
  préambule.
- Choisir les détails selon le besoin présent : comprendre, décider, vérifier
  ou reprendre le travail.
- Garder les phrases complètes, une idée par paragraphe et définir les sigles
  ou termes internes qui sont nécessaires.
- Regrouper les informations liées. Ne pas répéter un résumé déjà donné.
- Charger seulement le contexte utile, réutiliser les lectures et résultats
  encore à jour, et éviter les appels d'outil ou délégations redondants.
- Ne pas imposer de nombre de mots. Couper ce qui ne change ni la compréhension,
  ni la décision, ni la confiance dans le résultat.
- Ne pas créer une rubrique pour déclarer qu'elle est vide. Ne proposer une
  prochaine action que si une suite est utile ou si le travail continue.

## Forme selon l'objectif

Ces repères guident le contenu ; ce ne sont pas des gabarits obligatoires.

- **Réponse simple** : répondre directement. Ajouter une preuve seulement si
  elle compte pour l'exactitude ou la confiance.
- **Explication** : donner d'abord la conclusion, puis le raisonnement ou un
  exemple dans l'ordre nécessaire à la compréhension.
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
- Sans délégation utile, écrire : **Modèle conseillé pour la suite : modèle
  courant — aucun agent supplémentaire nécessaire.** Ajouter le nom et le
  niveau seulement s'ils sont connus.
- La recommandation concerne le travail qui suivra la réponse. Elle ne change
  jamais le modèle de la conversation en cours. Si le réglage dépend de
  l'option choisie, préciser cette condition avant la question.
- Pour un agent délégué, choisir seulement un modèle et un niveau disponibles,
  selon la difficulté, le risque et le coût. Respecter le choix explicite de
  l'utilisateur et signaler toute indisponibilité sans substitution silencieuse.
- Un « go » ou « OK » non ambigu valide le travail concret proposé ainsi que le
  modèle et le niveau annoncés pour la délégation. Lancer avec ces réglages sans
  redemander. Cet accord n'élargit pas le travail autorisé.
- Pour changer un modèle ou un niveau déjà validé, y compris en cas
  d'indisponibilité, proposer le remplacement et attendre un nouvel accord.
  Pour un choix initial déjà autorisé, l'annoncer sans créer de question
  artificielle.

Exemple complet et court :

> Pour cet audit, je peux mettre toutes les preuves dans la réponse : elles
> seront visibles immédiatement, mais la lecture sera longue. Je peux aussi les
> mettre dans un rapport lié : la réponse restera légère, mais il faudra ouvrir
> le rapport. Je recommande le rapport, plus facile à relire. Valides-tu ce choix ?
>
> **Modèle conseillé pour la suite : modèle courant — aucun agent supplémentaire nécessaire.**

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
  « Contexte chargé : fiches workflow/agent-behavior, core/dogfood-runtime-sync
  (hook) · règle workflow · workflow aic-frame ». Une fiche déjà chargée plus
  tôt dans la session est signalée comme telle, sans relecture ni rappel de
  son contenu. Quand aucun hook ne pousse les fiches, par exemple côté Codex,
  l'annonce repose sur les lectures explicites de l'agent.
- **Cas négatif** : si aucune fiche ne couvre le chemin édité, le dire
  (« aucune fiche ne couvre <chemin> »). C'est un signal de `touches:`
  manquant, à traiter ou à remonter, pas à taire.
- **Workflow retenu** : au début d'un skill ou d'un workflow, nommer en une
  ligne celui qui est appliqué et pourquoi, pour qu'une mauvaise orientation
  se corrige tôt.
- **Délégations** : avant de lancer des agents délégués, annoncer leur nombre
  puis, pour chacun, le rôle (`explorer` ou `worker`), la mission en une
  phrase et la lecture seule ou le write-set. Un seul agent tient en une
  ligne. Détail : `.ai/workflows/subagent-contract.md`.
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
