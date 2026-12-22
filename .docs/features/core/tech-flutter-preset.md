---
id: tech-flutter-preset
scope: core
title: Preset de règles Flutter et valeur flutter de front_tech
keywords:
  - preset de règles Flutter par scope front
  - ajouter la valeur flutter à front_tech
  - règles Flutter sur le socle de dix sections
  - règles Flutter mobile sur le socle commun
  - mise à jour d'un projet existant sans .rej
status: active
type: feature
description: "Preset de règles Flutter sur le socle de dix sections du lot 0 et valeur flutter de la question Copier front_tech, compatible avec copier update."
depends_on:
  - core/tech-stack-presets
touches:
  - copier.yml
  - template/.ai/rules/tech-flutter.md.jinja
  - template/.ai/index.md.jinja
  - template/README_AI_CONTEXT.md.jinja
  - tests/unit/test-tech-stack-presets.sh
  - template/.cursor/rules/front.mdc.jinja
touches_shared:
  - docs/variables.md
  - README.md
  - examples/*.yml
  - MIGRATION.md
  - CHANGELOG.md
  - tests/smoke-test.sh
  - tests/unit/test-surface-manifest.sh
  - .ai/scripts/check-dogfood-drift.sh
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
  step: "preset, valeur flutter, documentation et tests écrits ; revue Codex en cours"
  blockers: []
  resume_hint: "Revue Codex en boucle sans plafond (cahier § 11.2), adverse puis complétude, puis export de la preuve ; voir le worklog."
  updated: 2026-11-26
---

# Preset de règles Flutter et valeur flutter de front_tech

## Résumé

Ce lot écrit le preset de règles `tech-flutter.md` pour Flutter sur le socle de dix sections du lot 0 et ajoute la valeur `flutter` à la question Copier `front_tech`. Il livre des règles seulement : le code de départ correspondant est livré par le lot 10 (`core/starter-flutter-app`).

## Objectif

Le socle de code doit s'appuyer sur un preset de règles qui existe déjà : la règle est la spécification, le socle en est l'implémentation de référence (principe 1 du cahier). Ce lot ajoute la techno sans toucher aux réponses existantes, comme le lot 0 l'a fait pour Go et Expo.

## Périmètre

### Inclus

- Preset `tech-flutter.md` écrit sur les dix sections du socle commun du lot 0, dans l'ordre : Stack déclarée, Architecture, Structure des dossiers, Modularité, Réutilisabilité, Maintenabilité, Sécurité, Performance, Interdits explicites, Quality gate (sous-sections Commandes bloquantes, Seuil de tests minimum, Documentation à mettre à jour).
- Pile déclarée (§ 7) : Dart, organisation par feature, `go_router`, gestion d'état unique (Riverpod), `flutter_appauth`, `flutter_secure_storage`, client généré depuis OpenAPI, tests de widgets.
- Valeur `flutter` de `front_tech` et ligne `_exclude` correspondante, avec le repli sur `tech_profile` déjà en place.
- Rendu et référencement du preset dans `.ai/index.md` et `README_AI_CONTEXT.md`, protocole `stack-auth.md` rendu dès qu'une techno est choisie.
- Documentation (`docs/variables.md`), exemple, étape du smoke-test, note de `MIGRATION.md` et `CHANGELOG.md`.
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/.ai/rules/tech-flutter.md.jinja`.

### Hors périmètre

- Code de départ Flutter : lot 10 (`core/starter-flutter-app`).
- Contrat d'API, suite de conformité : lot 2 (`core/starter-api-contract`).
- Mécanique `starter_code`, `Makefile`, CI du projet : lot 1 (`core/starter-engine`).
- Retrait de `tech_profile` : prévu dans une version majeure ultérieure, hors de ce chantier.
- Règles Cursor ou skills spécifiques par techno : hors périmètre, comme au lot 0.

### Granularité / nommage

L'id nomme le livrable : le preset de règles de la techno et sa valeur de question, séparé du socle de code.

## Invariants

- Une réponse `tech_profile` existante garde tous ses fichiers de règles, sans réponse supplémentaire ni `.rej`, à la création comme après `copier update` ; aucune valeur existante de `front_tech` n'est retirée ni renommée.
- Aucune règle tech n'est rendue pour `back_tech=none` et `front_tech=none`.
- Le preset porte les dix sections du socle, dans l'ordre, et renvoie à `stack-auth.md` et `utility-reuse.md`.
- Une valeur de `front_tech` ne combine jamais deux technos.
- Le fichier de règles est chargé à la demande, jamais en Pack A.
- Toute règle citée par un fichier rendu existe dans ce rendu (verrou du lot 0).

## Décisions

- 2026-11-25 — Décision du cahier (D9) : technos couvertes, dans cet ordre : Go, Expo, .NET, React/Next, Python (FastAPI), Flutter. Chaque techno livre son preset de règles et son socle. Écarté : applications natives séparées (Swift et Kotlin), hors périmètre.
- 2026-11-25 — Décision du cahier (D11) : version mineure pour chaque lot (questions et valeurs ajoutées, rien de retiré). Le positionnement du README et `.ai/guardrails.md` sont mis à jour : « règles, et socle technique optionnel ». Raison : moratoire de surface, ajout compatible. Écarté : version majeure.
- 2026-11-25 — Décision du cahier (D12) : code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-25 — Décision du cahier (§ 7) : le preset Flutter est « à écrire » ; sa pile est celle de la ligne Flutter du tableau du § 7.
- 2026-11-26 — Décision de rédaction : les exigences du lot sont numérotées PRE-1 à PRE-7 dans cette fiche, le cahier n'en donnant pas pour un preset ; le lot 11 les reprend dans la table de traçabilité.
- 2026-11-26 — Décision de rédaction : le rendu actuel de `docs/design-system-registry.md` et `docs/atomic-design-map.md` suit `front_tech != none` ; il rendrait ces deux fichiers pour Flutter. Le lot tranche, à l'implémentation, si l'atomic design est pertinent pour Flutter (le registry l'est : REU-1) et ajuste les `_exclude` en conséquence. Squelettes DS React et Expo non étendus à Flutter sauf décision écrite ici.

- 2026-11-26 — Décision du coordinateur du chantier : ce lot ne livre que des règles, sans code de départ ; le critère « `make check` vert sur un rendu neuf » du § 10 est donc sans objet ici et revient au lot de code de la même techno. La preuve du lot est la suite complète du gabarit, la compatibilité `copier update` et la revue Codex.

- 2026-11-26 — Décision d'implémentation : Flutter reçoit les deux squelettes de design system (`docs/design-system-registry.md` et `docs/atomic-design-map.md`), comme React et Expo ; aucune ligne `_exclude` de ces fichiers n'est modifiée. Le registry est exigé par REU-1 ; la carte atomique est facultative dès 30 composants, comme dans le preset Expo. Écarté : exclure la seule carte atomique pour Flutter (une règle d'exclusion de plus, à tester, pour un fichier d'audit inoffensif).
- 2026-11-26 — Décision d'implémentation : le preset couvre iOS et Android seulement (le libellé de la valeur le dit) ; `flutter_appauth` ne fonctionne pas sur le web, toute autre cible est un écart à déclarer. Écarté : couvrir le web par un second mécanisme de session, hors de la pile du § 7.
- 2026-11-26 — Décision d'implémentation : le client d'API est généré par `openapi-generator-cli` (générateur `dart-dio`, complété par `build_runner`) dans `packages/api-client/`, et le contrôle « client à jour » régénère puis exige l'absence de différence (`git diff --exit-code`). Écarté : un générateur laissé au choix du projet (commande bloquante non vérifiable).
- 2026-11-26 — Décision d'implémentation : la frontière entre features est verrouillée par un test d'architecture Dart (`test/architecture_test.dart`) plutôt que par un outil tiers, pour ne pas ajouter de dépendance au § 7. Écarté : un paquet de lint d'imports.
- 2026-11-26 — Décision d'implémentation : le seuil de couverture de 80 % porte sur la logique métier et l'authentification (`application/`, `data/`, `domain/`, `core/auth/`) et est mesuré sur ce périmètre par `lcov --extract` puis `lcov --summary --fail-under-lines 80`. Écarté : un seuil global, qui ne mesure pas le périmètre exigé.
- 2026-11-26 — Décision d'implémentation : le preset retient une seule option par choix (`flutter_lints`, `.fvmrc`, `integration_test`) pour que chaque règle soit vérifiable. Écarté : « X ou Y » dans la pile.
- 2026-11-26 — Décision d'implémentation : `front.mdc` n'ajoute les chemins `apps/mobile/**` et `**/*.dart` à ses globs que pour `front_tech=flutter` ; la sortie rendue pour React et Expo reste identique (PRE-7). Écarté : élargir les globs de tous les rendus.
- 2026-11-26 — Décision d'implémentation : `examples/mobile-go-flutter.yml` est un nouvel exemple (Go et Flutter), sans toucher aux exemples existants. `README.md` rejoint `touches_shared` : sa table des presets liste les valeurs de `front_tech`.
- 2026-11-26 — Décision d'implémentation (revue Codex, ronde 0) : le preset reste en français quel que soit `commit_language`, comme les cinq autres presets. D12 vise la documentation du projet généré par les socles de code, pas les règles du gabarit. Écarté : décliner le seul preset Flutter en anglais (rupture du socle commun).
- 2026-11-26 — Décision d'implémentation (revue Codex, ronde 0) : les contrôles de dépendances sont `osv-scanner --lockfile=pubspec.lock` (vulnérabilités) et la recherche de `isDiscontinued` dans `dart pub outdated --json` (paquets abandonnés), tous deux bloquants ; le contrôle « client à jour » repose sur `git status --porcelain` plutôt que `git diff`. Écarté : relecture de `dart pub outdated` sans sortie en erreur (non bloquant).

## Comportement attendu

- PRE-1 : `tech-flutter.md` porte les dix sections du socle, dans l'ordre, avec les trois sous-sections du quality gate, et renvoie à `.ai/rules/stack-auth.md` et `.ai/rules/utility-reuse.md`.
- PRE-2 : `front_tech` accepte la valeur `flutter` ; le défaut reste `none` et les valeurs existantes sont inchangées.
- PRE-3 : avec `front_tech=flutter`, `.ai/rules/tech-flutter.md` et `.ai/rules/stack-auth.md` sont rendus et listés dans `.ai/index.md` ; aucun autre preset front n'est rendu.
- PRE-4 : un projet existant qui fait `copier update` ne reçoit aucune question bloquante ni `.rej` ; ses règles et réponses sont conservées, y compris celles dérivées de `tech_profile`.
- PRE-5 : la documentation (`docs/variables.md`, exemple, `MIGRATION.md`, `CHANGELOG.md`) et le contrôle de dérive du dogfood décrivent et vérifient la nouvelle valeur.
- PRE-6 : les règles du preset reflètent la pile du § 7 et listent des commandes bloquantes exécutables par le futur socle : `dart format`, `flutter analyze`, `flutter test`, contrôle des dépendances Dart, génération du client depuis OpenAPI.
- PRE-7 : la règle Cursor `front.mdc` prend en compte Flutter (chemins `apps/mobile`, étape design system) sans rien changer pour React et Expo.

## Contrats

- Question Copier publique étendue : `front_tech` gagne la valeur `flutter` (choix « flutter (Flutter/Dart — iOS et Android, stores) »). Aucune valeur retirée ; bump mineur (D11).
- Fichier rendu : `.ai/rules/tech-flutter.md`, plus `.ai/rules/stack-auth.md` ; listé dans `.ai/index.md` et `README_AI_CONTEXT.md`.
- Exclusion : la ligne `_exclude` du preset retombe sur `tech_profile` quand `front_tech` n'est pas définie (leçon du lot 0 : l'update rejoue l'ancien template avec les `_exclude` du nouveau).
- Socle du preset : dix sections ordonnées, contrôlées par `tests/unit/test-tech-stack-presets.sh`.

## Validation

- PRE-1 : `tests/unit/test-tech-stack-presets.sh`, volet « socle commun », vérifie les dix sections, leur ordre, les trois sous-sections et les renvois ; le test boucle sur tous les `tech-*.md.jinja`, le nouveau preset est donc contrôlé sans changer le test.
- PRE-2 : volet « une techno par scope » étendu : rendu avec `front_tech=flutter` et `tests/unit/test-surface-manifest.sh` vert avec la nouvelle valeur.
- PRE-3 : cas de matrice ajoutés à `test-tech-stack-presets.sh` (flutter × go, flutter × dotnet, flutter avec `back_tech=none`, flutter × python une fois le lot 7 livré) : fichiers rendus et référencés dans l'index, absence des autres presets.
- PRE-4 : scénarios `copier update` depuis la dernière étiquette publiée, en deux passes, avec et sans la nouvelle valeur : aucun `.rej`, réponses et règles conservées ; valeur forcée sur question sautée couverte comme au lot 0.
- PRE-5 : étape du smoke-test et `.ai/scripts/check-dogfood-drift.sh` exécutés avec la nouvelle valeur ; relecture des notes de migration.
- PRE-6 : vérification que chaque commande bloquante citée existe dans la pile du § 7 ; revue par un praticien de la techno (point à revalider).
- PRE-7 : test de rendu de `.cursor/rules/front.mdc` avec `front_tech=flutter` et avec `react` et `expo` (sortie inchangée pour ces deux-là).

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Déploiement / rollback

- Feature flag : aucun ; la valeur n'est rendue que si elle est choisie.
- Migration progressive : version mineure (D11), note dans `MIGRATION.md`.
- Plan de rollback : revert du commit ; les réponses existantes restent valides.
- Vérifications post-déploiement : `copier update` d'un projet de la dernière version publiée sans changement de règles.

## Risques

- Risques connus : le montage de `front_tech` repose sur trois comportements de Copier non documentés (un `when` qui relit sa propre réponse, un défaut dérivé d'une autre question pendant l'update, les `_exclude` nouveaux rejoués sur l'ancien template) ; prouvés au lot 0 sur Copier 9.19.1, à rejouer ici.
- Décisions ouvertes : traitement de `docs/atomic-design-map.md` et des squelettes DS pour Flutter (voir Décisions).
- Points à revalider : règles Flutter à relire par un praticien de la techno, comme au lot 0.

## Cross-refs

- `core/tech-stack-presets` : socle de dix sections, `stack-auth.md`, `_exclude` et tests que ce lot étend.
- `core/starter-flutter-app` (lot 10) : socle de code qui rend ce preset exécutable.
- `core/starter-flutter-app` (lot 10) dépend de ce lot ; `core/starter-proof-and-docs` (lot 11) y référence la valeur `flutter`.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-19 — Test `tests/unit/test-tech-stack-presets.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-tech-stack-presets.sh` : la source candidate ne reçoit plus que `copier.yml` et `template/` (clone sans fichiers extraits, étiquettes publiées gardées), déclaration étendue à tout le modèle (registre « module → tests », `quality/gate-rapide`, lot 3) ; mêmes contrôles verts et mêmes volets sautés.
