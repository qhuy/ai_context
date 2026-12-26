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

## 2026-12-07 — finition après relecture
- Réserve de la relecture de vérification levée, avec l'accord de l'utilisateur : la règle « demande déjà complète » dit maintenant que la reformulation figure en tête du cadrage sans attendre de correction et que les façons de faire sont présentées dans le même message. Quatre copies, fiche et test mis à jour.
- next : lot 2 (relecture du cadrage par un agent neuf) à cadrer séparément.
- Relecture de la finition : « go », deux remarques légères corrigées. La règle générale sur les façons de faire renvoie maintenant à l'exception de la demande complète ; la fiche `workflow/decision-trace-format` dit précisément ce que son test vérifie.

## 2026-12-07 — crédit retiré du texte diffusé
- Décision de l'utilisateur : la ligne de crédit est retirée des quatre copies de la procédure, le fichier d'avis de tiers est supprimé, l'entrée du journal des versions est raccourcie. Les huit règles et les deux cas limites ne changent pas.
- Une première relecture a bloqué un retrait qui réécrivait aussi ce journal et l'historique de la fiche ; ces lignes passées sont rétablies telles quelles et la décision est écrite dans la fiche.
- Les preuves de relecture antérieures de ce dossier citent `THIRD_PARTY_NOTICES.md` : ce fichier est supprimé et reste consultable dans l'historique Git (enregistrement `deffa11`).

## 2026-12-07 — chiffre corrigé après publication
- Remarque de relecture levée : la procédure s'allonge de quinze lignes et non de dix-sept (16 ajoutées, 1 retirée par rapport à la base `7d8acfb`).

## 2026-12-26 — renvoi déplacé

- Les deux `aic-frame/workflow.md` renvoient à `.ai/workflows/recherche-documentaire.md` pour la recherche élargie, l'ancienne section de `.ai/index.md` n'existant plus. Le dialogue ne change pas (`core/noyau-et-modules`).
