---
id: socles-techniques-03
scope: core
title: "Lot 1 du cahier — mécanique de génération du code de départ"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/26
depends_on:
  - socles-techniques-02
feature: core/starter-engine
rounds: 11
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

## Fait

- La question `starter_code` (oui ou non, non par défaut) est ajoutée ; elle n'est posée que si une techno back ou front est choisie.
- Avec `starter_code=true`, le projet reçoit une arborescence fixe : `apps/api` et son contrat, `apps/web` ou `apps/mobile`, `packages/api-client`, `infra/` avec PostgreSQL et Keycloak, `Makefile` et `starter.mk`, `.env.example`, `.gitignore`, `docs/starter.md`, la CI applicative, dependabot et trois fiches de scope.
- Le code de départ n'est généré qu'une seule fois : un marqueur dans `.copier-answers.yml` empêche `copier update` de le réécrire, de recréer un fichier supprimé ou de produire un `.rej`.
- `make check` enchaîne les contrôles dans l'ordre et s'arrête au premier échec ; il refuse un `.env` que git pourrait versionner.
- Le profil de conformité est lu par un vrai analyseur YAML (`yq`) ; un contrat illisible arrête `make check` et demande `CONFORMANCE_PROFILE` au lieu de deviner.
- Les services Docker sont isolés pour chaque projet.
- La matrice CI du gabarit couvre les 9 paires back et front, les 3 back seuls et les 3 fronts seuls ; elle tourne aussi chaque semaine et vérifie la version minimale de Copier.
- La version minimale de Copier passe de 9.0.0 à 9.14.3, avec une note dans `MIGRATION.md`.

## Vérifié

- Le test du lot (`tests/unit/test-starter-engine.sh`) est vert, démarrage réel par Docker compris : scénarios de mise à jour, activation sur un projet existant, compatibilité depuis v1.20.0, recherche de secrets avec témoins, six étapes de la CI générée, cinquante contrats pour le profil de conformité et lecture `yq` réelle par Docker sans `yq` local.
- La suite complète du gabarit est verte (113 tests sur 113) et la non-régression rend `ok`.
- Codex (gpt-6-astra, niveau élevé, revue croisée) a fait douze revues adverses et douze revues de complétude : défauts ouverts 4, 2, 2, 1, 1, 1 pendant le chantier, puis 1, 1, 3, 1, 1, 0 après la reprise demandée par le mainteneur. La dernière revue adverse rend `go` et la revue de complétude n'a plus rien à ajouter.
- Mesures : un rendu Copier avec code de départ prend environ 1,6 s ; la matrice locale de 15 combinaisons environ 30 s ; PostgreSQL et Keycloak sont prêts en 10 à 16 s ; la suite complète environ 220 s.

## Non vérifié

- La CI GitHub n'a pas tourné, faute de facturation du compte : `starters-matrix.yml`, son job `copier-floor` et `app-ci.yml` sur un vrai dépôt.
- Aucune version de Copier antérieure à 9.14.3 n'a été testée.
- `make dev` n'a pas été lancé de bout en bout avec des applications, car les socles de techno n'existent pas encore.

## Décisions

- La question : par quel mécanisme Copier le code de départ n'est-il généré qu'une seule fois (GEN-3) ?
- Le choix retenu : un marqueur `starter_code_generated: true` écrit dans `.copier-answers.yml`, qui exclut le code de départ des rendus de `copier update`.
- Pourquoi : un essai réel sur Copier 9.14.3 a montré que `_skip_if_exists` recrée un fichier supprimé et que l'exclusion selon le type d'opération ne crée rien quand on active `starter_code` à la mise à jour ; le marqueur passe les trois scénarios sur deux passes, sans `.rej`.
- L'option écartée : les deux mécanismes proposés par le cahier, `_skip_if_exists` et l'exclusion selon le type d'opération.
- Si vous refusez : il faut un autre mécanisme et refaire le test GEN-3 ; le marqueur, gelé par le manifeste de surface, devra être retiré avant toute publication.
- Où le voir : `copier.yml` (variables `starter_render` et `starter_present`), `template/{{ _copier_conf.answers_file }}.jinja`, fiche `core/starter-engine`, PR https://github.com/qhuy/ai_context/pull/26.

- La question : faut-il garder Copier 9.0.0 comme version minimale ?
- Le choix retenu : relever la version minimale à 9.14.3, avec une note dans `MIGRATION.md` et `CHANGELOG.md`.
- Pourquoi : Codex a montré, sources de Copier 9.0.0 à l'appui, que cette version ne rend pas le Jinja des exclusions, dont tout le gabarit dépend déjà ; 9.14.3 est la seule version prouvée.
- L'option écartée : garder 9.0.0 sans preuve.
- Si vous refusez : il faudra prouver une version plus ancienne par le job `copier-floor`, puis abaisser la version minimale.
- Où le voir : `copier.yml` ligne 11, `MIGRATION.md`, `.github/workflows/starters-matrix.yml` (job `copier-floor`).

- La question : quelle commande de suite complète configurer, sachant qu'un projet peut avoir gardé son propre `Makefile` ?
- Le choix retenu : `quality.full_test_cmd: "make -f starter.mk check"`, la même suite que `make check` appelée directement ; le quality gate cite `make check`.
- Pourquoi : un `Makefile` conservé peut n'avoir aucune cible `check`, ou une cible qui réussit sans rien contrôler ; la commande directe exécute toujours les contrôles du code de départ.
- L'option écartée : `make check` comme commande configurée.
- Si vous refusez : un projet qui active le code de départ sur un `Makefile` existant aurait une suite fausse.
- Où le voir : `template/.ai/config.yml.jinja`, `template/.ai/quality/QUALITY_GATE.md.jinja`, scénarios `s3b` et `s3c` du test.

- La question : comment activer le code de départ sur un projet qui a déjà son `Makefile` ou son `.gitignore` ?
- Le choix retenu : ces fichiers sont conservés ; les cibles vivent dans `starter.mk`, à inclure par une ligne `include starter.mk` signalée au projet, et un garde bloque tant que `.env` n'est pas ignoré par git.
- Pourquoi : sans protection, Copier écraserait le fichier du projet puis produirait un `.rej`.
- L'option écartée : écraser les fichiers du projet.
- Si vous refusez : l'activation sur un projet existant écraserait son `Makefile` ou son `.gitignore`.
- Où le voir : `template/starter.mk` (cible `env-guard`), `copier.yml`, `template/.github/workflows/app-ci.yml`.

- La question : quel fournisseur d'identité de développement déclarer dès ce lot (GEN-6) ?
- Le choix retenu : Keycloak 26.8.2 avec un royaume d'essai (client public avec PKCE, rôles `user` et `admin`, deux utilisateurs) et PostgreSQL 18.7 avec la base `app_test` ; toutes les valeurs commencent par `dev-only-`.
- Pourquoi : c'est un vrai fournisseur OpenID Connect, ce qui prouve GEN-6 en réel.
- L'option écartée : un faux fournisseur OpenID Connect.
- Si vous refusez : le lot 2 du cahier devra remplacer le service et le dossier `infra/idp/`.
- Où le voir : `template/infra/compose.yaml`, `template/infra/idp/realm-app.json`.

- La question : comment ne rendre qu'une seule techno sous `apps/api`, convention attendue par les lots suivants ?
- Le choix retenu : un dossier source par techno, `template/apps/{% if back_tech == '<techno>' %}api{% endif %}/`, que Copier saute quand son nom se rend vide.
- Pourquoi : une seule arborescence à documenter, et aucun gabarit Jinja dans le code.
- L'option écartée : un `Makefile.jinja` rempli de conditions par techno.
- Si vous refusez : les lots des socles de techno devront fixer une autre convention.
- Où le voir : `template/apps/`, fiche `core/starter-engine`.

- La question : comment `make check` choisit-il le profil de conformité `core` ou `full` sans se tromper selon la présentation du contrat YAML ?
- Le choix retenu : le contrat est lu par `yq` version 4, local s'il accepte la fusion conforme à la norme, sinon par l'image Docker figée `mikefarah/yq:4.54.3` ; un contrat invalide ou l'absence de lecteur arrête `make check` et exige `CONFORMANCE_PROFILE`, qui l'emporte toujours quand il est fourni.
- Pourquoi : quatre rondes Codex ont montré qu'une lecture partielle du YAML laisse toujours une présentation qui trompe le profil ; `yq` et Docker sont déjà des prérequis.
- L'option écartée : un lecteur maison en awk, attendre l'outil du lot suivant, ou exiger toujours `CONFORMANCE_PROFILE`.
- Si vous refusez : il faut un autre analyseur YAML complet, en gardant les cinquante contrats du test GEN-5.
- Où le voir : `template/starter.mk` (`STARTER_YQ`, `STARTER_YQ_IMAGE`), `tests/unit/test-starter-engine.sh` (volet GEN-5), fiche `core/starter-engine`.

## À vérifier avant fusion

- [ ] Lancer la CI de la PR https://github.com/qhuy/ai_context/pull/26 (`starters-matrix.yml` avec le job `copier-floor`, `template-smoke-test.yml`) une fois la facturation GitHub rétablie.
- [ ] Confirmer le relèvement de la version minimale de Copier à 9.14.3.
- [ ] Fiches co-propriétaires non tracées, à confirmer : `workflow/aic-dev-skill`, `workflow/aic-release`, `workflow/required-commit-trailers`, `quality/doc-freshness`, `quality/gate-strict-perimeter`, `quality/read-only-checks-contract`.

## Signalements

- Le test `test-features-for-path-relevance-ranking`, hors de ce lot, échoue parfois quand la suite tourne en parallèle (code 141, écriture coupée) et passe quand on le lance seul : à traiter dans une fiche dédiée.
- La ligne d'avancement (`progress.step`) de la fiche `core/starter-engine` dit encore « revue Codex en cours » ; la corriger changerait l'empreinte revue, elle est à mettre à jour après la fusion.

## Rondes

- revue 0 : 4 défaut(s) ouvert(s), verdict blocked
- revue 1 : 2 défaut(s) ouvert(s), verdict blocked
- revue 2 : 2 défaut(s) ouvert(s), verdict blocked
- revue 3 : 1 défaut(s) ouvert(s), verdict blocked
- revue 4 : 1 défaut(s) ouvert(s), verdict blocked
- revue 5 : 1 défaut(s) ouvert(s), verdict blocked
- reprise hors option, demandée par le mainteneur : revues 6 à 11, défauts ouverts 1, 1, 3, 1, 1, 0, verdict go
