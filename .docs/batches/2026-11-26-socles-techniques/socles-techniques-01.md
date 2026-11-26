---
id: socles-techniques-01
scope: core
title: "Lot 7 du cahier — preset de règles Python et valeur python"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/24
feature: core/tech-python-preset
rounds: 6
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 7 du cahier — preset de règles Python et valeur python

Lot 01 du chantier `2026-11-26-socles-techniques`, fiche `core/tech-python-preset`, périmètre `core`, branche de lot `aic/core-socles-techniques-01`.

## Couverture

- `core/tech-python-preset#attendu-1` : PRE-1 : `tech-python.md` porte les dix sections du socle, dans l'ordre, avec les trois sous-sections du quality gate, et renvoie à `.ai/rules/stack-auth.md` et
- `core/tech-python-preset#attendu-2` : PRE-2 : `back_tech` accepte la valeur `python` ; le défaut reste `none` et les valeurs existantes sont inchangées.
- `core/tech-python-preset#attendu-3` : PRE-3 : avec `back_tech=python`, `.ai/rules/tech-python.md` et `.ai/rules/stack-auth.md` sont rendus et listés dans `.ai/index.md` ; aucun autre preset back n'
- `core/tech-python-preset#attendu-4` : PRE-4 : un projet existant qui fait `copier update` ne reçoit aucune question bloquante ni `.rej` ; ses règles et réponses sont conservées, y compris celles
- `core/tech-python-preset#attendu-5` : PRE-5 : la documentation (`docs/variables.md`, exemple, `MIGRATION.md`, `CHANGELOG.md`) et le contrôle de dérive du dogfood décrivent et vérifient la nouvel
- `core/tech-python-preset#attendu-6` : PRE-6 : les règles du preset reflètent la pile du § 7 et listent des commandes bloquantes exécutables par le futur socle : `ruff` (formatage et analyse), `m
- `core/tech-python-preset#validation-1` : PRE-1 : `tests/unit/test-tech-stack-presets.sh`, volet « socle commun », vérifie les dix sections, leur ordre, les trois sous-sections et les renvois ; le te
- `core/tech-python-preset#validation-2` : PRE-2 : volet « une techno par scope » étendu : rendu avec `back_tech=python` et `tests/unit/test-surface-manifest.sh` vert avec la nouvelle valeur.
- `core/tech-python-preset#validation-3` : PRE-3 : cas de matrice ajoutés à `test-tech-stack-presets.sh` (python seul côté back, python × react, python × expo, python avec `front_tech=none`) : fich
- `core/tech-python-preset#validation-4` : PRE-4 : scénarios `copier update` depuis la dernière étiquette publiée, en deux passes, avec et sans la nouvelle valeur : aucun `.rej`, réponses et règles
- `core/tech-python-preset#validation-5` : PRE-5 : étape du smoke-test et `.ai/scripts/check-dogfood-drift.sh` exécutés avec la nouvelle valeur ; relecture des notes de migration.
- `core/tech-python-preset#validation-6` : PRE-6 : vérification que chaque commande bloquante citée existe dans la pile du § 7 ; revue par un praticien de la techno (point à revalider).

## Fait

- Le preset de règles `tech-python.md` est écrit sur les dix sections du socle commun, avec la pile du § 7 (FastAPI, Pydantic v2, SQLAlchemy 2 asynchrone ou asyncpg, Alembic, pytest, ruff, mypy strict, uv, pip-audit).
- La question `back_tech` accepte la valeur `python`, avec une exclusion qui retombe sur `tech_profile` pour les projets existants.
- L'index et le README du projet généré, `docs/variables.md`, `README.md`, `MIGRATION.md`, `CHANGELOG.md` et un nouvel exemple `examples/backend-python.yml` décrivent la nouvelle valeur.
- Le smoke-test, le contrôle de dérive du dogfood et le manifeste de surface connaissent la nouvelle valeur.

## Vérifié

- Le test des presets est vert : rendus Python seul, avec React, avec Expo et sans front, valeur forcée sur question sautée, et mise à jour depuis v1.20.0 avec et sans la valeur `python`, sans fichier `.rej`.
- Le manifeste de surface, le contrôle strict de la fiche, le contrôle de dérive et le contrôle de fraîcheur des fiches sont verts.
- La non-régression compare la base et la branche : les mêmes tests échouent des deux côtés, pour des raisons propres à ce poste Windows.
- Codex (gpt-6-astra, niveau élevé) a rendu « go avec réserves » en deux rondes sur la revue adverse ; son constat majeur (des scénarios de mise à jour qui pouvaient réussir sans que la mise à jour ait abouti) est corrigé.
- La revue de complétude Codex (seconde question du § 11.2) a relevé quatre manques puis quatre autres ; tous sont corrigés ou réfutés, et elle conclut « rien à ajouter » à la troisième ronde. La revue adverse du delta de correction rend « go avec réserves », sans défaut ouvert.
- La seconde mise à jour du même projet migré vers Python, et la comparaison exhaustive des règles rendues sur 18 cas de la matrice, sont testées et vertes.

## Non vérifié

- Le smoke-test complet n'a pas tourné sur ce poste (plantage de `grep` sous Windows) ; le bloc ajouté a été vérifié à la main.
- La CI GitHub n'a pas tourné : aucun job ne démarre tant que la facturation du compte est en échec.
- Les règles Python n'ont pas été relues par un praticien de la techno.

## Décisions

- La question : Où se trouvent les dossiers décrits par le preset ?
- Le choix retenu : Les chemins sont relatifs à la racine de l'API (`src/app/`), qui sera `apps/api/` dans un socle généré.
- Pourquoi : Le preset sert aussi aux projets sans socle de code.
- L'option écartée : Figer `apps/api/` dans tous les chemins du preset.
- Si vous refusez : Les chemins du preset sont réécrits avec `apps/api/` en dur.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

- La question : Faut-il citer `import-linter` comme commande bloquante, alors qu'il n'est pas dans la ligne Python du § 7 ?
- Le choix retenu : Oui, il contrôle les frontières entre couches.
- Pourquoi : La règle d'architecture impose un contrôle automatique des frontières, que la revue seule ne garantit pas.
- L'option écartée : Laisser le contrôle des frontières à la revue humaine.
- Si vous refusez : La commande est retirée et la règle d'architecture ne s'appuie plus que sur la revue.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

- La question : SQLAlchemy 2 asynchrone ou asyncpg ?
- Le choix retenu : Les deux sont admis, un seul par projet, nommé dans les règles du scope back ; chaque section du preset décline la règle pour les deux accès.
- Pourquoi : Le cahier renvoie ce choix au lot 8, celui du code de départ.
- L'option écartée : Retirer asyncpg direct et n'imposer que SQLAlchemy.
- Si vous refusez : Le preset n'admet plus que SQLAlchemy, et le lot 8 perd ce choix.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

- La question : Comment vérifier les migrations quand le projet utilise asyncpg direct, sans modèles SQLAlchemy ?
- Le choix retenu : Les migrations sont écrites en SQL à la main ; elles sont vérifiées par un aller-retour `alembic downgrade base` puis `alembic upgrade head`, et chaque requête est exécutée par un test d'intégration contre le schéma migré.
- Pourquoi : `alembic check` compare la base à des modèles SQLAlchemy, absents dans ce cas.
- L'option écartée : Garder `alembic check` pour tous les projets.
- Si vous refusez : Les projets asyncpg direct n'ont plus de vérification de migration prescrite.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

- La question : Comment imposer 80 % de couverture sur la logique métier et l'authentification ?
- Le choix retenu : Deux commandes bloquantes mesurent chacune son périmètre (`coverage report --include=... --fail-under=80`), et le seuil global est retiré.
- Pourquoi : Un seuil global laisse une bonne couverture ailleurs masquer une couverture faible des parties sensibles.
- L'option écartée : Garder aussi le seuil global, ou un seul seuil sur les deux périmètres réunis.
- Si vous refusez : Le seuil redevient global et ne garantit plus la couverture des parties sensibles.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

- La question : Le critère « suite complète verte » du § 10 peut-il être tenu sur ce poste ?
- Le choix retenu : Non : la preuve retenue est la non-régression (`BASELINE: preexisting reason=rouge-sur-base-et-branche`), les mêmes tests échouant déjà sur la base, et la CI GitHub reste à faire tourner.
- Pourquoi : Les échecs viennent du poste Windows (plantage de `grep`, outils absents), pas du lot.
- L'option écartée : Bloquer le lot jusqu'à une suite entièrement verte.
- Si vous refusez : Le lot attend une machine où la suite complète est verte, ou la CI GitHub.
- Où le voir : https://github.com/qhuy/ai_context/pull/24

- La question : Le preset doit-il suivre la langue choisie par `commit_language` ?
- Le choix retenu : Non, il reste en français, comme les quatre autres presets.
- Pourquoi : La décision D12 vise la documentation du projet généré par les socles de code, pas les règles.
- L'option écartée : Traduire le preset selon `commit_language`.
- Si vous refusez : Il faut traduire ce preset et les quatre autres dans un lot dédié.
- Où le voir : `.docs/features/core/tech-python-preset.md` (Décisions), https://github.com/qhuy/ai_context/pull/24

- La question : Comment satisfaire le contrôle strict de fraîcheur, qui demande de noter le changement dans les fiches qui partagent les fichiers touchés ?
- Le choix retenu : Une ligne a été ajoutée au journal de cinq fiches du même périmètre `core` ; aucune fiche d'un autre périmètre n'a été touchée.
- Pourquoi : C'est le geste prévu par le contrôle, sans sortir du périmètre du lot.
- L'option écartée : Écrire aussi dans les fiches `product/readme-positioning`, `quality/smoke-test` et `workflow/aic-dev-skill`.
- Si vous refusez : Les cinq lignes de journal sont retirées et le contrôle de fraîcheur strict échoue.
- Où le voir : journaux `.docs/features/core/*.worklog.md`, https://github.com/qhuy/ai_context/pull/24

## À vérifier avant fusion

- Relancer la CI de la PR une fois la facturation GitHub réglée, et vérifier qu'elle est verte : https://github.com/qhuy/ai_context/pull/24
- Faire relire les règles Python par un praticien de la techno : `template/.ai/rules/tech-python.md.jinja`.

## Signalements

- Les fiches `product/readme-positioning`, `quality/smoke-test` et `workflow/aic-dev-skill` partagent des fichiers touchés par ce lot ; elles n'ont pas été modifiées, faute de droit sur leur périmètre.
