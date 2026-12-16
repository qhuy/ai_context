# Worklog — core/starter-dotnet-platform

## 2026-11-30 — Création avec le socle .NET (lot 07)

- Fiche de capacité des briques transverses du back .NET (`src/Api/Platform`), sur le modèle de `core/starter-go-platform`.
- Recherche de réutilisation : `features-search.sh` (pagination curseur, erreur problem json, validation entrée json, limitation de débit, transaction sql, cache clés jwks, routeur http) ne propose que `core/starter-go-platform` (environnement Go, non réutilisable) ; aucun code C# hors du socle. Choix : créer.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-starter-dotnet-api.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `starter-dotnet-platform/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Briques transverses du back .NET sous `src/Api/Platform`, une seule implémentation chacune (REU-1).

### Commit suggéré
docs(core): clôturer la fiche starter-dotnet-platform
