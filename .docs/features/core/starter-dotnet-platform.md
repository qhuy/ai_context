---
id: starter-dotnet-platform
scope: core
title: Briques transverses du socle .NET (src/Api/Platform)
status: active
type: contract
capabilities:
  - starter-dotnet/problem-errors
  - starter-dotnet/input-validation
  - starter-dotnet/cursor-pagination
  - starter-dotnet/sql-transaction
  - starter-dotnet/sql-migrations
  - starter-dotnet/http-route-table
  - starter-dotnet/http-middleware
  - starter-dotnet/rate-limit
  - starter-dotnet/http-server
  - starter-dotnet/metrics
  - starter-dotnet/structured-logging
  - starter-dotnet/config
description: "Capacités techniques uniques du back .NET généré : format d'erreur unique, validation des entrées JSON, pagination par curseur, transaction et migrations SQL, table des routes et middlewares, limitation de débit, serveur, métriques, journaux, configuration ; racine canonique src/Api/Platform."
keywords:
  - erreurs problem json uniques du back .NET
  - validation des entrées json du socle .NET
  - pagination par curseur keyset .NET
  - transaction sql unique Npgsql Dapper
  - limitation de débit par client ASP.NET Core
  - table des routes avec règle d'accès obligatoire
  - briques transverses src/Api/Platform
depends_on: []
touches:
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Errors/Problems.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Errors/DependencyUnavailableException.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Validation/JsonInput.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Paging/CursorPage.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Database/Database.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Database/Migrator.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Web/RouteTable.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Web/Middlewares.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Web/RateLimiter.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Web/HttpServer.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Web/Health.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Web/JsonResults.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Metrics/MetricsRegistry.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Logging/JsonLogFormatter.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform/Configuration/AppConfig.cs"
touches_shared:
  - tests/unit/test-starter-dotnet-api.sh
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/SharedKernel/Result.cs"
  - "template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/SharedKernel/TextRules.cs"
product: {}
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: standard
  requires:
    auth: false
    data: true
    ux: false
    api_contract: true
    rollout: false
    observability: true
progress:
  phase: review
  step: "briques livrées avec le socle .NET (lot 07) ; unicité prouvée par tests/unit/test-starter-dotnet-api.sh (REU-1)"
  blockers: []
  resume_hint: "Fiche de capacité du socle .NET ; toute nouvelle brique transverse du back .NET s'ajoute ici et sous src/Api/Platform."
  updated: 2026-11-30
---

# Briques transverses du socle .NET (src/Api/Platform)

## Résumé

Registre des capacités techniques du back .NET généré (`apps/api/src/Api/Platform`, sources sous `template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Platform`). Chaque brique existe une seule fois et tous les modules la consomment (REU-1, `.ai/rules/tech-dotnet.md`).

## Objectif

Donner aux agents qui étendent un projet généré le point d'entrée de chaque mécanique générique, pour la réutiliser au lieu de la recopier (`.ai/rules/utility-reuse.md`).

## Périmètre

### Inclus

| Capacité | Point d'entrée | Limites |
|---|---|---|
| Réponse d'erreur unique | `Problems.WriteAsync`, `Problems.From(Error)`, `Problems.Of(code)` (seule traduction erreur → statut) ; `DependencyUnavailableException` | codes de l'énumération `ErrorCode` du contrat ; un code inconnu devient `internal_error` |
| Validation d'entrée | `JsonInput.ReadAsync`, `JsonInput.Text`, `JsonInput.Close` ; règles de champ `SharedKernel/TextRules.Length` | un objet JSON de 64 Kio au plus, `application/json`, champs inconnus et `null` refusés |
| Pagination par curseur | `CursorPage.Parse`, `CursorPage.Next`, `CursorPage.Encode` | tri `created_at` puis `id` décroissants ; `limit` de 1 à 100 |
| Accès base et transaction | `Database` (pool `NpgsqlDataSource`), `Database.PingAsync`, `Database.InTransactionAsync`, `Database.IsUnavailable`, `DatabaseUrl.ToConnectionString` | pool borné et paresseux ; seule ouverture de transaction |
| Migrations | `Migrator.ApplyAsync`, `Migrator.Scripts` | scripts SQL embarqués, appliqués dans l'ordre sous verrou consultatif ; rejouables |
| Table des routes et accès | `RouteTable.Add`, `Access.Public`, `Access.ForRole`, `RouteTable.WriteInventory`, `RouteTable.CheckEveryEndpointHasARule` | une route sans règle arrête le démarrage ; `404` et `405` avant l'authentification ; `HEAD` non servi |
| Middlewares | `HttpPipeline.UseApiChain` (identifiant de requête, journal et métriques, reprise, en-têtes de sécurité, CORS, taille de corps, contrôle de chemin et de méthode) | point unique de configuration des en-têtes et du CORS |
| Limitation de débit | `RateLimiter.Allow`, `RateLimiter.Refuse`, `RateLimiter.ClientIp` | par instance ; blocage progressif ; mémoire bornée |
| Serveur et santé | `HttpServer.CreateBuilder`, `HttpServer.UseMetricsListener`, `Health.Map` | délais Kestrel obligatoires, pas d'en-tête `Server` ; arrêt propre borné par `SHUTDOWN_GRACE` |
| Métriques | `MetricsRegistry.Observe`, `MetricsRegistry.ServeAsync` | étiquettes par motif de route ; port séparé de l'API |
| Journaux | `JsonLogFormatter`, `Log.Event`, `RequestScope` | JSON sur la sortie standard ; catégories `Microsoft.*` au niveau avertissement |
| Configuration | `AppConfig.Load`, `AppConfig.LoadMigration`, `Durations.Parse` | lue une fois, toutes les erreurs signalées |

### Hors périmètre

- Authentification et session web : `src/Api/Auth`, fiche `core/starter-dotnet-api`.
- Règles métier des modules : chaque `src/Api/Modules/<Module>`.
- Aides de test (`tests/Api.Tests/TestSupport` : base jetable, faux fournisseur d'identité, application démarrée en mémoire) : propres aux tests, hors de la racine.

## Invariants

- `src/Api/Platform` n'atteint ni un module ni `src/Api/Auth` (contrôle `tests/Api.Tests/Architecture/ArchitectureTests.cs::PlatformAndAuthIgnoreModules`).
- Une brique utilisée par deux modules monte ici ; une brique d'un seul module reste dans son module.

## Comportement attendu

- Une mécanique générique nouvelle du back .NET vit sous `src/Api/Platform`, organisée par capacité, avec ses tests sous `tests/Api.Tests/Platform`.

## Contrats

- Racine canonique : `apps/api/src/Api/Platform` du projet généré.

## Décisions

- 2026-11-30 — Racine canonique fixée par `.ai/rules/tech-dotnet.md` (« `src/<Api>/Platform/` — briques transverses uniques ») ; recherche de réutilisation consignée dans `core/starter-dotnet-api` (Décisions, 2026-11-30). Environnement `starter-dotnet` déclaré dans `.ai/project/utility-roots.json`.
- 2026-11-30 — Le noyau partagé (`src/Api/SharedKernel` : `Result<T>`, `Error`, `TextRules`) reste hors de la racine : les domaines en dépendent et ne doivent dépendre de rien d'autre ; il n'a pas de clé `capabilities` (une racine par environnement), ses fichiers sont en `touches_shared`.

## Données

- Aucune table propre : `Database` porte le pool, la transaction et la classification des pannes du pilote ; `Migrator` tient la table `schema_migrations` ; `CursorPage` encode le curseur (horodatage et identifiant de la dernière ligne), jamais une position.

## Observabilité

- La chaîne écrit un événement JSON par réponse (méthode, motif de route, statut, durée, identifiant de requête) et alimente `http_requests_total`.

## Validation

- `tests/unit/test-starter-dotnet-api.sh`, section « REU-1 » : chaque brique a une seule implémentation ; tests xUnit de chaque brique sous `tests/Api.Tests/Platform`.

## Risques

- Les clés `capabilities` désignent le socle tel qu'il est dans le gabarit ; dans un projet généré, la racine devient `apps/api/src/Api/Platform`.

## Cross-refs

- `core/starter-dotnet-api` : socle qui consomme ces briques.
- `core/starter-go-platform` : pendant Go, même comportement HTTP, autre environnement (non réutilisable par .NET).

## Historique / décisions

- 2026-11-30 — Création avec le socle .NET (lot 07 du chantier socles-techniques).
