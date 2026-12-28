# Worklog — core/tech-stack-presets

## 2026-11-25 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core
- Intent initial : Presets techniques par scope (Go, Expo)
- Cadrage : `.docs/frames/2026-11-25-presets-tech-go-expo.md`

## 2026-11-25 — implémentation (en session)
- Exécution : en session (raison : fiche absente de `origin/main`, la session ne peut pousser que sur sa branche). Étapes d'aic-dev suivies sur la branche de session.
- Périmètre étendu à la demande de l'utilisateur en cours de route : une techno par scope (et non choix multiple), socle commun des quatre presets, protocole d'authentification partagé, reprise de l'existant quand pertinent.
- Surfaces : `copier.yml` (questions `back_tech`, `front_tech`, `tech_profile` dépréciée, `_exclude`), cinq règles tech + `stack-auth.md`, `index.md.jinja`, `README_AI_CONTEXT.md.jinja`, `front.mdc.jinja`, exemples, docs.
- Conventions lues : `CONTRIBUTING.md` (moratoire de surface, moratoire bash) ; presets existants `tech-dotnet.md`, `tech-react.md`, `stack-fullstack-dotnet-react.md`, `security.md` du template.
- Essais Copier 9.19.1 (dépôt jetable) : `when: false` efface la réponse stockée ; `when` auto-référent la garde ; réponse d'une question sautée non stockée ; `_exclude` nouveaux appliqués à l'ancien template pendant l'update (cause de trois `.rej`, corrigée par repli sur `tech_profile`).
- Environnement de session : `yq` v4 (mikefarah) et `rsync` installés, absents de l'image.

## 2026-11-25 — revue adverse, ronde 1 (non croisée)
- Relecteur : Claude Opus, contexte neuf, niveau `risky`, « revue non croisée » (Codex absent de la session). Verdict : go avec réserves.
- Constats corrigés : chemins de fiche sans racine documentaire et règles citées absentes des profils `minimal` et `custom` (repli sur `core.md`, `docs_root` ajouté) ; stockage du jeton non tranché pour Expo sur le web (cookie `HttpOnly`, implémentation de session par plateforme) ; étape design system manquante dans la règle Cursor pour Expo ; consigne de migration impossible à satisfaire pour un profil à un seul scope ; périmètre de la fiche aligné sur le code.
- Verrou ajouté : `test-tech-stack-presets.sh` vérifie que toute règle citée par un fichier rendu existe dans ce rendu.
- Après corrections : suite unitaire 108/111 (deux échecs hérités de l'environnement, un test sensible au parallélisme non départagé), `smoke-test.sh` vert.
- Reste à faire avant PR : revue croisée par Codex sur l'intervalle complet, non-régression contre `origin/main`. Suite : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.

## 2026-11-26 — clôture du lot 0, revue croisée par Codex
- Poste Windows du mainteneur, Copier 9.18.2 ; Codex 0.171 (application Codex pour Windows) relié à la session ; `rsync` remplacé par un équivalent minimal hors dépôt (absent de Git Bash).
- Ronde 0 : `adverse-review.sh --author=claude --adverse=codex --model=gpt-6-astra --effort=high --base=main --head=HEAD`, niveau `risky`, `crossed: yes`, verdict « go avec réserves ». Constats : (major) deux formats d'erreur concurrents entre `stack-auth.md` et le contrat .NET–React ; (minor) compatibilité non prouvée sur la version minimale déclarée de Copier.
- Corrections : format d'erreur unique `problem+json` (`stack-auth.md`, `stack-fullstack-dotnet-react.md`) ; test qui échoue sur l'ancien format (constaté) et passe sur le nouveau ; workflow CI `copier-floor.yml` sur `_min_copier_version` (fichier à part : `template-smoke-test.yml` appartient au périmètre `quality`).
- `test-tech-stack-presets.sh` vert sur Copier 9.18.2 (14 min 57 s).
- Ronde 1 : `adverse-review.sh --staged --previous=<ronde 0>`, `crossed: yes`, verdict « go avec réserves » : format d'erreur levé ; plancher Copier « non vérifiable » tant que le workflow `copier-floor` n'a pas tourné sur le delta. Preuves : `tech-stack-presets/review/2026-11-26-4ec70e07.md` (ronde 0, intervalle `main..HEAD`) et `2026-11-26-6368aa41.md` (ronde 1).
- Non-régression : `BASELINE: preexisting reason=rouge-sur-base-et-branche base=73587f7` ; les 28 mêmes tests échouent sur `main` et sur la branche (environnement Git Bash du poste : `grep` qui plante sous charge, `jq` introuvable pour des tests qui réduisent le PATH) ; `test-tech-stack-presets` vert. `smoke-test.sh` rouge sur le même plantage de `grep` (`docs-search.sh`). La CI GitHub fait foi pour la suite complète.
- Suite : pousser pour faire tourner `copier-floor` et la CI complète, puis ronde 2 avec leur résultat.
- Poussé sur `claude/exciting-mayer-rfk4er` (9e583ee). CI GitHub : aucun job démarré, annotation « recent account payments have failed or your spending limit needs to be increased ». Le plancher Copier 9.0.0 reste donc non prouvé ; fiche laissée en `review` avec ce bloqueur. Décision du coordinateur : le chantier continue, les lots qui dépendent du lot 0 partent du code déjà sur la branche de base.

## 2026-11-26 — code de départ (surface traversée)

- `copier.yml` : `starter_code` posée seulement quand `back_tech` ou `front_tech` n'est pas `none` ; replis `tech_profile` intacts. `template/.cursor/rules/front.mdc.jinja` : globs `apps/web/**`, `apps/mobile/**` et `packages/api-client/**` ajoutés seulement avec le code de départ, rendu des presets inchangé. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-12-01 — Trace du lot 10 (core/starter-flutter-app)

- `tests/unit/test-tech-stack-presets.sh` : seule la partie Flutter change (commandes bloquantes de `tech-flutter.md` alignées sur le socle Flutter, voir `core/tech-flutter-preset`) ; les contrôles des autres presets sont inchangés.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-tech-stack-presets.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — règles contradictoires

- Sujet 1 (`docs/audit/2026-12-19-inventaire-regles.md`, HANDOFF depuis `quality/doc-freshness`) : `template/.ai/rules/stack-fullstack-dotnet-react.md.jinja` dit « un scope primaire par tâche » au lieu de « par tour ». Presets inchangés.
- `tests/unit/test-tech-stack-presets.sh` : empreintes de `front.mdc` (React, Expo) recalculées ; avec l'ancien mot, le rendu redonne les anciennes empreintes, donc seul ce mot a changé.

## 2026-12-19 — clones de Copier en échec au hasard (quality/gate-rapide)

- `tests/unit/test-tech-stack-presets.sh` : le dépôt source du test est cloné avec `maintenance.auto=false`, pour que git ne regroupe pas ses objets pendant que Copier le clone ; en cas d'échec, le test affiche la fin du journal de Copier et non plus le début. Aucune vérification retirée.
- Cause, mesures et contre-épreuve : `.docs/features/quality/gate-rapide.worklog.md`, entrée du 2026-12-19.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `copier.yml` et README du gabarit : barrière TFVC seulement ; préréglages inchangés.

## 2026-12-21 — blocage CI levé par une preuve rejouée sur le poste

- Décision de l'utilisateur (2026-12-21). Question du pilote : « Que fait-on du blocage ancien de la fiche des presets techniques : le lever par une preuve rejouée ici, ou ne rien faire ? » Réponse : « Lever le blocage ».
- Preuve : `copier.yml:11` → `_min_copier_version: "9.14.3"` ; `command -v copier` → Copier installé par Homebrew ; `copier --version` → `copier 9.14.3` (égal au plancher, rien installé). `caffeinate -d perl -e 'alarm 900; exec @ARGV' bash tests/unit/test-tech-stack-presets.sh </dev/null` → code 0, 4 min 39 s, 18 lignes `✓`, aucune ligne « volets rendu ignorés ». macOS 26.6.2.
- Limite acceptée : macOS seulement, Linux et Windows non vérifiés ; le job `copier-floor` n'a jamais été exécuté.
- Fiche : blocage vidé, `progress.step` et `resume_hint` corrigés (l'ancien texte citait le plancher 9.0.0, relevé à 9.14.3 le 2026-11-26) ; Validation et Risques alignés sur le plancher réel.

## 2026-12-21 — preuves mesurées avant la seconde relecture

- Relecture croisée n° 1 (`tech-stack-presets/review/2026-12-21-c0f0e159.md`, Codex, `blocked`) : clôture sans suite complète ni non-régression. Lot replacé ensuite sur `ceb374b0`, contenu inchangé.
- Suite complète n° 1 : `check-baseline-regression.sh` (commande `quality.full_test_cmd` = `bash tests/run-unit-tests.sh`, tous les `tests/unit/*.sh`, `.ai/project/config.yml:43`), 2026-12-21 de 09:23:57 à 09:32:59 UTC, arbre `ac75677cd16acbe3106aa7a09829a4c71c8b0c72` (contenu présent sans cette entrée) → `BASELINE: ok reason=suite-verte` ; `UNIT_TESTS: ok total=153 passed=153 failed=0` ; `test-tech-stack-presets` vert (380 s).
- Rendu du gabarit : `tests/smoke-test.sh` (hors `full_test_cmd`, lancé à part), 09:33:12 à 09:34:33 UTC, même contenu → code 0, `✅ smoke-test PASS`, étapes 28 et 28b (rendus `tech_profile`, go×expo, matrice) vertes.
- Test ciblé déjà rejoué (entrée précédente) : `test-tech-stack-presets.sh` vert sur Copier 9.14.3, plancher déclaré.
- Point du relecteur (ligne 30 de ce journal, 2026-11-26) : la non-régression rendait alors `preexisting reason=rouge-sur-base-et-branche`, 28 tests rouges sur `main` comme sur la branche, et `smoke-test.sh` rouge, sur l'environnement Git Bash du poste Windows (`grep` qui plante sous charge, `jq` introuvable). Aujourd'hui, sur macOS, la suite complète (153/153) et `smoke-test.sh` sont verts. Les environnements diffèrent : cela ne prouve pas que ces 28 tests passent sous Git Bash.
- Limite : macOS seulement (26.6.2) ; Linux et Windows non vérifiés ; le job `copier-floor` n'a jamais été exécuté.

## 2026-12-21 09:58 UTC — DONE

Entrée rédigée avant la suite numéro 2 ; titre redaté lors de cette retouche.

### Evidence
- Build : sans objet (gabarit et règles, aucun binaire) ; rendu `bash tests/smoke-test.sh` ✅ (code 0, `✅ smoke-test PASS`)
- Tests : `bash tests/unit/test-tech-stack-presets.sh` sur Copier 9.14.3 ✅ (18 vérifications) ; suite complète n° 1 `check-baseline-regression.sh` ✅ (`UNIT_TESTS: ok total=153 passed=153 failed=0`)
- Revue du delta : `.docs/features/core/tech-stack-presets/review/2026-12-21-c0f0e159.ronde2.md` (codex, go) ; ronde 1 `2026-12-21-c0f0e159.md` (codex, blocked) conservée
- Non-régression : suite n° 1 `BASELINE: ok reason=suite-verte`, arbre `ac75677cd16acbe3106aa7a09829a4c71c8b0c72` (avant l'entrée de preuves et ce scellage). Le commit n'a lieu que sur `BASELINE: ok` pour l'arbre final.

### Résumé livré
- Blocage « CI GitHub non démarrée » levé par décision de l'utilisateur du 2026-12-21, sur preuve rejouée au poste : plancher Copier 9.14.3 vert.
- Limite : macOS seulement ; Linux et Windows non vérifiés ; job `copier-floor` jamais exécuté.
- Fiche alignée sur le plancher réel (Validation, Risques) et passée en `done`.

### Commit suggéré
docs(core): lever le blocage CI des presets par une preuve locale sur Copier 9.14.3

(Respecte Conventional Commits — fr.)

## 2026-12-26 — règles d'une techno sans le module regles

- Les fichiers `tech-*.md` et `stack-*.md` restent choisis par `back_tech` et `front_tech`. Sans le module `regles`, ils renvoient à `.ai/project/index.md` au lieu d'un fichier absent (`core/noyau-et-modules`).

## 2026-12-27 — contrôles GitHub allégés

- (porteur `quality/gate-rapide`, § Lot 4) `copier-floor` : un seul passage par contenu, et un envoi remplacé est arrêté. Tests inchangés.
