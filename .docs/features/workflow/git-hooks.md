---
id: git-hooks
scope: workflow
title: Git hooks (commit-msg + post-checkout + post-commit + pre-commit + pre-push)
status: done
depends_on:
  - core/feature-mesh
  - core/feature-index-cache
  - workflow/auto-worklog
touches:
  - template/.githooks/**
  - .githooks/**
  - .ai/scripts/check-commit-perimeter.sh
  - template/.ai/scripts/check-commit-perimeter.sh.jinja
  - tests/unit/test-check-commit-features-relevance.sh
  - tests/unit/test-pre-commit-worklog-stage.sh
  - tests/unit/test-check-commit-perimeter.sh
  - tests/unit/test-pre-push-base-branch.sh
touches_shared:
  - template/.ai/scripts/check-commit-features.sh.jinja
progress:
  phase: done
  step: "preuve live 2026-09-12 : commit 66a912a en worktree test/git-hooks-proof démontre que check-commit-perimeter.sh détecte un fichier entré hors touches: déclarés ; comportement de passe-partout du hook pré-commit confirmé"
  blockers: []
  resume_hint: "DONE : fiche clôturée après preuve. Limites restantes : détecteur checkout-partagé (hors périmètre), items B1–B5 du registre pilot (attente transmission)"
  updated: 2026-12-26
type: feature
keywords:
  - activer via core.hooksPath
  - commit feat refusé
  - convergence universelle multi-agent
  - parité Claude Codex Cursor Gemini
  - index reconstruit après checkout
  - ne bloque jamais le commit
  - contournement --no-verify
  - features_matching_path mutualisé
  - fichier ajouté au commit sans le dire
  - le hook a re-stagé une fiche d'une autre tâche
  - comparer fichiers prévus stagés et commités
  - contrôle du périmètre réel après commit
  - checkout partagé entre plusieurs tâches
---

# Git hooks

## Résumé

Cinq hooks Git (`commit-msg`, `post-checkout`, `post-commit`, `pre-commit`, `pre-push`) font respecter le mesh au moment du commit, tiennent `.feature-index.json` à jour entre branches, protègent la branche par défaut du dépôt distant et garantissent une auto-progression agent-agnostic. C'est le point de convergence universel qui assure la parité Claude / Codex / Cursor / Gemini / Copilot / humain CLI.

## Objectif

Faire respecter le mesh au moment du commit et tenir l'index à jour entre branches.

## Périmètre

### Inclus

- Les cinq hooks livrés : `commit-msg` (validation Conventional, garde `feat:`, clé secrète), `post-checkout` (rebuild d'index), `post-commit` (trace des commits non contrôlés, baseline du mode « fiches hors VCS »), `pre-commit` (auto-progression universelle) et `pre-push` (réécriture ou suppression de la branche par défaut du dépôt distant).
- Activation via `git config core.hooksPath .githooks && chmod +x .githooks/*` (étape 2 du `_message_after_copy`).
- Le matching des fichiers stagés contre `touches:`, mutualisé avec les hooks Claude via `_lib.sh` (`features_matching_path`).

### Hors périmètre

- Le rejouage CI des validations en cas de contournement local (`--no-verify`, `core.hooksPath` désactivé) : couvert par `quality/ci-guard`.
- La logique d'auto-progression elle-même (`auto-progress.sh`) et le hook Claude `Stop`, portés par `workflow/conversational-skills`.
- La construction de l'index (`workflow/auto-worklog`, `core/feature-index-cache`) : le hook ne fait que l'invoquer.

## Invariants

- `commit-msg` bloque un commit `feat:` tant qu'aucun fichier `<docs_root>/features/**` n'est touché.
- `commit-msg` bloque aussi tout message qui omet un préfixe déclaré dans `delivery.required_commit_trailers` ; configuration absente ou vide = aucun contrôle supplémentaire.
- `pre-commit` **ne bloque jamais** : toute erreur interne (index absent, jq manquant, pattern non résolu) se résout en exit 0 silencieux.
- `pre-commit` est idempotent : si le hook Claude `Stop` a déjà auto-progressé dans le tour, `.session-edits.flushed` est vide ou les phases sont déjà basculées → no-op.
- Le matching stagé ↔ `touches:` partage exactement la sémantique des hooks Claude (même `_lib.sh`), sans logique `jq startswith/endswith` dupliquée.
- La langue du message est imposée par `commit_language` (fr/en).

## Comportement attendu

- `commit-msg` : valide Conventional Commits ; si type `feat:`, exige qu'au moins un fichier `<docs_root>/features/**` soit touché par le commit ; si `delivery.required_commit_trailers` est renseigné, exige une ligne commençant par chacun des préfixes configurés.
- `post-checkout` : rebuild de `.feature-index.json` (le mesh peut diverger entre branches).
- `pre-commit` : **auto-progression universelle**. Dérive les features couvertes par les fichiers stagés, matérialise `.ai/.session-edits.flushed`, invoque `auto-progress.sh`, puis re-stage fiche **et** worklog des seules features couvertes par un fichier stagé dans ce commit. Une trace résiduelle d'une session interrompue peut faire basculer une fiche dans le working tree, mais n'entre pas dans un commit qui ne la concerne pas. Chaque re-stage effectif est annoncé sur stderr (`ai_context pre-commit : re-stage <chemin> (<scope/id>)`). Non bloquant (exit 0 garanti).
- `check-commit-perimeter.sh` : compare une liste de chemins prévus (un chemin ou glob par ligne, sémantique `touches:`) au périmètre réellement stagé (`--staged`) ou commité (`--commit REV`, défaut `HEAD`). Fichier présent hors liste → ❌ exit 1 ; chemin exact attendu absent → ⚠️ informatif. Lecture seule. `aic-ship` capture `git diff --cached --name-only` juste avant le commit et lance ce contrôle juste après.
- Activation : `git config core.hooksPath .githooks && chmod +x .githooks/*` (étape 2 du `_message_after_copy`).

- `commit-msg` (depuis le 2026-10-17, phase A de `quality/review-evidence-gate`) : après succès des
  refus historiques de `check-commit-features.sh`, avertissement non bloquant `AIC_REVIEW_WARNING:`
  si la preuve de revue du changement indexé n'est pas validée ; un commit qui passait passe toujours.

## Contrats

- Bloquant pour `feat:` sans feature touchée.
- Bloquant pour une ligne contractuelle configurée et absente du message complet ; absent ou liste vide reste un no-op.
- Non bloquant pour `chore`, `docs`, `fix` (warning si message hors Conventional).
- `pre-commit` **ne bloque jamais** un commit : toute erreur interne (absence d'index, jq manquant, pattern non résolu) → exit 0 silencieux.
- `commit-msg` refuse une ligne ajoutée à l'index qui contient une clé secrète de forme connue (liste étroite, valeur
  jamais réaffichée, marqueur `EXAMPLE`, `FAKE` ou `xxxx` pour un exemple) ; un en-tête de clé privée est signalé,
  comme une clé déjà enregistrée dans le commit qu'une fusion, un cherry-pick ou un rebase rejoue.
- `check-commit-features.sh` appelé par Claude rend 2 seulement pour un refus décidé. Une panne du script (fichier
  temporaire impossible, contrôle des fiches ou index en échec) rend 1 : elle est annoncée sur stderr et ne bloque pas la
  commande. En hook Git et en appel explicite, une panne refuse toujours le commit, avec le code 1.
- Avant de juger un `git commit` lu dans une commande, il lit les guillemets, les échappements et les commentaires comme
  le shell : un texte cité n'est pas pris pour un commit, une vraie commande après un texte cité est jugée. Le
  premier `git commit` qui serait exécuté est jugé, même après un autre seulement cité. Un heredoc ou
  un `cd` placé avant renvoie au hook Git ; les accents graves ne sont pas suivis.
- `pre-push` refuse un envoi forcé qui réécrit, ou une suppression, sur la branche par défaut du dépôt distant ; branche
  par défaut inconnue : signalement seulement. Tout autre envoi passe, sans accès réseau de plus ; la barrière de livraison
  (`quality/review-evidence-gate`) signale ensuite ce qui manque, et ne refuse que sous `delivery.barrier: refuse`.
- Tous les hooks du gabarit sont livrés exécutables : dans un projet neuf, régler `core.hooksPath` suffit. Une mise à
  jour (`copier update`) laisse tel quel un `pre-commit` ou un `post-checkout` que le projet n'a ni modifié ni rendu
  exécutable : `chmod +x .githooks/*` reste nécessaire. Un tel hook modifié par le projet reçoit le droit.
- Langue du message imposée par `commit_language` (fr/en).
- Idempotence : si le hook Claude `Stop` a déjà auto-progressé dans le même tour, `.session-edits.flushed` est vide ou les phases sont déjà basculées → `pre-commit` est un no-op.
- `pre-commit` n'ajoute jamais un fichier au commit en silence : tout re-stage est annoncé sur stderr, et seul un fichier d'une feature couverte par un fichier stagé dans ce commit peut être re-stagé.
- `check-commit-perimeter.sh` est en lecture seule et n'a d'autorité que sur la liste qu'on lui passe : il n'infère pas le périmètre depuis les fiches.

## Décisions

- `pre-commit` retenu comme **point de convergence universel** de l'auto-progression (option B) : le hook Claude `Stop` seul ne couvrait que Claude Code, rupture de garantie pour les autres agents du multiselect `agents`. Option A (acter Claude-first) rejetée — rupture de promesse multi-agent ; option C (wrapper script) rejetée — friction d'invocation.
- `pre-commit` **non bloquant par construction** : il améliore l'état du mesh sans jamais empêcher un commit, donc une défaillance d'outillage ne casse pas le flux de l'utilisateur.
- Garde `feat:` **bloquante** mais types `chore`/`docs`/`fix` **non bloquants** (simple warning hors Conventional) : on force la doc là où elle est due sans freiner le travail courant.
- Sémantique de matching factorisée dans `_lib.sh` plutôt que dupliquée : une seule source de vérité partagée avec les hooks Claude évite les divergences.
- **2026-09-12** — Re-stage borné et annoncé plutôt qu'un journal d'état : `auto-progress.sh` vide la trace après usage (idempotence), donc aucune preuve ne subsiste après le commit de ce que le hook a ajouté. Une ligne stderr au moment du commit et un contrôle post-commit sur la liste prévue rendent l'écart visible sans nouveau fichier d'état ni règle par tour. La restriction du re-stage aux features du commit étend au fichier fiche la règle déjà posée pour le worklog (même raison : historique hors intention).
- **2026-09-12** — *(Dépassée : `post-commit` existe depuis le 2026-09-22, baseline des fiches hors VCS, et trace les commits non contrôlés depuis le 2026-12-20.)* Pas de hook `post-commit` : il ne pourrait pas connaître l'intention (la liste prévue) et ne s'exécute pas chez les agents sans `core.hooksPath`. Le contrôle vit dans `aic-ship`, qui tient la liste avant/après.

## Validation

- Smoke-test : un commit `feat:` sans fiche `features/**` stagée doit être rejeté par `commit-msg` ; avec fiche stagée, il passe.
- `tests/unit/test-required-commit-trailers.sh` : clé absente, liste vide et préfixes satisfaits passent ; un préfixe manquant bloque et est nommé.
- `tests/unit/test-targeted-regressions.sh` : chaque hook du gabarit est exécutable dans l'index Git ; sur un rendu neuf
  avec le seul réglage `core.hooksPath`, sans `chmod`, un commit exécute `pre-commit`.
- Smoke-test `pre-commit` : des fichiers stagés couvrant une feature en phase `spec` déclenchent la bascule `spec→implement` au `git commit`, fiche ET worklog re-stagés. Test unitaire : le worklog d'une feature touchée par un fichier stagé dans le commit est re-stagé ; le worklog d'une trace résiduelle (feature non touchée par ce commit) ne l'est pas.
- Non-blocage `pre-commit` : un environnement sans `jq` ou sans `.feature-index.json` doit aboutir à exit 0 sans bloquer le commit.
- Idempotence : un second `git commit` immédiat (phases déjà basculées) est un no-op.
- `tests/unit/test-pre-commit-worklog-stage.sh` : la fiche d'une trace résiduelle n'est pas re-stagée ; chaque re-stage effectif est annoncé sur stderr ; aucune annonce pour la feature résiduelle.
- `tests/unit/test-pre-push-base-branch.sh` : vrais envois vers un dépôt local ; huit formes de réécriture ou de
  suppression de la base refusées, adresse d'envoi distincte comprise ; tout autre envoi accepté.
- `tests/unit/test-check-commit-features-relevance.sh` : treize cas refusés (sept
  fournisseurs, quatre suites banales comme `abcd` ou `1234`), sept lignes voisines acceptées ; fusion et cherry-pick : clé déjà enregistrée signalée, clé ajoutée refusée.
- `tests/unit/test-check-commit-perimeter.sh` : fichier hors liste → exit 1 et listé ; glob couvrant → exit 0 ; attendu absent → ⚠️ sans échec ; mode `--staged` avec liste sur stdin.

Preuve de clôture 2026-07-03 :

- Relecture `tests/smoke-test.sh` : bloc `[18/28] auto-progress : pre-commit bascule spec -> implement + snapshot history` couvre le resume hint.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/git-hooks` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` PASS.
- `bash tests/smoke-test.sh` PASS.

## Cross-refs

- Côté CI : `ci-guard` rejoue `check-features.sh` même si le hook local a été contourné (`--no-verify`).
- `pre-commit` est le **point de convergence universel** de l'auto-progression : garantit parité Claude / Codex / Cursor / Gemini / Copilot / humain CLI. Le hook Claude `Stop` (`auto-progress.sh` décrit dans `workflow/conversational-skills`) reste comme bonus de latence pour les utilisateurs Claude (bascule visible avant commit).
- Le matching des fichiers stagés contre `touches:` passe par `_lib.sh` pour partager exactement la même sémantique que les hooks Claude.

## Historique / décisions

- 2026-12-26 (demande de Huy, version 3.0.2) : deux blocages à tort de `check-commit-features.sh` corrigés. Toute panne
  devenait un code 2, donc un refus ; les guillemets étaient comptés sans lire les échappements, et un texte cité passait
  pour un commit. Détail, défauts semblables et limites dans le journal.
- Heuristique d'extraction du message commit (`-m "..."`, heredoc) : si format atypique, validation passe silencieusement. Limitation tracée dans PROJECT_STATE.md.
- **2026-04-24** — Réouverture (phase=implement) : ajout du hook `pre-commit` pour parité agent-agnostic. Décision prise dans le cadre de `workflow/conversational-skills` v3 (auto-progression invisible) : le hook Claude `Stop` seul ne couvrait que Claude Code, rupture de garantie pour les autres agents du multiselect `agents` copier. Option B retenue (git pre-commit = point de convergence universel) après comparaison avec option A (acter Claude-first — rejetée, rupture de promesse multi-agent) et option C (wrapper script — rejetée, friction d'invocation).
- **2026-04-24** — Refactor : `pre-commit` source `_lib.sh` et utilise `features_matching_path`, au lieu de dupliquer une logique `jq startswith/endswith`.
- 2026-05-03 : freshness documentaire rafraîchie après dogfood ; les contrats `commit-msg`, `post-checkout` et `pre-commit` restent inchangés.
- **2026-06-28** — **dogfooding de l'enforcement** (Phase 0 / A2 du frame `2026-06-28-audit-strategique-remediation`). Le repo source avait `core.hooksPath=/dev/null` (moat désactivé chez lui) — incohérent avec la promesse « convergence universelle au commit » qu'il vend. Réactivation : `git config core.hooksPath .githooks` sur le clone mainteneur (config git locale, non versionnable). Décision : `doctor` signale déjà l'absence (warn + action explicite) ; **pas** de hard-fail en `--strict` car les clones CI n'ont jamais `core.hooksPath` défini → faux positif garanti. La garantie en CI reste portée par `quality/ci-guard` (rejoue `check-features`), pas par les hooks locaux. L'activation reste donc un geste local documenté (`_message_after_copy` étape 2 + README).
- 2026-07-03 : DONE. Le smoke couvre la bascule pre-commit `spec -> implement`, snapshot history et idempotence.
- **2026-09-12** — Réouverture (phase=review) après la rétrospective de la migration Stade (ticketing.apps, commit `140bb779c` réécrit en `969cce35c`) : deux documents d'une autre feature sont entrés dans le commit initial, cause non démontrée. Lecture du hook : il pouvait re-stager la fiche de toute feature présente dans la trace, résiduelle comprise, sans rien afficher. Correctif générique : re-stage borné aux features du commit + annonce stderr ; `check-commit-perimeter.sh` pour comparer prévu / stagé / commité ; étape post-commit dans `aic-ship`.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.githooks/commit-msg` et son README (et miroirs) : après succès des refus historiques, avertissement non bloquant `AIC_REVIEW_WARNING:` si la preuve de revue du changement indexé n'est pas validée ; aucun commit qui passe aujourd'hui n'est refusé.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2) : `commit-msg` refuse une clé secrète de forme connue dans une ligne ajoutée (règle C36) et le nouveau `pre-push` refuse une réécriture ou une suppression de la branche par défaut du dépôt distant (règle P36). Écartés : les clés Google `AIza`, publiques dans les applications mobiles, et le refus d'un en-tête de clé privée, courant dans des clés de test.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2, réserve de la relecture) : une clé secrète qui contient `0000`, `1234` ou `abcd` est refusée ; seuls `xxxx`, `EXAMPLE` et `FAKE` marquent un exemple, comme la documentation le disait déjà. La fiche compte les cinq hooks livrés, au lieu de trois.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `commit-msg` signale en plus les blocages ouverts des fiches liées, par `check-commit-features.sh` ; `post-commit` appelle `check-delivery-barrier.sh post-commit`, qui affiche et note un commit fait sans les contrôles. Aucun refus nouveau.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : `pre-push` garde son refus, écrit dans le hook, puis appelle `check-delivery-barrier.sh pre-push`, qui signale ce qui manque aux commits envoyés. Aucun refus nouveau par défaut.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, lot « lecteur de configuration », décision du mainteneur « Oui, le lecteur d'abord ») :
  quand la barrière est en panne, `.githooks/pre-push` relit `delivery.barrier` par le lecteur commun et traite son code :
  réglage illisible, y compris `_lib.sh` qui ne se charge pas, l'envoi est refusé avec un message qui dit quoi réparer et
  que `git push --no-verify` passe. La fixture de `test-pre-push-base-branch.sh` reçoit `_lib.sh`, comme tout projet
  installé ; un cas final vérifie le refus sans lui. README des hooks et miroirs à jour.
- 2026-12-22 : `pre-commit` et `post-checkout` étaient livrés sans droit d'exécution, donc ignorés par Git tant que `chmod` n'avait pas été lancé. Ils sont désormais livrés exécutables, sans changement de contenu.
- 2026-12-25 (demande de Huy, « réparer les vérifications ») : `check-commit-features.sh` appelé par Claude rendait 1, code que Claude Code traite comme une erreur non bloquante : le refus s'affichait et le commit partait. Il rend maintenant 2. Le blocage étant réel, le script ne juge plus que ce qu'il lit sans ambiguïté avant l'exécution : un vrai `git commit` du dépôt courant, un message écrit en clair, et l'index seulement si la même commande ne le modifie pas (`git add … && git commit`, `-a`, `--amend`). Le reste revient au hook `commit-msg`, inchangé. Le rappel de tour signale une copie dont les hooks Git sont inactifs (`workflow/pre-turn-reminder`). Test : `test-check-commit-features-relevance.sh`.
- 2026-12-25 : `test-targeted-regressions.sh` reconnaît aussi la trace de Git 2.43, qui nomme le hook à la ligne `run_command` ; il échouait avec cette version alors que `pre-commit` tournait.
- 2026-12-25 (suite, relecture par un second agent) : cinq commandes légitimes étaient refusées, sans effet tant que le code était 1. `check-commit-features.sh` lit maintenant les arguments du seul `git commit`, mot à mot, jusqu'au premier séparateur hors guillemets : le texte d'une autre commande n'est plus pris pour le message, et `-am`, `-m"…"` ou un message par heredoc sont lus. L'index n'est jugé que si le commit n'a ni chemin ni option qui le change et si aucun `git` ne précède. Un fichier de message n'est lu que si rien ne précède le commit.
