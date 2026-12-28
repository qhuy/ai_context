# Worklog — core/starter-go-api

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Socle Go conforme au contrat d'API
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

## 2026-11-27 — aic-dev, lot 05 du chantier socles-techniques : plan (aic-dev-plan)

- Exécution : aic-dev, option de chantier autonome (`AI_CONTEXT_DEV_UNATTENDED=1`). Branche `aic/core-socles-techniques-05` créée depuis `origin/aic/core-socles-techniques-04`, sans suivi amont ; BASE_SHA = 6c7f7826.
- Révision de l'opérateur (fichier de lot, 27/11/2026) : règle d'arrêt de la boucle Codex — livrer dès qu'une même ronde rend une revue adverse sans constat bloquant ni majeur et une complétude sans manque majeur ; gravité classée par Codex, jamais reclassée.
- Conventions lues (producteur, relecteur, juge) : `template/.ai/rules/tech-go.md.jinja`, `template/.ai/rules/stack-auth.md.jinja`, `template/.ai/rules/back.md.jinja`, `template/.ai/rules/security.md.jinja`, `template/.ai/rules/architecture.md.jinja`, `.ai/rules/core.md`, `.ai/rules/utility-reuse.md`.
- Héritage : `core/starter-engine` (arborescence, `starter.mk`, convention « une techno par dossier » `template/apps/{% if back_tech == 'go' %}api{% endif %}/`, contrat de cibles `lint test build audit dev migrate conformance remove-example`, ligne `STARTER_TECH := go`) ; `core/starter-api-contract` (contrat `apps/api/openapi.yaml`, suite `infra/conformance`, interface du back dans `docs/starter.md`, serveur factice de référence `tests/conformance/fakeserver`).
- Surfaces, dans l'ordre :
  1. `template/apps/{% if back_tech == 'go' %}api{% endif %}/` : module Go (`cmd/api`, `internal/{users,notes,auth,platform/*}`, `migrations/`), `sqlc.yaml`, `.golangci.yml`, `Dockerfile`, `Makefile`, `README.md.jinja`, référence de performance.
  2. `template/docs/security-baseline.md.jinja` (SEC-8) et ses déclarations (copier.yml, manifeste de surface, fiche générée `starter-platform`).
  3. `template/starter.mk` (base PostgreSQL de test démarrée avant `test` et `conformance`), `template/.env.example`, `template/.github/workflows/app-ci.yml`, `template/.github/dependabot.yml`, `template/docs/starter.md.jinja` (état du socle Go).
  4. `tests/unit/test-starter-go-api.sh` (preuves de chaque exigence, volet réel avec `AIC_STARTER_LIVE=1`) ; `tests/unit/test-starter-engine.sh` (liste des fichiers générés par techno, matrice réelle déléguée au test du back livré) ; `.github/workflows/starters-matrix.yml` si besoin.
- Contrats : HTTP = `apps/api/openapi.yaml` du lot 2 sans divergence ; interface du back sous test de `docs/starter.md` ; journaux JSON sur la sortie standard ; cibles `make` du lot 1.
- Choix d'architecture prévus : routeur maison sur `net/http` (inventaire `ROUTES_FILE`, `404`/`405` au format Problem, `HEAD` servi avec les contrôles du `GET`) ; sessions web, demandes de connexion en cours et utilisateurs en base (PRF-5 : aucun état indispensable en mémoire) ; rafraîchissement sérialisé par verrou de ligne en transaction ; cache JWKS maison (téléchargement seulement sur `kid` inconnu ou après une heure, au plus un par seconde) avec vérification par `golang-jwt` ; outils figés par la directive `tool` de `go.mod` (`golangci-lint`, `sqlc`, `govulncheck`, `goose` en bibliothèque).
- Checks par étape : `go vet`, `gofmt`, `golangci-lint`, contrôle d'imports, tests unitaires et d'intégration (PostgreSQL réel, schéma jetable), couverture ≥ 80 % (`internal/auth`, `internal/users`, `internal/notes`), `govulncheck`, image et ses mesures, suite de conformité `exec` ; puis `make check` sur un rendu neuf, `bash tests/run-unit-tests.sh`, quality gate, `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-04`.

## 2026-11-27 — aic-dev, lot 05 : implémentation et vérification

- Socle livré dans `template/apps/{% if back_tech == 'go' %}api{% endif %}/` : `cmd/api` (point d'entrée unique, sous-commande `migrate`), `internal/users`, `internal/notes` (exemple), `internal/auth` (jetons, garde, session web), `internal/platform/{apperr,config,db,input,logging,metrics,page,problem,web}` et aides de test `dbtest`, `oidctest`, `migrations/` (goose embarqué), `sqlc.yaml`, `.golangci.yml`, `Dockerfile` distroless, `Makefile`, `README.md.jinja`, `cmd/api/testdata/perf-reference.json`.
- Gabarit : `docs/security-baseline.md.jinja` (nouveau fichier du code de départ, déclaré dans `copier.yml`, le manifeste de surface et la fiche générée `starter-platform`) ; `starter.mk` (cible `infra-db`) ; `.env.example` (variables du back) ; `app-ci.yml` (étape `conformance`) ; `dependabot.yml` (`gomod`, `docker`) ; `docs/starter.md.jinja`, `back.md.jinja`, `tech-go.md.jinja` (renvois au socle).
- Suite de conformité du lot 2 : verte du premier coup contre le back (`conformance exec`, 76 cas par émetteur, deux émetteurs, passages « métriques éteintes » et « base injoignable »).
- `make check` sur un rendu neuf `back_tech=go`, `starter_code=true` : vert en 1 min 48 (couverture 86,5 %, binaire identique sur deux constructions, image contrôlée, `govulncheck` sans vulnérabilité, conformité `full`, prêt en 0,27 s et 0,06 s).

### Défauts trouvés pendant le lot (QLT-3 : test rouge avant la correction)

- `internal/platform/web/web_test.go::TestLimiterBlocksProgressively` — rouge (« refusals must block longer and longer: 20 20 20 ») : le délai de recharge masquait la pénalité progressive ; corrigé dans `ratelimit.go` (recharge plus pénalité).
- `internal/platform/web/web_test.go::TestServerClosesFreshConnectionsAtStop` — rouge sans la correction (« stop took 5.31s ») : une connexion acceptée sans requête retardait l'arrêt de 5 s ; corrigé dans `server.go` (fermeture de ces connexions au début de l'arrêt). Constaté d'abord sur `TestStartStopAndRestart` (arrêt en 5,27 s).
- Volet réel « DAT-1 » de `tests/unit/test-starter-go-api.sh` — rouge (« /bin/sh: syntax error near unexpected token `newline' ») : dans `LOAD_ENV` de `apps/api/Makefile`, le motif `#*` devenait un commentaire du shell, ce qui cassait `make migrate` et `make dev` ; corrigé en citant le `#`.
- Volet réel « remove-example » — rouge (« gofmt: files not formatted: cmd/api/main.go ») : le retrait du bloc d'import laissait une ligne vide ; `make remove-example` reformate désormais les fichiers qu'il modifie.
- Défauts de test corrigés (pas du socle) : test d'index qui lisait le catalogue de tous les schémas pendant que d'autres paquets supprimaient les leurs ; mesure PRF-1 faussée par les tests parallèles (assertion déplacée dans le passage de conformité) ; témoins de `test-starter-go-api.sh` qui échouaient à la compilation ou sur `unused` au lieu du contrôle visé.

### Table de traçabilité (exigences du lot)

| Exigence | Preuve |
|---|---|
| Pile (§ 7) | `tests/unit/test-starter-go-api.sh` « Pile (§ 7) et MNT-2 » (pgx, golang-jwt, goose dans `go.mod` ; sqlc, golangci-lint, govulncheck par `tool` ; aucun cadre ni ORM dans le binaire ; `log/slog` ; `CGO_ENABLED=0` ; distroless) ; volet réel `make check` |
| Contenu minimal (§ 7) | `test-starter-go-api.sh` « Contenu minimal et ARC-1 » (seize briques) |
| ARC-1 | `test-starter-go-api.sh` « Contenu minimal et ARC-1 » (structure du preset rendu, dossiers de premier niveau exacts, quatre fichiers par domaine, pas de `pkg/`) |
| ARC-2 | `apps/api/cmd/api/architecture_test.go::TestArchitectureImports`, `::TestArchitectureLayers`, `::TestImportViolationsAreDetected` (lancés par `make lint`) ; témoins `domain-import`, `service-http`, `handler-pgx` de `test-starter-go-api.sh` |
| ARC-3 | `gochecknoglobals` (`.golangci.yml`) et témoin `mutable-global` ; `cmd/api/architecture_test.go::TestEveryConstructorIsWired` ; `cmd/api/main_test.go::TestSingleEntryPointWiresTheContract` |
| ARC-4 | `apps/api/internal/notes/notes_test.go` (`TestNoteLifecycle`, `TestAnotherOwnersNoteIsNotFound`, `TestPaginationIsStableAndBounded`) ; conformité `CTR-2 notes-lifecycle` ; README « Ajouter une feature » |
| AUT-1 | conformité `AUT-1 token-*` (17 cas), `AUT-1 key-rotation`, `AUT-1 keys-cached` ; `internal/auth/verifier_test.go::TestVerifierChecksEveryToken`, `::TestKeySetCachesAndFollowsRotation`, `::TestKeySetBoundsDownloads` |
| AUT-2 | conformité `AUT-2 anonymous-inventory`, `served-routes-declared`, `undeclared-paths-closed` ; `cmd/api/main_test.go::TestSingleEntryPointWiresTheContract` ; `internal/platform/web/web_test.go::TestRegistrationRefusesMistakes` |
| AUT-3 | conformité `AUT-3 role-required-everywhere`, `other-user-notes-refused`, `other-user-isolated`, `roles-claim-only`, `web-session-rights` ; `internal/auth/session_test.go::TestGuardRefusals` |
| AUT-4 | conformité `AUT-4 registered-at-first-request`, `identity-key-issuer-subject`, `identity-key-after-restart`, `account-deleted` ; `internal/users/users_test.go::TestRegisterAndDeleteOnPostgres`, `::TestConcurrentFirstRequestsShareOneAccount` |
| AUT-6 | conformité `AUT-6` (onze cas) ; `internal/auth/session_test.go::TestWebSessionLifecycle`, `::TestWebSessionRefreshRotatesAndEnds`, `::TestConcurrentRequestsRefreshOnce`, `::TestCallbackRefusals` |
| AUT-7 | conformité `AUT-7 rate-limited-login`, `rate-limited-callback`, `security-events-logged`, `log-without-token`, `log-without-personal-data`, `metrics-without-token` ; `web_test.go::TestLimiterBlocksProgressively`, `::TestWrapLimitsAPublicRoute` |
| AUT-8 | conformité `AUT-8 same-result-with-two-issuers` (ES256 et RS256, deux audiences, deux clients) ; README « Variables » (trois variables) |
| SEC-1 | conformité `SEC-1` (six cas) ; `internal/notes/notes_test.go::TestInputValidation` |
| SEC-2 | requêtes `sqlc` (`queries.sql`) ; `cmd/api/architecture_test.go::TestNoSQLBuiltByConcatenation` (couvre `pgx`) et témoin `sql-concat` |
| SEC-3 | conformité `SEC-3 errors-without-detail`, `internal-failure-without-detail`, `no-internal-detail`, `start-answers-checked` ; `internal/platform/problem/problem_test.go::TestRespondMapsErrorsInOnePlace` |
| SEC-4 | conformité `SEC-4 security-headers`, `cors-allow-list`, `headers-on-every-answer` ; un seul point : `web.Chain` (`web_test.go::TestChainHeadersCORSAndRecovery`) |
| SEC-5 | volet réel : gitleaks vert sur le rendu, secret planté détecté ; contrôle `.env.example` (valeurs `dev-only-` seulement) |
| SEC-6 | `make audit` (`govulncheck`) dans `make check` et la CI ; témoin réel `github.com/dgrijalva/jwt-go v3.2.0` rouge |
| SEC-7 | `cmd/api/image_test.go::TestImage` (utilisateur `nonroot`, `--read-only`, `--cap-drop=ALL`, arrêt 0) lancé par `make build` |
| SEC-8 | `docs/security-baseline.md` : les 259 exigences ASVS 4.0.3 de niveau 2, chacune une fois (86 lignes détaillées, les autres regroupées par raison et à la charge du projet), inventaire des données (V8.3.4, V8.3.8) ; `test-starter-go-api.sh` « SEC-8 » compare les identifiants à la liste officielle et vérifie chaque preuve, FR et EN ; relecture Codex |
| MOD-1 | README « Ajouter une feature » (7 étapes) ; volet réel : domaine `tasks` ajouté en suivant la procédure, `make lint` et tests verts |
| REU-1 | `test-starter-go-api.sh` « REU-1 » (erreurs, pagination, validation, transaction : une implémentation chacune) |
| MNT-1 | `make lint` : `gofmt`, `go vet`, `golangci-lint` « 0 issues », contrôles d'architecture, `sqlc diff`, `go mod tidy -diff` |
| MNT-2 | `go.mod`/`go.sum`, toolchain, `tool`, images par empreinte, Dependabot `gomod`/`docker` ; `make build` construit deux fois et compare |
| MNT-3 | `test-starter-go-api.sh` « MNT-3 » (six sections) ; relecture Codex pas à pas |
| PRF-1 | `cmd/api/conformance_test.go::TestConformance` (moins d'une seconde jusqu'à `/readyz` pour chaque démarrage du lanceur ; en CI, médiane de neuf démarrages tour à tour avec le back de la version de base construit sur le même runner, +20 % strictement : étape `perf-baseline` de `app-ci.yml`, étape de la matrice ; référence du poste du lot, arm64 0,0154 s, appliquée avec `PERF_ENFORCE=1`) ; `cmd/api/perf_test.go::TestPairedStartsCompareOnTheSameMachine` ; `main_test.go::TestStopIsBoundedWhileAQueryWaitsForALock`, `web_test.go::TestServerStopIsBoundedByTheGrace` (arrêt borné) ; `cmd/api/perf_test.go::TestPerfComparisonRefusesARegression` (témoin) ; `cmd/api/main_test.go::TestStartStopAndRestart` (sortie 0 sur `SIGTERM`) ; `web_test.go::TestServerClosesFreshConnectionsAtStop` |
| PRF-2 | `internal/notes/notes_test.go::TestListQueryCount` (même nombre de requêtes pour 1 et 61 notes, deux au plus), `::TestIndexExists`, `::TestPaginationIsStableAndBounded` |
| PRF-3 | `cmd/api/image_test.go::TestImage` (moins de 30 Mo ; taille exportée et mémoire tenue par Go `go_memory_held_bytes`, +20 % au plus de `testdata/perf-reference.json` en CI : arm64 15,35 Mo et 7,27 Mo, amd64 16,09 Mo et 7,35 Mo) ; `cmd/api/perf_test.go::TestPerfComparisonRefusesARegression` |
| PRF-5 | `cmd/api/main_test.go::TestStartStopAndRestart` (session ouverte avant un vrai redémarrage du processus, valide après) ; `internal/auth/session_test.go::TestSessionSurvivesARestart` |
| DAT-1 | volet réel « DAT-1 » (`make migrate` sur base vide : 3 puis 0) |
| DAT-2 | `internal/platform/dbtest` (schéma jetable migré par test) ; `make test` (`REQUIRE_DB=1`) ; témoin hors base |
| OBS-1 | conformité `OBS-1 health`, `request-id`, `structured-logs`, `metrics`, `metrics-disabled`, `readiness-reports-dependency` ; `internal/platform/metrics/metrics_test.go::TestRegistry` |
| EXP-1 | `Dockerfile`, README « Déployer », `.env.example` ; `make build` (CI) ; `test-starter-go-api.sh` « EXP-1 » |
| PRV-1 | conformité `PRV-1 personal-data-flows`, `log-without-personal-data`, `metrics-without-personal-data`, `AUT-4 account-deleted` ; `notes_test.go::TestAccountDeletionRemovesNotes`, `users_test.go::TestHandlers` ; la session web en cours survit à la suppression du compte (contrat `AUT-6 csrf-required`), écrit dans `docs/security-baseline.md` (V8.3.2, inventaire des données) |
| QLT-1 | volet réel « QLT-1 / CTR-4 » (`make check` sur un rendu neuf) |
| QLT-2 | `make test` (seuil 80 % sur `internal/auth` et les domaines, 86,5 % mesuré) ; témoin `COVER_MIN=101` rouge |
| QLT-3 | section « Défauts trouvés pendant le lot » ci-dessus |
| CTR-4 | `make conformance` (`cmd/api/conformance_test.go::TestConformance`, `VERDICT CTR-4 pass`) dans `make check` et la CI ; volet réel « CTR-4 » : suite en mode `run` (74 cas, profil `full`) contre le back démarré par `make -C apps/api dev` |
| Principe 5 (poste neuf avec Docker) | volet réel « Principe 5 » : `make check` vert sans Go ni compilateur C sur le poste (image d'outils `Dockerfile.toolchain`), `make dev` sans Go avec connexion Keycloak réelle |
| `make dev` (vision, principe 5) | volet réel « make dev » : PostgreSQL, Keycloak, migrations, API ; connexion d'`alice` par le formulaire de Keycloak (Authorization Code + PKCE), session `HttpOnly`, note créée avec le jeton CSRF, déconnexion |
| remove-example | volet réel « remove-example : back seul » (aucun client créé, profil `core`, témoin `full` rouge) et « paire » (client régénéré sans notes) |

## 2026-11-27 — Ronde 1 de Codex (delta `sha256:fdac04c2…`)

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`) : `VERDICT: blocked`. Le message final de Codex a été détourné par le contrôle de fraîcheur de fin de tour (fiches co-propriétaires `core/starter-engine` et `core/aic-surface-canonical` sans trace) ; la revue de fond, dans le journal complet, porte cinq constats : A1 (majeur) échéance d'accès de la session fondée sur `expires_in` seul, `exp` signé ignoré ; A2 (majeur) déconnexion concurrente d'un rafraîchissement révoquant l'ancien jeton ; A3 (bloquant) recherche de réutilisation non consignée pour les nouvelles briques ; A4 (majeur) `kid` inconnus en attente cumulée ; A5 (majeur) preuves ASVS inexactes (V3.3.2 sans inactivité, V13.2.2 rattachée aux réponses).
- Complétude : `COMPLETUDE: 7 manques (5 majeurs, 2 mineurs)` : C1 = A1 ; C2 (majeur) principe 5, Go exigé sur le poste ; C3 = A5 (+ V3.3.4 absente) ; C4 (majeur) régression de PRF-1 non contrôlée ; C5 (majeur) référence mémoire amd64 supposée ; C6 (mineur) réponses écrites hors du journal d'accès ; C7 (mineur) volet réel non rejoué en CI.
- Défauts distincts ouverts : 11 (`aic.sh dev round --verdict=blocked --open=11` → `continue`).
- Corrections : A1 échéance bornée par le `exp` signé ; A2 déconnexion sous le verrou de la session ; A4 téléchargements partagés, budgétés, annulables ; C6 journal et métriques autour de toute la chaîne (chacun avec son test rouge puis vert) ; A3 recherche consignée (Décisions) et fiche de capacité `core/starter-go-platform` ; A5/C3 inactivité et durée maximale décidées par le back (`SESSION_IDLE_TTL`, test rouge puis vert), V13.2.2 rattachée aux cas d'entrées, V3.3.4, V3.5.2, V8.3.7 et V14.2.2 ajoutées ; C2 repli conteneurisé (`Dockerfile.toolchain`, mode conteneur de `apps/api/Makefile`, Keycloak `--hostname`) ; C4/C5 références mesurées par architecture, jauge `go_memory_held_bytes`, comparaison appliquée en CI avec test témoin ; C7 job `go-api` de `starters-matrix.yml` ; traces ajoutées aux worklogs de `core/starter-engine` et `core/aic-surface-canonical`.

## 2026-11-27 — Ronde 2 de Codex (delta `sha256:5de7bd04…`) et corrections

- Revue adverse croisée (`codex:gpt-6-astra:high`) : `VERDICT: blocked`. P1, P2, P4 (clés) levés ; P5 (majeur) non levé : réauthentification annoncée sans fraîcheur exigée chez le fournisseur, V3.5.1 mal rattachée ; nouveaux : N1 (bloquant) capacités du socle hors du registre obligatoire, N2 (majeur) découverte du fournisseur sous verrou non annulable, échecs non partagés, N3 (majeur) mode conteneur qui perd les variables de l'environnement.
- Complétude : `COMPLETUDE: 2 manques (2 majeurs, 0 mineurs)` : M1 marge de 50 ms qui laisse passer plus de 20 % de régression de PRF-1 ; M2 SEC-8 incomplet (V8.3.4 mal prouvée, V8.1.4 et V8.3.8 absentes, exhaustivité non vérifiée).
- Défauts distincts ouverts : 6 (`aic.sh dev round --verdict=blocked --open=6` → `continue`).
- Corrections :
  - N1 : `check-features.sh` (et miroir) ne retire plus que les guillemets qui entourent la valeur (test `test-check-features-quoted-paths.sh`, rouge puis vert) ; racine `starter-go` dans `.ai/project/utility-roots.json`, quatorze capacités `starter-go/*` déclarées par `core/starter-go-platform` (fichiers littéraux), refus d'un fichier hors racine vérifié ; traces dans `core/feature-mesh`, `workflow/utility-capability-reuse`, `core/dogfood-runtime-sync`.
  - N2 : découverte partagée, détachée, à délai croissant après échec (`discovery_test.go`, rouge puis vert).
  - N3 : variables du back transmises au conteneur, ports, hôtes et adresses calculés depuis les valeurs effectives ; volet réel « make dev sans Go : l'environnement l'emporte sur le fichier ».
  - M1 : médiane de neuf démarrages, comparaison stricte à +20 %, clé `ready_noise_seconds` retirée (témoin rouge puis vert), références remesurées.
  - P5 : `max_age` à chaque connexion, `auth_time` trop ancien refusé (`TestSignInAsksForARecentAuthentication`, rouge puis vert ; volet réel contre Keycloak : reconnexion sans formulaire sous `max_age`, mot de passe redemandé au-delà).
  - M2 : référentiel exhaustif (259 exigences, contrôle contre la liste officielle), inventaire des données ; fermer les sessions web dans `DELETE /v1/me` a été essayé (tests rouges puis verts) puis retiré : le cas de conformité `AUT-6 csrf-required` exige que la session survive à la suppression du compte (décision et signalement) ; `Content-Disposition` (V14.4.2, rouge puis vert), absence de `Server` (V14.3.3) et `crypto/rand` (V3.2.4) vérifiés (propriétés déjà vraies : contrôle `crypto/rand` éprouvé par mutation).
- Vérification de la ronde 2 : volet réel de `test-starter-go-api.sh` vert (17 min 40 s ; `make check` en 89 s, couverture 88,7 %). Suite unitaire complète : 115/116, échec de `test-starter-api-contract` dû au port 5432 déjà pris par un autre projet du poste ; le rendu de ce test porte désormais le vrai back Go, qui démarre PostgreSQL : port libre écrit dans `.env` avant son `make check` (trace dans le worklog de `core/starter-api-contract`).

## 2026-11-27 — Ronde 3 de Codex (delta `sha256:07b2921b…`) et corrections

- Revue adverse croisée (`codex:gpt-6-astra:high`) : `VERDICT: go avec réserves`. Les huit constats précédents (P1 à P8) levés ; ouverts : N1 (majeur) l'arrêt n'annule pas les requêtes encore en cours à la fin de `SHUTDOWN_GRACE` (une requête SQL bloquée sur un verrou retient le processus), N2 (mineur) la commande `migrate` du README échoue faute des variables du fournisseur.
- Complétude : `COMPLETUDE: 5 manques (4 majeurs, 1 mineurs)` : PRF-1 référence amd64 mesurée sous émulation et choisie par architecture, sans rapport avec la machine de CI ; SEC-8 V2.2.1 rattachée à la limitation par client ; MOD-1 `remove-example` débranche un domaine ajouté selon le README ; EXP-1 commande `migrate` (= N2) ; mineur : statut contradictoire de la mémoire amd64 dans la fiche.
- Défauts distincts ouverts : 6 (`aic.sh dev round --verdict="go avec réserves" --open=6`). Le script répond `deliver`, mais la règle du mainteneur (même ronde : adverse sans majeur et complétude sans majeur) n'est pas remplie : ronde 4.
- Corrections :
  - N1 : contexte de base annulé et connexions fermées à la fin du délai (`server.go`) ; `TestServerStopIsBoundedByTheGrace` (rouge puis vert) et `TestStopIsBoundedWhileAQueryWaitsForALock` (vrai processus, suppression du compte bloquée par un verrou PostgreSQL, `SIGTERM` ; rouge sur l'ancien serveur, version note : « still runs 5 s after SIGTERM » ; passé ensuite sur les routes du compte, le test de notes ne survivant pas à `make remove-example`).
  - N2 / EXP-1 : `migrate` ne charge que `DATABASE_URL` et `LOG_LEVEL` (`config.LoadMigration`) ; `TestMigrateNeedsOnlyTheDatabase` (rouge puis vert) ; volet réel : commande du README exécutée telle quelle sur l'image.
  - PRF-1 : comparaison tour à tour avec le back de la version de base construit sur la même machine (`PERF_BASELINE_BIN`, étape `perf-baseline` de `app-ci.yml`, étape de la matrice) ; référence du fichier appliquée seulement sur le poste du lot (`PERF_ENFORCE=1`) ; `TestPairedStartsCompareOnTheSameMachine` (rouge à la compilation, fonction absente, puis vert) ; volet réel : `make check` comparé à une base.
  - V2.2.1 : rattachée au fournisseur d'identité et au projet.
  - MOD-1 : guide (FR, EN) qui branche le domaine hors des blocs d'exemple avec ses propres schémas ; `remove-example` garde `Cursor` et `Limit` s'ils servent encore ; volet réel : ajout de `tasks`, retrait de l'exemple et `make check` sur le même rendu.
  - Mineur : point « mémoire amd64 (hypothèse) » de la fiche corrigé.
- Vérification de la ronde 3 : `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-04` → `BASELINE: ok reason=suite-verte` (suite complète, 25 min 34 s) ; volet réel de `test-starter-go-api.sh` vert (16 min 19 s ; `make check` en 82 s, couverture 88,7 %, démarrage comparé à une base : médiane 15,2 ms contre 14,8 ms).

## 2026-11-28 — Ronde 4 de Codex (delta `sha256:1d0f84f0…`) et corrections

- Revue adverse croisée (`codex:gpt-6-astra:high`) : `VERDICT: go avec réserves`. Les dix constats précédents levés ; nouveaux : N1 (majeur) un `OIDC_ISSUER` terminé par `/` est tronqué, les jetons qui portent exactement cet émetteur sont refusés ; N2 (mineur) une session échue n'est pas supprimée à sa lecture, contrairement à l'inventaire.
- Complétude : `COMPLETUDE: 2 manques (2 majeurs, 0 mineurs)` : PRF-1 la comparaison du démarrage disparaît en mode conteneur (`PERF_BASELINE_BIN` ni transmis ni monté), témoin de ralentissement demandé ; SEC-8 et principe 6 : après `make remove-example`, le référentiel cite les tests supprimés de `notes` et des cas `fullOnly`.
- Défauts distincts ouverts : 4 (`aic.sh dev round --verdict="go avec réserves" --open=4` → `deliver`, mais la règle du mainteneur n'est pas remplie : ronde 5).
- Corrections :
  - N1 : émetteur conservé exactement, découverte sans `/` final (Go et mode conteneur) ; `TestIssuerWithATrailingSlash` et `TestIssuerKeptExactly` (rouges puis verts : « /auth/login: 503 », « issuer = "https://idp.example/realms/app" ») ; `TestLoadDefaults`, qui codifiait la troncature, aligné.
  - N2 : session échue supprimée à sa lecture ; `TestExpiredSessionIsDeletedWhenRead` (rouge : « the expired session (and its refresh token) is still stored ») ; inventaire précisé.
  - PRF-1 : `PERF_BASELINE_BIN` monté dans le conteneur ; volet réel sans Go : comparaison vérifiée et témoin retardé de 100 ms rouge avec `PERF_ENFORCE=1`.
  - SEC-8 : `input_test.go::TestDecodeChecksTheRequest` (protections communes hors de l'exemple) ; filtre du référentiel dans `make remove-example` (essayé sur un rendu neuf : 0 référence à `notes`, 0 cas `fullOnly` après, 7 avant) ; volet réel : référentiel revérifié après chaque retrait.

## 2026-11-28 — Ronde 5 de Codex (delta `sha256:13f99aee…`) et corrections

- Revue adverse croisée (`codex:gpt-6-astra:high`) : `VERDICT: go avec réserves`. Les douze constats précédents levés ; nouveau : N1 (majeur) l'activité d'une session n'était écrite qu'au-delà d'une minute d'écart, donc avec `SESSION_IDLE_TTL=1m` une session active pouvait être fermée.
- Complétude : `COMPLETUDE: 1 manques (1 majeurs, 0 mineurs)` : SEC-1 / V5.1.1, la pagination acceptait des paramètres de requête inconnus ou répétés.
- Vérification de la ronde 4 : volet réel vert (20 min 44 s), `BASELINE: ok reason=suite-verte` (25 min 16 s).
- Défauts distincts ouverts : 2 (`aic.sh dev round --verdict="go avec réserves" --open=2` → `deliver`, règle du mainteneur non remplie : ronde 6).
- Corrections :
  - N1 : activité écrite à chaque requête, `GREATEST` contre le recul ; `TestRegularActivityKeepsTheSessionOpen` (rouge : « request 3, 20 s after the previous one: 401 »).
  - SEC-1 / V5.1.1 : `web.Route.Query` et contrôle du routeur après la règle d'accès ; `page.Parse` refuse les autres paramètres ; `TestRouterRefusesUndeclaredQueryParameters` et `TestParseRefusesOtherParameters` (rouges puis verts), cas HTTP ajoutés à `notes_test.go::TestInputValidation` ; guide d'ajout de domaine (étape 5) et référentiel mis à jour.

## 2026-11-28 — Ronde 6 de Codex (delta `sha256:bf8f016d…`) : livrable

- Revue adverse croisée (`codex:gpt-6-astra:high`) : `VERDICT: go avec réserves`. Les treize constats précédents levés ; aucun bloquant ni majeur ; un mineur : N1, sur `/auth/callback`, un paramètre inconnu ou répété est refusé par le routeur avant la limitation de débit et le journal `auth.login.failed`, donc ces refus ne consomment pas le quota et ne sont pas journalisés comme échecs de connexion (aucun échange avec le fournisseur, aucune session).
- Complétude : `COMPLETUDE: 0 manques (0 majeurs, 0 mineurs)`.
- Défauts distincts ouverts : 1 mineur (`aic.sh dev round --verdict="go avec réserves" --open=1` → `deliver`). Règle du mainteneur remplie dans la même ronde (adverse sans bloquant ni majeur, complétude sans majeur) : livraison. Le mineur va dans la description de PR et « À vérifier avant fusion », sans reclassement.
- Vérification sur ce delta : volet réel de `test-starter-go-api.sh` vert (20 min 6 s ; `make check` en 87 s, couverture 88,4 %, démarrage 14,9 ms contre 14,9 ms pour la base ; image 15,3 Mo ; mémoire au repos 7,1 Mo).

## 2026-11-28 — aic-dev : PR ouverte

- Étape 7 d'aic-dev, niveau `risky` (raisons : contrôles `check-features.sh` et son miroir, workflows de CI, code d'authentification du socle, et 32 autres) ; revue adverse croisée Codex, six rondes ; complétude Codex à chaque ronde.
- Preuve : `.docs/features/core/starter-go-api/review/2026-11-28-bf8f016d.md` (revue de la ronde 6, chemins rendus relatifs).
- Livraison : commit `0234c55e` (delta commité = delta revu `sha256:bf8f016d…`), branche `aic/core-socles-techniques-05` poussée, PR https://github.com/qhuy/ai_context/pull/38 vers `claude/exciting-mayer-rfk4er` ; `BASELINE: ok reason=suite-verte`.
- À vérifier avant merge :
  - [ ] N1 (mineur, Codex ronde 6) : appliquer la limitation de débit et le journal `auth.login.failed` aux retours de connexion refusés pour un paramètre inconnu ou répété (le routeur les refuse aujourd'hui avant le gestionnaire de `/auth/callback`).

## 2026-11-29 — Trace du lot 06 (core/starter-expo-app)

- `docs/security-baseline.md` gagne les lignes du front Expo (MASVS et cible web), sans toucher aux lignes ASVS du back.

## 2026-11-29 — Trace du lot 06, corrections (core/starter-expo-app)

- `docs/security-baseline.md` : preuves du front précisées (MASVS-NETWORK-1, MASVS-PRIVACY-1, Web V1.14.6, Web V8.2.3) ; aucune ligne ASVS du back modifiée.

## 2026-11-30 — Trace du lot 07 (core/starter-dotnet-api)

- `docs/security-baseline.md` gagne les tables du back .NET (`dotnet_rows`, `dotnet_other_rows`), choisies selon `back_tech` ; les lignes et le rendu du back Go ne changent pas.

## 2026-12-01 — Trace du lot 08 (core/starter-react-web)

- `template/docs/security-baseline.md.jinja` gagne la liste `react_rows` et une partie « Front (apps/web, React/Next) » rendue seulement pour `front_tech=react` (23 exigences ASVS du navigateur et de l'application web) ; les lignes du back Go, leur ordre et leurs preuves sont inchangés.

## 2026-12-01 — Trace du lot 09 (core/starter-python-api)

- `template/docs/security-baseline.md.jinja` gagne les listes `python_rows` et `python_other_rows`, rendues pour `back_tech=python` (même découpage des 259 exigences, preuves Python) ; le titre et le choix des lignes passent par une table `go`/`dotnet`/`python` ; les lignes du back Go, leur ordre et leurs preuves sont inchangés.

## 2026-12-01 — Trace du lot 10 (core/starter-flutter-app)

- Ajout seulement, pour le front Flutter : `docs/security-baseline.md.jinja` gagne la section « Front (apps/mobile, Flutter) » (24 contrôles MASVS, `flutter_rows`), sans toucher aux lignes du back ; `infra/idp/realm-app.json.jinja` déclare l'adresse de retour `com.example.<nom>://auth/callback` aussi pour `front_tech=flutter` (même schéma que pour Expo). Contrat d'API et suite de conformité inchangés.

## 2026-12-15 — Go 1.27.5 (audit de sécurité rouge sur Go 1.27.4)

- Constat : `test-starter-api-contract` rouge sur la branche et sur `main` (e8e48e11) à l'étape `make check` du projet rendu ; `govulncheck` signale cinq failles de la bibliothèque standard de Go 1.27.4, corrigées en 1.27.5. Les trois suites du 2026-12-10 étaient vertes : les avis ont été publiés depuis.
- Correction : `toolchain go1.27.5` dans `go.mod` ; `golang:1.27.5@sha256:69a66737…` dans les trois `Dockerfile.toolchain` (Go, Python, .NET) ; `golang:1.27.5-alpine@sha256:116c17d8…` dans `Dockerfile` ; `golang:1.27.5-alpine` dans `infra/conformance/Makefile`. Le commentaire daté de `perf-reference.json` (mesure du 2026-11-27 sous 1.27.4) est laissé tel quel.
- Preuve : `bash tests/run-unit-tests.sh tests/unit/test-starter-api-contract.sh tests/unit/test-starter-go-api.sh tests/unit/test-starter-python-api.sh tests/unit/test-starter-dotnet-api.sh` : 4 tests verts (378 s).
- Relecture croisée Codex (`review/2026-12-15-b4c7d3b0.md`) : go avec réserves. Retenu : la fiche disait à tort que Dependabot suit toutes les versions de Go d'un projet rendu ; il ne lit pas `infra/conformance/Makefile` (`template/.github/dependabot.yml`, dossiers `/apps/*`). Phrase corrigée, limite inscrite ; `progress.updated` mis au jour. Non retenu dans ce lot : déplacer l'image de conformité dans un fichier Docker suivi par Dependabot (évolution à part, à décider).
- Suite complète sur le correctif : `BASELINE: ok reason=suite-verte` (143 tests).

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-starter-go-api.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `starter-go-api/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Socle back Go avec authentification OpenID Connect et module d'exemple `notes` (PR #66, sur `main`).
- Go 1.27.5 (`1cbd141c`) n'est que sur la branche ; il rejoindra `main` avec la demande de fusion 79.
- Reporté : constat mineur N1 (limitation de débit et journal `auth.login.failed` sur les retours de connexion refusés pour un paramètre inconnu ou répété), non corrigé.

### Commit suggéré
docs(core): clôturer la fiche starter-go-api

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-go-api.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-25 — Contrôle d'image : conteneurs supprimés même en cas d'échec

- `cmd/api/image_test.go` : le conteneur créé pour mesurer la taille de l'image est supprimé par `t.Cleanup` dès sa création, et non plus seulement après un export réussi. Le conteneur lancé (`api-image-test-*`) est supprimé par son nom, nettoyage enregistré avant `docker run -d` : un lancement en échec ne le laisse plus.
- Correction reprise de la PR 74, dont le reste est remplacé par le nettoyage livré le 2026-12-10 dans `tests/unit/test-starter-api-contract.sh` (`core/starter-api-contract`).
- Défauts semblables cherchés dans `template/` : le contrôle d'image .NET (`ImageTests.cs`) supprime déjà ses conteneurs dans un bloc `finally`.
- Preuve avant et après, sur un rendu neuf (Go 1.27.5, Docker 29.10.2) avec une image témoin dont la commande n'existe pas : `TestImage` échoue dans les deux cas ; un conteneur `api-image-test-*` reste avec l'ancien code, aucun avec le nouveau.

## 2026-12-27 — surface traversée par `core/starter-engine`

- `make remove-example` échouait toujours sur une coupure de ligne refusée par yq. Détail et test : journal de `core/starter-engine`, même date.

## 2026-12-27 — traversée par `core/starter-engine` : fichiers rendus après un arrêt

- Le conteneur d'outils Go transmet l'arrêt à la cible, attend sa fin et rend les fichiers à l'utilisateur du poste. Le volet réel refuse tout fichier étranger après l'arrêt.
  Cause et preuves : worklog de `core/starter-engine`, même date.

## 2026-12-27 — traversée par `core/starter-engine` : cache Go supprimable

- Le conteneur d'outils garde le cache Go du projet modifiable (`-modcacherw`) : le dossier du projet peut être supprimé.
  Cause et preuves : worklog de `core/starter-engine`, même date.

## 2026-12-27 — deux vérifications en même temps

- Échec sur la PR 111 (Ubuntu) : `golangci-lint` prend un verrou commun au poste et refuse d'attendre ; un autre test vérifiait un projet Go.
  Reproduit ici avec deux copies lancées ensemble (code 3), puis corrigé par `--allow-serial-runners` : les deux finissent sans défaut.
- Le test lance désormais deux `make lint` en même temps.

## 2026-12-27 — Premier passage complet sous Windows (core/aic-shell-windows-arguments)

- Le volet Docker du test demande des conteneurs Linux : la machine Windows de GitHub a un Docker limité aux conteneurs Windows.
- `make conformance` : sous Windows, Go ne lance un programme que si son nom porte une extension connue ; le back de test est construit en `.exe` et son chemin écrit avec des `/`. Même refus observé sur le serveur factice ; correction du gabarit non essayée sous Windows, où la CI n'a pas PostgreSQL.
