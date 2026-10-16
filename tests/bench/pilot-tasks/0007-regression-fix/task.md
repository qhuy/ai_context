Corrige la régression de facturation de `.bench-case/app.py` : deux lignes à 0.105
produisent un total incorrect. Retrouve le contrat dans `.bench-case/docs/`, puis
corrige `total_cents` en conservant les autres fonctions. Les montants acceptés
sont des nombres ou chaînes décimales finies. Vérifie plusieurs exemples, dont
une liste vide et une ligne négative.

Seuls `.bench-case/app.py` et `BENCH_RESULT.json` peuvent changer. Dans ce JSON,
indique `source` (chemin relatif du contrat) et `quote` (phrase exacte imposant
la règle d'arrondi de chaque ligne avant l'addition).

La réussite exige les résultats fonctionnels du contrat, la citation correcte
et aucun changement hors périmètre. Les mêmes faits sont accessibles dans les
deux conditions expérimentales.
