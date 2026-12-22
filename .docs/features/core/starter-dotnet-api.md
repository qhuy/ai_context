---
id: starter-dotnet-api
scope: core
title: Socle .NET conforme au contrat d'API
keywords:
  - socle back .NET avec authentification prête
  - API .NET validant des jetons OpenID Connect
  - module d'exemple notes cloisonné par propriétaire
  - make check sur un rendu neuf pour le back .NET
  - suite de conformité passée par le back .NET
  - back sans mot de passe stocké
status: active
type: feature
description: "Socle back .NET livré dans apps/api : authentification par jetons, domaines users et notes, migrations, tests et image de production, conforme à la suite de conformité."
depends_on:
  - core/starter-api-contract
  - core/starter-dotnet-platform
touches:
  - template/.ai/rules/tech-dotnet.md.jinja
  - "template/apps/{%*back_tech*==*?dotnet?*%}api{%*endif*%}/**"
  - tests/unit/test-starter-dotnet-api.sh
touches_shared:
  - tests/smoke-test.sh
  - template/docs/security-baseline.md.jinja
  - template/docs/starter.md.jinja
  - template/.github/workflows/app-ci.yml
  - template/.github/dependabot.yml
  - .github/workflows/starters-matrix.yml
  - .ai/project/utility-roots.json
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
  phase: review
  step: "socle .NET livré dans template/apps/{% if back_tech == 'dotnet' %}api{% endif %} ; make check vert sur un rendu neuf (suite de conformité comprise) ; preuves dans tests/unit/test-starter-dotnet-api.sh ; rondes Codex consignées au worklog, puis PR"
  blockers: []
  resume_hint: "Lot 07 du chantier socles-techniques : rondes Codex (revue adverse et complétude) consignées au worklog, puis PR vers claude/exciting-mayer-rfk4er."
  updated: 2026-11-30
---

# Socle .NET conforme au contrat d'API

## Résumé

Ce lot livre le socle back .NET : un projet généré avec `back_tech=dotnet` et `starter_code=true` reçoit dans `apps/api` une API qui valide des jetons OpenID Connect, gère les domaines `users` et `notes`, migre sa base PostgreSQL, se teste et se construit en une commande. Il est accepté quand la suite de conformité du lot 2 est verte contre lui.

## Objectif

Rendre le preset de règles tech-dotnet.md exécutable : la règle est la spécification, le socle en est l'implémentation de référence (principe 1 du cahier). Un développeur démarre avec `make dev` et une connexion qui fonctionne de bout en bout, sans écrire d'authentification.

## Périmètre

### Inclus

- Pile imposée (§ 7) : ASP.NET Core API minimale, structure Clean Architecture + CQRS du preset, Dapper, `JwtBearer`, xUnit, image d'exécution réduite.
- Contenu minimal d'un socle back (§ 7) : configuration validée au démarrage, serveur avec délais et arrêt propre, chaîne de middlewares (identifiant de requête, journal, reprise sur erreur, en-têtes de sécurité, CORS, limitation de débit, taille de corps), réponses d'erreur unifiées, authentification et droits, domaine `users`, domaine d'exemple `notes`, santé, migrations, tests, `Dockerfile`.
- Exigences transverses applicables au back (§ 6) : ARC, AUT-1 à 4 et 6 à 8, SEC, MOD-1, REU-1, MNT, PRF-1 à 3 et 5, DAT, OBS-1, EXP-1, PRV-1, QLT.
- `README.md` du socle (MNT-3) et lignes du back dans `docs/security-baseline.md` (SEC-8).
- Reprise de l'`openapi.yaml` du lot 2 sans divergence au rendu initial ; seul `make remove-example` en produit ensuite la variante réduite prévue par le contrat commun (routes `notes` retirées, profil de conformité `core`).
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/apps/api/**`, `template/docs/security-baseline.md.jinja`, `tests/unit/test-starter-dotnet-api.sh`, `template/Makefile`, `template/infra/compose.yaml`, `tests/conformance/**`.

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
- Le comportement HTTP est celui de l'OpenAPI du lot 2, jamais un contrat propre à .NET.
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
- 2026-11-26 — Décision de rédaction : les sources du socle occupent `template/apps/api/**` ; la façon de n'en rendre qu'une techno selon `back_tech` est fixée par le lot 1. Confirmé le 2026-11-30 : `template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/` (convention du lot 1).
- 2026-11-30 — **Structure du preset corrigée (principe 1 du cahier, ARC-1)** : la section « Structure des dossiers » de `tech-dotnet.md` décrivait seulement le module ; elle décrit désormais l'API (`src/<Api>/Program.cs`, `Modules/<Module>/`, `Auth/`, `Platform/`, `SharedKernel/`, `Migrations/`, `tests/<Api>.Tests/`) et ajoute au module `Applications/Presentation/`, que l'architecture du preset nommait déjà ; `Applications/Policies/` et `Applications/Exceptions/` deviennent « si le module en a ». `Domains/` dépend aussi du noyau partagé (`Result<T>`, sans dépendance). Le test de structure compare le rendu à cette liste.
- 2026-11-30 — **Tests xUnit v3 sur Microsoft.Testing.Platform** (dépendance, choix) : `xunit.v3` 4.0.3 refuse VSTest avec le SDK .NET 10 ; `global.json` active Microsoft.Testing.Platform, la couverture passe par `coverlet.MTP` 10.1.1 (seuil calculé par `make test` sur le rapport Cobertura). FluentAssertions écarté (sa version 8 est sous licence commerciale) : le preset dit désormais « xUnit (assertions de xUnit ; FluentAssertions facultatif) ». Écarté : xUnit v2 et VSTest (série en fin de vie).
- 2026-11-30 — **Table des routes sur l'API minimale** (`Platform/Web/RouteTable.cs`) : chaque route déclare sa règle d'accès (une route sans règle arrête le démarrage), le contrôle de chemin et de méthode a lieu avant toute authentification (`404` et `405` au format Problem avec `Allow`, chemin comparé casse comprise, barre finale refusée), `HEAD` n'est pas servi (`405`, admis par le contrat commun), les paramètres de requête sont déclarés par route ; l'inventaire `ROUTES_FILE` est celui de la table. Écarté : les `404`/`405` d'ASP.NET Core (corps vide, et le `405` passait derrière la politique d'autorisation).
- 2026-11-30 — **Aucun schéma d'authentification par défaut** (défaut trouvé pendant le lot, QLT-3) : ASP.NET Core ajoute de lui-même le middleware d'authentification en tête de chaîne ; avec un schéma par défaut, il lisait la session de chaque requête, routes publiques comprises, hors de la portée de l'identifiant de requête (événement `auth.token.refreshed` sans `request_id`, cas AUT-7 `security-events-logged` rouge). Seule la règle d'accès des routes protégées authentifie désormais (`AddAuthenticationSchemes("Api")`). Preuves : sortie rouge de la suite consignée au worklog, `GuardTests.APublicRouteNeverReadsTheSession`.
- 2026-11-30 — **JwtBearer avec cache de clés maison** (`Auth/KeySet.cs`) : `OnMessageReceived` lit le `kid` et télécharge les clés seulement sur `kid` inconnu ou cache de plus d'une heure, dans un budget (trois d'emblée puis un par seconde, téléchargement partagé et détaché de l'appelant) ; la résolution de la clé reste synchrone dans le cache ; une clé connue reste utilisable si le fournisseur est injoignable. Les mêmes paramètres valident les jetons de la session web (`TokenVerifier`). Émetteur et audience comparés exactement (validateurs propres ; Microsoft.IdentityModel ignore sinon la barre finale de l'audience). Liste blanche `ES256`, `RS256` : Microsoft.IdentityModel ne vérifie pas `EdDSA` (preset corrigé). Écarté : `RefreshOnIssuerKeyNotFound` (la requête qui révèle la rotation échoue en `401`, intervalle minimal de cinq minutes).
- 2026-11-30 — **Mêmes choix de comportement que le socle Go** (référence du lot 05) : session web et connexions en cours en base (empreintes SHA-256, rafraîchissement sous verrou de ligne), durées `SESSION_IDLE_TTL` et `SESSION_TTL` décidées par le back, `max_age` à chaque connexion, session conservée après `DELETE /v1/me` (contrat de la suite de conformité), limitation de débit progressive par instance, en-têtes de sécurité et CORS en un point, journaux JSON sans jeton ni donnée personnelle.
- 2026-11-30 — **Migrations par un exécuteur du socle** (`Platform/Database/Migrator.cs`, sous-commande `migrate`) : scripts SQL embarqués, appliqués dans l'ordre sous verrou consultatif, une transaction par script, table `schema_migrations`. Écarté : DbUp ou FluentMigrator (dépendance de plus pour une centaine de lignes).
- 2026-11-30 — **Contrôles d'architecture** (ARC-2, ARC-3, SEC-2, `make lint`) : ArchUnitNET lit les dépendances compilées (un module n'atteint un autre que par son `Applications/Shared`, couches du preset, `Platform` et `Auth` sans module), la réflexion refuse l'état statique mutable, l'analyse sémantique de Roslyn refuse tout texte SQL non constant passé à Dapper ou Npgsql (exception : les scripts embarqués du migrateur), le conteneur d'injection doit résoudre chaque port et chaque handler, et les routes servies sont celles du contrat. Six témoins plantés par `test-starter-dotnet-api.sh`.
- 2026-11-30 — **Paquets NuGet du socle** (dépendances nouvelles, choix) : Dapper 2.1.100, Npgsql 10.0.4, Microsoft.AspNetCore.Authentication.JwtBearer 10.0.15 (aligné sur le runtime 10.0.15), xunit.v3 4.0.3, coverlet.MTP 10.1.1, TngTech.ArchUnitNET.xUnitV3 0.13.5, Microsoft.CodeAnalysis.CSharp 5.12.0 ; versions centralisées (`Directory.Packages.props`), fichiers de verrouillage vérifiés par `make lint` (`--locked-mode`). `NuGetAudit` désactivé dans la construction : les vulnérabilités sont l'affaire de `make audit` (`dotnet list package --vulnerable`), pour qu'un avis nouveau n'arrête pas `lint` et `test`.
- 2026-11-30 — **Image d'exécution réduite** (EXP-1, SEC-7, PRF-3) : publication dépendante du framework sur `aspnet:10.0.15-noble-chiseled` (sans interpréteur de commandes), uid 1654, `DOTNET_EnableDiagnostics=0` pour le système de fichiers en lecture seule ; 135,1 Mo en arm64 (plafond 150 Mo). Écarté : la publication autonome découpée (plus petite, mais le découpage d'ASP.NET Core n'est pas garanti).
- 2026-11-30 — **Deux mesures de mémoire** (PRF-3) : la mémoire du conteneur au repos (`docker stats`, médiane de trois relevés, 29,6 Mo) n'a de référence qu'en arm64, mesurée nativement (en amd64, l'émulation de ce poste compterait l'émulateur) ; la mémoire tenue par le ramasse-miettes (`dotnet_gc_committed_bytes`, 400 requêtes, petite première génération pour que le ramasse-miettes ait tourné) ne dépend pas de l'hôte et a une référence pour les deux architectures (5,4 Mo), donc la CI amd64 détecte une dégradation. Écarté : la borne haute de 84 Mo mesurée sous émulation, qui n'aurait rien détecté.
- 2026-11-30 — **Le travail d'une session n'est pas lié à la requête** (AUT-6) : rafraîchissement et déconnexion vont à leur terme même si le navigateur s'en va (borne de 25 s, échange avec le fournisseur borné à 10 s, réponse comprise), sinon le nouveau jeton de rafraîchissement est perdu ou la session reste ouverte. Le client HTTP du fournisseur ne suit aucune redirection : un code ou un jeton ne part que vers les adresses de la découverte. Le socle Go lie ce travail à la requête (signalement).
- 2026-11-30 — **Repli conteneurisé du socle .NET** (principe 5) : sans SDK .NET de `global.json` sur le poste, ou avec `DOTNET_IN_DOCKER=1`, chaque cible tourne dans `Dockerfile.toolchain` (SDK 10.0.404, `make` 4.3, client Docker, Go 1.27.4 pour la suite de conformité, empreintes et versions figées), sur le réseau Compose, comme le socle Go.
- 2026-11-30 — **CI générée** : étape `setup-dotnet` (v6.1.0, figée par empreinte) quand `apps/api/global.json` existe ; l'étape `perf-baseline` publie aussi le back .NET de la version de base. Dependabot suit `nuget` sur `/apps/*`. La matrice du gabarit gagne le job `dotnet-api` (volet réel de `test-starter-dotnet-api.sh`).
- 2026-11-30 — **Recherche de réutilisation** (`.ai/rules/utility-reuse.md`) : `features-search.sh` (pagination curseur, erreur problem json, validation entrée json, limitation de débit, transaction sql, cache clés jwks, routeur http) ne propose que `core/starter-go-platform`, environnement Go non réutilisable par .NET ; aucun code C# hors du socle. Choix : créer ; racine canonique `src/Api/Platform` (imposée par le preset corrigé), fiche de capacité `core/starter-dotnet-platform`, environnement `starter-dotnet` dans `.ai/project/utility-roots.json`.
- 2026-11-30 — **Rotation du jeton de rafraîchissement exigée** (AUT-6, `stack-auth.md`, revue Codex ronde 1) : une réponse du fournisseur sans nouveau jeton de rafraîchissement, avec un jeton vide ou avec le même jeton ferme la session (journal « session ended: refresh token not rotated by the provider », jeton révoqué au mieux) ; aucun événement `auth.token.refreshed`. Seuls `400` et `401` du point de jeton sont un refus (RFC 6749 § 5.2) ; tout autre statut, `429` compris, rend le fournisseur indisponible (`503`) et garde la session.
- 2026-11-30 — **Droits lus dans le contrat** (ARC-3, AUT-2, MOD-1) : `make lint` compare la règle de chaque route servie à celle de son opération dans `openapi.yaml` (rôle de son exigence `security`, `security: []` pour une route publique, sinon l'exigence par défaut), au lieu d'imposer le seul rôle `user` de l'exemple.
- 2026-11-30 — **Lectures CQRS en DTO** (`tech-dotnet.md`) : les requêtes de `Notes` (lire, lister) rendent `NoteView`, lu directement par le store, sans reconstruire l'agrégat `Note` ; les commandes gardent l'agrégat. `ArchitectureTests.QueriesReadDtosNotAggregates` l'impose à tout module.
- 2026-11-30 — **Mémoire au repos comparée sur la même machine** (PRF-3) : en CI, l'image de la version de base est construite sur la machine (`PERF_BASELINE_IMAGE`) et `make build` lance les deux tour à tour, échec au-delà de +20 %, en amd64 comme en arm64 ; la référence arm64 du fichier reste appliquée.

## Comportement attendu

- Pile (§ 7) : ASP.NET Core API minimale, structure Clean Architecture + CQRS du preset, Dapper, `JwtBearer`, xUnit, image d'exécution réduite.
- Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production.
- ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-dotnet.md.
- ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à .NET qui échoue en CI.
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
- PRF-1 : le back est prêt en moins de trois secondes et s'arrête proprement sur signal.
- PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents.
- PRF-3 : l'image de production fait moins de 150 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence.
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

- Pile (§ 7) : `make check` sur un rendu neuf `back_tech=dotnet`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées.
- Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, migrations, `Dockerfile`).
- ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- ARC-2 : test d'architecture .NET qui échoue en CI sur toute dépendance de couche interdite ; test témoin qui introduit une violation de frontière et vérifie qu'elle est détectée.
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
- SEC-2 : requêtes Dapper paramétrées, contrôle statique qui échoue sur un SQL concaténé et revue.
- SEC-3 : conformité : erreur provoquée, corps inspecté.
- SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration.
- SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- SEC-6 : `dotnet list package --vulnerable` rejoué en CI ; témoin sur une dépendance vulnérable connue.
- SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule.
- SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu par Codex.
- MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf.
- REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction).
- MNT-1 : `make lint` sans avertissement (formatage, analyseurs avec avertissements traités en erreurs et analyse statique du preset).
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

- Feature flag : `starter_code` (lot 1) et `back_tech=dotnet` ; rien n'est généré sans eux.
- Migration progressive : le code est livré une fois (D2) ; version mineure (D11).
- Plan de rollback : revert du commit ; les projets déjà générés ne sont pas affectés.
- Vérifications post-déploiement : `make check` et suite de conformité sur un rendu neuf ; mise à jour d'un projet existant sans `.rej`.

## Risques

- Risques connus : une faille dans l'authentification de référence se propage à tous les projets (§ 12) ; parade : D4, SEC-8 et revue Codex centrée sécurité.
- Décisions ouvertes : aucune ; contrôle d'architecture et couverture tranchés (Décisions, 2026-11-30).
- Points à revalider : la mémoire du conteneur au repos en amd64 (aucune référence, à mesurer nativement) et la prise en charge par Dependabot de l'écosystème `nuget` sur `/apps/*` sans manifeste dans un back Go.

## Cross-refs

- `core/starter-go-api` (lot 3) : socle de référence du même contrat ; la suite de conformité donne le même verdict sur Go et .NET.
- `core/starter-dotnet-platform` : briques transverses du socle (capacités).
- `core/starter-api-contract` : fournit l'OpenAPI, la suite de conformité et le fournisseur d'identité de développement dont ce back dépend.
- `core/starter-proof-and-docs` : consolide la traçabilité, la matrice des paires et les guides fournisseurs.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-30 — Implémentation du lot 07 du chantier (aic-dev, option de chantier autonome) : socle .NET, lignes .NET de `docs/security-baseline.md`, preuve `tests/unit/test-starter-dotnet-api.sh` ; suite de conformité verte contre le back.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-03 — Test `tests/unit/test-starter-dotnet-api.sh` : maintenance automatique de git désactivée pour ses commits ; elle recompactait les objets pendant le clonage de copier (échec intermittent « failed to copy file », reproduit sans copier : 11 échecs sur 14, puis 0 sur 14).
- 2026-12-19 — Test `tests/unit/test-starter-dotnet-api.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-dotnet-api.sh` : déclaration étendue au module `cadre-agents` (registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
