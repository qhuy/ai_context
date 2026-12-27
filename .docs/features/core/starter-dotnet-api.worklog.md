# Worklog — core/starter-dotnet-api

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Socle .NET conforme au contrat d'API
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

## 2026-11-30 — aic-dev, lot 07 du chantier socles-techniques : plan (aic-dev-plan)

- Exécution : aic-dev, option de chantier autonome (`AI_CONTEXT_DEV_UNATTENDED=1`). Branche `aic/core-socles-techniques-07` créée depuis `origin/aic/core-socles-techniques-06`, sans suivi amont ; BASE_SHA = fd47699b. Base des PR : `claude/exciting-mayer-rfk4er`.
- Conventions lues (producteur, relecteur, juge) : `template/.ai/rules/tech-dotnet.md.jinja`, `template/.ai/rules/stack-auth.md.jinja`, `template/.ai/rules/back.md.jinja`, `template/.ai/rules/security.md.jinja`, `template/.ai/rules/architecture.md.jinja`, `.ai/rules/utility-reuse.md`.
- Héritage : `core/starter-engine` (convention « une techno par dossier » `template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/`, contrat de cibles `lint test build audit dev migrate conformance remove-example`, ligne `STARTER_TECH := dotnet`, bouchon du moteur pour un back livré) ; `core/starter-api-contract` (contrat `apps/api/openapi.yaml`, suite `infra/conformance`, interface du back sous test dans `docs/starter.md`) ; `core/starter-go-api` (socle back de référence : mêmes choix de comportement HTTP, `Makefile` avec repli dans une image d'outils figée, preuve en volet réel, référentiel ASVS) ; `core/starter-expo-app` (paire Go × Expo, sans effet direct ici).
- Surfaces, dans l'ordre :
  1. `template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/` : solution .NET 10 (`src/Api` : `Program.cs` point d'entrée unique, `SharedKernel`, `Platform/*`, `Auth`, `Modules/{Users,Notes}` en couches Clean Architecture + CQRS, `Migrations/*.sql`), `tests/Api.Tests` (xUnit), `Directory.Build.props`, `Directory.Packages.props` (versions centralisées), fichiers de verrouillage NuGet, `global.json`, `Dockerfile`, `Dockerfile.toolchain`, `Makefile`, `README.md.jinja`, référence de performance.
  2. `template/.ai/rules/tech-dotnet.md.jinja` (structure des dossiers du socle, écarts justifiés).
  3. `template/docs/security-baseline.md.jinja` (lignes du back .NET), `template/docs/starter.md.jinja` (état du socle .NET), `template/.github/dependabot.yml` (`nuget`), `template/.github/workflows/app-ci.yml` (démarrage comparé à la version de base pour un back .NET), `.github/workflows/starters-matrix.yml` (volet réel du socle .NET).
  4. `tests/unit/test-starter-dotnet-api.sh` (preuves de chaque exigence ; volet réel avec `AIC_STARTER_LIVE=1`).
  5. Fiche de capacité `core/starter-dotnet-platform` (briques transverses du socle .NET, comme `core/starter-go-platform`).
- Contrats : HTTP = `apps/api/openapi.yaml` du lot 2 sans divergence ; interface du back sous test de `docs/starter.md` ; journaux JSON sur la sortie standard ; cibles `make` du lot 1.
- Choix d'architecture prévus : API minimale ASP.NET Core ; table des routes du socle (règle d'accès obligatoire, inventaire `ROUTES_FILE`, `404`/`405` au format Problem avant l'authentification, `HEAD` non servi donc `405`) ; `JwtBearer` pour les jetons porteurs avec cache de clés maison (téléchargement seulement sur `kid` inconnu ou cache de plus d'une heure, budget de téléchargements) ; session web en base (PRF-5) ; Dapper + Npgsql avec `CommandDefinition` ; migrations SQL embarquées et appliquées par la sous-commande `migrate` ; journaux JSON par un formateur de console ; ArchUnitNET pour les frontières ; analyse Roslyn en test pour le SQL concaténé ; couverture par coverlet.
- Checks par étape : `dotnet format --verify-no-changes`, construction avec analyseurs et avertissements en erreurs, tests d'architecture, tests unitaires et d'intégration (PostgreSQL réel, schéma jetable), couverture ≥ 80 % (`Auth` et `Modules`), `dotnet list package --vulnerable`, image et ses mesures, suite de conformité `exec` ; puis `make check` sur un rendu neuf, `bash tests/run-unit-tests.sh`, quality gate, `check-baseline-regression.sh --base=origin/claude/exciting-mayer-rfk4er`.

## 2026-11-30 — aic-dev, lot 07 : implémentation et vérification

- Test du gabarit écrit d'abord : `tests/unit/test-starter-dotnet-api.sh`, rouge constaté avant tout code (« ARC-1 : le preset ne nomme plus src/<Api>/Program.cs »).
- Socle livré dans `template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/` : solution .NET 10 (`Api.slnx`), `src/Api` (`Program.cs` point d'entrée unique, `SharedKernel`, `Platform/{Configuration,Database,Errors,Logging,Metrics,Paging,Validation,Web}`, `Auth`, `Modules/Users`, `Modules/Notes` en couches `Domains`, `Applications/{UseCases,Ports,Presentation,Shared}`, `Infrastructures`, `Migrations/*.sql`), `tests/Api.Tests` (xUnit v3 : architecture, briques, authentification, modules, processus réel, conformité, image), `Directory.Build.props`, `Directory.Packages.props`, verrous NuGet, `global.json`, `NuGet.config`, `.editorconfig`, `Dockerfile`, `Dockerfile.toolchain`, `Makefile`, `README.md.jinja`, référence de performance.
- Gabarit : `tech-dotnet.md.jinja` (structure, tests, algorithmes, noyau partagé), `docs/security-baseline.md.jinja` (lignes .NET, 259 exigences), `docs/starter.md.jinja` (état du socle .NET), `app-ci.yml` (`setup-dotnet`, base .NET de `perf-baseline`), `dependabot.yml` (`nuget`), `starters-matrix.yml` (job `dotnet-api`), `.ai/project/utility-roots.json` (environnement `starter-dotnet`), fiche de capacité `core/starter-dotnet-platform`.
- Suite de conformité du lot 2 contre le back : verte après deux corrections (ci-dessous) ; 76 cas par émetteur, deux émetteurs, passages « métriques éteintes » et « base injoignable » ; `CONFORMANCE_EXEC: ok profile=full`.
- `make lint` (0 avertissement, ArchitectureTests), `make test` (154 tests réussis, 2 sautés hors `make` ; couverture 95,5 % des lignes de `Auth` et `Modules`), `make build` (publication identique sur deux constructions, image 135,1 Mo, lecture seule, sans privilège, arrêt en code 0), `make audit` (aucune vulnérabilité), `make conformance` (démarrage médian 0,31 s sur neuf) : verts sur le projet de développement.
- Volet hors ligne de `tests/unit/test-starter-dotnet-api.sh` vert : structure, pile, REU-1, `make lint` et six témoins détectés, tests sans base, SEC-8 (259 exigences FR et EN), README, compatibilité `copier update`.

### Défauts trouvés pendant le lot (QLT-3 : test rouge avant la correction)

- Suite de conformité, quatorze cas rouges (`FAIL AUT-6 session-cookie-not-readable: expected [302 303]: GET /auth/login → 500`) : `GET /auth/login` triait les paramètres de la demande d'autorisation sans comparateur (`InvalidOperationException: Failed to compare two elements in the array`) ; corrigé dans `Auth/AuthEndpoints.cs` (tri ordinal par clé). Couvert depuis par `WebSessionTests.WebSessionLifecycle`.
- Suite de conformité, cas `AUT-7 security-events-logged` rouge (« auth.token.refreshed for request conf-…-refresh-1 » sans `request_id`) : ASP.NET Core ajoutait le middleware d'authentification en tête de chaîne et lisait la session de chaque requête hors de la portée de l'identifiant de requête ; une première hypothèse (tâche valeur de Npgsql) a été infirmée par la même sortie rouge. Corrigé dans `Program.cs` (aucun schéma par défaut). Tests : `GuardTests.APublicRouteNeverReadsTheSession`, `WebSessionTests.RefreshRotatesAndEndsWithTheRefreshToken` (événement porté par la requête `refresh-1`), `DatabaseTests.LogEventsKeepTheRequestIdInsideATransaction`.
- `ApplicationTests.StartStopAndRestart` rouge (« Not found: "msg":"api stopped" ») : les événements « api listening » et « api stopped » étaient écrits dans une catégorie `Microsoft.*`, filtrée au niveau avertissement ; corrigé dans `Program.ServeAsync` (catégorie `Api`).
- `ArchitectureTests.DomainsDependOnNothingElse` rouge sous `make test` (« Api.Modules.Notes.Domains.Note depends on Coverlet.Core.Instrumentation.Tracker… ») : l'instrumentation de couverture ajoute une dépendance ; la règle l'ignore désormais explicitement.
- Défauts de test corrigés (pas du socle) : horloges du faux fournisseur et du back non alignées dans quatre tests de session ; valeur de la RFC 7636 mal recopiée ; en-tête non ASCII refusé par le client HTTP ; décompte d'événements de `CallbackRefusals` ; motifs REU-1 du test du gabarit trop larges (le migrateur ouvrait aussi sa transaction : il passe désormais par l'unique aide de `Database`) ; sortie de `dotnet` en français sans `DOTNET_CLI_UI_LANGUAGE=en`.

- Volet réel « remove-example » rouge (« failed Api.Tests.Platform.DatabaseTests.MigrationsAreVersionedAndReplayable ») : un test des briques communes citait la migration et l'index de l'exemple ; preuve déplacée dans `NotesTests.ListHasItsIndex`, chemins `/v1/notes` ôtés de `HttpChainTests`.

- Relecture critique avant la première ronde Codex : quatorze tests écrits d'abord, tous rouges, puis verts :
  - `TokenVerifierTests.KeysAreReadAgainAfterADiscoveryOutage` : après une panne de découverte, le téléchargement des clés qui échouait sans attendre effaçait le champ « en cours » avant son affectation ; plus aucun téléchargement ne partait, tous les jetons étaient refusés jusqu'au redémarrage. Corrigé (`Task.Run`) dans `KeySet` et `IdentityProvider`.
  - `TokenVerifierTests.AnUnusableKeyAddressOnlyRefusesTheToken` et `HostileTokensAreRefusedNeverAnError` : adresse de clés inutilisable ou date hors bornes donnaient une erreur au lieu d'un refus.
  - `WebSessionTests.AClientThatLeavesNeverBreaksTheRotationNorTheSignOut` : un navigateur qui s'en allait pendant le rafraîchissement perdait le nouveau jeton (session perdue), pendant la déconnexion gardait sa session. Le travail n'est plus lié à la requête, il est borné à 25 s.
  - `WebSessionTests.AnAnswerThatNeverEndsIsBounded` : une réponse du fournisseur qui ne finit jamais retenait la requête et le verrou de session ; l'échange entier est borné à 10 s.
  - `JsonInputTests.RefusesWhatTheDatabaseOrTheDecoderCannotHold` : caractère NUL ou nom de champ non Unicode donnaient un `500`.
  - `MiddlewareTests.RecoveryAnswersWithoutDetail` : corps coupé ou mal découpé donnait un `500` au lieu de `400`.
  - `ConfigurationTests.ADatabaseUrlThatCannotBeUsedIsReportedWithoutItsPassword` (trois cas), `DatabaseTests.RefusesWhatItCannotTranslate` (deux cas) : paramètres de `DATABASE_URL` non vérifiés au démarrage.
  - `ApplicationTests.AFailedStartIsOneJsonEvent` (deux cas) : un démarrage ou une migration en échec écrivait une trace non JSON sur la sortie d'erreur.
- Témoin de régression vérifié : avec un schéma d'authentification par défaut remis, `GuardTests.APublicRouteNeverReadsTheSession` et `WebSessionTests.RefreshRotatesAndEndsWithTheRefreshToken` sont rouges.

### Mesures de performance consignées

- PRF-1 : démarrage jusqu'à `/readyz`, médiane de neuf démarrages, 0,3074 s, 0,3104 s et 0,3138 s sur trois passes (référence arm64 0,3138 s) ; passages de la suite : 0,32 s à 0,59 s ; plafond 3 s.
- PRF-3 : image 135 059 456 octets (arm64) et 127 608 320 octets (amd64) ; mémoire du conteneur au repos 29 527 900, 29 580 329 et 29 548 872 octets (arm64 ; référence 29 590 815, plus haut relevé du volet réel ; amd64 sans référence : 84 Mo sous émulation, émulateur compris) ; mémoire tenue par le ramasse-miettes après 400 requêtes, indépendante de l'hôte : 5 398 528, 5 431 296 et 5 431 296 (arm64), 5 365 760 et 5 332 992 (amd64).

### Vérifications avant la première ronde de Codex

- `AIC_STARTER_LIVE=1 bash tests/unit/test-starter-dotnet-api.sh` : code 0, après deux passages rouges dont la cause est consignée plus haut (publication de la base dans le projet testé ; test des briques communes lié à l'exemple). `make check` sur rendu neuf en 114 s, couverture 95,7 % ; sans SDK .NET sur le poste, vert aussi ; connexion réelle par Keycloak ; suite en mode `run` contre `make dev` : 74 cas. Quatorze fautes plantées, toutes détectées par `make lint`.
- Docker avant et après ce passage : douze conteneurs, quinze réseaux, sans changement.
- Interruption : le test du gabarit interrompu par le signal TERM pendant son volet réel rend Docker comme il l'a trouvé (treize conteneurs, arrêtés compris, quinze réseaux, soixante-cinq volumes, avant comme après). Le premier essai s'était arrêté avant le volet réel, sans journal : cause non établie. Par précaution, tout test qui dépendait du temps réel a été rendu indépendant de la charge (horloge de test figée pour les limites de débit et le budget de téléchargement des clés, départ du client déclenché par l'arrivée de son appel chez le faux fournisseur et non par un délai), et l'effacement du dossier temporaire est retenté une fois. Épreuve : trois passages de toute la suite xUnit sous vingt-quatre processus de charge, 179 tests, aucun échec, deux sautés hors `make` (image et conformité).
- Volet réel suivant rouge sur le témoin QLT-2 (« Test run summary: Failed! total: 179 failed: 1 », sans le nom du test : le script n'affichait que la fin du journal). Non reproduit en 8 passages de `make test` ni en 24 passages de la suite. Lecture des tests : deux attentes lisaient sans attendre ce que le back écrit après sa réponse (ligne « request » du journal dans `HttpChainTests.ChainHeadersCorsAndErrors`, compteur de `/metrics` dans `MetricsAreServedOnTheirOwnAddressAndCanBeSwitchedOff`) ; le port « libre » des tests était pris dans la plage prêtée aux connexions sortantes, qu'une autre connexion pouvait occuper avant le démarrage du serveur ; l'arrêt sur requête bloquée attendait 500 ms au lieu d'attendre le verrou. Corrigé : attente bornée `Eventually` (15 s), ports pris de 20000 à 31999 hors plage éphémère (macOS 49152+, Linux 32768+) et vérifiés sur toutes les adresses, attente du verrou dans `pg_stat_activity`. Le test du gabarit affiche désormais les tests en échec avant la fin du journal. Épreuve : dix passages sous vingt-quatre processus de charge, tous verts.

### Table de traçabilité (exigences du lot)

Chemins des tests .NET relatifs à `apps/api/tests/Api.Tests/` du rendu ; « test du gabarit » = `tests/unit/test-starter-dotnet-api.sh`.

| Exigence | Preuve |
|---|---|
| Pile (§ 7) | test du gabarit « Pile (§ 7) et MNT-2 » (ASP.NET Core `Microsoft.NET.Sdk.Web`, Dapper, Npgsql, JwtBearer, xUnit v3, aucun ORM ni médiateur) ; volet réel « QLT-1 / CTR-4 » (`make check` sur rendu neuf) |
| Contenu minimal (§ 7) | test du gabarit « Contenu minimal et ARC-1 » : seize briques à leur place (configuration, délais, arrêt, six middlewares, débit, erreurs, droits, santé, disponibilité, migrations, `Dockerfile` réduit) |
| ARC-1 | test du gabarit : fichiers rendus = socle, entrées de la section « Structure des dossiers » de `tech-dotnet.md`, dossiers de premier niveau, couches de chaque module, modules `Notes` et `Users` |
| ARC-2 | `Architecture/ArchitectureTests.cs` (six règles ArchUnitNET) dans `make lint` ; un témoin au moins par règle, tous détectés |
| ARC-3 | `ArchitectureTests.NoMutableStaticState`, `EveryPortIsWired`, `SingleEntryPointWiresTheContract` (routes et droits lus dans le contrat, `ContractAccessReadsEachOperation`) ; témoins « état statique mutable », « collection statique », « port non câblé », « route absente du contrat » et « droit différent du contrat » détectés |
| ARC-4 | module `Modules/Notes` (cinq cas d'usage, port, présentation, stockage) ; `Modules/Notes/NotesTests.cs` (domaine, cas d'usage sur PostgreSQL, routes) ; test du gabarit (un test par module) |
| AUT-1 | suite de conformité AUT-1 (verte, deux émetteurs) ; `Auth/TokenVerifierTests.cs::VerifierChecksEveryToken`, `KeyCacheRotation`, `KeyDownloadsAreBudgeted`, `AKnownKeyStaysUsableWhileTheProviderIsDown` |
| AUT-2 | conformité `AUT-2 anonymous-inventory`, `served-routes-declared`, `undeclared-paths-closed` ; `RouteTableTests.RefusesAnEndpointWithoutRule` |
| AUT-3 | conformité `AUT-3 role-required-everywhere`, `other-user-notes-refused` ; `GuardTests.GuardRefusals`, `NotesTests.AnotherOwnersNoteIsNotFound` |
| AUT-4 | conformité AUT-4 (`identity-key-after-restart` compris) ; `UsersTests.RegisterAndDeleteOnPostgres`, `ConcurrentFirstRequestsShareOneAccount`, `MeIsRegisteredReadAndDeleted` |
| AUT-6 | conformité AUT-6 (cookie, CSRF, state, nonce, rotation, révocation) ; `WebSessionTests` (cycle de vie, refus du retour, rafraîchissement, rotation exigée `ARefreshWithoutRotationEndsTheSession`, fournisseur limité `AThrottledProviderKeepsTheSession`, inactivité, redémarrage) ; volet réel « make dev » contre Keycloak |
| AUT-7 | conformité `AUT-7 rate-limited-login`, `rate-limited-callback`, `log-without-token`, `security-events-logged` ; `RateLimiterTests` ; `GuardTests.GuardRefusals` (événements par requête, aucun jeton) |
| AUT-8 | `make conformance` : deux émetteurs (ES256 et RS256), `VERDICT AUT-8 pass` ; trois variables `OIDC_*` seulement |
| SEC-1 | conformité SEC-1 (taille, champ inconnu, type, média, paramètres de connexion) ; `JsonInputTests`, `NotesTests.InputValidation`, `RouteTableTests.RouterRefusesUndeclaredQueryParameters` |
| SEC-2 | `ArchitectureTests.NoSqlBuiltByConcatenation` (Roslyn sémantique) dans `make lint` ; témoins « SQL concaténé », « en argument nommé », « dans le migrateur » détectés |
| SEC-3 | conformité SEC-3 (dont base injoignable) ; `ProblemsTests`, `MiddlewareTests.RecoveryAnswersWithoutDetail`, `HttpChainTests.ReadinessReportsTheDatabase` |
| SEC-4 | conformité SEC-4 ; `HttpChainTests.ChainHeadersCorsAndErrors` ; un seul point : `Platform/Web/Middlewares.cs` |
| SEC-5 | volet réel : gitleaks vert sur le rendu versionné, secret planté détecté ; `.env.example` contrôlé |
| SEC-6 | `make audit` (`dotnet list package --vulnerable`) dans `make check` et la CI ; témoin Newtonsoft.Json 12.0.1 rouge (identifiant GHSA) |
| SEC-7 | `Application/ImageTests.cs` dans `make build` : utilisateur 1654, `--read-only`, `--cap-drop=ALL`, arrêt en code 0 |
| SEC-8 | test du gabarit « SEC-8 » : 259 exigences ASVS 4.0.3 de niveau 2, preuves existantes, FR et EN ; référentiel ajusté par `make remove-example` ; relecture par Codex en complétude (ronde 1 : V3.2.2, V3.2.4, V6.3.1 prouvées par `ArchitectureTests.RandomValuesComeOnlyFromTheCryptographicGenerator`, témoin « générateur prévisible » ; V14.4.1 par `HttpChainTests.EveryAnswerWithABodyNamesItsType`) |
| MOD-1 | README « Ajouter une feature » (6 étapes, 26 lignes) ; volet réel « MOD-1 » (module `Todos` copié, `make lint` et tests verts) ; exécution par Codex demandée en complétude |
| REU-1 | test du gabarit « REU-1 » : erreurs, pagination, validation, transaction uniques dans `Platform` |
| MNT-1 | `make lint` : `dotnet format --verify-no-changes`, analyseurs `10.0-recommended` et style imposés, avertissements en erreurs (« 0 Warning(s) ») |
| MNT-2 | `Directory.Packages.props` (versions figées), verrous `packages.lock.json` vérifiés par `restore --locked-mode`, `global.json`, images par empreinte, Dependabot `nuget` et `docker` ; publication identique sur deux constructions (`make build`) |
| MNT-3 | README du socle (six sections, FR et EN) ; relecture par Codex en suivant le README demandée en complétude |
| PRF-1 | `ApplicationTests.StartStopAndRestart` (prêt en moins de 3 s, arrêt en code 0) ; `make conformance` : médiane de neuf démarrages comparée à la base ; témoin « démarrage 1 s plus lent » rouge avec `PERF_ENFORCE=1` |
| PRF-2 | `NotesTests.ListRunsNoQueryInALoop` (deux requêtes quelle que soit la page) ; index sur propriétaire, date et identifiant (`NotesTests.ListHasItsIndex`) ; pagination obligatoire (`CursorPageTests`) |
| PRF-3 | `ImageTests` : taille, mémoire du conteneur (arm64) et mémoire du moteur (arm64 et amd64) comparées à `perf-reference.json`, et mémoire du conteneur comparée à l'image de la version de base construite sur la même machine (`PERF_BASELINE_IMAGE`, toutes architectures), échec en CI au-delà de +20 % (`PerfReferenceTests`) ; témoin « +40 Mo au repos » rouge ; mesures consignées |
| PRF-5 | `WebSessionTests.SessionSurvivesARestart` ; conformité `AUT-4 identity-key-after-restart` (redémarrages du lanceur) |
| DAT-1 | volet réel « DAT-1 » (`make migrate` : 3 puis 0) ; `DatabaseTests.MigrationsAreVersionedAndReplayable` ; migration par l'image (volet « EXP-1 ») |
| DAT-2 | `TestSupport/TestDatabase.cs` (schéma jetable par test, `REQUIRE_DB=1` refuse de sauter) ; test du gabarit « Tests sans base » |
| OBS-1 | conformité OBS-1 (santé, disponibilité, identifiant de requête, journaux, métriques éteintes) ; `HttpChainTests.MetricsAreServedOnTheirOwnAddressAndCanBeSwitchedOff` |
| EXP-1 | `Dockerfile` ; image construite par `make build` (CI) ; README « Déployer » ; variables dans `.env.example` et le README |
| PRV-1 | conformité `PRV-1 personal-data-flows`, AUT-4 `account-deleted` ; `NotesTests.AnotherOwnersNoteIsNotFound` (suppression du compte et des notes) |
| QLT-1 | volet réel « QLT-1 / CTR-4 » : `make check` couvre format, analyse, frontières, tests unitaires et d'intégration, conformité, construction, vulnérabilités |
| QLT-2 | `make test` : couverture des lignes de `Auth` et `Modules` (95,4 %), seuil 80 % ; témoin `COVER_MIN=101` rouge |
| QLT-3 | section « Défauts trouvés pendant le lot » ci-dessus (sortie rouge avant chaque correction) |
| CTR-4 | `make conformance` (`exec`, deux émetteurs) ; volet réel : suite en mode `run` contre le back de `make dev` |
| remove-example | volet réel : back seul enrichi de `Todos` (profil `core`, témoin `CONFORMANCE_PROFILE=full` rouge, référentiel sans preuve de l'exemple), puis paire avec un front (client régénéré) |

## 2026-11-30 — Ronde 1 de Codex (delta `sha256:7fa0e760…`) et corrections

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `reviewer=codex crossed=yes integrite=intacte`) : `VERDICT: blocked`. A1 (bloquant) la session reste valide quand le fournisseur ne renouvelle pas le jeton de rafraîchissement ; A2 (majeur) un `429` du fournisseur supprime la session ; A3 (mineur) le contrôle d'architecture impose le rôle `user`, contre la procédure du README.
- Complétude : `COMPLETUDE: 5 manques (1 majeurs, 4 mineurs)` : C1 (majeur) `NotesTests.ListHasItsIndex` échoue par intermittence (« XX000: could not open relation with OID ») ; C2 (mineur) = A3 ; C3 (mineur) preuves SEC-8 de V3.2.2, V3.2.4, V6.3.1 (unicité et longueur seulement) et V14.4.1 (erreurs seulement) ; C4 (mineur) mémoire au repos amd64 sans protection ; C5 (mineur) les lectures de `Notes` reconstruisent l'agrégat, contre la règle CQRS du preset. Procédure MOD-1 exécutée par Codex (module `Bookmarks`) : `make lint`, tests et `make check` verts avec le rôle `user`.
- Défauts distincts ouverts : 7 (`aic.sh dev round --verdict=blocked --open=7` → `continue`).
- Corrections, chacune avec son rouge constaté avant :
  - A1 : `WebSessionTests.ARefreshWithoutRotationEndsTheSession` (même jeton, jeton vide, jeton absent : trois rouges, « Expected: Unauthorized, Actual: OK ») ; la session est fermée et le jeton révoqué au mieux.
  - A2 : `WebSessionTests.AThrottledProviderKeepsTheSession` (rouge : « Expected: ServiceUnavailable, Actual: Unauthorized ») ; seuls `400` et `401` du point de jeton sont un refus.
  - C1 : cause établie par le plan d'exécution : `pg_indexes` évalue `pg_get_indexdef` sur les index de toutes les tables `notes` de tous les schémas avant le filtre sur le schéma, pendant que d'autres tests suppriment le leur. Rouge reproduit hors des tests : 604 échecs sur 1 500 lectures pendant la suppression de schémas, 0 sur 1 500 avec la nouvelle requête (`pg_index` filtré par `'notes'::regclass`). C'était aussi, très probablement, l'échec non nommé du témoin QLT-2 consigné plus haut.
  - A3/C2 : `make lint` compare désormais les droits au contrat (`ContractAccessReadsEachOperation`, rôle `admin`, route publique et exigence par défaut) ; README étape 4 précisée ; témoin « droit différent du contrat » au test du gabarit. Rouge : le journal de Codex (`GET /v1/bookmarks: unexpected access rule` avec le rôle `editor` déclaré).
  - C3 : `ArchitectureTests.RandomValuesComeOnlyFromTheCryptographicGenerator` (aucun `System.Random`, `RandomToken` tire de `RandomNumberGenerator.GetBytes`, 128 bits au moins à chaque appel) : rouge avec un générateur prévisible et un nonce de 4 octets ; `HttpChainTests.EveryAnswerWithABodyNamesItsType` (succès et erreurs) : rouge avec `/healthz` en `text/plain`. Lignes du référentiel .NET mises à jour.
  - C4 : `ImageTests` lance aussi l'image de la version de base (`PERF_BASELINE_IMAGE`, construite par la CI sur sa machine) et compare la mémoire au repos (+20 %) ; témoin « +40 Mo au repos » rouge (« against the base version … +134,9 % »).
  - C5 : `ArchitectureTests.QueriesReadDtosNotAggregates` rouge (`GetNoteUseCaseResult.Note`, `ListNotesUseCaseResult.Page`) ; les lectures rendent `NoteView`.
- Le socle Go du lot 05 a les mêmes comportements que A1, A2 et la preuve de C3 : signalé, hors périmètre.

- Vérification de la ronde 1 : deux volets réels rouges avant le vert, causes corrigées : le témoin « port non câblé » ne se plantait plus (`INoteStore.cs` finissait par le record `NoteView`, hors de toute accolade ; le test du gabarit vérifie désormais que chaque faute est plantée) ; après `make remove-example`, `QueriesReadDtosNotAggregates` exigeait au moins une requête (« Assert.NotEmpty() Failure »), exigence retirée.

## 2026-11-30 — Ronde 2 de Codex (delta `sha256:d8078435…`) : livrable

- Vérification avant la ronde : volet réel de `test-starter-dotnet-api.sh` vert (966 s ; `make check` en 108 s, couverture 95,8 %, démarrage médian 0,2867 s contre 0,2899 s pour la base, mémoire au repos 29 622 272 octets), `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-06` → `BASELINE: ok reason=suite-verte` (1 491 s), smoke vert, gate phases 1 à 3 vertes.
- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `--previous` = revue de la ronde 1, `reviewer=codex crossed=yes integrite=intacte`) : `VERDICT: go avec réserves` ; A1, A2 et A3 levés, aucun nouveau constat.
- Complétude : `COMPLETUDE: 3 manques (0 majeurs, 3 mineurs)` ; C1, C3 et C5 levés, C2 levé pour le rôle choisi. Mineurs ouverts : C4 la comparaison de mémoire à l'image de base n'est pas active en CI (`PERF_BASELINE_IMAGE` défini après l'étape qui lance `make build`) ; C6 la preuve de V7.4.3 (`RecoveryAnswersWithoutDetail`) ne vérifie pas le journal d'une exception inattendue ; C7 le lecteur de droits du contrat n'accepte que la forme `[rôle]` sur une ligne, une liste YAML multiligne équivalente bloque `make lint`. Procédure du README exécutée par Codex (module `Bookmarks`, rôle `editor`, `make check` puis `make remove-example` et `make check` verts).
- Défauts distincts ouverts : 3 mineurs (`aic.sh dev round --verdict="go avec réserves" --open=3` → `deliver`). Révision de l'opérateur du fichier de lot (27/11/2026, demande du mainteneur, déjà au § 11.2 du cahier) : livrer dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une complétude sans manque majeur, gravité classée par Codex et jamais reclassée ; elle est remplie par la ronde 2. Elle n'a pas été transmise à Codex : la complétude a reçu une copie du cahier sans ses deux paragraphes « Révision du mainteneur » et « Décision du mainteneur » du § 11.2, et la fiche ne la cite plus.

## 2026-11-30 — aic-dev : PR ouverte

- Non-régression avant le commit : un premier appel sans `--base` a comparé à la base par défaut (`73587f73`) et a vu `test-starter-expo-app` (lot 06, hors périmètre) rouge dans la suite sur « D2 : rendu en échec » ; relancé seul, il passe (17 s), instabilité sous charge. Suite complète rejouée avec la base du lot : `BASELINE: ok reason=suite-verte` (1 499 s), puis `--reuse` → `reused=2026-11-30T14:12:28Z`.

- Étape 7 d'aic-dev, niveau `risky` (raisons : workflows de CI `starters-matrix.yml` et `app-ci.yml`, code d'authentification du socle, et autres) ; revue adverse croisée Codex, deux rondes ; complétude Codex à chaque ronde.
- Preuve : `.docs/features/core/starter-dotnet-api/review/2026-11-30-d8078435.md` (revue de la ronde 2, chemins de ses liens rendus relatifs, verdict inchangé).
- PR : https://github.com/qhuy/ai_context/pull/54 (vers `claude/exciting-mayer-rfk4er`, commit `c5481f74`).
- À vérifier avant merge :
  - [ ] C4 (mineur, Codex ronde 2) : dans la CI générée, la comparaison de la mémoire au repos à l'image de la version de base est inactive, car `PERF_BASELINE_IMAGE` est défini après l'étape qui lance `make build` ; construire l'image de base avant `make build` et éprouver cet ordre.
  - [ ] C6 (mineur, Codex ronde 2) : la preuve de ASVS V7.4.3 (`MiddlewareTests.RecoveryAnswersWithoutDetail`) ne vérifie pas qu'une exception inattendue est journalisée ; ajouter cette assertion.
  - [ ] C7 (mineur, Codex ronde 2) : le lecteur de droits du contrat (`ArchitectureTests.ContractAccess`) n'accepte que la forme `[rôle]` sur une ligne ; une liste YAML multiligne équivalente bloque `make lint` ; analyser le YAML et éprouver les formes équivalentes.

## 2026-12-15 — Go 1.27.5 (porteur `core/starter-go-api`)

- `Dockerfile.toolchain` : Go embarqué pour la suite de conformité, passé de Go 1.27.4 à 1.27.5 : `govulncheck` refuse 1.27.4 (cinq failles de la bibliothèque standard). Décision et preuve dans `core/starter-go-api` (2026-12-15) ; `tests/unit/test-starter-dotnet-api.sh` vert.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-dotnet-api.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-27 — `Microsoft.Bcl.Cryptography` relevé à 10.0.16

- `make check` était rouge sur un projet neuf : `Microsoft.Bcl.Cryptography` 10.0.2, apporté par `JwtBearer`, est vulnérable
  jusqu'à la 10.0.15 comprise (GHSA-jhxf-6qff-p2jg, gravité haute, plages lues dans les données de vulnérabilité de NuGet).
- Le paquet est déclaré directement en 10.0.16 ; les deux verrous sont régénérés avec le SDK .NET 10.0.116. `dotnet list package
  --vulnerable --include-transitive` ne signale plus rien, `restore --locked-mode` et la compilation passent.
- À retirer quand `JwtBearer` apportera lui-même la 10.0.16 ou plus.
- `make remove-example` : voir le journal de `core/starter-engine`, même date.

## 2026-12-27 — traversée par `core/starter-engine` : fichiers rendus après un arrêt

- Le conteneur d'outils .NET transmet l'arrêt à la cible, attend sa fin et rend les fichiers à l'utilisateur du poste. Le volet réel refuse tout fichier étranger après l'arrêt.
  Cause et preuves : worklog de `core/starter-engine`, même date.

## 2026-12-27 — traversée par `core/starter-engine` : cache Go supprimable

- Le conteneur d'outils garde le cache Go du projet modifiable (`-modcacherw`) : le dossier du projet peut être supprimé.
  Cause et preuves : worklog de `core/starter-engine`, même date.

## 2026-12-27 — Premier passage complet sous Windows (core/aic-shell-windows-arguments)

- Le volet Docker du test demande des conteneurs Linux : la machine Windows de GitHub a un Docker limité aux conteneurs Windows.
