---
id: socles-techniques-01
scope: core
title: "Lot 7 du cahier — preset de règles Python et valeur python"
status: running
feature: core/tech-python-preset
rounds: 0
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
