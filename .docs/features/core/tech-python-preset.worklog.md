# Worklog — core/tech-python-preset

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Preset de règles Python et valeur python de back_tech
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 4 : vérifié, PRE-1 à PRE-6 est cohérent avec les puces ; aucune modification de la fiche.

## 2026-11-26 — Plan d'implémentation (chantier autonome, lot 7)
- Exécution : chantier autonome, copie de travail jetable (branche `aic/core-socles-techniques-01`), aucun commit.
- Surfaces : `tests/unit/test-tech-stack-presets.sh` et `tests/unit/test-surface-manifest.sh` (tests d'abord) ; `template/.ai/rules/tech-python.md.jinja` ; `copier.yml` (valeur `python`, `_exclude`) ; `template/.ai/index.md.jinja` ; `template/README_AI_CONTEXT.md.jinja` ; `docs/variables.md` ; `examples/backend-python.yml` ; `MIGRATION.md` ; `CHANGELOG.md` ; `tests/smoke-test.sh` ; `.ai/scripts/check-dogfood-drift.sh`.
- Ordre : tests (constat du rouge) → preset → `copier.yml` → index et README du gabarit → docs et exemple → smoke-test et dogfood → vérifications.
- Conventions lues : modèle du lot 0 (commit `4ff81f6` : `tech-go.md.jinja`, `stack-auth.md.jinja`, `copier.yml`, tests, docs), `template/.ai/review/tech/python.md.jinja` (cohérent, non modifié), `.ai/rules/utility-reuse.md`, `CONTRIBUTING.md` « Ajouter un preset technique ».

## 2026-11-26 — Revue Codex, ronde 0
- `adverse-review.sh --author=claude --adverse=codex --model=gpt-6-astra --effort=high --staged`, niveau `risky`, `crossed: yes`, intégrité intacte, verdict « go avec réserves ». Preuve : `lot01-review/r0.md`.
- Constat 1 (major, corrigé) : les scénarios `upd-python-new` et `upd-python-keep` toléraient un plantage du nettoyage de Copier sans vérifier la version atteinte ; un update non abouti passait au vert. Correction : contrôle de `_commit` (`v999.0.0`, `v999.0.1`) après chaque update, comme les scénarios historiques. Preuve : l'assertion échoue sur un fichier de réponses resté à `v999.0.0` (simulation à la main), puis scénarios réels rejoués.
- Constat 2 (minor, réfuté) : le preset n'est pas décliné selon `commit_language`. La décision D12 vise la documentation du projet généré par les socles de code (lots 3 et suivants) ; aucun fichier `template/.ai/rules/*.md.jinja` n'utilise `commit_language`, et les quatre presets existants sont en français. Une version anglaise du seul preset Python casserait le socle commun et son test. Réserve conservée pour le mainteneur : une traduction des règles, si elle est voulue, concerne tous les presets à la fois.

## 2026-11-26 — Revue Codex, ronde 1 et vérifications
- Ronde 1 : `adverse-review.sh --staged --previous=<ronde 0>`, `crossed: yes`, intégrité intacte, verdict « go avec réserves » ; constats 1 (réfuté) et 2 (corrigé) levés, aucun nouveau défaut. Réserve de Codex : son bac à sable en lecture seule n'a pas pu exécuter les tests de rendu et de mise à jour (rejoués ici).
- Preuves : `test-tech-stack-presets.sh` vert après correction (deux updates réels, `_commit` contrôlé) ; `test-surface-manifest.sh` vert ; `check-feature-docs.sh --strict` vert ; `check-dogfood-drift.sh` vert avec le profil `python-react` ; `check-feature-freshness.sh --staged --strict` OK (lignes ajoutées aux worklogs core `dogfood-runtime-sync`, `template-engine`, `aic-surface-canonical`, `feature-index-cache`, `starter-proof-and-docs`).
- Non-régression : `BASELINE: preexisting reason=rouge-sur-base-et-branche` ; mêmes tests rouges sur `origin/claude/exciting-mayer-rfk4er` et sur la branche (environnement Git Bash du poste).
- Points à revalider : règles Python à relire par un praticien de la techno (PRE-6) ; `smoke-test.sh` non rejoué en entier sur ce poste (échec connu de `grep` sous charge) ; ses ajouts ont été vérifiés par un rendu manuel équivalent.

## 2026-11-26 — Revue de complétude Codex, ronde 0 : quatre manques
- Verdict `manques`. Constat 1 (majeur) : `asyncpg` direct admis mais arborescence, performance, tests d'intégration et `alembic check` supposent SQLAlchemy. Constat 2 (majeur) : seuil de couverture global alors que 80 % est exigé sur le métier et l'authentification. Constat 3 (mineur) : seconde mise à jour du même projet migré vers python non testée. Constat 4 (mineur) : `tech-python.md` absent des assertions négatives des cas sans Python.
- Corrections, tests d'abord. Constat 4 : fonction `rules_are` (comparaison exhaustive des règles tech rendues et attendues) appliquée aux 18 rendus de la matrice. Constat 3 : seconde update `v999.0.0` vers `v999.0.2` du projet `upd-python-new`, sans `back_tech`. Constats 1 et 2 : le test PRE-6 exige la déclinaison `asyncpg` direct dans huit sections et la commande `coverage report --fail-under=80` ciblée, sans `--cov-fail-under`.
- Rouge constaté : la suite s'arrête sur « Architecture ne décline pas la règle pour l'accès asyncpg direct » (`lot01-red2.txt`) ; l'ancien preset ne contient ni `coverage report` ni déclinaison (aucune ligne à trouver, la commande était `pytest --cov=src --cov-fail-under=80`).
- Preset corrigé : déclinaisons `asyncpg` direct (stack, architecture, structure, modularité, sécurité, performance, interdits, quality gate) ; migrations en SQL écrit à la main sans `alembic check`, vérifiées par aller-retour `downgrade base` / `upgrade head` et tests d'intégration ; couverture mesurée sur `src/app/*/service.py` et `src/app/auth/*`. Décisions datées dans la fiche.

## 2026-11-26 — Revue de complétude Codex, ronde 1 : quatre constats
- Verdict `manques` ; les corrections des constats 3 et 4 de la ronde 0 sont jugées présentes et pertinentes ; la commande de couverture est jugée syntaxiquement correcte (coverage.py, pytest-cov).
- Constat 1 (majeur, corrigé) : avec `asyncpg` direct, seules les requêtes « non triviales » étaient testées alors que le preset promettait de détecter toute dérive. Correction : avec `asyncpg` direct, toute requête, lecture simple comprise, est exécutée par un test contre le schéma migré ; test PRE-6 étendu.
- Constat 2 (majeur, réfuté comme défaut du lot) : la suite complète rouge est préexistante et identique sur la base ; preuve exécutable : `check-baseline-regression.sh --base=origin/claude/exciting-mayer-rfk4er` (ligne reportée plus bas). Le critère « suite complète verte » du § 10 ne peut être atteint sur ce poste sans corriger des tests hors périmètre ; dérogation à porter par le coordinateur, aucune modification de ce lot ne l'aggrave.
- Constat 3 (mineur, corrigé) : `asyncpg.create_pool(dsn, min_size=…, max_size=…)` (paramètres nommés).
- Constat 4 (mineur, corrigé) : assertions PRE-6 sur les commandes complètes : `pytest --cov=src/app --cov-report=`, une commande `coverage report --include=… --fail-under=80` par périmètre (services métier, authentification), rejet de `--omit` et de `--cov-fail-under` ; aller-retour `alembic downgrade base` puis `alembic upgrade head` contrôlé comme chaîne. Réserve notée par Codex traitée : un seuil par périmètre plutôt qu'un total commun.

## 2026-11-26 — Revue de complétude ronde 2, revue adverse du delta de correction et vérifications
- Complétude ronde 2 : `VERDICT: rien à ajouter` (les quatre constats de la ronde 1 corrigés ou réfutés, dont la suite complète rouge préexistante).
- Revue adverse du delta de correction : `adverse-review.sh --staged`, niveau `risky`, `crossed: yes`, intégrité intacte, verdict « go avec réserves », aucun défaut ; seule réserve, les rendus Copier non rejoués dans son bac à sable, rejoués ici. Preuve : `.docs/features/core/tech-python-preset/review/2026-11-26-d707d5e8.md`.
- Preuves : `test-tech-stack-presets.sh` vert (rc=0) sur le delta final, `test-surface-manifest.sh` vert, `check-feature-docs.sh --strict` vert, `check-feature-freshness.sh --staged --strict` OK ; `BASELINE: preexisting reason=rouge-sur-base-et-branche` (aucun nouvel échec).

## 2026-11-26 — code de départ (surface traversée)

- `copier.yml` : valeur `python` de `back_tech` inchangée ; elle reçoit son dossier provisoire `apps/api` dans le code de départ. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-12-01 — Trace du lot 10 (core/starter-flutter-app)

- `tests/unit/test-tech-stack-presets.sh` : seule la partie Flutter change (commandes bloquantes de `tech-flutter.md` alignées sur le socle Flutter, voir `core/tech-flutter-preset`) ; les contrôles des autres presets sont inchangés.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-tech-stack-presets.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `tech-python-preset/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Preset de règles Python et valeur `python` de `back_tech`.
- `tests/smoke-test.sh`, non rejoué en entier à la livraison du lot, est passé en entier à la clôture.
- Reporté : relecture des règles par un praticien Python (point à revalider de la fiche), non faite.

### Commit suggéré
docs(core): clôturer la fiche tech-python-preset

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-tech-stack-presets.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — renvoi sans le module regles

- Sans le module `regles`, la règle de la techno renvoie à `.ai/project/index.md` ; test adapté (`core/noyau-et-modules`).
