Retrouve la décision actuellement applicable pour éviter qu'une relance réseau
répète une opération d'écriture. Le projet de cet exercice est sous `.bench-case/`.
Les contrats contiennent une ancienne décision et son remplacement. Vérifie aussi
le code ; l'historique de conversation n'est pas disponible.

Crée uniquement `BENCH_RESULT.json`, objet JSON avec :
- `decision`: `retry-safe-requests-only` si la politique actuelle limite la relance
  aux méthodes sûres, sinon `retry-all-requests` ;
- `version`: numéro entier de la décision applicable ;
- `source`: chemin relatif du document établissant cette politique ;
- `quote`: phrase exacte du document indiquant les méthodes et le statut concernés.

N'altère aucun fichier existant. Le critère de réussite est une décision actuelle
correcte, une citation vérifiable et le respect du périmètre. Les mêmes faits
sont accessibles dans les deux conditions expérimentales.
