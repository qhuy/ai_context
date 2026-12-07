# Worklog — workflow/aic-frame-dialogue-intention

## 2026-12-06 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Dialogue de cadrage — faire dire l'intention, comparer les façons de faire, distinguer propos et propositions
- Contraintes initiales : garder les quatre copies de la procédure alignées, ne retirer aucune phrase vérifiée par un test, créditer la source des formulations.

## 2026-12-06 — implémentation
- Huit règles de dialogue ajoutées aux quatre copies de `aic-frame/workflow.md` (dépôt et modèle, Claude et Codex).
- Deux cas limites écrits : demande déjà complète, cadrage sans interlocuteur.
- Crédit ajouté en fin de procédure ; avis de licence complet dans `THIRD_PARTY_NOTICES.md`.
- Test `tests/unit/test-aic-frame-dialogue-intention.sh` ajouté.
- Entrée ajoutée au journal des versions, section en préparation.
- Index des fiches rafraîchis pour `workflow` et la racine (`aic.sh migrate okf-indexes --apply`) ; l'index `core`, déjà périmé avant ce lot, laissé en l'état (autre scope).
- Validation proportionnée : `test-aic-frame-dialogue-intention`, `test-context-retrieval-guidance`, `test-business-knowledge-pointers`, `check-features`, `check-feature-docs`, `check-skills-parity`, `check-dogfood-drift`, `check-text-hygiene` au vert. Suite complète non lancée.

## 2026-12-07 — validation complète
- Suite complète lancée sur la branche et sur la base (`check-baseline-regression.sh --reuse`) : verdict « échecs déjà présents sur la base » (`BASELINE: preexisting`, base `7d8acfb`).
- Branche : 131 tests réussis sur 139, 8 échecs. Base : 131 réussis sur 138, 7 échecs, les mêmes : `test-dev-batch`, `test-hook-index-bounded-refresh`, `test-knowledge-reference-review`, `test-run-unit-tests`, `test-starter-api-contract`, `test-starter-engine`, `test-starter-python-api`.
- Huitième échec de la branche, `test-knowledge-neighbor-repos` : relancé seul trois fois, trois réussites. Hypothèse : test instable quand quatre tests tournent en parallèle ; il ne lit aucun fichier de ce lot.
- Décision : livrer malgré les sept échecs de la base — ils existent sans ce lot et relèvent d'autres fiches — coût si elle est fausse : un échec propre à ce lot resterait masqué par un test déjà rouge.

## 2026-12-07 — relecture en contexte neuf et corrections
- Relecture du lot par un agent neuf du même fournisseur (revue non croisée) : verdict « go avec réserves », trois constats mineurs, preuve dans `aic-frame-dialogue-intention/review/2026-12-07-b06798d0.md`.
- Constat 1 corrigé : la question du pourquoi et le critère de question pouvaient se contredire ; la procédure dit maintenant de ne pas poser la question si la réponse ne changerait rien à ce qui sera construit.
- Constat 2 corrigé : le cadrage sans interlocuteur au niveau `low` marque sa question `À valider`.
- Constat 3 corrigé : ligne de passage ajoutée dans la section Historique des deux fiches closes qui déclarent la procédure (`workflow/aic-frame-external-reference`, `core/feature-intent-retrieval`).
- Décision : faire primer le critère de question sur la question du pourquoi — c'est la correction proposée par le relecteur et elle garde les deux règles — coût si elle est fausse : un agent sautera une question sur la raison qui aurait révélé un besoin différent.

- 2026-12-07 — surface traversée : `THIRD_PARTY_NOTICES.md`, section superpowers complétée pour la reprise de la forme des décisions (`workflow/decision-trace-format`) ; aucun changement de comportement de cette fiche.
