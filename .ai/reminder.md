🚨 ai_context — hard rules

- Lire `.ai/index.md` AVANT toute action (séquence de chargement y est décrite).
- Un scope par tâche ; cross-scope ⇒ HANDOFF + confirmation utilisateur.
- Toute feature DOIT exister sous `.docs/features/<scope>/<id>.md` avant `feat:`.
- Fin de tâche : **Lecture terminée** (aucune modification durable du dépôt ; caches et temporaires des lectures exclus ; doute ⇒ modification) sans validation de livraison ; **Modification vérifiée** (même sans commit) : gate proportionnée (tests du périmètre), sans suite complète ; **Prêt à livrer** (seul état qui autorise commit ou PR, après accord humain) : validation complète, suite complète comprise ; les deux : evidence (build/tests) + feature à jour — BLOQUANT. Conventional Commits (fr).
- Sujet peut-être déjà traité ? `bash .ai/scripts/features-search.sh -- <mots>` AVANT d'investiguer ; par chemin : `features-for-path.sh <path>`.
- Pas de full diffs. Pas de `grep -r`. Borner une sortie avant de la lire (`head`, filtre, compte) : un dump non borné reste dans le contexte tout le reste de la session.
- Aucune supposition : tout fonctionnement affirmé est prouvé (code lu, commande exécutée, doc citée) ou marqué « Hypothèse — à vérifier » ; un chiffre publié est re-mesuré, jamais recopié.
- Restitution : réponse adaptée à l'objectif, précise et sourcée, en langue humaine simple et claire pour tout texte adressé à l'utilisateur, sans exception ; aucun jargon ni identifiant interne sans explication, aucune rubrique vide ni suite forcée (`.ai/agent/response-style.md`).
- Transparence : annonce en une ligne le contexte chargé (fiche, règle, workflow) et les sous-agents lancés, chacun désigné par son emoji et son poste (`.ai/workflows/subagent-contract.md`) ; une réponse fondée sur le projet porte une ligne « Sources : » (fiches, code, commandes réellement utilisés), en fin de réponse ou juste avant une fin imposée (`VERDICT:`) ; tout écart entre une règle et une instruction est annoncé, arbitré et tracé.
