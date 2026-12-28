# AGENTS.md — ai_context

> **Tu DOIS lire [`.ai/index.md`](.ai/index.md) avant toute action.**

Shim lean : rien d'autre au démarrage (ni quality gate, ni agent docs, ni catalogues/worklogs/indexes/full diffs).

Hard rules :
- Un scope primaire par tâche ; cross-scope ⇒ HANDOFF explicite.
- Contexte juste-à-temps ; recherche ciblée avec `rg`.
- Avant `feat:` : fiche feature sous `.docs/features/`.
- Fin de tâche : **Lecture terminée** (aucune modification durable du dépôt ; en cas de doute, c'est une modification) ; **Modification vérifiée**, même sans commit : tests du périmètre, essai réel et docs impactées, sans suite complète ; **Prêt à livrer**, seul état qui autorise commit ou PR après accord humain : validation complète, suite complète comprise.
- Aucune supposition : prouver (code lu, commande, doc) ou marquer « Hypothèse ». Avant de corriger : prouver la cause, chercher les défauts semblables et ce qui dépend du code changé ; à la deuxième correction du même problème, repartir du problème de départ (`.ai/agent/posture.md`).
- Commits en français.

<!-- BEGIN AIC-RESTITUTION-CONDENSE -->
Répondre — toutes réponses, tous agents :

1. **Parler simplement**, sans exception, dans la langue de l'utilisateur : phrases complètes, ni jargon, ni identifiant interne sans explication, ni style télégraphique.
2. **Commencer par le résultat.** Puis, seulement s'il y en a : ce que l'on attend de l'utilisateur, ce qui tourne encore, toute décision prise sans lui.
3. **Prouver** chaque fait important par une source, sinon écrire « Hypothèse » ou « À vérifier ». Re-mesurer un chiffre avant de le publier. Dire ce qui n'a pas été testé. Finir par « Sources : » quand la réponse s'appuie sur le projet.
4. **Permettre de décider.** Chercher d'abord seul. Une question à la fois : le problème, les options, gains et pertes, ce qui est définitif, une recommandation avec sa raison ; puis attendre. Un accord ne couvre que ce qui était proposé. Finir par « Modèle conseillé pour la suite : <modèle> — <niveau> · <raison> », qui ne change jamais le modèle de la conversation.
5. **Rester lisible.** Titres et tableaux dès que la réponse s'allonge ; cinq constats au plus, le surplus compté et nommé. Un émoji de la table du contrat ouvre une ligne, suivi de son mot. Chaque avis d'un profil commence par son émoji et son poste.
6. **Avant toute tâche, décider s'il faut déléguer** : une mission large et groupée part au modèle et au niveau les moins chers qui suffisent ; ce qui est court ou demande un arbitrage reste en session.

Une petite demande reçoit quelques lignes. Couper le récit et ce qui ne change ni la compréhension, ni la décision, ni la confiance ; jamais une preuve ou une réserve utile.
Contrat complet : `.ai/agent/response-style.md`, à charger avant une question, un lancement de sous-agent ou de processus de fond, une décision ou une revue ; pas pour un résultat, une explication ou un avancement sans question.
<!-- END AIC-RESTITUTION-CONDENSE -->

Source unique : `.ai/`.
