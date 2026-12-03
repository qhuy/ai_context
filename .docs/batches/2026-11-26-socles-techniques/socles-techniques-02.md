---
id: socles-techniques-02
scope: core
title: "Lot 9 du cahier — preset de règles Flutter et valeur flutter"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/25
depends_on:
  - socles-techniques-01
feature: core/tech-flutter-preset
rounds: 14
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

## Fait

- Le preset de règles `tech-flutter.md` est écrit sur les dix sections du socle commun, avec la pile du § 7, une couverture mesurée par périmètre, un contrôle des vulnérabilités et un client d'API généré.
- La question `front_tech` accepte la valeur `flutter`, avec une exclusion qui retombe sur `tech_profile` pour les projets existants.
- La règle Cursor `front.mdc` prend en compte Flutter sans rien changer pour React et Expo.
- L'index et le README du projet généré, `docs/variables.md`, `README.md`, `MIGRATION.md`, `CHANGELOG.md`, un nouvel exemple `examples/mobile-go-flutter.yml`, le smoke-test et le contrôle de dérive connaissent la nouvelle valeur.

## Vérifié

- Le test des presets est vert : 25 rendus comparés exhaustivement aux règles attendues, mises à jour en deux passes sur le même projet sans fichier `.rej`, y compris avec un profil minimal.
- Le manifeste de surface, le contrôle strict de la fiche, le contrôle de dérive et le contrôle de fraîcheur des fiches sont verts ; la non-régression est identique à la base.
- Codex (gpt-6-astra, niveau élevé) a rendu « go avec réserves » sans défaut ouvert sur la revue adverse, et « rien à ajouter » sur la revue de complétude, en sept rondes chacune.

## Non vérifié

- Les outils Flutter (dart, flutter, lcov, osv-scanner, openapi-generator-cli) sont absents du poste : les commandes du preset n'ont été vérifiées que par simulation.
- Le smoke-test complet n'a pas tourné sur ce poste, et la CI GitHub n'a pas tourné (facturation du compte en échec).
- Les règles n'ont pas été relues par un praticien Flutter.

## Décisions

- La question : Quelles plateformes le preset Flutter vise-t-il ?
- Le choix retenu : iOS et Android seulement.
- Pourquoi : La bibliothèque de connexion retenue (flutter_appauth) ne fonctionne pas sur le web, et le protocole d'authentification ne prévoit pas de second mécanisme.
- L'option écartée : Viser aussi le web avec une session par cookie.
- Si vous refusez : Un second mécanisme de session web est à écrire pour Flutter.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

- La question : Comment générer le client d'API ?
- Le choix retenu : Avec openapi-generator-cli (générateur `dart-dio`) et build_runner, dans `packages/api-client/`.
- Pourquoi : Un seul outil nommé rend la règle vérifiable et le socle du lot 10 reproductible.
- L'option écartée : Laisser le générateur au choix du projet.
- Si vous refusez : Le preset ne nomme plus d'outil et la vérification « client sans différence » devient manuelle.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

- La question : Comment contrôler les frontières entre features ?
- Le choix retenu : Par un test d'architecture Dart (`test/architecture_test.dart`).
- Pourquoi : Il tourne avec `flutter test`, sans dépendance supplémentaire.
- L'option écartée : Un outil d'analyse tiers.
- Si vous refusez : Il faut choisir et maintenir un outil tiers.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

- La question : Comment imposer 80 % de couverture sur le métier et l'authentification ?
- Le choix retenu : Mesure par périmètre (application, data, domain, core, auth) avec lcov, plus un rapport complet qui détecte les fichiers jamais chargés par un test.
- Pourquoi : Un seuil global laisse une bonne couverture ailleurs masquer une couverture faible des parties sensibles.
- L'option écartée : Un seuil global sur tout le code.
- Si vous refusez : Le seuil redevient global.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

- La question : Comment étendre la règle Cursor `front.mdc` à Flutter ?
- Le choix retenu : Les chemins `apps/mobile/**` et `**/*.dart` ne sont ajoutés que pour Flutter ; la sortie pour React et Expo reste identique octet pour octet.
- Pourquoi : Ne rien changer pour les projets existants.
- L'option écartée : Des chemins communs à toutes les technos front.
- Si vous refusez : Les projets React et Expo voient leur règle Cursor changer.
- Où le voir : `template/.cursor/rules/front.mdc.jinja`, https://github.com/qhuy/ai_context/pull/25

- La question : Les règles Flutter doivent-elles suivre la langue choisie par `commit_language` ?
- Le choix retenu : Non, elles restent en français, comme les autres presets.
- Pourquoi : La décision D12 vise la documentation du projet généré par les socles de code, pas les règles.
- L'option écartée : Une version anglaise du seul preset Flutter.
- Si vous refusez : Il faut traduire tous les presets dans un lot dédié.
- Où le voir : `.docs/features/core/tech-flutter-preset.md` (Décisions), https://github.com/qhuy/ai_context/pull/25

- La question : Le critère « suite complète verte » du § 10 peut-il être tenu sur ce poste ?
- Le choix retenu : Non : la preuve retenue est la non-régression (`BASELINE: preexisting reason=rouge-sur-base-et-branche`), et la CI GitHub reste à faire tourner.
- Pourquoi : Les échecs viennent du poste Windows (plantage de `grep`, outils absents), pas du lot.
- L'option écartée : Bloquer le lot jusqu'à une suite entièrement verte.
- Si vous refusez : Le lot attend une machine où la suite complète est verte, ou la CI GitHub.
- Où le voir : https://github.com/qhuy/ai_context/pull/25

## À vérifier avant fusion

- Relire et fusionner d'abord la PR du lot 01, dont cette branche part : https://github.com/qhuy/ai_context/pull/24
- Relancer la CI de la PR une fois la facturation GitHub réglée, et vérifier qu'elle est verte : https://github.com/qhuy/ai_context/pull/25
- Faire relire les règles Flutter par un praticien, et rejouer sur une machine équipée les commandes non exécutées (`flutter analyze`, `flutter test --coverage`, `osv-scanner scan source --lockfile=pubspec.lock`).
