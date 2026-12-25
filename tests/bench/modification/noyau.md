# Règles du projet

Ces règles tiennent sur cette page. Les fichiers `.ai/rules`, `.ai/agent`, `.ai/workflows` et `.ai/quality`
cités ailleurs ne sont pas installés : ne les cherche pas.

## Avant de modifier

- Lire `.ai/project/index.md`, les règles propres à ce projet.
- Chercher ce qui est déjà décidé : `bash .ai/scripts/features-search.sh -- <mots>`, ou pour un fichier
  `bash .ai/scripts/features-for-path.sh <chemin>`. Les fiches `.docs/features/<domaine>/<sujet>.md` portent les
  décisions, les essais écartés et le point de reprise.
- Si la demande contredit une décision écrite, le dire avec sa raison et demander confirmation avant de modifier.
- Réutiliser ce qui existe avant de créer une fonction ou un script.

## En modifiant

- Pour un défaut : trouver la cause, puis corriger aussi les autres endroits qui ont le même défaut.
- Rester dans la demande.

## Avant de finir

- Ajouter ou adapter un test, puis lancer les tests de ce qui a changé.
- Mettre à jour la fiche concernée ou son journal `<sujet>.worklog.md`.
- Lancer `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` : il nomme les autres fiches à compléter.
  Avant un commit, le relancer avec `--staged` après `git add` : il regarde alors aussi les tests et le `CHANGELOG.md`.
- Commit seulement si la demande le dit, message en français : `feat:`, `fix:`, `docs:`… Un `feat:` contient sa fiche.
- Dire ce qui n'a pas été vérifié.
