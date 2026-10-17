# Cadre de lecture de l’audit — 17 octobre 2026

Les analyses préparatoires sont consolidées dans le
[rapport final](../reports/2026-10-17-ai-context-hermes-audit.md). Ce fichier
conserve les exigences de lecture, sans dupliquer les conclusions.

- La matrice devait finir et ses preuves être vérifiées avant tout verdict global.
- Les échecs de tâche et dépassements de délai devaient rester dans la métrique
  principale ; les diagnostics secondaires ne devaient pas les transformer en succès.
- Le traitement et les entrées ne devaient pas être corrigés après observation
  des premiers résultats. Le premier démarrage incohérent restait séparé.
- L’effet mesuré concernait la couche complète dans le profil retenu, pas
  seulement la recherche dans le Feature Mesh.
- Les quatre mêmes exercices synthétiques dans deux dépôts ne constituaient
  pas deux validations sur des applications réelles indépendantes.
- La comparaison devait distinguer succès complet, fonction, provenance,
  périmètre, durées et compteurs partiels, avec appariement par scénario, dépôt
  et répétition. Une mesure manquante restait manquante.
- Ni Hermes, ni une compaction réelle, ni une acquisition et réutilisation de
  leçon n’étaient exécutés par ces 48 cellules.
- Les sources Hermes devaient être épinglées à une version relue ; la référence
  corrigée est le tag v0.21.7, commit `71d34bad1045610252eda02ee79549436896e784`.
- Les corrections et intégrations possibles dans d’autres périmètres étaient
  des reprises proposées, sans installation ni implémentation pendant l’audit.

Les analyses en lecture seule ont couvert la méthode et les deux échecs, les
capacités du code AI Context, la portabilité de ses procédures et les sources
officielles Hermes. Le registre de clôture est
`.docs/pilots/2026-10-17-ai-context-hermes.md`.
