---
id: starter-flutter-app
scope: core
title: Socle Flutter branché sur le back
keywords:
  - socle front Flutter avec connexion prête
  - application Flutter iOS et Android avec connexion prête
  - client d'API généré depuis OpenAPI
  - écrans connexion profil liste et formulaire de notes
  - make check sur un rendu neuf pour le front Flutter
  - front branché sur le back Go
status: done
type: feature
description: "Socle front Flutter livré dans apps/mobile : navigation, module de session, client généré, écrans de base, traduction et tests, branché sur le back Go."
depends_on:
  - core/starter-go-api
  - core/tech-flutter-preset
touches:
  - template/docs/design-system-registry.md.jinja
  - template/.ai/rules/tech-flutter.md.jinja
  - "template/apps/{%*front_tech*==*?flutter?*%}mobile{%*endif*%}/**"
  - tests/unit/test-starter-flutter-app.sh
touches_shared:
  - tests/smoke-test.sh
  - template/packages/api-client/**
  - template/docs/security-baseline.md.jinja
  - template/docs/starter.md.jinja
  - template/infra/idp/realm-app.json.jinja
  - template/.github/dependabot.yml
  - .github/workflows/starters-matrix.yml
  - tests/unit/test-starter-engine.sh
  - tests/unit/test-tech-stack-presets.sh
  - .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: full
  requires:
    auth: true
    data: false
    ux: true
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-16"
  updated: 2026-12-16
---

# Socle Flutter branché sur le back

## Résumé

Ce lot livre le socle front Flutter : un projet généré avec `front_tech=flutter` et `starter_code=true` reçoit dans `apps/mobile` une application dont la connexion, la navigation, les écrans de notes, le thème, la traduction et les tests fonctionnent déjà contre le back Go du lot 3. Le client d'API est généré depuis l'OpenAPI, jamais écrit à la main.

## Objectif

Rendre le preset de règles tech-flutter.md exécutable (règle = spécification, socle = implémentation de référence) et prouver la paire avec le back Go : le client généré passe un scénario complet de connexion, création, liste et déconnexion.

## Périmètre

### Inclus

- Pile imposée (§ 7) : Dart, organisation par feature, `go_router`, gestion d'état unique (Riverpod), `flutter_appauth`, `flutter_secure_storage`, client Dart généré depuis OpenAPI, tests de widgets.
- Contenu minimal d'un socle front (§ 7) : navigation avec zone publique et zone authentifiée, module de session, client d'API généré, thème, composants `ui/` de base inscrits au registry, écrans connexion, profil, liste et formulaire de notes, traduction, tests, configuration de construction.
- Exigences transverses applicables au front (§ 6) : ARC, AUT-5, AUT-8, SEC-5, SEC-6, SEC-8, MOD-1, REU-1, REU-2, MNT, PRF-4, EXP-2, UX, PRV-1, QLT.
- `README.md` du socle (MNT-3) et lignes du front dans `docs/security-baseline.md` (SEC-8).
- Paire avec le back Go (CTR-5).
- Interface `shadcn_ui` (portage communautaire de shadcn/ui pour Flutter) à la place de Material, version stable figée (révision de l'opérateur, demande du mainteneur du 26/11/2026).
- Chemins : voir `touches` et `touches_shared` ; l'OpenAPI, la suite de conformité, `compose.yaml` et le `Makefile` racine ne sont pas modifiés.

### Hors périmètre

- Contrat OpenAPI et suite de conformité : lot 2 (`core/starter-api-contract`) ; ce lot consomme l'OpenAPI sans le modifier.
- Back Go : lot 3 (`core/starter-go-api`) ; autres back : lots 5 (.NET) et 8 (Python).
- Paires du front avec .NET et Python et matrice CI complète : lot 11 (`core/starter-proof-and-docs`).
- Autres socles front : lots 4 (Expo), 6 (React/Next), 10 (Flutter) ; chacun vit dans sa fiche.
- Mécanique de génération, `Makefile`, CI : lot 1 (`core/starter-engine`).
- Applications natives séparées (Swift, Kotlin) : hors périmètre du cahier.

### Granularité / nommage

L'id nomme le livrable : le socle front de la techno, comme ses pendants pour les autres technos front.

## Invariants

- Aucune donnée de session accessible au JavaScript sur le web ; sur mobile, les jetons ne sortent jamais du trousseau sécurisé.
- Le client d'API est généré, jamais modifié à la main ; `make gen-client` est reproductible (REU-2).
- Le code appartient au projet après génération (D2).
- Chaque écran gère chargement, vide, erreur et succès (UX-1).
- Aucun secret dans l'application ni dans le dépôt (SEC-5).

## Décisions

- 2026-11-25 — Décision du cahier (D2) : le code de départ est généré une fois, puis il appartient au projet. `copier update` ne le réécrit jamais, ne le recrée pas s'il a été supprimé et ne produit aucun `.rej` dessus. Raison : un code applicatif diverge dès le premier jour. Écarté : synchronisation continue du code par `copier update`.
- 2026-11-25 — Décision du cahier (D3) : arborescence fixe `apps/api` (back), `apps/mobile` (Expo, Flutter), `apps/web` (React), `packages/api-client` (client généré), `infra/` (services locaux), `Makefile` à la racine. Raison : un seul schéma à documenter, tester et enseigner aux agents. Écarté : chemins configurables.
- 2026-11-25 — Décision du cahier (D4) : le back ne stocke aucun mot de passe. Il valide des jetons émis par un fournisseur d'identité OpenID Connect ; le socle fournit un fournisseur d'identité de développement en conteneur et un émetteur de jetons de test. Raison : ne jamais écrire son propre serveur d'identité (RFC 9700, OWASP ASVS). Écarté : comptes et mots de passe gérés par le back (lot facultatif 12).
- 2026-11-25 — Décision du cahier (D6) : le contrat d'API est un fichier OpenAPI 3.1 versionné (`apps/api/openapi.yaml`). Le back est testé contre lui ; le client TypeScript et le client Dart sont générés depuis lui. Écarté : types recopiés à la main.
- 2026-11-26 — Décision du coordinateur du chantier : dès qu'un front est choisi, même avec `back_tech=none`, le rendu contient le contrat de référence `apps/api/openapi.yaml` (le contrat seul, sans code back ; D3 et D6 conservés, `apps/api` porte toujours le contrat) et `packages/api-client` généré depuis lui ; `make gen-client` et `make check` y fonctionnent. Raison : un front seul doit pouvoir valider son client généré. Écarté : contrôle autonome de front seul qui ne valide pas le client.
- 2026-11-25 — Décision du cahier (D9) : technos couvertes, dans cet ordre : Go, Expo, .NET, React/Next, Python (FastAPI), Flutter. Chaque techno livre son preset de règles et son socle. Écarté : applications natives séparées (Swift et Kotlin), hors périmètre.
- 2026-11-25 — Décision du cahier (D12) : code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`.
- 2026-11-25 — Décision du cahier (D13) : versions des dépendances figées, fichiers de verrouillage versionnés, configuration de mise à jour automatique des dépendances générée. Écarté : versions flottantes.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-26 — Décision de rédaction : la paire prouvée dans ce lot est la paire avec le back Go (dépendance du lot) ; les paires avec .NET et Python sont prouvées au lot 11 (CTR-5, § 9).

- 2026-11-26 — **Interface `shadcn_ui` (révision de l'opérateur, demande du mainteneur)** : écrans et composants construits avec le paquet `shadcn_ui` 0.61.2 (portage communautaire de shadcn/ui pour Flutter, version stable courante à la date du lot), figé dans `pubspec.yaml` ; `ShadApp.router` à la place de `MaterialApp.router`, aucun import ni widget Material (contrôle `tool/architecture.dart`). La règle `tech-flutter.md` l'impose, le cahier § 7 et cette fiche le citent. Écarté : Material, que la règle désignait.
- 2026-12-01 — **Image d'outillage du socle** (principe 5) : aucune image publique ne fournit Flutter 3.50 avec le SDK Android (cirruslabs s'arrête à 3.44.0, instrumentisto à 3.41.6). `apps/mobile/Dockerfile.toolchain` construit, sur `debian:trixie` figée par empreinte, Flutter 3.50.1 (archive officielle vérifiée par SHA-256), les outils Android 23.0 (SHA-256), la plateforme 36, les build-tools 36.0.0, le NDK 28.2.13676358, OpenJDK 21 et `osv-scanner` 2.7.1 ; linux/amd64 seulement, les outils Android n'existant pas pour Linux arm64 (émulé sur un Mac arm64 : environ 4 minutes par construction). Le `Makefile` relance une cible dans l'image sans Flutter de la version de `.fvmrc`, et `make build` sans SDK Android. `make dev` et `make e2e` exigent le Flutter du poste (appareils, réseau du poste). Écarté : exiger Flutter et le SDK Android sur le poste.
- 2026-12-01 — **Client Dart par `openapi-generator` 7.28.0 (`dart-dio`) et `build_runner`**, image figée par empreinte ; `pubspec.yaml` du client hors génération (`.openapi-generator-ignore`) pour des versions exactes ; `build_runner` 2.16.2, seule version compatible avec `built_value_generator` 8.13.0. `check` régénère à l'écart (`build/check`) et compare ; `build_runner` tourne avec le Dart du poste s'il est de la version du front, sinon dans l'image `dart:3.14.0` figée (sortie identique vérifiée). Fichiers sous noms conditionnels `front_tech == 'flutter'`. Écarté : client écrit à la main, version flottante du générateur.
- 2026-12-01 — **Contrôles du socle en Dart sous `tool/`** (frontières, état global, point d'entrée, listes, images, textes, couleurs, Material, `print`, TLS : `architecture.dart` ; couverture par périmètre : `coverage.dart` ; taille et empreinte du paquet : `bundle_size.dart` ; configuration : `check_config.dart` ; paquets abandonnés : `discontinued.dart` ; retrait de l'exemple : `remove_example.dart`). `architecture.dart` résout chaque fichier par l'analyseur Dart (`analyzer` 14.7.0, déjà requis par l'écosystème) : un import est jugé par le fichier atteint, une construction par la classe construite (alias, préfixe ou `typedef` ne la cachent pas). La règle citait `lcov` 2.0 (outil système) et `openapitools.json` (enveloppe npm) : remplacés dans la règle (principe 1). Écarté : `lcov` et `dart_code_metrics`, outils de plus.
- 2026-12-01 — **Caches de données par session** (défaut trouvé, test rouge d'abord) : un fournisseur Riverpod qui se reconstruit garde sa valeur précédente pendant le chargement ; les notes de la session terminée restaient donc en mémoire. Les fournisseurs de données sont indexés par l'époque de session (`sessionEpochProvider`) : une nouvelle session ne voit jamais les données d'une autre, et le cache de l'ancienne disparaît quand plus rien ne l'écoute. Écarté : `ref.invalidate` à la déconnexion (même rétention de la valeur précédente).
- 2026-12-01 — **Session reprise des règles du socle Expo** (recherche de réutilisation : session native, client, rondes Codex du lot 06) : fin de session locale et immédiate puis révocation, résultat tardif révoqué, génération de session, rafraîchissement unique partagé, rotation exigée, refus du fournisseur ⇒ purge, fournisseur injoignable ⇒ session gardée, requêtes retenues pendant la suppression du compte, attentes bornées (trousseau 5 s, révocation 5 s, fournisseur 15 s, requête 30 s), fournisseur sans révocation ou aux adresses non https refusé. Réécrite en Dart : `flutter_appauth` n'ouvre que la page d'autorisation (PKCE et `state` par AppAuth), l'échange, le rafraîchissement et la révocation passent par le client HTTP du socle, éprouvés sans appareil. Écarté : `authorizeAndExchangeCode`, qui cacherait l'échange dans le greffon natif.
- 2026-12-01 — **Scénario de la paire dans `e2e/`, lancé par `flutter test`** (CTR-5) : `integration_test/` exige un appareil ; le scénario joue l'application réelle (écrans, session, client généré, HTTP) contre le back Go et Keycloak, le navigateur système remplacé par des requêtes qui remplissent le formulaire du fournisseur (PKCE S256), le trousseau par la mémoire. Un parcours sur appareil reste à la charge du projet. `crypto` 3.0.8, déjà dans le verrou, déclaré en dépendance de développement pour le PKCE du scénario.
- 2026-12-01 — **Paquet abandonné inévitable** : `js` 0.7.2, tiré par `shadcn_ui` (imposé) → `universal_image` → `extended_image` → `extended_image_library` 5.0.1, sa dernière version ; il ne sert qu'au web, cible non construite. Le contrôle refuse tout paquet abandonné hors exception nommée et justifiée dans `tool/discontinued-allowed.json`, et échoue aussi quand l'exception devient inutile. La règle est précisée (principe 1). Écarté : renoncer à `shadcn_ui`.
- 2026-12-01 — **Profils de construction** (EXP-2) : `config/<profil>.json` (`--dart-define-from-file`) partout et saveurs Android `development`, `preview`, `production` ; `make build` construit `production` (paquet arm64 obscurci, symboles dans `build/symbols`). iOS sans schéma par profil (à ajouter par le projet avec Xcode). Le trafic en clair n'est permis qu'au profil `development` (configuration réseau Android de la saveur, `NSAllowsLocalNetworking` sur iOS), et la configuration refuse le http hors développement au démarrage et avant la construction.
- 2026-12-01 — **Taille du paquet** (PRF-4) : référence mesurée 19 650 941 octets (APK de publication arm64, profil `production`), `tool/bundle-reference.json` ; `make build` échoue au-delà de +20 %. Deux constructions successives depuis zéro donnent la même empreinte (307 entrées, nom, CRC-32 et taille, hors signature). Chargement différé : un écran n'est construit qu'à l'ouverture de sa route (`go_router`) et ne lit ses données qu'alors ; le code Dart compilé d'avance (AOT) forme une seule unité sur iOS et Android, le découpage en modules (« deferred components ») demandant Google Play.
- 2026-12-01 — **Thème** : palette `slate` de shadcn_ui, rouge destructif assombri (clair `#B91C1C`, sombre `#F87171` sur texte `#450A0A`) pour atteindre le contraste WCAG AA vérifié par `textContrastGuideline` (le rouge d'origine donnait 3,76:1).
- 2026-12-01 — **Retour de l'éditeur** (défaut trouvé, test rouge d'abord) : ouvert directement (lien), le formulaire n'avait rien vers quoi revenir et levait une erreur ; il revient à la liste.

- 2026-12-01 — **Session terminée sur un refus après renouvellement** (Codex ronde 1, A1) : un 401 sur la requête rejouée avec des jetons tout juste renouvelés termine la session (révocation, purge, retour à la connexion) ; avant, l'utilisateur restait dans la zone connectée. Un code d'autorisation refusé (`invalid_grant`) devient une erreur de connexion, et toute autre panne termine la tentative (A3).
- 2026-12-01 — **`make dev` choisit l'appareil** (Codex ronde 1, A2) : `tool/dev_device.dart` lit `flutter devices --machine` (`DEVICE=<id>` ou le premier appareil Android ou iOS) ; `--flavor development` n'est passé qu'à Android, iOS n'ayant qu'un schéma. Écarté : livrer des schémas Xcode par profil, invérifiables sans Xcode sur le poste (Suites possibles).
- 2026-12-01 — **Retrait de l'exemple vérifié avant toute modification** (Codex ronde 1, A4) : `make remove-example` enchaîne `remove_example.dart --check`, le retrait des notes du contrat (front seul), puis le retrait dans l'application.
- 2026-12-01 — **Réseau confiné à `lib/core`** (Codex ronde 1, C3) : `dart:io`, `dart:html`, `dart:ffi`, `package:http` et autres clients réseau refusés hors de `lib/core` par le contrôle d'architecture.
- 2026-12-01 — **Preuves partielles du référentiel** (Codex ronde 1, C5) : MASVS-STORAGE-1, AUTH-1, NETWORK-1 et PLATFORM-2 gardent leurs tests et portent en plus, en clair, leur part « à la charge du projet » (comportement sur appareil, TLS des serveurs) ; le test du lot contrôle les preuves de toutes les lignes, mention ou non.
- 2026-12-01 — **AUT-8 prouvé à l'exécution** (Codex ronde 1, C4) : test de session contre deux faux fournisseurs d'émetteurs différents, et, dans le volet réel, connexion, rotation et révocation contre un second royaume (`app2`, client `mobile2`) créé sur le fournisseur de développement par son API d'administration ; le code de l'application ne change pas.
- 2026-12-01 — **MOD-1 jusqu'au back** (Codex ronde 1, C1) : le volet réel ajoute `tasks` au back Go selon son README (mêmes étapes que le test du lot 3), puis au front selon le README Flutter, passe `make check` à la racine et crée, liste, modifie et supprime des tâches contre le back.

- 2026-12-02 — **Déconnexion toujours accessible** (Codex ronde 2, B1) : la déconnexion ne dépend plus du chargement du profil ; elle reste en bas de l'écran pendant le chargement et après une erreur.
- 2026-12-02 — **Pagination sans retour en arrière** (Codex ronde 2, B2) : une page demandée avant un rechargement (après un enregistrement ou une suppression) est ignorée à son arrivée.
- 2026-12-02 — **Retrait de l'exemple arrêté sur un échec du contrat** (Codex ronde 2, B3) : un échec de `yq` ou du remplacement de `openapi.yaml` arrête `make remove-example` avant toute suppression dans l'application.
- 2026-12-02 — **Manifeste Android fusionné contrôlé** (Codex ronde 2, C3 à C5) : `make build` passe `tool/check_manifest.dart` sur le manifeste de l'application construite, greffons compris (entrées ouvertes aux autres applications, permissions, sauvegarde) ; les règles d'extraction excluent aussi les domaines protégés par l'appareil (`device_*`).
- 2026-12-02 — **Référence de requête validée** (Codex ronde 2, C6) : un `X-Request-Id` reçu n'est gardé, affiché et journalisé que s'il en a la forme.
- 2026-12-02 — **Preuves MASVS délimitées** (Codex ronde 2, C2 à C8) : STORAGE-2, PLATFORM-1, CODE-3, CODE-4, PRIVACY-1 et PRIVACY-4 gardent leurs preuves et portent leur part « à la charge du projet » (bibliothèques natives et moteur pour CODE-3, données du contrat pour PRIVACY-1, vérifications sur appareil) ; iOS 15 annoncé, comme le projet Xcode, accord contrôlé par le test du lot.
- 2026-12-02 — **Vérification sur appareil laissée au projet** (Codex ronde 2, C1) : le poste du lot n'a ni Xcode, ni SDK Android, ni émulateur, et l'installer sort du périmètre permis ; la preuve d'AUT-5 fixée par le cahier (tests de session, scénario de bout en bout) est fournie, et le README liste ce qu'il faut vérifier à la première exécution sur un émulateur et un simulateur. Écarté : installer Xcode ou le SDK Android sur le poste du lot.

- 2026-12-02 — **Construction Android bornée dans l'image émulée** (volet réel, ronde 2) : un `flutter build` est resté bloqué 5 h 30 dans l'image linux/amd64 émulée par Rosetta (démon Gradle figé, tous ses fils en attente noyau `rt_mutex_schedule`, `aapt2` en attente sur son tube, 2,9 Go sur 7,6 Go, aucun processeur). Chaque passe est désormais bornée par `timeout` (`BUILD_TIMEOUT`, 40 min), qui arrête tout l'arbre de processus, et refaite une fois ; un second blocage échoue en le disant. Rien n'est assoupli : les deux constructions, leur comparaison, le manifeste et la taille restent exigés. Écarté : changer le moteur d'émulation de Docker Desktop (réglage du poste), ou une image arm64 (autre outillage, non éprouvé dans ce lot).

- 2026-12-02 — **Opérations de l'éditeur menées à terme** (Codex ronde 3, D1) : l'éditeur d'une note reste en vie jusqu'à la fin de son enregistrement ou de sa suppression ; quitter le formulaire ne prive plus la liste de son rechargement.
- 2026-12-02 — **Retrait de l'exemple vérifié sur ses marqueurs** (Codex ronde 3, D2) : marqueurs `example:begin` / `example:end` appariés dans l'ordre, et fichiers sans référence à l'exemple une fois les blocs retirés, avant toute modification.
- 2026-12-02 — **Ligne de note activable par les services d'accessibilité** (Codex ronde 3, C1) : la sémantique de la ligne porte l'action d'ouverture.
- 2026-12-02 — **Bibliothèques natives Android analysées** (Codex ronde 3, C2, SEC-6) : `make build` inventorie par Gradle les bibliothèques natives de l'application construite (`tool/android_dependencies.dart`) et les passe à `osv-scanner` (base Maven). Les pods iOS, dont le verrou n'existe qu'après `pod install` sous macOS avec Xcode, et le moteur Flutter restent à la charge du projet (MASVS-CODE-3).

- 2026-12-02 — **Session liée à son fournisseur** (Codex ronde 4, E1) : les jetons sont enregistrés avec leur émetteur et leur client ; au démarrage, une session d'un autre fournisseur ou sans fournisseur est purgée avant toute requête.
- 2026-12-02 — **Place du clavier** (Codex ronde 4, E2) : `AppPage` termine le corps au-dessus du clavier.
- 2026-12-02 — **Redirections Android exigées** (Codex ronde 4, C1) : `make dev` trouve `adb` et s'arrête si une redirection échoue.
- 2026-12-02 — **Lectures annulées à la sortie d'un écran** (Codex ronde 4, C4) : `RequestCancel` relie chaque lecture au cycle de vie de son fournisseur ; les enregistrements restent menés à terme (ronde 3, D1).
- 2026-12-02 — **Arrêt du lot sur des outils absents** (Codex rondes 2 à 4) : le parcours d'authentification natif sur émulateur et simulateur, et l'analyse des bibliothèques iOS, demandent un émulateur Android, Xcode et CocoaPods ou SwiftPM, absents du poste et interdits d'installation par la consigne du lot. Ces deux manques, classés majeurs par Codex, restent ouverts. Remplacée par la décision du mainteneur du 2026-12-02 ci-dessous.

- 2026-12-02 — **Parcours natif et bibliothèques iOS à la charge du projet** (demande du mainteneur, révision de l'opérateur du 02/12/2026) : le parcours d'authentification sur appareil (émulateur Android et simulateur iOS : connexion, retour dans l'application, redémarrage, déconnexion ; AUT-5, MNT-3) et l'analyse de sécurité des bibliothèques natives iOS (pods ou SwiftPM ; SEC-6) restent à la charge du projet qui adopte le socle. Motif : Xcode, CocoaPods ou SwiftPM et les émulateurs manquent au poste de construction. Le README de `apps/mobile` (section « À la charge du projet ») donne les outils, les étapes du parcours et l'inventaire des pods ou de SwiftPM ; `docs/security-baseline.md` (MASVS-AUTH-1, MASVS-CODE-3) y renvoie ; le cahier (§ 10) porte la révision.
- 2026-12-02 — **PR vers `main`** (décision du coordinateur) : les socles 01 à 09 sont fusionnés dans `main` par la PR #66 (v1.28.0) ; la PR du lot vise `main` au lieu de `claude/exciting-mayer-rfk4er`, devenue obsolète. Fusion à blanc de l'index sur `origin/main` sans conflit.

- 2026-12-03 — **Purge des jetons écrits trop tard** (Codex ronde 6) : une écriture des jetons refusée (délai dépassé) qui aboutit ensuite est purgée comme toute session : suppression, écrasement de secours si l'appareil refuse, purge signalée et relançable.
- 2026-12-03 — **Aucun renvoi après expiration** (Codex ronde 5) : une requête dont le délai est passé voit son échange annulé et n'est jamais renvoyée, même quand le renouvellement de session qu'elle attendait se termine plus tard ; la lecture du profil est annulée à la sortie de l'écran.
- 2026-12-03 — **Avis de sécurité du SDK Flutter contrôlés** (Codex rondes 5 et 6, C1, SEC-6) : `make audit` interroge OSV, qui reprend les avis GitHub, de toutes les façons dont il indexe le SDK figé par `.fvmrc` : paquet Pub `flutter`, étiquettes Git de `flutter/flutter` et `dart-lang/sdk`, révisions du framework, du moteur et de Dart (`tool/flutter_advisories.dart`) ; il échoue sur tout avis. Témoin réel : Dart 2.17.0 (Flutter 3.0.0) est refusé avec CVE-2022-3095 ; Flutter 3.50.1 n'a aucun avis. Une réponse d'OSV mal formée fait échouer le contrôle (Codex ronde 7). Correction de la ronde 5 : OSV publie bien des avis du SDK, par dépôt Git (CVE-2022-3095), et non comme paquet Pub. Écarté : demander au mainteneur d'étendre l'exemption au moteur.

## Comportement attendu

- Pile (§ 7) : Dart, organisation par feature, `go_router`, gestion d'état unique (Riverpod), `flutter_appauth`, `flutter_secure_storage`, client Dart généré depuis OpenAPI, tests de widgets.
- Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction.
- ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-flutter.md.
- ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imports qui échoue en CI.
- ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté.
- AUT-5 : la connexion se fait dans le navigateur du système en Authorization Code + PKCE ; les jetons sont dans le trousseau sécurisé ; le rafraîchissement est unique et partagé ; la déconnexion révoque et purge.
- AUT-8 : changer de fournisseur d'identité ne demande que de la configuration côté application (adresse de l'émetteur et identifiant de client public).
- SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle.
- SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-baseline.md`.
- MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page.
- REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés.
- REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf.
- MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée.
- MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple.
- PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence.
- EXP-2 : profils de construction `development`, `preview`, `production`, version d'exécution explicite et guide de publication sur les stores sont livrés.
- UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais.
- UX-2 : libellés, rôles et taille de cible sont corrects.
- PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l'analytique.
- QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front.
- QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI.
- QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go.

## Contrats

- Entrée : `apps/api/openapi.yaml` du lot 2, présent même avec `back_tech=none` (contrat seul, sans code back) ; sortie : `packages/api-client`, généré par `make gen-client`.
- Routes consommées : `GET /v1/me`, `DELETE /v1/me`, `GET` et `POST /v1/notes`, `GET`, `PATCH` et `DELETE /v1/notes/{id}`.
- Configuration : variables documentées dans `.env.example` (adresse de l'API, identifiants du client public), aucune valeur secrète.
- Erreurs : les erreurs `application/problem+json` du contrat sont traduites en états d'écran (erreur, droit manquant, session expirée).
- Cibles `make` utilisées : `dev`, `check`, `test`, `lint`, `build`, `gen-client`, `remove-example`.

## Validation

- Pile (§ 7) : `make check` sur un rendu neuf `front_tech=flutter`, `starter_code=true`, avec les versions figées.
- Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée.
- ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- ARC-2 : contrôle d'imports Dart qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière et vérifie qu'elle est détectée.
- ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable.
- ARC-4 : présence du module « notes » et de ses tests.
- AUT-5 : tests unitaires du module de session (rafraîchissement unique, purge à la déconnexion, stockage dans le trousseau) et scénario de bout en bout contre le fournisseur d'identité de développement.
- AUT-8 : test de configuration de la session avec deux émetteurs différents, sans changement de code.
- SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- SEC-6 : le contrôle de dépendances Dart du lot (outil justifié dans la fiche) rejoué en CI.
- SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu par Codex.
- MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf.
- REU-1 : test : chaque composant générique livré figure au registry.
- REU-2 : CI : régénération du client sans différence.
- MNT-1 : `make lint` sans avertissement (`dart format` et `flutter analyze` sans avertissement).
- MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20 % de dégradation.
- EXP-2 : présence des trois profils de construction, de la version explicite et du guide ; construction du paquet en CI.
- UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues.
- UX-2 : tests de widgets sur libellés sémantiques, rôles et taille de cible, et contrôle d'accessibilité de la plateforme.
- PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux.
- QLT-1 : exécution de `make check` sur un rendu neuf.
- QLT-2 : rapport de couverture avec seuil imposé en CI.
- QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué en CI du gabarit.

- Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts.
- `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert.

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Droits / accès

- Acteurs / rôles concernés : visiteur non connecté, utilisateur connecté.
- Permissions requises : la zone authentifiée exige une session valide ; la zone publique se limite à l'écran de connexion.
- Données visibles / modifiables : l'utilisateur voit et modifie ses propres notes et son profil ; les droits restent vérifiés par le back, le front ne s'y substitue jamais.
- Cas refusés : session absente ou expirée (retour à la connexion), `403` du back (écran de droit manquant).
- Réponse attendue en cas d'accès interdit : redirection vers la connexion sur `401`, écran explicite sur `403`, aucun détail interne affiché.

## Données

Aucune donnée persistée côté serveur dans ce lot : les jetons vivent dans le trousseau sécurisé de l'appareil et rien d'autre n'est stocké hors du cache de requêtes. Rien de personnel au-delà du minimum affiché (PRV-1) ; suppression de compte via `DELETE /v1/me`, état local purgé.

## UX

- Parcours utilisateur : connexion, liste des notes, création et modification par formulaire, profil, déconnexion, suppression de compte.
- États écran : chargement, vide, erreur, succès pour chaque écran (UX-1), thèmes clair et sombre.
- Copies / messages : français et anglais, messages d'erreur issus des codes énumérés du contrat, sans détail interne.
- Accessibilité : libellés sémantiques, rôles et taille de cible minimale sur mobile.

## Observabilité

- Logs : aucun journal ne contient de jeton ni de donnée personnelle (PRV-1) ; journalisation applicative limitée au nécessaire.
- Métriques : taille du paquet mesurée à chaque lot (PRF-4) et suivie par la CI.
- Alertes : sans objet dans le socle.
- Debug / support : l'identifiant de requête renvoyé par le back figure dans les erreurs affichées pour faciliter le support.

## Déploiement / rollback

- Feature flag : `starter_code` (lot 1) et `front_tech=flutter` ; rien n'est généré sans eux.
- Migration progressive : le code est livré une fois (D2) ; version mineure (D11).
- Plan de rollback : revert du commit ; les projets déjà générés ne sont pas affectés.
- Vérifications post-déploiement : `make check` et scénario de bout en bout sur un rendu neuf ; mise à jour d'un projet existant sans `.rej`.

## Risques

- Risques connus : une divergence entre la règle du preset et le code livré ; parade : principe 1 du cahier, corriger la règle dans le même lot si elle est inapplicable.
- Décisions ouvertes : outil exact du contrôle d'imports (ARC-2), de la mesure de paquet et du contrôle d'accessibilité, à justifier ici à l'implémentation.
- Points à revalider : seuil PRF-4 (hypothèse de départ à remplacer par la valeur mesurée) ; revue Codex centrée sécurité sur la session.

## Cross-refs

- `core/tech-flutter-preset` (lot 9) : preset `tech-flutter.md` et valeur `flutter` de `front_tech` que ce socle rend exécutables ; `core/tech-stack-presets` (lot 0) fournit `stack-auth.md`.
- `core/starter-go-api` : back avec lequel la paire est prouvée dans ce lot.
- `core/starter-api-contract` : fournit l'OpenAPI, la suite de conformité et le fournisseur d'identité de développement.
- `core/starter-proof-and-docs` : prouve les autres paires et consolide la traçabilité.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-07 — Test `tests/unit/test-starter-flutter-app.sh` : maintenance automatique de git désactivée pour ses commits, comme pour les socles .NET et Python ; elle recompactait les objets pendant le clonage de copier (échec « D2 : rendu en échec » dans la suite complète de la release v1.29.0 pour les trois socles React, Expo et Flutter ; plus aucun échec sur les relances après correctif).
- 2026-12-19 — Test `tests/unit/test-starter-flutter-app.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-flutter-app.sh` : déclaration étendue au module `cadre-agents` (registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.

## Suites possibles

- Parcours `integration_test` sur appareil (simulateur iOS, émulateur Android) en CI, quand un runner avec appareil existe.
- Schémas Xcode par profil (développement, préproduction) pour installer plusieurs profils côte à côte sur iOS.
- Image d'outillage arm64 dès que Google publie les outils Android pour Linux arm64.
