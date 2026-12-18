# Worklog — quality/read-only-checks-contract

## 2026-10-06 — fraîcheur gate et migration

- La gate et la migration intègrent le repli de revue à un fournisseur ; les contrôles en lecture seule restent inchangés.

## 2026-05-14 — création

- Feature créée comme chantier technique P0 lié à `product/ai-context-stability-migration`.
- Scope : quality.
- Intent initial : rendre les checks et diagnostics non mutants par défaut, avec modes de réparation ou écriture explicites.
- HANDOFF product → quality : l'initiative produit chapeau délègue l'exécution du contrat read-only au scope quality.
- Blocker : dépend de `core/index-contract-v2` pour stabiliser la manière de lire ou reconstruire l'index.
- next : cartographier les scripts qui écrivent aujourd'hui, définir les modes read-only/repair, puis ajouter tests no-write.

## 2026-05-14 — implement / diagnostics quality non mutants

- `check-feature-freshness.sh`, `review-delta.sh` et `pr-report.sh` génèrent un index temporaire via stdout de `build-feature-index.sh` au lieu d'écrire `.ai/.feature-index.json`.
- `check-features.sh` expose `--no-write`; `doctor.sh` et le workflow `quality-gate` l'utilisent pour rester non mutants.
- Parité template appliquée pour les scripts et workflows concernés.
- Ajout de `tests/unit/test-read-only-checks-contract.sh`, qui vérifie l'absence de création `.ai/.feature-index.json` sur les commandes ciblées.
- Validations : `test-read-only-checks-contract` PASS, `test-check-feature-freshness` PASS, `test-review-delta-uncommitted` PASS, `test-review-delta-shared` PASS, `bash -n` PASS.
- next : traiter les scripts hors scope immédiat qui écrivent encore l'index (`check-feature-coverage`, `product-*`, hooks JIT) dans des features dédiées ou phases suivantes.

## 2026-05-14 — implement / coverage read-only

- `check-feature-coverage.sh` génère désormais un index temporaire et ne reconstruit plus `.ai/.feature-index.json` implicitement.
- Parité template appliquée.
- `tests/unit/test-read-only-checks-contract.sh` couvre maintenant `check-feature-coverage.sh`.
- Ajustement défensif côté `build-feature-index.sh` : un repo sans fiche feature produit un index vide valide sans parser un chemin vide.
- Validations : `test-read-only-checks-contract` PASS, `test-build-feature-index-contract` PASS, `check-feature-coverage` PASS, `check-features --no-write` PASS.
- Handoff quality -> product : le contrat read-only des scripts product est traité dans `product/product-portfolio-loop`, car cette feature possède déjà les scripts product et documente leur invariant read-only.
- CI : `ai-context-check.yml` runtime/template utilise `check-features.sh --no-write`; le workflow source lance aussi les tests read-only/index. Impact tracé dans `quality/ci-guard`.
- Documentation migration/downstream : `docs/upgrading.md`, `MIGRATION.md`, `CHANGELOG.md` et `README_AI_CONTEXT.md` expliquent `--no-write`, l'index temporaire et le rebuild explicite.
- next : relancer les validations documentaires et décider si la phase peut passer en review.

## 2026-05-14 — implement / surface aic read-only

- Suite à l'arbitrage AI Debate `0016`, ajout de `.ai/scripts/aic.sh` et de son template dans le périmètre de `quality/read-only-checks-contract`.
- `aic.sh status`, `ship`, `frame` et `diagnose` lisent désormais un index temporaire généré via stdout de `build-feature-index.sh` au lieu de reconstruire `.ai/.feature-index.json`.
- Les checks agrégés par `aic.sh status`, `repair` et `ship` appellent `check-features.sh --no-write`.
- `tests/unit/test-read-only-checks-contract.sh` vérifie l'absence de création `.ai/.feature-index.json` pour la surface publique `aic.sh`.
- next : relancer le test read-only, `bash -n` runtime/template, puis les checks feature/doc avant clôture.

## 2026-06-01 — fix test-infra : rsync + suite CI complète (audit U1/U2/U11)

- Les 4 tests unitaires qui clonaient le repo via `cp -R .` (copiait ~21 Mo de `.git` + socket fsmonitor) passent à `rsync -a --exclude=.git` (+ caches), alignés sur `check-dogfood-drift.sh` / `test-targeted-regressions.sh`.
- `test-review-delta-shared.sh` : cause réelle du timeout >120s = `review-delta.sh --staged` forke 2 jq par fichier untracked, or `git init` laissait tout l'arbre untracked ; fixture rebasée sur `git add -A` (base committée réaliste) → 14s.
- CI `ai-context-check.yml` : liste manuelle de 6 tests remplacée par une boucle `for t in tests/unit/*.sh` (couvre les 5 orphelins + tout futur test) ; triggers élargis à `tests/**`.
- Validation : 9 tests relancés sous guard timeout, tous PASS ; `check-feature-freshness --staged --strict` ; YAML workflow valide.
- Suivi : explosion O(fichiers) de `review-delta.sh` (2 jq/fichier untracked) = vrai durcissement perf à traiter dans le batch U7 (review-delta-uncommitted-coverage).

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - .github/workflows/ai-context-check.yml
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-dogfood-drift-extra.sh
  - tests/unit/test-project-overlay.sh
  - tests/unit/test-review-delta-shared.sh
  - tests/unit/test-targeted-regressions.sh

## 2026-06-01 14:22 — auto
- Fichiers modifiés :
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/review-delta.sh.jinja

## 2026-06-01 17:38 — auto
- Fichiers modifiés :
  - .github/workflows/ai-context-check.yml
  - CHANGELOG.md
  - template/.github/workflows/ai-context-check.yml.jinja

## 2026-06-01 — coverage : override projet drift-safe (audit U3)

- `check-feature-coverage.sh` (+ `.jinja`) lit `.ai/project/config.yml` s'il existe, sinon `.ai/config.yml`. `.ai/project/` est `_skip_if_exists` (copier) et ignoré par `check-dogfood-drift` → un repo dont le code ne vit pas sous `src/app/lib` (ex. ce template Bash) peut adapter ses roots de couverture sans diverger du template. Bénéficie aussi aux projets consommateurs (override per-projet).
- Repo dogfood : ajout de `.ai/project/config.yml` (roots `.ai/scripts`, `tests` ; ext `sh`). `check-feature-coverage` passe de **0 fichier scanné** (faux signal) à **50 scannés / 50 couverts / 0 orphelin**.
- Validation : coverage 50/50, `check-dogfood-drift` PASS (parité + `.ai/project` ignoré), `check-shims`/`check-ai-references` PASS.

## 2026-06-01 — fix pr-report read-only large diff

- `pr-report.sh` (+ `.jinja`) garde le contrat read-only : index temporaire hors repo, tables intermédiaires en `/tmp`, cleanup par trap.
- Correction du JSON vide pour éviter que les consommateurs read-only interprètent `[""]` comme un vrai résultat.
- Test ajouté dans `test-review-delta-shared.sh` sur le JSON `touches_shared`.

## 2026-06-01 22:26 — auto
- Fichiers modifiés :
  - .ai/scripts/pr-report.sh
  - template/.ai/scripts/pr-report.sh.jinja
  - tests/unit/test-pr-report-glob-match.sh

## 2026-06-01 22:47 — auto
- Fichiers modifiés :
  - .ai/scripts/pr-report.sh
  - template/.ai/scripts/pr-report.sh.jinja

## 2026-06-19 14:09 — auto
- Fichiers modifiés :
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - tests/unit/test-project-overlay.sh

## 2026-06-19 15:14 — auto
- Fichiers modifiés :
  - CHANGELOG.md
  - docs/upgrading.md

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - tests/unit/test-dogfood-update-preserves-frames.sh
## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - .ai/scripts/check-features.sh
  - CHANGELOG.md
  - MIGRATION.md
  - docs/upgrading.md
  - template/.ai/scripts/aic.sh.jinja
  - template/.ai/scripts/check-features.sh.jinja

## 2026-06-26 11:17 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-06-26 11:34 — auto
- Fichiers modifiés :
  - tests/unit/test-read-only-checks-contract.sh
  - tests/unit/test-stop-turn-doc-gate.sh

## 2026-06-26 — gate Stop read-only (HANDOFF workflow/stop-turn-doc-gate)
- Le nouveau gate `stop-doc-gate.sh` et le mode `check-feature-freshness.sh --worktree` honorent le contrat : index temporaire `mktemp`, aucune écriture de `.ai/.feature-index.json`. Seul l'archivage (déclenché après le gate par `stop-sequence.sh`) mute, comme avant.
- `tests/unit/test-read-only-checks-contract.sh` étendu : assertions no-write pour `--worktree --warn` et `stop-doc-gate.sh`.
- Validation : `test-read-only-checks-contract` PASS.

## 2026-06-26 11:43 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md
  - tests/unit/test-stop-turn-doc-gate.sh

## 2026-06-26 15:48 — auto
- Fichiers modifiés :
  - CHANGELOG.md

## 2026-06-26 — couverture incidente (workflow/auto-worklog fix churn date)
- Surface partagée touchée (tests/smoke-test.sh, gabarit flush, ou tests/unit) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 16:56 — auto
- Fichiers modifiés :
  - tests/unit/test-auto-worklog-flush.sh

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - tests/unit/test-fiche-consolidation-nudge.sh

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md
  - tests/unit/test-check-touches-breadth.sh

## 2026-06-26 — couverture incidente (core/feature-index-cache fix robustesse)
- Surface partagée touchée (build-feature-index.sh + jinja, tests, ou tests/smoke-test.sh) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 20:51 — auto
- Fichiers modifiés :
  - tests/unit/test-build-feature-index-robust.sh

## 2026-06-26 — couverture incidente (CHANGELOG clôture session)
- `CHANGELOG.md` (entrées [Unreleased] des features de la session) couvert par le glob `touches:` de cette feature. Aucun changement de comportement propre. (CHANGELOG.md = candidat touches_shared, cf. quality/touches-breadth-guard.)

## 2026-06-28 21:09 — auto
- Fichiers modifiés :
  - CHANGELOG.md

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
  - tests/unit/test-build-feature-index-contract.sh

## 2026-06-29 — couverture incidente (C2b : reconciliation id schema/checker)
- Surface partagee touchee (check-features.sh via .ai/** ou touches:, ou tests/unit/**). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (tests P0 audit hebdo)
- Ajout de tests unitaires sous `tests/unit/**` pour verrouiller `check-features` frontmatter-only et `check-commit-features` fiche pertinente. Aucun changement de contrat read-only propre ; les tests s'executent sur depots temporaires.

## 2026-06-29 — Signal A : tests/unit/** reclassé en touches_shared
- `tests/unit/**` passe de `touches:` direct → `touches_shared:` ; le test propre `test-read-only-checks-contract.sh` reste direct.
- Motif : tout nouveau test unitaire (ex. les tests check-features de `core/feature-mesh`) forçait à toucher ce worklog (sur-couverture Signal A → bloquait un commit core mono-scope sans `--no-verify`). En `touches_shared`, la surface reste visible en review/report mais ne déclenche plus l'obligation `--staged`/worktree. Suivi : `quality/touches-breadth-guard`.

## 2026-06-29 — couverture incidente (contrat a' dans check-feature-freshness.sh)
- `check-feature-freshness.sh` (+ `.jinja`) modifié par le contrat (a') porté par `quality/doc-freshness` (obligation par coverer primaire au lieu de tous). **Aucun changement du contrat read-only propre** : le gate reste read-only (index temporaire `mktemp`, pas d'écriture de `.ai/.feature-index.json` ; `--worktree` vérifié sans écrire). Couverture exacte partagée avec doc-freshness (tie).

## 2026-07-03 — couverture incidente (A6 ci-guard)
- `.github/workflows/ai-context-check.yml` (+ template jinja) touché pour élargir `shellcheck -S error` aux hooks exécutables et aux tests shell. Aucun changement du contrat read-only propre : les commandes de diagnostic/check restent non mutantes, et `check-features.sh --no-write` reste inchangé.
- Validation portée par `quality/ci-guard` : shellcheck élargi PASS, YAML OK, `check-dogfood-drift` PASS, `tests/smoke-test.sh` PASS.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : freshness, review delta, pr-report et doctor utilisent le provider VCS sans écrire de cache supplémentaire.
- Validation portée par `core/vcs-provider-abstraction` : checks read-only ciblés et index temporaire conservés.

## 2026-07-03 — fix fixture provider VCS + done
- Intent : clôturer `quality/read-only-checks-contract` après revalidation no-write et correction de fixture.
- Fichiers/surfaces : `tests/unit/test-read-only-checks-contract.sh`, `.docs/features/quality/read-only-checks-contract.md`, `.docs/features/quality/read-only-checks-contract.worklog.md`.
- Décision : statut `done` ; la dépréciation du comportement legacy de `check-features.sh` sans flag est une décision de release future, pas un blocker du contrat livré.
- Correction : la fixture du test copie désormais `.ai/scripts/_vcs.sh` requis par `doctor.sh` depuis `core/vcs-provider-abstraction`, et ajoute `type: feature` à la fiche temporaire pour rester conforme au profil OKF.
- Validation : `bash tests/unit/test-read-only-checks-contract.sh` PASS ; `bash tests/unit/test-product-reports-read-only.sh` PASS ; `bash .ai/scripts/check-features.sh --no-write` PASS.
- Next : aucune action immédiate.

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2)
- `MIGRATION.md` : § « Shims Copilot / Cursor » ajouté — aucun changement du contrat read-only des checks. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 15:08 — auto
- Fichiers modifiés :
  - MIGRATION.md

## 2026-07-07 — couverture incidente (fix post-review, core/agents-md-shim-canonical)
- MIGRATION.md / docs/upgrading.md : sémantique `copier update` des shims élagués corrigée sur preuve empirique (copier update ne supprime jamais un chemin `_exclude`). Aucun changement du contrat propre de cette fiche. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-07 — couverture incidente audit
- `check-feature-freshness.sh` touché pour le mode diff PR. Le contrat read-only reste inchangé : le check lit les deltas et n'écrit pas l'index runtime.
- Validation prévue : tests freshness et read-only dans la gate finale.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh
  - MIGRATION.md
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - template/.github/workflows/ai-context-check.yml.jinja

## 2026-07-16 — HANDOFF documentation de migration
- `MIGRATION.md` documente le dry-run, l'application explicite et le rollback des index progressifs sans modifier le contrat read-only des checks.
- Validation : checks warn-only/strict, simulation staged et smoke Copier couvrent la procédure.

## 2026-07-24 — couverture incidente (release v0.14.0)
- `MIGRATION.md` reçoit une nouvelle section « Cockpit de migrations post-Copier (v0.14+) », propriété de `core/migration-orchestrator`. Le contrat read-only des checks (`--no-write`, index temporaire) n'est pas modifié.

## 2026-07-24 — couverture incidente (pilotage P18a)
- `.github/workflows/ai-context-check.yml` : nouveau step `check-release-coherence` (script read-only, aucune écriture) + path triggers. Le contrat read-only des checks existants n'est pas modifié.

## 2026-07-24 — couverture incidente (pilotage P7)
- `.github/workflows/ai-context-check.yml` : nouveau step `check-runtime-template-mirror` (read-only, advisory). Le contrat read-only des checks existants n'est pas modifié.

## 2026-07-24 — couverture incidente (pilotage P8)
- `.ai/workflows/quality-gate.md` (+ miroir) et `.github/workflows/ai-context-check.yml` (+ miroir) : nouveau check `check-skills-parity` (read-only). Le contrat read-only des checks existants n'est pas modifié.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `template/.github/workflows/ai-context-check.yml.jinja` : path trigger `GEMINI.md` retiré (le fichier n'est plus rendu). Aucun changement du contrat read-only des checks.

## 2026-07-24 — couverture incidente (v1.0, MIGRATION)
- `MIGRATION.md` : nouvelle section « v0.14 → v1.0 » (gel du contrat public, `type` requis avec backfill outillé, `gemini` déprécié, commandes dépréciées, clés de config devenues actives, procédure workspace TFVC). Aucun changement du contrat read-only des checks.

## 2026-07-24 — couverture incidente (v1.0, C12 manifeste de surface)
- `.github/workflows/ai-context-check.yml` : nouvelle étape `test-surface-manifest` (source-only, non mirrorée — un consommateur n'a ni `copier.yml` ni `template/`). Check read-only comme les autres ; aucun changement du contrat read-only lui-même.

## 2026-08-06 — couverture incidente
- `.ai/workflows/quality-gate.md` (+ miroir template) : même précision de périmètre sur la ligne `check-skills-parity`. Les checks concernés restent read-only — `check-product-links` et `check-skills-parity` n'écrivent toujours rien (le fix du séparateur TSV ne touche que la lecture des lignes jq).

## 2026-08-06 19:05 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-08-21 — couverture incidente documentation Copilot

- `MIGRATION.md` corrige uniquement la promesse sur Copilot Code Review à partir d'une source GitHub officielle ; aucun check, diagnostic ni contrat read-only n'est modifié.
- Validation : registre natif, références markdown, manifeste de surface et smoke complet PASS.

## 2026-08-25 — HANDOFF depuis core/vcs-provider-abstraction

- `_vcs.sh` utilise un temporaire système nettoyé pour capturer `tf status` ;
  `review-delta` et `pr-report` capturent ensuite cette sortie en mémoire avant
  de construire leurs listes. Aucune écriture repo-local n'est ajoutée.
- Validation portée par `core/vcs-provider-abstraction` :
  `test-read-only-checks-contract` PASS.

## 2026-09-02 — couverture incidente (quality/gate-strict-perimeter)

- `.ai/workflows/quality-gate.md` (+ gabarit) : conditionnement des deux `--strict` repo-wide sur `adoption_mode` et check ciblé en Phase 3. Contrat read-only intact : aucune commande mutante ajoutée, `check-features.sh --no-write` conservé, règle « aucun fix dans cette procédure » inchangée.

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- La présentation de la quality gate change, mais son rapport détaillé reste conservé et accessible.
- Aucun fix implicite, écriture d'index ou commande mutante n'est ajouté ; le contrat read-only reste intact. Validation du lot suivie dans `workflow/agent-behavior`.
## 2026-09-08 — couverture incidente v1.3.1

- Freshness, Stop et coverage conservent leur contrat read-only : index et plans
  sont temporaires, aucun cache projet n'est écrit implicitement.
- Le changement porte uniquement sur la réutilisation et la compilation des
  matchers ; les modes mutants nommés restent inchangés.
- Validation : probes différentiels, index Git temporaire et mesures live sur
  copie/lecture seule.

## 2026-09-11 11:26 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-09-11 11:34 — auto
- Fichiers modifiés :
  - .ai/scripts/check-feature-freshness.sh

## 2026-09-17 — Ajout de check-utility-capabilities au périmètre

`check-utility-capabilities.sh` rejoint la liste des scripts copiés dans le
sandbox du test. Sans lui, la garde `-f` de `check-features.sh` sautait le
contrôle des capacités en silence : le contrat read-only passait sans jamais
l'exercer, et la propriété « ne crée pas `.ai/.feature-index.json` » n'était pas
vérifiée pour ce script. Constat issu de la revue croisée de
`workflow/utility-capability-reuse`.

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

Le mode « fiches hors VCS » respecte le contrat : `check-feature-freshness.sh` et `doctor.sh` **lisent** `.ai/.docs-baseline.json` sans jamais l'écrire. L'écriture est réservée à `docs-baseline.sh --write` et au hook `post-commit`. Baseline absente : avertissement + remède, jamais de réécriture implicite.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`quality-gate.md` : la Phase 3 bis cite `review-level.sh`, lecture seule comme les autres contrôles (index temporaire du maillage, index de git temporaire pour le non commité, aucune écriture dans le dépôt ; vérifié par `test-review-level.sh`).

## 2026-10-04 — ai-context-check.yml : installation Windows de yq (quality/ci-windows-yq-install)

- Seule la branche Windows de l’étape « install dependencies » change : `yq_windows_amd64.exe` (v4.44.3) est téléchargé, vérifié par empreinte SHA-256 épinglée, puis ajouté au `PATH` et à `GITHUB_PATH`. Sans effet sur cette fiche : aucune étape de contrôle n'est ajoutée, retirée ni modifiée ; les contrôles restent en lecture seule. Lecteurs vérifiés au tour 4 de la discussion ai-debate 0031.

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`ai-context-check.yml` : seule l'étape de suite unitaire change (lanceur parallèle) ; les contrôles en lecture seule sont inchangés.

## 2026-10-05 — fraîcheur des fichiers partagés (lot A1)

- Le classement direct reste inchangé. Une fiche primaire documentée satisfait désormais un fichier partagé par des ex æquo exacts ou dossiers. Le propriétaire unique reste obligatoire, même par glob.
- Les modes staged, worktree, diff et hors VCS réutilisent le même contrôle ; le runtime et le miroir sont alignés.
- Validation : tests de fraîcheur et gate complète du lot, preuves dans quality/doc-freshness/aic-dev-allege-diagnostic.md. Entrée demandée par la mission malgré le statut clos de certaines fiches.

## 2026-10-28 — release v1.16.0 (surface traversée)

- `MIGRATION.md` : section v1.16.0 ajoutée ; le nouveau hook est en lecture seule, le contrat ne change pas. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-11-07 — release v1.17.0 (surface traversée)

- `MIGRATION.md` : section v1.17.0 ajoutée ; les contrôles réutilisent un index frais en mode lecture seule (`feature_index_is_fresh … readonly`, sans témoin réécrit ni temporaire), ce qui respecte ce contrat. Référence : [core/feature-index-cache](../core/feature-index-cache.md) ; cette fiche n'évolue pas.

## 2026-11-22 — rappel dédupliqué par défaut (surface traversée)

- `MIGRATION.md` : section de la version suivante ajoutée. Le hook de rappel n'est pas un contrôle en lecture seule au sens de ce contrat ; il écrit son état de session sous `.ai/.session-injected-docs/`, documenté comme exception dans sa fiche. Référence : [workflow/pre-turn-reminder](../workflow/pre-turn-reminder.md) ; cette fiche n'évolue pas.

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `.ai/workflows/quality-gate.md` et son gabarit : deux contrôles en lecture seule ajoutés en Phase 1 pour le dépôt source (`check-dogfood-drift.sh`, `check-text-hygiene.sh`) ; la gate reste idempotente. Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. Aucun script modifié ; la gate reste en lecture seule. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — gate : garant `aic-ship` reformulé (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

La gate (et son gabarit) dit désormais que `aic-ship` applique les mêmes Phases 1 à 3 qu'elle ; CHANGELOG du lot 4b mis à jour en conséquence. Aucun script modifié. Détail : fiche porteuse, section Lot 4b.

- 2026-11-24 — surface traversée : release v1.19.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-25 — surface traversée : release v1.20.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-27 — surface traversée : release v1.22.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-29 — surface traversée : release v1.23.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-29 — Gate : contrôle des relectures de règles métier
- Fichiers modifiés : `.ai/workflows/quality-gate.md` et son miroir, Phase 1 : `check-links --gate --copies --reviews`, contrôle en lecture seule (lot 3 de `workflow/knowledge-reference-extraction`).

- 2026-11-29 — surface traversée : release v1.24.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-30 — surface traversée : release v1.25.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/check-feature-freshness.sh`, `.ai/scripts/doctor.sh`, `.ai/scripts/review-delta.sh`, `template/.ai/scripts/check-feature-freshness.sh.jinja`, `template/.ai/scripts/doctor.sh.jinja`, `template/.ai/scripts/review-delta.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
