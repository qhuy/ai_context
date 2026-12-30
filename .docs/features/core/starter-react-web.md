---
id: starter-react-web
scope: core
title: Socle React/Next branché sur le back
keywords:
  - socle front React/Next avec connexion prête
  - application web Next.js avec session par cookie
  - client d'API généré depuis OpenAPI
  - écrans connexion profil liste et formulaire de notes
  - make check sur un rendu neuf pour le front React/Next
  - front branché sur le back Go
status: active
type: feature
description: "Socle front React/Next livré dans apps/web : navigation, module de session, client généré, écrans de base, traduction et tests, branché sur le back Go."
depends_on:
  - core/starter-go-api
touches:
  - template/docs/design-system-registry.md.jinja
  - template/.ai/rules/tech-react.md.jinja
  - "template/apps/{%*front_tech*==*?react?*%}web{%*endif*%}/**"
  - tests/unit/test-starter-react-web.sh
touches_shared:
  - tests/smoke-test.sh
  - template/packages/api-client/**
  - template/docs/security-baseline.md.jinja
  - template/docs/starter.md.jinja
  - template/.ai/rules/front.md.jinja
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
  step: "socle React/Next dans template/apps/{% if front_tech == 'react' %}web{% endif %}, shadcn/ui imposé (révision de l'opérateur) ; preuves dans tests/unit/test-starter-react-web.sh ; revue Codex en cours"
  blockers: []
  resume_hint: "Lot 08 du chantier socles-techniques : rondes Codex consignées au worklog ; PR vers claude/exciting-mayer-rfk4er, jamais fusionnée par l'agent."
  updated: 2026-11-30
---

# Socle React/Next branché sur le back

## Résumé

Ce lot livre le socle front React/Next : un projet généré avec `front_tech=react` et `starter_code=true` reçoit dans `apps/web` une application dont la connexion, la navigation, les écrans de notes, le thème, la traduction et les tests fonctionnent déjà contre le back Go du lot 3. Le client d'API est généré depuis l'OpenAPI, jamais écrit à la main.

## Objectif

Rendre le preset de règles tech-react.md exécutable (règle = spécification, socle = implémentation de référence) et prouver la paire avec le back Go : le client généré passe un scénario complet de connexion, création, liste et déconnexion.

## Périmètre

### Inclus

- Pile imposée (§ 7) : Next.js App Router, session par cookie portée par le back, TanStack Query, interface `shadcn/ui` officiel (outil `shadcn`) sur Tailwind, version stable figée (révision du mainteneur du 26/11/2026), Vitest, Playwright.
- Contenu minimal d'un socle front (§ 7) : navigation avec zone publique et zone authentifiée, module de session, client d'API généré, thème, composants `ui/` de base inscrits au registry, écrans connexion, profil, liste et formulaire de notes, traduction, tests, configuration de construction.
- Exigences transverses applicables au front (§ 6) : ARC, AUT-6, SEC-5, SEC-6, SEC-8, MOD-1, REU-1, REU-2, MNT, PRF-4, UX, PRV-1, QLT.
- `README.md` du socle (MNT-3) et lignes du front dans `docs/security-baseline.md` (SEC-8).
- Paire avec le back Go (CTR-5).
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/apps/web/**`, `template/packages/api-client/**`, `template/docs/security-baseline.md.jinja`, `tests/unit/test-starter-react-web.sh`, `template/Makefile`, `template/apps/api/openapi.yaml`, `template/infra/compose.yaml`, `tests/conformance/**`.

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

- 2026-11-26 — **Interface `shadcn/ui` officiel (révision de l'opérateur, demande du mainteneur)** : écrans et composants construits avec `shadcn/ui`, outil `shadcn` 4.23.1 (version stable courante) figé dans `package.json`, préréglage `radix-nova` (fondé sur Radix), sur Tailwind CSS 4.3.5. La règle `tech-react.md` l'impose au lieu de « shadcn/ui ou Radix », le cahier § 7 et cette fiche le citent. Huit composants dans `ui/primitives/` (alert, button, card, input, label, separator, skeleton, textarea) ; modifiés ensuite : cibles portées à 44 pixels (bouton, champ). Écarté : préréglage par défaut `base-nova` (Base UI), la règle désignant Radix.
- 2026-11-30 — **Next.js 16.4.6 en export statique** (`output: 'export'`, `trailingSlash`) : des fichiers servis par tout hébergement statique, sans serveur Node ni code serveur qui verrait une session ; la session reste le cookie du back. Une note s'édite à `/notes/edit/?id=` (l'export n'a pas de page par note). Pages en composants serveur sauf celles qui lisent l'adresse ou naviguent ; `use client` sur les composants de feature. Écarté : serveur Next (`next start`), qui demande un hébergement Node et ouvre la question d'une session côté serveur.
- 2026-11-30 — **Versions figées** (dépendances nouvelles, choix) : Next 16.4.6, React 19.3.1, TanStack Query 5.108.4 et Virtual 3.14.31, Vitest 5.1.2, jsdom 31.0.1 ; TypeScript 6.0.3 et ESLint 9.39.5, ceux du socle Expo et celui que `create-next-app` 16.4.6 fige lui-même (ESLint 9, `eslint-plugin-react` n'acceptant pas ESLint 10) ; Playwright 1.59.1, celui du socle Expo (un seul navigateur pour la CI du chantier), `playwright-core` aligné par `overrides`. Plage de Node déclarée : 22.22, 24.15 ou 26 et plus (exigence de jsdom 31) ; sinon l'image Node 26 figée.
- 2026-11-30 — **Client généré partagé avec Expo** : les fichiers TypeScript de `packages/api-client` sont rendus pour `front_tech` `expo` ou `react` (noms conditionnels élargis) ; même génération (`openapi-typescript`) et même contrôle de dérive.
- 2026-11-30 — **Session web reprise du socle Expo** (recherche de réutilisation : `features-search.sh` et `rg` sur session, client HTTP, CSRF) : `lib/auth/session.ts`, `lib/api/client.ts`, `lib/api/SessionCache.tsx` et leurs tests reprennent `session.web.ts` du lot 06, éprouvé par ses rondes Codex (compte vérifié entre onglets, génération de session, requêtes retenues pendant la suppression du compte). Copie et non partage : un projet généré n'a qu'un front, les deux socles ne coexistent jamais ; la racine canonique du projet web est `apps/web/lib`. Écarté : un gabarit Jinja commun, interdit par GEN-4 pour du code.
- 2026-11-30 — **Provenance des composants par l'outil figé** : le registre de shadcn/ui n'est pas versionné ; `scripts/shadcn.json` garde l'empreinte de ce qu'écrit l'outil 4.23.1 à la date d'enregistrement, et `scripts/check-shadcn.mjs`, dans `make lint`, refuse tout écart hors des adaptations listées ; `--upstream` dit si le registre a changé depuis, `--add` ajoute un composant sans laisser l'outil installer une dépendance à version flottante. Écarté : la révision git du dépôt shadcn, qui ne publie pas le style `radix-nova`.
- 2026-11-30 — **Politique de sécurité du contenu posée par la construction** (règle `tech-react.md`, ASVS V14.4.3) : `scripts/csp.mjs` ajoute à chaque page une balise meta qui n'autorise que les fichiers de l'application, ses scripts en ligne par leur empreinte SHA-256, et des requêtes vers l'application et le back ; `make build` vérifie chaque page. `frame-ancestors`, `Referrer-Policy` par en-tête et le cache restent à l'hébergement. Écarté : laisser toute la politique à l'hébergement (choix du socle Expo), alors que la règle demande une CSP définie.
- 2026-11-30 — **Thème par le système, sans script ni police téléchargée** : jetons clair et sombre sous `prefers-color-scheme` dans `theme/global.css`, seule feuille de style ; jeton `--destructive` clair assombri pour le contraste (axe) ; police du système au lieu de `next/font/google`, qui téléchargerait une police à la construction.
- 2026-11-30 — **Choix du runtime inscrit dans `front.md`** : la règle demande au projet de trancher le mode de rendu et l'URL de production dans `.ai/rules/front.md` ; avec le code de départ React, sa section « Code de départ » porte ce choix (export statique, URL de production = `WEB_APP_URL` du back).
- 2026-11-30 — **Règle `tech-react.md` précisée** (principe 1) : structure exacte du socle (`app/providers.tsx`, `lib/api`, `lib/auth`, `lib/config`, `lib/i18n`, `lib/testing`, `theme/`, `scripts/`, `e2e/`), mode de rendu du code de départ, clés i18n par espace de noms de feature, Storybook facultatif, CSP par page en export statique. Le socle suit les autres règles : clés de requête `[chemin HTTP, paramètres]`, clés de traduction complètes (contrôle d'architecture), `use client` au plus bas.
- 2026-11-30 — **Contrôles statiques par `scripts/check-architecture.mjs`** (ARC-2, ARC-3, PRF-4, UX-1, sécurité), repris du socle Expo et adaptés au web : point d'entrée unique, Radix dans `ui/primitives` seulement, bibliothèques lourdes par `ui/adapters`, `<img>` et image sans dimensions, liste de données non virtualisée, couleur de palette Tailwind, `document.cookie`, variables `NEXT_PUBLIC_`, `process.env` hors `lib/config`, lien `_blank` sans `rel`, clé de traduction concaténée. Accessibilité : axe dans Playwright en thèmes clair et sombre, `jsx-a11y` d'ESLint.
- 2026-11-30 — **Liste virtualisée dans une zone qui défile** (`@tanstack/react-virtual`, lignes mesurées, `aria-setsize` et `aria-posinset`) ; l'environnement de test simule les hauteurs que jsdom ne calcule pas.
- 2026-11-30 — **Dependabot** : une seule entrée npm, partagée avec le socle Expo (GEN-4 interdit un gabarit) ; groupe `next` (montées majeures exclues) et groupe `shadcn-ui`. Les montées mineures de React n'y sont proposées qu'en correctif, règle déjà posée pour le SDK Expo.
- 2026-11-30 — **Saisie gardée face à une version plus récente** (Codex ronde 1, A1/C1) : le formulaire d'une note suit la version qui l'a rempli ; une version lue ensuite est annoncée, jamais appliquée sur le brouillon, et se charge sur demande. Écarté : verrou optimiste (le contrat n'a pas d'`If-Match`).
- 2026-11-30 — **Session illisible ≠ déconnexion** (Codex ronde 1, C8) : un échec de la première lecture de `/auth/session` donne le statut `unavailable` et un écran avec nouvel essai. Écarté : renvoyer à la connexion, qui ferait croire à une session fermée.
- 2026-11-30 — **Variables publiques transmises au conteneur, prévisualisation sans reconstruction** (Codex ronde 1, A2, A3) : `PUBLIC_BASE_URL` et `WEB_APP_URL` de l'environnement l'emportent sur `.env` dans le conteneur Node comme sur le poste ; `make preview` sert `out/` tel quel.
- 2026-11-30 — **Node local : la plage exacte de `engines.node`** (Codex ronde 2) : `scripts/node-supported.mjs`, sans dépendance, applique au `Makefile` la plage de `package.json` (22.22.2, 24.15 ou 26 et plus) ; hors plage, l'image Node figée.
- 2026-11-30 — **Instabilité héritée des clones de copier** : sous la charge de la suite complète, un clone local de copier échoue parfois (`fatal: failed to copy file to …/copier._vcs.clone.*/.git/objects/…`) dans un test de socle pris au hasard, sur la branche comme sur la base (`test-starter-dotnet-api` rouge sur la base au même endroit) ; chaque test passe seul et une suite complète du lot a été entièrement verte. Cause établie le 2026-12-01 (reproduction hors des tests, détail au worklog) : juste après un commit, la maintenance automatique de git empaquette en arrière-plan les objets non empaquetés hérités du stock partagé, pendant que le clone local de copier les copie un par un. La suite de livraison a tourné avec `maintenance.auto=false` et `gc.auto=0` passés par variables d'environnement (119 sur 119, `BASELINE: ok`) ; aucun test ni réglage du dépôt modifié. Écarté : modifier les tests des autres socles, hors du périmètre du lot ; signalé pour correction.
- 2026-11-30 — **Point d'entrée unique vérifié par identité** (Codex rondes 1 à 3, C4) : après plusieurs contournements par nom (chemin `@/…/../`, alias, espace de noms, crochets, réexportation), le contrôle d'architecture résout chaque référence par le vérificateur TypeScript jusqu'à sa déclaration. Écarté : continuer à énumérer les formes syntaxiques, ce qui laissait toujours une nouvelle forme passer.
- 2026-11-30 — **Nettoyage des tests sans suppression Docker** (consigne du chantier) : `tests/unit/test-starter-react-web.sh` arrête ce qu'il démarre (`docker stop` de ses conteneurs lancés avec `--rm`, `docker compose down`) et ne supprime ni conteneur, ni volume, ni image.

## Comportement attendu

- Pile (§ 7) : Next.js App Router, session par cookie portée par le back, TanStack Query, interface `shadcn/ui` officiel (outil `shadcn`) sur Tailwind, version stable figée, Vitest, Playwright.
- Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction.
- ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-react.md.
- ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imports qui échoue en CI.
- ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté.
- AUT-6 : aucune donnée de session n'est accessible au JavaScript ; le back porte la session par cookie `HttpOnly; Secure; SameSite` avec protection CSRF, et le front passe par `GET /auth/login`, `GET /auth/callback`, `POST /auth/logout`, `GET /auth/session`.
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
- Configuration de construction (§ 7) : la construction de production du web est reproductible et ses variables sont documentées dans `.env.example`.
- UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais.
- UX-2 : libellés, rôles et taille de cible sont corrects, la navigation au clavier fonctionne.
- PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l'analytique.
- QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front.
- QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI.
- QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go.

## Contrats

- Entrée : `apps/api/openapi.yaml` du lot 2, présent même avec `back_tech=none` (contrat seul, sans code back) ; sortie : `packages/api-client`, généré par `make gen-client`.
- Routes consommées : `GET /v1/me`, `DELETE /v1/me`, `GET` et `POST /v1/notes`, `GET`, `PATCH` et `DELETE /v1/notes/{id}`, ainsi que `GET /auth/login`, `GET /auth/callback`, `POST /auth/logout`, `GET /auth/session`.
- Configuration : variables documentées dans `.env.example` (adresse de l'API, identifiants du client public), aucune valeur secrète.
- Erreurs : les erreurs `application/problem+json` du contrat sont traduites en états d'écran (erreur, droit manquant, session expirée).
- Cibles `make` utilisées : `dev`, `check`, `test`, `lint`, `build`, `gen-client`, `remove-example`.

## Validation

- Pile (§ 7) : `make check` sur un rendu neuf `front_tech=react`, `starter_code=true`, avec les versions figées ; composants de `ui/primitives` issus de l'outil `shadcn` figé, provenance contrôlée par `make lint`.
- Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée.
- ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- ARC-2 : contrôle d'imports TypeScript qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière et vérifie qu'elle est détectée.
- ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable.
- ARC-4 : présence du module « notes » et de ses tests.
- AUT-6 : test Playwright : le cookie de session n'est pas lisible par le script de la page, une requête modifiante sans jeton CSRF est refusée, connexion et déconnexion complètes ; rejoue la conformité « web » du lot 2.
- SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- SEC-6 : `npm audit` rejoué en CI.
- SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu par Codex.
- MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf.
- REU-1 : test : chaque composant générique livré figure au registry.
- REU-2 : CI : régénération du client sans différence.
- MNT-1 : `make lint` sans avertissement (formatage, analyse statique et typage strict TypeScript).
- MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20 % de dégradation.
- Configuration de construction (§ 7) : construction de production en CI, deux fois de suite, sortie identique en structure.
- UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues.
- UX-2 : contrôle d'accessibilité automatisé dans Playwright et tests de composants sur libellés, rôles, taille de cible et navigation clavier.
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

Aucune donnée persistée côté serveur dans ce lot : aucun jeton n'est stocké côté navigateur, la session est un cookie `HttpOnly` du back. Rien de personnel au-delà du minimum affiché (PRV-1) ; suppression de compte via `DELETE /v1/me`, état local purgé.

## UX

- Parcours utilisateur : connexion, liste des notes, création et modification par formulaire, profil, déconnexion, suppression de compte.
- États écran : chargement, vide, erreur, succès pour chaque écran (UX-1), thèmes clair et sombre.
- Copies / messages : français et anglais, messages d'erreur issus des codes énumérés du contrat, sans détail interne.
- Accessibilité : libellés, rôles, taille de cible et navigation au clavier sur toutes les pages.

## Observabilité

- Logs : aucun journal ne contient de jeton ni de donnée personnelle (PRV-1) ; journalisation applicative limitée au nécessaire.
- Métriques : taille du paquet mesurée à chaque lot (PRF-4) et suivie par la CI.
- Alertes : sans objet dans le socle.
- Debug / support : l'identifiant de requête renvoyé par le back figure dans les erreurs affichées pour faciliter le support.

## Déploiement / rollback

- Feature flag : `starter_code` (lot 1) et `front_tech=react` ; rien n'est généré sans eux.
- Migration progressive : le code est livré une fois (D2) ; version mineure (D11).
- Plan de rollback : revert du commit ; les projets déjà générés ne sont pas affectés.
- Vérifications post-déploiement : `make check` et scénario de bout en bout sur un rendu neuf ; mise à jour d'un projet existant sans `.rej`.

## Risques

- Risques connus : une divergence entre la règle du preset et le code livré ; parade : principe 1 du cahier, corriger la règle dans le même lot si elle est inapplicable.
- Décisions ouvertes : aucune ; les outils sont justifiés dans « Décisions ».
- Points à revalider : en-têtes de l'hébergement (`frame-ancestors`, `Referrer-Policy`, cache) à la charge du projet ; registre shadcn/ui non versionné (empreintes de référence datées, `--upstream` pour constater un écart) ; montées mineures de React proposées en correctif seulement par Dependabot (entrée npm partagée avec le socle Expo).

## Cross-refs

- `core/tech-stack-presets` (lot 0) : preset `tech-react.md` et protocole `stack-auth.md` que ce socle rend exécutables.
- `core/starter-go-api` : back avec lequel la paire est prouvée dans ce lot.
- `core/starter-api-contract` : fournit l'OpenAPI, la suite de conformité et le fournisseur d'identité de développement.
- `core/starter-proof-and-docs` : prouve les autres paires et consolide la traçabilité.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-11-30 — Socle livré et prouvé (lot 08 du chantier) : décisions ci-dessus, traçabilité et rondes Codex au worklog.
- 2026-12-07 — Test `tests/unit/test-starter-react-web.sh` : maintenance automatique de git désactivée pour ses commits, comme pour les socles .NET et Python ; elle recompactait les objets pendant le clonage de copier (échec « D2 : rendu en échec » dans la suite complète de la release v1.29.0 pour les trois socles React, Expo et Flutter ; plus aucun échec sur les relances après correctif).
- 2026-12-08 — `minimatch` 11.0.9 → 11.0.11 dans `package-lock.json` (deux entrées imbriquées sous `@ts-morph/common` et `@typescript-eslint/typescript-estree`) : avis GHSA-3924-r96c-gp9w publié après le gel de v1.29.0, qui rendait `make audit` rouge sur un rendu neuf (détecté par `test-starter-api-contract.sh`). Mise à jour limitée à ces entrées, sans `npm audit fix` qui retirait aussi des paquets sans rapport.
- 2026-12-19 — Test `tests/unit/test-starter-react-web.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-react-web.sh` : déclaration étendue au module `cadre-agents` (registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-30 — `minimatch` 11.0.11 → 11.0.31 dans `package-lock.json` (deux entrées imbriquées sous `@ts-morph/common` et `@typescript-eslint/typescript-estree`), avec les deux dépendances que la nouvelle version exige plus récentes (`brace-expansion` 5.1.2 → 5.1.6, deux entrées ; `@isaacs/nonrecursive-glob-match` 1.1.0 → 1.1.14) : avis GHSA-p9q2-3w37-w9wr publié le 30 décembre, après la préparation de la v3.2.1, qui rendait `make audit` rouge sur un rendu neuf (13 tâches sur 22 de `starters-matrix` et `test-starter-api-contract.sh` sur `main`). Mise à jour limitée à ces cinq entrées : `npm update minimatch` réécrivait 49 autres entrées (drapeaux `peer` et `dev`) et en retirait deux. Essai : rendu neuf, `npm ci`, `npm run audit` (front et client d'API) et `npm run lint` verts ; `make check` complet laissé aux contrôles GitHub.

## Suites possibles

- Storybook pour les composants de `ui/` (recommandé par la règle dès dix composants, non installé par le socle).
- Suivi des Core Web Vitals en production (mesure réelle des utilisateurs), hors du socle.
- En-têtes de sécurité d'un hébergement de référence (exemple de configuration pour un hébergeur statique).
