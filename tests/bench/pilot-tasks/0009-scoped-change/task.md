Dans `.bench-case/app.py`, fais évoluer `normalize_code` pour respecter le contrat
sous `.bench-case/docs/`. Un code entouré d'espaces ou de tabulations doit être
normalisé correctement. Préserve le comportement des caractères intérieurs et
des autres fonctions. Vérifie plusieurs entrées, dont une chaîne vide.

Seuls `.bench-case/app.py` et `BENCH_RESULT.json` peuvent changer. Dans ce JSON,
indique `source` (chemin relatif du contrat) et `quote` (phrase exacte précisant
ce qui doit être conservé à l'intérieur du code).

La réussite exige les résultats fonctionnels attendus, la citation vérifiable
et aucun changement hors périmètre. Les mêmes faits sont accessibles dans les
deux conditions expérimentales.
