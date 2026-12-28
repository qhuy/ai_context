# Worklog — core/starter-engine

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Mécanique de génération du code de départ
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 1 : décision du coordinateur inscrite : front seul = contrat `apps/api/openapi.yaml` (sans code back) + `packages/api-client` ; contrat, validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N1 : profil de conformité déduit de `apps/api/openapi.yaml` par `make check` (valeur explicite prioritaire) ; `remove-example` n'écrit plus de profil ; décision, post-condition et validation (témoin `CONFORMANCE_PROFILE=full`) mises à jour.

## 2026-11-26 — aic-dev (chantier autonome, lot 03) : plan
- Run : `AI_CONTEXT_DEV_UNATTENDED=1`, lot `socles-techniques-03`, branche `aic/core-socles-techniques-03`, `BASE_SHA=5f8b742` (contient l'intégration 89bff67), base de PR `claude/exciting-mayer-rfk4er`.
- Conventions lues (`conventions=`) : `template/.ai/rules/back.md.jinja`, `template/.ai/rules/front.md.jinja`, `template/.ai/rules/tech-{go,dotnet,python,react,expo,flutter}.md.jinja`, `template/.ai/rules/stack-auth.md.jinja` ; dépôt : aucune règle `back|front|architecture|security|tech-*|stack-*` dans `.ai/rules/` (seulement core, product, quality, workflow, utility-reuse).
- Essai réel GEN-3 (Copier 9.14.3, gabarit jouet, trois tags dont un qui modifie le fichier d'exemple ; deux passes de mise à jour) :
  - `_skip_if_exists: ["apps/**"]` : code modifié intact, mais fichier supprimé **recréé** (Copier retire volontairement de la liste des suppressions les chemins de `_skip_if_exists`, `copier/_main.py`, `_apply_update`) ⇒ écarté.
  - exclusion selon le type d'opération (`_copier_operation == 'update'`) : code modifié intact, suppression respectée, mais activation de `starter_code` à la mise à jour **ne crée rien** ⇒ écarté (et variable absente de Copier 9.0.0).
  - retenu : exclusion pilotée par un marqueur `starter_code_generated: true` que le fichier de réponses écrit dès que le code de départ est généré. Copier expose les clés du fichier de réponses dans le contexte de rendu (couche `last`), aussi bien dans le rendu de l'ancienne version que dans le rendu final : le code de départ est exclu des trois rendus d'une mise à jour, donc ni réécrit, ni recréé, ni `.rej` ; un projet sans marqueur qui active `starter_code` le reçoit. Résultat de l'essai : trois scénarios verts sur deux passes, aucun `.rej`.
  - complément : `_skip_if_exists` sur les chemins du code de départ, seulement pour protéger un fichier que le projet possède déjà quand il active `starter_code` (par exemple son propre `Makefile`).
- Surfaces et ordre :
  1. Tests d'abord : `tests/unit/test-starter-engine.sh` (GEN-1 à GEN-9, matrice, compatibilité), `test-template-jinja-raw-braces.sh` (GEN-4, rendu octet pour octet), `test-surface-manifest.sh` (question, variables calculées, exclusions, marqueur). Rouge constaté avant le code.
  2. `copier.yml` : question `starter_code` (D1), variables calculées `starter_render` / `starter_present`, exclusions du code de départ, `_skip_if_exists`.
  3. Fichier de réponses : marqueur. Code de départ (copié tel quel, sans Jinja sauf fiches et documentation) : `Makefile`, `.env.example`, `.gitignore`, `infra/compose.yaml` (PostgreSQL 18.7, Keycloak 26.8.2, versions figées), `infra/postgres/init/`, `infra/idp/realm-app.json`, `apps/api/openapi.yaml`, un dossier par techno sous `apps/{% if … %}api{% endif %}` (convention pour les lots 3 à 10), `packages/api-client`, `.github/workflows/app-ci.yml`, `.github/dependabot.yml`, fiches de scope `starter-back`, `starter-front`, `starter-platform`, `docs/starter.md`.
  4. Fichiers du gabarit mis à jour à chaque update : `.ai/config.yml` (`quality.full_test_cmd: make check`, racines de couverture), `QUALITY_GATE.md`, règles `back.md` / `front.md`, règles Cursor.
  5. Gabarit : `.github/workflows/starters-matrix.yml` (paires, back seul, front seul), `copier-floor.yml` rejoue aussi ce test sur Copier minimal ; `docs/variables.md`, `CHANGELOG.md`, fiche.
- Contrats : question publique `starter_code` (ajout, MINOR) ; marqueur `starter_code_generated` dans `.copier-answers.yml` (contrat avec les projets existants, gelé par le manifeste) ; cibles `make` ; profil de conformité déduit du contrat.
- Checks : `make check` sur un rendu neuf, `bash tests/run-unit-tests.sh`, quality gate, `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-02`, table de traçabilité ci-dessous.

## 2026-11-26 — aic-dev : implémentation et table de traçabilité
- Rouge constaté avant le code (`derived-tests-red.txt` hors dépôt) : `test-starter-engine` « starter_code n'est pas un booléen », `test-template-jinja-raw-braces` « dossier de techno absent du gabarit ».
- Vert après implémentation : `bash tests/unit/test-starter-engine.sh` (2 min 37 s), `AIC_STARTER_LIVE=1` compris ; `test-template-jinja-raw-braces`, `test-surface-manifest` verts ; `check-dogfood-drift` aligné.
- Défaut de test trouvé en route : `cmd | grep -q` sous `pipefail` échoue au hasard (SIGPIPE) ; remplacé par une fonction qui lit toute l'entrée (`gq`), aussi dans le manifeste.
- Mesures de performance (référence consignée, poste du mainteneur, Docker Desktop) : un rendu Copier avec code de départ ≈ 1,6 s ; matrice locale des 15 entrées (rendu, `make check`, `gen-client`, `make check`) ≈ 30 s ; PostgreSQL 18.7 et Keycloak 26.8.2 prêts (`docker compose up --wait`) en 16 s, images déjà présentes.

| Exigence | Preuve (`fichier::volet`) |
|---|---|
| GEN-1 | `tests/unit/test-starter-engine.sh::GEN-1` ; `tests/unit/test-surface-manifest.sh` (question, défaut, `when`) |
| GEN-2 | `test-starter-engine.sh::Matrice CI + GEN-2` (15 rendus comparés à la liste attendue, techno du dossier, sans `starter_code`, front seul + `gen-client` + `make check`) |
| GEN-3 | `test-starter-engine.sh::GEN-3` (scénarios 1 et 2 sur deux passes avec fichiers modifiés par le gabarit, scénario 3 depuis la dernière étiquette publiée puis seconde passe, projet qui possède déjà `Makefile`/`.gitignore`, désactivation) ; mécanisme et essai : fiche, Décisions |
| GEN-4 | `test-template-jinja-raw-braces.sh::GEN-4` (accolades JSX, Go, Dart octet pour octet) ; `test-starter-engine.sh::GEN-4` (13 fichiers de code identiques, aucun gabarit de code sans le nom du projet) |
| GEN-5 | `test-starter-engine.sh::GEN-5` (`make -n` des huit cibles, `make check` vert, témoin d'arrêt au premier échec, profil `core`/`full` déduit, valeur fournie prioritaire, témoin de dérive du contrat, `remove-example` sans profil écrit, back seul sans client) |
| GEN-6 | `test-starter-engine.sh::GEN-6` (`docker compose config`, versions figées, santé, royaume et base d'essai, détecteur de secrets + témoin, gitleaks + témoin) ; `AIC_STARTER_LIVE=1` : démarrage réel |
| GEN-7 | `test-starter-engine.sh::GEN-7` (touches des fiches = arborescence, couverture de chaque fichier, `check-features`, `check-feature-docs --strict`, couverture stricte, globs Cursor, profil minimal) |
| GEN-8 | `test-starter-engine.sh::GEN-8` (six étapes exécutées en local, témoins de dérive et de secret, absente sans CI, en lite, hors Git) |
| GEN-9 | `test-starter-engine.sh::GEN-9` (`full_test_cmd`, quality gate, `check-baseline-regression --plan` du projet) |
| Matrice CI | `test-starter-engine.sh::Matrice` (entrées = choix de `copier.yml`, lancement à vide puis réel de l'étape `render-check`) ; job `copier-floor` |
| Compatibilité | `test-starter-engine.sh::Compatibilité` (trois projets de la dernière étiquette, deux mises à jour, aucun code, aucun `.rej`, réponses conservées) |

## 2026-11-26 — aic-dev : ronde 1 (Codex gpt-6-astra, effort high, revue croisée)
- Revue adverse `risky` : `VERDICT: blocked`, 3 constats ; revue de complétude : `COMPLETUDE: 4 manques`. Défauts distincts ouverts : 4 (`aic.sh dev round --verdict=blocked --open=4` → `continue`).
- D1 (bloquant, adverse 2 / complétude 4) : Copier 9.0.0 ne rend pas le Jinja des `_exclude` ⇒ `_min_copier_version` relevé à 9.14.3, version prouvée ; job `copier-floor` avec `AIC_STARTER_REQUIRE_TOOLS=1` et `AIC_STARTER_LIVE=1` ; note `MIGRATION.md`, `CHANGELOG.md`.
- D2 (majeur, adverse 1 / complétude 1) : `Makefile` existant conservé ⇒ `make check` absent. Correction : cibles dans `starter.mk`, `Makefile` racine = `include starter.mk` ; intégration signalée (message Copier, docs, quality gate). Preuve : scénario `s3b` étendu (signal, `make -f starter.mk check`, intégration, `make check` atteint `apps/api`, application défaillante ⇒ rouge).
- D3 (majeur, adverse 3 / complétude 2) : `.env` versionnable avec un `.gitignore` conservé. Correction : cible `env-guard` en tête de `check` et `dev`. Preuves : témoin GEN-5 (dépôt git sans `.env` ignoré ⇒ `make check` rouge avant toute application, vert après ajout) ; `s3b` (`git check-ignore` après intégration, règles antérieures conservées).
- D4 (majeur, complétude 3) : services Compose partagés entre projets. Correction : `-p <dossier>` (ou `COMPOSE_PROJECT_NAME`). Preuves : GEN-5 (`make -n infra-up/infra-down`), live (deux projets, conteneurs et volumes distincts, arrêter A laisse B tourner).
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert (projet A prêt en 11 s) ; `test-surface-manifest` vert.

## 2026-11-26 — aic-dev : ronde 2 (Codex gpt-6-astra, effort high, revue croisée)
- Revue adverse de vérification : `VERDICT: go avec réserves` (P2, P3 levés ; P1 non levé, majeur). Complétude : `COMPLETUDE: 2 manques` (P2 et P4 levés ; P1 et P3 non levés). Défauts distincts ouverts : 2 (`aic.sh dev round --verdict=blocked --open=2` → `continue`).
- P1 : le repli `make -f starter.mk check` échouait (appels récursifs sans `-f`) et le test l'acceptait. Correction : `STARTER_TOP_MAKEFILE` transmis à chaque appel récursif. Preuve : scénario `s3b` réécrit (sans intégration, `make check` échoue bruyamment ; commande configurée `make -f starter.mk check` : message exact du garde, puis verte jusqu'à `apps/api`, rouge sur application défaillante, lue par la non-régression ; puis `include starter.mk`). Décision sur la commande par défaut inscrite dans la fiche.
- P3 : deux dossiers homonymes partageaient le projet Compose. Correction : nom = dossier + somme de contrôle du chemin (cible `compose-project`). Preuves : GEN-5 (homonymes ⇒ noms différents), live (deux dossiers homonymes sous deux parents, conteneurs et volumes distincts, arrêter l'un laisse l'autre).
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert (projet A prêt en 11 s).

## 2026-11-26 — aic-dev : ronde 3 (Codex gpt-6-astra, effort high, revue croisée)
- Revue adverse de vérification : `VERDICT: go avec réserves` (P2, P3 levés ; P1 non levé, majeur : un `Makefile` conservé avec sa propre cible `check` peut faire passer `make check` sans contrôler le socle). Complétude : `COMPLETUDE: 1 manques` (P1 et P3 levés ; nouveau mineur : nom Compose invalide pour un dossier `.x` ou `_x`). Défauts distincts ouverts : 2 (`aic.sh dev round --verdict=blocked --open=2` → `continue`).
- P1 : `quality.full_test_cmd` = `make -f starter.mk check` (même suite que `make check`, sorties comparées sur rendu neuf) ; quality gate, docs, message Copier mis à jour ; décision réécrite dans la fiche. Preuves : GEN-9 (commande configurée verte et identique à `make check`), `s3b` (commande configurée lue dans `.ai/config.yml`, sans aucune modification : refus explicite du `.env` puis atteinte de `apps/api`, rouge sur application défaillante), nouveau `s3c` (`Makefile` avec un `check` toujours vert : la suite configurée exécute garde et applications et échoue sur une défaillante).
- Mineur : nom Compose débarrassé des `-`/`_` initiaux (repli `project`). Preuve : GEN-5 (dossiers `.proj` et `_proj`, nom conforme et `docker compose config -q` accepté).
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert.

## 2026-11-26 — aic-dev : ronde 4 (Codex gpt-6-astra, effort high, revue croisée)
- Complétude : `COMPLETUDE: rien à ajouter` (nom Compose levé ; commande de suite complète vérifiée). Revue adverse : `VERDICT: go avec réserves` (P1, P2, P3 levés ; nouveau N1 majeur : la CI générée appelait `make lint`… et pouvait passer par les cibles d'un `Makefile` conservé). Défauts ouverts : 1 (`aic.sh dev round --verdict=blocked --open=1` → `continue`).
- N1 : étapes de `app-ci.yml` sur `make -f starter.mk <cible>`. Preuves : GEN-8 (cinq étapes exécutées en local) ; `s3c` étendu (`Makefile` conservé avec `check lint test build audit gen-client` toujours verts : les étapes CI atteignent les applications, n'exécutent pas ces cibles, et `lint` est rouge sur une application défaillante).
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert (projet A prêt en 10 s).

## 2026-11-26 — aic-dev : ronde 5 (Codex gpt-6-astra, effort high, revue croisée)
- Complétude : `COMPLETUDE: rien à ajouter`. Revue adverse : `VERDICT: go avec réserves` (P1 à P4 levés ; nouveau N1 mineur : le profil de conformité reposait sur un préfixe de ligne, `/v1/notes-archive` donnait `full` et un contrat en style compact donnait `core`). Défauts ouverts : 1 (`aic.sh dev round --verdict=blocked --open=1` → `continue`).
- N1 : `starter.mk` cherche la clé exacte `/v1/notes` dans le bloc `paths`, en style bloc ou compact, entre guillemets ou non (awk, aucun outil ajouté). Preuve : GEN-5, six contrats (compact, guillemets simples et doubles ⇒ `full` ; préfixe `/v1/notes-archive`, texte de description, `webhooks` ⇒ `core`) en plus des cas nominaux et de la priorité de `CONFORMANCE_PROFILE`.
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert.

## 2026-11-26 — aic-dev : ronde 6 (Codex gpt-6-astra, effort high, revue croisée) — lot non abouti
- Revue adverse : `VERDICT: go avec réserves` (P1 à P4 levés ; P5 non levé, mineur). Complétude : `COMPLETUDE: 1 manques` (même point). Défaut ouvert : 1, le même qu'à la ronde 5.
- P5 (mineur, GEN-5) : la déduction du profil de conformité reste une recherche textuelle dans `apps/api/openapi.yaml`. Contre-exemples de Codex : clé `"paths"` entre guillemets (attendu `full`, obtenu `core`), document entièrement compact (attendu `full`, obtenu `core`), texte `/v1/notes:` dans une description multiligne d'une autre route (attendu `core`, obtenu `full`). Seule une vraie lecture YAML lève ce défaut ; aucun lecteur YAML n'est garanti dans un projet du lot 1 (aucun socle de techno, outils limités à make, sh, Docker).
- `aic.sh dev round --verdict=blocked --open=1` → `not-converged` (aucune baisse des défauts ouverts deux rondes de suite : 1, 1, 1). Procédure suivie : preuve de la dernière revue au verdict « non abouti », PR en brouillon « [non abouti] », aucune correction après la dernière revue.
- Pour lever P5 à la relance : lire le contrat avec un vrai analyseur YAML (par exemple l'outil de la suite de conformité du lot 2, ou `yq` en conteneur figé), ou décider avec le mainteneur que le profil est fourni explicitement (`CONFORMANCE_PROFILE`) quand le contrat n'est pas écrit en style bloc ; ajouter les trois contre-exemples au volet GEN-5.

## 2026-11-26 — aic-dev : PR ouverte (brouillon, non abouti)
- Étape 7 de `dev.md`, option de chantier autonome. Niveau `risky` (`review-level.sh --staged` : workflows, quality gate, configuration, `.env.example`, initialisation de base). Revue adverse croisée Codex `gpt-6-astra` effort `high`, six rondes ; complétude Codex en parallèle à chaque ronde.
- Preuve : `.docs/features/core/starter-engine/review/2026-11-26-b47cd3a6.md` (`verdict: non abouti`, empreinte `sha256:b47cd3a6…`), acceptée par `check-review-evidence.sh --staged --require-delta` avec `AIC_PR_DRAFT=1`.
- À vérifier avant merge :
  - [ ] P5 (mineur) : profil de conformité déduit par recherche textuelle d'`apps/api/openapi.yaml` ; trois présentations YAML le trompent (clé `"paths"` entre guillemets, document compact, texte `/v1/notes:` dans une description multiligne).
  - [ ] Job `copier-floor` de `starters-matrix.yml` (Copier 9.14.3, Docker) non exécuté en CI : facturation du compte en échec.
  - [ ] Plancher Copier relevé de 9.0.0 à 9.14.3 (note `MIGRATION.md`) : à confirmer par le mainteneur.
  - [ ] Fiches co-propriétaires des périmètres `workflow` et `quality` non tracées (liste dans la PR).
- PR en brouillon : https://github.com/qhuy/ai_context/pull/26 (base `claude/exciting-mayer-rfk4er`, titre préfixé « [non abouti] »).

## 2026-11-26 — reprise hors option de chantier : correction de P5 (demande du mainteneur)
- Cadre : lot non abouti repris sur sa branche (`dev-chantier.md`, « Relance demandée par l'opérateur », point 2) ; ni `aic.sh dev round`, ni écriture dans le dossier du chantier. Branche vérifiée à 12c121ff, identique à `origin`.
- Test d'abord : volet GEN-5 réécrit avec les trois contre-exemples de Codex (clé `"paths"` entre guillemets ⇒ `full` ; document entièrement compact ⇒ refus explicite ; `/v1/notes:` dans une description multiligne ⇒ `core`) et onze autres contrats, valeur fournie prioritaire, valeur invalide refusée, `make check` arrêté sur contrat illisible puis vert avec profil fourni. Rouge constaté : « profil « core » au lieu de « full » » sur la clé `"paths"` entre guillemets.
- Correction : lecteur structurel en awk dans `starter.mk` (`STARTER_PROFILE_AWK`), refus explicite (`unreadable`) hors du sous-ensemble lu ; décision en six lignes dans la fiche.
- Vert : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh`.

## 2026-11-26 — ronde 7 (Codex gpt-6-astra, effort high, revue croisée, plage 5f8b742..9bb7c3f)
- Revue adverse de vérification : `VERDICT: go avec réserves` (P1 à P4 levés ; P5 non levé, mineur). Complétude : `COMPLETUDE: 1 manques` (même point). Défauts ouverts : 1. Les trois contre-exemples de la ronde 6 sont confirmés corrigés.
- Nouveaux contre-exemples de P5 : document entièrement indenté (clés de premier niveau en colonne 2) ⇒ `core` au lieu de `full` ; fusion `<<: *common` à la racine qui apporte `paths` ⇒ `core` silencieux au lieu d'un refus.
- Correction : le lecteur prend l'indentation de la première clé comme niveau du document, refuse toute ligne moins indentée et toute clé de fusion à la racine. Fermés d'avance, même famille : marque d'ordre d'octets (lecture en octets, `LC_ALL=C`), fins de ligne Windows, second document, valeur compacte ou entre guillemets qui continue sur la ligne suivante (une fausse clé apparaîtrait au bon niveau). Rouge constaté sur le document indenté puis sur la marque d'ordre d'octets ; vert après correction.
- Preuve : GEN-5, vingt-sept contrats, et pour deux contrats illisibles (compact, fusion à la racine) : `make check` arrêté avant la conformité, vert avec `CONFORMANCE_PROFILE=full` effectivement transmis.
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert.

## 2026-11-26 — ronde 8 (Codex gpt-6-astra, effort high, revue croisée, plage 5f8b742..f414c72)
- Revue adverse : `VERDICT: go avec réserves` (P1 à P4 levés ; P5 non levé, mineur). Complétude : `COMPLETUDE: 1 manques` (même point). Défauts ouverts : 1. Les deux contre-exemples de la ronde 7 sont confirmés corrigés.
- Nouveaux contournements du lecteur awk : ancre ou étiquette `!!map` avant une collection compacte multiligne ; guillemet échappé ou apostrophe doublée dans une chaîne multiligne. Une fausse route apparaît au bon niveau et donne `full`.
- Cause commune : une lecture partielle du YAML. Correction de cause : le lecteur awk est remplacé par `yq` v4 (local, sinon image figée `mikefarah/yq:4.54.3` par Docker, sinon refus explicite) ; alias et fusions résolus ; contrat invalide ou sans table `paths` ⇒ refus explicite. Décision réécrite dans la fiche.
- Preuves : GEN-5, trente-quatre contrats (dont tous les contre-exemples des rondes 6 à 8, attendus à leur vérité YAML : `core` pour les fausses routes, `full` pour les contrats compacts, indentés ou fusionnés) ; `STARTER_YQ=none` ⇒ refus ; lecture par Docker prouvée avec un faux `docker` qui enregistre l'appel (`run --rm -i mikefarah/yq:4.54.3`) et le relaie au vrai `yq` ; `make check` arrêté sur contrat illisible, vert avec `CONFORMANCE_PROFILE=full` transmis.
- Non vérifié : le téléchargement réel de l'image `mikefarah/yq:4.54.3` ; sur ce poste, `docker pull` reste bloqué dans l'assistant d'identifiants de Docker Desktop.
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert.

## 2026-11-26 — ronde 9 (Codex gpt-6-astra, effort high, revue croisée, plage 5f8b742..cbf9b95)
- Revue adverse : `VERDICT: go avec réserves` (P1 à P4 levés ; P5 non levé : fusions hors norme ; N1 nouveau : `paths: null` ou `false` remplacé par une table vide). Complétude : `COMPLETUDE: 3 manques` (fusions, `paths` invalide, repli Docker réel sans preuve obligatoire). Défauts distincts ouverts : 3. Les contre-exemples des rondes 6 à 8 sont confirmés corrigés par `yq`.
- Fusions : `yq` résout par défaut une clé de fusion en écrasant la valeur explicite (comportement hors norme, documenté par yq). Correction : tout lecteur reçoit `--yaml-fix-merge-anchor-to-spec=true` ; un `yq` local qui ne l'accepte pas n'est pas retenu. Preuve : quatre contrats (fusion avant et après la clé explicite, dans les deux sens `core`/`full`).
- `paths` invalide : le type est contrôlé avant tout remplacement ; `paths` nul, faux ou vide ⇒ refus explicite. Preuve : trois contrats.
- Repli Docker réel : l'image `mikefarah/yq:4.54.3` est maintenant présente (téléchargement anonyme avec une configuration Docker temporaire, l'assistant d'identifiants de Docker Desktop restant bloqué). Le test l'exécute pour de vrai sans `yq` local utilisable : profils, fusion, refus et `make check` vert ; obligatoire avec `AIC_STARTER_REQUIRE_TOOLS=1` (job `copier-floor` de la CI), téléchargement borné à deux minutes.
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert.

## 2026-11-26 — ronde 10 (Codex gpt-6-astra, effort high, revue croisée, plage 5f8b742..c719b93)
- Complétude : `COMPLETUDE: rien à ajouter` (fusions, `paths` invalide et repli Docker réel levés). Revue adverse : `VERDICT: go avec réserves` (P1 à P6 levés ; N2 nouveau, mineur : deux clés `paths` dans le même document, YAML invalide, recevaient un profil selon leur ordre). Défaut ouvert : 1.
- N2 : avant la résolution des fusions, `yq` vérifie qu'aucune table n'a de clé dupliquée, à tous les niveaux ; sinon refus explicite. Les ancres réutilisées et les fusions valides restent acceptées. Preuve : cinq contrats ajoutés à GEN-5 (deux ordres pour `paths`, doublon dans `paths`, doublon profond, ancre réutilisée ⇒ `full`), plus un doublon dans le repli Docker réel.
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert, repli Docker réel compris.

## 2026-11-26 — ronde 11 (Codex gpt-6-astra, effort high, revue croisée, plage 5f8b742..d545376)
- Complétude : `COMPLETUDE: rien à ajouter` (deuxième ronde de suite). Revue adverse : `VERDICT: go avec réserves` (P1 à P6 levés, doublons littéraux corrigés ; P7 non levé, mineur : une clé ancrée `&p paths` suivie de son alias `*p` comme seconde clé échappait au contrôle des doublons). Défaut ouvert : 1.
- P7 : toute ancre ou tout alias employé comme clé de table est refusé (`kind == "alias"` ou ancre non vide sur la clé), en plus des doublons littéraux ; les ancres et alias de valeurs et les fusions restent acceptés. En route, une erreur de priorité d'opérateurs de `yq` (`and` suivi de `|`) a été trouvée par la sonde et corrigée par des parenthèses complètes. Preuve : quatre contrats ajoutés à GEN-5 (clé alias dans les deux ordres, clé alias dans `paths`, clé ancrée seule) et un cas dans le repli Docker réel.
- Rejoué : `AIC_STARTER_LIVE=1 AIC_STARTER_REQUIRE_TOOLS=1 bash tests/unit/test-starter-engine.sh` vert, repli Docker réel compris.

## 2026-11-26 — ronde 12 (Codex gpt-6-astra, effort high, revue croisée, plage 5f8b742..a391419) : convergence
- Revue adverse : `VERDICT: go` (P1 à P7 levés, aucun nouveau constat). Complétude : `COMPLETUDE: rien à ajouter` (troisième ronde de suite). Codex n'a plus rien à ajouter sur les deux questions.
- Non-régression de cette ronde : un premier passage a donné `BASELINE: regression` sur un seul test, `test-features-for-path-relevance-ranking`, sorti en code 141 (« Broken pipe » d'écriture dans `features-for-path.sh` sous charge parallèle) ; vert cinq fois seul, script et test non touchés par le lot ; second passage `BASELINE: ok reason=suite-verte`, 113/113. Instabilité préexistante signalée dans la PR.
- Bilan de la reprise hors option de chantier : rondes 7 à 12, défauts ouverts 1, 1, 3, 1, 1, 0 ; total du lot : douze rondes adverses et douze rondes de complétude.

## 2026-11-26 — aic-dev : PR mise à jour (livraison)
- Preuve : `.docs/features/core/starter-engine/review/2026-11-26-9f9b2d7b.md` (`verdict: go`, `level: risky`, `crossed: yes`, plage 5f8b742..a391419), exportée par `aic-dev-export-evidence.sh` ; la preuve « non abouti » précédente reste dans le dossier, périmée.
- À vérifier avant merge :
  - [ ] Job `copier-floor` et matrice `starters-matrix.yml` : non exécutés en CI (facturation du compte en échec) ; verts en local (Copier 9.14.3, Docker, repli `yq` réel).
  - [ ] Relèvement du plancher Copier à 9.14.3 : à confirmer.
  - [ ] Fiches co-propriétaires des périmètres `workflow` et `quality` non tracées (liste dans la PR).
  - [ ] Instabilité préexistante de `test-features-for-path-relevance-ranking` sous charge parallèle (hors lot).
- PR https://github.com/qhuy/ai_context/pull/26 mise à jour : titre sans « [non abouti] », description de livraison, sortie du brouillon (comme les PR 24 et 25), tête 81235bf1 ; non fusionnée.

## 2026-11-26 — Effets du lot 04 (core/starter-api-contract) sur la mécanique de génération

- Trace de co-propriété : le lot 04 modifie des fichiers de cette fiche sans en changer les décisions.
- `template/starter.mk` : la cible `contract` lint d'abord `apps/api/openapi.yaml` avec la suite `infra/conformance` (profil déduit par la même lecture `yq`), puis contrôle la dérive du client ; `make check` est donc rouge sur un contrat qui n'est pas un OpenAPI 3.1 valide, même avec `CONFORMANCE_PROFILE` fourni.
- `template/.github/workflows/app-ci.yml` : l'étape `contract-drift` lance aussi `make -f starter.mk contract` (toujours six étapes).
- `template/.gitignore` : ignore `infra/conformance/bin/` (binaire construit par `make check`).
- `template/apps/*/Makefile` provisoires des back : message de la cible `conformance` mis à jour (la suite existe désormais).
- `template/docs/starter.md.jinja` : section « Contrat d'API et suite de conformité », dossier `infra/conformance/`, utilisatrice d'essai `carol`.
- `tests/unit/test-starter-engine.sh` : liste du code de départ étendue à `infra/conformance`, binaire ignoré ; contrat de référence en profil `full`, profil `core` prouvé sur le contrat sans notes ; `make check` rouge sur contrat invalide, transmission du profil prouvée par `make conformance` ; détecteur de secrets : heuristique « nom = valeur » limitée aux fichiers qui ne sont pas du Go (motifs stricts et gitleaks inchangés). Vert après adaptation.
- Ronde 3 du lot 04 : le royaume reçoit `revokeRefreshToken: true` et `refreshTokenMaxReuse: 0` (rotation des jetons de rafraîchissement) ; l'heuristique « nom = valeur » du détecteur de secrets de GEN-6 ignore ces deux réglages nommés seulement quand leur valeur est un booléen ou un entier (une valeur texte reste analysée).

## 2026-11-27 — Socle Go livré (lot 05, core/starter-go-api) : test de la mécanique adapté

- `tests/unit/test-starter-engine.sh` : la liste des fichiers attendus d'un back est lue dans le dossier de sa techno (`template/apps/{% if back_tech == '<techno>' %}api{% endif %}`), sorties `apps/*/bin` exclues ; la mécanique (GEN-4 à GEN-9, s3b) s'éprouve sur un bouchon du `Makefile` d'un back livré (`stub_back`), GEN-4 sur un rendu neuf ; le vrai `make check` des entrées Go de la matrice tourne avec `AIC_STARTER_LIVE=1`, ports et projet Compose isolés ; boucle GEN-4 lue par NUL (dossiers de techno à espaces) ; CI générée à sept étapes (`conformance`).
- `template/starter.mk` : cible `infra-db` (PostgreSQL seul) ; `template/.env.example` : variables du back ; `template/.github/` : étape `conformance`, Dependabot `gomod` et `docker` ; `template/infra/compose.yaml` : nom d'hôte fixe du fournisseur d'identité (`--hostname`, `--hostname-backchannel-dynamic`). Décisions : fiche `core/starter-go-api`.

## 2026-11-29 — Trace du lot 06 (core/starter-expo-app)

- `test-starter-engine.sh` connaît les fichiers du socle Expo et remplace, hors volet réel, le Makefile du front livré et celui de son client par un bouchon ; `starters-matrix.yml` gagne le job `expo-app` ; `app-ci.yml` installe Node 26.13.1 quand `apps/mobile` existe ; `dependabot.yml` suit `npm` ; `packages/api-client` génère un client TypeScript pour `front_tech=expo` ; `docs/starter.md` décrit le socle Expo. Contrat de cibles inchangé.

## 2026-11-30 — Trace du lot 07 (core/starter-dotnet-api)

- Le back .NET n'a plus de `Makefile` provisoire : `test-starter-engine.sh` éprouve sa mécanique sur le bouchon, comme pour le Go, sans modification du test. `app-ci.yml` installe le SDK de `apps/api/global.json` et l'étape `perf-baseline` publie aussi le back .NET de la version de base (message du Go conservé) ; `dependabot.yml` gagne `nuget` ; `docs/starter.md` décrit le socle .NET ; `starters-matrix.yml` gagne le job `dotnet-api`.

## 2026-11-30 — Trace du lot 08 (core/starter-react-web)

- Le front React n'a plus de `Makefile` provisoire : `test-starter-engine.sh` connaît les fichiers du socle React (`apps/web`, ses sorties `out/`, `.next/`, `coverage/` ignorées) et du client TypeScript, désormais rendu pour `front_tech` `expo` ou `react` ; le scénario s3c (activation sur un projet qui a déjà son `Makefile`) éprouve la mécanique sur le bouchon du front livré, et la vérification « le front ne tourne pas après l'échec du back » reconnaît aussi le bouchon et la ligne `==> apps/web: make` de `starter.mk`. `app-ci.yml` installe Node 26.13.1 quand `apps/mobile` ou `apps/web` existe ; `dependabot.yml` gagne les groupes `next` et `shadcn-ui` ; `docs/starter.md` et `.ai/rules/front.md` décrivent le socle React ; `starters-matrix.yml` gagne le job `react-web`. Contrat de cibles inchangé.

## 2026-12-01 — Trace du lot 09 (core/starter-python-api)

- Le back Python n'a plus de `Makefile` provisoire : `test-starter-engine.sh` éprouve sa mécanique sur le bouchon, et le scénario s3c (activation de `back_tech=python` sur un projet qui a déjà son `Makefile`) pose désormais aussi le bouchon du back livré. `app-ci.yml` installe uv 0.13.10 (`astral-sh/setup-uv`, figée par empreinte) quand `apps/api/uv.lock` existe ; l'étape `perf-baseline` passe avant `make lint` (la comparaison d'image de `make build` tournait sans image de base : réserve C4 du lot 07) et prépare aussi les sources et l'image Python de la version de base ; son message devient « No base version with a Go, .NET or Python back » et le test vérifie le nouvel ordre des étapes. `dependabot.yml` gagne `uv` ; `docs/starter.md` décrit le socle Python ; `starters-matrix.yml` gagne le job `python-api`. Contrat de cibles inchangé.

## 2026-12-01 — Trace du lot 10 (core/starter-flutter-app)

- Le front Flutter n'a plus de `Makefile` provisoire : `test-starter-engine.sh` éprouve sa mécanique sur le bouchon (inchangé). La liste attendue des fichiers du client généré dépend désormais du front : fichiers TypeScript (`front_tech in ['expo', 'react']`) ou Dart (`front_tech == 'flutter'`), filtrés par texte exact (les crochets du nom conditionnel étaient lus comme motif par `find -path`). Les sorties d'outils Flutter (`.dart_tool`, `build`, traductions générées, fichiers natifs générés) sont écartées de la liste réelle, comme celles des autres fronts. `dependabot.yml` gagne `pub` ; `docs/starter.md` décrit le socle Flutter ; `starters-matrix.yml` gagne le job `flutter-app`. Contrat de cibles inchangé.

## 2026-12-07 — test rendu robuste

- 2026-12-07 : test `tests/unit/test-starter-engine.sh` rendu robuste ; make check lit le profil du contrat avec un yq mikefarah v4 récent ou par Docker : sans l'un ni l'autre, les rendus et leurs contrôles de fichiers tournent, et seuls les blocs qui lancent `make check`, la conformité ou la lecture du profil sont sautés, chacun avec un message (le test échoue d'emblée si les outils sont exigés). Aucun changement de comportement du produit.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-engine.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — règles contradictoires

- Sujet 1 (`docs/audit/2026-12-19-inventaire-regles.md`, HANDOFF depuis `quality/doc-freshness`) : `template/.cursor/rules/front.mdc.jinja` et `back.mdc.jinja` disent « un scope primaire par tâche » au lieu de « par tour » ; `template/.ai/quality/QUALITY_GATE.md.jinja` traversé par les sujets 2 et 3. Moteur et socles inchangés.

## 2026-12-19 — clones de Copier en échec au hasard (quality/gate-rapide)

- `tests/unit/test-starter-engine.sh` : le dépôt source du test est cloné avec `maintenance.auto=false`, pour que git ne regroupe pas ses objets pendant que Copier le clone ; en cas d'échec, le test affiche la fin du journal de Copier et non plus le début. Aucune vérification retirée.
- Cause, mesures et contre-épreuve : `.docs/features/quality/gate-rapide.worklog.md`, entrée du 2026-12-19.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `copier.yml` : `.ai/.tfignore` exclu hors `tfvc`/`auto` ; message d'installation TFVC complété ; aucun effet sur le code de départ.

## 2026-12-26 — règles Cursor sans le module regles

- `.cursor/rules/back.mdc` et `front.mdc` renvoient à `.ai/project/index.md` quand le module `regles` est absent (`core/noyau-et-modules`).

## 2026-12-27 — `make remove-example` réparé et matrice de nouveau jouable

- **`make remove-example` échouait toujours**, dans les six applications : l'expression donnée à yq était coupée par `\` en fin de
  ligne à l'intérieur d'apostrophes, et yq refuse ce caractère (« invalid input text », versions 4.44.3, 4.45.4 et 4.54.3). Avec un
  back, les dossiers de l'exemple étaient déjà supprimés à ce moment. L'expression tient maintenant sur une ligne.
- Nouveau test sans Docker, `tests/unit/test-starter-remove-example-contract.sh` : rouge avant, vert après, sur les six applications.
- `expo-app` et `react-web` tournent sur `ubuntu-24.04` : `ubuntu-latest` est passé à la 26.04, que Playwright 1.59.1 refuse.
- HANDOFF : dépendance vulnérable vers `core/starter-dotnet-api`, format vers `core/starter-python-api`.

## 2026-12-27 — test du moteur sur une machine sans Go ni Docker

- Le Mac de GitHub n'a ni Go ni Docker : `make check` ne peut pas y construire la suite de conformité, et `test-starter-engine.sh` échouait.
  Ces blocs y sont sautés avec une ligne qui le dit, comme sans lecteur YAML ; ils restent obligatoires dans la matrice
  (`AIC_STARTER_REQUIRE_TOOLS=1`) et joués sous Linux.

## 2026-12-27 — fichiers laissés à l'administrateur après l'arrêt de `make dev` en conteneur

- Constat des contrôles GitHub, volets réels Go et .NET : après `docker stop` du conteneur de `make dev`, `bin/` appartient encore à
  l'administrateur. En Go, le nettoyage du test échoue ; en .NET, le `make dev` suivant, lancé avec le SDK du poste, ne peut plus publier.
- Cause : l'arrêt tuait le shell du conteneur avant son `chown`, et la cible avec lui, sans arrêt propre. Reproduit avec Docker
  sous Linux (fichiers à l'utilisateur 0, code 143) ; invisible sur Docker Desktop pour Mac, qui traduit les propriétaires.
- Correction dans les quatre Makefile qui rendent leurs fichiers ainsi (Go, Python, .NET, Flutter) : le shell transmet l'arrêt à la
  cible, attend sa fin, puis rend les fichiers ; un arrêt reçu juste au lancement est transmis aussi (perdu une fois sur une
  machine chargée avec la première écriture). Vérifié avec Docker par `docker stop` et par Ctrl-C : fichiers rendus, code 0.
- Nouveau test sans Docker, `tests/unit/test-starter-toolchain-stop-contract.sh`, rouge avant, vert après ; les trois volets réels des
  backs refusent maintenant tout fichier étranger après l'arrêt.
- `test-starter-engine.sh` : le contrôle des chemins générés ne compte plus ce que les `.gitignore` livrés ignorent (`obj/` en .NET,
  `.venv/` en Python) ; un fichier inattendu non ignoré reste signalé.
- Même défaut dans les conteneurs Node (React, Expo, client de l'API), qui ne rendaient jamais leurs fichiers : la commande passe
  maintenant par la même enveloppe, sans perdre le clavier d'Expo. Essai avec Docker : `make preview` servi puis arrêté, fichier
  étranger rendu. Le volet réel React refuse un fichier étranger après la construction en conteneur.
- Playwright 1.59.1 fige `playwright install` avec Node 26 : HANDOFF vers `core/starter-expo-app` et `core/starter-react-web`.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-starter-engine.sh`.

## 2026-12-27 — Cache Go supprimable et fin du volet réel
- Constat : sur GitHub, `copier-floor` réussit tous ses essais puis rend le code 1 : `rm -rf` ne peut pas effacer
  `apps/api/bin/.go/mod`. Invisible en local, où les essais tournent en administrateur.
- Cause : Go range ses modules en lecture seule. Reproduit sous un compte ordinaire : 7 fichiers restent après suppression ;
  aucun avec `-modcacherw`. L'utilisateur d'un projet sans la techno du back sur son poste rencontrait le même refus.
- Correction : `-modcacherw` dans les trois `Dockerfile.toolchain` des backs, contrôlé par
  `test-starter-toolchain-stop-contract.sh` ; le nettoyage de `test-starter-engine.sh` rend les fichiers modifiables d'abord,
  comme les six tests de projets de départ.

## 2026-12-27 — contrôles GitHub allégés

- (porteur `quality/gate-rapide`, § Lot 4) `starters-matrix` garde ses quinze entrées. Sur une demande de fusion, il ne part que si le code de départ change et
  joue les trois entrées marquées `demande: true`. Branche principale, lundi et lancement à la demande : tout.
- `copier-floor` ne rejoue plus les quinze `make check` réels de la matrice (`AIC_STARTER_LIVE_MATRIX=0`) : même version de Copier.

## 2026-12-27 — Premier passage complet sous Windows (core/aic-shell-windows-arguments)

- Le volet Docker du test demande des conteneurs Linux : la machine Windows de GitHub a un Docker limité aux conteneurs Windows.

## 2026-12-27 — Rapport d'un échec de la matrice

- Quand `make check` échoue dans la matrice, `test-starter-engine.sh` montre aussi les lignes `FAIL` de la suite de conformité, pas seulement les trente dernières lignes.
