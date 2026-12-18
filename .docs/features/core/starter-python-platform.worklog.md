# Worklog — core/starter-python-platform

## 2026-12-01 — Création avec le socle Python (lot 09)

- Fiche de capacité des briques transverses du back Python (`src/app/platform`), sur le modèle de `core/starter-dotnet-platform`.
- Recherche de réutilisation : `features-search.sh` ne propose que `core/starter-go-platform` et `core/starter-dotnet-platform` (autres environnements, non réutilisables) ; aucun code Python hors du socle. Choix : créer.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-starter-python-api.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `starter-python-platform/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Briques transverses du back Python sous `src/app/platform`, une seule implémentation chacune (REU-1).

### Commit suggéré
docs(core): clôturer la fiche starter-python-platform
