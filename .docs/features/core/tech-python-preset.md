---
id: tech-python-preset
scope: core
title: Preset de règles Python et valeur python de back_tech
keywords:
  - preset de règles Python par scope back
  - ajouter la valeur python à back_tech
  - règles Python sur le socle de dix sections
  - règles Python FastAPI sur le socle commun
  - mise à jour d'un projet existant sans .rej
status: done
type: feature
description: "Preset de règles Python sur le socle de dix sections du lot 0 et valeur python de la question Copier back_tech, compatible avec copier update."
depends_on:
  - core/tech-stack-presets
touches:
  - copier.yml
  - template/.ai/rules/tech-python.md.jinja
  - template/.ai/index.md.jinja
  - template/README_AI_CONTEXT.md.jinja
  - tests/unit/test-tech-stack-presets.sh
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
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-16"
  updated: 2026-12-16
---

# Preset de règles Python et valeur python de back_tech

## Résumé

Ce lot écrit le preset de règles `tech-python.md` pour Python sur le socle de dix sections du lot 0 et ajoute la valeur `python` à la question Copier `back_tech`. Il livre des règles seulement : le code de départ correspondant est livré par le lot 8 (`core/starter-python-api`).

## Objectif

Le socle de code doit s'appuyer sur un preset de règles qui existe déjà : la règle est la spécification, le socle en est l'implémentation de référence (principe 1 du cahier). Ce lot ajoute la techno sans toucher aux réponses existantes, comme le lot 0 l'a fait pour Go et Expo.

## Périmètre

### Inclus

- Preset `tech-python.md` écrit sur les dix sections du socle commun du lot 0, dans l'ordre : Stack déclarée, Architecture, Structure des dossiers, Modularité, Réutilisabilité, Maintenabilité, Sécurité, Performance, Interdits explicites, Quality gate (sous-sections Commandes bloquantes, Seuil de tests minimum, Documentation à mettre à jour).
- Pile déclarée (§ 7) : FastAPI, Pydantic v2, SQLAlchemy 2 asynchrone ou `asyncpg`, Alembic, `pytest`, `ruff`, `mypy` strict, `uv` pour les dépendances.
- Valeur `python` de `back_tech` et ligne `_exclude` correspondante, avec le repli sur `tech_profile` déjà en place.
- Rendu et référencement du preset dans `.ai/index.md` et `README_AI_CONTEXT.md`, protocole `stack-auth.md` rendu dès qu'une techno est choisie.
- Documentation (`docs/variables.md`), exemple, étape du smoke-test, note de `MIGRATION.md` et `CHANGELOG.md`.
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/.ai/rules/tech-python.md.jinja`.

### Hors périmètre

- Code de départ Python : lot 8 (`core/starter-python-api`).
- Contrat d'API, suite de conformité : lot 2 (`core/starter-api-contract`).
- Mécanique `starter_code`, `Makefile`, CI du projet : lot 1 (`core/starter-engine`).
- Retrait de `tech_profile` : prévu dans une version majeure ultérieure, hors de ce chantier.
- Règles Cursor ou skills spécifiques par techno : hors périmètre, comme au lot 0.

### Granularité / nommage

L'id nomme le livrable : le preset de règles de la techno et sa valeur de question, séparé du socle de code.

## Invariants

- Une réponse `tech_profile` existante garde tous ses fichiers de règles, sans réponse supplémentaire ni `.rej`, à la création comme après `copier update` ; aucune valeur existante de `back_tech` n'est retirée ni renommée.
- Aucune règle tech n'est rendue pour `back_tech=none` et `front_tech=none`.
- Le preset porte les dix sections du socle, dans l'ordre, et renvoie à `stack-auth.md` et `utility-reuse.md`.
- Une valeur de `back_tech` ne combine jamais deux technos.
- Le fichier de règles est chargé à la demande, jamais en Pack A.
- Toute règle citée par un fichier rendu existe dans ce rendu (verrou du lot 0).

## Décisions

- 2026-11-25 — Décision du cahier (D9) : technos couvertes, dans cet ordre : Go, Expo, .NET, React/Next, Python (FastAPI), Flutter. Chaque techno livre son preset de règles et son socle. Écarté : applications natives séparées (Swift et Kotlin), hors périmètre.
- 2026-11-25 — Décision du cahier (D11) : version mineure pour chaque lot (questions et valeurs ajoutées, rien de retiré). Le positionnement du README et `.ai/guardrails.md` sont mis à jour : « règles, et socle technique optionnel ». Raison : moratoire de surface, ajout compatible. Écarté : version majeure.
- 2026-11-25 — Décision du cahier (D12) : code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-25 — Décision du cahier (§ 7) : le preset Python est « à écrire » ; sa pile est celle de la ligne Python du tableau du § 7, et SQLAlchemy asynchrone ou `asyncpg` est tranché au lot 8.
- 2026-11-26 — Décision de rédaction : les exigences du lot sont numérotées PRE-1 à PRE-6 dans cette fiche, le cahier n'en donnant pas pour un preset ; le lot 11 les reprend dans la table de traçabilité.
- 2026-11-26 — Décision de rédaction : le gabarit contient déjà `template/.ai/review/tech/python.md.jinja` (revue applicative Python) ; il est lu pour cohérence, non modifié par ce lot sauf contradiction constatée.

- 2026-11-26 — Décision du coordinateur du chantier : ce lot ne livre que des règles, sans code de départ ; le critère « `make check` vert sur un rendu neuf » du § 10 est donc sans objet ici et revient au lot de code de la même techno. La preuve du lot est la suite complète du gabarit, la compatibilité `copier update` et la revue Codex.
- 2026-11-26 — Décision d'implémentation : la section « Structure des dossiers » décrit l'API relativement à sa racine (`apps/api/` dans un socle généré, D3) avec un paquet `src/app/` ; le lot 8 construit l'arborescence réelle et la compare à cette section (ARC-1). Écarté : fixer `apps/api/` dans les chemins du preset, qui serait faux pour un projet qui n'utilise pas le socle de code.
- 2026-11-26 — Décision d'implémentation : le preset cite `import-linter` (`lint-imports`) comme commande bloquante, bien qu'absent de la ligne Python du § 7, parce que l'exigence ARC-2 impose un contrôle statique des frontières propre à la techno. Écarté : s'en remettre à la revue seule.
- 2026-11-26 — Décision d'implémentation : SQLAlchemy 2 asynchrone et `asyncpg` direct restent tous deux admis, un seul par projet, nommé dans les règles du scope back (le § 7 renvoie le choix au lot 8). Écarté : trancher ici.
- 2026-11-26 — Décision d'implémentation (revue de complétude Codex, ronde 0) : puisque les deux accès restent admis, chaque règle qui suppose SQLAlchemy porte sa déclinaison `asyncpg` direct (arborescence, transaction, paramètres `$1`, pool, N+1, tests d'intégration). Pour les migrations, `alembic check` exige des métadonnées SQLAlchemy : avec `asyncpg` direct, les révisions sont du SQL écrit à la main et la vérification est l'aller-retour `downgrade base` puis `upgrade head` plus les tests d'intégration des repositories. Écarté : retirer `asyncpg` direct du preset pour n'imposer que SQLAlchemy, qui trancherait à la place du lot 8 et contredirait le § 7.
- 2026-11-26 — Décision d'implémentation (revue de complétude Codex, ronde 0) : le seuil de 80 % est mesuré par une commande bloquante ciblée, deux commandes `coverage report --include="src/app/*/service.py" --fail-under=80` et `coverage report --include="src/app/auth/*" --fail-under=80` après `pytest --cov=src/app --cov-report=` (un seuil par périmètre, pas un total commun). Le seuil global `--cov-fail-under=80` sur `src` est retiré : il laissait une bonne couverture du reste masquer un métier ou une authentification mal couverts. Écarté : conserver le seuil global en plus, qui bloquerait sur des modules que la fiche n'exige pas.
- 2026-11-26 — Décision d'implémentation : l'exemple est un nouveau fichier `examples/backend-python.yml` (back seul, scope `backend`), sans toucher aux exemples existants. `README.md` rejoint `touches_shared` : sa table des presets liste les valeurs de `back_tech`, comme au lot 0. Écarté : laisser le README sans la valeur.
- 2026-11-26 — Décision d'implémentation : les commandes bloquantes passent par `uv run` ; `pip-audit` audite l'environnement synchronisé depuis `uv.lock` ; `alembic check` complète la montée de migration rejouée deux fois. Le seuil de couverture de 80 % reprend QLT-2.
- 2026-11-26 — Décision d'implémentation (revue Codex, ronde 0) : le preset reste en français quel que soit `commit_language`, comme les quatre presets existants. D12 vise la documentation du projet généré par les socles de code, pas les règles du gabarit. Écarté : décliner le seul preset Python en anglais (rupture du socle commun).

## Comportement attendu

- PRE-1 : `tech-python.md` porte les dix sections du socle, dans l'ordre, avec les trois sous-sections du quality gate, et renvoie à `.ai/rules/stack-auth.md` et `.ai/rules/utility-reuse.md`.
- PRE-2 : `back_tech` accepte la valeur `python` ; le défaut reste `none` et les valeurs existantes sont inchangées.
- PRE-3 : avec `back_tech=python`, `.ai/rules/tech-python.md` et `.ai/rules/stack-auth.md` sont rendus et listés dans `.ai/index.md` ; aucun autre preset back n'est rendu.
- PRE-4 : un projet existant qui fait `copier update` ne reçoit aucune question bloquante ni `.rej` ; ses règles et réponses sont conservées, y compris celles dérivées de `tech_profile`.
- PRE-5 : la documentation (`docs/variables.md`, exemple, `MIGRATION.md`, `CHANGELOG.md`) et le contrôle de dérive du dogfood décrivent et vérifient la nouvelle valeur.
- PRE-6 : les règles du preset reflètent la pile du § 7 et listent des commandes bloquantes exécutables par le futur socle : `ruff` (formatage et analyse), `mypy` strict, `pytest`, `pip-audit`, `uv` pour le verrouillage.

## Contrats

- Question Copier publique étendue : `back_tech` gagne la valeur `python` (choix « python (Python/FastAPI — API typée, hébergement léger) »). Aucune valeur retirée ; bump mineur (D11).
- Fichier rendu : `.ai/rules/tech-python.md`, plus `.ai/rules/stack-auth.md` ; listé dans `.ai/index.md` et `README_AI_CONTEXT.md`.
- Exclusion : la ligne `_exclude` du preset retombe sur `tech_profile` quand `back_tech` n'est pas définie (leçon du lot 0 : l'update rejoue l'ancien template avec les `_exclude` du nouveau).
- Socle du preset : dix sections ordonnées, contrôlées par `tests/unit/test-tech-stack-presets.sh`.

## Validation

- PRE-1 : `tests/unit/test-tech-stack-presets.sh`, volet « socle commun », vérifie les dix sections, leur ordre, les trois sous-sections et les renvois ; le test boucle sur tous les `tech-*.md.jinja`, le nouveau preset est donc contrôlé sans changer le test.
- PRE-2 : volet « une techno par scope » étendu : rendu avec `back_tech=python` et `tests/unit/test-surface-manifest.sh` vert avec la nouvelle valeur.
- PRE-3 : cas de matrice ajoutés à `test-tech-stack-presets.sh` (python seul côté back, python × react, python × expo, python avec `front_tech=none`) : fichiers rendus et référencés dans l'index, absence des autres presets. Une comparaison exhaustive (règles tech rendues = règles attendues) couvre les 18 rendus de la matrice, ce qui prouve aussi l'absence de `tech-python.md` quand une autre techno ou aucune est choisie.
- PRE-4 : scénarios `copier update` depuis la dernière étiquette publiée, en deux passes, avec et sans la nouvelle valeur : aucun `.rej`, réponses et règles conservées ; valeur forcée sur question sautée couverte comme au lot 0. Le projet qui adopte `python` à l'update subit ensuite une seconde mise à jour sans redonner `back_tech` : réponse, règles, `_commit` et absence de `.rej` sont contrôlés.
- PRE-5 : étape du smoke-test et `.ai/scripts/check-dogfood-drift.sh` exécutés avec la nouvelle valeur ; relecture des notes de migration.
- PRE-6 : vérification que chaque commande bloquante citée existe dans la pile du § 7 ; le test contrôle aussi la commande de couverture ciblée (services métier et authentification, seuil 80 %, aucun seuil global) et la déclinaison `asyncpg` direct de chaque section qui suppose SQLAlchemy, dont les migrations ; revue par un praticien de la techno (point à revalider).

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Déploiement / rollback

- Feature flag : aucun ; la valeur n'est rendue que si elle est choisie.
- Migration progressive : version mineure (D11), note dans `MIGRATION.md`.
- Plan de rollback : revert du commit ; les réponses existantes restent valides.
- Vérifications post-déploiement : `copier update` d'un projet de la dernière version publiée sans changement de règles.

## Risques

- Risques connus : le montage de `back_tech` repose sur trois comportements de Copier non documentés (un `when` qui relit sa propre réponse, un défaut dérivé d'une autre question pendant l'update, les `_exclude` nouveaux rejoués sur l'ancien template) ; prouvés au lot 0 sur Copier 9.19.1, à rejouer ici.
- Décisions ouvertes : faut-il rendre `stack-fullstack-dotnet-react.md` pour d'autres paires ? Non : ce contrat reste propre à .NET × React ; la compatibilité des paires est portée par `stack-auth.md` (lot 0).
- Points à revalider : règles Python à relire par un praticien de la techno, comme au lot 0.

## Cross-refs

- `core/tech-stack-presets` : socle de dix sections, `stack-auth.md`, `_exclude` et tests que ce lot étend.
- `core/starter-python-api` (lot 8) : socle de code qui rend ce preset exécutable.
- `core/starter-python-api` (lot 8) dépend de ce lot ; `core/starter-proof-and-docs` (lot 11) y référence la valeur `python`.

## Historique / décisions

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : `copier.yml` et README du gabarit : barrière TFVC seulement ; préréglage inchangé.
- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-19 — Test `tests/unit/test-tech-stack-presets.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-19 — `tests/unit/test-tech-stack-presets.sh` : dépôt source cloné avec `maintenance.auto=false` et fin du journal de Copier affichée en cas d'échec ; aucun changement du preset (cause : `quality/gate-rapide`, journal du 2026-12-19).
- 2026-12-20 — Test `tests/unit/test-tech-stack-presets.sh` : la source candidate ne reçoit plus que `copier.yml` et `template/` (clone sans fichiers extraits, étiquettes publiées gardées), déclaration étendue à tout le modèle (registre « module → tests », `quality/gate-rapide`, lot 3) ; mêmes contrôles verts et mêmes volets sautés.
- 2026-12-22 — préparation de la version 2.0.0 : le retrait annoncé « en v2 » dans cette fiche est reporté à une version majeure ultérieure ; aucun changement de comportement.
