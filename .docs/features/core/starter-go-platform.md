---
id: starter-go-platform
scope: core
title: Briques transverses du socle Go (internal/platform)
status: active
type: contract
capabilities:
  - starter-go/app-errors
  - starter-go/problem-errors
  - starter-go/input-validation
  - starter-go/cursor-pagination
  - starter-go/sql-transaction
  - starter-go/http-router
  - starter-go/http-middleware
  - starter-go/rate-limit
  - starter-go/http-server
  - starter-go/metrics
  - starter-go/structured-logging
  - starter-go/config
  - starter-go/test-database
  - starter-go/test-oidc-provider
description: "Capacités techniques uniques du back Go généré : erreurs au format Problem, validation des entrées, pagination par curseur, transaction SQL, routeur et middlewares, limitation de débit, métriques, journaux, configuration ; racine canonique internal/platform."
keywords:
  - erreurs problem json uniques du back Go
  - validation des entrées json du socle Go
  - pagination par curseur keyset Go
  - transaction sql unique pgx
  - limitation de débit par client Go
  - routeur http avec règle d'accès obligatoire
  - briques transverses internal/platform
depends_on: []
touches:
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/apperr/apperr.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/problem/problem.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/input/input.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/page/page.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/db/db.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/web/router.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/web/middleware.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/web/ratelimit.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/web/server.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/web/json.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/metrics/metrics.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/logging/logging.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/config/config.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/dbtest/dbtest.go"
  - "template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform/oidctest/oidctest.go"
touches_shared:
  - tests/unit/test-starter-go-api.sh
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
  step: "briques livrées avec le socle Go (lot 05) ; unicité prouvée par tests/unit/test-starter-go-api.sh (REU-1)"
  blockers: []
  resume_hint: "Fiche de capacité du socle Go ; toute nouvelle brique transverse du back Go s'ajoute ici et sous internal/platform."
  updated: 2026-11-27
---

# Briques transverses du socle Go (internal/platform)

## Résumé

Registre des capacités techniques du back Go généré (`apps/api/internal/platform`, sources sous `template/apps/{% if back_tech == 'go' %}api{% endif %}/internal/platform`). Chaque brique existe une seule fois et tous les domaines la consomment (REU-1, `.ai/rules/tech-go.md`).

## Objectif

Donner aux agents qui étendent un projet généré le point d'entrée de chaque mécanique générique, pour la réutiliser au lieu de la recopier (`.ai/rules/utility-reuse.md`).

## Périmètre

### Inclus

| Capacité | Point d'entrée | Limites |
|---|---|---|
| Erreurs du domaine | `apperr.ErrNotFound`, `apperr.ErrUnavailable`, `apperr.Invalid`, `apperr.Malformed` | sans `net/http` ni `pgx` |
| Réponse d'erreur unique | `problem.Write`, `problem.Respond` (seule traduction erreur → statut) | codes de l'énumération `ErrorCode` du contrat ; un code inconnu devient `internal_error` |
| Validation d'entrée | `input.Decode`, `Object.String`, `Object.Close`, `input.Length`, `input.IsUUID` | un objet JSON de 64 Kio au plus, `application/json`, champs inconnus et `null` refusés |
| Pagination par curseur | `page.Parse`, `page.Next`, `page.Encode` | tri `created_at` puis `id` décroissants ; `limit` de 1 à 100 |
| Accès base et transaction | `db.Open`, `db.Ping`, `db.WithTx`, `db.Err` | pool borné et paresseux ; seule ouverture de transaction |
| Routeur et accès | `web.NewRouter`, `web.Route`, `web.Public`, `web.Role`, `Router.WriteInventory` | une route sans règle arrête le démarrage ; `HEAD` servi par `GET` |
| Middlewares | `web.Chain` (identifiant de requête, journal et métriques, reprise, en-têtes de sécurité, CORS, taille de corps) | point unique de configuration des en-têtes et du CORS |
| Limitation de débit | `web.NewLimiter`, `Limiter.Limit`, `Limiter.Wrap`, `Limiter.ClientIP` | par instance ; blocage progressif ; mémoire bornée |
| Serveur | `web.NewServer`, `Server.Serve` | délais obligatoires ; arrêt propre |
| Métriques | `metrics.New`, `Registry.Observe`, `Registry.Handler` | étiquettes par motif de route ; jauge `go_memory_held_bytes` |
| Journaux | `logging.New`, `logging.WithRequestID` | JSON sur la sortie standard |
| Configuration | `config.Load` | lue une fois, toutes les erreurs signalées |
| Aides de test | `dbtest.URL`, `dbtest.Pool`, `oidctest.New` | jamais importées hors des tests |

### Hors périmètre

- Authentification et session web : `internal/auth`, fiche `core/starter-go-api`.
- Règles métier des domaines : chaque `internal/<domaine>`.

## Invariants

- `internal/platform` n'importe ni un domaine ni `internal/auth` (contrôle `cmd/api/architecture_test.go`).
- Une brique utilisée par deux domaines monte ici ; une brique d'un seul domaine reste dans son domaine.

## Comportement attendu

- Une mécanique générique nouvelle du back Go vit sous `internal/platform`, organisée par capacité, avec ses tests.

## Contrats

- Racine canonique : `apps/api/internal/platform` du projet généré.

## Décisions

- 2026-11-27 — Racine canonique fixée par `.ai/rules/tech-go.md` (« internal/platform/ — briques transverses ») ; recherche de réutilisation consignée dans `core/starter-go-api` (Décisions, 2026-11-27).
- 2026-11-27 — Capacités déclarées (`capabilities`, environnement `starter-go`, racine dans `.ai/project/utility-roots.json`) après correction de `check-features.sh`, qui retirait les apostrophes des chemins de `touches` (revue Codex ronde 2, N1) ; `check-utility-capabilities.sh` contrôle désormais fournisseur unique, environnement et emplacement canonique de ces fichiers.

## Données

- Aucune table propre : `db` porte le pool, la transaction et la traduction des erreurs du pilote ; `page` encode le curseur (horodatage et identifiant de la dernière ligne), jamais une position.

## Observabilité

- `web.Chain` écrit un événement JSON par réponse (méthode, motif de route, statut, durée, identifiant de requête) et alimente `http_requests_total` ; `metrics` expose aussi `go_memory_held_bytes`.

## Validation

- `tests/unit/test-starter-go-api.sh`, section « REU-1 » : chaque brique a une seule implémentation ; tests Go de chaque paquet de `internal/platform`.

## Risques

- Les clés `capabilities` désignent le socle tel qu'il est dans le gabarit ; dans un projet généré, la racine devient `apps/api/internal/platform`.

## Cross-refs

- `core/starter-go-api` : socle qui consomme ces briques.

## Historique / décisions

- 2026-11-27 — Création avec le socle Go (lot 05 du chantier socles-techniques).
