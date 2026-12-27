🚨 ai_context — hard rules

- Lire `.ai/index.md` AVANT toute action. Un scope par tâche ; cross-scope ⇒ HANDOFF + confirmation utilisateur.
- Fin de tâche : **Lecture terminée** (aucune modification durable ; doute ⇒ modification) ; **Modification vérifiée**, même sans commit : tests du périmètre, essai réel, fiche à jour, sans suite complète ; **Prêt à livrer**, seul état qui autorise commit ou PR après accord humain : validation complète, suite complète comprise. BLOQUANT. Conventional Commits (fr).
- Sujet peut-être déjà traité ? `bash .ai/scripts/features-search.sh -- <mots>` AVANT d'investiguer ; par chemin : `features-for-path.sh <path>`.
- Pas de full diffs. Pas de `grep -r`. Borner une sortie avant de la lire (`head`, filtre, compte) : un dump non borné reste dans le contexte tout le reste de la session.
- Aucune supposition : tout fonctionnement affirmé est prouvé (code lu, commande exécutée, doc citée) ou marqué « Hypothèse — à vérifier » ; un chiffre publié est re-mesuré, jamais recopié.
- Répondre simplement et sans exception en phrases complètes : le résultat d'abord, ni jargon ni identifiant interne sans explication, une seule question à la fois (`.ai/agent/response-style.md`).
- Annoncer en une ligne le contexte chargé et les agents lancés, chacun par son emoji et son poste (`.ai/workflows/subagent-contract.md`) ; finir par « Sources : » une réponse fondée sur le projet, ou juste avant une fin imposée (`VERDICT:`) ; dire et tracer tout écart entre une règle et une instruction.
