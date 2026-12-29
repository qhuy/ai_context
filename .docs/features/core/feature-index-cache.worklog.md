# Worklog — core/feature-index-cache

## 2026-10-06 — appel CLI partagé pour aic-dev

- `_lib.sh` factorise l'appel en lecture seule et la supervision bornée utilisés par la sonde directe et la revue adverse ; le cache d'index reste inchangé.
- Couverture portée par `workflow/aic-dev-skill` et les tests de sonde/revue.

## 2026-10-06 — fraîcheur de la bibliothèque shell partagée

- `_lib.sh` reçoit les lecteurs de candidats de revue par niveau pour `workflow/aic-dev-skill` ; le cache d'index des fiches reste inchangé.
- Validation portée par `test-debate-config.sh` et la suite unitaire complète.

## 2026-07-07 — fix P2 : couverture test insuffisante sur la troncature quote+# (N1)

- HANDOFF depuis workflow (second audit du delta N1 non commité) : le fix "fallback awk conserve les commentaires inline" (extract_scalar_awk/extract_list_awk) strippe `#...` sans respecter les guillemets — une valeur comme `"src/a #1.ts"` est tronquée à `src/a` sans erreur. Aucun test existant ne l'exerçait.
- Décision : documenter la limite plutôt que réécrire le strip en quote-aware (complexité/portabilité sed POSIX pour un cas sans occurrence réelle dans ce repo ; les champs réellement sensibles — id/scope/status/type — sont de toute façon validés par regex kebab-case/énum après extraction).
- Fix : commentaires ajoutés dans `.ai/scripts/build-feature-index.sh` (+ template) au-dessus des deux extracteurs, documentant explicitement la limite et son périmètre accepté (touches/touches_shared sans `#` dans ce repo).
- Test ajouté : `tests/unit/test-build-feature-index-fallback-frontmatter.sh` verrouille désormais ce comportement connu (fiche `quotehash`), pour qu'un futur changement soit délibéré et pas une régression silencieuse.
- Validation : `bash tests/unit/test-build-feature-index-fallback-frontmatter.sh` PASS ; `bash tests/unit/test-build-feature-index-robust.sh` PASS ; `diff .ai/scripts/build-feature-index.sh template/.ai/scripts/build-feature-index.sh.jinja` → aucun écart hors variables Jinja attendues ; `bash tests/smoke-test.sh` PASS.

## 2026-05-07 — freshness
- Impact direct : ajout de `collect_uncommitted_paths` dans `.ai/scripts/_lib.sh` (et template) pour exposer la liste des paths uncommitted via `git status --short --untracked-files=all`. Réutilisable au-delà de `review-delta.sh` (futurs callers checks/CI/aic).
- Aucun changement sur la sémantique de l'index ni sur les helpers de matching. `check-features` PASS.

## 2026-05-07 — freshness
- Impact direct : 3 nouvelles fonctions dans `.ai/scripts/_lib.sh` (et template) :
  `_glob_pattern_supported`, `_glob_to_regex`, `features_matching_path_ranked`,
  `_score_touch_pattern`. Refactor `path_matches_touch` (regex path-aware).
- Compat ascendante : `features_matching_path` à 3 colonnes inchangée.
- Validation : check-features PASS, 28 tests path-matches PASS, 21 tests multi-level PASS.

## 2026-05-07 — freshness
- Impact direct : nouveau helper `is_structural_feature_edit` ajouté dans `.ai/scripts/_lib.sh` (et template). Filtre metadata/noise pour distinguer édits structurels des édits documentaires (livraison Phase 2 #4).
- Aucun changement sur la sémantique de l'index ni sur les helpers de matching existants.
- Validation : 22 cas test-auto-progress-filter PASS.

## 2026-05-12 — impact partagé contrat lock index

- Fichiers/surfaces : `.ai/scripts/_lib.sh`, `template/.ai/scripts/_lib.sh.jinja`.
- Contexte : `quality/index-lock-contract` durcit le lock utilise par `build-feature-index.sh --write`.
- Impact : le cache JSON conserve un lock atomique `mkdir`, sans fallback concurrent apres timeout.
- Validation portée par `quality/index-lock-contract`.

## 2026-06-01 — impact pr-report : consommation index en une passe

- `pr-report.sh` (+ `.jinja`) conserve l'index temporaire read-only, mais extrait désormais les tables `touches` / `touches_shared` une seule fois avant l'analyse du diff.
- Objectif : éviter le coût `jq` répété par fichier sur les rapports larges, sans changer le format de `.ai/.feature-index.json`.

## 2026-06-01 — HANDOFF depuis quality : fast-path `src/`

- HANDOFF reçu depuis `quality/pr-report`.
- `pr-report.sh` conserve les tables préchargées depuis l'index feature, mais le fast-path sans glob normalise désormais le slash final (`src/`) comme le matcher canonique `_lib.sh`.
- Aucun changement du format `.ai/.feature-index.json`.

## 2026-06-01 — HANDOFF depuis quality : matcher no-glob rapide

- HANDOFF reçu depuis `quality/features-for-path-ranking-and-matcher-correctness` et `quality/pr-report`.
- Le cache/index n'est pas modifié ; seul le consommateur canonique `path_matches_touch` évite le coût de validation glob pour les `touches:` exacts ou dossiers.
- Aucun changement de format `.ai/.feature-index.json`.

## 2026-06-26 — fix robustesse build-feature-index (fiches YAML malformées)
- Symptôme (vécu en session) : une fiche au titre non quoté finissant par `:` → YAML invalide → `build-feature-index.sh` (chemin `yq`) plantait sous `set -e`, et la cascade cassait `features-for-path`, `pre-turn-reminder`, auto-worklog → deadlock d'édition (l'outil Edit déclenche le hook qui re-plante).
- Fix (+ jinja, parité conservée) : validation `yq -e -o=json` du frontmatter AVANT extraction (warn + `return 1` si illisible) + isolation par fiche dans la boucle de build. L'index reste valide et contient les fiches saines. Honore l'invariant déjà documenté de la fiche.
- Test : `tests/unit/test-build-feature-index-robust.sh` (smoke [0m]) — build exit 0, fiche malformée exclue + warning (yq), fiches valides présentes, JSON valide, gated sur yq v4.
- `check-features` vérifié : reste strict (signale la fiche + exit 1) sans cascade-crash → bonne division resilient (build-index) / strict (check-features).
- Validation : `bash -n`, build réel 53 features OK, dogfood-drift + smoke (voir commit).

## 2026-06-28 — fix fallback body-leak + flow-style (A1)
- `extract_scalar_awk` / `extract_list_awk` bornés au 1er bloc frontmatter (`---...---`) : fin du body-leak (le corps markdown ne peut plus injecter status/depends_on/touches). `extract_list_awk` gère aussi le flow-style `key: [a, b]`.
- Parité : même fix dans `template/.ai/scripts/build-feature-index.sh.jinja` (aucun hazard {% raw %}). drift ✅.
- Test : `tests/unit/test-build-feature-index-fallback-frontmatter.sh` (yq masqué). contract/fallback/robust toujours ✅.
- Fichiers : .ai/scripts/build-feature-index.sh, template/.ai/scripts/build-feature-index.sh.jinja, tests/unit/test-build-feature-index-fallback-frontmatter.sh

## 2026-06-29 — fix résiduel fallback body-leak : product / external_refs / progress
- Ferme le résiduel laissé par A1 (« à border — suivi ») : les awk inline `external_refs`, `product` (scalaires `type`…`next_decision_date`) et `progress` (`phase`/`step`/`resume_hint`/`updated`/`blockers`) scannaient encore le fichier ENTIER. Reproduit empiriquement sur la version HEAD pré-fix, fallback forcé (yq masqué) : un `product:`/`external_refs:`/`progress:` en colonne 0 dans le corps injectait `product.type=leaked-type`, `external_refs.ticket=LEAKED-123`, `progress.phase=leaked-phase`.
- Fix : même prélude `fence` que A1 (`/^---$/{fence++; next} fence!=1{next}`) ajouté en tête de chaque awk inline → extraction bornée au 1er bloc frontmatter. `extract_product_portfolio_scalar_awk` était déjà fence-aware (intact).
- Parité : fix identique dans `template/.ai/scripts/build-feature-index.sh.jinja` (aucun hazard {% raw %} — single-brace awk seulement). check-dogfood-drift ✅, smoke-test (copier copy + parité cache) ✅.
- Test : `tests/unit/test-build-feature-index-fallback-frontmatter.sh` étendu — fiche-piège `objleak` (frontmatter sans product/external_refs/progress, corps les imitant) → index doit donner `product=={}`, `external_refs=={}`, `progress.phase==""`, `progress.blockers==[]`. Assertion non-tautologique : échoue sur HEAD pré-fix.
- contract/fallback/robust/drift-extra toujours ✅. Le résiduel documenté dans la fiche est désormais clos (plus aucun champ fallback non borné).
- Fichiers : .ai/scripts/build-feature-index.sh, template/.ai/scripts/build-feature-index.sh.jinja, tests/unit/test-build-feature-index-fallback-frontmatter.sh

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `_lib.sh` et `pr-report.sh` consomment le nouveau provider VCS. Aucun changement du contrat d'index feature ; le fallback `_lib.sh` préserve les fixtures historiques.
- Validation portée par `core/vcs-provider-abstraction` : tests provider, review-delta, pr-report et freshness ciblés.

## 2026-07-03 — done
- Intent : clôture documentaire de `core/feature-index-cache`.
- Fichiers/surfaces : `.docs/features/core/feature-index-cache.md`, `.docs/features/core/feature-index-cache.worklog.md`.
- Décision : statut `done` ; le cache JSON déterministe, le fallback borné au frontmatter et les résiduels body-leak sont livrés et documentés.
- Doc Impact Decision : C — fiche feature et worklog mis à jour.
- Validation prévue : `check-feature-docs --strict core/feature-index-cache`, tests unitaires build-index ciblés, build d'index JSON, checks feature/freshness et gate ship avant commit.
- Next : aucune action immédiate ; rouvrir seulement si le contrat `.ai/.feature-index.json` ou `build-feature-index.sh` change.

## 2026-07-07 — audit 2026-07-07
- Surface directe touchée : `_lib.sh`, `build-feature-index.sh` et tests build-index via correctifs audit (matcher strict, fallback inline comment, robustesse id/scope).
- Décision : le contrat cache/index ne change pas ; les modifications restent compatibles avec le format `.ai/.feature-index.json`.
- Validation ciblée : `test-build-feature-index-fallback-frontmatter`, `test-build-feature-index-robust`, `check-features --no-write` à relancer dans la gate finale.

## 2026-07-16 — HANDOFF index Markdown progressifs
- Propriété directe conservée sur `_lib.sh` et `build-feature-index.sh` ; les consommateurs historiques de `_lib.sh` passent en `touches_shared:`.
- Impact vérifié : le cache JSON utilise le classificateur canonique et ignore les index/logs réservés ; son schéma et son format restent inchangés.
- Validation : 45 tests unitaires, smoke Copier et dogfood drift passent dans `core/feature-mesh-progressive-indexes`.

## 2026-07-24 — consolidation des forks yq/jq par fiche (pilotage P11, measure-first)

- **Mesure avant** : `time bash build-feature-index.sh` sur le mesh réel (65 fiches) = **~5s** ; `bash -x` compte **1024 forks `yq`** (~14-15/fiche : `feature_to_json` faisait 1 validation + 13 extractions de champ, chacune un `echo "$fm" | yq ...` séparé). 5 runs à la suite (simulant le chemin d'un commit `feat:` réel : PreToolUse ×2 + commit-msg ×2 + pre-commit ×1) = **~25s**. Contredit la mesure ZE SOLUTION antérieure sur `_lib.sh` (matching, pas ce parsing) — prémisses différentes, pas de contradiction réelle.
- **Fix** : 1 seul `yq` combine validation + les 14 champs en un objet JSON (`combined`). Les 8 scalaires sont ensuite lus via **1 seul** `jq` en sortie ligne-par-ligne (`while read`, Bash 3.2-safe). Les 6 blobs JSON imbriqués (`touches`, `product`, etc.) restent des forks `jq -c` séparés sur `$combined` déjà parsé (pas sur le YAML brut) — 8 forks/fiche au lieu de 14, choix délibéré pour ne pas toucher l'assemblage final partagé avec le chemin fallback (sans yq).
- **Piège rencontré et documenté dans le code** : un premier essai empaquetait les 8 scalaires en une seule ligne `@tsv` séparée par tabulations — cassé, car `bash read` avec `IFS=$'\t'` **collapse les tabulations consécutives** même quand IFS ne contient QUE tab (tab reste classé « IFS whitespace » par bash indépendamment du contenu d'IFS) : un champ vide (`step: ""`) décalait silencieusement tous les champs suivants (`step`↔`resume_hint`↔`updated`). Détecté par diff sémantique du JSON produit avant/après sur 3 fiches réelles (`codex-skills-install`, `migration-orchestrator`, `readme-positioning`) — jamais sur les tests unitaires existants, qui ne couvraient pas ce cas précis. Un second essai (délimiteur NUL réel embarqué dans le source du script) a fait classer le fichier comme « binary data » par `file`/`grep` — abandonné, reconstruit proprement via `sed`.
- **Mesure après** : ~1.85-1.9s/run (stable sur 3 runs), 5 runs à la suite = **~9.2s** (vs ~25s) — **~2.7x** sur le chemin de commit simulé.
- **Validation de non-régression** : diff sémantique JSON strict (hors `generated_at`) entre l'index produit avant/après sur les 65 fiches réelles = identique. 9 tests unitaires existants (contract/fallback/robust/schema-driven/yaml-strict/status-enum/cycle-detection/freshness) + le mesh réel via `check-features.sh --no-write` PASS. `check-dogfood-drift.sh` PASS (miroir template appliqué à l'identique).
- Aucun changement du contrat JSON produit, du fallback awk, ni du comportement de validation (fiche malformée toujours exclue avec warning).

## 2026-07-24 — couverture incidente (v1.0, B9 clés context.*)
- `_lib.sh` (+ miroir) : `visible_statuses_jq()` lit désormais `context.show_statuses` depuis `.ai/config.yml` (yq seul, défaut inchangé sans config). Aucun changement du cache d'index ni de son contrat — seule la liste de statuts passée en `--argjson` au filtrage jq est désormais configurable.

## 2026-07-24 — v1.0 / B7+B8 : fiche et politique de bump réconciliées avec le réel
- **B7** — 4 écarts fiche↔sortie corrigés, chacun vérifié avant écriture : `title` promis mais jamais émis (`jq keys` → 11 clés, pas de `title`) ; « tableau JSON » alors que la sortie est une enveloppe `{schema_version, project_id, generated_at, features[]}` ; invariant « byte-identique, pas de timestamp » faux dans ses deux moitiés (il Y A `generated_at`, et l'idempotence porte sur le fichier non réécrit — prouvé : 2 runs stdout diffèrent d'1s sur `generated_at`, 2 `--write` laissent le mtime stable) ; Contrats enrichi des types et nullabilités par clé, dont « aucune clé émise à null » (valeur vide typée, constaté sur les 67 fiches).
- **B8** — le commentaire et les 3 messages d'échec du snapshot test prescrivaient « bumper la version » pour TOUT changement de clés, contredisant la politique du builder (`build-feature-index.sh` : ajout compatible = pas de bump). Reformulés : le test force une décision consciente, l'issue dépend de la nature du changement (ajout compatible → MAJ snapshot sans bump / retrait-renommage-sémantique → MAJ snapshot + bump). Le commentaire source du builder énonce désormais les deux branches explicitement.
- Aucun changement de code émetteur : `schema_version` reste à 1, le jeu de clés est inchangé. Validation : snapshot test PASS, check-features PASS, dogfood-drift PASS.

## 2026-08-20 — impact core/feature-intent-retrieval

- Le parseur gagne deux extracteurs dédiés au texte libre, `extract_text_scalar_awk` et
  `extract_text_list_awk` : `extract_scalar_awk`/`extract_list_awk` strippent toutes les quotes,
  ce qui convient aux valeurs kebab-case mais détruisait les apostrophes d'un titre français
  (« Conditions d'exposition » → « dexposition »).
- `extract_list_awk` est scindé : `extract_list_awk_raw` fait le parsing, la variante historique
  applique le strip agressif. Les valeurs techniques (touches/touches_shared/depends_on) sont
  inchangées — `test-build-feature-index-fallback*.sh` et `-robust.sh` PASS sans modification.
- Le cache reste déterministe et idempotent : contrat PASS.

## 2026-08-20 — robustesse du champ keywords et contrat réconcilié

- Un `keywords: billet` bien formé en YAML produisait une chaîne dans l'index puis faisait échouer
  le consommateur jq globalement. L'indexeur normalise désormais la valeur en `[]` avec warning ;
  les items valides d'un tableau mixte sont conservés.
- Validation et normalisation sont projetées par le `jq` qui lit déjà les scalaires : l'ajout de
  `keywords` ne crée aucun fork par fiche sur le chemin optimisé le 2026-07-24.
- Le séparateur de cette lecture devient `0x1e` (non-blanc) : il conserve les champs vides sans le
  collapse de `IFS=tab` et accepte un titre multiligne sans décaler la projection suivante.
- La fiche canonique documente à nouveau `title` et ajoute `keywords`, devenus des champs réellement
  consommés par `features-search.sh`. L'entrée historique du 2026-07-24 reste conservée et marquée
  comme décision remplacée.
- Validation ciblée : `bash tests/unit/test-features-search.sh` PASS ; contrats index à relancer.

## 2026-08-21 — preuve complémentaire keywords (couverture directe)

- `build-feature-index.sh` reconnaît aussi le cas inline évident `keywords: [123]` dans son fallback
  sans `yq`, avertit et le normalise en `[]`; le chemin `yq` conserve son filtrage général des items.
- Aucun changement de schéma ni d'enveloppe JSON ; seule la défense locale d'une entrée invalide est
  étendue. Validation portée par `tests/unit/test-features-search.sh`.

## 2026-08-21 — réouverture : fraîcheur à projection identique

- Constat reproduit avant correction : après une édition du seul corps d'une fiche, les quatre
  consommateurs (`pre-turn-reminder`, `features-for-path`, `features-search`, `resume-features`)
  voient toujours la fiche plus récente que `.feature-index.json`. `write_index` retourne sans
  réécrire le JSON, donc chaque appel reparcourt ensuite tout le mesh.
- Décision de contrat : conserver l'invariant publié du JSON (mtime et `generated_at` stables si la
  projection ne change pas) et publier séparément `.ai/.feature-index.checked` après chaque scan
  `--write` réussi. Le témoin est vide, gitignoré, reconstructible et absent du mode stdout.
- Compatibilité : le helper commun utilise le témoin uniquement pour une référence nommée
  `.feature-index.json`; si le témoin manque, il retombe sur le JSON. Aucun format ni résultat des
  quatre consommateurs ne change.
- Validation prévue : smoke sur projet Copier généré, avec édition body-only, premier consommateur
  reconstruisant puis trois consommateurs successifs sans nouveau build ; vérification conjointe du
  mtime JSON, de `generated_at` et du mtime du témoin ; drift dogfood.

## 2026-08-21 — passage en review : témoin validé

- Runtime et miroir Copier publient `.ai/.feature-index.checked` après chaque scan `--write` réussi,
  sous le verrou existant. `_lib.sh` choisit ce témoin seulement pour `.feature-index.json`; les
  autres références de `feature_docs_newer_than` restent inchangées.
- `bash tests/unit/test-feature-markdown-indexes.sh`,
  `test-build-feature-index-contract.sh`, `test-resume-features-index-freshness.sh` et
  `test-features-search.sh` : PASS.
- `bash tests/smoke-test.sh` : PASS. L'étape `[9/28]` édite uniquement le corps d'une fiche :
  `features-for-path` avance le témoin une fois, puis `pre-turn-reminder`, `features-search` et
  `resume-features` ne le modifient plus ; le mtime JSON et `generated_at` restent stables.
- Dogfood : le témoin rejoint la liste des artefacts volatils ; le test drift exécuté dans le smoke
  passe. Risque résiduel inchangé : comme le mtime historique de l'index, le protocole suppose une
  horloge filesystem cohérente.
- Doc Impact Decision : C — contrat de fraîcheur ajouté à la fiche et handoffs consignés dans les
  worklogs dogfood/reprise.
- Next : inclure cette réouverture dans la quality gate finale avant de repasser la fiche en `done`.

## 2026-08-21 12:09 — DONE

### Evidence

- Build : `bash .ai/scripts/build-feature-index.sh --write` exercé dans le smoke complet ✅
- Tests : `bash tests/smoke-test.sh` ✅ ; tests index ciblés et dogfood drift ✅
- Gate : fraîcheur staged stricte, mesh, docs strictes et couverture 118/118 ✅

### Résumé livré

- Le témoin volatil `.ai/.feature-index.checked` mémorise chaque scan `--write` réussi.
- Les quatre consommateurs partagent le même choix de référence de fraîcheur.
- Le JSON conserve son mtime idempotent, son `generated_at` et son schéma existants.
- Runtime et miroir Copier restent alignés.

### Commit suggéré

`fix(core): éviter les reconstructions permanentes de l’index`

## 2026-08-21 — fixture fallback déterministe en CI

- Constat sur Ubuntu 24.04 (image GitHub Actions `20260816.277.1`) : la suite atteint désormais `test-build-feature-index-fallback-frontmatter.sh`, mais le cas `quotehash` conserve la valeur citée au lieu de reproduire la limite du fallback. L'image annonce `yq 4.53.3` préinstallé ; réduire le `PATH` à des chemins système ne garantissait donc plus l'absence de yq.
- Correction limitée au test : un shim `yq` volontairement non-v4 est préfixé au `PATH`. Le builder sélectionne ainsi réellement son parseur awk/sed, tout en continuant d'utiliser les outils système réels.
- Aucun changement du runtime, du JSON ou de la limite documentée. Validation : test ciblé local, puis suite Ubuntu de la PR.

## 2026-08-21 — HANDOFF quality/smoke-test : identité Git de la fixture d'upgrade

- `tests/smoke-test.sh`, partagé avec cette feature, configure désormais une identité Git locale
  dans le seul dépôt jetable de l'étape `[28c/28]`.
- Aucun scénario, invariant, format ni consommateur du cache d'index n'est modifié ; la propriété et
  la validation de ce correctif restent dans `quality/smoke-test`.

## 2026-08-25 — snapshot cohérent et détection du jeu de chemins

- Défauts reproduits sur v1.1.0 : suppression/renommage invisibles au seul mtime, témoin touché après
  scan et réutilisation possible de l'ancien index après échec d'un rebuild.
- Décision : conserver l'enveloppe publique inchangée. `.feature-index.checked` porte le tableau des
  chemins canoniques capturé avant lecture ; le builder compare chemins + `cksum` avant/après et
  recommence au plus trois fois avant d'échouer sans publier.
- Les quatre consommateurs interactifs passent par `feature_index_is_fresh` et refusent l'ancien
  index quand un rebuild requis échoue.
- Validation ciblée : `test-feature-index-freshness`, `test-build-feature-index-contract`,
  `test-features-search`, `test-resume-features-index-freshness` PASS.

## 2026-08-25 — HANDOFF depuis core/vcs-provider-abstraction

- `pr-report.sh` propage désormais l'échec du provider TFVC avant de charger les
  chemins dans son tableau. Le format, le rebuild et les matchers de l'index
  feature ne changent pas.
- Validation portée par `core/vcs-provider-abstraction` :
  `test-pr-report-glob-match` et E2E TFVC PASS.

## 2026-08-26 — checkpoint après mutation non canonique

- Fait : lorsque le mtime d'un scope est plus récent que `.feature-index.checked`, le lecteur copie
  d'abord le témoin, compare le manifeste canonique, refuse toute fiche plus récente que l'ancien
  témoin, puis revérifie dossiers et fiches contre la copie avant déplacement atomique.
- Vérifié : `tests/unit/test-feature-index-freshness.sh` ajoute `alpha.worklog.md`; la première
  recherche trace la comparaison du manifeste et la seconde ne la retrace pas. Les scénarios ajout,
  suppression, renommage, concurrence et rebuild en échec passent toujours.
- Vérifié sur les hashes finaux : fixture 71 fiches, trois lots de 50 appels directs à
  `feature_index_is_fresh` — séries v1.1.2 `2,14 / 2,48 / 2,27 s` après worklog, puis
  `0,26 / 0,21 / 0,22 s` sur le candidat ; médianes respectives `2,27 s` et `0,22 s`.
  Commande, provenance et sorties brutes : annexe du
  `feature-intent-retrieval.worklog.md` datée du 2026-08-26.
- Risque restant : si la création ou la publication du temporaire échoue, le verdict reste sûr mais
  l'optimisation est perdue et le manifeste sera recomparé.
- Next : aucune évolution de contrat ; valider le delta complet du candidat v1.1.3.

## 2026-09-01 — filet de sécurité contre les checkpoints abandonnés
- Signalé depuis un dépôt consommateur (bob-cadrage) : six résidus
  `.ai/.feature-index.checked.XXXXXX` accumulés en une session, tous identiques au témoin,
  polluant `git status` et exposés à un `git add -A` distrait — le motif n'étant couvert par
  aucun `.gitignore` (le témoin, lui, l'est par `.ai/.gitignore`).
- **Le chemin de fuite n'a pas été reproduit.** Six exécutions nominales de
  `features-search` + `pre-turn-reminder`, une mutation concurrente du mesh pendant le scan,
  un `SIGTERM` puis sept `SIGKILL` échelonnés dans la fenêtre `mktemp`→`mv` : zéro résidu.
  Relecture des 72 lignes de `feature_index_is_fresh` : toutes les branches de sortie font
  bien un `rm -f` ou un `mv`. Le correctif est donc un filet de sécurité assumé comme tel,
  pas la fermeture d'un chemin identifié — le libellé du commit et du CHANGELOG le dit.
- Correctif : avant de créer un checkpoint, balayage des résidus d'au moins une heure
  (`find … -name "$(basename "$checked_file").??????" -type f -mmin +60 -delete`).
  Un checkpoint vivant ne dure que le temps de deux scans, donc une session concurrente n'est
  jamais touchée.
- **Pas de `trap`** : la fonction est une bibliothèque sourcée par des scripts qui ont le leur ;
  un `trap EXIT` posé ici écraserait celui de l'appelant. C'est la raison du choix d'un balayage
  idempotent plutôt que d'un nettoyage à la sortie.
- Vérifié sur un cas jetable : témoin `.feature-index.checked`, temporaire frais et fichier
  voisin épargnés ; seul le résidu artificiellement vieilli supprimé.
- Vérifié aussi que v1.2.0 ne corrigeait pas déjà le sujet (`git diff v1.1.3..v1.2.0` vide sur
  ce fichier) — mettre à jour n'aurait rien réglé chez les consommateurs.
- Risque restant : le mécanisme réel de la fuite reste inconnu. Si elle se reproduit à un rythme
  supérieur à une heure entre deux exécutions, le balayage ne suffira pas et il faudra
  instrumenter.
- Next : release à couper pour que le correctif atteigne les projets ; en attendant, ils peuvent
  ajouter `.ai/.feature-index.checked.*` à leur `.gitignore`.

## 2026-09-07 — couverture incidente (core/feature-intent-retrieval)

- `tests/smoke-test.sh` vérifie le rendu de `docs-search.sh` et la préservation de `.ai/project/config.yml` lors d'un update Copier.
- Aucun changement du cache d'index ; `features-search.sh` conserve son rebuild strict et le test distingue désormais `[]` valide d'un échec technique.

## 2026-09-08 — HANDOFF quality : plan matcher lié à l'index

- Stop partage le même index temporaire entre freshness et orphelins et lie le
  plan compilé au chemin exact de cet index.
- Le format, `schema_version`, build, cache persistant et fraîcheur de l'index
  ne changent pas ; validation portée par la régression matcher v1.3.1.

## 2026-09-08 — HANDOFF du smoke v1.3.2

- La surface partagée `tests/smoke-test.sh` exécute aussi la régression sur longues fiches documentaires. Les assertions existantes concernant l'index et son cache restent dans la même suite.
- Le correctif du contrôle documentaire est porté par `core/feature-mesh` ; le smoke complet qualifie le candidat avant publication.

## 2026-09-11 — fix mineur : .gitignore ne couvrait pas les témoins suffixés

- Constat en session : des fichiers `.ai/.feature-index.checked.KnDRJs` / `.U9TDga`, débris d'un process d'arrière-plan tué en cours de route (mktemp non renommé faute d'avoir atteint le `mv` final de `write_index()`), faisaient échouer `check-dogfood-drift.sh` (« extra-runtime ») et `tests/unit/test-dogfood-drift-extra.sh` tant qu'ils traînaient dans l'arbre.
- Lecture de `build-feature-index.sh:442-446,546` : `witness_tmp=$(mktemp "${checked_file}.XXXXXX")` — nom temporaire du motif écriture-atomique-puis-renommage, jamais un nom de témoin voulu à long terme ; il ne fuit que sur interruption entre la création et le `mv "$witness_tmp" "$checked_file"`.
- Édit : `.ai/.gitignore` et `template/.ai/.gitignore` — `.feature-index.checked` (exact) devient `.feature-index.checked*` (wildcard), avec commentaire expliquant la provenance du suffixe. Byte-identiques vérifié par `diff`.
- Vérifié : `git check-ignore -v` confirme `.feature-index.checked` ET `.feature-index.checked.KnDRJs` tous deux ignorés. `check-shims.sh` PASS, `check-dogfood-drift.sh` PASS.
- Gap parallèle noté dans la fiche, non traité (hors périmètre de cette demande) : `.feature-index.json` a le même motif `mktemp "${index_file}.XXXXXX"` sans wildcard correspondant au `.gitignore`.
- État : delta prêt, en attente de gate complète (smoke test) et autorisation de commit `fix(core)`.

## 2026-09-17 — Capacités techniques

L’index inclut `capabilities: []` par défaut, en parsing yq et fallback. Le tableau des fiches est transmis à jq via stdin pour respecter la limite Windows des arguments, sans changer l’enveloppe ni schema_version=1. Voir workflow/utility-capability-reuse pour les preuves.

## 2026-09-17 — jq en mode binaire sous Git Bash

`_lib.sh` (et son miroir jinja) pose un wrapper `jq -b` quand `$OSTYPE` est
`msys*`/`cygwin*` : le jq natif Windows émettait des CRLF que les boucles
`read` des scripts prenaient pour du contenu. Aucun changement du format
d'index ni de `schema_version`. Détail et validation :
`quality/features-for-path-ranking-and-matcher-correctness` (worklog du jour).

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

`_lib.sh` gagne `features_vcs_tracked`, `_read_yaml_scalar`, `_file_sha256`, `feature_docs_on_disk` et `docs_changed_since_baseline` (mode « fiches hors VCS », opt-in). Aucun impact sur le cache d'index : les nouvelles fonctions n'écrivent rien et ne touchent pas `.ai/.feature-index.json`.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`_lib.sh` gagne `project_config_scalar` et `debate_max_turns` ; `tests/smoke-test.sh` ajoute `aic-dev` à la liste des skills, `dev` à celle des workflows et une assertion sur `aic.sh dev`. Aucun impact sur le cache d'index, sa fraîcheur ni son enveloppe. Détail : `workflow/aic-dev-skill`.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`_lib.sh` : `_read_yaml_list` généralise `_read_coverage_list` (qui y délègue, sortie identique) et `project_config_list` lit une liste de `.ai/project/config.yml` puis `.ai/config.yml`. `tests/smoke-test.sh` déclare `test-review-level.sh`. Le cache d'index n'est ni lu ni écrit par `review-level.sh` (index temporaire).

## 2026-10-04 — révision aic-dev : préconditions et non-régression (feature voisine)
- `workflow/aic-dev-skill` : `_lib.sh` (et miroir template) : `path_in_coverage_scope` lit ses défauts dans des constantes partagées avec `repo_code_presence` (valeurs identiques) ; index et cache inchangés (`test-check-feature-freshness.sh` vert).

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`tests/smoke-test.sh` : les 42 appels unitaires du prélude sont retirés (joués par la suite complète) ; les étapes `[8/28]`, `[9/28]` et `[9b/28]` du cache d'index sont inchangées.

## 2026-10-05 — aic-dev : ronde de correction dans la même discussion (feature voisine)
- `workflow/aic-dev-skill` : `_lib.sh` : ajout de `debate_max_iterations` (configuration d'aic-dev). Index et cache inchangés.

## 2026-10-05 — Complément A1 : lecture de la politique de fraîcheur

- HANDOFF depuis `quality/doc-freshness`, demandé avec réutilisation de `_lib.sh` :
  ajout de `freshness_shared_exact_policy`, construit sur `project_config_has`
  et `project_config_scalar`. Valeurs `primary` et `all`, défaut seulement si
  absente, valeur déclarée illisible en erreur explicite.
- Extension bornée du fichier partagé et de son miroir ; les fonctions de cache,
  de lecture du frontmatter et de détection du code ne sont pas modifiées.
- Validation : `test-freshness-shared-policy.sh` ; gate complète et sonde de
  co-propriété dans le rapport `quality/doc-freshness/a1-complement-validation.md`.

## 2026-11-01 — Réouverture ponctuelle puis clôture : hooks qui dépassent leur délai

Réouverture (fix, sans changement de contrat d'index) : le diagnostic `/doctor` de bob-cadrage
montrait des centaines de délais dépassés (`PreToolUse:Edit` 616, `UserPromptSubmit` 332, `PreToolUse:Write` 144,
`PreToolUse:Bash` 53 sur 30 jours).

- Cause prouvée (copie jetable de bob-cadrage, 296 fiches) : `build-feature-index.sh` met 6,7 s ;
  `features-for-path.sh` (délai 3 s) et `pre-turn-reminder.sh` (5 s) le lançaient en synchrone dès qu'une
  fiche était plus récente que le témoin. Hook tué à 3,01 s avant publication ⇒ index toujours périmé ⇒
  chaque hook suivant recommençait. Avec 12 hooks parallèles et un index périmé : tous à 9,8–10,4 s.
- Deuxième cause : `check-feature-freshness.sh` reconstruisait un index temporaire à CHAQUE appel même avec un
  cache frais : `check-commit-features.sh` à 6,5–6,8 s pour un délai de 5 s (même pour un `fix:`), `stop-sequence`
  à 10 s.
- Correctif : reconstruction détachée + marqueur par dépôt + attente bornée à 1 s ; réutilisation du cache frais
  dans les trois contrôles ; build 2× plus rapide ; balayage des temporaires d'index orphelins ;
  `.gitignore` en `.feature-index.json*`. Délais inchangés (aucune mesure ne justifie de les allonger).
- Mesures après (même copie) : `features-for-path` 0,20 s, `pre-turn` 0,08 s, `check-commit-features` 0,17 s,
  build 3,3 s ; index périmé : 1,85 s au lieu de « tué à 3 s » ; 12 hooks parallèles ≤ 2,3 s au lieu de ~10 s.
  Reste : fin de tour ≈ 3,3 s avec 98 fichiers modifiés (délai 20 s).
- Hypothèse non prouvée : le lien entre pics de délais et nombre de sessions parallèles ; l'origine exacte du
  fichier `.feature-index.json.Ku9tc9` (tué entre `mktemp` et `mv` — cohérent, non reproduit).

Clôture : `tests/unit/test-hook-index-bounded-refresh.sh` (échoue sur l'ancien code, passe sur le nouveau) ;
miroirs `template/` synchronisés (`dogfood-update.sh --apply`, `check-dogfood-drift.sh` vert).

Suite à la revue adverse Codex (verdict `blocked`, 5 constats, tous corrigés) :
- contrôles « lecture seule » : `feature_index_is_fresh … readonly` n'écrit plus rien (test : témoin inchangé, aucun temporaire) ;
- `features-for-path.sh` en ligne de commande : reconstruction synchrone comme avant, la reconstruction détachée est réservée au mode hook ;
- `mesh_snapshot` : échec de `cksum`/`xargs` ⇒ snapshot invalide, rien de publié (test avec faux `cksum`) ;
- recherche de réutilisation consignée dans la fiche (§ Décisions) ;
- nettoyage du test limité au marqueur de son propre dépôt.

Seconde revue Codex (`blocked`, 4 constats, corrigés) : index absent ⇒ (décision finale après aller-retour entre revues) reconstruction détachée aussi, avec un état explicite « en cours de construction » plutôt qu'une réponse vide ou un hook tué ;
`_detach_background` sans `setsid` ni perl ⇒ ne lance rien et garde l'ancien index (le repli `nohup` n'isolait pas du groupe) ;
sections contractuelles de la fiche réconciliées (hooks courts vs consommateurs interactifs) ; le test couvre maintenant
`pre-turn-reminder.sh` (index frais, périmé et absent) et `stop-doc-gate.sh` (cas lecture seule avec cache frais), sans `|| true`.

Troisième à cinquième passes de revue : attente bornée par sondes légères (marqueur du builder) + une seule vérification complète ;
test « index absent + build lent de 3 s » : le hook rend la main sous 2,5 s avec l'état explicite, le build détaché publie seul.

Sixième passe de revue : un cache non vide mais corrompu n'est plus jamais jugé frais (`jq -e` dans `feature_index_is_fresh`, test avec cache corrompu) ;
`AI_CONTEXT_INDEX_WAIT_DS` validé (entier, défaut 10, plafond 10) ; capacité déclarée dans la nouvelle fiche contrat `core/aic-shell-detached-index-refresh` ;
fiche `workflow/pre-turn-reminder` alignée sur le premier tour « en cours de construction ».

Reproductibilité des mesures (2026-11-01, copie jetable de `~/Documents/dev/bob-cadrage` faite à 00:21 — 296 fiches, 98 fichiers modifiés — dans le scratchpad de la session ; scripts « avant » = `git show HEAD:.ai/scripts/*`, scripts « après » = ceux de la branche) :
- build : `time bash .ai/scripts/build-feature-index.sh >/dev/null` (6,72 s avant, 3,29–3,35 s après) ;
- hooks au repos : chaque script lancé avec un JSON d'entrée minimal sur stdin (`{"session_id":..,"tool_name":"Edit","tool_input":{"file_path":"<fiche>"}}` pour `features-for-path.sh` ; `{"session_id":..,"prompt":"x"}` pour `pre-turn-reminder.sh --format=json` ; une commande `git commit -m "fix: x"` pour `check-commit-features.sh` ; `{"session_id":..}` pour `stop-sequence.sh`), chronométrés avec `perl -MTime::HiRes` ;
- hook tué : `touch` d'une fiche puis `echo <JSON> | perl -e 'alarm 3; exec @ARGV' bash .ai/scripts/features-for-path.sh` (rc 142 à 3,01 s avant ; 1,85 s rc 0 après) ;
- charge : 12 instances de `features-for-path.sh` lancées en parallèle après `touch` d'une fiche (~10 s chacune avant ; ≤ 2,3 s après) ;
- délais dépassés réels : comptes fournis par la session d'origine à partir des journaux Claude Code (30 jours), non re-mesurés ici ; machine très chargée pendant la fin des tests (charge système > 100), ce qui rend les chronométrages de cette période non comparables.
- Résidu connu (revue 7, non corrigé) : un marqueur de reconstruction plus vieux que 2 minutes est repris sans vérifier que son constructeur est mort ; un build durant plus de 2 minutes pourrait voir un second démarrer (aucune corruption : publication atomique sous verrou).

Relecture ciblée (huitième passe, delta des derniers correctifs) : verdict `blocked` sur un cache JSON valide mais hors schéma (ex. `touches` non tableau), qui faisait taire l'injection des fiches. Corrigé (commit `1628d03`) : `feature_index_is_usable` (`_lib.sh`) vérifie enveloppe et champs consommés (`id`, `scope`, `path` en chaîne, `touches` en tableau) ; utilisé par `feature_index_is_fresh` et par les deux hooks ; test « hors schéma » pour les deux hooks (état explicite sous 2,9 s puis republication).

Incident de manipulation (même commit) : ce worklog a été vidé par erreur par une commande ponctuelle de la session (`open(p,'w').write(open(p).read()…)` tronque le fichier avant la lecture), restauré ici depuis `1628d03~1`. Aucun script du modèle n'est en cause.

## 2026-11-06 — Préparation de la livraison : contre-mesure et journal des versions

- Contre-mesure indépendante sur un clone de `bob-cadrage` à son dernier commit (190 fiches, sans les fichiers non
  commités de la copie du 2026-11-01), scripts `main` contre scripts de la branche, copiés dans deux clones :
  - reconstruction `build-feature-index.sh --write` : 6,08 et 6,67 s avec `main`, 3,26 et 3,04 s avec la branche ;
  - contenu identique à la date de génération près : `jq -S` des deux `.feature-index.json`, sans `generated_at`, puis `cmp` ;
  - hook `features-for-path.sh` arrêté avec tout son groupe de processus à 3 s, après modification d'une fiche :
    avec `main`, trois appels tués sans sortie ; avec la branche, 1,31 s, 1,29 s puis 0,21 s, avec les fiches ;
  - `check-commit-features.sh` arrêté de même à 5 s, commit `fix:` avec du code couvert et sans fiche indexée :
    avec `main`, tué à 5,02 s sans verdict ; avec la branche, blocage attendu en 2,72 s ;
  - même mesure sur ce dépôt (88 fiches) : reconstruction 3,37 s avec `main`, 1,80 s avec la branche.
- `CHANGELOG.md` : entrée [Unreleased] « Corrigé ». Elle cite les mesures durables du 2026-11-01 (environ 300 fiches)
  et distingue les hooks interactifs (ancien index servi) des contrôles (index frais ou reconstruction exacte), après
  revue adverse croisée de Codex (go avec réserves, deux constats sur les notes de version, corrigés).
- Nouveau test `test-hook-index-bounded-refresh.sh` laissé en l'état : 97 s, car il attend une dizaine de fois une
  reconstruction simulée de 6 s. Le raccourcir réduirait la marge de ses seuils de durée, alors que la suite est déjà
  sensible à la charge de la machine. Coût signalé pour `quality/gate-rapide`.
- Seconde revue croisée de Codex : `blocked` sur l'entrée du journal des versions, qui promettait que les contrôles
  ne servent « jamais » un index périmé. Faux en cas d'échec de la reconstruction : `check-feature-freshness.sh` et
  `stop-doc-gate.sh` relisent alors l'index existant, repli déjà présent sur `main` et non introduit par la branche.
  Décision humaine du 2026-11-06 : corriger la phrase, garder ce repli. Le rendre strict relève de `quality/doc-freshness`.
- Passe suivante de Codex sur le même delta : `blocked`, car le refus du commit en cas d'échec de reconstruction ne vaut
  que pour `feat:` (`check-commit-features.sh:139`) ; les autres types passent par `check-feature-freshness.sh`, qui
  retombe sur l'index existant. Décision humaine du 2026-11-06 : l'entrée du journal des versions ne décrit plus le cas
  d'échec (« comportement inchangé »). Preuve `blocked` de ce delta non livré retirée ; suites pour
  `quality/doc-freshness` : repli sur l'index périmé, et phrase « exigent un index exact » de
  `core/aic-shell-detached-index-refresh` (lignes 59-61) à corriger.
- Dernière passe de Codex (delta `6e1012fc`, preuve `workflow/aic-dev-skill/review/2026-11-06-6e1012fc.md`) :
  `go avec réserves`, livrable. Réserves laissées en suite, sans nouvelle ronde : (1) fiche
  `core/aic-shell-detached-index-refresh`, ligne 61, à aligner sur les replis réels (refus pour `feat:`, repli sur
  l'index existant ailleurs) ; (2) sans `setsid` ni `perl`, aucune reconstruction détachée n'est lancée et l'ancien
  index reste servi : documenter cette dépendance ou la reconstruction manuelle.

## 2026-11-22 — couverture incidente (`workflow/pre-turn-reminder`)

`tests/unit/test-hook-index-bounded-refresh.sh`, cas 11 : `pt()` passe `AI_CONTEXT_REMINDER_SESSION_DEDUP=0`. Le cas appelle trois fois le rappel avec la même session et attend l'inventaire complet à chaque fois ; la dédup du rappel, désormais active par défaut, rendait la ligne courte dès le 2e appel (« ancien index attendu » en échec). Comportement de l'index inchangé.

## 2026-11-22 — fin de tour sous 1 s : lecture groupée de l'index (option A)

- Constat : la reconstruction lançait 546 programmes pour 89 fiches (un awk, un yq, deux jq, un basename, un dirname par fiche), 1,78 s ; c'était l'essentiel de la fin de tour avec index périmé.
- Changement : `build-feature-index.sh` lit tous les frontmatters en un passage (un awk qui s'arrête au 2e `---`, un yq en mode fichier rattaché par `filename`, deux jq), bash garde défauts, contrôles et avertissements ; `feature_to_json` reste le repli par fiche ou global. Liste de la photographie « avant » réutilisée pour la lecture ; témoin écrit par un seul jq ; `find_feature_docs` (`_lib.sh`) préfiltre journaux et index dans `find`. Après : 36 programmes, 0,375 s sur 86 fiches.
- Équivalence : tableau `features` (hors `generated_at`) et avertissements identiques à l'octet entre l'ancien script de main et le nouveau, et entre lecture groupée et `AI_CONTEXT_INDEX_BATCH=0`, sous bash 5 et bash 3.2 : maillage d'ai_context (86 fiches), copie en lecture seule du maillage de bob-cadrage (178 fiches), mesh piégé avec et sans yq. Test durable : `tests/unit/test-build-feature-index-batch.sh`.
- Mesure (`stop-sequence.sh` complet, 20 essais par cas, worktrees jetables commités pour que git ne voie aucun delta ; index périmé obtenu en datant une fiche dans le futur, date d'origine restaurée ensuite) :

| Maillage | Index | Avant (médiane / p95) | Après (médiane / p95) |
| --- | --- | --- | --- |
| ai_context, 86 fiches | à jour | 0,391 / 0,418 s | 0,390 / 0,407 s |
| ai_context, 86 fiches | périmé | 2,100 / 2,131 s | 0,648 / 0,663 s |
| copie bob-cadrage, 178 fiches | à jour | 0,337 / 0,346 s | 0,340 / 0,356 s |
| copie bob-cadrage, 178 fiches | périmé | 3,838 / 3,901 s | 0,785 / 0,796 s |

- Décision : option B (cache par fiche) non engagée, la cible « fin de tour < 1 s au 95e percentile » est tenue sur le maillage le plus lourd. Mesure intermédiaire utile : la lecture groupée seule laissait 1,13 s sur 178 fiches ; l'arrêt de l'awk au frontmatter (le corps des fiches de bob-cadrage est long) et la liste réutilisée ont fait passer sous la seconde.
- Piège de mesure : une copie de maillage non commitée fausse la fin de tour (le contrôle examine tout le delta git : 7,4 s même index à jour).
- Relecture croisée Codex (`review/2026-11-22-97c8c91e.md`) : go avec réserves, aucun défaut de code ; réserve = tests non rejouables dans son bac à sable. Rejoués ici : `UNIT_TESTS: ok total=102 passed=102 failed=0` ; `tests/smoke-test.sh` PASS (206 vérifications) une fois `AI_CONTEXT_DEBATE_COCKPIT` retirée de l'environnement. Avec la variable du poste, le cas « aic.sh dev ne déclare pas le cockpit non configuré » échoue : défaut d'isolement du smoke-test déjà présent sur main, hors de ce lot.

## 2026-11-22 — isolement du smoke-test (surface traversée)

- `tests/smoke-test.sh` : effacement des variables du cockpit AI Debate en tête ; aucun effet sur l'index. Référence : [quality/smoke-test](../quality/smoke-test.md) ; cette fiche n'évolue pas.

## 2026-11-26 — Réouverture ponctuelle : listes sous external_refs sans yq

- Origine : HANDOFF workflow → core de `workflow/knowledge-business-rule-links` (commit 0a6a68e1). Sans yq, le repli ne gardait que la valeur écrite sur la ligne de chaque clé de `external_refs` : une liste en bloc sortait absente, et `knowledge.sh` relisait lui-même les trois clés de liens.
- Réalisé : l'awk de `external_refs` émet scalaire, ouverture de liste et éléments ; jq assemble. Listes en bloc (toute indentation, lignes vides et commentaires admis) et en ligne deviennent des tableaux ; scalaires inchangés ; objet imbriqué toujours ignoré. Lecture dédiée retirée de `knowledge.sh`.
- Preuves : index sans yq du dépôt identique avant/après, et identique avec yq ; sur six fiches piégées, seuls subsistent les écarts antérieurs du repli (objet imbriqué, clé vide, nombre lu comme texte) ; nouveau cas `extrefs` qui échoue sur l'ancien code.

## 2026-11-26 — Clôture

- Clôture : tests ciblés verts (test-knowledge-source-contract, test-knowledge-workflow, test-knowledge-business-links, tests build-feature-index) ; check-dogfood-drift, check-features, check-feature-docs --strict, check-feature-freshness --worktree --strict OK ; shellcheck sans avertissement nouveau. Suite complète (check-baseline-regression) : 110/111, seul échec test-check-text-hygiene, causé par les chemins personnels des deux comptes rendus de relecture ajoutés par 0a6a68e1, fichiers non modifiés ici. Aucun commit.
- Suite relancée après intégration d'origin/main (eaaf069a, chemins personnels des comptes rendus corrigés par la feature workflow) : 111/111, `BASELINE: ok reason=suite-verte`.
- Relecture croisée Codex (passe 2) : une clé dont la valeur n'est qu'un commentaire (`knowledge_applies: # note`) perdait sa liste en bloc sans yq, cas que gérait la lecture dédiée retirée. Corrigé : valeur réduite à un commentaire = vide ; cas ajouté à la fiche piège `extrefs` (échoue sans la correction).
## 2026-11-26 — preset Python (surface traversée)

- `tests/smoke-test.sh` : rendu `back_tech=python` ajouté à l'étape des presets ; aucun changement de l'index de fiches. Référence : [core/tech-python-preset](../core/tech-python-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — preset Flutter (surface traversée)

- `tests/smoke-test.sh` : rendu `back_tech=go` et `front_tech=flutter` ajouté à l'étape des presets ; aucun changement de l'index de fiches. Référence : [core/tech-flutter-preset](../core/tech-flutter-preset.md) ; cette fiche n'évolue pas.

- 2026-12-16 — surface traversée : `_lib.sh` et `build-feature-index.sh` lancent moins de programmes (lecture des fiches par paquets bornés, contrôle rapide de fraîcheur à partir de Bash 5.1, témoin de reconstruction portant le numéro de processus du constructeur). Le contenu de l'index ne change pas. Détail et preuves : fiche `core/hooks-sans-sous-processus`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_lib.sh`, `.ai/scripts/build-feature-index.sh`, `template/.ai/scripts/_lib.sh.jinja`, `template/.ai/scripts/build-feature-index.sh.jinja`, `tests/smoke-test.sh`, `tests/unit/test-build-feature-index-batch.sh`, `tests/unit/test-build-feature-index-robust.sh`, `tests/unit/test-feature-index-freshness.sh`, `tests/unit/test-hook-index-bounded-refresh.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-20 — boucles qui écrivent (famille du correctif 0223ae66, périmètre core)

- Correction transversale, sans changement de sortie : treize boucles nourries par `< <(…)` lisent toute leur entrée dans un tableau avant d'écrire ; avec Bash 3.2, leur écriture pouvait être refusée quand leur processus enfant se terminait, et la ligne était perdue.
- Fichiers : `.ai/scripts/_lib.sh`, `_vcs.sh`, `_knowledge.sh`, `docs-baseline.sh`, `aic.sh`, `check-dogfood-drift.sh`, `check-ai-references.sh`, `check-shims.sh` et leurs miroirs (sauf `check-dogfood-drift.sh`, outillage source) ; nouveau test `tests/unit/test-loop-write-no-child.sh`.
- Chiffre de la trace du 2026-12-20 corrigé : `rg 'done < <\('` compte 99 lignes dans 37 scripts (et non 22) ; 13 de ces boucles écrivaient elles-mêmes vers la sortie standard.
- Preuves, sites et limites : rubrique Historique de la fiche (entrée « lot boucles qui écrivent »).

## 2026-12-26 — smoke-test.sh

- `tests/smoke-test.sh` rend ses projets avec les six modules (`core/noyau-et-modules`) ; les contrôles du cache ne changent pas.

## 2026-12-26 — surface traversée par `core/feature-mesh`

- `build-feature-index.sh` reconnaît yq v4 en l'essayant : le yq en Python en 4.x donnait un index vide, sans erreur. Détail et preuves : journal de `core/feature-mesh`, même date.

## 2026-12-27 — la lecture sans yq v4 garde les apostrophes des chemins

- Constat transmis par une autre relecture de la v3.0.2, reproduit : avec le yq écrit en Python, `check-features.sh --no-write`
  et `check-utility-capabilities.sh` refusaient `core/starter-dotnet-platform` et `core/starter-python-platform`
  (« implementation outside canonical root »).
- Cause prouvée : `extract_list_awk` supprimait toutes les apostrophes et tous les guillemets d'une valeur ;
  `{% if back_tech == 'dotnet' %}` devenait `{% if back_tech == dotnet %}`. Elle passe maintenant par `_sanitize_text_value_awk`, qui
  ne retire que ce qui entoure la valeur. Même fonction : `''` se lit `'`, et un commentaire après la quote fermante est retiré.
- La limite « `"src/a #1.ts"` tronqué » disparaît. Reste : en liste sur une ligne, une virgule ou un `]` entre guillemets coupe la valeur.
- Preuve : index de ce dépôt construit avec et sans yq v4 ; `touches`, `touches_shared` et `depends_on` identiques. Seul écart :
  deux champs `product` que cette lecture n'a jamais repris. Tests rouges sur l'ancien code : `test-check-features-yaml-strict.sh`,
  `test-build-feature-index-fallback-frontmatter.sh`, aussi passés avec Bash 3.2.

## 2026-12-27 — surface traversée par `quality/features-for-path-ranking-and-matcher-correctness`

- `_lib.sh` : message interne de Bash 5.3 ignoré pour un motif mal formé. L'index ne change pas.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-feature-frontmatter-scalar.sh`, `test-feature-index-freshness.sh`, `test-hook-index-bounded-refresh.sh`, `test-loop-write-no-child.sh`.

## 2026-12-28 — verrou par fichier (`quality/index-lock-contract`)

- Le verrou de l'index est un fichier créé par le shell ; contrat du cache inchangé.

## 2026-12-27 — essai réel signalé en fin de tour

- `_lib.sh` reçoit `content_tree`, `content_key` et `content_base_key`, déplacés de `stop-doc-gate.sh` pour servir aussi à `essai.sh`. L'index des fiches ne change pas.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `build-feature-index.sh` : le traitement par fiche (sans `yq`, ou repli) passe par `_aic_parallel_lines` ; une part interrompue arrête la construction, aucun index publié. Index identique avant et après sur 747 fiches indexées. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
