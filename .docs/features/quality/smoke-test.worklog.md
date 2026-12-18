# Worklog — quality/smoke-test


## 2026-04-24 14:10 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-04-24 18:27 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-04-28 11:23 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-04-28 12:04 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-05-04 — freshness
- Smoke-test étendu : vérifie la génération des skills Codex sous `.agents/skills/`.
- Validation associée : smoke-test complet PASS.
## 2026-05-05 — freshness
- Ajout d'un test `tests/unit/test-project-overlay.sh` et d'assertions smoke pour vérifier l'absence d'overlay par défaut et la présence de la section Project Overlay.
- Validation associée : `bash tests/smoke-test.sh` PASS.

## 2026-05-06 — update
- Étape [19/28] étendue pour vérifier `aic-document-feature` côté Claude/Codex et le workflow interne `document-feature`.
- Validation prévue : `bash tests/smoke-test.sh`.
## 2026-05-06 — freshness
- Intent : documenter les assertions smoke ajoutées pour `aic.sh` et l'absence de l'ancien wrapper rendu.
- Validation : `bash tests/smoke-test.sh` PASS.

## 2026-05-07 — freshness
- Impact indirect : ajout d'un nouveau test unit `tests/unit/test-review-delta-uncommitted.sh` autonome (livraison `quality/review-delta-uncommitted-coverage`). Aucun changement sur `tests/smoke-test.sh` ni sur la matrice smoke.
- Validation associée : smoke-test PASS et nouveau test unit PASS.

## 2026-05-06 23:57 — auto
- Fichiers modifiés :
  - tests/unit/test-review-delta-uncommitted.sh

## 2026-05-07 00:06 — auto
- Fichiers modifiés :
  - tests/unit/test-review-delta-uncommitted.sh

## 2026-05-07 — freshness
- Impact indirect : ajout d'un nouveau test unit `tests/unit/test-matcher-multi-level.sh` autonome (livraison Phase 2 #2). Extension de `test-path-matches-touch.sh` (8 cas no-overmatch ajoutés).
- Aucun changement sur `tests/smoke-test.sh` ni sur la matrice smoke.
- Validation associée : 49 cas test unit PASS, smoke-test PASS.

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
- Impact indirect : ajout d'un nouveau test unit autonome `tests/unit/test-context-relevance.sh` (livraison Phase 2 #3). Aucune modif sur la matrice smoke.

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - tests/unit/test-context-relevance.sh

## 2026-05-07 14:45 — auto
- Fichiers modifiés :
  - tests/unit/test-context-relevance.sh

## 2026-05-07 14:53 — auto
- Fichiers modifiés :
  - tests/unit/test-context-relevance.sh

## 2026-05-07 — freshness
- Impact indirect : nouveau test unit autonome `tests/unit/test-auto-progress-filter.sh` (livraison Phase 2 #4). Aucune modif sur `tests/smoke-test.sh`.

## 2026-05-07 17:33 — auto
- Fichiers modifiés :
  - tests/unit/test-auto-progress-filter.sh

## 2026-05-07 18:04 — auto
- Fichiers modifiés :
  - tests/unit/test-auto-progress-filter.sh

## 2026-05-07 — freshness
- Impact indirect : ajout d'un nouveau test unit autonome `tests/unit/test-stop-hook-idempotence.sh` (livraison Phase 2 #5). Aucune modif `tests/smoke-test.sh`.

## 2026-05-12 — impact partagé contrat lock index

- Fichiers/surfaces : `tests/smoke-test.sh`.
- Contexte : `quality/index-lock-contract` ajoute un cas `[9b/28]` prouvant qu'un timeout de lock n'execute pas la commande protegee.
- Impact : le smoke test couvre explicitement la regression du fallback sans verrou.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-12 — impact Q4 régressions ciblées

- Surfaces : `tests/smoke-test.sh`, `tests/unit/test-targeted-regressions.sh`.
- Impact : ajout d'une suite unitaire ciblee branchee dans le smoke pour isoler les regressions Q4 avant le parcours bout-en-bout.
- Validation : `bash tests/unit/test-targeted-regressions.sh` PASS ; `bash tests/smoke-test.sh` PASS.

## 2026-05-12 — agent-config unit dans smoke
- Impact direct : `tests/smoke-test.sh` lance désormais `tests/unit/test-check-agent-config.sh` en étape `[0h/28]`.
- Changement porté par `quality/agent-config-validation`.
- Validation : `tests/smoke-test.sh` PASS.

## 2026-06-01 — clones de tests en rsync (audit U1)

- Les tests unitaires joués en prélude du smoke ([0c]–[0g]) ne clonent plus via `cp -R .` (copiait `.git`) : passage à `rsync --exclude=.git`. Comportement asserté inchangé.
- Aucune modification de `tests/smoke-test.sh` lui-même.
- Validation : tests prélude relancés individuellement, PASS.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-dogfood-drift-extra.sh
  - tests/unit/test-project-overlay.sh
  - tests/unit/test-review-delta-shared.sh
  - tests/unit/test-targeted-regressions.sh

## 2026-06-01 — test unitaire pr-report JSON

- `tests/unit/test-review-delta-shared.sh` ajoute une assertion JSON pr-report ; le smoke couvre ce test via son prélude unitaire.
- Aucun changement du script smoke lui-même.

## 2026-06-01 22:26 — auto
- Fichiers modifiés :
  - tests/unit/test-pr-report-glob-match.sh

## 2026-06-19 14:09 — auto
- Fichiers modifiés :
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - tests/unit/test-project-overlay.sh

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh
  - tests/unit/test-dogfood-update-preserves-frames.sh

## 2026-06-19 — [28c] tolère le crash de cleanup Copier (py3.14)
- Symptôme : smoke rouge à [28c] — `copier update` sort non-zéro car Copier 9.14.3 + Python 3.14 crashe dans `_cleanup` (rmtree du clone temp `.git/objects`, OSError Directory not empty). L'update est pourtant appliqué.
- Fix : tolérer uniquement cette signature (« Updating to template version » + `_cleanup`/`Directory not empty`/`copier._vcs.clone`) ; tout autre échec reste bloquant. Assertions d'outcome inchangées (verdict réel).
- Vérif : signature confrontée à un log de crash réel (match ✅) ; smoke complet PASS ; CI non concernée (pas de copier, pas de smoke en CI).
- Origine : task_0a39c907, découvert pendant le fix dogfood-update.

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
  - tests/smoke-test.sh
  - tests/unit/test-build-feature-index-robust.sh

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- Surface partagée touchée (`tests/unit/**` ou `build-feature-index.sh.jinja`) via glob `touches:`. Aucun changement de comportement propre à cette feature. (Taxe de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — assertion schema_version relachee (C2c)
- L'etape index schema_version du smoke verifie desormais la presence+type (string) au lieu de pinner "1". Le pin de version vit dans test-build-feature-index-contract.sh.

## 2026-06-29 — branchement tests P0 audit hebdo
- Ajout des etapes unitaires `test-check-features-frontmatter-boundary.sh` et `test-check-commit-features-relevance.sh` en prelude du smoke.

## 2026-06-29 — branchement test YAML strict (finding #3)
- Ajout de l'étape `[0p]` : `test-check-features-yaml-strict.sh` (le gate `check-features` bloque une fiche au frontmatter YAML invalide). HANDOFF depuis `core/feature-mesh`.

## 2026-06-30 — couverture smoke aic-pilot
- Le smoke vérifie la présence du skill `aic-pilot`, du template `.docs/pilots/0000-template.md` et du bootstrap `pilot` dans `aic.sh --help`.
- Reclassification freshness `(a')` : `tests/smoke-test.sh` garde `quality/smoke-test` comme propriétaire exact unique ; les couvertures de régression ciblée passent en `touches_shared`.

## 2026-06-30 17:55 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-30 — étape [0q/28] : test schéma-driven des clés requises

- Nouvelle étape smoke `[0q/28]` : `bash tests/unit/test-schema-driven-required.sh`, à la suite des autres tests unitaires `check-features` (`[0p/28]` yaml-strict).
- Ferme le HANDOFF ouvert par `quality/feature-schema-validator` (P3, pilot `2026-06-30-ze-solution`) et `core/feature-mesh` : le test de la validation schéma-driven des clés requises est désormais dans le harnais CI, pas seulement en standalone.
- Denominator `/28` préservé (label lettré, comme les autres pré-étapes unitaires).

## 2026-07-02 — smoke R1 pre-turn lean

- Étape `[10/28]` mise à jour : le smoke vérifie que `pre-turn-reminder.sh` n'expose plus les reverse deps dans `UserPromptSubmit`.
- Compensation testée : `features-for-path.sh src/foo.ts --with-docs` doit injecter la fiche directe et sa fiche `depends_on`, ce qui couvre le report du contexte graphe vers le JIT.

## 2026-07-02 — validation smoke R1

- `tests/smoke-test.sh` PASS complet après remplacement du cas reverse deps par le cas lean reminder + JIT `depends_on`.

## 2026-07-02 — smoke R2 relevance ranking

- Ajout de l'étape `[0r/28]` : `test-features-for-path-relevance-ranking.sh`.
- Couverture : baseline sans log, dé-rank d'une feature injectée sans intersection, seuil insuffisant et opt-out `AI_CONTEXT_RELEVANCE_RANKING=0`.

## 2026-07-03 — étape [0s/28] : self-check benchmark dans le smoke

- Nouvelle étape smoke `[0s/28]` : `bash tests/bench/run-bench.sh --self-check`, à la suite des pré-étapes unitaires (`[0r/28]` ranking).
- Ferme le HANDOFF ouvert par `product/agent-efficacy-benchmark` (2026-07-01) : le plumbing du runner benchmark (validation tâches, parseur tokens, classification infra, gardes `rm -rf`, tie-break matrice) est désormais rejoué par le harnais anti-régression, sans invoquer d'agent ni écrire sous `docs/benchmarks/`.
- Denominator `/28` préservé (label lettré, comme les autres pré-étapes unitaires).

## 2026-07-03 — étape [0s/28] : lint Jinja raw, benchmark décalé

- Nouvelle étape smoke `[0s/28]` : `bash tests/unit/test-template-jinja-raw-braces.sh`, avant le self-check benchmark.
- Le self-check benchmark passe de `[0s/28]` à `[0t/28]`; le denominator `/28` reste inchangé car ces pré-étapes sont lettrées.
- HANDOFF reçu de `core/dogfood-runtime-sync` (A11) : empêcher une expansion Bash `${#...}` non protégée dans `template/**/*.jinja`, qui peut casser le rendu Copier via l'interprétation Jinja de `{#`.
- Validation : `tests/smoke-test.sh` PASS complet ; les nouvelles étapes `[0s/28]` et `[0t/28]` passent avant le scaffold principal.

## 2026-07-03 — étape [0h2/28] : check-shims agents dynamiques

- Nouvelle étape smoke `[0h2/28]` : `bash tests/unit/test-check-shims-dynamic-agents.sh`, après le test agent config.
- HANDOFF reçu de `core/agents-md-shim-canonical` : couvrir le contrat `.copier-answers.yml` → shims requis (`CLAUDE.md`, `GEMINI.md`, Copilot) et le cas négatif shim activé manquant.
- Denominator `/28` préservé (pré-étape lettrée).
- Validation : test ciblé PASS et `bash tests/smoke-test.sh` PASS complet.

## 2026-07-03 — étape [0h1/28] : AGENTS.md auto-suffisant

- Nouvelle étape smoke `[0h1/28]` : `bash tests/unit/test-agents-md-self-sufficient.sh`, juste avant le test agents dynamiques.
- HANDOFF reçu de `core/agents-md-native-collapse-path` : empêcher que `AGENTS.md` redevienne un simple pointeur sans hard rules inline.
- Denominator `/28` préservé (pré-étape lettrée).
- Validation : test ciblé PASS et `bash tests/smoke-test.sh` PASS complet.

## 2026-07-03 — étape [0h3/28] : support AGENTS.md natif par agent

- Nouvelle étape smoke `[0h3/28]` : `bash tests/unit/test-agent-native-context.sh`, juste après le test agents dynamiques.
- HANDOFF reçu de `core/agents-md-native-collapse-path` : couvrir le registre de kill criterion et le cas négatif `--require-confirmed claude` tant que le statut reste `pending`.
- Denominator `/28` préservé (pré-étape lettrée).
- Validation : test ciblé PASS et `bash tests/smoke-test.sh` PASS complet.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `tests/smoke-test.sh` lance le nouveau test unitaire provider VCS en pré-étape `[0s2/28]`. Denominator `/28` conservé.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-03 — done
- Intent : clôturer `quality/smoke-test` après les ajouts récents du prélude et une double validation complète.
- Fichiers/surfaces : `.docs/features/quality/smoke-test.md`, `.docs/features/quality/smoke-test.worklog.md`.
- Décision : statut `done` ; la fiche reste le filet end-to-end, à rouvrir seulement quand le script ou ses contrats changent.
- Validation : `bash tests/smoke-test.sh` PASS ; second `bash tests/smoke-test.sh` PASS (sortie réduite, verdict final PASS).
- Next : aucune action immédiate.

## 2026-07-06 — couverture incidente (workflow/codex-hooks-parity)
- `tests/smoke-test.sh` : ajout de l'étape [28d/28] hooks Codex natifs — .codex/ absent par défaut, hooks.json conforme (événements UserPromptSubmit/Stop, timeouts explicites, check-agent-config PASS sur scaffold), .codex/ exclu si codex hors agents.
- Validation portée par `workflow/codex-hooks-parity` ; smoke complet relancé au commit.

## 2026-07-06 12:03 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2)
- `tests/smoke-test.sh` : étape [28e/28] shim Copilot opt-out — absent par défaut avec check-shims PASS (registre natif), présent et validé avec enable_copilot_shim=true. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2 commit ③)
- `tests/smoke-test.sh` bloc [28b] cursor : protocol-reminder.mdc asserté ABSENT (retiré), cursor+minimal → `.cursor/` absent. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 15:08 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, fix post-review)
- `tests/smoke-test.sh` : étape [28f/28] anti dé-templatisation — le check-shims rendu doit porter le project_name du consommateur et suivre les scopes du profil (backend sans back.md → FAIL). Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 — couverture incidente (fix post-review, core/agents-md-shim-canonical)
- `[28e/28]` durci : `.copier-answers.yml` exigé dans le scaffold + preuve que le chemin registre s'exerce (message de skip copilot exigé) ; fuites temp corrigées ([28d]/[28e]). Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-07 — couverture incidente (workflow/intentional-skills, P3)
- Les 6 wrappers Codex procéduraux `aic-feature-{new,done,handoff,resume,update}` et `aic-quality-gate` (racine `.agents/skills/` + miroirs `template/.agents/skills/`) sont supprimés — surface skills réduite (chantier P3). Aucun canal externe ne les référençait ; zéro perte de capacité (`.ai/workflows/*` reste la source canonique). `copier.yml` (message après copy) et `tests/smoke-test.sh` (étape [19/28], assertion d'absence) alignés. Aucun changement du contrat propre de cette fiche.
- Validation portée par `workflow/intentional-skills`.

## 2026-07-07 09:41 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-07-07 — scénarios agents cursor-only et gemini-only (P5, commit ①)
- Intent : chantier P5 d'ANALYSE.md — vérifié par `rg` sur toutes les invocations `--data agents=` du smoke-test : aucun scénario `agents=["cursor"]` ni `agents=["gemini"]` sans claude n'existait, contrairement à la matrice claude+X déjà couverte.
- Fichiers/surfaces : `tests/smoke-test.sh`, étape [28g/28] — cursor seul (scope fullstack : AGENTS.md + .mdc scopés présents, tout le reste absent, check-shims PASS) et gemini seul (AGENTS.md + GEMINI.md présents, tout le reste absent, check-shims PASS).
- Validation : smoke complet au commit.

## 2026-07-07 10:53 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-07-07 — audit 2026-07-07
- Changement : smoke réel des hooks Git (`pre-commit`, `commit-msg`, `post-checkout`) ajouté, `migrate-features` vérifie l'idempotence, `audit-features` refuse un scope inconnu, le libellé [19/28] annonce 11 workflows réels, et le profil `.codex/hooks.json` reste couvert en [28d].
- Validation prévue : `bash -n tests/smoke-test.sh` puis smoke complet si le temps d'exécution le permet.

## 2026-07-16 — HANDOFF migration Copier okf-indexes
- Propriété directe de `tests/smoke-test.sh` conservée ; `core/vcs-provider-abstraction` devient consommateur partagé.
- Le scénario d'upgrade prouve non-mutation, warning vN, application explicite, second passage idempotent et rollback `git revert`.
- Validation : smoke complet PASS après remédiation de la revue Claude/Codex.

## 2026-07-24 — assertion GLOSSARY.md (pilotage P13)
- Nouvelle assertion `[2/28]` : `GLOSSARY.md` présent après scaffold par défaut et lié depuis `.ai/index.md` ou `README_AI_CONTEXT.md`. Smoke complet relancé, PASS.

## 2026-07-24 — assertion check-skills-parity (pilotage P8)
- Nouvelle assertion `[2/28]` : `check-skills-parity.sh` passe sur le scaffold par défaut (claude+codex). Smoke complet relancé, PASS.

## 2026-07-24 — assertion aic.sh init (pilotage P12)
- Nouvelle assertion `[2/28]` : `aic.sh init` active `core.hooksPath` au premier passage, puis confirme l'idempotence (« déjà configuré ») au second passage, avant le `rm -rf` du `.git` de test qui suit dans le script. Smoke complet relancé, PASS (log complet vérifié via grep, pas seulement le statut de sortie).

## 2026-07-24 — assertion migration native v0.14.0 (pilotage P9b)
- Étape `[28c/28]` étendue : la sortie de `copier update v0.11.0 → HEAD` est capturée dans une variable avant la suppression du log, puis vérifiée pour « migrations post-Copier » (preuve que l'entrée `_migrations` de `copier.yml` s'est bien déclenchée en franchissant la borne v0.14.0). Vérifie l'invocation, pas le verdict (ce scénario produit de vrais `.rej`, donc un plan bloqué — attendu, non bloquant grâce au `|| true` de la commande native).
- Une régression réelle a été détectée et corrigée en cours de route : l'ajout initial (non mirroré) de `.ai/scripts/aic-release.sh` faisait échouer `[0d/28] test-dogfood-drift-extra.sh`. Root cause + fix documentés dans `workflow/aic-release`.

## 2026-07-24 — assertion [28g/28] réécrite en négatif (v1.0, retrait gemini)
- L'étape scaffoldait `agents=["gemini"]` et exigeait un `GEMINI.md` — impossible désormais. Réécrite en assertion négative : Copier doit REFUSER `agents=[gemini]` (« Invalid choice ») et `template/GEMINI.md.jinja` doit être absent. Le volet « cursor seul » est conservé tel quel.
- Piège vérifié au passage : `copier copy <repo-git>` rend depuis HEAD, pas depuis le working tree — c'est pourquoi le smoke passe par une copie rsync (`$SRC`). Un test ad-hoc lancé directement sur `.` donne un verdict faux tant que le changement n'est pas committé.
- Smoke complet relancé : PASS (ligne de preuve vérifiée dans le log, pas seulement l'exit code).

## 2026-07-24 — étape [0q2/28] : type requis (v1.0)
- Nouveau test unitaire `tests/unit/test-check-features-type-required.sh` branché dans le prélude : 3 cas fonctionnels (absent / hors enum / valide), garde de non-doublon (1 seul ✗ pour une absence) et garde schéma (`type` dans `.required`).

## 2026-07-24 — fixtures alignées sur le contrat v1.0 (type requis)
- Le durcissement `type` a fait échouer l'assertion `[11/28]` (« check-features accepte depends_on: [] / touches: [] ») — non pas à cause du fixture visé, mais parce que 5 fiches de test créées plus tôt et **jamais supprimées** (`product/activation-test`, `core/base`, `back/sample`, `back/base`, `back/child`) persistaient dans le mesh du scaffold sans `type` et faisaient échouer le `check-features` global. Régression réelle du test, pas du code.
- Corrigé : `type: feature` ajouté à 26 fixtures heredoc. Exclusion volontaire de `legacy-migrate`, dont l'objet EST un frontmatter legacy incomplet (`status: in_progress`, sans depends_on/touches/type) pour exercer `migrate-features.sh` — vérifié après coup que son assertion de migration passe toujours.
- Effet secondaire positif : les fixtures qui testent un AUTRE défaut (`missing-deps`, `bogus`, `phase-typo`) échouent désormais pour ce seul défaut, plus par effet de bord d'un `type` manquant.
- Smoke complet PASS (exit 0, ligne `[0q2/28]` et assertion migrate-features vérifiées dans le log).

## 2026-07-28 15:51 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-07-24 — assertion d'aide réécrite (v1.0, classification CLI)
- L'ancienne assertion grepait l'en-tête « Commandes utilisateur : », supprimé par la restructuration en 4 niveaux — elle aurait échoué. Réécrite : exige les 4 en-têtes de niveau (`stable`, `stable-maintenance`, `deprecated`, `interne`) et vérifie le classement de 2 routes témoins par section (`init` en stable, `knowledge` en deprecated) plutôt qu'une simple présence de chaîne.
- La boucle existante sur les routes attendues et la garde anti-réintroduction des anciens noms publics sont conservées telles quelles. Smoke complet PASS.

## 2026-07-24 — étape [0q3/28] : clés context.* de config.yml (v1.0, B9)
- Nouveau test unitaire `tests/unit/test-context-config-keys.sh` branché dans le prélude : 7 assertions sur la précédence env var > config > défaut pour `context.show_statuses` et `context.default_focus`, dont la garde « liste vide ne masque pas tout le mesh ».

## 2026-07-24 — étape [0s2b/28] : E2E TFVC (v1.0, B4)
- Nouveau test `tests/unit/test-tfvc-e2e.sh` branché dans le prélude : scaffold Copier `vcs_provider=tfvc` réel + faux `tf`, 5 assertions dont la chaîne d'enforcement complète (freshness strict bloquant puis passant). Ce test a trouvé un fail-open réel du gate de fraîcheur en TFVC (détail dans `core/vcs-provider-abstraction`).

## 2026-07-28 17:57 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-07-24 — étape [0s2c/28] : upgrade v0.14.0 -> candidate v1.0 (B10)
- Nouveau `tests/unit/test-upgrade-v014-to-v1.sh` branché dans le prélude : 2 scénarios (défaut git, réponse `gemini` legacy) vérifiant réponse `agents` conservée, fichier user préservé, zéro `.rej`, surfaces v1.0 livrées, aide classifiée présente et `check-shims` PASS après update.
- Vérifié discriminant : en retirant `gemini` des `choices`, le test échoue en nommant la réinitialisation (`cursor,gemini` -> `claude,codex`).
- `test-check-shims-dynamic-agents.sh` corrigé au passage (il verrouillait l'ancien contrat « GEMINI.md manquant => échec »).

## 2026-07-24 — étape [0q4/28] : manifeste de surface (v1.0, C12)
- `tests/unit/test-surface-manifest.sh` branché dans le prélude : snapshot des 8 éléments du contrat public gelé, plus 2 invariants (aucune migration native en `--apply`, aucune route de dispatch absente de l'aide).
- Vérifié discriminant sur 4 dérives réelles avant intégration (valeur de choix ajoutée, migration passée en écriture, champ requis retiré, route stable renommée).

## 2026-08-07 — HANDOFF restitution : assertions output style et libellé hooks
- Intent : rendre explicite dans le smoke la présence et l'activation de l'output style, puis corriger le libellé resté sur l'ancien opt-in Codex.
- Fichiers/surfaces : `tests/smoke-test.sh`, `tests/unit/test-check-shims-dynamic-agents.sh`, `tests/unit/test-dogfood-drift-extra.sh`.
- Décision : l'étape [2/28] exige le fichier `aic-restitution.md` et `outputStyle: AIC Restitution`; la parité de bloc reste centralisée dans `check-shims`.
- Validation : syntaxe Bash, test dynamique et smoke complet PASS.
- Next : aucune action quality immédiate.

## 2026-08-20 — impact core/feature-intent-retrieval

- Trois assertions d'inventaire réalignées sur le nouveau format du reminder : `legacy(done)`,
  `api(active)`, `ui(active)` et `unrelated(active)` deviennent `<id> (<status>)` en `grep -qE`.
- Le changement de format vient de l'affichage du titre par feature ; le smoke-test reste PASS.

## 2026-08-20 — HANDOFF workflow/resume-index-freshness

- Ajout de l'étape `[0c2/28]`, qui exécute `tests/unit/test-resume-features-index-freshness.sh` avant les scénarios end-to-end.
- La régression reproduit un cache présent en phase `implement` et une fiche plus récente en phase `review`; elle exige que la reprise et le cache reconstruit exposent `review`.
- Aucun changement de la numérotation globale, du scaffold Copier ni des 28 assertions end-to-end.
- Validation portée par `workflow/resume-index-freshness` puis par le smoke complet.

## 2026-08-21 — dépôt d'upgrade autonome en CI

- Constat reproduit sur le runner Ubuntu de la PR : l'étape `[28c/28]` initialise puis committe un
  scaffold jetable sans définir d'identité Git locale ; sur un runner vierge, `git commit` échoue
  avec `Author identity unknown` avant d'exercer `copier update`.
- Correction : le dépôt jetable reçoit `user.name` et `user.email` dans sa configuration locale
  avant le commit. Aucune configuration globale ni aucun dépôt utilisateur ne sont modifiés.
- Validation : `bash -n tests/smoke-test.sh`, `shellcheck -S error tests/smoke-test.sh` et
  `bash tests/smoke-test.sh` passent ; l'étape `[28c/28]` atteint et valide l'update Copier.

## 2026-08-25 — HANDOFF rappel compact big-mesh

- Le bonus big-mesh ne vérifie plus que le focus est plus court qu'un inventaire global désormais
  plafonné. Il exige à la place : rappel sans focus ≤ 5 000 caractères et sans titres ; titres
  présents avec focus explicite.
- La preuve finale reste le smoke complet après synchronisation runtime/template.

## 2026-09-07 — HANDOFF depuis core/feature-intent-retrieval

- Le smoke inclut les tests du repli lexical et des consignes, vérifie que `docs-search.sh` est rendu et qu'une recherche complète vide reste identifiable.
- Le scénario d'update Copier conserve aussi le contenu de `.ai/project/config.yml` et ses racines documentaires locales.
- Validation finale à consigner après exécution du smoke complet.

## 2026-09-07 — validation du HANDOFF retrieval

- `bash tests/smoke-test.sh` : PASS après ajout de l'exclusion mainteneur `.claude/worktrees/` dans `.gitignore`.
- Cause du premier échec : cette exclusion vivait seulement dans `.git/info/exclude`; le clone temporaire Copier interprétait alors le worktree imbriqué comme un sous-module sans URL.
- Le smoke valide le nouveau script rendu, les tests de retrieval et l'update Copier avec config projet préservée.
- Rerun final après filtrage du frontmatter des fiches canoniques : PASS ; le scénario « terme uniquement dans le corps d'une fiche done » porte sur le moteur final.

## 2026-09-08 — régression matcher compilé

- Ajout de l'étape `[0a2/28]` après `test-path-matches-touch.sh`.
- La suite ciblée couvre 565 cas, dont un plan unique de 400 motifs sous Bash
  3.2, avant les scénarios Copier end-to-end.
- Validation finale : portée par le smoke complet de la release v1.3.1.

## 2026-09-08 — HANDOFF de régression sur longues fiches

- Le smoke exécute désormais `test-feature-docs-placeholder-heuristic.sh`, incluant les sections longues valides et la détection d'un vrai placeholder avant un long historique.
- Le contrôle documentaire et son miroir sont corrigés dans `core/feature-mesh` ; ce scope assure uniquement leur qualification durable dans le smoke.
- La suite complète et les huit profils Copier sont exécutés sur le candidat v1.3.2 avant publication.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `tests/smoke-test.sh`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`tests/smoke-test.sh` : `aic-dev` ajouté à la liste des skills publics (étape 19) et `dev` à celle des workflows internes (12 au lieu de 11) ; nouvelle assertion sur `aic.sh dev` (rapport `## AIC Dev`, cockpit déclaré non configuré dans un scaffold neuf). Aucun changement de logique de l'étape.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`tests/smoke-test.sh` : appelle `tests/unit/test-review-level.sh` (section plancher qualité) et vérifie la présence de `review-level.sh` dans le scaffold (`quality/review-depth-by-risk`).

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

Les 42 appels `tests/unit/*.sh` du prélude (étapes `[0a/28]` à `[0s4/28]`) sont retirés : la suite complète les joue (`check-baseline-regression.sh` en local, CI `template-smoke-test` avant le smoke, `aic-release.sh`). Smoke mesuré à 310 s avant, 60 s après. Décision ajoutée dans la fiche.

## 2026-11-22 — isolement des variables du cockpit

`tests/smoke-test.sh` efface en tête `AI_CONTEXT_DEBATE_COCKPIT`, `AI_CONTEXT_DEBATE_CODEX_ARGS` et `AI_CONTEXT_DEBATE_CLAUDE_ARGS`. Constat : avec `AI_CONTEXT_DEBATE_COCKPIT` définie sur le poste (`~/.zshenv`), la variable primait sur la configuration du scaffold généré, et le cas « aic.sh dev ne déclare pas le cockpit non configuré dans un scaffold neuf » échouait. Après correction, avec la variable toujours définie sur le poste : `smoke-test PASS`, 206 vérifications. Même convention que `test-debate-config.sh`, `test-aic-dev-probe.sh` et `test-aic-dev-debate-loop.sh`.
- Relecture croisée Codex (`review/2026-11-22-5f355b99.md`) : go avec réserves, aucun défaut ; réserve = smoke-test non rejouable dans son bac à sable, rejoué ici (PASS, 206 vérifications, variable du poste définie).

## 2026-11-25 — presets techniques par scope (surface traversée)

- `tests/smoke-test.sh`, étape 28 : rendu `back_tech=go` + `front_tech=expo` ajouté ; les trois rendus `tech_profile` restent tels quels et prouvent la compatibilité. La matrice complète et l'update vivent dans `tests/unit/test-tech-stack-presets.sh`. Référence : [core/tech-stack-presets](../core/tech-stack-presets.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/smoke-test.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
