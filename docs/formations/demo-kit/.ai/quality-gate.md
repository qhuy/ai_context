# Quality gate (version simplifiée)

À appliquer avant de dire « terminé ».

1. Diff ciblé : relis `git diff --stat` puis uniquement les fichiers modifiés, jamais le diff complet d'un coup.
2. Tests verts : lance `python3 -m unittest discover -s tests` et cite le résultat.
3. Décision d'impact documentaire, à écrire en une phrase :
   - A : la fiche feature doit changer dans ce commit (nouveau comportement ou contrat modifié) ;
   - B : la fiche n'a pas à changer, mais une ligne est ajoutée au worklog (correction, refactor) ;
   - C : aucun impact documentaire, avec la raison.
4. Commit en français, au format `type: résumé` (par exemple `fix: appliquer les remises sur les grosses commandes`).
