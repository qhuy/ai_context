---
id: socles-techniques-03
scope: core
title: "Lot 1 du cahier — mécanique de génération du code de départ"
status: blocked
outcome: not-delivered
host: huy
worktree: C:\Users\q-huy\AppData\Local\Temp\claude\b274e9532b5940d4\912421b7-b2fa-4610-bf45-9d67d80ab52a\scratchpad\lot03
depends_on:
  - socles-techniques-02
feature: core/starter-engine
rounds: 0
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 1 du cahier — mécanique de génération du code de départ

Lot 03 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-engine`, périmètre `core`, branche de lot `aic/core-socles-techniques-03`.

## Couverture

- `core/starter-engine#attendu-1` : GEN-1 : `starter_code` est une question booléenne à défaut `false`, posée seulement si `back_tech` ou `front_tech` n'est pas `none` ; le manifeste de surfac
- `core/starter-engine#attendu-2` : GEN-2 : avec `starter_code=true`, `copier copy` génère `apps/api` si `back_tech` est choisi, `apps/mobile` ou `apps/web` selon `front_tech`, `apps/api/openapi
- `core/starter-engine#attendu-3` : GEN-3 : le code de départ est généré une seule fois ; code modifié puis update, fichier d'exemple supprimé puis update, projet sans code puis `starter_cod
- `core/starter-engine#attendu-4` : GEN-4 : les fichiers de code sont copiés tels quels ; seuls ceux qui portent le nom du projet sont des gabarits, et les accolades de JSX, Go ou Dart ne déclen
- `core/starter-engine#attendu-5` : GEN-5 : le `Makefile` racine expose `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example` ; `check` enchaîne tous les contrôles b
- `core/starter-engine#attendu-6` : GEN-6 : `infra/compose.yaml` démarre PostgreSQL et le fournisseur d'identité de développement avec des données d'essai chargées et aucun secret réel.
- `core/starter-engine#attendu-7` : GEN-7 : les scopes `back` et `front` du projet généré reçoivent des `touches` cohérents avec `apps/api`, `apps/mobile`, `apps/web`, et les règles Cursor c
- `core/starter-engine#attendu-8` : GEN-8 : un projet avec Git et CI activés reçoit `.github/workflows/app-ci.yml` qui exécute contrôle, tests, construction, audit des dépendances, dérive du
- `core/starter-engine#attendu-9` : GEN-9 : quand le socle est présent, `quality.full_test_cmd` vaut `make check` et `.ai/quality/QUALITY_GATE.md` du projet le cite comme commande de suite compl
- `core/starter-engine#attendu-10` : Matrice CI (§ 9, point 2) : le gabarit porte un workflow de matrice des paires back × front et des cas « back seul » et « front seul », exécutable à vid
- `core/starter-engine#validation-1` : GEN-1 : `tests/unit/test-surface-manifest.sh` vert avec la question déclarée ; test de rendu : `starter_code` absente si les deux technos valent `none`, prés
- `core/starter-engine#validation-2` : GEN-2 : `tests/unit/test-starter-engine.sh` rend les combinaisons (back seul, front seul, paire) avec et sans `starter_code` et compare la liste des chemins gé
- `core/starter-engine#validation-3` : GEN-3 : `tests/unit/test-starter-engine.sh` rejoue les trois scénarios `copier update` depuis la dernière étiquette publiée, deux passes, et vérifie conten
- `core/starter-engine#validation-4` : GEN-4 : `tests/unit/test-template-jinja-raw-braces.sh` rend un fichier d'essai contenant des accolades JSX, Go et Dart et vérifie qu'il sort octet pour octet.
- `core/starter-engine#validation-5` : GEN-5 : test qui rend le projet, exécute `make -n` sur chaque cible puis `make check` avec une première étape volontairement en échec et vérifie l'arrêt e
- `core/starter-engine#validation-6` : GEN-6 : test qui valide `infra/compose.yaml` (`docker compose config`) et cherche toute valeur ressemblant à un secret réel.
- `core/starter-engine#validation-7` : GEN-7 : test de rendu qui compare les `touches` des fiches de scope et les globs des règles Cursor aux chemins de l'arborescence.
- `core/starter-engine#validation-8` : GEN-8 : test qui rend le projet avec Git et CI, vérifie la présence des six étapes du workflow `app-ci.yml` et son absence sans CI.
- `core/starter-engine#validation-9` : GEN-9 : test de rendu du quality gate : `make check` est cité quand `starter_code=true`, absent sinon.
- `core/starter-engine#validation-10` : Matrice CI : lancement à vide du workflow `starters-matrix.yml` (dry-run) listant toutes les paires et les deux cas à un seul scope.
- `core/starter-engine#validation-11` : Compatibilité : mise à jour depuis la dernière version publiée avec et sans `starter_code`, aucun `.rej`, réponses conservées (§ 9, point 3).

## Raison

- Les tests de ce lot sont impossibles à lancer sur ce poste : sa preuve exige `make check` vert sur un rendu neuf (§ 10 du cahier), et l'infrastructure locale du § 5 tourne sous Docker. Ni `make` ni Docker ne sont installés, et le mainteneur n'a pas donné son accord pour les installer.
- Le lot n'a donc pas été commencé : écrire la mécanique de génération sans pouvoir l'exécuter aurait livré du code non prouvé.

## Conservé

- La copie de travail indiquée dans `worktree`, sur la branche locale `aic/core-socles-techniques-03`, partie du lot 02 livré ; elle ne contient aucun travail. Rien n'a été poussé.

## Pour relancer

- Installer `make` et Docker sur le poste (ou reprendre sur une machine qui les a), puis vérifier `make --version` et `docker info`.
- Relancer le lot : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev relaunch .docs/batches/2026-11-26-socles-techniques/socles-techniques-03.md`, puis suivre `.ai/workflows/dev-chantier.md`.
