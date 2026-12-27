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
status: active
type: feature
description: "Question Copier starter_code, génération unique du code de départ, Makefile racine, infra locale, CI du projet généré et matrice CI vide prête."
depends_on:
  - core/tech-stack-presets
touches:
  - copier.yml
  - template/{{ _copier_conf.answers_file }}.jinja
  - template/Makefile
  - template/starter.mk
  - template/.env.example
  - template/.gitignore
  - template/apps/**
  - template/packages/**
  - template/infra/**
  - template/docs/starter.md.jinja
  - template/.github/workflows/app-ci.yml
  - template/.github/dependabot.yml
  - template/{{docs_root}}/features/*/starter-*.md.jinja
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - template/.ai/rules/back.md.jinja
  - template/.ai/rules/front.md.jinja
  - template/.cursor/rules/back.mdc.jinja
  - template/.cursor/rules/front.mdc.jinja
  - .github/workflows/starters-matrix.yml
  - tests/unit/test-starter-engine.sh
  - tests/unit/test-starter-remove-example-contract.sh
  - tests/unit/test-starter-toolchain-stop-contract.sh
  - tests/unit/test-template-jinja-raw-braces.sh
touches_shared:
  - template/.ai/config.yml.jinja
  - docs/variables.md
  - MIGRATION.md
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
  phase: review
  step: "GEN-1 à GEN-9, matrice CI et compatibilité implémentés et prouvés par tests/unit/test-starter-engine.sh ; défaut P5 corrigé après la PR en brouillon, revue Codex en cours"
  blockers: []
  resume_hint: "Lot 03 du chantier socles-techniques : rondes Codex (revue adverse et complétude) consignées au worklog, puis PR vers claude/exciting-mayer-rfk4er."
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
- 2026-11-26 — **Mécanisme GEN-3 retenu : marqueur `starter_code_generated` dans `.copier-answers.yml`.** Essai réel sur Copier 9.14.3 (gabarit jouet, trois versions dont une qui modifie le fichier d'exemple, deux passes) : `_skip_if_exists` garde le code modifié mais **recrée** un fichier supprimé (Copier retire volontairement ces chemins de la liste des suppressions, `_apply_update`) ; l'exclusion selon le type d'opération (`_copier_operation == 'update'`) respecte modification et suppression mais **ne crée rien** quand `starter_code` est activé à l'update, et n'existe pas sur Copier 9.0.0. Le marqueur, écrit par le gabarit du fichier de réponses dès que le code existe, est lu par Copier dans les trois rendus d'une mise à jour (couche des dernières réponses) : les chemins du code de départ en sont exclus, donc jamais réécrits, jamais recréés, sans `.rej` ; un projet sans marqueur qui active `starter_code` reçoit le code. Les trois scénarios passent sur deux passes. Verrou : `tests/unit/test-starter-engine.sh` et le manifeste de surface (marqueur gelé). Écarté : les deux candidats du cahier.
- 2026-11-26 — `_skip_if_exists` reçoit aussi les chemins du code de départ, pour une seule raison : un projet qui active `starter_code` alors qu'il possède déjà son `Makefile` ou son `.gitignore` les garde (sinon Copier les écrase, puis le rejeu du diff produit un `.rej`). Prouvé par test. Sans effet sur la génération unique, que porte le marqueur.
- 2026-11-26 — Deux variables calculées (jamais posées), sur le modèle de `scopes` : `starter_render` (le code est rendu dans ce rendu : `starter_code`, une techno, pas de marqueur) pilote les exclusions ; `starter_present` (rendu maintenant ou déjà généré) pilote les fichiers du gabarit qui décrivent le code (`make check`, globs Cursor, règles back/front, racines de couverture). Écarté : répéter la condition complète dans chaque exclusion.
- 2026-11-26 — **Une techno par dossier, convention pour les lots 3 à 10** : les sources d'une techno vivent sous `template/apps/{% if back_tech == '<techno>' %}api{% endif %}/` (idem `web`, `mobile`) ; Copier saute un chemin dont un segment se rend vide, donc seule la techno choisie arrive dans `apps/api`. Le contrat commun reste sous `template/apps/api/openapi.yaml`. Écarté : un `Makefile.jinja` truffé de conditions par techno.
- 2026-11-26 — Le lot 1 ne livre aucun code de techno (cahier § 10) : chaque application reçoit un `Makefile` provisoire qui expose le contrat de cibles avec la racine et annonce « no … step yet ». `make check` prouve alors l'enchaînement, l'arrêt au premier échec, la transmission du profil de conformité et la dérive du contrat, pas encore du code applicatif. Le client `packages/api-client` est, d'ici les lots front, l'instantané du contrat : `make gen-client` le régénère et `make check` échoue s'il diverge.
- 2026-11-26 — Fournisseur d'identité de développement déclaré dès ce lot (GEN-6) : Keycloak 26.8.2 (`start-dev --import-realm`), royaume `app`, client public `app` en Authorization Code + PKCE S256, rôles `user` et `admin`, utilisateurs `alice` et `bob`. PostgreSQL 18.7 avec une base `app_test` créée à l'initialisation. Toutes les valeurs d'essai commencent par `dev-only-`. Le lot 2 complète ce royaume (émetteur de jetons, second émetteur). Écarté : un faux fournisseur OIDC, qui n'aurait pas exercé un vrai flux.
- 2026-11-26 — `.github/workflows/app-ci.yml` et `.github/dependabot.yml` font partie du code de départ (générés une fois, Git et CI activés) : la CI appelle les cibles du projet et lui appartient. Ses étapes appellent `starter.mk` directement (`make -f starter.mk lint`…), pour qu'un `Makefile` conservé avec ses propres cibles ne contourne pas les contrôles des applications (constat de la revue Codex, ronde 4). Détection de secrets par gitleaks v8.30.1 en conteneur ; action `checkout` figée par empreinte (D13).
- 2026-11-26 — Fiches de scope générées dans le projet (`starter-platform` en `core`, `starter-back` en `back`, `starter-front` en `front`, repli `core` quand le profil ne porte pas le scope) : leurs `touches` couvrent toute l'arborescence, et `check-features`, `check-feature-docs --strict` et `check-feature-coverage --strict` restent verts sur le rendu.
- 2026-11-26 — **Bump MINOR, justification (moratoire de surface)** : une question ajoutée à défaut sûr (`starter_code=false`), deux variables calculées, des exclusions et protections qui ne s'appliquent qu'au code de départ ; aucune valeur retirée, aucun fichier existant d'un projet modifié tant que `starter_code` n'est pas activé (prouvé par mise à jour depuis la dernière étiquette publiée). Le marqueur est gelé par le manifeste de surface.
- 2026-11-26 — **Plancher Copier relevé de 9.0.0 à 9.14.3** (constat bloquant de la revue Codex, ronde 1). Les sources de Copier 9.0.0 (`template.py`, `main.py`) ne rendent pas le Jinja des `_exclude` : toutes les règles conditionnelles du gabarit, antérieures à ce lot, y étaient déjà lues comme des chaînes brutes. 9.14.3 est la version sur laquelle toute la suite du gabarit est prouvée ; une version plus ancienne s'arrête désormais avec un message clair. Note dans `MIGRATION.md` et `CHANGELOG.md`. Le job `copier-floor` de `starters-matrix.yml` rejoue le test sur ce minimum avec `AIC_STARTER_REQUIRE_TOOLS=1` (prérequis absent = échec). Écarté : garder 9.0.0 sans preuve ; tester des versions intermédiaires (installation interdite dans ce lot).
- 2026-11-26 — **`starter.mk` porte les cibles, le `Makefile` racine l'inclut** (constat de la revue Codex, ronde 1). Un projet qui active `starter_code` en ayant déjà son `Makefile` le garde ; l'intégration tient en une ligne (`include starter.mk`), signalée par le message de Copier, `docs/starter.md` et le quality gate ; `make -f starter.mk check` fonctionne sans elle ; c'est la commande configurée comme suite complète (décision suivante). Écarté : écraser le `Makefile` du projet, ou changer la commande de suite complète.
- 2026-11-26 — **Garde `.env`** (constat de la revue Codex, ronde 1) : `make check` et `make dev` commencent par `env-guard`, qui refuse de continuer dans un dépôt git où `.env` ne serait pas ignoré ou `.env.example` serait ignoré. Un `.gitignore` conservé à l'activation ne peut donc plus laisser `.env` versionnable en silence.
- 2026-11-26 — **Services Docker propres à chaque projet** (constats de la revue Codex, rondes 1 et 2) : `starter.mk` passe à Compose `-p <nom du dossier>-<somme de contrôle du chemin>` (ou `COMPOSE_PROJECT_NAME`) ; deux projets générés, même dans des dossiers homonymes, ont des conteneurs et volumes distincts, prouvé en réel.
- 2026-11-26 — **Profil de conformité : lecture du contrat par un vrai analyseur YAML (`yq` v4), refus explicite sinon** (défaut P5 des revues Codex, rondes 5 à 11 ; correction demandée par le mainteneur après la PR en brouillon).
  - La question : comment `make check` déduit-il le profil `core` ou `full` de `apps/api/openapi.yaml` sans jamais se tromper selon la présentation du YAML ?
  - Le choix retenu : `starter.mk` lit le contrat avec `yq` v4 (Mike Farah) : le `yq` local s'il est installé, sinon l'image figée `mikefarah/yq:4.54.3` par Docker (déjà prérequis du socle, principe 5 du cahier) ; `STARTER_YQ=<commande>|none` force le choix. Tout lecteur reçoit `--yaml-fix-merge-anchor-to-spec=true`, pour que les fusions suivent la norme YAML (une clé explicite l'emporte) ; un `yq` local qui ne connaît pas cette option n'est pas retenu. Les alias et les fusions sont résolus (`explode`), puis `full` si la table `paths` contient la clé exacte `/v1/notes`, sinon `core`. Un contrat qui n'est pas un YAML valide (clés dupliquées comprises, à tous les niveaux), qui emploie une ancre ou un alias comme clé de table, pas une table unique, dont `paths` existe sans être une table (nul, faux, liste…), ou qu'aucun lecteur ne peut ouvrir, arrête `make check` et `make conformance-profile` avec un message qui exige `CONFORMANCE_PROFILE=core|full`. Une valeur fournie l'emporte toujours ; une valeur autre que `core` ou `full` est refusée.
  - Pourquoi : quatre rondes ont montré qu'une lecture partielle du YAML (recherche de texte, puis lecteur en awk) laisse toujours une présentation qui trompe le profil (guillemets, style compact, indentation, fusions, ancres, étiquettes, chaînes multilignes échappées). Seul un analyseur complet lève la cause. `yq` est déjà l'outil du gabarit et Docker un prérequis du socle : aucun compte externe, version figée (D13).
  - L'option écartée : le lecteur en awk des rondes 6 et 7 (contournements trouvés à chaque ronde) ; attendre l'outil de la suite de conformité du lot 2 (défaut ouvert dans ce lot) ; exiger toujours `CONFORMANCE_PROFILE` (contredit GEN-5, qui déduit le profil du contrat).
  - Si vous refusez : il faut un autre analyseur YAML complet dans le projet généré (par exemple celui de la suite de conformité du lot 2), en gardant les cinquante contrats de GEN-5 comme test.
  - Où le voir : `template/starter.mk` (`STARTER_YQ`, `STARTER_YQ_IMAGE`, cibles `conformance` et `conformance-profile`), `tests/unit/test-starter-engine.sh` (GEN-5, lecture par Docker simulée puis réelle avec l'image figée), `docs/starter.md` du projet généré.
- 2026-11-26 — **`quality.full_test_cmd` vaut `make -f starter.mk check`, la suite de `make check` appelée directement** (constat P1 de la revue Codex, rondes 1 à 3). Copier ne voit pas les fichiers du projet au rendu : il ne peut pas savoir si un `Makefile` antérieur a été conservé, ni s'il possède déjà sa propre cible `check` (qui pourrait réussir sans rien contrôler). La commande configurée passe donc par `starter.mk`, dont les appels récursifs transmettent le fichier de tête : elle exécute toujours le garde `.env` et les contrôles des applications. Sur un projet neuf, elle lance exactement la même suite que `make check` (prouvé par comparaison des sorties), et le quality gate cite `make check` comme commande de suite complète (GEN-9). Écarté : `make check` comme commande configurée, qui pouvait échouer (pas de cible) ou réussir à tort (cible `check` du projet) après une activation sur un `Makefile` existant.

## Comportement attendu

- GEN-1 : `starter_code` est une question booléenne à défaut `false`, posée seulement si `back_tech` ou `front_tech` n'est pas `none` ; le manifeste de surface la déclare et la justification du bump mineur figure dans cette fiche.
- GEN-2 : avec `starter_code=true`, `copier copy` génère `apps/api` si `back_tech` est choisi, `apps/mobile` ou `apps/web` selon `front_tech`, `apps/api/openapi.yaml` (le contrat seul, sans code back, si seul un front est choisi) et `packages/api-client` dès qu'un front est choisi, `infra/`, `Makefile` et `.env.example` ; sans `starter_code`, aucun de ces chemins n'apparaît.
- GEN-3 : le code de départ est généré une seule fois ; code modifié puis update, fichier d'exemple supprimé puis update, projet sans code puis `starter_code` activé à l'update se comportent comme décrit au cahier (intact et sans `.rej` ; non recréé ; code créé).
- GEN-4 : les fichiers de code sont copiés tels quels ; seuls ceux qui portent le nom du projet sont des gabarits, et les accolades de JSX, Go ou Dart ne déclenchent aucun conflit Jinja.
- GEN-5 : le `Makefile` racine expose `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example` ; `check` enchaîne tous les contrôles bloquants des deux applications et sort en erreur au premier échec ; il déduit le profil de conformité de `apps/api/openapi.yaml` lu par un analyseur YAML (`yq` v4, local ou en image Docker figée : clé exacte `/v1/notes` dans la table `paths` ⇒ `full`, sinon `core`) ; une valeur `CONFORMANCE_PROFILE` fournie l'emporte ; un contrat illisible ou l'absence de lecteur arrête `make check` avec un message qui exige `CONFORMANCE_PROFILE`, sans jamais deviner.
- GEN-6 : `infra/compose.yaml` démarre PostgreSQL et le fournisseur d'identité de développement avec des données d'essai chargées et aucun secret réel.
- GEN-7 : les scopes `back` et `front` du projet généré reçoivent des `touches` cohérents avec `apps/api`, `apps/mobile`, `apps/web`, et les règles Cursor ciblent ces chemins.
- GEN-8 : un projet avec Git et CI activés reçoit `.github/workflows/app-ci.yml` qui exécute contrôle, tests, construction, audit des dépendances, dérive du contrat OpenAPI et détection de secrets.
- GEN-9 : quand le socle est présent, `.ai/quality/QUALITY_GATE.md` du projet cite `make check` comme commande de suite complète et `quality.full_test_cmd` lance cette même suite par `make -f starter.mk check`, y compris quand le projet a gardé son propre `Makefile`.
- Matrice CI (§ 9, point 2) : le gabarit porte un workflow de matrice des paires back × front et des cas « back seul » et « front seul », exécutable à vide, que les lots suivants remplissent.

## Contrats

- Question Copier publique ajoutée : `starter_code` (booléen, défaut `false`). Aucune valeur retirée.
- Chemins générés (D3) : `apps/api`, `apps/mobile`, `apps/web`, `packages/api-client`, `infra/`, `Makefile`, `.env.example` ; en plus : `starter.mk` (cibles, inclus par `Makefile`), `.gitignore` (ignore `.env`), `docs/starter.md`, fiches `starter-platform`, `starter-back`, `starter-front`, et avec Git et CI `.github/workflows/app-ci.yml` et `.github/dependabot.yml`.
- Marqueur de génération unique : `starter_code_generated: true` dans `.copier-answers.yml`, écrit par le gabarit du fichier de réponses dès que le code existe ; gelé par `tests/unit/test-surface-manifest.sh`.
- Contrat de cibles entre la racine et chaque application : `apps/api/Makefile` expose `lint test build audit dev migrate conformance remove-example` (`conformance` reçoit `CONFORMANCE_PROFILE`) ; `apps/web` ou `apps/mobile` exposent `lint test build audit dev remove-example` ; `packages/api-client/Makefile` expose `generate check`.
- Cibles du `Makefile` : `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example`.
- Pré-condition de `copier update` : un projet existant n'est jamais modifié sur ces chemins ; un projet sans code qui active `starter_code` reçoit le code.
- Erreur attendue : la première cible de `make check` qui échoue arrête l'enchaînement et le code de sortie est non nul.
- Erreur attendue : un contrat `apps/api/openapi.yaml` que `yq` ne lit pas comme une table avec une table `paths` (ou aucun lecteur YAML disponible), sans `CONFORMANCE_PROFILE` fourni, arrête `make check` (code non nul, message qui nomme la variable) ; aucun profil n'est deviné.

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
- Décisions ouvertes : aucune pour ce lot ; le lot 2 complète `infra/idp/` (émetteur de jetons, second émetteur).
- Points à revalider : version minimale de Copier (`_min_copier_version` 9.14.3) ; le job `copier-floor` de `starters-matrix.yml` le rejoue en CI.
- Le marqueur `starter_code_generated` est un contrat avec les projets générés : le retirer de `.copier-answers.yml` ferait regénérer le code à l'update suivant (les fichiers existants restent protégés par `_skip_if_exists`, un fichier supprimé serait recréé).

## Cross-refs

- `core/tech-stack-presets` : fournit `back_tech`, `front_tech` et les presets que le code de départ doit respecter (principe 1 du cahier).
- `core/starter-api-contract` : remplit `infra/` avec le fournisseur d'identité de développement et ajoute la suite de conformité.
- `core/starter-proof-and-docs` : remplit la matrice CI et rédige la traçabilité.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Implémentation du lot 03 du chantier (aic-dev, option de chantier autonome) : mécanisme GEN-3 par marqueur, code de départ, matrice CI ; preuve `tests/unit/test-starter-engine.sh`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-19 — Test `tests/unit/test-starter-engine.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-engine.sh` : la source candidate ne reçoit plus que `copier.yml` et `template/` (clone sans fichiers extraits, étiquettes publiées gardées), déclaration étendue à tout le modèle et étiquette `v[0-9]*` (registre « module → tests », `quality/gate-rapide`, lot 3) ; mêmes contrôles verts et mêmes volets sautés.
- 2026-12-25 (traversée par `quality/gate-rapide`) : `tests/unit/test-starter-engine.sh` lance ensemble ses entrées de matrice et ses scénarios de mise à jour ; aucun contrôle retiré.
