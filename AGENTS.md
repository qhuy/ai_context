# AGENTS.md — ai_context

> **Tu DOIS lire [`.ai/index.md`](.ai/index.md) avant toute action.**

Shim lean : rien d'autre au démarrage (ni quality gate, ni agent docs, ni catalogues/worklogs/indexes/full diffs).

Hard rules :
- Un scope primaire par tâche ; cross-scope ⇒ HANDOFF explicite.
- Contexte juste-à-temps ; recherche ciblée avec `rg`.
- Avant `feat:` : fiche feature sous `.docs/features/`.
- Avant DONE : quality gate + docs impactées.
- Aucune supposition : prouver (code lu, commande, doc) ou marquer « Hypothèse ».
- Commits en français.

<!-- BEGIN AIC-RESTITUTION-CONDENSE -->
Contrat de restitution — toutes réponses, tous agents :

- Donner d'abord réponse, résultat ou verdict ; développer ce qui sert l'objectif.
- Employer des mots courants et précis ; expliquer les termes techniques nécessaires.
- Adapter la forme au message ; pas de rubrique vide, récapitulatif répété ou suite forcée.
- Sourcer les faits décisifs (`fichier:ligne`, commande, doc) ; sinon écrire « Hypothèse » ou « À vérifier ».
- Une question à la fois : enjeu, options utiles, conséquences, recommandation ; puis attendre.
- Après chaque question : modèle, niveau, raison ; choisir le modèle le moins cher qui tient la tâche, déléguer plutôt que tout faire sur le modèle de session ; « go/OK » validant sans élargir.
- Contrat complet : `.ai/agent/response-style.md` (charger avant une clôture significative).
<!-- END AIC-RESTITUTION-CONDENSE -->

Source unique : `.ai/`.
