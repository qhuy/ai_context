# Worklog — quality/targeted-regression-coverage

## 2026-05-12 — création

- Feature créée via `.ai/workflows/feature-new.md`.
- Scope : quality.
- Intent initial : Couverture ciblee des regressions critiques.

## 2026-05-12 — implementation

- Fichiers/surfaces : `tests/unit/test-targeted-regressions.sh`, `tests/smoke-test.sh`, `.ai/scripts/check-commit-features.sh`, `template/.ai/scripts/check-commit-features.sh.jinja`.
- Implementation :
  - ajout d'un test Q4 cible couvrant fallback sans `yq`, parsing commit heredoc/multiligne, timeout lock, drift `.jinja`, modes `standard`/`lite`/`strict` ;
  - branchement du test dans `tests/smoke-test.sh` ;
  - correction d'un bug revele : la detection heredoc doit preceder la capture generique `-m "..."`, sinon `$(cat <<'EOF'...)` est pris comme message invalide ;
  - parite runtime/template appliquee pour `check-commit-features.sh`.
- Decision Windows : hors support direct pour ces scripts shell ; compatibilite visee macOS/Linux Bash.
- Validation intermediaire : `bash tests/unit/test-targeted-regressions.sh` PASS ; `git diff --check` PASS.

## 2026-05-12 — done

- Statut : `done`.
- Evidence :
  - `bash tests/unit/test-targeted-regressions.sh` PASS ;
  - `bash tests/smoke-test.sh` PASS ;
  - `bash .ai/scripts/check-features.sh` PASS ;
  - `bash .ai/scripts/check-feature-docs.sh --strict quality/targeted-regression-coverage` PASS ;
  - `bash .ai/scripts/check-dogfood-drift.sh` PASS ;
  - `git diff --check` PASS.
- Résultat : Q4 couvre les regressions ciblees, corrige le parsing heredoc du guard commit et documente explicitement le support macOS/Linux Bash.
- Commit suggere : `feat(quality): couvrir les regressions ciblees`.

## 2026-05-12 — merge veille Claude/Codex

- Surfaces : `tests/smoke-test.sh`, `tests/unit/test-check-agent-config.sh`.
- Impact : resolution de merge conservant la suite Q4 et ajoutant le test agent-config sans modifier les assertions Q4.
- Validation : `tests/unit/test-targeted-regressions.sh`, `tests/unit/test-check-agent-config.sh` et smoke-test relances avant push main.

## 2026-06-01 — SKIP≠PASS sans copier + rsync (audit U11)

- `test-targeted-regressions.sh` : verdict final `⚠️ PARTIAL` au lieu de `✅ PASS` quand copier est absent (blocs drift .jinja + modes adoption non vérifiés) — supprime le faux sentiment de couverture en local.
- Validation : exécution locale (copier présent) PASS complet ; chemin PARTIAL relu.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-dogfood-drift-extra.sh
  - tests/unit/test-project-overlay.sh
  - tests/unit/test-review-delta-shared.sh
  - tests/unit/test-targeted-regressions.sh

## 2026-06-01 — landing : tests de contrat ajoutés sous tests/unit/**

- Ajout des tests du contrat read-only/index portés par l'initiative stability-migration : `test-build-feature-index-contract.sh`, `test-build-feature-index-fallback.sh`, `test-read-only-checks-contract.sh`, `test-product-reports-read-only.sh` (couverts par `touches: tests/unit/**`).
- Aucun changement de logique de cette feature ; traçabilité du nouveau périmètre de tests.

## 2026-06-01 — régression ciblée pr-report JSON vide

- `tests/unit/test-review-delta-shared.sh` couvre désormais `pr-report --format=json` pour un diff uniquement relié par `touches_shared`.
- Cas verrouillé : tableaux vides attendus en `[]`, pas en `[""]`.

## 2026-06-01 22:26 — auto
- Fichiers modifiés :
  - tests/unit/test-pr-report-glob-match.sh

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh

## 2026-06-19 14:09 — auto
- Fichiers modifiés :
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-dogfood-update-preserves-frames.sh

## 2026-06-19 18:03 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
## 2026-06-26 11:34 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-read-only-checks-contract.sh
  - tests/unit/test-stop-turn-doc-gate.sh

## 2026-06-26 11:43 — auto
- Fichiers modifiés :
  - tests/unit/test-stop-turn-doc-gate.sh

## 2026-06-26 — couverture incidente (workflow/auto-worklog fix churn date)
- Surface partagée touchée (tests/smoke-test.sh, gabarit flush, ou tests/unit) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 16:56 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-auto-worklog-flush.sh

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-fiche-consolidation-nudge.sh

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-check-touches-breadth.sh

## 2026-06-26 — couverture incidente (core/feature-index-cache fix robustesse)
- Surface partagée touchée (build-feature-index.sh + jinja, tests, ou tests/smoke-test.sh) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 20:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh
  - tests/smoke-test.sh
  - tests/unit/test-build-feature-index-robust.sh

## 2026-06-28 — couverture incidente (Phase 0 audit : exclusion guardrails dans check-dogfood-drift)
- Surface partagée touchée (`.ai/scripts/check-dogfood-drift.sh` : ajout `.ai/guardrails.md` aux exclusions). Aucun changement de comportement propre à cette feature. (Coût de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- Surface partagée touchée (`tests/unit/**` ou `build-feature-index.sh.jinja`) via glob `touches:`. Aucun changement de comportement propre à cette feature. (Taxe de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (A9 : anti-churn auto-worklog)
- Surface partagée touchée (auto-worklog-log/flush, .ai/.gitignore ou tests/unit/**) via glob/touches:. Aucun changement de comportement propre à cette feature. (Taxe sur-couverture — cf. quality/touches-breadth-guard.)

## 2026-06-28 23:10 — auto
- Fichiers modifiés :
  - tests/unit/test-auto-worklog-flush.sh

## 2026-06-29 — couverture incidente (C2c : test de contrat index)
- Surface partagee touchee (tests/unit/** via glob). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 11:57 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-build-feature-index-contract.sh

## 2026-06-29 — couverture incidente (C2b : reconciliation id schema/checker)
- Surface partagee touchee (check-features.sh via .ai/** ou touches:, ou tests/unit/**). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (fix .session-docs.log dans exclusions drift)
- Surface partagee touchee (check-dogfood-drift.sh). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — regressions ciblees P0 audit hebdo
- Ajout de `test-check-features-frontmatter-boundary.sh` : reproduit le cas ou `depends_on:` / `touches:` dans le corps markdown ne doivent pas etre valides par `check-features`.
- Ajout de `test-check-commit-features-relevance.sh` : reproduit le contournement `feat:` avec une fiche staged sans rapport.
- Les deux tests sont branches dans `tests/smoke-test.sh`.

## 2026-06-29 — Signal A : tests/unit/** reclassé en touches_shared
- `tests/unit/**` passe de `touches:` direct → `touches_shared:` ; le test propre `test-targeted-regressions.sh` reste direct.
- Motif : feature clôturée (`status: done`) qui restait un aimant à churn — tout test unitaire forçait son worklog. En `touches_shared`, plus d'obligation `--staged`/worktree, visibilité review conservée. Reclassement d'hygiène touches uniquement (pas de réouverture). Suivi : `quality/touches-breadth-guard`.

## 2026-06-29 — branchement test YAML strict dans le smoke (finding #3)
- `test-check-features-yaml-strict.sh` ajouté à `tests/smoke-test.sh` (couverture régression du gate frontmatter). Couverture via `tests/smoke-test.sh` direct ; HANDOFF depuis `core/feature-mesh`.

## 2026-06-30 — heuristique placeholder de check-feature-docs.sh (script gardé)
- `check-feature-docs.sh` (script en `touches:` direct, gardé en régression) a vu son `has_placeholder` resserré `<[^>]+>` → `<[^>[:space:]][^>]*>` pour tuer un faux positif CI (une comparaison « < 1:1 … > 30 j » lue comme placeholder). Changement porté + documenté par `core/feature-mesh` (owner du contrat), nouvelle garde `tests/unit/test-feature-docs-placeholder-heuristic.sh`. Co-documentation côté coverage (touches direct conservé, cohérent avec le modèle « scripts gardés »). Pas de réouverture (`status: done`).

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `check-commit-features.sh` lit le delta via provider VCS. Aucun changement des régressions ciblées existantes.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-07 — audit 2026-07-07
- Ajouts de régressions ciblées : PreToolUse `git commit -F/--message`, fallback frontmatter avec commentaires inline, id/scope invalides ignorés, `auto-progress` avec espaces, matcher `src[/]x.ts`, scoring `Makefile`.
- Smoke : `migrate-features` idempotent et `audit-features` scope inconnu refusé.
- Validation ciblée : tests unitaires associés + smoke final.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh
  - .ai/scripts/check-commit-features.sh
  - template/.ai/scripts/check-commit-features.sh.jinja

## 2026-09-08 — coverage grand volume

- `check-feature-coverage.sh` et son miroir compilent les `touches:` une fois
  tout en conservant le flux raw et les tableaux Bash historiques.
- Le test différentiel couvre chemins contenant newline, touches contenant tab,
  regex invalides et politiques matcher.
- Validation live : rc0 en 62,61 s, 3 397 fichiers, 1 011 couverts et 2 386
  orphelins, concordance exacte avec le diagnostic compilé indépendant.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-targeted-regressions.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
