# Worklog — core/starter-python-api

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Socle Python conforme au contrat d'API
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 1 (blocker) : puce « Journaux » ajoutée aux contrats : journaux JSON sur la sortie standard, compatibles avec l'entrée `CONFORMANCE_LOG_FILE` du lot 2.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 2 : décision du coordinateur inscrite : profils de conformité `full` et `core` via `CONFORMANCE_PROFILE`, `remove-example` bascule à `core` dans `.env.example` ; contrat, post-condition et validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N1 : profil de conformité déduit de `apps/api/openapi.yaml` par `make check` (valeur explicite prioritaire) ; `remove-example` n'écrit plus de profil ; décision, post-condition et validation (témoin `CONFORMANCE_PROFILE=full`) mises à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 3 : constat corrigé

- « Sans le modifier » et « inchangé » distinguent désormais le rendu initial (contrat commun sans divergence) de la variante réduite produite par `make remove-example`.

## 2026-11-26 — Revue Codex des fiches, ronde 4 : constat corrigé

- `make remove-example` ne régénère le client que s'il existe ; validation ajoutée pour le back seul et pour une paire.

## 2026-11-29 10:50 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-12-01 — aic-dev, lot 09 du chantier socles-techniques : plan (aic-dev-plan)

- Exécution : aic-dev, option de chantier autonome (`AI_CONTEXT_DEV_UNATTENDED=1`). Branche `aic/core-socles-techniques-09` créée depuis `origin/aic/core-socles-techniques-08`, sans suivi amont ; BASE_SHA = b162e13f. Base des PR : `claude/exciting-mayer-rfk4er`. Sonde : `reviewer=codex:gpt-6-astra:high crossed=yes`.
- Conventions lues (producteur, relecteur, juge) : `template/.ai/rules/tech-python.md.jinja`, `template/.ai/rules/stack-auth.md.jinja`, `.ai/rules/utility-reuse.md` ; cahier § 3 à § 11.
- Héritage : `core/starter-engine` (dossier `template/apps/{% if back_tech == 'python' %}api{% endif %}/`, cibles `lint test build audit dev migrate conformance remove-example`, ligne `STARTER_TECH := python`, bouchon du moteur) ; `core/starter-api-contract` (contrat, suite `infra/conformance`, interface du back sous test de `docs/starter.md`) ; `core/starter-go-api` et surtout `core/starter-dotnet-api` (lot 07 : rotation exigée du jeton de rafraîchissement, seuls `400` et `401` du point de jeton valent un refus, preuves SEC-8 du générateur aléatoire, lectures en types de lecture, droits lus dans le contrat, mémoire au repos comparée à l'image de base sur la même machine ; réserves C4, C6 et C7 à ne pas reproduire).
- Surfaces, dans l'ordre :
  1. `tests/unit/test-starter-python-api.sh` (preuve de chaque exigence ; volet réel avec `AIC_STARTER_LIVE=1`), écrit d'abord.
  2. `template/apps/{% if back_tech == 'python' %}api{% endif %}/` : `pyproject.toml` (versions figées), `uv.lock`, `.python-version`, `alembic.ini`, `src/app/main.py` (`create_app()`), `src/app/__main__.py` (serve, migrate), `src/app/platform/*`, `src/app/auth/*`, `src/app/users/*`, `src/app/notes/*`, `migrations/` (Alembic, SQL écrit à la main), `tests/unit`, `tests/integration`, `tests/conftest.py`, `Dockerfile`, `Dockerfile.toolchain`, `Makefile`, `README.md.jinja`.
  3. `template/.ai/rules/tech-python.md.jinja` (écarts du preset corrigés, principe 1).
  4. `template/docs/security-baseline.md.jinja` (lignes du back Python), `template/docs/starter.md.jinja`, `template/.github/workflows/app-ci.yml`, `template/.github/dependabot.yml` (`uv`), `.github/workflows/starters-matrix.yml` (job `python-api`), `tests/unit/test-starter-engine.sh` (bouchon du back Python livré).
  5. Fiche de capacité `core/starter-python-platform`, environnement `starter-python` de `.ai/project/utility-roots.json`.
- Contrats : HTTP = `apps/api/openapi.yaml` du lot 2 sans divergence ; interface du back sous test de `docs/starter.md` ; journaux JSON sur la sortie standard ; cibles `make` du lot 1.
- Choix prévus : Python 3.14 (version précédente de la 3.15, admise par le preset), `asyncpg` direct (même SQL écrit à la main que les socles Go et .NET, contrôle statique du SQL constant), Alembic en SQL écrit à la main, FastAPI sans lecture de corps par le cadre (la validation lit le corps après l'authentification), règle d'accès obligatoire par route, serveur uvicorn avec arrêt sur signal en code 0, session web en base, image sans interpréteur de commandes (Python de l'image officielle copié sur une base distroless) pour tenir 150 Mo.
- Checks par étape : `uv lock --check`, `ruff format --check`, `ruff check`, `mypy --strict`, `lint-imports`, contrôles d'architecture en pytest, `pytest` sur PostgreSQL réel (schéma jetable), couverture ≥ 80 % séparément sur les services et sur `auth`, `alembic upgrade head` deux fois puis aller-retour, `pip-audit`, image et mesures, suite de conformité `exec` ; puis `make check` sur un rendu neuf, `bash tests/run-unit-tests.sh`, quality gate, `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-08`.

## 2026-12-01 — aic-dev, lot 09 : implémentation et vérification

- Test du gabarit écrit d'abord : `tests/unit/test-starter-python-api.sh`, rouge constaté avant le socle (« ARC-1 : tests/conftest.py absent »).
- Socle livré dans `template/apps/{% if back_tech == 'python' %}api{% endif %}/` : `pyproject.toml` (versions exactes, ruff, mypy strict, six contrats `import-linter`, pytest), `uv.lock`, `.python-version` (3.14), `alembic.ini`, `src/app/main.py` (`create_app()`), `src/app/__main__.py` (serve, migrate), `src/app/platform/*` (treize briques), `src/app/auth/*` (vérificateur PyJWT et cache de clés, fournisseur, session web en base, règle d'accès, routes `/auth/*`), domaines `users` et `notes` (router, service, repository, schemas, dependencies), `migrations/` (Alembic, trois révisions en SQL), `tests/` (unitaires, intégration sur PostgreSQL, processus réel, conformité, image), `Dockerfile` (distroless), `Dockerfile.toolchain`, `Makefile`, `README.md.jinja`, référence de performance.
- Gabarit : `tech-python.md.jinja` (règles corrigées, Décisions), `docs/security-baseline.md.jinja` (lignes Python, 259 exigences), `docs/starter.md.jinja`, `app-ci.yml` (`setup-uv`, version de base Python, étape de la version de base avant `make build`), `dependabot.yml` (`uv`), `starters-matrix.yml` (job `python-api`), `test-starter-engine.sh` (ordre des étapes de la CI, bouchon du back Python livré), `.ai/project/utility-roots.json` (environnement `starter-python`), fiche de capacité `core/starter-python-platform`.
- Suite de conformité du lot 2 contre le back : verte au premier passage complet (171 cas `PASS`, 76 par émetteur, deux émetteurs, passages « métriques éteintes » et « base injoignable », `CONFORMANCE_EXEC: ok profile=full`), après la correction du démarrage ci-dessous.
- `make check` sur le projet de développement rendu : vert en 99 s (formatage, analyse, typage strict, contrats d'imports, contrôles d'architecture, 106 tests, couverture des services 100 % et de `auth` 94 %, deux environnements identiques depuis `uv.lock` (1 416 fichiers), image, audit de 73 paquets sans vulnérabilité, conformité `full`).
- Volet hors ligne de `tests/unit/test-starter-python-api.sh` vert en 41 s : structure, pile, REU-1, `make lint` et quinze témoins détectés, tests sans base, SEC-8 (259 exigences FR et EN), README, compatibilité `copier update`.

### Défauts trouvés pendant le lot (QLT-3 : sortie rouge avant la correction)

- Démarrage refusé : la suite de conformité, au premier passage, rend « FAIL CTR-4 back-start: issuer=a: the back exited before being ready (exit status 1) » ; journal du back : `RuntimeError` dans `served_routes` (FastAPI 0.165 garde un routeur inclus comme `_IncludedRouter`, sans aplatir ses routes). Corrigé dans `platform/routing.py` (`iter_route_contexts`) ; couvert par `test_single_entry_point_wires_the_contract` et `test_registration_refuses_mistakes`.
- Migrations : `python -m app migrate` rend « migrations failed », `ProgrammingError` (une révision de plusieurs instructions est préparée d'un bloc par le pilote) ; corrigé : une instruction par `op.execute` (révisions en tuples) ; couvert par `test_migrations_are_versioned_and_replayable` et le volet réel « DAT-1 ».
- Migrations : `ImportError` « The SQLAlchemy asyncio module requires that the Python 'greenlet' library is installed » ; corrigé par `sqlalchemy[asyncio]`.
- Configuration : message « DATABASE_URL: DATABASE_URL: unsupported parameter 'pool_max_conns' » (nom répété) ; corrigé dans `platform/config.py` ; couvert par `test_a_database_url_that_cannot_be_used_is_reported_without_its_password`.
- Construction reproductible : `make build` rouge « two environments from uv.lock differ » sur les seuls fichiers `RECORD` (ils nomment l'environnement dans les scripts d'entrée) ; comparaison corrigée (hors `RECORD`).
- Clé RSA courte : `test_verifier_checks_every_token` rouge sur `InsecureKeyLengthWarning` (PyJWT lit la clé avant que le cache la refuse) ; le cache refuse désormais une clé RSA de moins de 2 048 bits avant de la lire.
- `make remove-example` après l'ajout d'un domaine : la révision `0004` suit `0003`, supprimée avec l'exemple ; Alembic échoue (`KeyError: '0003'`, sortie conservée) ; d'abord corrigé par un rattachement à `0002`, remplacé à la ronde 1 de Codex (constat C2 ci-dessous) : l'historique reste et une dernière révision supprime la table.
- Configuration lue dans l'environnement du processus : le volet réel « sans uv » rend `test_reports_every_problem_at_once` et `test_migration_settings_need_the_database_only` rouges dans l'image d'outils (`DATABASE_URL` y est posée ; pydantic-settings complétait la valeur absente de la table donnée par l'environnement). Rouge reproduit sur le poste par `test_reads_only_the_values_it_is_given` ; corrigé dans `platform/config.py` (seules les valeurs données sont lues).
- Tests des briques communes liés à l'exemple : le volet réel « remove-example » rend `make check` rouge après le retrait (cinq tests : `test_routing` « assert (404 == 405) », `test_registration_refuses_mistakes`, `test_metrics_count_by_route_and_never_by_raw_path`, `test_web_session_lifecycle`, `test_session_survives_a_restart`, qui appelaient `/v1/notes`) ; ils emploient désormais `/v1/me` et `DELETE /v1/me` (même leçon qu'au lot 07). Vérifié sur une copie : après `make remove-example`, `make lint` et 101 tests verts.
- Défauts de test corrigés (pas du socle) : témoins arrêtés par le formatage avant leur contrôle (le code planté est désormais mis en forme) ; clones de copier rompus par la maintenance automatique de git juste après un commit (cause établie au lot 08 ; ce test désactive `maintenance.auto` et `gc.auto` pour ses propres commandes) ; expiration simulée en avançant l'horloge du test alors que PyJWT lit l'horloge réelle (l'expiration est désormais posée en base) ; cookie effacé écrit `""` par Starlette ; fichiers de sortie d'un processus laissés ouverts.

### Table de traçabilité (exigences du lot)

Chemins des tests Python relatifs à `apps/api/tests/` du rendu ; « test du gabarit » = `tests/unit/test-starter-python-api.sh`.

| Exigence | Preuve |
|---|---|
| Pile (§ 7) | test du gabarit « Pile (§ 7) et MNT-2 » (FastAPI, Starlette, uvicorn, Pydantic, pydantic-settings, asyncpg, PyJWT, httpx, Alembic, SQLAlchemy pour Alembic seulement, pytest, ruff, mypy, import-linter, pip-audit, versions exactes, `uv lock --check`, aucun ORM ni cadre lourd, SQLAlchemy jamais importé par `src/app`) ; volet réel « QLT-1 / CTR-4 » |
| Contenu minimal (§ 7) | test du gabarit « Contenu minimal et ARC-1 » : seize briques à leur place (configuration, délais, en-têtes bornés, arrêt, six middlewares, débit, erreurs, droits, santé, disponibilité, migrations, `Dockerfile` distroless) |
| ARC-1 | test du gabarit : fichiers rendus = socle ; entrées de « Structure des dossiers » de `tech-python.md` ; dossiers `migrations src tests`, `src/app` = `auth notes platform users` ; fichiers de chaque domaine pris dans la liste du preset ; tests unitaires et d'intégration par domaine |
| ARC-2 | six contrats `import-linter` (`pyproject.toml`) dans `make lint` ; témoins « import entre domaines », « platform qui importe un domaine », « service qui touche HTTP », « routeur qui touche le stockage », « dépôt qui touche HTTP », tous détectés |
| ARC-3 | `unit/test_architecture.py::test_no_mutable_global_state`, `::test_single_entry_point_wires_the_contract` ; témoins « état global mutable », « instruction global », « port non câblé » détectés |
| ARC-4 | domaine `src/app/notes` (cinq opérations, cloisonné) ; `unit/notes/test_service.py`, `integration/notes/test_router.py::test_notes_cross_every_layer`, `integration/notes/test_repository.py` |
| AUT-1 | conformité AUT-1 (deux émetteurs) ; `unit/auth/test_verifier.py::test_verifier_checks_every_token` (18 jetons refusés), `::test_key_cache_rotation`, `::test_key_downloads_are_budgeted`, `::test_a_known_key_stays_usable_while_the_provider_is_down` |
| AUT-2 | conformité `AUT-2 anonymous-inventory`, `served-routes-declared`, `undeclared-paths-closed` ; `unit/test_architecture.py::test_routes_are_registered_with_an_access_rule`, `unit/platform/test_routing.py::test_registration_refuses_mistakes` |
| AUT-3 | conformité `AUT-3 role-required-everywhere`, `other-user-notes-refused` ; `unit/auth/test_guard.py::test_guard_refusals`, `integration/notes/test_router.py::test_another_owners_note_is_not_found` |
| AUT-4 | conformité AUT-4 ; `integration/users/test_router.py::test_me_is_registered_read_and_deleted`, `::test_concurrent_first_requests_share_one_account` |
| AUT-6 | conformité AUT-6 ; `integration/auth/test_sessions.py` (cycle de vie, refus du retour, `max_age`, un seul rafraîchissement, redémarrage, client qui part) ; `unit/auth/test_sessions.py` (rotation exigée, fournisseur limité, refus, inactivité, déconnexion) ; volet réel « make dev » contre Keycloak |
| AUT-7 | conformité `AUT-7 rate-limited-login`, `rate-limited-callback`, `log-without-token`, `security-events-logged` ; `unit/platform/test_ratelimit.py` ; `unit/auth/test_guard.py::test_guard_refusals` |
| AUT-8 | `make conformance` : deux émetteurs (ES256 et RS256), `VERDICT AUT-8 pass` ; trois variables `OIDC_*` seulement |
| SEC-1 | conformité SEC-1 ; `unit/platform/test_validation.py` (quatre tests), `integration/notes/test_router.py::test_input_validation`, `unit/platform/test_routing.py::test_router_refuses_undeclared_query_parameters`, `unit/platform/test_middleware.py::test_body_size_is_bounded_even_without_its_length` |
| SEC-2 | `unit/test_architecture.py::test_no_sql_built_by_concatenation` dans `make lint` (sources et migrations) ; témoins « SQL non constant dans un dépôt », « f-string », « migration » détectés |
| SEC-3 | conformité SEC-3 (dont base injoignable) ; `unit/platform/test_problems.py::test_maps_every_kind_of_error`, `unit/platform/test_middleware.py::test_recovery_answers_without_detail` (erreur journalisée une fois, sans son message) |
| SEC-4 | conformité SEC-4 ; `unit/platform/test_middleware.py::test_chain_headers_cors_and_errors` ; un seul point : `platform/middleware.py` |
| SEC-5 | volet réel : gitleaks vert sur le rendu versionné, secret planté détecté ; `.env.example` contrôlé |
| SEC-6 | `make audit` (`pip-audit` sur chaque paquet verrouillé) dans `make check` et la CI ; témoin jinja2 2.11.2 rouge (identifiant PYSEC ou GHSA) |
| SEC-7 | `integration/test_image.py::test_image_is_minimal_unprivileged_and_read_only` dans `make build` : uid 65532, `--read-only`, `--cap-drop=ALL`, sortie en code 0 |
| SEC-8 | test du gabarit « SEC-8 » : 259 exigences ASVS 4.0.3 de niveau 2, preuves existantes, FR et EN ; référentiel ajusté par `make remove-example` ; relecture par Codex demandée en complétude |
| MOD-1 | README « Ajouter une feature » (6 étapes, 30 lignes) ; volet réel « MOD-1 » (domaine `bookmarks` ajouté en suivant le README, `make lint` et `make test` verts ; depuis la ronde 1, base migrée avant le retrait de l'exemple qui migre encore après) ; exécution par Codex demandée en complétude |
| REU-1 | test du gabarit « REU-1 » : erreurs, pagination, validation, transaction uniques dans `src/app/platform` |
| MNT-1 | `make lint` : `ruff format --check`, `ruff check` (dix-neuf familles de règles), `mypy --strict`, `lint-imports`, aucun avertissement ; pytest en `filterwarnings = error` |
| MNT-2 | `pyproject.toml` (versions exactes), `uv.lock` vérifié par `uv lock --check`, `.python-version`, images par empreinte, Dependabot `uv` et `docker` ; deux environnements identiques depuis `uv.lock` (`make build`) |
| MNT-3 | README du socle (six sections, FR et EN) ; relecture par Codex en suivant le README demandée en complétude |
| PRF-1 | `integration/test_main.py::test_start_stop_and_restart` (prêt en moins de 3 s, code 0) ; `make conformance` : médiane de neuf démarrages comparée à la référence ou à la version de base ; témoin « démarrage 1 s plus lent » rouge avec `PERF_ENFORCE=1` |
| PRF-2 | `integration/notes/test_router.py::test_list_runs_no_query_in_a_loop` (même nombre de requêtes pour 1 et 50 notes, une seule sur `notes`) ; index (`integration/notes/test_repository.py::test_list_has_its_index`) ; pagination obligatoire (`unit/platform/test_pagination.py`) |
| PRF-3 | `integration/test_image.py` : taille et mémoire au repos comparées à `perf-reference.json` et à l'image de la version de base (`PERF_BASELINE_IMAGE`), échec en CI au-delà de +20 % ; témoin « +40 Mo au repos » rouge ; mesures consignées |
| PRF-5 | `integration/auth/test_sessions.py::test_session_survives_a_restart` ; `integration/test_main.py::test_start_stop_and_restart` (données gardées par un second processus) ; conformité `AUT-4 identity-key-after-restart` |
| DAT-1 | volet réel « DAT-1 » (`make migrate` : 3 puis 0) ; `integration/platform/test_db.py::test_migrations_are_versioned_and_replayable` (montée deux fois, descente, montée) ; `integration/test_main.py::test_migrate_is_a_separate_step` ; migration par l'image en lecture seule (volet « EXP-1 ») |
| DAT-2 | `tests/conftest.py` (schéma jetable par test, base jetable pour un processus, `REQUIRE_DB=1` refuse de sauter) ; test du gabarit « DAT-2 » |
| OBS-1 | conformité OBS-1 ; `unit/platform/test_logging.py`, `unit/platform/test_metrics.py` (par motif de route, désactivables) |
| EXP-1 | `Dockerfile` ; image construite par `make build` (CI) ; README « Déployer » ; variables dans `.env.example` et le README |
| PRV-1 | conformité `PRV-1 personal-data-flows`, AUT-4 `account-deleted` ; `integration/notes/test_router.py::test_another_owners_note_is_not_found` (suppression du compte et des notes) ; journaux sans message d'exception |
| QLT-1 | volet réel « QLT-1 / CTR-4 » : `make check` couvre format, analyse, typage, frontières, tests unitaires et d'intégration, conformité, construction, vulnérabilités |
| QLT-2 | `make test` : couverture des services (100 %) et de `auth` (94 %), deux seuils de 80 % ; témoin `COVER_MIN=101` rouge |
| QLT-3 | section « Défauts trouvés pendant le lot » ci-dessus (sortie rouge avant chaque correction) |
| CTR-4 | `make conformance` (`exec`, deux émetteurs) ; volet réel : suite en mode `run` contre le back de `make dev` |
| remove-example | volet réel : back seul enrichi de `bookmarks` (base migrée avec des données avant le retrait ; `0003` inchangée, `0004_bookmarks` garde son parent `0003`, `0005_drop_notes` supprime la table ; après le retrait, une migration appliquée, table `notes` supprimée, utilisateur et favori gardés, version `0005`, puis une seconde migration vide ; profil `core`, témoin `CONFORMANCE_PROFILE=full` rouge, référentiel sans preuve de l'exemple), puis paire avec un front React (client régénéré) |

### Mesures de performance consignées

- PRF-1 : démarrage jusqu'à `/readyz`, médiane de neuf démarrages, 0,7069 s, 0,7163 s et 0,7236 s sur trois passes (référence arm64 0,7236 s) ; passages de la suite : 0,69 s à 0,79 s ; comparé à la version de base sur la même machine (0,7294 s contre 0,7382 s) ; plafond 3 s.
- PRF-3 : image 126 575 072 octets (arm64, identique sur quatre constructions ; plafond 150 Mo) ; mémoire du conteneur au repos 54 337 208, 54 358 179 et 54 452 551 octets (référence arm64 54 452 551) ; amd64 sans référence (construction émulée abandonnée : elle bloquait l'assistant d'identifiants de Docker Desktop pendant la construction du test) : la CI amd64 compare à l'image de la version de base construite sur son runner.

### Vérifications avant la première ronde de Codex

- `AIC_STARTER_LIVE=1 bash tests/unit/test-starter-python-api.sh` : code 0 (≈ 16 min), après trois passages rouges dont la cause est consignée plus haut (délimiteur Perl du témoin PRF-3 dans le test, configuration lue dans l'environnement, tests des briques communes liés à l'exemple). `make check` sur rendu neuf en 109 s (couverture des services 100 %, de `auth` 94 %, démarrage médian 0,7317 s contre 0,7449 s pour la base) ; sans uv sur le poste, vert aussi, témoin « démarrage 1 s plus lent » rouge ; connexion réelle par Keycloak (PKCE, `max_age` éprouvé à 60 s) ; suite en mode `run` contre `make dev` : 74 cas ; `make migrate` 3 puis 0 ; migration par l'image en lecture seule ; témoins QLT-2, SEC-6, SEC-5, PRF-3 rouges ; domaine `todos` ajouté selon le README ; retrait de l'exemple, back seul puis paire avec React, profil `core`.
- Docker avant et après le volet réel : onze réseaux, huit conteneurs (les sept PostgreSQL laissés par `test-starter-api-contract` et celui du projet de développement de ce lot), sans changement ; aucun conteneur ni réseau supprimé par une autre voie que `docker compose -p <projet du test> down -v` et l'arrêt des conteneurs `--rm` du test.
- Quality gate phase 1 : dix contrôles verts (avertissement seul : index Markdown locaux) ; phase 3 : `check-feature-docs --strict` vert ; `check-feature-freshness --staged --strict` vert après les traces chez `core/starter-engine`, `core/starter-go-api` et `workflow/utility-capability-reuse`.
- Niveau de revue (`review-level.sh --staged`) : `risky` (CI `starters-matrix.yml` et `app-ci.yml`, migrations, authentification, et d'autres).
- Non-régression : `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-08` → `BASELINE: ok reason=suite-verte` (suite complète verte au premier passage, 1 522 s, maintenance automatique de git désactivée par `GIT_CONFIG_COUNT` comme l'autorise le chantier).

### Ronde 1 de Codex : constats et corrections

Revue adverse croisée (`reviewer=codex crossed=yes`, verdict `blocked`, delta `sha256:1c3e91fb…`) et revue de complétude (7 manques, 6 majeurs, 1 mineur). Chaque correction a d'abord donné sa sortie rouge (QLT-3).

- A1 (bloquant) : `/auth/session` gardait une connexion de la requête pendant qu'il lisait la session sur une autre ; avec un pool de deux, six appels simultanés s'interbloquaient. Rouge : `test_concurrent_session_reads_never_starve_the_pool` (`CancelledError`, `TimeoutError`). Corrigé : la session est lue par une dépendance propre (`current_session`) avant toute connexion de requête ; taille du pool réglable par `Wiring.db_max_size` pour ce test.
- A2 (majeur) : une limite de pagination ou un nombre JSON de 5 000 chiffres rendait 500 (`ValueError: Exceeds the limit (4300 digits)`). Rouge : `test_a_limit_too_long_for_a_number_is_refused`, `test_a_number_too_long_for_python_is_refused`. Corrigé : longueur de la limite bornée avant conversion, `ValueError` traité comme JSON invalide.
- A3 (mineur) : la borne des en-têtes annoncée n'était pas appliquée. Rouge : `test_headers_are_bounded` (`assert (200 == 400)`). Corrigé : `BodyLimitMiddleware` refuse plus de 32 Kio d'en-têtes (400).
- C1 (majeur) : la procédure MOD-1 avec un nom plus long que `notes` cassait `ruff check` (`E501 Line too long (134 > 120)` dans le dépôt copié). Corrigé : SQL de l'exemple en chaînes multilignes, une clause par ligne ; étape 6 du README dans l'ordre `ruff format` puis `ruff check --fix` ; le volet réel ajoute `bookmarks` (vérifié aussi avec `purchase_orders` sur une copie).
- C2 (majeur) : `make remove-example` supprimait la révision `0003` ; une base déjà migrée ne migrait plus (`Can't locate revision identified by '0003'`, reproduit sur une base jetable). Corrigé : `0003` reste sans effet et une dernière révision `000N_drop_notes.py` supprime la table là où elle existe ; le volet réel migre une base avec des données avant le retrait, puis vérifie après le retrait une migration appliquée, la table `notes` supprimée, l'utilisateur et le favori gardés, version `0005`, puis une seconde migration vide.
- C3 (majeur) : la preuve V3.2.2 ne contrôlait pas la taille du jeton réellement posé (un `random_token(1)` restait vert). Rouge sur une copie : `router.py:139: random_token takes a literal of 16 bytes at least` et `len('AA')`. Corrigé : contrôle d'architecture sur chaque appel (littéral d'au moins 16 octets), longueurs du cookie de session, de `state` et de `nonce` vérifiées dans `test_web_session_lifecycle`, témoin `random_token(1)` dans le test du gabarit.
- C4 (majeur) : V3.3.2 cite aussi `tests/unit/auth/test_sessions.py::test_session_ends_when_idle_or_too_old`.
- C5 (majeur) : aucune preuve d'une déconnexion concurrente d'un renouvellement. Test ajouté `test_sign_out_during_a_refresh_revokes_the_new_refresh_token` ; rouge démontré en retirant `FOR UPDATE` de la lecture de session (`assert (False)` : la déconnexion n'attend plus), vert restauré ; cité par V11.1.6.
- C6 (majeur) : le test de l'image ne vérifiait pas l'absence d'interpréteur de commandes et de gestionnaire de paquets. Corrigé : recherche de l'intérieur de l'image (`sh`, `bash`, `dash`, `busybox`, `apt`, `dpkg`, `apk`, `pip`…, modules `pip` et `ensurepip`) ; témoin du volet réel : `/bin/sh` copié dans l'image finale, `make build` rouge.
- C7 (mineur) : le README dit où poser les variables (`.env` à la racine, sinon `.env.example`, `docs/starter.md`) et termine l'ajout d'un domaine par `make -C ../.. check`.


### Vérifications avant la deuxième ronde de Codex

- Rendu de développement : `make check` vert en 92 s (115 tests, couverture des services 100 %, de `auth` 94 %, image 126 579 625 octets, mémoire au repos 54 431 580 octets, conformité 76 cas par émetteur, démarrage médian 0,7109 s).
- `bash tests/unit/test-starter-python-api.sh` : hors ligne vert (43 s) ; `AIC_STARTER_LIVE=1` vert en 986 s, avec les nouvelles preuves (MOD-1 en `bookmarks`, base migrée avant le retrait de l'exemple puis migrée après, témoin `random_token(1)` et témoin `/bin/sh` rouges).
- Non-régression : `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-08 --reuse` → `BASELINE: ok reason=suite-verte` (1 518 s, maintenance automatique de git désactivée par `GIT_CONFIG_COUNT`).
- Docker : un réseau et un conteneur PostgreSQL de plus, laissés par `test-starter-api-contract` pendant la suite complète (défaut connu, hors de ce lot) ; rien supprimé.

### Ronde 2 de Codex : constats et corrections

Revue adverse croisée (`reviewer=codex crossed=yes`, verdict `go avec réserves`, delta `sha256:bcaf8826…`) : A1 et A2 levés ; un majeur nouveau (N1) et deux mineurs (P3, N2). Revue de complétude : C1 à C6 de la ronde 1 corrigés, C7 en partie ; 3 manques (2 majeurs, 1 mineur). La règle d'arrêt du chantier n'est pas atteinte (majeurs ouverts) : ronde inscrite `blocked`, 6 défauts ouverts.

- N1 (majeur) : un corps JSON imbriqué sur 970 niveaux rendait 500 (parcours récursif hors du bloc qui intercepte `RecursionError`). Rouge : `decode_json_object` acceptait 40 et 970 niveaux. Corrigé : profondeur bornée à 32, parcours sans récursion, refus `400` ; preuves `test_nesting_is_bounded` et le cas « nested too deep » de `test_input_validation` (HTTP).
- P3 (mineur) : la requête préalable CORS était répondue avant la borne des en-têtes. Rouge : `test_headers_are_bounded` (`assert 204 == 400`). Premier essai (borne placée avant CORS) : conformité rouge, « FAIL SEC-4 headers-on-every-answer … → 413: no CORS grant » ; corrigé autrement : le middleware CORS ne répond plus lui-même à une requête préalable aux en-têtes trop grands, la borne la refuse en `400` avec l'autorisation CORS. Reste hors de portée : la borne mesure les en-têtes tels qu'uvicorn les a lus (espaces de tête retirés), à vérifier avant fusion.
- N2 (mineur) et complétude C3 (mineur) : l'étape 6 du README demandait `make check` dans `apps/api`, cible absente ; elle demande `make lint` et `make test` ici, puis `make -C ../.. check`, ce que le volet réel exécute.
- Complétude C1 (majeur) : après le retrait de l'exemple, V5.1.2, V5.1.4 et V12.1.1 ne gardaient que des preuves sans rapport ; V5.1.5 ne citait pas le test de `/auth/login`. Corrigé : `InputModel` (champs inconnus refusés, types stricts) exigé par `validate_input` (un modèle qui s'en écarte lève `TypeError`) ; preuves `test_only_strict_input_models_are_read`, `test_the_body_limit_is_the_one_of_the_contract` (application entière, 64 Kio), `test_router_refuses_undeclared_query_parameters`.
- Complétude C2 (majeur) : vider la révision `0003` contredisait la règle du preset (« une migration fusionnée n'est jamais modifiée »). Corrigé : `0003` reste telle quelle ; la dernière révision supprime la table et sa descente la recrée avec les instructions de `0003`, pour que la descente complète reste possible. Vérifié sur une copie (domaine `bookmarks` en `0004`, retrait, puis 109 tests dont la montée, la descente et la remontée des migrations) ; le volet réel compare `0003` avant et après le retrait.

### Vérifications avant la troisième ronde de Codex

- Rendu de développement : `make check` vert en 91 s (118 tests, couverture des services 100 %, de `auth` 94 %, image 126 583 187 octets, mémoire au repos 54 358 179 octets, conformité 76 cas par émetteur, démarrage médian 0,7226 s).
- Test du gabarit : hors ligne vert ; `AIC_STARTER_LIVE=1` vert en 1 004 s (révision `0003` inchangée par le retrait, base déjà migrée qui migre encore).
- Non-régression : `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-08 --reuse` → `BASELINE: ok reason=suite-verte` (4 737 s, poste chargé par d'autres sessions ; maintenance automatique de git désactivée par `GIT_CONFIG_COUNT`).

### Ronde 3 de Codex : constats et corrections

Revue adverse croisée (`reviewer=codex crossed=yes`, verdict `go avec réserves`, delta `sha256:d705dcb4…`) : N1 (profondeur JSON) et N2 (commande du README) levés ; aucun bloquant ni majeur ouvert ; deux mineurs (P3 maintenu, N1 nouveau). Revue de complétude : les trois manques de la ronde 2 corrigés ; deux manques majeurs nouveaux. Règle d'arrêt non atteinte (majeurs de complétude) : ronde inscrite `blocked`, 4 défauts ouverts.

- Adverse N1 (mineur) : un jeton signé dont `exp` est une chaîne numérique rendait 500 (`TypeError` dans `datetime.fromtimestamp`). Rouge : `TypeError: argument must be int or float, not str` et `assert 500 == 401`. Corrigé : `iat` et `exp` doivent être des nombres, sinon jeton invalide (`401`) ; preuves : cas « expiry as a numeric string » de `test_verifier_checks_every_token` et `test_guard_refusals` (HTTP).
- Adverse P3 (mineur, maintenu) : la borne des en-têtes mesure ce qu'uvicorn a déjà lu ; un en-tête aux 40 000 espaces de tête reçu d'un bloc passe. Non corrigé dans le lot : il faudrait lire les octets bruts, ce que l'interface ASGI ne donne pas. Reporté dans la description de la PR et « À vérifier avant fusion ».
- Complétude C1 (majeur) : V4.1.2 ne citait aucun test d'un jeton aux droits modifiés. Preuve ajoutée : `test_rights_changed_by_the_holder_are_refused` (rôles changés après la signature, jeton refusé ; vert sans correction du code, c'est une preuve manquante).
- Complétude C2 (majeur) : après le retrait de l'exemple, V13.1.4 annonçait le contrôle du propriétaire sans preuve survivante. La ligne distingue désormais la règle d'accès de la route (socle, `conformance AUT-3 role-required-everywhere`) du contrôle du propriétaire, à la charge de chaque domaine (prouvé dans l'exemple par `test_another_owners_note_is_not_found`) ; l'étape 6 du README demande ce test pour chaque domaine ajouté.

### Vérifications avant la quatrième ronde de Codex

- Rendu de développement : `make check` vert en 108 s (119 tests, couverture des services 100 %, de `auth` 95 %, conformité 76 cas par émetteur ; démarrage médian 0,8501 s sous une charge moyenne du poste de 8, dans la tolérance de 20 %).
- Test du gabarit : hors ligne vert ; `AIC_STARTER_LIVE=1` vert en 1 136 s ; démarrage médian 0,7681 s contre 0,7578 s pour la version de base sur la même machine ; image 126 583 504 octets, mémoire au repos 54 305 751 octets.
- Non-régression : `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-08 --reuse` → `BASELINE: ok reason=suite-verte` (1 673 s, maintenance automatique de git désactivée par `GIT_CONFIG_COUNT`).

### Ronde 4 de Codex : constats et corrections

Revue adverse croisée (`reviewer=codex crossed=yes`, verdict `go avec réserves`, delta `sha256:c9cc0bab…`) : expiration textuelle levée ; aucun bloquant ni majeur ; un mineur maintenu (P3, borne des en-têtes). Revue de complétude : les deux manques de la ronde 3 corrigés (la preuve de falsification des rôles échoue bien quand Codex désactive la vérification de signature) ; deux manques nouveaux (1 majeur, 1 mineur). Règle d'arrêt non atteinte : ronde inscrite `blocked`, 3 défauts ouverts.

- Complétude C1 (majeur) : après le retrait, V5.1.3 (« types, longueurs ») ne citait qu'un test de longueurs ; Codex a montré qu'une validation non stricte le laissait vert. Preuve ajoutée : `test_only_strict_input_models_are_read`. Relecture complète des lignes Python restantes après le retrait, faite dans la foulée pour la même famille de défaut : V13.2.2 et V1.5.3 citent aussi les tests des types, de l'imbrication et des longueurs ; V3.2.4 et V6.3.1 nommaient le générateur de .NET (`RandomNumberGenerator`, `System.Random`), corrigé en module `secrets` ; V4.2.1 et V8.3.2 distinguent désormais ce que prouve le socle (compte de l'utilisateur, suppression en cascade) de ce que chaque domaine prouve (l'exemple `notes`).
- Complétude C2 (mineur) : la ligne « remove-example » de la table de traçabilité décrivait encore `todos` rattaché à `0002` ; elle décrit le scénario testé (`bookmarks`, `0003` inchangée, `0005_drop_notes`).


### Vérifications avant la cinquième ronde de Codex

- Corrections de la ronde 4 limitées au référentiel de sécurité et au journal : test du gabarit hors ligne vert (preuves citées présentes, FR et EN) ; le volet réel de la ronde précédente reste valable pour le code, inchangé.
- Non-régression, trois passes : la première rouge (dix tests, disque du poste plein pendant la passe, « No space left on device » dans `test-starter-engine`, rendus copier échoués) ; la deuxième rouge sur le seul `test-hook-index-bounded-refresh` (seuil de durée « hook > 2,9 s », charge moyenne du poste 10), vert relancé seul ; la troisième `BASELINE: ok reason=suite-verte` (1 533 s). Aucun de ces échecs ne touche ce lot.

### Ronde 5 de Codex : règle d'arrêt atteinte

Sur le même delta (`sha256:c1609e28…`) : revue adverse croisée (`reviewer=codex crossed=yes`, `integrite=intacte`, verdict `go avec réserves`), aucun bloquant ni majeur ouvert, un mineur maintenu (P3, borne des en-têtes) ; revue de complétude : 0 manque (les deux manques de la ronde 4 corrigés, prouvés par un témoin `strict=False` rouge). `aic.sh dev round … --verdict="go avec réserves" --open=1` → `ROUND: deliver`. Preuve exportée : [review/2026-12-01-c1609e28.md](starter-python-api/review/2026-12-01-c1609e28.md), verdict de Codex non réécrit.

| Ronde | Revue adverse (Codex) | Complétude (Codex) | Défauts ouverts |
|---|---|---|---|
| 1 | `blocked` : 1 bloquant, 1 majeur, 1 mineur | 7 manques (6 majeurs, 1 mineur) | 10 |
| 2 | `go avec réserves` : 1 majeur, 2 mineurs | 3 manques (2 majeurs, 1 mineur) | 6 |
| 3 | `go avec réserves` : 2 mineurs | 2 manques (2 majeurs) | 4 |
| 4 | `go avec réserves` : 1 mineur | 2 manques (1 majeur, 1 mineur) | 3 |
| 5 | `go avec réserves` : 1 mineur | 0 manque | 1 |

### Livraison

- Commit `1413285b` sur `aic/core-socles-techniques-09`, poussé ; PR vers `claude/exciting-mayer-rfk4er` : https://github.com/qhuy/ai_context/pull/59 (jamais fusionnée par l'agent ; CI GitHub non attendue).
- Gate de sortie : phase 1 (onze contrôles verts), `check-feature-docs --strict` vert, `check-review-evidence --staged` → `REVIEW_EVIDENCE: ok … reviewer=codex verdict=go avec réserves`, `check-feature-freshness --staged --strict` vert (avertissement : la fiche co-propriétaire `core/tech-python-preset` n'a pas de trace pour `template/.ai/rules/tech-python.md.jinja`), non-régression `BASELINE: ok reason=suite-verte`.

## 2026-12-07 — test rendu robuste

- 2026-12-07 : test `tests/unit/test-starter-python-api.sh` rendu robuste ; la variable de poste UV_NATIVE_TLS, signalée comme dépréciée par uv, est reportée sur UV_SYSTEM_CERTS. Aucun changement de comportement du produit.

## 2026-12-15 — Go 1.27.5 (porteur `core/starter-go-api`)

- `Dockerfile.toolchain` : Go embarqué pour la suite de conformité, passé de Go 1.27.4 à 1.27.5 : `govulncheck` refuse 1.27.4 (cinq failles de la bibliothèque standard). Décision et preuve dans `core/starter-go-api` (2026-12-15) ; `tests/unit/test-starter-python-api.sh` vert.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-starter-python-api.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `starter-python-api/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Socle back Python avec authentification OpenID Connect et module d'exemple `notes`.
- Reporté : constat mineur P3 sur la borne des en-têtes, maintenu à la livraison du lot.

### Commit suggéré
docs(core): clôturer la fiche starter-python-api

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-python-api.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-27 — ruff n'examine plus les bibliothèques rangées dans `bin/`

- Sans uv sur la machine, le conteneur d'outils garde son cache dans `bin/.uv-cache`. ruff respecte `.gitignore` seulement dans un
  dépôt Git : sur un projet pas encore versionné, `ruff format --check .` jugeait les bibliothèques et `make lint` échouait
  (reproduit). `extend-exclude = ["bin"]` dans `pyproject.toml`.
- `make remove-example` : voir le journal de `core/starter-engine`, même date.

## 2026-12-27 — traversée par `core/starter-engine` : fichiers rendus après un arrêt

- Le conteneur d'outils Python transmet l'arrêt à la cible, attend sa fin et rend les fichiers à l'utilisateur du poste. Le volet réel refuse tout fichier étranger après l'arrêt.
  Cause et preuves : worklog de `core/starter-engine`, même date.

## 2026-12-27 — témoin de démarrage lent sur une machine lente

- Le témoin ajoutait 1 s au démarrage : sur une machine GitHub lente, 3,04 s dépassaient le plafond absolu de 3 s avant la
  comparaison que le témoin éprouve. Il ajoute maintenant 0,6 s, toujours bien au-delà des 20 % tolérés (1,24 s en temps normal).
  Le plafond et la tolérance ne changent pas.

## 2026-12-27 — traversée par `core/starter-engine` : cache Go supprimable

- Le conteneur d'outils garde le cache Go du projet modifiable (`-modcacherw`) : le dossier du projet peut être supprimé.
  Cause et preuves : worklog de `core/starter-engine`, même date.

## 2026-12-27 — Premier passage complet sous Windows (core/aic-shell-windows-arguments)

- Le volet Docker du test demande des conteneurs Linux : la machine Windows de GitHub a un Docker limité aux conteneurs Windows.

## 2026-12-28 — tests avec des paquets compilés

- Contrôle rouge : « ready after 3.91 s » pour une limite de 3 s. `make test` lançait le service avec 2 927 fichiers installés mais jamais compilés, alors que l'image les compile.
- Mesuré ici : 4,8 s au premier import puis 1,6 s sans compilation ; 1,0 s avec. La compilation ajoute 0,2 s par lancement de pytest une fois faite. La limite ne change pas.
