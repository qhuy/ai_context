---
id: socles-techniques-03
scope: core
title: "Lot 1 du cahier — mécanique de génération du code de départ"
status: not-converged
outcome: not-delivered
pr: https://github.com/qhuy/ai_context/pull/26
depends_on:
  - socles-techniques-02
feature: core/starter-engine
rounds: 5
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
- `make check` enchaîne les contrôles dans l'ordre et s'arrête au premier échec : garde `.env`, lint, tests, dérive du contrat, construction, audit et conformité.
- Les services Docker sont isolés pour chaque projet.
- La matrice CI du gabarit couvre les 9 paires back et front, les 3 back seuls et les 3 fronts seuls ; elle tourne aussi chaque semaine et rejoue le test sur la version minimale de Copier.
- La version minimale de Copier passe de 9.0.0 à 9.14.3, avec une note dans `MIGRATION.md`.

## Vérifié

- Le test du lot (`tests/unit/test-starter-engine.sh`) est vert, démarrage réel par Docker compris : trois scénarios de mise à jour sur deux passes, activation sur un projet qui a déjà son `Makefile` ou son `.gitignore`, compatibilité depuis v1.20.0, recherche de secrets et exécution locale des six étapes de la CI générée.
- La suite complète du gabarit est verte (113 tests sur 113) et la non-régression rend `ok` à chaque ronde.
- Le volet réel démarre PostgreSQL et Keycloak avec la base de test et deux utilisateurs d'essai, et prouve que deux projets dans des dossiers de même nom ne partagent rien.
- Codex (gpt-6-astra, niveau élevé, revue croisée) a fait six revues adverses et six revues de complétude ; le nombre de défauts ouverts est passé de 4 à 1.

## Non vérifié

- La CI GitHub n'a pas tourné, faute de facturation du compte : `starters-matrix.yml`, son job `copier-floor` et `app-ci.yml` sur un vrai dépôt.
- Aucune version de Copier antérieure à 9.14.3 n'a été testée.
- `make dev` n'a pas été lancé de bout en bout avec des applications, car les socles de techno n'existent pas encore.
- Le profil de conformité est faux pour trois présentations inhabituelles du contrat YAML (défaut encore ouvert, voir « Raison »).

## Décisions

- La question : par quel mécanisme Copier le code de départ n'est-il généré qu'une seule fois (GEN-3) ?
- Le choix retenu : un marqueur `starter_code_generated: true` écrit dans `.copier-answers.yml`, qui exclut le code de départ des rendus de `copier update`.
- Pourquoi : un essai réel sur Copier 9.14.3 a montré que `_skip_if_exists` recrée un fichier supprimé et que l'exclusion selon le type d'opération ne crée rien quand on active `starter_code` à la mise à jour ; le marqueur passe les trois scénarios sur deux passes, sans `.rej`.
- L'option écartée : les deux mécanismes proposés par le cahier, `_skip_if_exists` et l'exclusion selon le type d'opération.
- Si vous refusez : il faut un autre mécanisme et refaire le test GEN-3 ; le marqueur, gelé par le manifeste de surface, devra être retiré avant toute publication.
- Où le voir : `copier.yml` (variables `starter_render` et `starter_present`), `template/{{ _copier_conf.answers_file }}.jinja`, fiche `core/starter-engine`, PR https://github.com/qhuy/ai_context/pull/26.

- La question : faut-il garder Copier 9.0.0 comme version minimale ?
- Le choix retenu : relever la version minimale à 9.14.3, avec une note dans `MIGRATION.md` et `CHANGELOG.md`.
- Pourquoi : Codex a montré, sources de Copier 9.0.0 à l'appui, que cette version ne rend pas le Jinja des exclusions ; toutes les règles conditionnelles du gabarit, déjà présentes avant ce lot, y seraient lues mot pour mot. 9.14.3 est la seule version prouvée.
- L'option écartée : garder 9.0.0 sans preuve, ou tester des versions intermédiaires (aucune installation n'était permise pendant le lot).
- Si vous refusez : il faudra prouver une version plus ancienne par le job `copier-floor`, puis abaisser la version minimale.
- Où le voir : `copier.yml` ligne 11, `MIGRATION.md`, `.github/workflows/starters-matrix.yml` (job `copier-floor`).

- La question : quelle commande de suite complète configurer, sachant qu'un projet peut avoir gardé son propre `Makefile` ?
- Le choix retenu : `quality.full_test_cmd: "make -f starter.mk check"`, la même suite que `make check` appelée directement ; le quality gate cite `make check`.
- Pourquoi : un `Makefile` conservé peut n'avoir aucune cible `check`, ou une cible qui réussit sans rien contrôler ; la commande directe exécute toujours les contrôles du code de départ.
- L'option écartée : `make check` comme commande configurée.
- Si vous refusez : le texte de GEN-9 serait respecté à la lettre, mais un projet qui active le code de départ sur un `Makefile` existant aurait une suite fausse.
- Où le voir : `template/.ai/config.yml.jinja`, `template/.ai/quality/QUALITY_GATE.md.jinja`, scénarios `s3b` et `s3c` du test.

- La question : comment activer le code de départ sur un projet qui a déjà son `Makefile` ou son `.gitignore` ?
- Le choix retenu : ces fichiers sont conservés ; les cibles vivent dans `starter.mk`, à inclure par une ligne `include starter.mk` signalée au projet, et un garde refuse de continuer tant que git pourrait versionner `.env`.
- Pourquoi : sans protection, Copier écraserait le fichier du projet puis produirait un `.rej`.
- L'option écartée : écraser les fichiers du projet.
- Si vous refusez : l'activation sur un projet existant écraserait son `Makefile` ou son `.gitignore`.
- Où le voir : `template/starter.mk` (cible `env-guard`), `copier.yml` (`_skip_if_exists` et messages), `template/.github/workflows/app-ci.yml`.

- La question : quel fournisseur d'identité de développement déclarer dès ce lot (GEN-6) ?
- Le choix retenu : Keycloak 26.8.2 avec le royaume `app`, un client public en connexion avec code et PKCE, les rôles `user` et `admin` et deux utilisateurs d'essai ; PostgreSQL 18.7 crée la base `app_test` ; toutes les valeurs commencent par `dev-only-`.
- Pourquoi : c'est un vrai fournisseur OpenID Connect, cité par la décision D5 du cahier, avec des données d'essai importables, ce qui prouve GEN-6 en réel.
- L'option écartée : un faux fournisseur OpenID Connect.
- Si vous refusez : le lot 2 du cahier devra remplacer le service et le dossier `infra/idp/`.
- Où le voir : `template/infra/compose.yaml`, `template/infra/idp/realm-app.json`.

- La question : comment ne rendre qu'une seule techno sous `apps/api`, convention attendue par les lots suivants ?
- Le choix retenu : un dossier source par techno, `template/apps/{% if back_tech == '<techno>' %}api{% endif %}/`, que Copier saute quand son nom se rend vide ; chaque dossier contient pour l'instant un `Makefile` provisoire.
- Pourquoi : une seule arborescence à documenter, et aucun gabarit Jinja dans le code.
- L'option écartée : un `Makefile.jinja` rempli de conditions par techno.
- Si vous refusez : les lots des socles de techno devront fixer une autre convention.
- Où le voir : `template/apps/`, fiche `core/starter-engine`.

## À vérifier avant fusion

- [ ] Défaut encore ouvert (mineur, GEN-5) : `template/starter.mk` déduit le profil de conformité par une recherche de texte ; une clé `"paths"` entre guillemets, un contrat entièrement compact ou un texte `/v1/notes:` dans une description multiligne le trompent. Le contrat livré, écrit en blocs, donne le bon profil.
- [ ] Lancer la CI de la PR https://github.com/qhuy/ai_context/pull/26 (`starters-matrix.yml` avec le job `copier-floor`, `template-smoke-test.yml`) une fois la facturation GitHub rétablie.
- [ ] Confirmer le relèvement de la version minimale de Copier à 9.14.3.
- [ ] Fiches co-propriétaires non tracées, à confirmer : `workflow/aic-dev-skill`, `workflow/aic-release`, `workflow/required-commit-trailers`, `quality/doc-freshness`, `quality/gate-strict-perimeter`, `quality/read-only-checks-contract`.

## Raison

- Après six revues croisées, Codex signale encore un défaut mineur : la déduction du profil de conformité ne lit pas vraiment le YAML du contrat.
- Le nombre de défauts ouverts n'a pas baissé deux rondes de suite (1, 1 puis 1) : `aic.sh dev round` a classé le lot non abouti, et la PR est ouverte en brouillon.

## Conservé

- La branche poussée `aic/core-socles-techniques-03` (commits ce136dca et 12c121ff) et la PR en brouillon https://github.com/qhuy/ai_context/pull/26.
- La preuve « non abouti » `.docs/features/core/starter-engine/review/2026-11-26-b47cd3a6.md` et le worklog de la fiche, avec les six rondes, les constats, les corrections et les preuves.

## Pour relancer

- Corriger le défaut sur la branche `aic/core-socles-techniques-03`, dans une session ordinaire : lire `apps/api/openapi.yaml` avec un vrai analyseur YAML, ou exiger `CONFORMANCE_PROFILE` quand le contrat n'est pas écrit en blocs, et ajouter les trois contre-exemples au volet GEN-5 de `tests/unit/test-starter-engine.sh` ; puis soumettre de nouveau à Codex.
- Ou garder la PR #26 en l'état : écrire à une session ouverte avec l'option allumée « Le lot socles-techniques-03 du chantier 2026-11-26-socles-techniques est gardé tel quel, passe-le livré » ; il passe alors `delivered` avec ses décisions à valider, et les lots 04 à 11 peuvent partir.

## Rondes

- revue 0 : 4 défaut(s) ouvert(s), verdict blocked
- revue 1 : 2 défaut(s) ouvert(s), verdict blocked
- revue 2 : 2 défaut(s) ouvert(s), verdict blocked
- revue 3 : 1 défaut(s) ouvert(s), verdict blocked
- revue 4 : 1 défaut(s) ouvert(s), verdict blocked
- revue 5 : 1 défaut(s) ouvert(s), verdict blocked
