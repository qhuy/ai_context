# Worklog — core/project-overlay-stable

## 2026-05-05 — création
- Feature créée par /aic-feature-new
- Scope : core
- Intent initial : Overlay projet stable

## 2026-05-06 — freshness
- Impact indirect : les scripts source-only de dogfooding synchronisent désormais `.agents/**`.
- Aucun changement sur le contrat `.ai/project/**` ni sur l'overlay projet stable.

## 2026-05-06 — freshness
- Impact indirect : README, template README et `copier.yml` mentionnent le nouveau skill tout en conservant `.ai/project/index.md` optionnel.
- `legacy` reste documenté comme scope custom activable par projet, pas comme scope template.
- Validation associée : `check-ai-references.sh`, smoke-test PASS.
## 2026-05-06 — freshness
- Intent : tracer l'impact documentaire indirect sur README, Copier, upgrading et smoke pendant la canonisation `aic`.
- Validation : couvert par `check-shims`, `check-ai-references` et `tests/smoke-test.sh`.

## 2026-05-06 — freshness README
- Intent : verifier que le README conserve la règle `.ai/project/index.md` comme overlay project-owned et on-demand.
- Validation : `check-ai-references`, `check-features`.

## 2026-05-06 22:50 — freshness
- Impact indirect : `copier.yml` mis à jour pendant le durcissement post-cross-check (round 4 workflow/intentional-skills).
- Aucun changement sur le contrat `.ai/project/**` ni sur l'overlay projet.
- Validation associée : `check-feature-freshness.sh` (staged) PASS attendu.

## 2026-05-07 — freshness
- Impact indirect : `tests/unit/test-review-delta-uncommitted.sh` ajouté pendant l'implémentation de `quality/review-delta-uncommitted-coverage`. Aucun changement sur le contrat overlay projet ni sur `.ai/project/**`.
- Validation associée : `bash tests/unit/test-review-delta-uncommitted.sh` (6 cas) PASS.

## 2026-05-06 23:57 — auto
- Fichiers modifiés :
  - tests/unit/test-review-delta-uncommitted.sh

## 2026-05-07 00:06 — auto
- Fichiers modifiés :
  - tests/unit/test-review-delta-uncommitted.sh

## 2026-05-07 — freshness
- Impact indirect : ajout/extension de tests unit (`test-matcher-multi-level.sh` nouveau, `test-path-matches-touch.sh` étendu) pendant la livraison Phase 2 #2.
- Aucun changement sur le contrat overlay projet ni sur `.ai/project/**`.
- Validation associée : 49 cas test unit PASS.

## 2026-05-07 01:00 — auto
- Fichiers modifiés :
  - tests/unit/test-matcher-multi-level.sh
  - tests/unit/test-path-matches-touch.sh

## 2026-05-07 01:10 — auto
- Fichiers modifiés :
  - tests/unit/test-matcher-multi-level.sh

## 2026-05-07 01:16 — auto
- Fichiers modifiés :
  - tests/unit/test-matcher-multi-level.sh

## 2026-05-07 — freshness
- Impact indirect : ajout d'un nouveau test unit `tests/unit/test-context-relevance.sh` (livraison Phase 2 #3). Aucune modif sur le contrat overlay projet.

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh
  - tests/unit/test-context-relevance.sh

## 2026-05-07 14:45 — auto
- Fichiers modifiés :
  - tests/unit/test-context-relevance.sh

## 2026-05-07 14:53 — auto
- Fichiers modifiés :
  - tests/unit/test-context-relevance.sh

## 2026-05-07 — freshness
- Impact indirect : ajout d'un nouveau test unit `tests/unit/test-auto-progress-filter.sh` (livraison Phase 2 #4).
- Aucun changement sur le contrat overlay projet.

## 2026-05-07 17:33 — auto
- Fichiers modifiés :
  - tests/unit/test-auto-progress-filter.sh

## 2026-05-07 18:04 — auto
- Fichiers modifiés :
  - tests/unit/test-auto-progress-filter.sh

## 2026-05-07 — freshness
- Impact indirect : ajout d'un nouveau test unit `tests/unit/test-stop-hook-idempotence.sh` (livraison Phase 2 #5).

## 2026-05-08 — freshness
- Impact indirect : nettoyage drift README runtime/template + note mainteneur PROJECT_STATE (driver core/dogfood-runtime-sync).
- Aucun changement de contrat propre a cette feature.

## 2026-05-12 — impact partagé test lock index

- Fichiers/surfaces : `tests/smoke-test.sh`.
- Contexte : `quality/index-lock-contract` ajoute une assertion smoke sans modifier le comportement project overlay.
- Impact : aucun changement fonctionnel du project overlay.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-12 — impact partagé conventions commit

- Fichiers/surfaces : `.ai/index.md`, `template/.ai/index.md.jinja`.
- Contexte : l'item AI Debate `0013/Q3` ajoute un arbre de décision compact pour `feat:`, `fix:`, `refactor:`, `chore:`, `docs:` et `doc.level`.
- Impact : le chargement de l'overlay projet reste inchangé ; l'index expose seulement une règle de décision agentique supplémentaire.
- Validation portée par les checks Q3.

## 2026-05-12 — impact Q4 régressions ciblées

- Surfaces : `tests/smoke-test.sh`, `tests/unit/test-targeted-regressions.sh`.
- Impact : le test cible Q4 cree des copies temporaires du projet pour isoler fallback, lock et rendu Copier ; le smoke l'execute comme prevalidation.
- Validation : `bash tests/unit/test-targeted-regressions.sh` PASS ; `bash tests/smoke-test.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : README/template et tests ajoutent le check agent-config sans modifier le contrat `.ai/project/index.md`.
- Aucun chargement additionnel de l'overlay projet au demarrage.
- Validation : `check-shims`, `check-features` et smoke-test PASS.

## 2026-06-01 — HANDOFF depuis quality (audit U1) : rsync dans test-project-overlay

- HANDOFF reçu depuis le batch quality/test-infra. `tests/unit/test-project-overlay.sh` (possédé par cette feature) : clone `cp -R .` → `rsync --exclude=.git`. Assertions overlay/références inchangées.
- Validation : `test-project-overlay.sh` PASS (2s).

## 2026-06-01 — copier.yml : ajout _min_copier_version (audit U10)

- `copier.yml` reçoit un plancher `_min_copier_version: "9.0.0"` (setting moteur, porté par core/template-engine). Aucun impact sur le périmètre de cette feature ; entrée de traçabilité car `copier.yml` reste dans son `touches:`.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-dogfood-drift-extra.sh
  - tests/unit/test-project-overlay.sh
  - tests/unit/test-review-delta-shared.sh
  - tests/unit/test-targeted-regressions.sh

## 2026-06-01 — copier.yml : ajout _min_copier_version (audit U10)

- `copier.yml` reçoit `_min_copier_version: "9.0.0"` (setting moteur porté par core/template-engine). Aucun impact sur le périmètre overlay ; entrée de traçabilité (`copier.yml` reste dans le `touches:` de cette feature).

## 2026-06-01 — test pr-report JSON dans fixture review-delta

- `tests/unit/test-review-delta-shared.sh` ajoute une assertion JSON `pr-report` après commit de fixture.
- Aucun changement d'overlay projet ; entrée requise car la fixture de test reste couverte par `tests/**`.

## 2026-06-01 22:26 — auto
- Fichiers modifiés :
  - tests/unit/test-pr-report-glob-match.sh

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/OWNERSHIP.md
  - .ai/index.md
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/templates/project-overlay/README.md
  - template/.ai/OWNERSHIP.md.jinja
  - template/.ai/index.md.jinja
  - template/.ai/templates/project-overlay/README.md.jinja

## 2026-06-19 14:09 — auto
- Fichiers modifiés :
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh
  - .ai/templates/project-overlay/README.md
  - template/.ai/templates/project-overlay/README.md.jinja
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-19 15:14 — auto
- Fichiers modifiés :
  - docs/upgrading.md

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - .ai/scripts/dogfood-update.sh
  - tests/smoke-test.sh
  - tests/unit/test-dogfood-update-preserves-frames.sh

## 2026-06-19 18:03 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - copier.yml
  - docs/upgrading.md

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
  - tests/smoke-test.sh
  - tests/unit/test-build-feature-index-robust.sh

## 2026-06-28 — couverture incidente (Phase 0 audit : exclusion guardrails dans check-dogfood-drift)
- Surface partagée touchée (`.ai/scripts/check-dogfood-drift.sh` : ajout `.ai/guardrails.md` aux exclusions). Aucun changement de comportement propre à cette feature. (Coût de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- Surface partagée touchée (`tests/unit/**` ou `build-feature-index.sh.jinja`) via glob `touches:`. Aucun changement de comportement propre à cette feature. (Taxe de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (fix .session-docs.log dans exclusions drift)
- Surface partagee touchee (check-dogfood-drift.sh). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-07-03 — done
- Intent : clôture documentaire de `core/project-overlay-stable`.
- Fichiers/surfaces : `.docs/features/core/project-overlay-stable.md`, `.docs/features/core/project-overlay-stable.worklog.md`.
- Décision : statut `done` ; le socle `.ai/project/**` est optionnel, project-owned, préservé par `_skip_if_exists`, non scaffoldé par défaut et ignoré par le drift dogfood.
- Note : l'extension registre de scopes vit dans `core/project-overlay-scope-registry`, déjà clôturée ; elle ne bloque plus cette fiche socle.
- Doc Impact Decision : C — fiche feature et worklog mis à jour.
- Validation prévue : `check-feature-docs --strict core/project-overlay-stable`, `test-project-overlay`, checks shims/références/dogfood/features/freshness avant commit.
- Next : aucune action immédiate ; rouvrir si `_skip_if_exists`, l'ownership `.ai/project/**` ou le chargement Pack A changent.

## 2026-07-08 — couverture audit strict
- Surfaces couvertes touchées dans le delta d'audit strict : `.ai/OWNERSHIP.md`, `.ai/index.md` et leurs miroirs template.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `.ai/OWNERSHIP.md` (+ miroir template) : `GEMINI.md` retiré de la liste des shims générés. Aucun changement du contrat d'ownership ni de l'overlay projet.

## 2026-09-07 — préservation des racines documentaires projet

- L'ownership et l'exemple d'overlay documentent la clé project-owned `context.retrieval.additional_roots` sans la scaffolder.
- Le smoke Copier vérifie qu'un update conserve `.ai/project/config.yml` ; le contrat stable `_skip_if_exists` reste inchangé.

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

`.ai/project/config.yml` gagne une clé lue par les checks, au même titre que `coverage.*` : `features.vcs_tracked`. Précédence inchangée (projet prioritaire sur `.ai/config.yml`), lecture sans dépendance à `yq`.
