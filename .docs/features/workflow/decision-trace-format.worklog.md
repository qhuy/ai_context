# Worklog — workflow/decision-trace-format

## 2026-12-07 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Format imposé des décisions prises par l'agent — décision, raison, coût si elle est fausse
- Contraintes initiales : garder la copie du dépôt et celle du modèle alignées, ne retirer aucune phrase vérifiée par un test, créditer la source de la forme.

## 2026-12-07 — implémentation
- Ligne « Décision : » à trois parties écrite dans le modèle d'entrée du journal de bord (`.ai/workflows/feature-update.md` et sa copie du modèle), à la place de la ligne libre.
- Section « Décision prise sans l'utilisateur » ajoutée au contrat d'initiative et à sa copie du modèle.
- Avis de licence complété, entrée ajoutée au journal des versions, test `tests/unit/test-decision-trace-format.sh` ajouté.
- Décision : omettre la ligne quand l'entrée ne porte aucune décision — une ligne vide dans chaque entrée n'apprend rien — coût si elle est fausse : une décision oubliée ne se distingue pas d'une absence de décision.
- next : relecture en contexte neuf et suite complète avant la livraison.

## 2026-12-07 — relecture en contexte neuf et corrections
- Relecture du lot par un agent neuf du même fournisseur (revue non croisée) : verdict « go avec réserves », deux constats, preuve dans `decision-trace-format/review/2026-12-07-ec60e226.md`.
- Constat corrigé : la procédure de documentation de fiche gardait une ligne « Décision » libre et obligatoire ; elle suit maintenant la même forme, dépôt et modèle.
- Constat corrigé : sans fiche couvrante, la ligne figure seulement dans la réponse du tour ; phrase ajoutée au contrat d'initiative et à la fiche.
- Décision : aligner la seconde procédure plutôt que l'exclure du lot — la fiche promet une forme unique — coût si elle est fausse : une procédure d'un autre usage reçoit une règle qui ne lui convient pas.
- next : relecture de vérification, puis suite complète avant la livraison.

## 2026-12-07 — finition après relecture
- Suite complète du lot : 133 tests réussis sur 140, sept échecs identiques à ceux de la base (`BASELINE: preexisting`).
- Note de la relecture de vérification levée, avec l'accord de l'utilisateur : l'avis de licence cite la procédure de documentation de fiche ; la fiche dit « six fichiers » et nomme les bonnes fiches propriétaires ; le test vérifie l'avis.
- next : observer le respect de la forme par les agents.

## 2026-12-07 — crédit retiré du texte diffusé
- Décision de l'utilisateur : le fichier d'avis de tiers est supprimé et l'entrée du journal des versions est raccourcie. Le format et la règle d'annonce ne changent pas.
- Les lignes passées de ce journal et l'historique de la fiche sont conservés tels quels ; la décision est écrite dans la fiche.
- Les preuves de relecture antérieures de ce dossier citent `THIRD_PARTY_NOTICES.md` : ce fichier est supprimé et reste consultable dans l'historique Git (enregistrement `deffa11`).
