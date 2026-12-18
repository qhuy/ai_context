# Worklog — workflow/auto-worklog


## 2026-04-24 11:42 — auto
- Fichiers modifiés :
  - template/.ai/scripts/auto-worklog-flush.sh.jinja

## 2026-05-07 — freshness
- Impact direct : `auto-worklog-log.sh` étendu pour appeler aussi `context-relevance-log.sh touch` (livraison Phase 2 #3). Aucune modif sur la sémantique du logger session-edits.
- Validation associée : 8 cas test-context-relevance PASS.

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .ai/scripts/auto-worklog-log.sh
  - template/.ai/scripts/auto-worklog-log.sh.jinja

## 2026-05-07 — freshness
- Impact direct : `auto-worklog-log.sh` filtre désormais via `is_structural_feature_edit` (livraison Phase 2 #5). Le logger context-relevance touch reste agnostique. Aucune modif sur auto-worklog-flush ni le contrat append-only.
- Validation : 9/9 cas test-stop-hook-idempotence PASS.

## 2026-06-26 — fix churn date (option 2, cadrage aic-frame)
- `auto-worklog-flush.sh` (+ jinja) : suppression du bump `progress.updated` dans le frontmatter (retrait du bloc awk + variables `today`/`feature_md` devenues inutiles). Le flush n'append plus que le worklog ; le frontmatter des fiches n'est plus touché à chaque tour.
- Motif : constat consumer (63 fiches modifiées juste pour la date). `progress.updated` n'est désormais stampé que sur transition de phase (`auto-progress.sh`, qui stampe déjà `updated` sur `spec → implement`) ou édit manuel (`feature-update.md`).
- Fiche `workflow/auto-worklog` mise à jour (Périmètre, Invariants, Comportement, Décisions, Validation, Historique).
- Test : `tests/unit/test-auto-worklog-flush.sh` (worklog appendé + `updated:` inchangé + log consommé) ; enregistré dans `tests/smoke-test.sh` [0j].
- Validation : test PASS, `bash -n`, dogfood-drift + smoke-test (voir commit).

## 2026-06-26 16:56 — auto
- Fichiers modifiés :
  - .ai/scripts/auto-worklog-flush.sh

## 2026-06-28 — anti-churn bloc auto (A9)
- `auto-worklog-log.sh` marque dans `.ai/.session-docs.log` toute feature dont la fiche/worklog est éditée manuellement ; `auto-worklog-flush.sh` saute le bloc auto pour ces features puis nettoie le marqueur. Filet de sécurité préservé (feature code-only → bloc auto).
- Parité jinja + gitignore (runtime+template). Test : cas 4-7 de test-auto-worklog-flush.sh. drift ✅, check-features ✅.
- Fichiers : auto-worklog-log.sh(+jinja), auto-worklog-flush.sh(+jinja), .ai/.gitignore(+template), tests/unit/test-auto-worklog-flush.sh

## 2026-06-29 — docstring corrigée (finding #6 audit hebdo)
- En-tête de `auto-worklog-flush.sh` (+ jinja) corrigé : il prétendait encore « bump progress.updated dans le frontmatter », alors que le code ne le fait plus depuis le fix anti-churn (A9 / audit U4). La docstring décrit désormais le réel : append worklog uniquement ; `updated` géré par `auto-progress.sh` (transition) ou `.ai/workflows/feature-update.md`.
- Commentaire seul, aucun changement de comportement. Parité runtime↔jinja vérifiée.

## 2026-07-03 — done
- Intent : clôturer `workflow/auto-worklog` après validation des incréments no-churn et anti-doublon.
- Fichiers/surfaces : `.docs/features/workflow/auto-worklog.md`, `.docs/features/workflow/auto-worklog.worklog.md`, `.ai/scripts/auto-worklog-log.sh`, `.ai/scripts/auto-worklog-flush.sh`, templates Jinja associés, `tests/unit/test-auto-worklog-flush.sh`.
- Décision : statut `done`. Le suivi “dériver updated au build-index” n'est pas un blocker de cette feature ; il devra être cadré séparément si la sémantique de staleness change.
- Validation : `bash tests/unit/test-auto-worklog-flush.sh` PASS ; `bash tests/unit/test-stop-hook-idempotence.sh` PASS ; `bash -n` runtime/template PASS ; `bash .ai/scripts/check-dogfood-drift.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh --strict workflow/auto-worklog` PASS.
- Next : aucune action immédiate.

## 2026-07-16 — HANDOFF documents réservés
- Propriété directe de `auto-worklog-log.sh` conservée ; les consommateurs context-relevance et stop-idempotence passent en `touches_shared:`.
- Le logger ignore les index/logs réservés comme documentation manuelle et normalise `AI_CONTEXT_DOCS_ROOT=./...` sans mangler la clé `scope/id`.
- Validation : cas dédié dans `test-feature-markdown-indexes.sh`, suite unitaire complète et smoke PASS.

## 2026-09-22 — Réouverture (status: active, phase review)
- Raison : HANDOFF core → workflow issu de la revue adverse Codex du lot `ef08f89` (constat 2) : `auto-worklog-flush.sh` appendait un bloc `## <ts> — auto` au worklog de CHAQUE feature couvrant un fichier édité, y compris une feature dont le worklog est **scellé** (`status: done|deprecated|archived`), en contradiction avec `.ai/workflows/feature-done.md` § NON-NEGOTIABLE. Réouverture au titre de cette même règle (« si la feature doit repartir → `feature-update.md` la repasse en `status: active` + nouvelle phase »).

## 2026-09-22 — Travaux D-H1 : garde de scellement dans le flush
- Décision D-H1 : le flush saute (`continue`) toute feature dont `status` ∉ {`draft`, `active`}, `log_debug` seulement sous `AI_CONTEXT_DEBUG=1` ; pas de redirection vers la fiche, pas d'assouplissement du scellement. Trace d'un changement collatéral sur une fiche `done` = ligne manuelle en fiche § Historique ou reclassement `touches_shared`.
- Procédure de réouverture écrite pour la première fois : `.ai/workflows/feature-update.md` § Réouverture d'une fiche `done` ; `feature-done.md` § NON-NEGOTIABLE y renvoie.
- Régressions : `tests/unit/test-auto-worklog-flush.sh` cas 8 (`done`) et 9 (`archived`).

## 2026-09-22 — Travaux D-H2 / D-H3 : revue adverse Codex n°1 (blocked, deux constats confirmés)
- D-H2 (blocker) : `.ai/schema/feature.schema.json` laisse `status` et `progress.phase` indépendants ; `auto-progress.sh` ne gardait que `phase == spec` et aurait patché une fiche `archived`/`spec`. Même garde de scellement ajoutée avant le test de phase. Cas E2E F.
- D-H3 (major) : le flush lisait `status` dans `.ai/.feature-index.json`, cache reconstruit après les écritures (`core/feature-index-cache` : jamais source de vérité). Statut lu dans la fiche en priorité, repli index, fail-closed. Cas 10-11 (fiche prime sur index périmé, dans les deux sens). `_lib.sh` sourcé par le flush.

## 2026-09-22 — Travaux D-H4 + F1-F5 : revue adverse Codex n°2 (blocked, cinq constats)
- F1 : ce worklog portait un « Complément » après une « Clôture » ; cycle réécrit avant commit en un seul Réouverture → travaux → Clôture.
- F2 = D-H4 : `auto-progress.sh` lit statut **et** phase dans la fiche (`feature_frontmatter_scalar <fiche> progress.phase`), repli index si vide ; le snapshot `/aic undo` mémorise l'état réel ; historique et worklog ne sont écrits qu'après vérification que le patch a remplacé `phase: spec`. Cas E2E G (phase cachée `spec`, fiche `review` → rien) et H (statut caché `done`, fiche `active`/`spec` → bump, snapshot `active/active`).
- F3 : trace de réutilisation (`.ai/rules/utility-reuse.md`) consignée en fiche § Décisions ; helper généralisé `_lib.sh::feature_frontmatter_scalar` (candidats écartés : `check-features.sh:244`, `build-feature-index.sh::extract_scalar_awk`, `_lib.sh::_read_yaml_scalar`).
- F4 : evidence contradictoire (drift/smoke rouges) — cause : témoins orphelins `.ai/.feature-index.checked.<6 car.>` créés par `build-feature-index.sh:447` (`mktemp "${checked_file}.XXXXXX"` à chaque tentative) sous invocations concurrentes (autre session sur le même checkout + tests). Retirés (non suivis par git, ignorés par `.ai/.gitignore`) ; drift et smoke rejoués verts. Bug préexistant hors lot, signalé.
- F5 : `feature-update.md` Phase 2 (+ jinja) porte désormais l'exception « sauf `status` lors d'une réouverture ».
- Fichiers du lot (22) : `.ai/scripts/_lib.sh`, `auto-progress.sh`, `auto-worklog-flush.sh` (+ 3 jinja : `_lib.sh.jinja` édition ciblée identique, les deux autres `cp`) ; `.ai/workflows/feature-update.md`, `feature-done.md` (+ 2 jinja, édition ciblée) ; `tests/unit/test-auto-worklog-flush.sh`, `test-auto-progress-filter.sh` ; fiche + worklog `workflow/auto-worklog` ; fiche + worklog `workflow/auto-progress-file-filter` (réouverture/clôture propres) ; fiche contrat + worklog `core/aic-shell-frontmatter-scalar` (création) ; une ligne § Historique dans `core/dogfood-runtime-sync`, `core/feature-index-cache`, `core/vcs-provider-abstraction`, `workflow/intentional-skills` (propriétaires `done`, worklogs scellés intacts).

## 2026-09-22 — Travaux G1-G3 : revue adverse Codex n°3 (blocked, trois constats)
- G1 : preuve post-patch d'`auto-progress.sh` contournable (`phase: "spec"` non remplacé mais accepté ; « phase: implement » du corps markdown pris pour preuve ; `mv` non vérifié) → patch tolérant, preuve par la capacité bornée au frontmatter du temporaire, `mv` contrôlé, cas E2E I/J/K (34 cas).
- G2 : helper partagé sans fournisseur déclaré → fiche contrat `core/aic-shell-frontmatter-scalar` (capacité `aic-shell/feature-frontmatter-scalar`, racine `.ai/scripts`), `depends_on` ici et dans `workflow/auto-progress-file-filter`.
- G3 : contrats D-H2/D-H4 posés dans cette fiche alors qu'`auto-progress.sh` appartient à `workflow/auto-progress-file-filter` → contrats, validation et cycle réouverture/clôture transférés dans cette fiche ; ici, renvoi seulement.

## 2026-09-23 — Travaux H1-H4 : revue adverse Codex n°4 (blocked, quatre constats)
- H1 : normalisation du helper trop permissive (`"active # TODO"` → `active`) → sensible aux guillemets englobants, valeur mal formée conservée telle quelle (hors énumération ⇒ scellée) ; `tests/unit/test-feature-frontmatter-scalar.sh` (14 cas), flush cas 12, E2E L (35 cas).
- H2 : fenêtre contrôle/écriture → relecture du statut avant l'append (flush) et signature `cksum` de la fiche vérifiée avant `mv` (auto-progress) ; limite résiduelle documentée dans les deux fiches (garantie par session, aucun verrou inter-processus).
- H3 : entrée DONE manquante dans le worklog de `core/aic-shell-frontmatter-scalar` → ajoutée (format `feature-done.md` § Phase 5).
- H4 : `progress.step` réaligné (cas 8-12, E2E F-L, quatre revues).

## 2026-09-23 — Travaux I1-I4 : revue adverse Codex n°5 (blocked, quatre constats)
- I1 : `"active" junk` réparé en `active` → reconnaissance stricte du scalaire quoté entier, apostrophes doublées dépliées, brut sinon ; 19 cas directs, E2E M.
- I2 : cas 12 du flush ne traversait pas la garde (fiche hors index) → fiche indexée `active`, précondition `jq`, statut rendu invalide sans rebuild ; cas 13 (`"active" junk`).
- I3 : `|| true` masquait le code retour des cas E2E → capturé et compté (douze invocations).
- I4 : rattachement du test de la capacité (`touches_shared` contrat + `touches:` `core/feature-index-cache`).

## 2026-09-23 — Travaux J1-J3 : revue adverse Codex n°6 (blocked, trois constats)
- J1 : clé `status` présente mais vide repliée sur l'index → `feature_frontmatter_has_key`, repli index seulement si la clé est absente (flush, auto-progress, relecture avant écriture) ; `check-features.sh` (+ jinja) bloque un statut vide ; cas 14-15, E2E N/O, 27 cas directs, test status-enum étendu.
- J2 : équivalence prétendue avec `extract_scalar_awk` remplacée par la divergence exacte (fiche capacité § Décisions, trace de réutilisation ici).
- J3 : `updated` des trois fiches aligné sur la date des DONE (2026-09-23).

## 2026-09-23 — Travaux K1-K5 : revue adverse Codex n°7 (go avec réserves, cinq réserves)
- K1 : awk du patch d'`auto-progress.sh` borné au premier bloc `---` (E2E P) ; K2 : signature `cksum` prise avant toute lecture ; K3 : `check-features.sh` extrait `status` par la capacité (test `"act ive"`) ; K4 : « repli si vide » → « repli seulement si la clé est absente » ; K5 : § Réouverture renvoie à l'entrée `— DONE`.

## 2026-09-23 — Travaux L1-L3 : revue adverse Codex n°8 (blocked, trois constats)
- L1 : clé dupliquée ⇒ `!ambiguous` (helper), scellée dans les hooks, bloquante dans `check-features.sh` ; flush 16, E2E Q/R, 32 cas directs, test status-enum étendu. L2 : périmètre de la capacité aligné (trois consommateurs), `core/feature-mesh` → `depends_on` capacité, capacité sans dépendance (graphe acyclique). L3 : formulations « si vide / ne donne rien » éliminées.

## 2026-09-23 — Travaux M1-M3 : revue adverse Codex n°9 (blocked, trois constats)
- M1 : bloc `progress:` dupliqué compté (phase dans un seul bloc ⇒ `!ambiguous`), 34 cas directs, E2E S. M2 : `check-features.sh` extrait `progress.phase` par la capacité, ambiguïté bloquante (`status` et `phase`), cas de gate ajoutés. M3 : cas 14-16 du flush ré-indexent la fiche `active` (précondition `jq`) avant chaque mutation.

## 2026-09-23 — Travaux N1-N2 : revue adverse Codex n°10 (blocked, deux constats)
- N1 : `feature_frontmatter_key_state` (0 unique, 1 absente, 2 illisible/sans frontmatter, 3 dupliquée) remplace `has_key` ; repli index seulement en état 1, scellement en 2/3 dans les deux hooks (flush 17, E2E T) ; `check-features.sh` bloque une fiche sans frontmatter. N2 : sentinelle `!ambiguous` supprimée (collision avec une valeur utilisateur), l'état passe par le code retour ; motif `st=0; … || st=$?` sous `set -e`.

## 2026-09-23 — Travaux O1-O3 : revue adverse Codex n°11 (blocked, trois constats)
- O1 : graphie canonique exigée (`clé:` colonne 0 + espace, enfant à deux espaces) et frontmatter refermé exigé ; toute graphie équivalente non canonique ou frontmatter ouvert ⇒ état 2 (indéterminable, scellé) ; 41 cas directs, flush 18, E2E U, gate bloquante. O2 : table des états 0/1/2/3 unique dans la fiche capacité. O3 : anciennes références `has_key` retirées des sections courantes, relation capacité/cache corrigée dans `core/feature-index-cache`.

## 2026-09-23 — Travaux P1-P2 : revue adverse Codex n°12 (blocked, deux constats)
- P1 : `check-features.sh` bloque l'état 2 de `progress.phase` (et tout état inattendu), une phase vide devient un warning ; cas de gate `progress :`, `phase` à quatre espaces, `phase:` vide. P2 : détection sensible à la profondeur (clé racine colonne 0, enfant direct à l'indentation du bloc, homonymes plus profonds et blocs scalaires ignorés, tabulation non canonique) ; 46 cas directs.

## 2026-09-23 — Travaux Q1-Q3 : revue adverse Codex n°13 (blocked, un bloquant, un majeur, une incertitude)
- Q1 : intégrité du temporaire d'`auto-progress.sh` (rc `awk`, non-vacuité, même nombre de lignes) avant inspection et `mv`, E2E V (`awk` défaillant injecté). Q2 : Risques de la fiche capacité alignés (état 2 ⇒ aucun repli). Q3 : frontmatter exigé en ligne 1 (47 cas directs).
- Décision de clôture : treize passes adverses, chacune vérifiée et traitée ; dernière itération annoncée, revue finale en session, commit par index isolé.

## 2026-09-23 14:21 — DONE (re-clôture, retour status: done)

### Evidence
- Syntaxe : `bash -n` sur `_lib.sh`, `auto-worklog-flush.sh`, `auto-progress.sh`, `check-features.sh` et leurs jinja ✅
- Tests : `bash tests/unit/test-auto-worklog-flush.sh` ✅ (18 cas) ; `bash tests/unit/test-auto-progress-filter.sh` ✅ (45 cas) ; `bash tests/unit/test-feature-frontmatter-scalar.sh` ✅ (47 cas) ; `bash tests/unit/test-check-features-status-enum-strict.sh` ✅ ; `bash tests/unit/test-pre-commit-worklog-stage.sh` ✅ ; `bash tests/unit/test-stop-hook-idempotence.sh` ✅ (9 cas)
- Structure : `check-dogfood-drift.sh` ✅ ; `check-runtime-template-mirror.sh` (index isolé) ✅ ; `check-skills-parity.sh`, `check-ai-references.sh`, `check-shims.sh`, `check-features.sh --no-write` (capacités incluses) ✅ ; `check-feature-docs.sh --strict workflow/auto-worklog` ✅ ; `check-feature-freshness.sh --staged --strict` (index isolé) ✅ ; `tests/smoke-test.sh` ✅
- Revues adverses Codex (`adverse-review.sh --adverse=codex --staged`, index isolé) : n°1 `blocked` → D-H2/D-H3 ; n°2 → D-H4, F1-F5 ; n°3 → G1-G3 ; n°4 → H1-H4 ; n°5 → I1-I4 ; n°6 → J1-J3 ; n°7 `go avec réserves` → K1-K5 ; n°8 `blocked` → L1-L3 ; n°9 `blocked` → M1-M3 ; n°10 `blocked` → N1-N2 ; n°11 `blocked` → O1-O3 ; n°12 `blocked` → P1-P2 ; n°13 `blocked` → Q1-Q3 ; chaque constat vérifié contre le code par la session avant d'être endossé.
- Index git réel jamais utilisé (checkout partagé) ; commit par `GIT_INDEX_FILE` isolé, périmètre contrôlé par `check-commit-perimeter.sh`.

### Résumé livré
- Le flush ne journalise plus une fiche au worklog scellé ; statut lu dans la fiche (capacité `aic-shell/feature-frontmatter-scalar`), repli index seulement si la clé est absente, relecture avant écriture.
- Procédure de réouverture d'une fiche `done` écrite dans `feature-update.md`, exception `status` en Phase 2, renvoi depuis `feature-done.md`.
- Garde et source de vérité côté `auto-progress.sh` portées par `workflow/auto-progress-file-filter` ; `check-features.sh` rejette un statut vide.

### Commit suggéré
`feat(workflow): garde de scellement des worklogs done dans les hooks auto-worklog et auto-progress`

- 2026-12-16 — surface traversée : `auto-worklog-log.sh` lit l'entrée du hook par un seul `jq` et rattache au dépôt un chemin Windows (`C:\…`) ; `auto-worklog-flush.sh` ne reconstruit l'index en fin de tour que s'il est périmé. Détail et preuves : fiche `core/hooks-sans-sous-processus`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/auto-worklog-flush.sh`, `template/.ai/scripts/auto-worklog-flush.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
