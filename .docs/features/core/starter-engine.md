---
id: starter-engine
scope: core
title: Mécanique de génération du code de départ
keywords:
  - code de départ optionnel à la création du projet
  - starter_code généré une seule fois
  - copier update ne réécrit jamais le code applicatif
  - Makefile make dev make check à la racine
  - arborescence apps api mobile web infra
  - services locaux PostgreSQL et fournisseur d'identité de développement
  - CI du projet généré contrôle tests construction secrets
  - matrice CI des paires back et front
status: draft
type: feature
description: "Question Copier starter_code, génération unique du code de départ, Makefile racine, infra locale, CI du projet généré et matrice CI vide prête."
depends_on:
  - core/tech-stack-presets
touches:
  - copier.yml
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - template/.ai/rules/back.md.jinja
  - template/.ai/rules/front.md.jinja
  - template/.cursor/rules/back.mdc.jinja
  - template/.cursor/rules/front.mdc.jinja
  - tests/unit/test-template-jinja-raw-braces.sh
touches_shared:
  - docs/variables.md
  - tests/smoke-test.sh
  - tests/unit/test-surface-manifest.sh
  - CHANGELOG.md
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: spec
  step: "fiche créée depuis le cahier des charges ; rien d'implémenté"
  blockers: []
  resume_hint: "Lot 1 du cahier (§ 5, § 10). Commencer par GEN-3 : essayer sur Copier réel les candidats (exclusion selon le type d'opération, `_skip_if_exists`), justifier le choix ici, puis verrouiller les trois scénarios par test avant tout autre lot."
  updated: 2026-11-26
---

# Mécanique de génération du code de départ

## Résumé

Ce lot pose la mécanique qui permet à `copier copy` de générer, sur demande, un code de départ (`apps/`, `packages/`, `infra/`, `Makefile`, `.env.example`) et à `copier update` de ne jamais y toucher. Il livre aussi le `Makefile` racine, l'infrastructure locale, la CI du projet généré et une matrice CI vide, prête à recevoir les paires back × front. Il ne contient encore aucun socle de techno : il prépare le terrain des lots 2 à 10.

## Objectif

Le cahier prouve la mécanique avant tout autre lot (§ 12, risque « `copier update` abîme du code applicatif »). Sans elle, ajouter du code applicatif au gabarit exposerait les projets existants à des réécritures, des `.rej` ou des questions bloquantes.

## Périmètre

### Inclus

- Question `starter_code` (D1) et mise à jour du manifeste de surface avec sa justification.
- Génération unique du code de départ (D2) et ses trois scénarios de mise à jour prouvés.
- Arborescence fixe (D3) créée selon `back_tech` et `front_tech`.
- `Makefile` racine, `infra/compose.yaml`, `.env.example`.
- Scopes `back` et `front` du projet généré : `touches` et règles Cursor cohérents avec les chemins de l'arborescence.
- CI du projet généré `.github/workflows/app-ci.yml` et matrice CI du gabarit vide prête.
- Citation de `make check` dans le quality gate du projet.
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/Makefile`, `template/infra/**`, `template/.env.example`, `template/.github/workflows/app-ci.yml.jinja`, `.github/workflows/starters-matrix.yml`, `tests/unit/test-starter-engine.sh`.

### Hors périmètre

- Contrat OpenAPI, suite de conformité, émetteur de jetons, fournisseur d'identité de développement : lot 2 (`core/starter-api-contract`). Ce lot déclare seulement le service dans `infra/compose.yaml` et prépare son emplacement.
- Tout code de techno (Go, Expo, .NET, React, Python, Flutter) : lots 3 à 10.
- Table de traçabilité complète, matrice remplie des paires, README, `MIGRATION.md` : lot 11 (`core/starter-proof-and-docs`).
- Règles par scope (`back_tech`, `front_tech`, presets) : lot 0, déjà livré (`core/tech-stack-presets`).

### Granularité / nommage

L'id nomme le livrable : la mécanique de génération, par opposition aux socles de techno.

## Invariants

- `starter_code` vaut `false` par défaut et n'est posée que si une techno est choisie.
- Un projet existant qui fait `copier update` ne reçoit aucun code, aucune question bloquante, aucun `.rej` (principe 3 du cahier).
- Aucun script nouveau dans `.ai/scripts` (D10) : l'outillage vit dans le `Makefile` du projet généré, les preuves dans `tests/`.
- Les fichiers de code sont copiés tels quels ; seuls ceux qui portent le nom du projet sont des gabarits.
- Aucun secret réel dans `infra/` ni `.env.example`.

## Décisions

- 2026-11-25 — Décision du cahier (D1) : le code de départ est optionnel. Question Copier `starter_code` (booléen, défaut `false`), posée seulement si une techno est choisie. Raison : ajout rétro-compatible à défaut sûr, aucun projet existant ne reçoit de code sans le demander. Écarté : générer le code d'office.
- 2026-11-25 — Décision du cahier (D2) : le code de départ est généré une fois, puis il appartient au projet. `copier update` ne le réécrit jamais, ne le recrée pas s'il a été supprimé et ne produit aucun `.rej` dessus. Raison : un code applicatif diverge dès le premier jour. Écarté : synchronisation continue du code par `copier update`.
- 2026-11-25 — Décision du cahier (D3) : arborescence fixe `apps/api` (back), `apps/mobile` (Expo, Flutter), `apps/web` (React), `packages/api-client` (client généré), `infra/` (services locaux), `Makefile` à la racine. Raison : un seul schéma à documenter, tester et enseigner aux agents. Écarté : chemins configurables.
- 2026-11-26 — Décision du coordinateur du chantier : dès qu'un front est choisi, même avec `back_tech=none`, le rendu contient le contrat de référence `apps/api/openapi.yaml` (le contrat seul, sans code back ; D3 et D6 conservés, `apps/api` porte toujours le contrat) et `packages/api-client` généré depuis lui ; `make gen-client` et `make check` y fonctionnent. Raison : un front seul doit pouvoir valider son client généré. Écarté : contrôle autonome de front seul qui ne valide pas le client.
- 2026-11-25 — Décision du cahier (D10) : aucun script nouveau dans le moteur bash livré aux projets (`.ai/scripts`). L'outillage des socles vit dans le projet généré (`Makefile`, Go, Node) ; les preuves vivent dans `tests/`. Raison : moratoire bash de `CONTRIBUTING.md`.
- 2026-11-25 — Décision du cahier (D11) : version mineure pour chaque lot (questions et valeurs ajoutées, rien de retiré). Le positionnement du README et `.ai/guardrails.md` sont mis à jour : « règles, et socle technique optionnel ». Raison : moratoire de surface, ajout compatible. Écarté : version majeure.
- 2026-11-25 — Décision du cahier (D12) : code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`.
- 2026-11-25 — Décision du cahier (D13) : versions des dépendances figées, fichiers de verrouillage versionnés, configuration de mise à jour automatique des dépendances générée. Écarté : versions flottantes.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-26 — Le mécanisme Copier de GEN-3 n'est pas arrêté : il est choisi par essai réel au moment de l'implémentation et justifié dans cette fiche (le cahier cite deux candidats). Décision de rédaction, sans effet sur le cahier.

## Comportement attendu

- GEN-1 : `starter_code` est une question booléenne à défaut `false`, posée seulement si `back_tech` ou `front_tech` n'est pas `none` ; le manifeste de surface la déclare et la justification du bump mineur figure dans cette fiche.
- GEN-2 : avec `starter_code=true`, `copier copy` génère `apps/api` si `back_tech` est choisi, `apps/mobile` ou `apps/web` selon `front_tech`, `apps/api/openapi.yaml` (le contrat seul, sans code back, si seul un front est choisi) et `packages/api-client` dès qu'un front est choisi, `infra/`, `Makefile` et `.env.example` ; sans `starter_code`, aucun de ces chemins n'apparaît.
- GEN-3 : le code de départ est généré une seule fois ; code modifié puis update, fichier d'exemple supprimé puis update, projet sans code puis `starter_code` activé à l'update se comportent comme décrit au cahier (intact et sans `.rej` ; non recréé ; code créé).
- GEN-4 : les fichiers de code sont copiés tels quels ; seuls ceux qui portent le nom du projet sont des gabarits, et les accolades de JSX, Go ou Dart ne déclenchent aucun conflit Jinja.
- GEN-5 : le `Makefile` racine expose `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example` ; `check` enchaîne tous les contrôles bloquants des deux applications et sort en erreur au premier échec ; il déduit le profil de conformité de `apps/api/openapi.yaml` (sans `/v1/notes` : `core`, sinon `full`), une valeur `CONFORMANCE_PROFILE` fournie l'emporte.
- GEN-6 : `infra/compose.yaml` démarre PostgreSQL et le fournisseur d'identité de développement avec des données d'essai chargées et aucun secret réel.
- GEN-7 : les scopes `back` et `front` du projet généré reçoivent des `touches` cohérents avec `apps/api`, `apps/mobile`, `apps/web`, et les règles Cursor ciblent ces chemins.
- GEN-8 : un projet avec Git et CI activés reçoit `.github/workflows/app-ci.yml` qui exécute contrôle, tests, construction, audit des dépendances, dérive du contrat OpenAPI et détection de secrets.
- GEN-9 : quand le socle est présent, `quality.full_test_cmd` vaut `make check` et `.ai/quality/QUALITY_GATE.md` du projet le cite comme commande de suite complète.
- Matrice CI (§ 9, point 2) : le gabarit porte un workflow de matrice des paires back × front et des cas « back seul » et « front seul », exécutable à vide, que les lots suivants remplissent.

## Contrats

- Question Copier publique ajoutée : `starter_code` (booléen, défaut `false`). Aucune valeur retirée.
- Chemins générés (D3) : `apps/api`, `apps/mobile`, `apps/web`, `packages/api-client`, `infra/`, `Makefile`, `.env.example`.
- Cibles du `Makefile` : `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example`.
- Pré-condition de `copier update` : un projet existant n'est jamais modifié sur ces chemins ; un projet sans code qui active `starter_code` reçoit le code.
- Erreur attendue : la première cible de `make check` qui échoue arrête l'enchaînement et le code de sortie est non nul.

## Validation

- GEN-1 : `tests/unit/test-surface-manifest.sh` vert avec la question déclarée ; test de rendu : `starter_code` absente si les deux technos valent `none`, présente et à `false` sinon.
- GEN-2 : `tests/unit/test-starter-engine.sh` rend les combinaisons (back seul, front seul, paire) avec et sans `starter_code` et compare la liste des chemins générés à la liste attendue ; pour chaque front avec `back_tech=none`, vérifie `apps/api/openapi.yaml` et `packages/api-client`, puis lance `make gen-client` et `make check`.
- GEN-3 : `tests/unit/test-starter-engine.sh` rejoue les trois scénarios `copier update` depuis la dernière étiquette publiée, deux passes, et vérifie contenu intact, absence de `.rej` et recréation conditionnelle ; la fiche consigne le mécanisme retenu et l'essai qui l'a départagé.
- GEN-4 : `tests/unit/test-template-jinja-raw-braces.sh` rend un fichier d'essai contenant des accolades JSX, Go et Dart et vérifie qu'il sort octet pour octet.
- GEN-5 : test qui rend le projet, exécute `make -n` sur chaque cible puis `make check` avec une première étape volontairement en échec et vérifie l'arrêt et le code de sortie (témoin).
- GEN-6 : test qui valide `infra/compose.yaml` (`docker compose config`) et cherche toute valeur ressemblant à un secret réel.
- GEN-7 : test de rendu qui compare les `touches` des fiches de scope et les globs des règles Cursor aux chemins de l'arborescence.
- GEN-8 : test qui rend le projet avec Git et CI, vérifie la présence des six étapes du workflow `app-ci.yml` et son absence sans CI.
- GEN-9 : test de rendu du quality gate : `make check` est cité quand `starter_code=true`, absent sinon.
- Matrice CI : lancement à vide du workflow `starters-matrix.yml` (dry-run) listant toutes les paires et les deux cas à un seul scope.
- Compatibilité : mise à jour depuis la dernière version publiée avec et sans `starter_code`, aucun `.rej`, réponses conservées (§ 9, point 3).

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Déploiement / rollback

- Feature flag : `starter_code`, éteint par défaut ; aucun projet existant ne change tant que la réponse n'est pas donnée.
- Migration progressive : version mineure (D11) ; note dans `MIGRATION.md` rédigée au lot 11.
- Plan de rollback : revert du commit ; `starter_code` reste une réponse inoffensive dans `.copier-answers.yml`.
- Vérifications post-déploiement : `copier update` d'un projet de la dernière version publiée, avec et sans `starter_code`.

## Risques

- Risques connus : la mécanique repose sur des comportements de Copier qui peuvent ne pas être documentés (exclusion selon le type d'opération, `_skip_if_exists`) ; chacun est prouvé par essai réel et verrouillé par test.
- Décisions ouvertes : mécanisme retenu pour GEN-3 ; emplacement exact de l'amorce du fournisseur d'identité de développement dans `infra/` (livré par le lot 2).
- Points à revalider : version minimale de Copier (`_min_copier_version`) si le mécanisme retenu exige une version plus récente.

## Cross-refs

- `core/tech-stack-presets` : fournit `back_tech`, `front_tech` et les presets que le code de départ doit respecter (principe 1 du cahier).
- `core/starter-api-contract` : remplit `infra/` avec le fournisseur d'identité de développement et ajoute la suite de conformité.
- `core/starter-proof-and-docs` : remplit la matrice CI et rédige la traçabilité.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
