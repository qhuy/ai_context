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
