# Worklog — workflow/auto-progress-file-filter

## 2026-05-06 23:25 — création
- Feature créée en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`.
- Scope : workflow.
- Intent initial : restaurer la sémantique de `progress.phase` en filtrant la transition `spec→implement` par type de fichier édité.
- Bug identifié : aujourd'hui, n'importe quelle édition (README, test, commentaire, fiche feature) bumpe la phase. Conséquence : `phase: implement` ne signifie plus « code en cours », juste « activité dans le périmètre ».
- Décision Phase 2 : positionnée en #4. Indépendant des fiches #1–#3 mais devient calibré après matcher correct (`#2`).
- Approche par défaut envisagée : filtre déterministe combinant matche `touches:` direct (pas `touches_shared:`) ET extension ∈ liste « structurelle » (par défaut exclure `.md`, `.txt`, `.lock`).
- Question ouverte : comportement sur fichiers de tests. Préférence par défaut : structurel (TDD valide la phase implement).
- Next : à reprendre dans un turn dédié pour passer en `status: active`, lire `auto-progress.sh`, définir précisément la liste d'extensions exclues, implémenter, ajouter tests reproductibles 1-4 décrits dans la fiche.

## 2026-05-07 11:51 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .claude/settings.json

## 2026-05-07 17:33 — auto
- Fichiers modifiés :
  - .ai/scripts/auto-progress.sh

## 2026-05-07 18:04 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/auto-progress.sh
  - template/.ai/scripts/_lib.sh.jinja
  - template/.ai/scripts/auto-progress.sh.jinja
  - tests/unit/test-auto-progress-filter.sh
## 2026-05-12 — impact partagé contrat lock index

- Fichiers/surfaces : `.ai/scripts/_lib.sh`, `template/.ai/scripts/_lib.sh.jinja`.
- Contexte : `quality/index-lock-contract` modifie un helper commun de `_lib.sh`.
- Impact : aucun changement du filtre d'auto-progression ; le lock d'index devient strict en cas de timeout.
- Validation portée par `quality/index-lock-contract`.

## 2026-06-01 22:47 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `_lib.sh` source le provider VCS avec fallback Git. Aucun changement du filtre auto-progress.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-06-01 — _lib.sh touché (perf matcher, sans impact sur ce périmètre)

- `_lib.sh` (+ `.jinja`) modifié pour le fast-path no-glob de `path_matches_touch` (perf : saute `_glob_pattern_supported`). `is_structural_feature_edit` (le périmètre de cette feature) est inchangé. Entrée de traçabilité freshness.

## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - template/.ai/scripts/_lib.sh.jinja

## 2026-06-26 11:17 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-07-03 — done
- Intent : clôturer `workflow/auto-progress-file-filter` après audit du runtime livré.
- Fichiers/surfaces : `.docs/features/workflow/auto-progress-file-filter.md`, `.docs/features/workflow/auto-progress-file-filter.worklog.md`, `.ai/scripts/_lib.sh`, `.ai/scripts/auto-progress.sh`, `template/.ai/scripts/_lib.sh.jinja`, `template/.ai/scripts/auto-progress.sh.jinja`, `tests/unit/test-auto-progress-filter.sh`.
- Décision : statut `done`. Pas de nouveau delta runtime : le helper structurel, la revalidation `touches:` direct et le test dédié étaient déjà présents ; ce commit aligne la fiche sur l'état réel.
- Validation : `bash tests/unit/test-auto-progress-filter.sh` PASS (26 cas) ; `bash .ai/scripts/check-feature-docs.sh --strict workflow/auto-progress-file-filter` PASS ; `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` OK ; `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- Next : aucune action immédiate ; `workflow/stop-hook-idempotence` peut consommer le helper dans un tour dédié.

## 2026-07-07 — audit 2026-07-07
- Intent : fermer SCR-5 et tracer les changements partagés `_lib.sh`.
- Changement : `auto-progress.sh` lit les champs jq TSV avec `IFS=$'\t'`, afin de préserver les chemins/ids contenant des espaces ; test E2E ajouté dans `test-auto-progress-filter`.
- Validation ciblée : `bash tests/unit/test-auto-progress-filter.sh` PASS.

## 2026-09-22 — Réouverture (status: active, phase review)
- Raison : HANDOFF core → workflow ; revues adverses Codex du lot `workflow/auto-worklog` (garde de scellement) : `auto-progress.sh`, propriété directe de cette fiche, pouvait patcher et journaliser une fiche scellée (`status: archived` + `phase: spec`, D-H2), lisait phase et statut dans le cache d'index (D-H4) et acceptait une transition non appliquée (revue n°3). Réouverture au titre de `feature-done.md` § NON-NEGOTIABLE.

## 2026-09-22 — Travaux D-H2 / D-H4
- Garde de scellement avant le test de phase ; statut et phase lus dans la fiche via `_lib.sh::feature_frontmatter_scalar` (capacité `aic-shell/feature-frontmatter-scalar`, fiche `core/aic-shell-frontmatter-scalar`), repli index, fail-closed.
- Patch `spec → implement` tolérant (`spec`, `"spec"`, `spec # …`) ; preuve post-patch par la capacité sur le fichier temporaire (bornée au frontmatter) ; `mv` contrôlé ; snapshot et worklog écrits ensuite seulement, `from` = état réel.
- `depends_on` : `core/aic-shell-frontmatter-scalar`. Contrats et Validation de cette fiche mis à jour ; `workflow/auto-worklog` n'en garde qu'un renvoi.

## 2026-09-23 — Travaux revue adverse Codex n°4
- Normalisation sensible aux guillemets côté capacité : `phase: "spec # TODO"` est lue `spec # TODO`, donc jamais éligible (E2E L). Signature `cksum` de la fiche à la lecture, écriture refusée si elle a changé (clôture concurrente) ; limite résiduelle documentée dans Contrats.

## 2026-09-23 — Travaux revue adverse Codex n°5
- E2E M : `status: "active" junk` avec index périmé `active` → valeur brute, scellée, rien écrit. Les douze invocations E2E capturent désormais le code retour d'`auto-progress.sh` et comptent tout rc ≠ 0 comme échec (contrat : 0 toujours).

## 2026-09-23 — Travaux revue adverse Codex n°6
- `feature_frontmatter_has_key` : une clé `status` ou `progress.phase` présente mais vide n'est plus repliée sur l'index (statut ⇒ scellé, phase ⇒ jamais éligible). E2E N (`status: ""` + index `active`) et O (`  phase:` vide + index `spec`) → rien écrit.

## 2026-09-23 — Travaux revue adverse Codex n°7
- Patch awk borné au premier bloc `---` (un exemple YAML dans le corps n'est plus modifié, E2E P) ; signature `cksum` prise avant les lectures de statut et de phase. Dette notée : même motif awk dans `aic-undo.sh:95`, hors lot.

## 2026-09-23 — Travaux revue adverse Codex n°8
- Clé `status` ou `progress.phase` dupliquée ⇒ `!ambiguous` par la capacité : jamais éligible, rien écrit (E2E Q/R).

## 2026-09-23 — Travaux revue adverse Codex n°9
- Bloc `progress:` dupliqué ⇒ `!ambiguous` même si `phase` n'apparaît qu'une fois (E2E S).

## 2026-09-23 — Travaux revue adverse Codex n°10
- État des clés par code retour : fiche illisible (2) ou clé dupliquée (3) ⇒ jamais éligible, sans repli sur l'index (E2E T) ; plus de sentinelle dans la valeur.

## 2026-09-23 — Travaux revue adverse Codex n°11
- Graphie non canonique d'une clé ou frontmatter non refermé ⇒ état 2, jamais éligible (E2E U).

## 2026-09-23 — Travaux revue adverse Codex n°12
- Aucun changement de code côté `auto-progress.sh` : la capacité ignore désormais les homonymes imbriqués (une fiche valide avec `progress.history.phase` n'est plus indéterminable) ; suite rejouée verte.

## 2026-09-23 — Travaux revue adverse Codex n°13
- Intégrité du temporaire avant toute inspection et tout `mv` : code retour d'`awk`, non-vacuité, égalité du nombre de lignes ; sinon suppression et abandon (E2E V avec `awk` défaillant injecté par PATH).

## 2026-09-23 14:21 — DONE (re-clôture, retour status: done)

### Evidence
- Syntaxe : `bash -n .ai/scripts/auto-progress.sh` et jinja ✅ ; miroir identique (`diff -q`) ✅
- Tests : `bash tests/unit/test-auto-progress-filter.sh` ✅ (45 cas, dont E2E F-V, code retour vérifié) ; `bash tests/unit/test-feature-frontmatter-scalar.sh` ✅ (47 cas)
- Doc et structure : `check-feature-docs.sh --strict workflow/auto-progress-file-filter` ✅ ; `check-dogfood-drift.sh` ✅ ; `check-features.sh --no-write` ✅
- Non testé : échec forcé du `mv` et course inter-processus (injection de faute non déterministe ; `mktemp` dans le même dossier échouerait avant le `mv`).

### Résumé livré
- Garde de scellement avant le test de phase ; statut et phase lus dans la fiche (capacité `aic-shell/feature-frontmatter-scalar`), repli index seulement si la clé est absente.
- Patch `spec → implement` tolérant, preuve bornée au frontmatter du temporaire, `cksum` puis `mv` contrôlés, snapshot et worklog écrits ensuite seulement.

### Commit suggéré
`feat(workflow): garde de scellement des worklogs done dans les hooks auto-worklog et auto-progress`

## 2026-09-23 — Réouverture (status: active, phase review) : rattachement et correction d'`aic-undo.sh`
- Raison : dette notée lors des revues adverses du lot garde de scellement — `aic-undo.sh:95` portait le motif awk `if(c==2) in_fm=0; else in_fm=1` (un `---` dans le corps réactive le mode frontmatter) et faisait `awk … > tmp && mv` sans contrôle d'intégrité. Aucune fiche ne déclarait le script en `touches:` (seul `core/dogfood-runtime-sync` le couvre via le miroir). Réouverture au titre de `feature-done.md` § NON-NEGOTIABLE.

## 2026-09-23 — Travaux
- `aic-undo.sh` (+ jinja par `cp`) : awk borné au premier bloc (`if(c==1) in_fm=1; else {in_fm=0; in_prog=0}`), contrôle rc/non-vacuité/nombre de lignes du temporaire, vérification de la restauration effective de `status` et `progress.phase` sur le temporaire (revue adverse : les indicateurs `status_done`/`phase_done` n'étaient jamais lus), `mv` contrôlé, sortie 1 et fiche/worklog/history intacts sinon. `touches:` étendus au script, à son miroir et au test `tests/unit/test-aic-undo-frontmatter-bound.sh` (restauration bornée, bloc exemple du corps intact, worklog appendu, history consommé, `awk` défaillant injecté par PATH).

## 2026-09-23 14:55 — DONE (re-clôture, retour status: done)

### Evidence
- Syntaxe : `bash -n .ai/scripts/aic-undo.sh` ✅ ; miroir identique (`diff -q`) ✅
- Tests : `bash tests/unit/test-aic-undo-frontmatter-bound.sh` ✅ (restauration bornée, awk défaillant, phase absente, status dupliqué, frontmatter non refermé) ; `bash tests/unit/test-auto-progress-filter.sh` ✅ (45 cas, inchangé)
- Doc et structure : `check-feature-docs.sh --strict workflow/auto-progress-file-filter` ✅ ; `check-features.sh --no-write` ✅ ; `check-dogfood-drift.sh` ✅

### Résumé livré
- `aic-undo.sh` rattaché à cette fiche et aligné sur les garanties d'`auto-progress.sh` : frontmatter seul, intégrité avant remplacement.

### Commit suggéré
`fix(workflow): aic-undo borné au frontmatter avec contrôle d'intégrité du temporaire`

## 2026-10-15 — Réouverture (status: active, phase review) : documentation seule fait passer en implement
- Raison : HANDOFF depuis ticketing.apps (`docs_root: docs`) — les commits de documentation seule 7dc18db29 et 17bb3942b ont fait passer `front/ticketing-sales-order-entry` de `spec` à `implement`. `is_structural_feature_edit` n'écartait que `.docs/features/*` (codé en dur) et comptait toute documentation sous `docs_root` comme un édit réel. Réouverture au titre de `feature-done.md` § NON-NEGOTIABLE.

## 2026-10-15 — Travaux
- `_lib.sh` (+ jinja) : `is_structural_feature_edit` exclut aussi `AI_CONTEXT_FEATURES_DIR/**` ; nouveau `is_implementation_edit` qui écarte en plus `docs_root/**` de la transition, sauf `progress.auto_transitions.docs_count_as_edit: true`. Écart avec le transfert, qui plaçait cette seconde exclusion dans `is_structural_feature_edit` : ce helper alimente aussi `auto-worklog-log.sh`, qui aurait cessé de tracer les documents de référence dans le worklog.
- `auto-progress.sh` (+ jinja) appelle `is_implementation_edit` avec son `.ai/config.yml` ; en-tête corrigé. `config.yml` (+ jinja) : clé `docs_count_as_edit: false` commentée. `test-surface-manifest.sh` : clé ajoutée à la liste des clés lues.
- Tests : `test-auto-progress-filter.sh` cas 12 et E2E W/X, 61 cas PASS ; les nouveaux chemins sont classés structurels par l'ancien `_lib.sh` (régression reproduite).
- next : revue de la PR, puis re-clôture par `feature-done.md` avec preuve de revue.
- Revue adverse Codex n°1 (base main) : verdict go, un constat mineur — le CHANGELOG ne disait pas qu'avec `docs_root: docs` les fichiers du dossier des fiches ne sont plus journalisés. Corrigé : phrase au CHANGELOG et ligne d'historique dans `workflow/auto-worklog`.
- Revue adverse n°2 (Codex indisponible, repli Claude non croisé) : verdict go, deux constats mineurs corrigés — fiche alignée sur le nouveau critère (Périmètre, Comportement attendu étape 2, Validation à 61 cas avec cas 12 et E2E W/X) ; appel unique à `read_config` dans `is_implementation_edit`.
- Entrée « Modifié » ajoutée au CHANGELOG à la demande de Huy (en plus de « Corrigé ») ; revue adverse n°4 : go, preuve `review/2026-10-15-9b49a76a.md`. PR #19 fusionnée dans `main` (avance rapide, 96e89b3).

## 2026-10-15 — DONE (re-clôture, retour status: done)

### Evidence
- Tests : `bash tests/unit/test-auto-progress-filter.sh` ✅ (61 cas) ; `bash tests/run-unit-tests.sh` ✅ (87/87) ; `bash .ai/scripts/aic-release.sh` ✅
- Doc et structure : `check-feature-docs.sh --strict workflow/auto-progress-file-filter` ✅ ; `check-dogfood-drift.sh` ✅ ; `check-features.sh --no-write` ✅
- Revue : `check-review-evidence.sh workflow/auto-progress-file-filter --base=main --head=HEAD` ✅ avant fusion (Codex go au premier tour, puis Claude non croisé, go)

### Résumé livré
- Dossier des fiches lu depuis `docs_root` ; documentation sous `docs_root` exclue de la transition `spec → implement`, opt-out `progress.auto_transitions.docs_count_as_edit`. Livré en v1.14.0.

### Commit suggéré
`chore(release): v1.14.0`

- 2026-12-16 — surface traversée : `auto-progress.sh` lance moins de programmes. Aucun changement de comportement de cette fiche. Détail et preuves : fiche `core/hooks-sans-sous-processus`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-auto-progress-filter.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
