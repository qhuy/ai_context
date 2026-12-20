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
