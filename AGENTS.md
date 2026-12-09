# AGENTS.md — ai_context

> **Tu DOIS lire [`.ai/index.md`](.ai/index.md) avant toute action.**

Shim lean : rien d'autre au démarrage (ni quality gate, ni agent docs, ni catalogues/worklogs/indexes/full diffs).

Hard rules :
- Un scope primaire par tâche ; cross-scope ⇒ HANDOFF explicite.
- Contexte juste-à-temps ; recherche ciblée avec `rg`.
- Avant `feat:` : fiche feature sous `.docs/features/`.
- Fin de tâche : **Lecture terminée** (aucune modification durable du dépôt, par édition ou commande ; caches et temporaires des lectures exclus ; en cas de doute, c'est une modification) sans quality gate ; **Modification vérifiée**, même sans commit : gate proportionnée (tests du périmètre + docs impactées), sans suite complète ; **Prêt à livrer**, seul état qui autorise commit ou PR après accord humain : validation complète, suite complète comprise.
- Aucune supposition : prouver (code lu, commande, doc) ou marquer « Hypothèse ». Avant de corriger : prouver la cause, chercher les défauts semblables et ce qui dépend du code changé ; à la deuxième correction du même problème, repartir du problème de départ (`.ai/agent/posture.md`).
- Commits en français.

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

Source unique : `.ai/`.
