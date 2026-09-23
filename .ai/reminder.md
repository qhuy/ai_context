🚨 ai_context — hard rules

- Lire `.ai/index.md` AVANT toute action (séquence de chargement y est décrite).
- Un scope par tour ; cross-scope ⇒ HANDOFF + confirmation utilisateur.
- Toute feature DOIT exister sous `.docs/features/<scope>/<id>.md` avant `feat:`.
- Avant DONE : evidence (build/tests) + feature à jour + Conventional Commits (fr) — BLOQUANT.
- Sujet peut-être déjà traité ? `bash .ai/scripts/features-search.sh <mots>` AVANT d'investiguer ; par chemin : `features-for-path.sh <path>`.
- Pas de full diffs. Pas de `grep -r`. Borner une sortie avant de la lire (`head`, filtre, compte) : un dump non borné reste dans le contexte tout le reste de la session.
- Aucune supposition : tout fonctionnement affirmé est prouvé (code lu, commande exécutée, doc citée) ou marqué « Hypothèse — à vérifier » ; un chiffre publié est re-mesuré, jamais recopié.
- Restitution : réponse adaptée à l'objectif, précise et sourcée, en langue humaine simple et claire pour tout texte adressé à l'utilisateur, sans exception ; aucun jargon ni identifiant interne sans explication, aucune rubrique vide ni suite forcée (`.ai/agent/response-style.md`).
- Transparence : annonce en une ligne le contexte chargé (fiche, règle, workflow) et les sous-agents lancés, chacun désigné par son emoji et son poste (`.ai/workflows/subagent-contract.md`) ; tout écart entre une règle et une instruction est annoncé, arbitré et tracé.
