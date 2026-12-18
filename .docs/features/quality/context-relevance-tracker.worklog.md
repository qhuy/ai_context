# Worklog — quality/context-relevance-tracker

## 2026-05-06 23:15 — création
- Feature créée en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`.
- Scope : quality.
- Intent initial : tracker minimal viable de pertinence du contexte injecté (logger + reporter), sans MCP, sans bloquer.
- Format précis (Codex round 2-3) :
  - 3 événements : `inject` (PreToolUse), `touch` (PostToolUse), `summary` (Stop).
  - Logger : `.ai/.context-relevance.jsonl` (runtime local, ignoré en commit).
  - Reporter : `context-relevance-report.sh --last N` agrège, calcule précision/rappel approximés par feature.
- Décision Phase 2 : positionnée en #3, après matcher correct (#2) car les ratios sont biaisés tant que le matcher est buggé.
- Approche par défaut : remontée en Phase 2 (vs Phase 3 originale) après cross-check Claude. Codex round 2 : "version minimale viable sans MCP, juste logger en sortie de tour, donne un proxy calibrable".
- Prérequis non bloquant : le tracker peut être livré sans le matcher fixé, mais ses ratios deviennent **calibrés** seulement après. Documenter cette nuance dans le rapport.
- Next : à reprendre dans un turn dédié pour passer en `status: active`, vérifier que les hooks PostToolUse/Stop existent côté Claude, implémenter logger + reporter best-effort, ajouter rotation, tests.

## 2026-05-07 — cross-check Codex pre-implémentation (5 choix tranchés)
- Avant de coder, 5 choix + 3 questions ouvertes envoyés à Codex. Verdict initial : pas « go » tel quel, 4 corrections + 2 résolutions à acter.
- **Choix 1 — Branchement hooks** : A1 **partiel**. `features-for-path.sh` log inject ; `auto-worklog-log.sh` log touch. **Refus** de mettre summary dans `auto-worklog-flush.sh` (early exit raterait le cas critique inject-sans-touch). Solution : Stop hook **séparé** `context-relevance-log.sh summary` ajouté en chaîne après les hooks existants.
- **Choix 2 — tour_id** : B3 (fenêtre temporelle) confirmé. Contrat explicite ajouté : `window_start_ts`/`window_end_ts`, no-op si fenêtre vide.
- **Choix 3 — Rotation** : C1 (taille 10 MB) confirmé. **Retrait** de la promesse atomicité PIPE_BUF (confusion pipes/FIFOs, pas applicable au fichier régulier). Best-effort accepté, race append/rotation non bloquante. `.ai/.gitignore` ajoute `.context-relevance.jsonl*`.
- **Choix 4 — Reporter** : D1 confirmé mais wording corrigé : `.ai/scripts/context-relevance-report.sh` (pas le test). Pas d'intégration `aic.sh` dans ce scope.
- **Choix 5 — Tests** : E3 (unit + E2E) confirmé. 6 cas obligatoires définis (logger 3 events, reporter 10 summaries synthétiques, E2E inject-sans-touch, E2E touch-sans-inject, rotation seuil bas, best-effort écriture impossible).
- **Q1 résolu** : pas de UUID, fenêtre last-summary suffit.
- **Q2 résolu** : logger même si unsupported. Champs structurés (matcher_policy, unsupported_patterns, direct_features, dependency_features, injected_features, omitted_count, top_k).
- **Q3 résolu** : pas de promesse atomicité.
- Mesh : `touches:` étendu (context-relevance-log.sh, context-relevance-report.sh, features-for-path.sh, auto-worklog-log.sh, .claude/settings.json, .ai/.gitignore, templates).
- Risque « matcher contaminé bash 3.2 » retiré : Phase 2 #2 livrée.
- Phase bumpée spec → implement.
- Next : implémenter dans un turn dédié.

## 2026-05-07 — implémentation livrée
- **Logger central** `.ai/scripts/context-relevance-log.sh` (3 sous-commandes) :
  - `inject` : 12 args (tool_name, file, direct/dep/injected/unsupported JSON, truncated, budget, index_mtime, matcher_policy, omitted, top_k).
  - `touch` : 3 args (tool_name, file, touched JSON).
  - `summary` : agrège fenêtre last-summary, calcule precision/recall via jq, no-op si fenêtre vide.
  - Rotation 10 MB (configurable via `AI_CONTEXT_RELEVANCE_ROTATION_MB`).
  - Désactivable via `AI_CONTEXT_RELEVANCE_DISABLED=1`.
  - Best-effort total : exit 0 toujours, jq absent → silent no-op, erreurs d'écriture silencieuses.
- **Reporter** `.ai/scripts/context-relevance-report.sh` :
  - `--last N`, `--feature scope/id`, `--format markdown|json`.
  - Markdown : tableau par feature avec injected/touched/intersection/precision/recall + 2 sections « top candidats à ranker plus bas » et « top candidats à matcher mieux ».
- **Hooks branchés** :
  - `features-for-path.sh` : appel `context-relevance-log.sh inject ...` à la fin (best-effort, bloc `{ ... } 2>/dev/null || true`).
  - `auto-worklog-log.sh` : appel `context-relevance-log.sh touch ...` (logue même si matches vide pour repérer touched_not_injected).
  - `.claude/settings.json` : Stop hook séparé `context-relevance-log.sh summary` ajouté en chaîne après auto-worklog-flush et auto-progress.
- **`.ai/.gitignore`** : `.context-relevance.jsonl` et `.context-relevance.jsonl.old`.
- **`.ai/scripts/check-dogfood-drift.sh`** : exclusions ajoutées pour les 2 fichiers runtime.
- **Parité templates** : 5 fichiers (2 nouveaux scripts copiés, 3 existants modifiés, .gitignore template mis à jour, settings.json.jinja mis à jour).
- **Tests** `tests/unit/test-context-relevance.sh` : 8 cas couvrant les 6 obligatoires + 2 robustesse :
  1. Logger 3 événements JSONL parsables.
  2. Reporter 10 summaries synthétiques (core/a injected=10 recall=1).
  3. E2E inject-sans-touch → injected_not_touched non vide.
  4. E2E touch-sans-inject → touched_not_injected non vide.
  5. Rotation taille basse → `.old` produit.
  6. Best-effort écriture impossible → exit 0.
  7. Sous-commande inconnue → silent no-op.
  8. `AI_CONTEXT_RELEVANCE_DISABLED=1` → no-op.
- Validation : check-shims, check-features, check-dogfood-drift, smoke-test, 8 cas test unit ALL PASS.
- Phase bumpée implement → review.

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .ai/.gitignore
  - .ai/scripts/auto-worklog-log.sh
  - .ai/scripts/features-for-path.sh
  - .claude/settings.json
  - template/.ai/scripts/auto-worklog-log.sh.jinja
  - template/.ai/scripts/features-for-path.sh.jinja
  - template/.claude/settings.json.jinja

## 2026-05-07 14:45 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja
  - tests/unit/test-context-relevance.sh

## 2026-05-07 14:53 — auto
- Fichiers modifiés :
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja
  - tests/unit/test-context-relevance.sh

## 2026-05-07 — freshness
- Impact indirect : `auto-worklog-log.sh` filtre désormais `.session-edits.log` (Phase 2 #5). Le logger context-relevance touch reste agnostique du filtre — il continue à logger tous les matches pour mesurer touched_not_injected.

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh
## 2026-06-26 11:34 — auto
- Fichiers modifiés :
  - .claude/settings.json

## 2026-06-26 — couverture incidente (workflow/feature-consolidation-nudge)
- Surface partagée touchée (.claude/settings.json, jinjas template, ou .ai/workflows/feature-update.md) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - .claude/settings.json

## 2026-06-28 — couverture incidente (Phase 0 audit : exclusion guardrails dans check-dogfood-drift)
- Surface partagée touchée (`.ai/scripts/check-dogfood-drift.sh` : ajout `.ai/guardrails.md` aux exclusions). Aucun changement de comportement propre à cette feature. (Coût de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (A9 : anti-churn auto-worklog)
- Surface partagée touchée (auto-worklog-log/flush, .ai/.gitignore ou tests/unit/**) via glob/touches:. Aucun changement de comportement propre à cette feature. (Taxe sur-couverture — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (fix .session-docs.log dans exclusions drift)
- Surface partagee touchee (check-dogfood-drift.sh). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-07-02 — consommation R2 par le ranker

- Surface partagée : `features-for-path.sh` lit désormais les derniers `summary` du tracker pour calculer une pénalité de ranking best-effort.
- Contrat tracker inchangé : le logger/reporter restent best-effort et le fichier JSONL reste local/ignoré.
- Validation : `test-context-relevance` PASS et nouveau test R2 de ranking par pertinence PASS.

## 2026-07-03 — done
- Intent : clôturer `quality/context-relevance-tracker` après livraison et consommation par le ranking R2.
- Fichiers/surfaces : `.docs/features/quality/context-relevance-tracker.md`, `.docs/features/quality/context-relevance-tracker.worklog.md`.
- Décision : statut `done` ; la calibration réelle via `context-relevance-report --last 50` reste une observation d'usage ultérieure, pas un blocker de livraison.
- Validation : `bash tests/unit/test-context-relevance.sh` PASS (13/13), gate feature/docs/freshness à relancer avant commit.
- Next : aucune action immédiate.

## 2026-07-07 — audit 2026-07-07
- Changement : `context-relevance-log.sh` verrouille rotation+append JSONL via lock `mkdir` portable avec reprise de lock orphelin.
- `features-for-path.sh` fige un snapshot d'index unique avant lookup/log inject pour éviter une lecture incohérente pendant rebuild.
- Validation ciblée : `test-context-relevance`, `test-features-for-path-relevance-ranking`.

## 2026-08-07 14:27 — auto
- Fichiers modifiés :
  - .claude/settings.json
  - template/.claude/settings.json.jinja

## 2026-08-20 — reclassement de `.ai/.gitignore` en touches_shared

- Constat en livrant `core/session-injection-dedup` : ajouter une ligne à `.ai/.gitignore` pour un nouvel état volatile déclenchait `check-feature-freshness --staged` contre cette fiche, qui n'a rien à voir avec le changement. `.ai/.gitignore` et `template/.ai/.gitignore` sont un registre partagé (3 features les revendiquaient), pas la surface d'implémentation du tracker.
- Fix : `.ai/.gitignore` et `template/.ai/.gitignore` déplacés de `touches:` vers `touches_shared:`. Ils restent visibles dans les rapports et `review-delta`, mais ne déclenchent plus l'obligation fiche/worklog. Le contrat du tracker (logger, report, hooks, rotation) est inchangé.
- Même reclassement appliqué à `core/session-injection-dedup` pour ne pas rejouer le blocage à la prochaine feature qui ajoute un état volatile.
- Validation : `bash .ai/scripts/check-features.sh --no-write` ✅, `bash tests/unit/test-context-relevance.sh` PASS, `bash .ai/scripts/check-feature-freshness.sh --staged` ✅.

## 2026-10-28 — garde-fou du modèle des sous-agents (surface traversée)

- `.claude/settings.json` et son modèle : nouvelle entrée `PreToolUse(Agent)` ajoutée sans toucher aux entrées du suivi de pertinence ; aucun effet sur ce suivi. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/context-relevance-log.sh`, `.ai/scripts/context-relevance-report.sh`, `template/.ai/scripts/context-relevance-log.sh.jinja`, `template/.ai/scripts/context-relevance-report.sh.jinja`, `tests/unit/test-context-relevance.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
