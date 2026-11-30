---
id: auto-progress-file-filter
scope: workflow
title: Filtrer la transition spec→implement par type de fichier édité
status: done
depends_on:
  - core/aic-shell-frontmatter-scalar
touches:
  - .ai/scripts/auto-progress.sh
  - template/.ai/scripts/auto-progress.sh.jinja
  - tests/unit/test-auto-progress-filter.sh
  - .ai/scripts/aic-undo.sh
  - template/.ai/scripts/aic-undo.sh.jinja
  - tests/unit/test-aic-undo-frontmatter-bound.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/features-for-path.sh
  - .claude/settings.json
  - tests/smoke-test.sh
product: {}
keywords:
  - bump intempestif de phase
  - édition d'un readme ou d'un test
  - helper is_structural_feature_edit
  - bruit de session ignoré
  - touches_shared ne compte pas
  - signal de reprise fiable
  - trace de debug activable
  - documentation seule fait passer en implement
  - docs_root docs au lieu de .docs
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
  step: "dossier des fiches lu depuis docs_root + documentation sous docs_root exclue de la transition (is_implementation_edit, opt-out docs_count_as_edit) ; 61 cas tests PASS ; livré en v1.14.0 (PR #19)"
  blockers: []
  resume_hint: "aucune action immédiate"
  updated: 2026-10-15
type: feature
---

# Filtrer la transition spec→implement par type de fichier édité

## Résumé

Aujourd'hui, le hook Stop côté Claude bumpe `progress.phase` de `spec` à `implement` dès qu'un fichier est édité dans le tour, peu importe le fichier. Éditer un README, un test, un commentaire ou une fiche feature suffit à faire passer la feature en `implement`. Conséquence : `progress.phase` perd son pouvoir de signal pour `aic-status` et la reprise.

Cette fiche couvre le filtrage de la transition : ne bumper la phase que si le fichier édité correspond réellement à une implémentation (matche un `touches:` direct de la feature, pas `touches_shared:`, et n'est pas un fichier de métadonnées ou de bruit de session).

## Objectif

Restaurer la sémantique de `progress.phase` comme signal vrai de l'avancement implémentation. `phase: implement` doit indiquer qu'on a vraiment commencé à coder le livrable, pas qu'on a juste touché un fichier dans le périmètre élargi.

## Périmètre

### Inclus

- Lire le code actuel de `auto-progress.sh` et identifier où la décision de bump se prend.
- Définir le critère « édit structurel » : fichier matche `touches:` direct (pas `touches_shared:`) ET ne fait pas partie des exclusions de bruit (`<docs_root>/features/**` et `.docs/features/**`, `*.worklog.md`, `.lock`, fichiers cachés `.ai/.*`). Les fichiers de test et les `.md` hors fiches feature restent structurels si la feature les possède en `touches:` ; depuis 2026-10-15, ceux placés sous `docs_root` ne déclenchent plus la transition (`is_implementation_edit`, opt-out `docs_count_as_edit`).
- Implémenter le filtre dans `auto-progress.sh` : si zéro fichier édité ne passe le filtre, no-op sur la transition spec→implement.
- Tests reproductibles : édit `.md` seul → no bump ; édit fichier dans `touches_shared` seul → no bump ; édit fichier dans `touches:` direct → bump.
- Documentation du filtre dans le workflow associé (`.ai/workflows/feature-update.md` ou nouvelle section).

### Hors périmètre

- Idempotence du Stop hook sur tours purement conversationnels (`workflow/stop-hook-idempotence`, Phase 2 #5).
- Couverture du delta uncommitted (`quality/review-delta-uncommitted-coverage`).
- Ranking et matcher correct (`quality/features-for-path-ranking-and-matcher-correctness`) — mais le filtre dépend du matcher correct pour identifier `touches:` direct vs `touches_shared:`.
- Transitions implement→review et review→done (restent manuelles via `/aic`).

### Granularité / nommage

Cette fiche couvre **uniquement** la transition `spec→implement` du hook Stop. Les autres transitions auto-progressives (s'il y en a) ne sont pas dans le scope.

## Invariants

- Le filtre reste agent-agnostic : `auto-progress.sh` est un script Bash invoqué par hook. Si Codex acquiert un hook Stop équivalent un jour, le même script s'applique.
- Comportement déterministe : pour un même set d'édits, la décision bump/no-bump est reproductible.
- `/aic` reste la voie d'override : si le filtre bloque indûment, l'humain peut forcer la transition par langage naturel ou `/aic`.
- Pas de régression sur les transitions manuelles ou sur les autres phases.

## Décisions

- **2026-09-22 — D-H2 / D-H4 (HANDOFF core → workflow, revues adverses Codex du lot `workflow/auto-worklog`)** : garde de scellement avant le test de phase ; statut et phase lus dans la fiche via la capacité `aic-shell/feature-frontmatter-scalar` (`core/aic-shell-frontmatter-scalar`), repli index, fail-closed ; snapshot et worklog écrits après un patch vérifié (frontmatter du temporaire, puis `mv`). Motif : le schéma laisse `status` et `phase` indépendants, et l'index est un cache reconstruit après les écritures. Réouverture documentée dans le worklog, fiche re-clôturée dans le même lot.
Tranchées post cross-check Codex 2026-05-07 :

### 1. Critère « non-structurel » (Codex affine A1 → ciblé)

- **Exclure toujours** : le dossier des fiches `<docs_root>/features/**` (`AI_CONTEXT_FEATURES_DIR` : fiches, worklogs, checkpoints, annexes) et `.docs/features/**` par compatibilité, `*.worklog.md` partout, `.lock`, fichiers cachés `.ai/.*` (logs/cache auto).
- **Ne pas exclure** `.md` globalement en v1. Un `.md` peut être le livrable réel d'une feature documentaire dans ce repo. Override via env var possible mais pas en défaut.
- **2026-10-15 — documentation sous docs_root** : exclue de la seule transition `spec → implement` (`is_implementation_edit`), pas du journal automatique (`is_structural_feature_edit` la garde structurelle, pour que la ligne « Fichiers modifiés » du worklog continue de la tracer). Motif : un cadrage qui écrit sa référence sous `docs_root` n'a pas commencé le code. Opt-out par dépôt : `progress.auto_transitions.docs_count_as_edit: true` (défaut `false` ; `yq` absent ⇒ défaut, sens sûr). Un `.md` hors `docs_root` (README, guide à la racine) reste un édit d'implémentation.
- Le critère est **complémentaire** au matching `touches:` direct : on filtre l'édit AVANT d'évaluer s'il bumpe la phase. Le caller `auto-progress.sh` consomme déjà des fichiers déjà passés par `features_matching_path`.

### 2. Tests = structurel (B1)

Si un fichier de test matche `touches:` direct d'une feature, son édit est structurel. TDD doit pouvoir faire passer `spec → implement`. Pas de filtre extension `.test.*` ou `_test.go`.

### 3. Feature sans `touches:` = no-bump (C1/C3)

Cas en pratique exclu par le flux actuel : `auto-worklog-log.sh` ne logge dans `.session-edits.log` que les fichiers matchant un `touches:` direct via `features_matching_path`. Une feature sans `touches:` n'arrive donc pas dans `auto-progress.sh`, sauf trace synthétique/stale.

Tranche : **no-bump**. Debug visible si `AI_CONTEXT_DEBUG=1`. Override via `/aic` si besoin réel.

### 4. Helper minimal `is_structural_feature_edit` (D1)

Signature : `is_structural_feature_edit <feature_path> <file_path>`. Retourne 0 si l'édit est structurel pour la feature, 1 sinon.

**Périmètre minimal** : filtre metadata/noise uniquement. Ne refait pas la politique matcher (`features_matching_path` a déjà tranché direct vs shared). Dans `auto-progress.sh`, on peut revalider direct-vs-shared via l'index si besoin, mais c'est un raffinement séparé.

Refactor dans `_lib.sh` pour partage avec Phase 2 #5 (`stop-hook-idempotence`) sans coupling fort : #5 consommera le helper dans son turn dédié.

### 5. Tests E1 dédiés

`tests/unit/test-auto-progress-filter.sh` couvrant 7 cas (cf. Validation).

### Stratégie de delivery — L2 (sequential)

#4 livre le helper + son consumer (`auto-progress.sh`). #5 dans un turn dédié consommera le helper sans refactor supplémentaire. Pas de dual delivery #4+#5 dans ce turn.

## Comportement attendu

`auto-progress.sh` invoqué par le hook Stop avec la liste des fichiers édités dans le tour :

0. Garde de scellement : lire `status` dans la fiche (`feature_frontmatter_scalar`, capacité `aic-shell/feature-frontmatter-scalar`), repli index seulement si la clé est absente ; `status` ∉ {`draft`, `active`} → no-op, `log_debug`.
1. Récupérer la feature en `progress.phase: spec` : la phase est lue dans la fiche (repli index), jamais dans le seul cache.
2. Pour chaque fichier édité, vérifier qu'il matche encore un `touches:` direct dans l'index courant (pas `touches_shared:`, pas trace stale) ET passe `is_implementation_edit` (`is_structural_feature_edit`, puis exclusion de `docs_root/**` sauf `progress.auto_transitions.docs_count_as_edit: true`).
3. Si au moins un fichier passe le filtre → patcher `phase` vers `implement` dans un fichier temporaire (formes `spec`, `"spec"`, `spec # commentaire` acceptées), vérifier avec la capacité que le frontmatter du temporaire porte `implement`, écrire la fiche (`mv` contrôlé), puis seulement écrire le snapshot `.ai/.progress-history.jsonl` (valeurs `from` = état réel lu dans la fiche) et la ligne de worklog.
4. Si zéro fichier passe → no-op sur la transition (mais peut continuer à appender un freshness au worklog selon `workflow/stop-hook-idempotence`).

## Contrats

- Critère de transition : `is_implementation_edit <feature_path> <file_path> [config_file]` = `is_structural_feature_edit` puis exclusion de `docs_root/**` sauf `progress.auto_transitions.docs_count_as_edit: true`. `auto-progress.sh` passe son `.ai/config.yml`.
- Variables d'env : `AI_CONTEXT_AUTO_PROGRESS_DISABLED=1` désactive complètement (existant probablement). `AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT` permet d'override la liste d'extensions exclues si besoin.
- Code retour 0 toujours (best-effort).
- Garde de scellement : une fiche dont `status` ∉ {`draft`, `active`} n'est jamais patchée ni journalisée (`.ai/workflows/feature-done.md` § NON-NEGOTIABLE), quel que soit son `progress.phase` (le schéma les laisse indépendants).
- Source de vérité : statut et phase servant à l'éligibilité et au snapshot sont lus dans la fiche ; l'index n'est qu'un repli. Aucun historique ni worklog n'est écrit sans preuve, bornée au frontmatter, que `spec` a été remplacé. Une clé présente mais vide (`status:`, `  phase:`) n'est jamais repliée sur l'index : statut hors énumération ⇒ scellé, phase vide ⇒ jamais éligible.
- Intégrité du temporaire : le patch n'est inspecté puis déplacé que si `awk` a réussi, si le temporaire est non vide et s'il a le même nombre de lignes que la fiche (remplacement ligne à ligne) ; sinon il est supprimé et la transition abandonnée.
- `aic-undo.sh` (annulation `/aic undo`) obéit aux mêmes règles : restauration de `status` et `progress.phase` bornée au premier bloc `---` (un exemple YAML dans le corps n'est jamais modifié), même contrôle d'intégrité du temporaire avant remplacement, puis vérification que `status` et `progress.phase` du temporaire valent exactement les valeurs du snapshot (capacité `aic-shell/feature-frontmatter-scalar`, états 0 requis) ; sinon sortie 1 et fiche, worklog, historique intacts — jamais de succès partiel.
- Atomicité : la fiche est signée (`cksum`) à la lecture et l'écriture est refusée si elle a changé entre-temps ; sans verrou inter-processus, la garantie vaut par session (limite documentée, pas de test de course).
- Trace : si `AI_CONTEXT_DEBUG=1`, logger la décision bump/no-bump avec le motif (« 0/3 fichiers structurels » par exemple).

## Validation

Tests obligatoires (Codex post cross-check, 7 cas) :

1. `.docs/features/**` seul édité → no-bump.
2. Worklog `*.worklog.md` seul → no-bump.
3. Source matchant `touches:` direct → bump.
4. Test matchant `touches:` direct → bump (TDD valide).
5. `touches_shared:` seul → no-bump.
6. Feature sans `touches:` → no-bump.
7. Override env d'extensions exclues si ajoutée (optionnel v1).

Plus :
- `bash tests/unit/test-auto-progress-filter.sh` PASS : 61 cas, dont helper isolé et E2E `auto-progress.sh` (source direct → bump, fiche seule → no-bump, trace stale → no-bump, mix fiche+source → bump) et, depuis 2026-09-22, E2E F (`status: archived` + `phase: spec` → fiche byte-identique, aucun worklog), G (index périmé `spec` mais fiche `review` → rien), H (index périmé `done` mais fiche `active`/`spec` → bump, snapshot `active/active`), I (`phase: "spec"` quoté → bump), J (« phase: implement » dans le corps, fiche `review` → rien), K (`spec # commentaire` → bump), L (`phase: "spec # TODO"` mal formée → rien), M (`status: "active" junk` avec index périmé `active` → rien), N (`status: ""` + index périmé `active` → rien), O (`  phase:` vide + index périmé `spec` → rien), P (second bloc `---` dans le corps → seul le frontmatter patché), Q (`status` dupliqué `active`/`done` → état 3, rien), R (`phase` dupliquée `spec`/`review` → état 3, rien), S (deux blocs `progress:` dont un seul porte `phase` → état 3, rien), T (fiche sans frontmatter, index périmé active/spec → état 2, rien), U (frontmatter jamais refermé → état 2, rien), V (`awk` du patch défaillant injecté par PATH → fiche byte-identique, aucun temporaire, aucun snapshot ni worklog) et, depuis 2026-10-15, cas 12 (`docs_root=docs` : fiche, checkpoint et `.docs/features` exclus ; référence sous `docs_root` structurelle pour le journal mais pas pour la transition ; source et `docsite/` = implémentation ; opt-out `docs_count_as_edit=true` → référence = implémentation, checkpoint toujours exclu), E2E W (`docs_root=docs`, trace référence + checkpoint → aucune transition) et X (même trace, opt-out actif → `implement`) ; chaque invocation E2E vérifie aussi le code retour 0 (contrat).
- `bash .ai/scripts/check-dogfood-drift.sh` PASS après intégration runtime/template.
- Non-régression : édit fichier source légitime continue de bumper.
- `bash tests/unit/test-aic-undo-frontmatter-bound.sh` PASS : restauration bornée au frontmatter (bloc exemple du corps intact, worklog appendu, history consommé) ; `awk` défaillant injecté → sortie 1, fiche byte-identique, aucun temporaire ; phase absente, `status` dupliqué et frontmatter non refermé → refus, fiche/worklog/history intacts.

## Risques

- Sur-filtrer : risque d'empêcher la transition légitime si la liste d'extensions est trop large. Compenser via `/aic` override et logs debug.
- Sous-filtrer : risque de garder le bug actuel si les critères sont trop laxistes. Boucle de validation : tester sur 5-10 features récentes et voir si les transitions auraient été correctes.
- Le filtre dépend du matcher de `features-for-path.sh` (cf. `quality/features-for-path-ranking-and-matcher-correctness`). Sur bash 3.2 avec matcher buggé, le filtre peut classer un fichier comme `touches_shared:` à tort. À tester après le fix matcher.
- Compatibilité : si une feature n'a pas de `touches:` (cas légitime ?), comportement à définir. Probable : laisser bumper comme fallback.

## Cross-refs

- `workflow/stop-hook-idempotence` : Phase 2 #5, partenaire naturel sur le hook Stop. Implémentation possible dans le même turn ou en deux temps.
- `quality/features-for-path-ranking-and-matcher-correctness` : Phase 2 #2, le filtre devient fiable après le matcher correct.
- `core/feature-mesh` : modèle `touches:` vs `touches_shared:`, la distinction est centrale ici.
- `workflow/auto-worklog` : hook proche, mêmes contraintes best-effort.
- `workflow/intentional-skills` : ordre Phase 2 décidé après cross-check Claude/Codex (round 4).

## Historique / décisions

- 2026-10-15 : **reprise (réouverture puis re-clôture, v1.14.0, PR #19)** — deux défauts relevés sur ticketing.apps (`docs_root: docs`) : deux commits de documentation seule ont fait passer une fiche de `spec` à `implement`. (1) Bogue : l'exclusion du dossier des fiches était codée en dur sur `.docs/features/*`, donc un checkpoint sous `docs/features/<scope>/<id>/` comptait comme du code ; corrigé dans `is_structural_feature_edit` via `AI_CONTEXT_FEATURES_DIR`. (2) Conception : la documentation sous `docs_root` comptait comme un début d'implémentation ; exclue de la transition par `is_implementation_edit`, opt-out `progress.auto_transitions.docs_count_as_edit`. Tests : cas 12 (helpers, `docs_root=docs`, opt-out) et E2E W/X ; suite à 61 cas.
- 2026-09-23 : **reprise (réouverture puis re-clôture) — `aic-undo.sh` rattaché à cette fiche** (`touches:` + miroir + test). Le script d'annulation portait le même bug d'awk que celui corrigé dans `auto-progress.sh` (réactivation du mode frontmatter au troisième `---`) et remplaçait la fiche sans contrôler la génération : borné au premier bloc, intégrité du temporaire (rc awk, non-vacuité, nombre de lignes) avant `mv`, sortie 1 et fiche intacte sinon. Propriétaire choisi parce qu'il annule les transitions produites par `auto-progress.sh` ; aucun autre fiche ne le déclarait en `touches:`.
- 2026-09-22 : **reprise (réouverture puis re-clôture)** — garde de scellement et source de vérité dans `auto-progress.sh`. Origine : revues adverses Codex n°1 à n°3 du lot `workflow/auto-worklog` (HANDOFF core → workflow). D-H2 : garde `status` ∉ {`draft`, `active`} avant le test de phase (le schéma laisse `status`/`phase` indépendants). D-H4 : phase et statut lus dans la fiche (capacité `aic-shell/feature-frontmatter-scalar`), snapshot `/aic undo` sur l'état réel, historique et worklog écrits seulement après vérification, bornée au frontmatter du fichier temporaire, que `spec` (nu, quoté ou commenté) a été remplacé, puis `mv` contrôlé. Tests : E2E F à V, suite à 45 cas. Contrat porté par cette fiche (propriétaire direct du script), `workflow/auto-worklog` renvoie ici. Revue n°4 (2026-09-23) : normalisation sensible aux guillemets côté capacité (E2E L : `phase: "spec # TODO"` → rien), signature `cksum` de la fiche vérifiée avant `mv`, limite concurrente documentée. Revue n°5 : E2E M (`status: "active" junk` reste brut, rien n'est écrit), code retour compté dans chaque cas E2E. Revue n°6 : clé `status`/`phase` présente mais vide jamais repliée sur l'index (E2E N/O), `updated` aligné sur la date du DONE. Revue n°7 : l'awk du patch ne repasse plus en mode frontmatter au troisième `---` (bug préexistant, même motif à corriger dans `aic-undo.sh:95`, hors lot) ; signature `cksum` prise avant les lectures de statut et de phase (E2E P). Revue n°8 : clé `status` ou `phase` dupliquée ⇒ `!ambiguous`, jamais éligible (E2E Q/R). Revue n°9 : bloc `progress:` dupliqué compté même si `phase` n'apparaît qu'une fois (E2E S). Revue n°10 : état des clés par code retour, fiche illisible ou sans frontmatter jamais repliée sur l'index (E2E T), plus de sentinelle dans la valeur. Revue n°11 : graphie non canonique ou frontmatter non refermé ⇒ état 2, jamais éligible (E2E U). Revue n°13 : code retour d'`awk`, non-vacuité et égalité du nombre de lignes du temporaire vérifiés avant toute inspection et tout `mv` (E2E V).
- 2026-05-06 : création en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`. Bug de signal identifié : `progress.phase` devient bruyant car bumpé sur n'importe quelle édition. Fix : filtre déterministe par `touches:` direct + extension structurelle. Indépendant des autres fiches Phase 2 (peut être livré sans #1, #2, #3) mais devient calibré après matcher correct.
- 2026-07-03 : DONE documentaire. L'implémentation déjà présente dans `_lib.sh`/`auto-progress.sh` est validée : helper `is_structural_feature_edit`, revalidation `touches:` direct contre l'index courant, 26 cas tests PASS. `workflow/stop-hook-idempotence` reste le prochain consommateur possible du helper, hors scope de cette fiche.
- 2026-10-17 (lot Q0, porteur `quality/review-evidence-gate`) : tests de cette fiche rendus sûrs — arrêt immédiat si le dossier temporaire ne peut pas être créé, aucune écriture dans le dossier courant ; comportement testé inchangé.
- 2026-11-30 (traversée par `workflow/knowledge-rule-planned-then-verified`, lot 2) : `auto-progress.sh` traite le statut `planned` d'une référence de règle métier comme ouvert (frontmatter et worklog non scellés) ; comportement inchangé pour les autres statuts.
