---
id: starter-expo-app
scope: core
title: Socle Expo branché sur le back
keywords:
  - socle front Expo avec connexion prête
  - application Expo iOS Android et web avec connexion prête
  - client d'API généré depuis OpenAPI
  - écrans connexion profil liste et formulaire de notes
  - make check sur un rendu neuf pour le front Expo
  - front branché sur le back Go
status: active
type: feature
description: "Socle front Expo livré dans apps/mobile : navigation, module de session, client généré, écrans de base, traduction et tests, branché sur le back Go."
depends_on:
  - core/starter-go-api
touches:
  - template/docs/design-system-registry.md.jinja
  - template/.ai/rules/tech-expo.md.jinja
  - "template/apps/{%*front_tech*==*?expo?*%}mobile{%*endif*%}/**"
  - tests/unit/test-starter-expo-app.sh
touches_shared:
  - tests/smoke-test.sh
  - template/packages/api-client/**
  - template/infra/idp/realm-app.json.jinja
  - template/docs/security-baseline.md.jinja
  - template/docs/starter.md.jinja
  - template/.ai/rules/stack-auth.md.jinja
  - template/.github/workflows/app-ci.yml
  - template/.github/dependabot.yml
  - .github/workflows/starters-matrix.yml
  - tests/unit/test-starter-engine.sh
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
  phase: review
  step: "socle Expo dans template/apps/{% if front_tech == 'expo' %}mobile{% endif %}, constats des rondes 6 à 12 de Codex corrigés et vérifiés ; preuves dans tests/unit/test-starter-expo-app.sh ; preuve de revue dans review/"
  blockers: []
  resume_hint: "Lot 06 du chantier socles-techniques : rondes Codex consignées au worklog ; PR 42 vers claude/exciting-mayer-rfk4er, jamais fusionnée par l'agent."
  updated: 2026-11-29
---

# Socle Expo branché sur le back

## Résumé

Ce lot livre le socle front Expo : un projet généré avec `front_tech=expo` et `starter_code=true` reçoit dans `apps/mobile` une application dont la connexion, la navigation, les écrans de notes, le thème, la traduction et les tests fonctionnent déjà contre le back Go du lot 3. Le client d'API est généré depuis l'OpenAPI, jamais écrit à la main.

## Objectif

Rendre le preset de règles tech-expo.md exécutable (règle = spécification, socle = implémentation de référence) et prouver la paire avec le back Go : le client généré passe un scénario complet de connexion, création, liste et déconnexion.

## Périmètre

### Inclus

- Pile imposée (§ 7) : Expo Router, `expo-auth-session`, `expo-secure-store`, TanStack Query, React Hook Form + Zod, Jest, profils EAS ; cible web par cookie.
- Contenu minimal d'un socle front (§ 7) : navigation avec zone publique et zone authentifiée, module de session, client d'API généré, thème, composants `ui/` de base inscrits au registry, écrans connexion, profil, liste et formulaire de notes, traduction, tests, configuration de construction.
- Exigences transverses applicables au front (§ 6) : ARC, AUT-5, AUT-6, AUT-8, SEC-5, SEC-6, SEC-8, MOD-1, REU-1, REU-2, MNT, PRF-4, EXP-2, UX, PRV-1, QLT.
- `README.md` du socle (MNT-3) et lignes du front dans `docs/security-baseline.md` (SEC-8).
- Paire avec le back Go (CTR-5).
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/apps/mobile/**`, `template/packages/api-client/**`, `template/docs/security-baseline.md.jinja`, `tests/unit/test-starter-expo-app.sh`, `template/Makefile`, `template/apps/api/openapi.yaml`, `template/infra/compose.yaml`, `tests/conformance/**`.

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

- 2026-11-26 — **Interface `react-native-reusables` (demande du mainteneur)** : les écrans et composants sont construits avec le portage communautaire de shadcn/ui pour React Native, sur NativeWind ; CLI 0.7.1, NativeWind 4.2.7 et Tailwind CSS 3.4.19 figés. La règle `tech-expo.md` l'impose et le cahier § 7 la cite. Dix composants copiés dans `ui/primitives/` ; modifiés ensuite : cibles tactiles portées à 44 points, jetons de couleur ajustés pour le contraste. Écarté : NativeWind 5, encore en version candidate.
- 2026-11-28 — **Expo SDK 58** (dépendances nouvelles, choix) : versions qu'`expo install` associe au SDK, figées sans intervalle ; `overrides` de `glob`, `minimatch` (avis de sécurité modérés) et `playwright-core` (même version que Playwright). Écarté : versions flottantes.
- 2026-11-28 — **Client généré = types du contrat (`openapi-typescript`) joués par `openapi-fetch`** : rien n'est écrit à la main, pas de code d'exécution généré à relire ; fichiers rendus seulement pour `front_tech=expo`. `check` régénère à l'écart et compare. Écarté : génération d'un SDK complet (`@hey-api/openapi-ts`, versions 0.x).
- 2026-11-28 — **Session par plateforme derrière une interface** (`lib/auth`) : `session.native.ts` (Authorization Code + PKCE par `expo-auth-session`, jetons dans le trousseau, `prompt=login` à chaque connexion) et `session.web.ts` (cookie du back, jeton CSRF en mémoire). Recherche de réutilisation : `features-search.sh` et `rg` sur session, client HTTP, rafraîchissement ; aucune capacité TypeScript existante dans le gabarit, les briques du back sont en Go. Décision : créer.
- 2026-11-29 — **Échec de rafraîchissement, règle `stack-auth.md` précisée** (décision de sécurité, Codex ronde 1) : un refus du fournisseur (`invalid_grant`, `invalid_client`, `unauthorized_client`) ou une réponse sans nouveau jeton de rafraîchissement purge et ramène à la connexion ; un fournisseur injoignable ou en erreur garde la session et l'écran propose de réessayer. La règle disait « échec ⇒ purge » sans distinguer ; elle est corrigée dans le même lot (principe 1 du cahier). Écarté : déconnecter à chaque coupure réseau.
- 2026-11-29 — **Requêtes retenues pendant la suppression du compte** : de `DELETE /v1/me` à la fin de la session, toute autre requête est refusée localement, car le back réenregistre un compte à toute requête d'une session vivante (décision du lot 05). Une déconnexion web que le back n'a pas faite est dite à l'utilisateur, qui reste connecté.
- 2026-11-28 — **Contrôles statiques par `scripts/check-architecture.mjs`** (ARC-2, ARC-3, PRF-4, UX-1, sécurité) : analyseur de TypeScript déjà présent, sans dépendance de plus. Écarté : `eslint-plugin-boundaries` (frontières seules).
- 2026-11-28 — **Accessibilité par axe dans un vrai navigateur** (UX-2), thèmes clair et sombre, tailles de cible mesurées, parcours au clavier (`e2e/web.spec.ts`) ; libellés et rôles par les tests de composants.
- 2026-11-28 — **Taille du paquet** (PRF-4) : `scripts/bundle-reference.json`, échec au-delà de +20 %. Export plateforme par plateforme : l'export groupé a donné des modules différents d'une exécution à l'autre (cause non établie). *(Précisé à la ronde 5 de Codex)* L'empreinte porte sur tous les octets : `scripts/build.mjs` relaie le compilateur Hermes sur un nom relatif (`REACT_NATIVE_OVERRIDE_HERMES_DIR`), car Expo lui donne un chemin temporaire aléatoire qu'il écrit dans le bytecode.
- 2026-11-28 — **Repli conteneurisé** (principe 5) : sans Node pris en charge par Expo (22.13, 24.3, 26), les cibles tournent dans une image Node figée ; `make e2e` demande un Node et un Chromium locaux.
- 2026-11-28 — **Structure du preset complétée** (principe 1) : `lib/config/`, `lib/i18n/`, `lib/testing/`, `scripts/`, `e2e/`, `features/<feature>/i18n.ts`, `components.json` ; schéma Zod requis dès qu'une feature valide une saisie.
- 2026-11-28 — **Royaume de développement en gabarit** : adresse de retour `com.example.<nom>://auth/callback` ajoutée pour Expo seulement, accordée à `app.config.ts`. Écarté : joker (interdit par `stack-auth.md`).
- 2026-11-28 — **Port web 3000** : adresse du front déjà déclarée par le moteur (`WEB_APP_URL`, CORS, royaume) ; `.env.example` n'est pas un gabarit (GEN-4).
- 2026-11-28 — **`make remove-example` d'un front seul** retire aussi `notes` de `apps/api/openapi.yaml`, qu'aucun back ne porte alors.
- 2026-11-28 — **https exigé** (MASVS-NETWORK-1 ; précisé à la ronde 2 de Codex) : http accepté en développement seulement (poste, émulateur, réseau local) ; une construction locale ne peut viser en http que le poste ; `preview` et `production` le refusent dès la construction.
- 2026-11-29 — **Session identifiée par une génération** (Codex ronde 2) : le client ne transmet, ne rejoue ni ne rend rien sous une autre session que celle qui a créé la requête ; aucun rafraîchissement ne commence après le début d'une déconnexion.
- 2026-11-29 — **Session native réécrite autour de trois règles** (Codex ronde 4) : la fin de session est locale et immédiate, puis l'appareil et le fournisseur sont sollicités ; un résultat tardif est révoqué, jamais gardé ; toute attente est bornée (trousseau 5 s, révocation 5 s, fournisseur 15 s, back web 10 s, requête 30 s). Écarté : corriger chaque chevauchement séparément, ce qui en rouvrait un autre à chaque ronde.
- 2026-11-29 — **Un cache par session, résultat de suppression inconnu** (Codex ronde 5) : le cache de requêtes est remplacé à chaque fin de session ; une suppression refusée (4xx) garde la session, tout autre échec la termine sans rien relire, car le compte est peut-être supprimé et le back le réenregistrerait.
- 2026-11-29 — **Fournisseur sans adresse de révocation refusé** sur mobile (Codex ronde 2) : la révocation est exigée par `stack-auth.md`. À vérifier au lot 11 pour chaque profil de D5, dont Supabase Auth.
- 2026-11-29 — **Mécanique du moteur éprouvée sur un bouchon du front livré** : comme pour le back (lot 05), `test-starter-engine.sh` remplace hors volet réel le `Makefile` du front et celui du client ; le vrai socle est éprouvé par `test-starter-expo-app.sh` et le job `expo-app` de la matrice.
- 2026-11-29 — **Provenance des composants** (Codex ronde 1) : `scripts/reusables.json` fige le dépôt amont, sa révision et l'empreinte de chaque composant ; `scripts/check-reusables.mjs`, dans `make lint`, refuse tout écart hors des adaptations listées. La bibliothèque ne publie pas de version de ses composants : la révision en tient lieu.
- 2026-11-29 — **Preuves natives bornées** (Codex ronde 1) : sans simulateur ni appareil sur le poste, les adaptateurs réels (`lib/native`, `lib/storage`) sont éprouvés à la frontière du module natif ; le référentiel de sécurité dit ce qui ne l'est pas.
- 2026-11-29 — **Session web rattachée au compte, plusieurs onglets** (Codex ronde 6, K1 ; cause commune traitée à la demande du mainteneur) : le cookie appartient au navigateur ; le compte lu dans `/auth/session` identifie la session, et tout changement de compte, quelle que soit la façon dont il est constaté (message d'un autre onglet par `BroadcastChannel`, sans donnée personnelle ; retour au premier plan ; jeton CSRF refusé ; `401`), termine la session en cours, donc son cache, et ouvre la nouvelle. Une requête de l'ancien compte n'est jamais rejouée. Écarté : corriger seulement le cas relevé (les rondes 2 à 6 ont montré qu'une correction ponctuelle faisait apparaître un voisin) ; stocker l'état de session dans le navigateur (`localStorage`, interdit par AUT-6).
- 2026-11-29 — **Signal reçu pendant une lecture de session** (Codex ronde 7, M1) : une lecture en cours quand un autre onglet parle, ou quand l'onglet revient au premier plan, restauration comprise, est refaite, car sa réponse peut décrire un compte qui n'est plus dans le cookie ; jamais pendant une suppression de compte.
- 2026-11-29 — **Identité incertaine après un signal : rien ne part, rien n'est remis** (Codex ronde 8, N1) : dès qu'un autre onglet parle ou que l'onglet revient au premier plan, le client attend la fin de la vérification du compte (`AuthTransport.settled`, bornée à 10 s) avant d'envoyer une requête et avant de remettre une réponse ; si le compte a changé, la génération aussi, et ni la requête ni la réponse de l'ancienne session ne passent. Écarté : terminer la session à chaque signal (le cache serait vidé sans changement de compte).
- 2026-11-30 — **Compte inconnu après une vérification en échec** (Codex ronde 9, P1) : si la relecture qui suit un signal échoue (réponse en erreur, panne réseau, délai de 10 s), le compte reste inconnu ; rien n'est envoyé ni remis, chaque requête retente la vérification (jamais pendant une suppression de compte) et échoue comme une panne réseau tant qu'elle échoue. Écarté : terminer la session à chaque panne passagère du back.
- 2026-11-30 — **Seule la lecture courante confirme le compte** (Codex ronde 12, S1 et S2 ; même cause que P1, Q1 et R1) : les lectures de session sont numérotées ; une lecture expirée (délai de 10 s) ou remplacée ne change plus rien à son retour ; la restauration et la relecture d'une déconnexion refusée passent par la lecture commune, une seule à la fois. Écarté : annuler la requête réseau (le back la servirait quand même).
- 2026-11-30 — **Toute relecture de session vaut vérification du compte** (Codex ronde 11, R1 ; même cause que P1 et Q1) : la relecture qui suit un `401` ou un jeton CSRF refusé passe par le même mécanisme que celle d'un signal : les autres requêtes l'attendent, son échec laisse le compte inconnu, la requête suivante la retente. Écarté : un traitement à part pour chaque déclencheur.
- 2026-11-30 — **Permissions contrôlées sur la configuration produite** (Codex ronde 11, R2 ; MASVS-PRIVACY-1) : `expo config --type introspect`, profil `production`, greffons appliqués ; Face ID non déclaré (`faceIDPermission: false`, aucune biométrie, MASVS-AUTH-2) ; `VIBRATE`, `READ_EXTERNAL_STORAGE` et `WRITE_EXTERNAL_STORAGE` retirées ; seule la description du client de développement reste, que son greffon retire des constructions de publication.
- 2026-11-30 — **Signal gardé pendant une suppression de compte** (Codex ronde 10, Q1) : un signal reçu pendant la suppression, ou pendant une lecture qu'elle attend, rend le compte inconnu sans relire la session ; la première requête après la réouverture vérifie le compte avant tout envoi ou remise. Écarté : relire la session pendant la suppression (le back réenregistrerait le compte).
- 2026-11-30 — **Versions exactes dans le guide** (Codex ronde 10, Q2) : `npx expo install expo-updates@58.0.23` (version associée au SDK 58 par `bundledNativeModules.json`) ; le test du lot refuse toute commande `expo install` sans version exacte, en français et en anglais.
- 2026-11-30 — **Lignes de notes par la primitive `Button`** (Codex ronde 9, P2) : plus de `Pressable` construit à côté de la bibliothèque ; le contrôle des composants natifs concurrents inclut `Pressable` et `TouchableHighlight`.
- 2026-11-30 — **Chargement des écrans à la demande prouvé par route** (Codex ronde 9, P3) : `scripts/bundle-size.mjs` exige pour chaque route un fichier web à son nom contenant du code ; témoins : fichiers vides, écran regroupé dans le paquet initial.
- 2026-11-30 — **Web V9.1.1 au tableau web** (Codex ronde 9, P4) : TLS de toute connexion du client, prouvé par les tests de configuration ; 23 exigences web.
- 2026-11-29 — **Ajout d'une primitive prouvé jusqu'à la compilation** (Codex ronde 8, N2) : après `--add`, installer à version exacte les dépendances indiquées puis `make lint` ; le test du lot constate `make lint` rouge sans elles (`TS2307`) et vert avec elles.
- 2026-11-29 — **`openapi-fetch` limité à `lib/api` et `lib/auth`** (Codex ronde 7, M2) : une route ou une feature qui construirait son propre client contournerait la session ; le contrôle d'architecture le refuse.
- 2026-11-29 — **Référence de support sur toute erreur d'enregistrement ou de suppression** (Codex ronde 7, M3) : l'identifiant de requête du serveur s'affiche sous le message, comme pour les erreurs de chargement.
- 2026-11-29 — **Une opération à la fois sur une note** (Codex ronde 6, K2) : pendant un enregistrement ou une suppression, les deux actions sont désactivées et les champs ne sont plus modifiables, pour que rien de ce qui est tapé ne se perde. Écarté : file d'attente des opérations.
- 2026-11-29 — **Adresses annoncées par le fournisseur d'identité soumises à la règle https** (Codex ronde 6, L1 ; MASVS-NETWORK-1) : `discover()` applique aux adresses d'autorisation, de jeton et de révocation la règle de la configuration ; sinon, la connexion échoue (`insecure_endpoint`) sans ouvrir le navigateur.
- 2026-11-29 — **Preuve du référentiel = test ou contrôle nommé** (Codex ronde 6, L2) : un fichier seul n'est accepté que pour les contrôles qui échouent d'eux-mêmes sur la faute (`check-architecture.mjs`, `check-reusables.mjs`, `eslint.config.js`), chacun éprouvé par un témoin. MASVS-PRIVACY-1 est prouvé par un test de `app.config` (aucune permission, aucun greffon qui en ajoute) ; Web V1.14.6 par une règle d'architecture contre `object`, `embed`, `applet`, `iframe`, `frame` et par une assertion du parcours web.
- 2026-11-29 — **Seuil de couverture par dossier** (Codex ronde 6, L3 ; QLT-2) : 80 % des lignes de `features/` et de `lib/auth/`, chacun à part, en plus du total ; des témoins plantent de la logique non couverte dans chacun.

## Comportement attendu

- Pile (§ 7) : Expo Router, `expo-auth-session`, `expo-secure-store`, TanStack Query, React Hook Form + Zod, Jest, profils EAS ; cible web par cookie.
- Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction.
- ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-expo.md.
- ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imports qui échoue en CI.
- ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté.
- AUT-5 : la connexion se fait dans le navigateur du système en Authorization Code + PKCE ; les jetons sont dans le trousseau sécurisé ; le rafraîchissement est unique et partagé ; la déconnexion révoque et purge.
- AUT-6 : sur la cible web, aucune donnée de session n'est accessible au JavaScript ; la session passe par le cookie `HttpOnly; Secure; SameSite` porté par le back, avec une implémentation de session par plateforme.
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
- UX-2 : libellés, rôles et taille de cible sont corrects, la navigation au clavier fonctionne sur la cible web.
- PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l'analytique.
- QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front.
- QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI.
- QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go.

## Contrats

- Entrée : `apps/api/openapi.yaml` du lot 2, présent même avec `back_tech=none` (contrat seul, sans code back) ; sortie : `packages/api-client`, généré par `make gen-client`.
- Routes consommées : `GET /v1/me`, `DELETE /v1/me`, `GET` et `POST /v1/notes`, `GET`, `PATCH` et `DELETE /v1/notes/{id}` et, pour la cible web, `GET /auth/login`, `GET /auth/callback`, `POST /auth/logout`, `GET /auth/session`.
- Configuration : variables documentées dans `.env.example` (adresse de l'API, identifiants du client public), aucune valeur secrète.
- Erreurs : les erreurs `application/problem+json` du contrat sont traduites en états d'écran (erreur, droit manquant, session expirée).
- Cibles `make` utilisées : `dev`, `check`, `test`, `lint`, `build`, `gen-client`, `remove-example`.

## Validation

- Pile (§ 7) : `make check` sur un rendu neuf `front_tech=expo`, `starter_code=true`, avec les versions figées.
- Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée.
- ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- ARC-2 : contrôle d'imports TypeScript qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière et vérifie qu'elle est détectée.
- ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable.
- ARC-4 : présence du module « notes » et de ses tests.
- AUT-5 : tests unitaires du module de session (rafraîchissement unique, purge à la déconnexion, stockage dans le trousseau) et scénario de bout en bout contre le fournisseur d'identité de développement.
- AUT-6 : test de la cible web : aucun jeton dans le stockage du navigateur ni dans le JavaScript, en-tête CSRF envoyé sur les requêtes modifiantes, scénario contre la conformité « web » du lot 2.
- AUT-8 : test de configuration de la session avec deux émetteurs différents, sans changement de code.
- SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- SEC-6 : `npm audit` rejoué en CI.
- SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; une preuve est un test ou une cible nommés, sauf les contrôles qui échouent d'eux-mêmes ; relu par Codex.
- MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf.
- REU-1 : test : chaque composant générique livré figure au registry.
- REU-2 : CI : régénération du client sans différence.
- MNT-1 : `make lint` sans avertissement (formatage, analyse statique et typage strict TypeScript).
- MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20 % de dégradation.
- EXP-2 : présence des trois profils EAS, de la version d'exécution et du guide ; export du paquet en CI.
- UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues.
- UX-2 : contrôle d'accessibilité automatisé et tests de composants sur libellés, rôles et taille de cible ; navigation clavier testée sur la cible web.
- PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux.
- QLT-1 : exécution de `make check` sur un rendu neuf.
- QLT-2 : rapport de couverture avec seuil imposé en CI : 80 % des lignes de `features/` et de `lib/auth/`, chacun à part, et du total ; témoins de logique non couverte.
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

Aucune donnée persistée côté serveur dans ce lot : les jetons mobiles vivent dans le trousseau sécurisé de l'appareil et rien d'autre n'est stocké hors du cache de requêtes. Rien de personnel au-delà du minimum affiché (PRV-1) ; suppression de compte via `DELETE /v1/me`, état local purgé.

## UX

- Parcours utilisateur : connexion, liste des notes, création et modification par formulaire, profil, déconnexion, suppression de compte.
- États écran : chargement, vide, erreur, succès pour chaque écran (UX-1), thèmes clair et sombre.
- Copies / messages : français et anglais, messages d'erreur issus des codes énumérés du contrat, sans détail interne.
- Accessibilité : libellés, rôles, taille de cible sur mobile ; navigation au clavier sur la cible web.

## Observabilité

- Logs : aucun journal ne contient de jeton ni de donnée personnelle (PRV-1) ; journalisation applicative limitée au nécessaire.
- Métriques : taille du paquet mesurée à chaque lot (PRF-4) et suivie par la CI.
- Alertes : sans objet dans le socle.
- Debug / support : l'identifiant de requête renvoyé par le back figure dans les erreurs affichées pour faciliter le support.

## Déploiement / rollback

- Feature flag : `starter_code` (lot 1) et `front_tech=expo` ; rien n'est généré sans eux.
- Migration progressive : le code est livré une fois (D2) ; version mineure (D11).
- Plan de rollback : revert du commit ; les projets déjà générés ne sont pas affectés.
- Vérifications post-déploiement : `make check` et scénario de bout en bout sur un rendu neuf ; mise à jour d'un projet existant sans `.rej`.

## Risques

- Risques connus : une divergence entre la règle du preset et le code livré ; parade : principe 1 du cahier, corriger la règle dans le même lot si elle est inapplicable.
- Décisions ouvertes : aucune ; les outils sont justifiés dans « Décisions ».
- Points à revalider : parcours natif sur appareil ou simulateur (absents du poste du lot : le module de session est éprouvé contre Keycloak avec un navigateur et un trousseau simulés) ; publication sur les stores.

## Cross-refs

- `core/tech-stack-presets` (lot 0) : preset `tech-expo.md` et protocole `stack-auth.md` que ce socle rend exécutables.
- `core/starter-go-api` : back avec lequel la paire est prouvée dans ce lot.
- `core/starter-api-contract` : fournit l'OpenAPI, la suite de conformité et le fournisseur d'identité de développement.
- `core/starter-proof-and-docs` : prouve les autres paires et consolide la traçabilité.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-11-29 — Socle livré et prouvé : décisions ci-dessus, traçabilité et écarts au worklog.
- 2026-11-29 — Lot inscrit « non abouti » après six rondes Codex ; le mainteneur demande la correction des cinq constats ouverts (« Oui, corriger le lot 06 ») : corrections K1, K2, L1, L2 et L3 sur la branche, hors de l'option de chantier.
- 2026-12-07 — Test `tests/unit/test-starter-expo-app.sh` : maintenance automatique de git désactivée pour ses commits, comme pour les socles .NET et Python ; elle recompactait les objets pendant le clonage de copier (échec « D2 : rendu en échec » dans la suite complète de la release v1.29.0 pour les trois socles React, Expo et Flutter ; plus aucun échec sur les relances après correctif).
- 2026-12-08 — `overrides.minimatch` 11.0.9 → 11.0.11 (avis GHSA-3924-r96c-gp9w) et `cross-spawn` 7.0.6 → 7.1.2 dans `package-lock.json` (avis critiques ; intervalles `^7.0.x` des dépendants respectés) : `npm audit` revient à 0 vulnérabilité. Mise à jour limitée à ces entrées, sans `npm audit fix` qui proposait de changer de version majeure de jest.
- 2026-12-19 — Test `tests/unit/test-starter-expo-app.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-expo-app.sh` : déclaration étendue au module `cadre-agents` (registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-25 — Avis de sécurité sur `css-what`, `domutils` et `parse5` (10 alertes, dont 7 élevées, dans `npm audit`) : `overrides` ajoutés pour `css-select` 7.0.0, `css-what` 8.1.0, `domutils` 4.1.2 et `parse5` 8.1.1 ; dans le verrou, seules changent les versions de ces paquets et de leurs dépendances ; `npm audit` revient à 0. Aucune version corrigée n'existe dans les intervalles demandés par `react-native-svg` (les trois premiers) ni par `jsdom` (`parse5`). `css-select` et ses dépendances ne sont livrés qu'en modules ES : `jest.config.js` les compile, sans quoi un test qui importe `react-native-svg/css` échoue ; `lib/testing/svgCss.test.tsx` le vérifie.
- 2026-12-30 — `overrides.minimatch` 11.0.11 → 11.0.31 (avis GHSA-p9q2-3w37-w9wr), avec les deux dépendances que la nouvelle version exige plus récentes (`brace-expansion` 5.1.0 → 5.1.6, `@isaacs/nonrecursive-glob-match` 1.1.0 → 1.1.14), et `ua-parser-js` 1.0.41 → 1.0.42 (avis GHSA-xmcr-vgrj-vxj8 ; intervalle `^1.0.35` du dépendant respecté) dans `package-lock.json` : `npm audit` revient à 0 vulnérabilité. Mise à jour limitée à ces quatre entrées : npm réécrivait 89 autres entrées (drapeaux `peer` et `dev`). `npm audit fix` seul ne répare pas un projet déjà généré, parce que la version de `minimatch` y est imposée : il faut d'abord relever `overrides.minimatch`. Essai : rendu neuf, `npm ci` et `npm run audit` (front et client d'API) verts ; `make check` complet laissé aux contrôles GitHub.
