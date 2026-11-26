---
id: socles-techniques-02
scope: core
title: "Lot 9 du cahier — preset de règles Flutter et valeur flutter"
status: running
depends_on:
  - socles-techniques-01
feature: core/tech-flutter-preset
rounds: 0
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 9 du cahier — preset de règles Flutter et valeur flutter

Lot 02 du chantier `2026-11-26-socles-techniques`, fiche `core/tech-flutter-preset`, périmètre `core`, branche de lot `aic/core-socles-techniques-02`.

## Couverture

- `core/tech-flutter-preset#attendu-1` : PRE-1 : `tech-flutter.md` porte les dix sections du socle, dans l'ordre, avec les trois sous-sections du quality gate, et renvoie à `.ai/rules/stack-auth.md` e
- `core/tech-flutter-preset#attendu-2` : PRE-2 : `front_tech` accepte la valeur `flutter` ; le défaut reste `none` et les valeurs existantes sont inchangées.
- `core/tech-flutter-preset#attendu-3` : PRE-3 : avec `front_tech=flutter`, `.ai/rules/tech-flutter.md` et `.ai/rules/stack-auth.md` sont rendus et listés dans `.ai/index.md` ; aucun autre preset fron
- `core/tech-flutter-preset#attendu-4` : PRE-4 : un projet existant qui fait `copier update` ne reçoit aucune question bloquante ni `.rej` ; ses règles et réponses sont conservées, y compris celles
- `core/tech-flutter-preset#attendu-5` : PRE-5 : la documentation (`docs/variables.md`, exemple, `MIGRATION.md`, `CHANGELOG.md`) et le contrôle de dérive du dogfood décrivent et vérifient la nouvel
- `core/tech-flutter-preset#attendu-6` : PRE-6 : les règles du preset reflètent la pile du § 7 et listent des commandes bloquantes exécutables par le futur socle : `dart format`, `flutter analyze`,
- `core/tech-flutter-preset#attendu-7` : PRE-7 : la règle Cursor `front.mdc` prend en compte Flutter (chemins `apps/mobile`, étape design system) sans rien changer pour React et Expo.
- `core/tech-flutter-preset#validation-1` : PRE-1 : `tests/unit/test-tech-stack-presets.sh`, volet « socle commun », vérifie les dix sections, leur ordre, les trois sous-sections et les renvois ; le te
- `core/tech-flutter-preset#validation-2` : PRE-2 : volet « une techno par scope » étendu : rendu avec `front_tech=flutter` et `tests/unit/test-surface-manifest.sh` vert avec la nouvelle valeur.
- `core/tech-flutter-preset#validation-3` : PRE-3 : cas de matrice ajoutés à `test-tech-stack-presets.sh` (flutter × go, flutter × dotnet, flutter avec `back_tech=none`, flutter × python une fois le 
- `core/tech-flutter-preset#validation-4` : PRE-4 : scénarios `copier update` depuis la dernière étiquette publiée, en deux passes, avec et sans la nouvelle valeur : aucun `.rej`, réponses et règles
- `core/tech-flutter-preset#validation-5` : PRE-5 : étape du smoke-test et `.ai/scripts/check-dogfood-drift.sh` exécutés avec la nouvelle valeur ; relecture des notes de migration.
- `core/tech-flutter-preset#validation-6` : PRE-6 : vérification que chaque commande bloquante citée existe dans la pile du § 7 ; revue par un praticien de la techno (point à revalider).
- `core/tech-flutter-preset#validation-7` : PRE-7 : test de rendu de `.cursor/rules/front.mdc` avec `front_tech=flutter` et avec `react` et `expo` (sortie inchangée pour ces deux-là).
