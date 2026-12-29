---
id: features-for-path-ranking-and-matcher-correctness
scope: quality
title: Ranker features-for-path et corriger le matcher globstar bash 3.2
status: done
depends_on: []
touches:
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja
  - tests/unit/test-path-matches-touch.sh
  - tests/unit/test-matcher-multi-level.sh
  - tests/unit/test-features-for-path-relevance-ranking.sh
  - tests/unit/test-compiled-feature-matchers.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .claude/settings.json
  - tests/smoke-test.sh
product: {}
keywords:
  - bug overmatch avec un slash absorbé
  - trois politiques silent warn strict
  - hook PreToolUse jamais en mode strict
  - ligne N features omises en troncature
  - pénalité tracker sans intersection
  - configurer le top-K via AI_CONTEXT_FEATURES_TOP_K
  - hiérarchie exact fichier avant dossier avant glob
  - pattern cassé casse le build en CI
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: done
  step: "matcher compilé grand volume validé sans changement de sémantique"
  blockers: []
  resume_hint: "aucune action immédiate ; calibrer les seuils seulement après observation réelle du tracker"
  updated: 2026-09-08
type: feature
---

# Ranker features-for-path et corriger le matcher globstar bash 3.2

## Résumé

`features-for-path.sh` matche les paths contre les `touches:` des features sans aucun ranking : toutes les features qui matchent sont injectées en PreToolUse, peu importe la spécificité du glob. Et son matcher repose sur `enable_globstar` qui est silencieusement no-op sur bash 3.2 macOS — donc les patterns `src/**/*.ts` ou `foo-*/**` ne matchent pas correctement la machine de dev type.

Cette fiche couvre **les deux** : ranking par spécificité (top-K) ET correctness du matcher pour bash 3.2. L'acceptance bloque la livraison du ranking tant que le matcher n'est pas correct sur globs multi-niveaux — un ranking sur matcher buggé donne une fausse confiance.

## Objectif

Réduire le bruit du contexte injecté en PreToolUse Claude (et de tout consommateur CLI explicite, Codex inclus) en :

1. **Corrigeant** le matcher pour qu'un pattern `touches: src/**/*.ts` matche réellement `src/sub/file.ts` sous bash 3.2.
2. **Rankant** les features matchées par spécificité du glob, en bornant à top-K (3 par défaut).
3. **Bornant** le coût tokens et la pollution cross-feature de l'injection.
4. **Dé-rankant** les features que le tracker observe injectées plusieurs fois sans intersection avec les features réellement touchées.

## Périmètre

### Inclus

- Lecture détaillée du matcher actuel (`features-for-path.sh:116` et `_lib.sh:118-121`) pour cartographier les cas couverts/non couverts.
- Fix du matcher pour que `**` se comporte correctement multi-niveaux sous bash 3.2, ou borne explicite des patterns supportés avec erreur claire si pattern non supporté.
- Algorithme de ranking : longueur du préfixe non-glob, nombre de wildcards, ou combinaison.
- Top-K configurable via env var (`AI_CONTEXT_FEATURES_TOP_K`, défaut 3).
- Pénalité ranking best-effort via `.ai/.context-relevance.jsonl` : les features injectées au moins `AI_CONTEXT_RELEVANCE_RANK_MIN_INJECTED` fois sans intersection sur les `AI_CONTEXT_RELEVANCE_RANK_LAST` derniers summaries descendent derrière les matches équivalents non pénalisés.
- Tests reproductibles : pattern multi-niveaux ne se résout plus en faux positif/faux négatif ; ranking ordonne stablement.

### Hors périmètre

- Couverture du delta uncommitted (`quality/review-delta-uncommitted-coverage`).
- Mesure post-hoc de pertinence (`quality/context-relevance-tracker`).
- Filtre auto-progression (`workflow/auto-progress-file-filter`).
- Migration vers Python (Phase 3, hors scope tant qu'on n'a pas validé le besoin).

### Granularité / nommage

Cette fiche couvre un seul outil (`features-for-path.sh`) et son matcher (`_lib.sh`). Le ranking est inséparable du matcher correct ; les deux sont dans la même fiche pour éviter de séparer un livrable cohérent.

## Invariants

- Pack A reste lean : pas d'élargissement.
- Le script reste agent-agnostic (Bash, pas de dépendance hookée Claude).
- Comportement déterministe : sortie reproductible pour un même path, un même état du mesh et un même snapshot du tracker local.
- Pattern non supporté observable selon 3 politiques (cf. Contrats) : **silent compat** pour callers historiques explicitement opt-in, **warn stderr + exit 0** pour wrapper/hook best-effort (défaut), **error stderr + exit ≠ 0** en mode strict/check.
- Le signal tracker est un tie-break : il ne remplace pas la spécificité du matcher (`exact` > dossier > glob).

## Décisions

Tranchées post cross-check Codex 2026-05-07 (cross-check Phase 2 #2) :

### 1. Matcher : A2 regex path-aware

Conversion glob → regex Bash POSIX (compatible 3.2) **path-aware**, dans `path_matches_touch` ([_lib.sh:131](.ai/scripts/_lib.sh:131)) :

- `*` → `[^/]*` (n'absorbe pas `/`, fixe le bug overmatch `app/*/page.tsx` qui matchait `app/a/b/page.tsx`).
- `?` → `[^/]`.
- `**` → multi-segments, **uniquement comme segment complet** (entre `/` ou en début/fin).
- `**/` (et `/**` final) : zéro segment accepté.
- `[abc]` conservé tel quel si bien formé. Bracket mal formé → unsupported.
- Pattern entièrement ancré (`^pattern$`).
- A1 (extension branche spéciale par décomposition) **rejetée** par Codex : laisse le bug `*` qui matche `/` non corrigé.
- A3 (helper externe) rejetée : pas de dépendance ajoutée.

### 2. Whitelist patterns supportés (B2 élargie)

Supportés (déjà documentés/testés ailleurs) :

- exact file (`src/auth/login.ts`) ;
- dossier préfixe sans glob (`src/`) ;
- intra-segment : `*`, `?`, `[abc]` (ex : `src/*.ts`, `lib/[ab].js`) ;
- `prefix/**`, `glob-prefix/**` (ex : `aic-*/**`) ;
- `prefix/**/suffix`, `**/suffix`.

Unsupported (politique 3 niveaux) :

- `**` hors segment complet (ex : `foo**bar`, `foo/**bar`) ;
- bracket `[` mal formé ;
- formes chaînées non explicitement supportées (ex : 2+ `/**/` chaînés).

### 3. Ranking C3 + précisions Codex

- Scorer **par meilleur `touches:` matchant** (pas par feature abstraite).
- Hiérarchie : exact file > dossier non-glob > glob.
- Pour les globs : longueur du préfixe non-glob décroissante, puis nombre de wildcards croissant (`**` plus général que `*`).
- Tie-break stable par `scope/id` (ordre lexicographique) pour reproductibilité.
- Top-K = 3 par défaut, configurable via `AI_CONTEXT_FEATURES_TOP_K`.

### 4. Truncation D2 — sortie additionalContext

- Si N matches > K : top-K + ligne « N features omises » dans la **sortie principale** (additionalContext consommée par le hook).
- **Pas** en stderr. Stderr réservé aux warnings matcher/pattern unsupported.
- Top-K s'applique aux matches **directs** (`touches:`). Les `depends_on` ajoutés ensuite restent bornés par `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` / `_PER_DOC_CHARS`.

### 5. Tests E1 + extension de l'existant

- Nouveau `tests/unit/test-matcher-multi-level.sh` : acceptance bloquante.
- Étendre `tests/unit/test-path-matches-touch.sh` (existant) pour le no-overmatch.
- Brancher dans `tests/smoke-test.sh` si delivery gate doit le couvrir.

Cas test minimum :

- `src/**/*.ts` matche `src/foo.ts` ET `src/a/b/foo.ts` (zéro segment accepté).
- `app/*/page.tsx` matche `app/x/page.tsx` mais **NE matche PAS** `app/a/b/page.tsx`.
- `foo-*/**` matche profond.
- `**/x.ts` matche profond (`a/b/x.ts` ET `x.ts`).
- pattern unsupported observable en best-effort, fail en strict.
- ranking top-K stable + ligne « N omises ».

### 6. R2 — pénalité issue du tracker

`features-for-path.sh` lit best-effort les derniers summaries de `.ai/.context-relevance.jsonl` et attribue une pénalité aux features dont `injected >= AI_CONTEXT_RELEVANCE_RANK_MIN_INJECTED` et `intersection == 0`.

- Défaut : fenêtre `AI_CONTEXT_RELEVANCE_RANK_LAST=50`, seuil `AI_CONTEXT_RELEVANCE_RANK_MIN_INJECTED=3`.
- Désactivation : `AI_CONTEXT_RELEVANCE_RANKING=0` ou `AI_CONTEXT_RELEVANCE_DISABLED=1`.
- Position dans le tri : `tier desc`, `prefix_len desc`, `wildcards asc`, `penalty asc`, puis `scope/id`.
- Effet attendu : une feature souvent injectée sans intersection ne disparaît pas ; elle descend seulement derrière un match de même spécificité non pénalisé.

### Q1 résolu — policy unique

Variable interne unique `_FEATURES_MATCHING_POLICY=silent|warn|strict`. Pas 2 booléens conflictuels. Wrapper `features-for-path.sh` mappe `--strict` ou `AI_CONTEXT_FEATURES_STRICT=1` → `strict`. Hooks Claude → `warn`. Callers historiques → `silent`. Défaut `warn`.

### Q2 résolu — review-delta best-effort

`review-delta.sh` reste best-effort par défaut. Strict uniquement sur appel explicite. **Note ouverte** : si Niveau 4 (checks/CI strict) reste dans le contrat, il faut un caller strict réel (`check-features.sh` ou doctor) qui passe explicitement le flag — sinon le contrat est documentaire seulement.

### Bash 3.2

Critère P1 confirmé. La conversion regex POSIX A2 est compatible bash 3.2 (`[[ "$path" =~ ^pattern$ ]]` depuis bash 3.0).

## Comportement attendu

`bash .ai/scripts/features-for-path.sh <path>` doit :

1. Matcher le path contre tous les `touches:` des features actives, en respectant correctement `**` multi-niveaux.
2. Trier les features matchées par spécificité décroissante.
3. Renvoyer top-K features (3 par défaut), avec mention du nombre de features omises si troncature.
4. Sur pattern non supporté par le matcher : **best-effort par défaut** (warning stderr + exit 0). **Mode strict opt-in** (flag `--strict` ou env var `AI_CONTEXT_FEATURES_STRICT=1`) → erreur stderr + exit ≠ 0. Aucun `bash features-for-path.sh <path>` sans flag ne déclenche de fail hard.
5. Si le tracker local fournit un signal suffisant, départager les matches équivalents en faveur des features qui ont déjà eu une intersection injectée/touchée.

## Contrats

Le périmètre couvre **deux niveaux de code** (matcher + wrapper) consommés par **quatre familles de callers**. Chaque famille a son contrat propre.

### Niveau 1 — Matcher `_lib.sh::features_matching_path`

Fonction interne ([_lib.sh:130](.ai/scripts/_lib.sh:130)). Lit l'index, retourne les features dont un `touches:` direct couvre le path.

Le matcher **expose** les patterns non supportés (via stderr ou variable de sortie côté `_lib.sh`) et **n'impose pas** de politique exit. Trois politiques disponibles aux callers :

- **silent compat** : aucun message, no-match silencieux. Activé seulement si le caller le demande explicitement (variable `_FEATURES_MATCHING_SILENT=1`). Cible : compat ascendante avec callers historiques.
- **warn + exit 0** *(défaut)* : warning sur stderr listant le pattern cassé, fonction continue, code retour informatif. Le caller peut afficher le warning sans propager d'échec.
- **error + exit ≠ 0** : erreur sur stderr, le caller propage le code retour ≠ 0. Activé via `_FEATURES_MATCHING_STRICT=1` côté caller.

Justification : la fonction seule ne décide pas de la politique exit, c'est le wrapper/caller qui le fait. Mais elle doit **toujours** rendre l'info disponible (sauf en mode silent explicite), sinon un wrapper best-effort ne peut pas afficher de warning sans dupliquer la détection.

### Niveau 2 — Wrapper `features-for-path.sh`

Script CLI ([features-for-path.sh](.ai/scripts/features-for-path.sh)). Wrappe le matcher.

- Défaut : best-effort. `bash features-for-path.sh <path>` sans flag → warning stderr + exit 0 sur pattern cassé.
- Strict opt-in : flag `--strict` ou env var `AI_CONTEXT_FEATURES_STRICT=1` → erreur stderr + exit ≠ 0.
- Toujours exit ≠ 0 sur erreur catastrophique (jq absent, index corrompu, path manquant). Indépendant du mode.

### Niveau 3 — Hooks Claude (best-effort imposé)

Consommateurs : `.claude/settings.json` PreToolUse Write|Edit|MultiEdit ([settings.json:31](.claude/settings.json:31)), PostToolUse Write|Edit|MultiEdit via `auto-worklog-log.sh` ([auto-worklog-log.sh:36](.ai/scripts/auto-worklog-log.sh:36)).

- Mode forcé : best-effort. Le hook **ne doit jamais** passer `--strict` ni mettre `AI_CONTEXT_FEATURES_STRICT=1`.
- Justification : un pattern cassé dans une fiche feature ne doit JAMAIS bloquer une édition. Hook PreToolUse exit 2 bloque l'opération côté Claude SDK.

### Niveau 4 — Checks / CI / doctor (strict requis)

Consommateurs directs de `features_matching_path` ou de `features-for-path.sh` qui doivent fail-hard sur pattern cassé : `check-feature-freshness.sh` (pre-commit + CI), `pr-report.sh` (CI), `review-delta.sh` (sortie utilisateur, mais mérite strict pour traçabilité).

- Ces consommateurs passent explicitement `--strict` ou exportent `AI_CONTEXT_FEATURES_STRICT=1`.
- Un pattern cassé en CI doit casser le build pour forcer le fix avant merge.
- À discuter en phase implement : `review-delta.sh` reste-t-il en best-effort (compat utilisateur) ou bascule strict ?

### Sortie et compatibilité

- Sortie JSON ou markdown stable consommable par `aic.sh`, hooks Claude, et checks.
- Variables d'env : `AI_CONTEXT_FEATURES_TOP_K` (défaut 3), `AI_CONTEXT_FEATURES_STRICT` (défaut 0), `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` (existant), `AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS` (existant), `AI_CONTEXT_RELEVANCE_RANKING` (défaut 1), `AI_CONTEXT_RELEVANCE_RANK_LAST` (défaut 50), `AI_CONTEXT_RELEVANCE_RANK_MIN_INJECTED` (défaut 3).
- Compatibilité ascendante : aucune feature actuellement déclarée ne doit régresser. Rebuild de l'index puis comparaison avant/après sur 100 paths types pour détecter les régressions.

## Validation

- Test reproductible matcher : créer une fiche avec `touches: src/**/*.ts`, lancer le script sur `src/sub/file.ts`, vérifier que la fiche est matchée. Idem pour `foo-*/**`.
- Test ranking : créer 5 fiches dont les `touches:` matchent un même path à des spécificités différentes, vérifier que top-3 sont retournées dans l'ordre attendu.
- Test relevance ranking : créer deux matches équivalents, alimenter `.ai/.context-relevance.jsonl` avec 3 summaries où le premier est injecté sans intersection, vérifier que le second passe devant ; vérifier aussi seuil plus haut et opt-out.
- Test acceptance best-effort : créer une fiche avec un `touches:` non supporté, lancer `bash features-for-path.sh <path>` sans flag → le pattern non supporté **doit être observable** sur stderr (warning) **sans bloquer** l'exit (code 0). Idem si invoqué via le hook PreToolUse Claude : édition non bloquée, warning visible dans les logs.
- Test acceptance strict : même configuration, lancer avec `--strict` ou `AI_CONTEXT_FEATURES_STRICT=1` → erreur sur stderr + exit ≠ 0.
- `bash tests/smoke-test.sh` PASS après intégration.
- Mesure de bruit : lancer le hook PreToolUse sur 10 paths représentatifs avant/après, vérifier réduction du nombre de features injectées sans perte des features pertinentes.

## Risques

- Modifier le contrat de sortie peut casser le hook PreToolUse Claude. Tester avec `AI_CONTEXT_DEBUG=1` avant déploiement.
- Le ranking peut masquer une feature pertinente si la métrique de spécificité est mal calibrée. Avoir une boucle de validation post-hoc (cf. `quality/context-relevance-tracker`).
- Sur bash >=4 (Linux CI, macOS brewé), la branche `enable_globstar` reste active. Le fix doit rester compatible avec les deux modes.

## Cross-refs

- `quality/review-delta-uncommitted-coverage` : Phase 2 #1, ne dépend pas de cette fiche mais bénéficiera du matcher correct pour la portion « features impactées » du rapport.
- `quality/context-relevance-tracker` : Phase 2 #3, partenaire naturel pour calibrer le ranking via boucle de feedback.
- `workflow/intentional-skills` : ordre Phase 2 décidé après cross-check Claude/Codex (round 2).

## Historique / décisions

- 2026-11-17 : `sanitize_state_token` déplacée vers `_lib.sh` (reprise par le hook de rappel) ; ranking et matcher inchangés.
- 2026-09-08 : le matcher canonique peut compiler une fois ses motifs dans un
  plan lié à l'index pour les appels multi-chemins. La sémantique reste celle
  de `path_matches_touch` sous Bash 3.2, y compris exact avant validation,
  regex invalides silencieuses, chemins vides et politiques
  `silent`/`warn`/`strict`. La régression dédiée couvre 565 cas, dont un plan
  unique de 400 motifs qui exerce le volume observé.
- 2026-08-21 : couverture incidente du durcissement des identifiants de session. `features-for-path.sh` préfixe uniquement les tokens réservés `.` et `..` avant construction du dossier d'état ; le matcher et le ranking restent inchangés. Tests session-dedup et relevance-ranking PASS, puis smoke complet PASS.

- 2026-05-06 : création en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`. Bug bash 3.2 confirmé en local : `_lib.sh:82-84` (`enable_globstar()` no-op sur 3.2) + branche spéciale partielle `_lib.sh:118-121` (couvre `prefix/**` simple, pas multi-niveaux). Choix Option B : un seul livrable cohérent ranking+correctness, acceptance bloque livraison sur matcher correct.
- 2026-05-07 (post-review Codex) : **contrat dual exit code** ajouté. Le draft initial demandait « erreur claire + code retour ≠ 0 » sans distinguer les consommateurs. Risque pointé par Codex : `features-for-path.sh` est consommé par le hook PreToolUse Claude ([settings.json:31](.claude/settings.json:31)), et un exit ≠ 0 sur pattern cassé peut bloquer toute édition de l'agent. Fix : détection mode strict / mode hook (best-effort par défaut). Cible 5 consommateurs identifiés : `aic.sh`, `auto-worklog-log.sh`, `measure-context-size.sh`, hook PreToolUse, hook PostToolUse via `auto-worklog-log.sh`.
- 2026-07-02 : R2 exploite le tracker de pertinence comme tie-break de ranking. Les features injectées plusieurs fois sans intersection sont pénalisées après la spécificité du matcher, avec opt-out et seuils configurables.
- 2026-07-03 : clôture DONE après validation ciblée du ranking tracker, du matcher multi-niveau, du path matching, de la parité dogfood et du smoke déjà vert.
- 2026-10-17 (lot Q0, porteur `quality/review-evidence-gate`) : tests de cette fiche rendus sûrs — arrêt immédiat si le dossier temporaire ne peut pas être créé, aucune écriture dans le dossier courant ; comportement testé inchangé.
- 2026-10-17 (porteur `core/session-injection-dedup`) : déduplication des extraits injectés fondée sur le contenu ; classement et correspondance inchangés.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `features-for-path.sh` (+ jinja) : reconstruction d'index détachée et bornée à 1 s ; classement et appariement inchangés. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, relecture ciblée) : le hook n'utilise l'ancien index que s'il passe `feature_index_is_usable` (JSON conforme) ; sinon état « en cours de construction ». Logique de ce périmètre inchangée. Test : `test-hook-index-bounded-refresh.sh`.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `--with-docs` (CLI seulement) ajoute sous l'en-tête d'une fiche liée une ligne « règle appliquée » ou « changement de règle proposé » suivie du lien ; classement, appariement et rappel du hook inchangés.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, correction après relecture Codex de la pile v1.21) : toute la sortie du contexte injecté respecte `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` : introduction et note de troncature (retirées du budget au départ), en-tête de chaque fiche, lignes de règles de `--with-docs`, marqueur de troncature et rappel « fiche déjà injectée » (omis s'il ne tient plus) ; les règles qui ne tiennent pas sont remplacées par un marqueur « N règle(s) liée(s) non affichée(s) par budget ». Effet sur le rappel du hook : environ 210 octets de moins pour les extraits (introduction et note), et l'extrait d'une fiche en limite de budget raccourci de la taille de son en-tête. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec l'ancien script).
- 2026-12-01 (traversée par `core/feature-index-cache`, finalisation v1.27.0) : la fixture qui fabrique l'index à la main y inscrit désormais l'empreinte du contenu des fiches (`mesh_digest`, calculée par `feature_mesh_digest_from_witness`), comme un build réussi ; sans elle, l'index serait jugé périmé et reconstruit par un script absent de la fixture.
- 2026-12-27 (traversée par `core/hooks-sans-sous-processus`, grand maillage) : tri préalable des motifs sans joker dans le `jq` de `features_matching_path`, `_ranked` et `_shared_path` ; `path_matches_touch` reste seul juge des autres motifs, avertissements et classement inchangés (test de comparaison sur 19 motifs).
- 2026-12-29 (traversée par `core/hooks-sans-sous-processus`, réponse avant le journal) : le rappel répond, puis écrit le journal de pertinence en arrière-plan ; appariement et classement inchangés. `test-features-for-path-relevance-ranking.sh` attend la fin du journal avant de le lire.
- 2026-12-29 (traversée par `core/hooks-sans-sous-processus`, nettoyage sous Windows) : journal de pertinence coupé, aucun travail en arrière-plan ; appariement et classement inchangés.
