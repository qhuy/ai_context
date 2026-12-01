---
id: starter-python-platform
scope: core
title: Briques transverses du socle Python (src/app/platform)
status: active
type: contract
capabilities:
  - starter-python/problem-errors
  - starter-python/input-validation
  - starter-python/cursor-pagination
  - starter-python/sql-transaction
  - starter-python/http-routing
  - starter-python/http-middleware
  - starter-python/rate-limit
  - starter-python/http-server
  - starter-python/metrics
  - starter-python/structured-logging
  - starter-python/config
description: "Capacités techniques uniques du back Python généré : format d'erreur unique, validation des entrées JSON, pagination par curseur, pool et transaction SQL, règle d'accès des routes et ports, middlewares, limitation de débit, serveur, métriques, journaux, configuration ; racine canonique src/app/platform."
keywords:
  - erreurs problem json uniques du back Python
  - validation des entrées json du socle FastAPI
  - pagination par curseur keyset Python
  - transaction sql unique asyncpg
  - limitation de débit par client FastAPI
  - règle d'accès obligatoire par route FastAPI
  - briques transverses src/app/platform
depends_on: []
touches:
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/errors.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/problems.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/validation.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/pagination.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/db.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/routing.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/middleware.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/ratelimit.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/server.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/health.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/metrics.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/logging.py"
  - "template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform/config.py"
touches_shared:
  - tests/unit/test-starter-python-api.sh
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
  step: "briques livrées avec le socle Python (lot 09) ; unicité prouvée par tests/unit/test-starter-python-api.sh (REU-1)"
  blockers: []
  resume_hint: "Fiche de capacité du socle Python ; toute nouvelle brique transverse du back Python s'ajoute ici et sous src/app/platform."
  updated: 2026-12-01
---

# Briques transverses du socle Python (src/app/platform)

## Résumé

Registre des capacités techniques du back Python généré (`apps/api/src/app/platform`, sources sous `template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/platform`). Chaque brique existe une seule fois et tous les domaines la consomment (REU-1, `.ai/rules/tech-python.md`).

## Objectif

Donner aux agents qui étendent un projet généré le point d'entrée de chaque mécanique générique, pour la réutiliser au lieu de la recopier (`.ai/rules/utility-reuse.md`).

## Périmètre

### Inclus

| Capacité | Point d'entrée | Limites |
|---|---|---|
| Erreurs du domaine | `errors.py` : `DomainError`, `NotFoundError`, `InvalidInputError`, `MalformedRequestError`, `UnavailableError`, `ProblemError`, codes `ErrorCode` | aucune dépendance HTTP ni base : les services les lèvent |
| Réponse d'erreur unique | `problems.py` : `answer` (seule traduction erreur → statut), `problem_response`, `register_problem_handlers` | codes du contrat ; un code inconnu devient `internal_error` ; une erreur inattendue est journalisée une fois, sans son message |
| Validation d'entrée | `validation.py` : `read_json`, `decode_json_object`, `validate_input` | un objet JSON `application/json`, lu après la règle d'accès ; doublons, `NaN`, U+0000 et surrogats refusés ; Pydantic strict |
| Pagination par curseur | `pagination.py` : `parse_page`, `cut_page`, `encode_cursor` | tri `created_at` puis `id` décroissants ; `limit` de 1 à 100 ; pure (sans HTTP) |
| Accès base et transaction | `db.py` : `open_pool`, `ping`, `transaction`, `RequestConnection` | pool borné et paresseux ; seule ouverture de transaction ; pannes du pilote → `UnavailableError` |
| Routes, droits et ports | `routing.py` : `add_route`, `PUBLIC`, `AccessRule`, `Port`, `page_request`, `verify_routes`, `write_inventory` | une route sans règle, deux fois enregistrée ou dont un port n'est pas branché arrête le démarrage |
| Middlewares | `middleware.py` : `install_chain` (identifiant de requête, journal et métriques, en-têtes de sécurité, CORS, reprise avec délai de requête, taille de corps) | point unique de configuration des en-têtes et du CORS |
| Limitation de débit | `ratelimit.py` : `RateLimiter.allow`, `client_address` | par instance ; blocage progressif ; mémoire bornée |
| Serveur et santé | `server.py` : `bind`, `serve` ; `health.py` : `build_router` | uvicorn sans en-tête `Server`, en-têtes bornés, arrêt en code 0 sur `SIGTERM` borné par `SHUTDOWN_GRACE` |
| Métriques | `metrics.py` : `Registry.observe`, `Registry` (application ASGI de `/metrics`) | étiquettes par motif de route ; port séparé de l'API |
| Journaux | `logging.py` : `configure_logging`, `JsonFormatter`, `set_request_id` | JSON sur la sortie standard ; une exception écrite par son type et ses lieux, jamais son message |
| Configuration | `config.py` : `load_settings`, `load_migration_settings`, `parse_duration` | lue une fois, toutes les erreurs signalées, jamais la valeur |

### Hors périmètre

- Authentification et session web : `src/app/auth`, fiche `core/starter-python-api`.
- Règles métier des domaines : chaque `src/app/<domaine>`.
- Aides de test (`tests/conftest.py` : base jetable, faux fournisseur d'identité, application démarrée en mémoire) : propres aux tests, hors de la racine.

## Invariants

- `src/app/platform` n'importe ni un domaine ni `src/app/auth` (contrats `import-linter` de `pyproject.toml`, vérifiés par `make lint`).
- Une brique utilisée par deux domaines monte ici ; une brique d'un seul domaine reste dans son domaine.

## Comportement attendu

- Une mécanique générique nouvelle du back Python vit sous `src/app/platform`, avec ses tests sous `tests/unit/platform` ou `tests/integration/platform`.

## Contrats

- Racine canonique : `apps/api/src/app/platform` du projet généré.

## Décisions

- 2026-12-01 — Racine canonique fixée par `.ai/rules/tech-python.md` (« `src/app/platform/` — briques transverses ») ; recherche de réutilisation : `features-search.sh` (« pagination par curseur », « erreurs problem json », « limitation de débit », « transaction sql unique ») ne propose que `core/starter-go-platform` et `core/starter-dotnet-platform`, d'autres environnements, non réutilisables en Python. Choix : créer ; environnement `starter-python` déclaré dans `.ai/project/utility-roots.json`.
- 2026-12-01 — Les erreurs du domaine (`errors.py`) et la pagination (`pagination.py`) restent sans dépendance HTTP : un service ne peut les importer qu'à cette condition (contrat `import-linter` « A service knows neither HTTP nor the database », imports indirects compris).

## Données

- Aucune table propre : `db.py` porte le pool, la transaction et la classification des pannes du pilote ; `pagination.py` encode le curseur (horodatage et identifiant de la dernière ligne), jamais une position.

## Observabilité

- La chaîne écrit un événement JSON par réponse (méthode, motif de route, statut, durée, identifiant de requête) et alimente `http_requests_total`.

## Validation

- `tests/unit/test-starter-python-api.sh`, section « REU-1 » : chaque brique a une seule implémentation ; tests de chaque brique sous `tests/unit/platform` et `tests/integration/platform`.

## Risques

- Les clés `capabilities` désignent le socle tel qu'il est dans le gabarit ; dans un projet généré, la racine devient `apps/api/src/app/platform`.

## Cross-refs

- `core/starter-python-api` : socle qui consomme ces briques.
- `core/starter-go-platform`, `core/starter-dotnet-platform` : pendants Go et .NET, même comportement HTTP, autres environnements.

## Historique / décisions

- 2026-12-01 — Création avec le socle Python (lot 09 du chantier socles-techniques).
