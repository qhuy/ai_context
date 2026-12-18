# Worklog — quality/features-for-path-ranking-and-matcher-correctness

## 2026-05-06 23:05 — création
- Feature créée en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`.
- Scope : quality.
- Intent initial : ranker l'injection PreToolUse par spécificité du glob (top-K) ET corriger le matcher globstar pour bash 3.2 sur les patterns multi-niveaux.
- Bug matcher confirmé en local :
  - `_lib.sh:82-84` : `enable_globstar()` est `shopt -s globstar 2>/dev/null || true`, no-op silencieux sur bash 3.2 macOS.
  - `_lib.sh:118-121` : branche spéciale couvre uniquement `prefix/**` simple. Les patterns `src/**/*.ts`, `foo-*/**`, etc. retombent sur le glob Bash standard ligne 116, qui sur 3.2 traite `**` comme `*` (un seul niveau).
  - Bash local : `/bin/bash 3.2.57(1)-release arm64-apple-darwin25`. Critère P1 satisfait.
- Bug ranking confirmé : aucun tri, aucun top-K, aucune métrique de spécificité dans `features-for-path.sh`. Une feature avec `touches: src/**` matche tout fichier sous src/ et est injectée comme une feature avec `touches: src/auth/payment/intent.ts`.
- Décision Phase 2 : positionnée en #2 selon convergence Claude/Codex round 4, après `quality/review-delta-uncommitted-coverage` (#1).
- Approche par défaut : Option B (Codex round 3) — fix matcher comme prérequis interne du ranking, acceptance bloque livraison.
- Top-K par défaut envisagé : 3, configurable via `AI_CONTEXT_FEATURES_TOP_K`.
- Critère de spécificité par défaut envisagé : longueur du préfixe non-glob (decroissante), puis nombre de wildcards (croissant) en départage.
- Next : à reprendre dans un turn dédié pour passer en `status: active`, lire le code complet de `features-for-path.sh` + `_lib.sh`, arbitrer entre fix matcher A/B/C, implémenter ranking + acceptance, ajouter tests reproductibles.

## 2026-05-07 — correction post-review Codex
- Codex post-review du commit `736b5e0` : risque pointé sur le contrat exit code.
- Vérification factuelle :
  - [.claude/settings.json:26-35](.claude/settings.json:26) : PreToolUse Write|Edit|MultiEdit invoque `bash .ai/scripts/features-for-path.sh` avec timeout 3.
  - Consommateurs identifiés (5) : `aic.sh`, `auto-worklog-log.sh` (via `features_matching_path`), `measure-context-size.sh`, hook PreToolUse direct, hook PostToolUse via `auto-worklog-log.sh`.
  - Selon la doc Claude Code, un hook PreToolUse exit code 2 bloque l'opération. Sans clause explicite, l'auteur de l'implémentation pourrait choisir exit 2 sur pattern cassé et casser tous les hooks.
- Fix : ajout du **contrat dual exit code** dans la fiche.
  - Mode strict (CLI/doctor) : exit ≠ 0 autorisé, fail hard utile pour debug.
  - Mode hook (défaut) : warning stderr + exit 0 toujours. Un pattern cassé dans une fiche ne doit JAMAIS bloquer l'agent.
  - Détection : flag `--strict` ou env var `AI_CONTEXT_FEATURES_STRICT=1`.
- Sections impactées : Invariants, Comportement attendu (point 4), Contrats (nouvelle sous-section dual exit code), Historique.

## 2026-05-07 — re-review Codex : contrat à 4 niveaux
- Codex re-review du commit `84cfbe9` : contrat dual encore trop étroit, mélange `features-for-path.sh` et `_lib.sh::features_matching_path`. 5 consommateurs directs de la fonction (pas du script) confirmés en local : `auto-worklog-log.sh`, `check-feature-freshness.sh`, `pr-report.sh`, `review-delta.sh`, `features-for-path.sh` lui-même.
- Ambiguïté résiduelle : "CLI direct = strict" contredisait "défaut = best-effort".
- Fix : section "Contrats" reformulée en 4 niveaux explicites :
  - Niveau 1 : matcher `_lib.sh::features_matching_path` (fonction interne, ne décide pas de la politique exit).
  - Niveau 2 : wrapper `features-for-path.sh` (best-effort par défaut, strict opt-in via `--strict` ou env var).
  - Niveau 3 : hooks Claude (best-effort imposé, jamais `--strict`).
  - Niveau 4 : checks/CI/doctor (strict requis, passent explicitement `--strict`).
- Décision tranchée : `bash features-for-path.sh <path>` sans flag = best-effort. Pas d'auto-détection CLI/hook qui pourrait mal classer. Strict = opt-in pur.
- Question ouverte (à arbitrer en phase implement) : `review-delta.sh` reste-t-il en best-effort (compat utilisateur) ou bascule strict pour traçabilité ?

## 2026-05-07 — micro-fix Invariants + Niveau 1 (re-review Codex)
- Codex re-review du commit `f200018` : 2 incohérences résiduelles.
  1. Ligne Invariants disait "exit ≠ 0 en mode CLI/check" alors que le défaut CLI sans flag est best-effort. Contradiction avec lignes suivantes.
  2. Niveau 1 matcher disait "silent no-match par défaut" alors que le wrapper best-effort doit produire un warning. Si le matcher est silencieux, le wrapper ne peut pas warning sans dupliquer la détection.
- Corrections :
  - Invariants : "CLI/check" remplacé par "strict/check". Les 3 politiques (silent compat / warn+exit 0 / error+exit≠0) explicitement listées en référence aux Contrats.
  - Niveau 1 matcher reformulé : le matcher **expose** les patterns non supportés (via stderr ou variable de sortie) et **n'impose pas** de politique exit. 3 politiques disponibles aux callers : silent compat opt-in (`_FEATURES_MATCHING_SILENT=1`), warn+exit 0 (défaut), error+exit≠0 (via `_FEATURES_MATCHING_STRICT=1`).
  - Validation : ajout de 2 tests d'acceptance — best-effort (pattern non supporté observable sur stderr sans bloquer) et strict (erreur + exit ≠ 0 avec flag).
- Justification ajoutée : « la fonction seule ne décide pas de la politique exit, c'est le wrapper/caller qui le fait. Mais elle doit toujours rendre l'info disponible (sauf en mode silent explicite), sinon un wrapper best-effort ne peut pas afficher de warning sans dupliquer la détection. »

## 2026-05-06 23:55 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-05-06 23:57 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh

## 2026-05-07 00:04 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-05-07 00:06 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh

## 2026-05-07 00:11 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-05-07 — cross-check Codex pre-implémentation (5 choix tranchés)
- Avant de coder, 5 choix + 2 questions ouvertes envoyés à Codex. Verdict initial : pas « go » tel quel, A/B/Q1 à durcir.
- **Choix 1 — Matcher** : Codex a rejeté A1. Bug critique : globs `*` en bash matchent `/` (`app/*/page.tsx` matchait `app/a/b/page.tsx`). A2 retenu : conversion glob → regex POSIX path-aware (`*` → `[^/]*`, `?` → `[^/]`, `**` → multi-segments comme segment complet, `[abc]` si bien formé, ancrage `^...$`).
- **Choix 2 — Whitelist B2 élargie** : exact file, dossier préfixe, `*`/`?`/`[abc]` intra-segment, `prefix/**`, `glob-prefix/**` (`aic-*/**`), `prefix/**/suffix`, `**/suffix`. Unsupported : `**` hors segment complet, bracket mal formé, chaînes non explicites.
- **Choix 3 — Ranking** : C3 + 3 précisions Codex : scorer par meilleur `touches:` matchant ; hiérarchie exact > dossier > glob ; tie-break `scope/id`. `**` plus général que `*`.
- **Choix 4 — Truncation** : D2 + précision : « N omises » dans additionalContext (sortie hook), pas stderr. Top-K sur matches directs ; depends_on bornés par budgets docs.
- **Choix 5 — Tests** : E1 + extension `tests/unit/test-path-matches-touch.sh` (existant) pour le no-overmatch. Cas minimum définis.
- **Q1 résolu** : policy unique `_FEATURES_MATCHING_POLICY=silent|warn|strict`. Défaut `warn`.
- **Q2 résolu** : `review-delta.sh` best-effort par défaut. Note ouverte sur Niveau 4 strict.
- Section Décisions de la fiche reformulée (commit `166a3de`).
- Next : implémenter dans un turn dédié — `path_matches_touch` regex path-aware, ranking dans `features-for-path.sh`, tests étendus, parité template.

## 2026-05-07 — implémentation livrée
- **Matcher A2** : `path_matches_touch` réécrit dans `_lib.sh`. 3 helpers internes ajoutés :
  - `_glob_pattern_supported` : whitelist B2 (vérifie `**` segment complet + brackets équilibrés).
  - `_glob_to_regex` : conversion glob path-aware → regex POSIX ancrée. `*` → `[^/]*`, `?` → `[^/]`, `/**/` → `(/[^/]+)*/`, `**/` en début → `([^/]+/)*`, `/**` en fin → `(/.*)?`, brackets conservés, métacaractères regex échappés.
  - Politique unique `_FEATURES_MATCHING_POLICY=silent|warn|strict`. Défaut `warn`.
- **Bug `*` qui matche `/` corrigé** : `app/*/page.tsx` ne matche plus `app/a/b/page.tsx`. Test no-overmatch dans `test-path-matches-touch.sh`.
- **Ranking** : `features-for-path.sh` étendu. Récupère matches via nouveau `features_matching_path_ranked` (4 colonnes scope/id/path/touch). Score chaque match via `_score_touch_pattern` (tier exact/dossier/glob, longueur préfixe non-glob, nb wildcards pondéré ** vs *). Tri stable scope/id, top-K (`AI_CONTEXT_FEATURES_TOP_K=3` par défaut) + ligne « N omises » dans la sortie principale.
- **Compat ascendante stricte** : `features_matching_path` à 3 colonnes inchangée. Les callers historiques (auto-worklog-log, check-feature-freshness, pr-report, review-delta) ne sont pas cassés.
- **Tests** :
  - `test-path-matches-touch.sh` : 20 cas existants + 8 nouveaux no-overmatch = 28 PASS.
  - `test-matcher-multi-level.sh` (nouveau) : 21 cas (ranking, whitelist B2, politiques silent/warn/strict, bracket mal formé) PASS.
- **Parité template** : `_lib.sh.jinja` + `features-for-path.sh.jinja`. Bug Jinja corrigé : tous les `${#var}` protégés par `{% raw %}` (sinon `{#` interprété comme début de commentaire Jinja, `Missing end of comment tag`).
- **Validation** : check-shims, check-features, check-dogfood-drift, smoke-test, 49 cas test unit ALL PASS.
- Phase bumpée implement → review.

## 2026-05-07 01:00 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/features-for-path.sh

## 2026-05-07 01:10 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/_lib.sh.jinja
  - template/.ai/scripts/features-for-path.sh.jinja
  - tests/unit/test-matcher-multi-level.sh

## 2026-05-07 01:16 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-matcher-multi-level.sh

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja

## 2026-05-07 14:45 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja

## 2026-05-07 14:53 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja

## 2026-05-07 17:33 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-05-07 18:04 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
## 2026-05-12 — impact partagé contrat lock index

- Fichiers/surfaces : `.ai/scripts/_lib.sh`, `template/.ai/scripts/_lib.sh.jinja`.
- Contexte : `quality/index-lock-contract` modifie uniquement `with_index_lock`, helper partage dans `_lib.sh`.
- Impact : aucun changement du matching/ranking ; le lock d'index echoue proprement au timeout.
- Validation portée par `quality/index-lock-contract`.

## 2026-06-01 22:47 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-06-01 — fast-path `dir/**` dans le matcher canonique (dédup pr-report)

- `_lib.sh::path_matches_touch` (+ `.jinja`) : ajout d'un fast-path pour `dir/**` (préfixe sans glob) qui matche le dossier en pur bash, sans `_glob_pattern_supported` (forks tr/wc) ni `_glob_to_regex`. Même sémantique récursive que le regex (vérifié différentiellement, 0 divergence ; un préfixe glob comme `foo-*/**` retombe sur le chemin regex). Bénéficie à tous les appelants (hook features-for-path, checks).
- Supprime la duplication : `pr-report.sh` n'a plus sa copie locale `path_matches_touch_fast` ; `features_matching_table` appelle directement le canonique. Source unique de vérité du matcher.
- Validation : `test-path-matches-touch` + `test-matcher-multi-level` PASS, `test-pr-report-glob-match` PASS, smoke-test 28/28 PASS, dogfood-drift PASS.

## 2026-06-01 — fast-path no-glob dans le matcher canonique

- `_lib.sh::path_matches_touch` (+ `.jinja`) court-circuite désormais les `touches:` sans glob ni backslash avant `_glob_pattern_supported`, pour éviter les forks `tr/wc` sur les chemins exacts et préfixes dossier.
- Les patterns contenant un backslash restent sur le chemin lent afin de conserver la politique unsupported `warn/strict`.
- Sémantique inchangée : les tests existants couvrent exact, dossier, slash final, `dir/**`, glob multi-niveaux et backslash unsupported.

## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - template/.ai/scripts/_lib.sh.jinja

## 2026-06-26 11:17 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-07-02 — R2 : dé-rank via tracker de pertinence

- Intent : exploiter le tracker `.ai/.context-relevance.jsonl` pour dé-ranker les features injectées plusieurs fois sans intersection injectée/touchée.
- Fichiers/surfaces : `.ai/scripts/features-for-path.sh`, `template/.ai/scripts/features-for-path.sh.jinja`, `tests/unit/test-features-for-path-relevance-ranking.sh`, `tests/smoke-test.sh`.
- Décision : pénalité best-effort uniquement comme tie-break après la spécificité (`tier`, `prefix_len`, `wildcards`) ; pas de disparition forcée et opt-out via `AI_CONTEXT_RELEVANCE_RANKING=0`.
- Validation ciblée : `bash -n` scripts, `test-features-for-path-relevance-ranking`, `test-matcher-multi-level`, `test-context-relevance`, `check-dogfood-drift` PASS.
- Validation gate : `tests/smoke-test.sh` PASS ; `check-shims`, `check-agent-config`, `check-ai-references`, `check-features --no-write`, `check-feature-docs --strict quality/features-for-path-ranking-and-matcher-correctness`, `check-feature-freshness --worktree --strict`, `check-feature-coverage`, `check-touches-breadth`, `measure-context-size`, `git diff --check` OK/PASS.
- Next : prêt à commit.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `_lib.sh` source le provider VCS, sans modifier le matcher ni le ranking `features-for-path`.
- Validation portée par `core/vcs-provider-abstraction` et tests `features-for-path` conservés.

## 2026-07-03 — done
- Intent : clôturer R2 `features-for-path` ranking tracker.
- Fichiers/surfaces : `.docs/features/quality/features-for-path-ranking-and-matcher-correctness.md`, `.docs/features/quality/features-for-path-ranking-and-matcher-correctness.worklog.md`.
- Décision : statut `done`; le signal tracker reste un tie-break best-effort après spécificité, avec opt-out et seuils configurables.
- Validation : `bash tests/unit/test-features-for-path-relevance-ranking.sh` ; `bash tests/unit/test-matcher-multi-level.sh` ; `bash tests/unit/test-path-matches-touch.sh` ; `bash .ai/scripts/check-dogfood-drift.sh` ; `bash .ai/scripts/check-feature-docs.sh --strict quality/features-for-path-ranking-and-matcher-correctness` ; `bash tests/smoke-test.sh` PASS dans le tour courant.
- Next : aucune action immédiate ; calibrer les seuils seulement après observation réelle via `context-relevance-report`.

## 2026-07-07 — audit 2026-07-07
- Intent : fermer SCR-2/SCR-6/N4.
- Changement : les classes glob contenant `/` deviennent unsupported, `features-for-path.sh` fige un snapshot unique de l'index après rebuild, et `_score_touch_pattern` classe `Makefile`/`README` comme exact file même sans extension.
- Tests ciblés : `test-path-matches-touch`, `test-features-for-path-relevance-ranking`, `test-matcher-multi-level` PASS.

## 2026-07-16 — HANDOFF freshness des fiches
- Propriété directe de `features-for-path.sh` conservée ; `_lib.sh` est reclassé en dépendance partagée.
- Le rebuild on-demand ne considère plus les index/logs générés comme des fiches plus récentes.
- Validation : contrat discriminant de `feature_docs_newer_than`, tests ranking/matcher et suite complète PASS.

## 2026-08-20 — surface modifiée par core/session-injection-dedup (contrat ranking inchangé)

- `.ai/scripts/features-for-path.sh` (+ miroir jinja) modifié pour la dédup d'injection par session : lecture de `session_id`, marqueurs `(session, fiche, mtime)`, rappel court au lieu du corps. Voir `.docs/features/core/session-injection-dedup.md`.
- **Contrat de cette fiche non touché** : ranking par spécificité, top-K, pénalité tracker et matcher globstar sont inchangés ; la dédup n'intervient qu'après le ranking, dans `load_feature_context`.
- Non-régression vérifiée : `bash tests/unit/test-features-for-path-relevance-ranking.sh` PASS.

## 2026-08-20 12:27 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh

## 2026-08-21 — HANDOFF depuis core/session-injection-dedup

- `features-for-path.sh` et son miroir inversent l'ordre des variantes GNU/BSD de `stat` pour que l'invalidation des marqueurs fonctionne sous Linux.
- Le ranking, le top-K, le matcher et leurs seuils sont inchangés. Non-régression portée par `test-features-for-path-relevance-ranking.sh`; la correction substantielle reste documentée dans `core/session-injection-dedup`.

## 2026-08-25 — HANDOFF fraîcheur stricte depuis core

- `ensure_index` vérifie désormais témoin, chemins et mtime avant le ranking, puis refuse un ancien
  index si le rebuild requis échoue.
- Le matcher, le calcul de spécificité et le top-K ne changent pas ; leurs tests ciblés restent la
  preuve de non-régression.

## 2026-08-25 — fixture ranking alignée sur le témoin strict

- `test-features-for-path-relevance-ranking.sh` construisait manuellement un index sans les fiches
  ni le témoin désormais exigés par tous les consommateurs. La fixture matérialise ses trois
  chemins et leur manifeste JSON après création ; le ranking et ses assertions restent inchangés.

## 2026-09-08 — correctif matcher grand volume pour v1.3.1

- Intent : supprimer les reconversions répétées des `touches:` sans modifier la
  sémantique canonique Bash 3.2.
- Fichiers/surfaces : `_lib.sh` et miroir Jinja,
  `tests/unit/test-compiled-feature-matchers.sh`, branchement smoke.
- Décision : plan TSV compilé une fois et lié au chemin exact de son index ; les
  touches coverage restent raw et sont conservées dans des tableaux Bash. La
  première version à substitution de processus par motif a été rejetée après un
  blocage grand volume ; la compilation finale renseigne le processus courant.
- Validation : 565 cas différentiels sans écart, dont un plan unique de 400
  motifs ; Bash 3.2 ; quatre rendus Jinja identiques aux runtimes ; syntaxe et
  diff-check PASS. Mesures Stop et coverage consignées dans le CHANGELOG.
- Doc Impact Decision : `CHANGELOG.md`, `PROJECT_STATE.md` et les features
  propriétaires sont mis à jour ; `MIGRATION.md` inchangé car aucun contrat,
  réglage ni geste post-update ne change.
- HANDOFF `quality -> workflow` : `workflow/stop-turn-doc-gate` reçoit la
  réutilisation index/plan et la preuve de respect du timeout.
- HANDOFF `quality -> core` : `core/feature-index-cache`,
  `core/template-engine` et `core/dogfood-runtime-sync` reçoivent la preuve que
  format d'index, rendu Copier et mécanisme de sync restent inchangés.

## 2026-09-17 — Portabilité Git Bash du matcher compilé

Constat : `tests/unit/test-compiled-feature-matchers.sh` échouait sur 121 cas
sous Windows + Git Bash, à l'identique sur HEAD et sur le working tree (donc
pas une régression de la v1.6.0). Deux causes distinctes, toutes deux liées à
un `jq` natif Windows :

- `jq -r … | while read` : jq ouvre stdout en mode texte et termine chaque
  ligne par CRLF ; le `\r` restait collé au motif et le plan compilé ne
  matchait plus rien (sortie vide, code retour 0).
- `_compile_feature_matcher_plan <(jq -n …)` : le test passe une substitution
  de processus comme fichier ; un binaire natif ne sait pas ouvrir
  `/dev/fd/N` (`jq: error: Could not open file /proc/…/fd/63`). Le plan était
  vide avant même la première comparaison.

Correctif dans `.ai/scripts/_lib.sh` et son miroir `template/.ai/scripts/_lib.sh.jinja` :

- wrapper `jq() { command jq -b "$@"; }` posé uniquement si `$OSTYPE` vaut
  `msys*`/`cygwin*` et si le binaire existe (pour que `require_cmd jq` garde
  son diagnostic). Rien ne change sous Linux, macOS ou WSL.
- les quatre lectures d'index `jq … "$index_file"` deviennent
  `jq … < "$index_file"` : Bash ouvre le chemin, jq lit stdin. Même
  sémantique pour un fichier ordinaire.

Décision utilitaire (règle `utility-reuse`) : recherche Feature Mesh par
intention (« windows crlf portabilité fins de ligne ») sans candidat, aucun
traitement `$OSTYPE`/`uname` existant dans `.ai/scripts`. Choix **créer**, à la
racine canonique des helpers partagés (`_lib.sh`, cf. `.ai/project/index.md`).
Pas de fiche de capacité : shim d'environnement interne au runtime, sans
contrat destiné aux projets consommateurs.

Validation locale (poste Windows 11, Git Bash, jq 1.8.2) :
`bash tests/unit/test-compiled-feature-matchers.sh` → 565 cas, 0 échec ;
`test-path-matches-touch`, `test-matcher-multi-level`,
`test-features-for-path-relevance-ranking` → PASS ; `shellcheck -S error` OK.
Limite connue : les scripts qui appellent `jq` sans sourcer `_lib.sh`
(`aic.sh`, `doctor.sh`, `check-agent-config.sh`, `auto-worklog-flush.sh`,
`context-relevance-log.sh`, `context-relevance-report.sh`) ne bénéficient pas
du wrapper ; hors périmètre de cette correction.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/features-for-path.sh`, `template/.ai/scripts/features-for-path.sh.jinja`, `tests/unit/test-features-for-path-relevance-ranking.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
