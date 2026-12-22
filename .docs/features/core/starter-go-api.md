---
id: starter-go-api
scope: core
title: Socle Go conforme au contrat d'API
keywords:
  - socle back Go avec authentification prête
  - API Go validant des jetons OpenID Connect
  - module d'exemple notes cloisonné par propriétaire
  - make check sur un rendu neuf pour le back Go
  - suite de conformité passée par le back Go
  - back sans mot de passe stocké
status: done
type: feature
description: "Socle back Go livré dans apps/api : authentification par jetons, domaines users et notes, migrations, tests et image de production, conforme à la suite de conformité."
depends_on:
  - core/starter-api-contract
  - core/starter-go-platform
touches:
  - template/.ai/rules/tech-go.md.jinja
  - "template/apps/{%*back_tech*==*?go?*%}api{%*endif*%}/**"
  - template/docs/security-baseline.md.jinja
  - tests/unit/test-starter-go-api.sh
touches_shared:
  - tests/smoke-test.sh
  - copier.yml
  - template/starter.mk
  - template/.env.example
  - template/.github/workflows/app-ci.yml
  - template/.github/dependabot.yml
  - template/docs/starter.md.jinja
  - template/.ai/rules/back.md.jinja
  - "template/{{docs_root}}/features/{% if starter_render %}core{% endif %}/starter-platform.md.jinja"
  - tests/unit/test-starter-engine.sh
  - tests/unit/test-surface-manifest.sh
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: full
  requires:
    auth: true
    data: true
    ux: false
    api_contract: true
    rollout: true
    observability: true
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-16"
  updated: 2026-12-16
---

# Socle Go conforme au contrat d'API

## Résumé

Ce lot livre le socle back Go : un projet généré avec `back_tech=go` et `starter_code=true` reçoit dans `apps/api` une API qui valide des jetons OpenID Connect, gère les domaines `users` et `notes`, migre sa base PostgreSQL, se teste et se construit en une commande. Il est accepté quand la suite de conformité du lot 2 est verte contre lui.

## Objectif

Rendre le preset de règles tech-go.md exécutable : la règle est la spécification, le socle en est l'implémentation de référence (principe 1 du cahier). Un développeur démarre avec `make dev` et une connexion qui fonctionne de bout en bout, sans écrire d'authentification.

## Périmètre

### Inclus

- Pile imposée (§ 7) : bibliothèque standard HTTP, `pgx` + `sqlc`, `goose`, `slog`, `golang-jwt` avec cache de clés, binaire statique, image distroless.
- Contenu minimal d'un socle back (§ 7) : configuration validée au démarrage, serveur avec délais et arrêt propre, chaîne de middlewares (identifiant de requête, journal, reprise sur erreur, en-têtes de sécurité, CORS, limitation de débit, taille de corps), réponses d'erreur unifiées, authentification et droits, domaine `users`, domaine d'exemple `notes`, santé, migrations, tests, `Dockerfile`.
- Exigences transverses applicables au back (§ 6) : ARC, AUT-1 à 4 et 6 à 8, SEC, MOD-1, REU-1, MNT, PRF-1 à 3 et 5, DAT, OBS-1, EXP-1, PRV-1, QLT.
- `README.md` du socle (MNT-3) et lignes du back dans `docs/security-baseline.md` (SEC-8).
- Reprise de l'`openapi.yaml` du lot 2 sans divergence au rendu initial ; seul `make remove-example` en produit ensuite la variante réduite prévue par le contrat commun (routes `notes` retirées, profil de conformité `core`).
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/apps/api/**`, `template/docs/security-baseline.md.jinja`, `tests/unit/test-starter-go-api.sh`, `template/Makefile`, `template/infra/compose.yaml`, `tests/conformance/**`.

### Hors périmètre

- Définition du contrat, suite de conformité, émetteur de jetons, fournisseur d'identité de développement : lot 2 (`core/starter-api-contract`).
- Mécanique de génération, `Makefile`, `infra/compose.yaml`, CI : lot 1 (`core/starter-engine`).
- Les autres socles back : lots 3 (Go), 5 (.NET), 8 (Python) ; chacun vit dans sa fiche.
- Socles front et paires back × front : lots 4, 6 et 10 pour les fronts, lot 11 pour la matrice complète.
- Guides fournisseurs de production (D5) et table de traçabilité complète : lot 11.
- Comptes et mots de passe gérés par le back : lot 12, facultatif.

### Granularité / nommage

L'id nomme le livrable : le socle back de la techno, comme son pendant pour les deux autres technos back.

## Invariants

- Le back ne stocke aucun mot de passe (D4) ; il valide des jetons.
- Route protégée par défaut, entrée validée par défaut, secret absent du dépôt, dépendance figée (principe 4).
- Le code appartient au projet après génération (D2) : aucune mise à jour par `copier update`.
- Le comportement HTTP est celui de l'OpenAPI du lot 2, jamais un contrat propre à Go.
- Aucun état en mémoire indispensable : le back peut s'arrêter au repos (PRF-5).

## Décisions

- 2026-11-25 — Décision du cahier (D2) : le code de départ est généré une fois, puis il appartient au projet. `copier update` ne le réécrit jamais, ne le recrée pas s'il a été supprimé et ne produit aucun `.rej` dessus. Raison : un code applicatif diverge dès le premier jour. Écarté : synchronisation continue du code par `copier update`.
- 2026-11-25 — Décision du cahier (D3) : arborescence fixe `apps/api` (back), `apps/mobile` (Expo, Flutter), `apps/web` (React), `packages/api-client` (client généré), `infra/` (services locaux), `Makefile` à la racine. Raison : un seul schéma à documenter, tester et enseigner aux agents. Écarté : chemins configurables.
- 2026-11-25 — Décision du cahier (D4) : le back ne stocke aucun mot de passe. Il valide des jetons émis par un fournisseur d'identité OpenID Connect ; le socle fournit un fournisseur d'identité de développement en conteneur et un émetteur de jetons de test. Raison : ne jamais écrire son propre serveur d'identité (RFC 9700, OWASP ASVS). Écarté : comptes et mots de passe gérés par le back (lot facultatif 12).
- 2026-11-25 — Décision du cahier (D6) : le contrat d'API est un fichier OpenAPI 3.1 versionné (`apps/api/openapi.yaml`). Le back est testé contre lui ; le client TypeScript et le client Dart sont générés depuis lui. Écarté : types recopiés à la main.
- 2026-11-25 — Décision du cahier (D7) : une suite de conformité unique, indépendante de la techno, teste tout socle back en boîte noire par HTTP (authentification, droits, erreurs, pagination, en-têtes). Écarté : tests de sécurité réécrits par techno.
- 2026-11-25 — Décision du cahier (D8) : base de données PostgreSQL. Un module d'exemple complet (« notes ») sert de modèle ; `make remove-example` le retire proprement. Écarté : socle sans exemple, ou exemple impossible à retirer.
- 2026-11-26 — Décision du coordinateur du chantier : la suite de conformité a deux profils, `full` (défaut, routes notes comprises) et `core` (sans module d'exemple : santé, `/v1/me`, `/auth/*` web). Le profil est déduit du contrat présent : `make check` (et la cible de conformité qu'elle appelle) lit `apps/api/openapi.yaml` ; sans chemin `/v1/notes` il passe `CONFORMANCE_PROFILE=core` à la suite, sinon `full` ; une valeur `CONFORMANCE_PROFILE` fournie par l'appelant l'emporte (sert au témoin). `make remove-example` retire notes du code, des migrations et de l'OpenAPI, régénère le client `packages/api-client` seulement s'il existe (paire back×front), retire les écrans d'exemple côté front si présents, sans écrire aucun profil. Raison : une seule source de vérité (D6), aucun état à garder synchrone. Écarté : profil écrit dans `.env.example` ou dans une configuration séparée ; garder les routes notes obligatoires.
- 2026-11-25 — Décision du cahier (D9) : technos couvertes, dans cet ordre : Go, Expo, .NET, React/Next, Python (FastAPI), Flutter. Chaque techno livre son preset de règles et son socle. Écarté : applications natives séparées (Swift et Kotlin), hors périmètre.
- 2026-11-25 — Décision du cahier (D12) : code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`.
- 2026-11-25 — Décision du cahier (D13) : versions des dépendances figées, fichiers de verrouillage versionnés, configuration de mise à jour automatique des dépendances générée. Écarté : versions flottantes.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-26 — Décision de rédaction : les sources du socle occupent `template/apps/api/**` ; la façon de n'en rendre qu'une techno selon `back_tech` est fixée par le lot 1. Confirmé le 2026-11-27 : `template/apps/{% if back_tech == 'go' %}api{% endif %}/` (convention du lot 1).
- 2026-11-27 — **Règle d'arrêt de la boucle Codex (demande du mainteneur, révision de l'opérateur du fichier de lot)** : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur ; la gravité est celle de Codex, jamais reclassée ; les mineurs restants vont dans la description de la PR et sous « À vérifier avant fusion ». Inscrite au § 11.2 du cahier (branche du lot 04, base de ce lot).
- 2026-11-27 — **Routeur maison sur `net/http`** (`internal/platform/web`) plutôt que les motifs de `http.ServeMux` : chaque route déclare sa règle d'accès (une route sans règle arrête le démarrage), `404` et `405` sortent au format Problem avec `Allow`, `HEAD` reçoit exactement les contrôles du `GET`, et l'inventaire écrit dans `ROUTES_FILE` est celui que sert le routeur. Écarté : `ServeMux`, dont les `404` et `405` sont en texte brut ; un routeur tiers (`chi`), dépendance de plus.
- 2026-11-27 — **Aucun état indispensable en mémoire (PRF-5)** : sessions web et connexions en cours vivent en base (`login_requests`, `web_sessions`) ; le cookie et l'état ne sont stockés que par leur empreinte SHA-256 ; le rafraîchissement se fait sous verrou de ligne en transaction (deux requêtes d'une session ne dépensent jamais deux fois le jeton de rafraîchissement). La limitation de débit reste par instance : protectrice seulement, sa perte au redémarrage ne casse aucune requête. Écarté : état chiffré dans un cookie (secret de chiffrement à gérer, révocation impossible côté serveur).
- 2026-11-27 — **Session conservée après `DELETE /v1/me`** : la suite de conformité exige qu'après la suppression du compte par cookie, la même session réenregistre un compte neuf ; les sessions sont donc indexées par émetteur et sujet, sans clé étrangère vers `users`. Les notes du compte, elles, partent avec lui (`ON DELETE CASCADE`).
- 2026-11-27 — **Outils figés par la directive `tool` de `go.mod`** (dépendances nouvelles, choix) : `golangci-lint` v2.15.0, `sqlc` v1.31.1, `govulncheck` v1.10.0 ; `go tool <outil>` les lance à la version de `go.sum`, Dependabot les met à jour. Écarté : installation globale (versions flottantes, D13) ; image Docker par outil ; module d'outils séparé (dossier hors de la structure du preset).
- 2026-11-27 — **Cache des clés publiques écrit dans le socle, vérification par `golang-jwt`** : un `kid` connu sert le cache, un `kid` inconnu ou un cache de plus d'une heure télécharge de nouveau, au plus une fois par seconde (les appelants attendent le téléchargement en cours) ; une clé connue reste utilisable si le fournisseur est injoignable ; algorithmes ES256, RS256 et EdDSA seulement. Écarté : `MicahParks/keyfunc` (deux dépendances de plus pour quatre-vingts lignes).
- 2026-11-27 — **Contrôles statiques en tests Go, lancés par `make lint`** (ARC-2, ARC-3, SEC-2) : `cmd/api/architecture_test.go` lit le graphe d'imports (`go list`) et la syntaxe des sources : frontières entre domaines, `service.go` sans `net/http` ni `pgx`, `http.go` sans `pgx`, chaque constructeur câblé dans `cmd/api`, aucun texte SQL non constant dans un `Exec`, `Query` ou `QueryRow` (`gosec` ne connaît que `database/sql`, pas `pgx`). `gochecknoglobals` refuse les variables globales mutables. Écarté : `depguard`, qui demande une règle par domaine (à réécrire à chaque domaine ajouté, contraire à MOD-1).
- 2026-11-27 — *(remplacée par « Repli conteneurisé du socle Go »)* **Prérequis Go local pour le socle Go** (écart au principe 5, « poste neuf avec Docker ») : `make check` exige Go (version de `go.mod`, téléchargée par `go` si plus ancienne) et un compilateur C pour `-race` ; sans Go, chaque cible s'arrête avec un message qui le nomme. Raison : les tests d'intégration, la conformité et l'image demandent l'accès au PostgreSQL local et au démon Docker depuis la chaîne Go ; les faire tourner dans un conteneur Go demanderait un réseau partagé et le socket Docker, fragiles selon le poste. Si vous refusez : ajouter un repli Docker (image `golang:1.27.4` sur le réseau Compose, socket Docker monté) aux cibles de `apps/api/Makefile`.
- 2026-11-27 — **Mécanique du moteur éprouvée sur un bouchon du back livré** : `tests/unit/test-starter-engine.sh` remplace le `Makefile` d'un back livré par le bouchon du moteur avant ses propres contrôles (enchaînement, arrêt au premier échec, profils, retrait sur socle vide) ; le vrai `make check` des entrées Go de la matrice tourne avec `AIC_STARTER_LIVE=1` (ports et projet Compose isolés) et dans la CI de la matrice ; `tests/unit/test-starter-go-api.sh` prouve le socle lui-même. La CI générée gagne une étape `conformance` (sept étapes). Écarté : lancer le `make check` Go réel huit fois dans la suite par défaut (Docker exigé, conflits de port, vingt minutes de plus).
- 2026-11-27 — *(remplacée par « Référentiel ASVS exhaustif »)* **Référentiel ASVS 4.0.3, niveau 2** (`docs/security-baseline.md`, généré une fois comme `docs/starter.md`) : 67 exigences applicables, chacune avec un test du projet, un cas de la suite de conformité ou une cible `make`, sinon « à la charge du projet » (hébergement, fournisseur d'identité, organisation). Écarté : ASVS 5.0, dont la numérotation n'est pas connue avec certitude du socle ; la correspondance vers 5.0 est laissée au projet et écrite dans le document.
- 2026-11-27 — *(remplacée par « Références de performance mesurées » puis, pour PRF-1, par « Temps de démarrage de référence stabilisé »)* **Références de performance** (PRF-1, PRF-3) : démarrage jusqu'à `/readyz` mesuré par le lanceur de la suite de conformité pendant `make conformance`, qui tourne seule (moins d'une seconde exigé) ; taille d'image (somme des couches non compressées) et mémoire au repos (médiane de cinq relevés) comparées à `cmd/api/testdata/perf-reference.json` par `make build`, échec au-delà de +20 %. La référence de mémoire arm64 est le plus haut relevé de six démarrages (5,7 à 8,0 Mio) ; celle d'amd64 est une hypothèse (9 Mo, mesure native impossible sur ce poste : l'émulation compte l'émulateur), à remplacer par le premier relevé de la CI. Écarté : un relevé unique, trop bruité pour une règle à 20 %.
- 2026-11-27 — **Limitation de débit** : 150 appels par minute et par client sur `/auth/login` et `/auth/callback` (une passe de conformité en fait environ 90), 300 sur les autres routes publiques ; un client qui insiste est bloqué de plus en plus longtemps (délai de recharge plus 2, 4, 8… secondes, cinq minutes au plus) : c'est le ralentissement progressif du back. Le ralentissement des essais de mot de passe revient au fournisseur d'identité (D4) ; le royaume de développement ne l'active pas (signalement). `CLIENT_IP_HEADER` nomme l'en-tête d'un proxy de confiance (sa dernière valeur seulement).
- 2026-11-27 — **Dependabot par motif de dossier** : `gomod` et `docker` sur `/apps/*` dans `.github/dependabot.yml`, qui reste un fichier statique (GEN-4 interdit d'en faire un gabarit). Hypothèse, à vérifier sur GitHub : un dossier sans manifeste est ignoré sans erreur.
- 2026-11-27 — **Recherche de réutilisation avant les briques transverses** (`.ai/rules/utility-reuse.md`, constat de la revue Codex, ronde 1). Capacités : erreurs au format Problem, validation d'entrée JSON, pagination par curseur, transaction SQL, routeur avec règle d'accès, middlewares (en-têtes, CORS, taille de corps, identifiant de requête), limitation de débit, métriques, journaux, configuration, cache des clés publiques, aides de test (PostgreSQL jetable, fournisseur OpenID Connect en mémoire). Requêtes : `features-search.sh -- pagination curseur`, `erreur problem json`, `validation entrée json`, `limitation de débit`, `transaction sql`, `cache clés jwks`, `routeur http go` (aucune fiche) ; `docs-search.sh --stage features --term pagination|rate limit|problem+json|jwks` (état « partial », recherche incomplète, pas une preuve d'absence) ; code Go du dépôt (`grep` sur `Limiter`, `MaxBytesReader`, `application/problem+json`, `RawURLEncoding`). Candidats examinés : `template/infra/conformance/*.go` (lot 2 : module Go séparé, rôle inverse — il éprouve un back, ne le sert pas ; non importable par `apps/api`) ; `tests/conformance/fakeserver/*.go` (lot 2 : banc d'essai jamais généré, état en mémoire, vérification de jeton écrite à la main, explicitement exclue d'un vrai back) ; `.ai/scripts` (environnement `aic-shell`, bash). Choix : **créer** ; racine canonique `apps/api/internal/platform` (imposée par `tech-go.md`), cache des clés dans `internal/auth` ; fiche de capacité `core/starter-go-platform`. Limite d'outil : pas de clé `capabilities` possible pour un dossier dont le nom porte des apostrophes (signalement).
- 2026-11-27 — **Durées de session vérifiées par le back** (ASVS V3.3.2, revue Codex ronde 1) : inactivité `SESSION_IDLE_TTL` (30 min) et durée maximale `SESSION_TTL` (10 h) contrôlées à chaque lecture de la session ; l'échéance d'accès est bornée par le `exp` signé, jamais par le seul `expires_in` ; la déconnexion passe par la session verrouillée et révoque le jeton de rafraîchissement courant. Écarté : s'en remettre aux durées du fournisseur.
- 2026-11-27 — **Repli conteneurisé du socle Go** (principe 5, revue Codex ronde 1 ; remplace la décision « prérequis Go local ») : sans Go sur le poste, ou avec `GO_IN_DOCKER=1`, chaque cible de `apps/api/Makefile` tourne dans l'image d'outils `Dockerfile.toolchain` (Go 1.27.4 Debian avec compilateur C, client Docker 29.10.1, empreintes figées), montée sur le projet et branchée au réseau Compose : PostgreSQL y est `postgres:5432` (URL réécrites), le fournisseur d'identité `idp:8080` (`OIDC_DISCOVERY_URL` ; Keycloak démarre avec `--hostname=http://localhost:${IDP_PORT}` et `--hostname-backchannel-dynamic=true`, donc l'émetteur reste celui du navigateur), et le socket Docker construit et contrôle l'image (`API_IMAGE_NETWORK`). Les fichiers écrits sont rendus à l'utilisateur du poste. Écarté : `--network host` (Docker Desktop l'exige activé et lié à un compte).
- 2026-11-27 — *(PRF-1 remplacé par « Temps de démarrage de référence stabilisé »)* **Références de performance mesurées et appliquées en CI** (PRF-1, PRF-3, revue Codex ronde 1) : `cmd/api/testdata/perf-reference.json` porte, par architecture, le temps jusqu'à `/readyz` (passage de conformité), la taille d'image et la mémoire au repos lue dans la jauge `go_memory_held_bytes` du moteur Go (indépendante de l'hôte, émulateur compris). Les plafonds (1 s, 30 Mo) s'appliquent toujours ; l'écart de plus de 20 % à la référence échoue en CI (`CI=true`, ou `PERF_ENFORCE=1`) et n'est que signalé ailleurs, une référence ne valant que pour le type de machine qui l'a mesurée (cahier § 6.5 : « la CI échoue »). amd64 mesuré sous émulation sur ce poste : la jauge de mémoire n'en dépend pas ; le temps de démarrage émulé est plus lent que le natif (plafond large).
- 2026-11-27 — **Chemin de module `api`** : les imports (`api/internal/notes`) ne dépendent pas du nom du projet, donc aucun fichier Go n'est un gabarit (GEN-4). Écarté : le nom du projet dans le chemin, qui ferait de chaque fichier Go un gabarit Jinja.
- 2026-11-27 — **Temps de démarrage de référence stabilisé** (PRF-1, revue Codex ronde 2, M1) : `make conformance` démarre le binaire neuf fois de suite, seul, sonde `/readyz` toutes les 2 ms et compare la médiane à la référence de l'architecture, à +20 % strictement, sans autre marge (le témoin refuse 60,5 ms pour une référence de 50 ms). Le chronométrage du lanceur de la suite (sondage toutes les 50 ms, `infra/conformance/exec.go`) ne sert plus qu'au plafond d'une seconde. Références : arm64 0,0154 s (plus haute médiane de quatre passes, 12,3 à 15,4 ms), amd64 0,0719 s (une passe sous émulation). Écarté : la marge absolue de 50 ms, qui laissait passer plus de 20 % de régression.
- 2026-11-27 — **Démarrage comparé à la version de base sur la même machine** (PRF-1, cahier § 6.5, revue Codex ronde 3) : un temps de démarrage ne se compare que sur une même machine. La CI générée (`app-ci.yml`, étape `perf-baseline`) et la matrice des socles construisent le back de la version de base sur le runner (`PERF_BASELINE_BIN`) ; `make conformance` démarre les deux versions tour à tour, neuf fois, et échoue en CI si la médiane de la nouvelle dépasse de plus de 20 % celle de la base. La référence de démarrage de `perf-reference.json` reste celle du poste du lot et n'est appliquée que là (`PERF_ENFORCE=1`) ; sans version de base (premier envoi), seul le plafond d'une seconde s'applique. Taille d'image et mémoire au repos gardent leur référence par architecture (indépendantes de la machine). Écarté : une référence amd64 mesurée sous émulation, appliquée à une autre machine.
- 2026-11-27 — **Arrêt borné par `SHUTDOWN_GRACE`** (CTR-4, PRF-1, revue Codex ronde 3) : à la fin du délai, le serveur annule le contexte des requêtes encore en cours (leurs requêtes SQL sont annulées) et ferme leurs connexions, puis signale l'arrêt forcé (code de sortie 1) ; le pool PostgreSQL se ferme donc sans attendre un verrou. Prouvé par `web_test.go::TestServerStopIsBoundedByTheGrace` et par `main_test.go::TestStopIsBoundedWhileAQueryWaitsForALock` (vrai processus, suppression du compte bloquée par un verrou PostgreSQL, `SIGTERM` ; routes du socle, donc le test survit à `make remove-example`).
- 2026-11-27 — **`migrate` ne lit que la base** (EXP-1, MNT-3, revue Codex ronde 3) : la sous-commande charge `DATABASE_URL` et `LOG_LEVEL` seulement (`config.LoadMigration`), pour qu'un déploiement migre avant que l'API ait le reste de sa configuration ; la commande du README est exécutée telle quelle sur l'image dans le volet réel.
- 2026-11-27 — **V2.2.1 au fournisseur d'identité** (SEC-8, revue Codex ronde 3) : la limite d'échecs par compte (100 par heure) est à activer chez le fournisseur ; la limitation de débit par client du back ne la remplace pas et n'est plus présentée comme sa preuve.
- 2026-11-27 — **Domaine ajouté hors des blocs d'exemple** (MOD-1, principe 6, revue Codex ronde 3) : le README fait brancher un nouveau domaine (import, routes, `contractRoutes`, bloc `sqlc.yaml`) hors des marques `example:begin` / `example:end`, avec ses propres schémas de contrat ; `make remove-example` ne retire `Cursor` et `Limit` que si plus aucune route ne les emploie. Le volet réel enchaîne ajout de `tasks`, retrait de l'exemple et `make check` sur le même rendu.
- 2026-11-28 — **Émetteur conservé exactement** (AUT-1, revue Codex ronde 4) : `OIDC_ISSUER` n'est plus tronqué de son `/` final ; `iss` des jetons, paramètre `iss` du retour (RFC 9207) et `issuer` de la découverte lui sont comparés exactement (OpenID Connect Core § 3.1.3.7) ; seule l'adresse de découverte retire le `/` final (OpenID Connect Discovery § 4), en local comme dans le mode conteneur. Test `TestIssuerWithATrailingSlash` (connexion web et jeton, la variante sans `/` refusée).
- 2026-11-28 — **Session échue supprimée à sa lecture** (inventaire des données, revue Codex ronde 4) : la lecture ne filtre plus les sessions échues ; `FromRequest`, qui décide de l'échéance et de l'inactivité, supprime la ligne dès que le cookie est présenté. Une session échue jamais représentée reste jusqu'à la prochaine connexion, qui purge toutes les sessions échues (écrit dans l'inventaire). Test `TestExpiredSessionIsDeletedWhenRead`.
- 2026-11-28 — **Comparaison du démarrage aussi dans le conteneur** (PRF-1, revue Codex ronde 4) : le mode conteneur monte `PERF_BASELINE_BIN` en lecture seule et transmet son chemin ; le volet réel le vérifie sans Go sur le poste, avec un témoin qui retarde de 100 ms le démarrage de la version courante et fait échouer `make conformance` avec `PERF_ENFORCE=1`.
- 2026-11-28 — **Référentiel ajusté par `make remove-example`** (SEC-8, principe 6, revue Codex ronde 4) : les protections communes (type de contenu, taille, champs inconnus, objet unique) sont prouvées par les tests de `internal/platform/input`, qui restent ; `make remove-example` retire de `docs/security-baseline.md` les preuves tirées de l'exemple (tests de `internal/notes`, cas de conformité `fullOnly`) et la ligne `notes` de l'inventaire, une exigence restée sans preuve passant à la charge du projet ; le volet réel revérifie le référentiel après chaque retrait.
- 2026-11-28 — **Activité enregistrée à chaque requête** (ASVS V3.3.2, revue Codex ronde 5) : `FromRequest` écrit la dernière activité à chaque requête de la session, avec `GREATEST` pour qu'une écriture concurrente ne la fasse pas reculer ; l'inactivité compte donc toujours depuis la dernière requête. Écarté : l'écriture au plus une fois par minute, qui fermait une session active avec `SESSION_IDLE_TTL=1m`. Test `TestRegularActivityKeepsTheSessionOpen`.
- 2026-11-28 — **Paramètres de requête déclarés par route** (SEC-1, ASVS V5.1.1, revue Codex ronde 5) : `web.Route.Query` liste les paramètres admis ; le routeur refuse, après la règle d'accès, tout autre paramètre, un paramètre répété ou une chaîne illisible (`400 bad_request`) ; `page.Parse` refuse de même ce qui n'est pas `limit` ou `cursor`. La suite de conformité du lot 04 n'a pas de cas pour un paramètre inconnu sur une liste : la preuve est dans les tests du socle (routeur, pagination, requête HTTP sur `/v1/notes`).
- 2026-11-27 — **Découverte du fournisseur partagée et bornée** (revue Codex ronde 2, N2) : un seul téléchargement du document de découverte pour tous les appelants, détaché d'eux (cinq secondes au plus) ; un appelant annulé rend la main aussitôt ; un échec est partagé et le document n'est relu qu'après un délai qui double à chaque échec (1 s à 30 s). Comme pour les clés publiques. Écarté : le verrou tenu pendant l'appel réseau.
- 2026-11-27 — **Même priorité des variables en local et en conteneur** (revue Codex ronde 2, N3) : le mode conteneur de `apps/api/Makefile` transmet les variables du back présentes dans l'environnement (elles l'emportent sur `.env`, comme `LOAD_ENV` en local) et calcule ports, hôtes de publication, découverte et adresse des clés à partir de ces valeurs effectives. Prouvé par `make dev` sans Go avec un fichier faux et les bonnes valeurs dans l'environnement.
- 2026-11-27 — **Authentification récente exigée à chaque connexion** (ASVS V3.3.2, revue Codex ronde 2, P5) : la demande d'autorisation porte `max_age` égal à `SESSION_IDLE_TTL` ; une session du fournisseur restée ouverte après la fin de la session du back ne reconnecte donc personne sans nouvelle authentification (éprouvé contre Keycloak dans `test-starter-go-api.sh`). Un jeton d'identité dont `auth_time` est plus ancien est refusé ; un jeton sans `auth_time` est accepté, la fraîcheur reposant alors sur le fournisseur : le fournisseur de la suite de conformité du lot 04 n'émet pas ce champ (signalement). Écarté : `prompt=login` à chaque connexion, qui supprime l'authentification unique.
- 2026-11-27 — **Référentiel ASVS exhaustif** (SEC-8, revue Codex ronde 2, P5 et M2) : `docs/security-baseline.md` porte les 259 exigences de niveau 2 de l'ASVS 4.0.3, chacune une fois : 86 en lignes détaillées (preuve, ou responsabilité propre), les autres regroupées par raison et à la charge du projet (fournisseur d'identité, hébergement, organisation, fonctions absentes du socle comme les fichiers ou le XML) ; un inventaire des données traitées et de leur durée de conservation répond à V8.3.4 et V8.3.8. `test-starter-go-api.sh` compare les identifiants du document à la liste officielle (colonne L2 des chapitres V1 à V14), sans doublon ni oubli. V3.5.1 corrigée (révocation des autorisations des applications liées, chez le fournisseur). Écarté : une liste des seules exigences jugées applicables, invérifiable.
- 2026-11-27 — **La session web survit à la suppression du compte** (PRV-1, ASVS V8.3.2) : `DELETE /v1/me` supprime le compte et ses notes ; la session web en cours, et son jeton de rafraîchissement, restent jusqu'à la déconnexion ou l'échéance de la session (au plus `SESSION_TTL`). Raison : la suite de conformité, critère d'acceptation, l'exige (cas `AUT-6 csrf-required` : après `DELETE /v1/me` avec la session, `GET /v1/me` recrée le compte). Fermer les sessions à la suppression a été essayé dans ce lot et rend ce cas rouge ; c'est écrit dans `docs/security-baseline.md` (V8.3.2 et inventaire) et signalé. Si vous refusez : changer d'abord ce cas de la suite, puis fermer les sessions dans `DELETE /v1/me`.
- 2026-11-27 — **En-têtes ajoutés pour le niveau 2** : `Content-Disposition: attachment; filename="api.json"` sur chaque réponse (V14.4.2) ; absence d'en-tête `Server` et `X-Powered-By` vérifiée sur le vrai serveur (V14.3.3) ; emploi de `crypto/rand`, jamais `math/rand`, vérifié dans le paquet `auth` (V3.2.4).
- 2026-12-15 — **Go 1.27.5 partout où le gabarit fige Go** : `govulncheck` (`make audit`, donc `make check`) refuse Go 1.27.4 depuis la publication de cinq failles de sa bibliothèque standard, corrigées en 1.27.5 (dont GO-2026-7037 et GO-2026-7038) ; un projet Go rendu échouait à son propre contrôle. La ligne `toolchain` de `go.mod`, les images de `Dockerfile` et `Dockerfile.toolchain` (Go, et Go embarqué des socles Python et .NET pour la suite de conformité) et l'image de repli de `infra/conformance/Makefile` passent à 1.27.5, empreintes relevées le 2026-12-15 (`docker buildx imagetools inspect`). Les décisions datées ci-dessus citent 1.27.4 : c'était la version à leur date. Dans un projet rendu, Dependabot (`gomod`, `docker`, dossiers `/apps/*`) propose cette montée pour `go.mod` et les fichiers Docker des socles. **Limite connue** : il ne lit pas `infra/conformance/Makefile`, donc l'image de repli de la suite de conformité se monte à la main, dans un projet rendu comme dans le gabarit ; dans le gabarit, rien ne signale une version à monter avant que la suite rougisse.

## Comportement attendu

- Pile (§ 7) : bibliothèque standard HTTP, `pgx` + `sqlc`, `goose`, `slog`, `golang-jwt` avec cache de clés, binaire statique, image distroless.
- Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production.
- ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-go.md.
- ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à Go qui échoue en CI.
- ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle documenté.
- AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton absent, expiré, mal signé, mauvais émetteur, mauvaise audience ou algorithme `none` donne `401`.
- AUT-2 : toute route non déclarée publique exige un utilisateur authentifié.
- AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un autre utilisateur est refusée.
- AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compte.
- AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth/logout`, `GET /auth/session`.
- AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle.
- AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement).
- SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques.
- SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation.
- SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne.
- SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit.
- SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle.
- SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule.
- SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-baseline.md`.
- MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page.
- REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois.
- MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée.
- MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple.
- PRF-1 : le back est prêt en moins de une seconde et s'arrête proprement sur signal.
- PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents.
- PRF-3 : l'image de production fait moins de 30 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence.
- PRF-5 : après un redémarrage entre deux requêtes, la session reste valide.
- DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage.
- DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables.
- OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables.
- EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example`.
- PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux.
- QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnérabilités.
- QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI.
- QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- CTR-4 : la suite de conformité du lot 2 est verte contre ce back.

## Contrats

- Contrat HTTP : `apps/api/openapi.yaml` du lot 2, identique au contrat commun au rendu initial (variante sans `notes` après `make remove-example`) ; routes `/healthz`, `/readyz`, `/v1/me`, `/v1/notes`, `/v1/notes/{id}`, `/auth/*`.
- Configuration : variables d'environnement documentées dans `.env.example` (émetteur, audience, adresse des clés publiques, base de données, origines CORS autorisées).
- Erreurs : `application/problem+json`, codes énumérés de l'OpenAPI ; `401` jeton invalide, `403` droit insuffisant, `404` ressource absente ou d'autrui selon le contrat, `422` entrée invalide, `429` limite de débit.
- Journaux : le socle écrit ses journaux structurés JSON, un événement par ligne, sur la sortie standard, compatible avec l'entrée `CONFORMANCE_LOG_FILE` de la suite de conformité du lot 2 (le lanceur redirige la sortie standard vers ce fichier).
- Cibles `make` utilisées : `dev`, `check`, `test`, `lint`, `build`, `migrate`, `remove-example`.
- Post-condition de `make remove-example` : le module `notes` disparaît du code, des tests, des migrations d'exemple et de l'OpenAPI, le client `packages/api-client` est régénéré s'il existe (paire back×front ; un back seul n'en a pas et n'en reçoit pas), aucun profil n'est écrit (le profil `core` est déduit de l'OpenAPI sans `/v1/notes`), et `make check` reste vert.

## Validation
- `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire avec un front, `make remove-example` régénère le client présent (plus aucune opération `notes`) et `make check` reste vert.

- Pile (§ 7) : `make check` sur un rendu neuf `back_tech=go`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées.
- Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, migrations, `Dockerfile`).
- ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- ARC-2 : contrôle d'imports Go qui échoue en CI sur toute dépendance interdite entre domaines ; test témoin qui introduit une violation de frontière et vérifie qu'elle est détectée.
- ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique.
- ARC-4 : présence du module `notes` et de ses tests sur toutes les couches.
- AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés.
- AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme.
- AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur.
- AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression.
- AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée.
- AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux.
- AUT-8 : suite de conformité rejouée avec deux émetteurs différents.
- SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide.
- SEC-2 : requêtes `sqlc` générées et paramétrées, contrôle statique qui échoue sur un SQL concaténé et revue.
- SEC-3 : conformité : erreur provoquée, corps inspecté.
- SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration.
- SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- SEC-6 : `govulncheck` rejoué en CI ; témoin sur une dépendance vulnérable connue.
- SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule.
- SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu par Codex.
- MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf.
- REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction).
- MNT-1 : `make lint` sans avertissement (formatage, `go vet` et analyse statique du preset).
- MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée.
- PRF-2 : test qui compte les requêtes SQL d'un appel de liste.
- PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation.
- PRF-5 : test de redémarrage entre deux requêtes, session toujours valide.
- DAT-1 : `make migrate` sur base vide, deux fois.
- DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable.
- OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques.
- EXP-1 : construction de l'image de production en CI.
- PRV-1 : conformité de suppression de compte et test de journaux.
- QLT-1 : exécution de `make check` sur un rendu neuf.
- QLT-2 : rapport de couverture avec seuil imposé en CI.
- QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`.

- `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CONFORMANCE_PROFILE=full make check` après la suppression est rouge.

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Droits / accès

- Acteurs / rôles concernés : anonyme, utilisateur authentifié, utilisateur avec ou sans le rôle requis, propriétaire d'une note et autre utilisateur.
- Permissions requises : route protégée par défaut ; seules la santé, la disponibilité et `/auth/*` sont publiques ; rôles et permissions lus dans le jeton.
- Données visibles / modifiables : un utilisateur lit, modifie et supprime uniquement ses propres notes et son propre compte.
- Cas refusés : jeton absent ou invalide, droit insuffisant, ressource d'autrui, requête web modifiante sans jeton CSRF, dépassement de débit.
- Réponse attendue en cas d'accès interdit : `401` ou `403` en `application/problem+json`, sans détail interne.

## Données

- Modèles / tables / index : `users` (clé métier émetteur + sujet) et `notes` (propriétaire, contenu, horodatages), index sur le propriétaire et l'ordre de tri stable de la pagination.
- Migrations : versionnées dans l'application, rejouables, lancées par `make migrate` hors du démarrage.
- Rétention / confidentialité : données personnelles minimales ; suppression de compte effective, y compris les notes du compte (PRV-1).
- Compatibilité / backfill : sans objet à la création ; le code appartient ensuite au projet (D2).

## UX

Sans objet : aucune interface dans ce lot ; les écrans sont livrés par les socles front.

## Observabilité

- Logs : journaux structurés, identifiant de requête propagé, journal de sécurité sans jeton ni donnée personnelle (AUT-7, PRV-1).
- Métriques : métriques de base exposées et désactivables (OBS-1).
- Alertes : sans objet dans le socle ; seuils de performance suivis par la CI (dégradation de plus de 20 %).
- Debug / support : `GET /healthz` et `GET /readyz`, identifiant de requête repris dans les erreurs.

## Déploiement / rollback

- Feature flag : `starter_code` (lot 1) et `back_tech=go` ; rien n'est généré sans eux.
- Migration progressive : le code est livré une fois (D2) ; version mineure (D11).
- Plan de rollback : revert du commit ; les projets déjà générés ne sont pas affectés.
- Vérifications post-déploiement : `make check` et suite de conformité sur un rendu neuf ; mise à jour d'un projet existant sans `.rej`.

## Risques

- Risques connus : une faille dans l'authentification de référence se propage à tous les projets (§ 12) ; parade : D4, SEC-8 et revue Codex centrée sécurité.
- Décisions ouvertes : aucune ; contrôle d'imports et couverture tranchés (Décisions, 2026-11-27).
- Points à revalider : comportement de Dependabot sur `/apps/*` sans manifeste. La mémoire au repos amd64 est une mesure (jauge `go_memory_held_bytes`, indépendante de l'émulation), plus une hypothèse.

## Cross-refs

- `core/starter-expo-app` (lot 4) et `core/starter-react-web` (lot 6) se branchent sur ce back ; `core/starter-flutter-app` (lot 10) aussi. Ce back est la référence des paires CTR-5.
- `core/starter-api-contract` : fournit l'OpenAPI, la suite de conformité et le fournisseur d'identité de développement dont ce back dépend.
- `core/starter-proof-and-docs` : consolide la traçabilité, la matrice des paires et les guides fournisseurs.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-27 — Implémentation du lot 05 du chantier (aic-dev, option de chantier autonome) : socle Go, `docs/security-baseline.md`, preuve `tests/unit/test-starter-go-api.sh` ; suite de conformité verte contre le back.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-08 — Test `tests/unit/test-starter-go-api.sh` : maintenance automatique de git désactivée pour ses commits, comme pour les autres socles ; elle recompactait les objets pendant le clonage de copier (échec intermittent dans la suite complète de la release v1.29.0, test vert seul).
- 2026-12-19 — Test `tests/unit/test-starter-go-api.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-go-api.sh` : déclaration étendue au module `cadre-agents` (registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
