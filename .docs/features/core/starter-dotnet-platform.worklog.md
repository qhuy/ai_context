# Worklog — core/starter-dotnet-platform

## 2026-11-30 — Création avec le socle .NET (lot 07)

- Fiche de capacité des briques transverses du back .NET (`src/Api/Platform`), sur le modèle de `core/starter-go-platform`.
- Recherche de réutilisation : `features-search.sh` (pagination curseur, erreur problem json, validation entrée json, limitation de débit, transaction sql, cache clés jwks, routeur http) ne propose que `core/starter-go-platform` (environnement Go, non réutilisable) ; aucun code C# hors du socle. Choix : créer.
