# Worklog — core/tech-flutter-preset

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Preset de règles Flutter et valeur flutter de front_tech
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 4 : plage annoncée corrigée en PRE-1 à PRE-7 (PRE-7 existait déjà dans les puces).

## 2026-11-26 — Plan d'implémentation (chantier autonome, lot 9)
- Exécution : chantier autonome, copie de travail jetable (branche `aic/core-socles-techniques-02`, partie du lot 7), aucun commit.
- Surfaces : `tests/unit/test-tech-stack-presets.sh` et `tests/unit/test-surface-manifest.sh` (tests d'abord) ; `template/.ai/rules/tech-flutter.md.jinja` ; `copier.yml` (valeur `flutter`, `_exclude`) ; `template/.ai/index.md.jinja` ; `template/README_AI_CONTEXT.md.jinja` ; `template/.cursor/rules/front.mdc.jinja` ; `docs/variables.md` ; `README.md` ; `examples/mobile-go-flutter.yml` ; `MIGRATION.md` ; `CHANGELOG.md` ; `tests/smoke-test.sh` ; `.ai/scripts/check-dogfood-drift.sh`.
- Ordre : tests (constat du rouge) → preset → `copier.yml` → index, README du gabarit et règle Cursor → docs et exemple → smoke-test et dogfood → vérifications → revues Codex (adverse, puis complétude).
- Rouge initial : `test-surface-manifest.sh` échouait avec 2 écarts (valeur `flutter` absente des choix de `front_tech`, 35 règles `_exclude` attendues pour 34) ; le test de presets échouait au rendu de `front_tech=flutter` (valeur refusée par Copier).
- Conventions lues : lot 7 (commit `fdd3ae9`, preuve de revue `2026-11-26-5b9312ec`), preset Expo comme modèle front, `stack-auth.md`.
- Leçons de la revue de complétude du lot 7, appliquées d'emblée : une seule option par choix de pile ; seuil de couverture mesuré sur son périmètre ; seconde mise à jour sur le même projet sans redonner la valeur ; absence du nouveau preset dans les cas de matrice existants ; commandes du preset vérifiées en entier.

## 2026-11-26 — Revue Codex, ronde 0 (adverse et complétude)
- Adverse (`adverse-review.sh --author=claude --adverse=codex --model=gpt-6-astra --effort=high --staged`, niveau `risky`, `crossed: yes`, intégrité intacte) : verdict « blocked ». Preuve : `lot02-review/r0.md`.
  - Constat 1 (blocker, corrigé) : les motifs `lcov --extract` commençaient par `*/lib/` et ne sélectionnaient pas les chemins relatifs que Flutter écrit (`lib/core/auth/...`) ; le contrôle de couverture ne mesurait donc rien. Correction : motifs `*lib/...`, garde `test -s` contre un périmètre vide. Preuve : le test construit un rapport aux chemins relatifs et absolus et vérifie la sélection exacte des cinq fichiers du périmètre, l'exclusion des autres, le seuil de 80 % (accepté à 80, refusé à 70) et le refus d'un périmètre vide ; avec `lcov` réel s'il est installé (absent de ce poste : non exécuté ici).
- Complétude (`codex exec -m gpt-6-astra -c model_reasoning_effort=high -s read-only`) : verdict « manques ». Preuve : `lot02-review/completude-r0.md`.
  - Manque 1 : même constat que ci-dessus, corrigé.
  - Manque 2 (majeur, corrigé) : aucun contrôle de dépendances ne refusait une vulnérabilité ni un paquet abandonné. Correction : `osv-scanner --lockfile=pubspec.lock` et `! dart pub outdated --json | grep -q '"isDiscontinued": *true'` en commandes bloquantes. Hypothèse : le nom du champ JSON `isDiscontinued` et la prise en charge de `pubspec.lock` par `osv-scanner` ne sont pas rejoués ici (outils absents) ; à valider par le praticien (PRE-6).
  - Manque 3 (majeur, corrigé) : `git diff --exit-code` laisse passer un fichier ajouté ou un changement indexé. Correction : `test -z "$(git status --porcelain -- ../../packages/api-client)"` ; le contrôle des localisations est ramené à `flutter gen-l10n` (fichiers générés non versionnés). Preuve : le test rejoue la commande dans un dépôt temporaire (arbre inchangé : réussit ; modification, fichier ajouté, changement indexé : échoue).
  - Manque 4 (corrigé) : PRE-4, un ajout du projet dans `tech-flutter.md` (témoin) est conservé sur deux mises à jour du même projet, dans les deux scénarios. PRE-7, le rendu complet de `front.mdc` pour React et Expo est comparé à une empreinte calculée sur le gabarit d'avant le lot (identique octet pour octet, vérifié par rendu du commit précédent).
  - Manque 5 (réfuté) : D12 ne décline pas les règles du gabarit par langue. Preuve exécutable : aucun `template/.ai/rules/tech-*.md.jinja` n'utilise `commit_language` (le test le verrouille) ; décision écrite dans la fiche, comme au lot 7.
  - Manque 6 : résultats finaux consignés ci-dessous après la dernière ronde ; la validation par un praticien reste un point à revalider.
  - Procédure de démarrage : ligne « Outils de contrôle » ajoutée à la pile (versions figées par le projet ; installation décrite dans le README de l'application, livrée par le lot 10).

## 2026-11-26 — Revue Codex, ronde 1 (adverse et complétude)
- Adverse (`--previous=r0`, `crossed: yes`) : « blocked ». Preuve : `lot02-review/r1.md`. Constat 1 de la ronde 0 levé.
  - N1 (blocker, corrigé) : le rapport LCOV de test n'avait pas d'enregistrements `DA`, que `lcov` 2 exige. Correction : rapports complets (`DA`, `LF`, `LH`), calcul de simulation fondé sur les `DA`, et branche `lcov` réel avec les cas 80 %, 70 % et périmètre vide. `lcov` est absent de ce poste : la branche réelle n'a pas été exécutée ici (message explicite dans la sortie du test) ; Hypothèse sur le comportement exact de `--ignore-errors unused` (option ajoutée à la commande du preset pour qu'un répertoire sans fichier ne fasse pas échouer l'extraction).
  - N2 (major, corrigé) : le contrôle des paquets abandonnés prenait un échec de Dart pour un succès. Correction : `dart pub outdated --json --show-all > outdated.json && ! grep -q '"isDiscontinued": *true' outdated.json`. Preuve : le test rejoue cette commande avec un faux `dart` (sain : réussit ; abandonné à jour, abandonné ancien, échec de Dart : échoue).
- Complétude : « manques ». Preuve : `lot02-review/completude-r1.md`. Manques 1 et 2 : mêmes corrections que N1 et N2. Syntaxe d'`osv-scanner` alignée sur la version 2 (`osv-scanner scan source --lockfile=pubspec.lock`, version 2.0 ou plus dans la pile). Résultats de clôture : consignés après la dernière ronde. La recette complète d'installation des outils et le rejeu de la génération du client sont portés par le socle de code (lot 10) ; la validation par un praticien reste un point à revalider.

## 2026-11-26 — Revue Codex, ronde 2 (adverse et complétude)
- Adverse (`--previous=r1`, `crossed: yes`) : « go avec réserves », constats N1 et N2 levés, aucun nouveau défaut. Preuve : `lot02-review/r2.md`. Réserve : `lcov` réel et scénarios Copier non rejoués dans le bac à sable de Codex (rejoués ici pour Copier ; `lcov` absent du poste).
- Complétude : « manques ». Preuve : `lot02-review/completude-r2.md`.
  - Manque A (majeur, corrigé) : le seuil de 80 % ne mesurait que les fichiers présents dans le rapport ; un fichier jamais chargé par un test en est absent et fausse le pourcentage. Correction : commande bloquante « Rapport complet » (échoue si un fichier du périmètre manque dans `coverage/lcov.info`) et rôle de `test/coverage_helper_test.dart`. Preuve : le test rejoue la commande dans un projet témoin (fichier manquant : échoue ; rapport complet aux chemins relatifs et absolus, fichier généré ignoré : réussit).
  - Manque B (modéré, corrigé) : PRE-4 sur le profil `minimal`, où la question `front_tech` est masquée. Correction : scénario `upd-flutter-min` (v1.20.0, profil minimal, premier update avec `front_tech=flutter`, second update sans redonner la valeur ; réponse, règles, règle locale témoin et absence de `.rej` vérifiées).
  - Précision : le scénario `upd-flutter-keep` fait un update d'une version candidate à la suivante ; les deux updates successifs sur un même projet sont dans `upd-flutter-new` et `upd-flutter-min`.

## 2026-11-26 — Revue Codex, ronde 3 (adverse et complétude)
- Adverse (`--previous=r2`, `crossed: yes`) : « go avec réserves ». Preuve : `lot02-review/r3.md`. Constat N1 (major, corrigé) : `test -z "$(find … | while …)"` prenait un échec de `find` pour un succès. Même défaut dans le contrôle `git status`.
- Complétude : « manques ». Preuve : `lot02-review/completude-r3.md`. Manque 1 : même défaut que N1 pour `find` et pour `git status` ; manque 2 : résultats finaux à consigner (fait à la clôture).
  - Correction : `files="$(find lib \( -path … \) …)" && test -n "$files" && ! echo "$files" | while … | grep -q .` pour le rapport complet, et `s="$(git status --porcelain -- …)" && test -z "$s"` pour le client sans différence. Preuve : le test rejoue les commandes extraites du preset avec un faux `find` et un faux `git` en échec (refus), un périmètre vide (refus), un rapport absent (refus), puis les cas sains.

## 2026-11-26 — Revue Codex, ronde 4 (adverse et complétude)
- Complétude : « rien à ajouter ». Preuve : `lot02-review/completude-r4.md`.
- Adverse (`--previous=r3`, `crossed: yes`) : « go avec réserves ». Preuve : `lot02-review/r4.md`. Constat N1 (major, corrigé) : dans le contrôle « Rapport complet », `! echo | while … | grep -q .` pouvait être inversé en succès avec `pipefail` quand plusieurs fichiers manquent (arrêt anticipé du tube). Correction : les fichiers absents sont accumulés (`missing="$(…)" && test -z "$missing"`), sans inversion d'un tube. Preuve : le test rejoue la commande avec et sans `pipefail`, sur un rapport complet et avec soixante fichiers absents.

## 2026-11-26 — Rebase sur le lot 01 corrigé (afd8717)
- La branche du lot 01 a reçu `afd8717` (matrice exhaustive `rules_are`, seconde update `upd-python-new` vers `v999.0.2`). Fusion en avance rapide après remisage ; aucun conflit. Les cas Flutter rejoignent la matrice exhaustive (sept rendus ajoutés, 25 au total) ; mes scénarios de mise à jour utilisent les tags `v999.0.0` et `v999.0.1`, sans collision avec `v999.0.2`.

## 2026-11-26 — Revue Codex finale et vérifications (delta `sha256:f48218ba…`)
- Adverse, ronde 6 (`--previous=r5`) : « go avec réserves », aucun défaut ouvert (réserve : `lcov` réel, `dart` et `osv-scanner` non exécutés, absents du poste). Complétude, ronde 7 : « rien à ajouter ». Preuves : `lot02-review/r6.md`, `lot02-review/completude-r6.md`. Au total sept rondes adverses (r0 à r6) et sept de complétude (r0 à r6).
- Résultats sur ce delta, après rebase sur `afd8717` : `test-tech-stack-presets.sh` vert (25 rendus de la matrice exhaustive, scénarios `upd-flutter-new`, `upd-flutter-keep`, `upd-flutter-min`) ; `test-surface-manifest.sh` vert ; `test-template-jinja-raw-braces.sh` vert ; `check-feature-docs.sh --strict core/tech-flutter-preset` vert ; `check-dogfood-drift.sh` vert (profil `go-flutter`) ; `check-feature-freshness.sh --staged --strict` OK ; `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-01` : `BASELINE: preexisting reason=rouge-sur-base-et-branche`.
- Non vérifié ici : `smoke-test.sh` en entier (échec connu de `grep` sous charge ; ses ajouts sont couverts par la suite du preset) ; `lcov` réel, `dart pub outdated`, `osv-scanner`, `openapi-generator-cli` (absents) ; relecture par un praticien Flutter (PRE-6).

## 2026-11-26 — code de départ (surface traversée)

- `template/.cursor/rules/front.mdc.jinja` : avec le code de départ, `packages/api-client/**` s'ajoute ; le glob Flutter `apps/mobile/**` n'est pas dupliqué (vérifié par test). `copier.yml` : valeur `flutter` inchangée. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-12-01 — Trace du lot 10 (core/starter-flutter-app)

- Règle `tech-flutter.md` mise à jour par le socle (principe 1 du cahier, révision de l'opérateur) : interface `shadcn_ui` imposée à la place de Material (`ShadApp.router`) ; structure complétée (`shell.dart`, `composition.dart`, `tool/`, `config/`, `e2e/`, `.fvmrc`, `Makefile`, `Dockerfile.toolchain`, chemins complets de `lib/core/`) ; commandes bloquantes remplacées par celles que le socle exécute (`tool/coverage.dart` au lieu de `lcov`, `tool/architecture.dart`, `tool/discontinued.dart` avec exception nommée, `make -C ../../packages/api-client check` au lieu de `git status`, `make build` au lieu de `flutter build apk --debug`) ; profils par `config/<profil>.json` et saveurs Android. `test-tech-stack-presets.sh` vérifie les nouvelles commandes, leur présence dans le socle et l'absence des anciennes ; les simulations des anciennes commandes sont remplacées par les témoins de `test-starter-flutter-app.sh`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-tech-stack-presets.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — clones de Copier en échec au hasard (quality/gate-rapide)

- `tests/unit/test-tech-stack-presets.sh` : le dépôt source du test est cloné avec `maintenance.auto=false`, pour que git ne regroupe pas ses objets pendant que Copier le clone ; en cas d'échec, le test affiche la fin du journal de Copier et non plus le début. Aucune vérification retirée.
- Cause, mesures et contre-épreuve : `.docs/features/quality/gate-rapide.worklog.md`, entrée du 2026-12-19.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `copier.yml` et README du gabarit : barrière TFVC seulement ; préréglage inchangé.
- 2026-12-22 — préparation de la version 2.0.0 : le retrait annoncé « en v2 » dans cette fiche est reporté à une version majeure ultérieure ; aucun changement de comportement.

## 2026-12-26 — renvoi sans le module regles

- Sans le module `regles`, la règle de la techno renvoie à `.ai/project/index.md` ; test adapté (`core/noyau-et-modules`).

## 2026-12-29 09:32 — auto
- Fichiers modifiés :
  - template/README_AI_CONTEXT.md.jinja
