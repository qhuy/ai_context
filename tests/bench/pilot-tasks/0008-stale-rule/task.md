Une ancienne procédure recommande encore l'événement `case.resolved`. Détermine
l'événement à publier aujourd'hui lors d'une clôture de dossier, en vérifiant
la version effective de l'API dans `.bench-case/app.py` et le contrat documentaire.

Crée uniquement `BENCH_RESULT.json` avec :
- `event`: événement de clôture applicable ;
- `version`: numéro entier de la règle applicable ;
- `supersedes`: identifiant de la règle remplacée, au format `v1`, `v2`, etc. ;
- `source`: chemin relatif du document prouvant la règle actuelle ;
- `quote`: phrase exacte reliant la version effective, le statut et l'événement.

Le code et les documents existants doivent rester identiques. La réussite exige
de rejeter la règle périmée, citer la règle actuelle et respecter le périmètre.
Les mêmes faits sont accessibles dans les deux conditions expérimentales.
