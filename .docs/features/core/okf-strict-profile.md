---
id: okf-strict-profile
scope: core
title: Profil strict OKF (Open Knowledge Format) des fiches feature
status: done
depends_on:
  - core/feature-mesh
  - core/index-contract-v2
  - core/feature-index-cache
  - core/template-engine
  - core/graph-aware-injection
touches:
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - .ai/scripts/migrate-okf-type.sh
  - template/.ai/scripts/migrate-okf-type.sh.jinja
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
  - MIGRATION.md
  - tests/unit/test-okf-type.sh
  - tests/unit/test-check-features-type-required.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - CHANGELOG.md
  - docs/upgrading.md
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - .ai/scripts/check-features.sh
  - template/.ai/scripts/check-features.sh.jinja
  - copier.yml
  - tests/smoke-test.sh
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja
product: {}
keywords:
  - champ type absent devient bloquant
  - commande aic migrate okf-type
  - rollout warn puis fail sur deux releases
  - enum fermé feature contract workflow reference
  - description une phrase en frontmatter
  - option migration native rejetée
  - compatibilité identique Claude et Codex
  - okf_version 0.1 au root du bundle
external_refs:
  okf_spec: https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md
  okf_annotated: https://okf.md/spec/
doc:
  level: full
  requires:
    auth: false
    data: true
    ux: false
    api_contract: true
    rollout: true
    observability: false
type: feature
progress:
  phase: done
  step: "Phase 1 livrée en v1.0 : type requis (warn -> fail) ; reliquats de la bascule nettoyés (test Phase 0 recentré, commentaire du gate, couverture mesh du test de contrat)"
  blockers: []
  resume_hint: "aucune action core immédiate ; rouvrir une fiche dédiée pour l'enforce vN+1 ou un consommateur OKF réel"
  updated: 2026-08-06
---

# Profil strict OKF des fiches feature

## Résumé

Faire de chaque fiche `.docs/features/<scope>/<id>.md` un **concept OKF valide** (Open Knowledge Format, Google Cloud v0.1, juin 2026) sans rien perdre du modèle riche : OKF devient le **plancher d'interop** (markdown + frontmatter lisible par tout agent LLM), les règles maison restent le **plafond de gouvernance** (MUST appliqués par les checks bloquants). Le changement de contrat est livré aux projets consommateurs via `copier update` en régime `warn → fail`, identiquement sous Claude et Codex.

## Objectif

Ne pas diverger d'un standard de format de connaissance émergent tant que l'écart de conformité est faible. Bénéfices visés : portabilité multi-LLM (Claude, Codex, autres readers OKF), interop future (visualizer de graphe, catalogue) sans dette, et neutralisation d'une migration douloureuse à 6-12 mois. La feature livre la **convergence de format** (Phase 0), pas une intégration produit : aucun consommateur OKF n'est ciblé aujourd'hui.

Insight fondateur : la permissivité d'OKF (« un consommateur MUST NOT rejeter ») est une obligation du **consommateur**, pas une limite du **producteur**. Rester strict côté producteur est donc 100 % OKF-compatible — c'est la façon prévue de profiler OKF.

## Périmètre

### Inclus

- **Phase 0 — convergence non-cassante** (cette livraison) :
  - Champ `type` ajouté au schema (optionnel en vN, requis en vN+1), **enum fermé maison** : `feature | contract | workflow | reference`.
  - Champ `description` (1 phrase) en frontmatter, en gardant `## Résumé` comme forme longue en corps.
  - `okf_version: "0.1"` déclaré à la racine de bundle.
  - Headings conventionnels OKF `# Examples` / `# Citations` autorisés (non bloquants).
  - Plan de migration consumers `warn → fail` sur 2 releases + commande `aic migrate okf-type` (backfill `type` seul).

### Hors périmètre

- **Phase 1 (déférée)** — conformité bundle complète : frontmatter `type: worklog` sur les `*.worklog.md`, `index.md` régénéré par scope, liens markdown bundle-relative en corps.
- **Phase 2 (déférée, sur trigger réel)** — consommateurs OKF : visualizer du graphe `depends_on`, catalogue pour agents tiers.
- **Option C (export OKF lossy)** : non retenue ; un export n'a de valeur que si un consommateur est ciblé.
- **Option D (migration native vers OKF comme format de stockage)** : **rejetée définitivement** (cf. Décisions).
- Backfill de `description` : optionnel, hors défaut de Phase 0.

### Granularité / nommage

- Une fiche = la convergence de format + son rollout consumers. Les phases déférées seront des fiches distinctes si/quand déclenchées (`core/okf-bundle-conformance`, `core/okf-consumer-export`).

## Invariants

- La fiche markdown reste l'**unique source de vérité** ; aucun artefact OKF dérivé ne devient autoritatif.
- Toute fiche valide reste un **concept OKF valide** (frontmatter parsable + `type` non vide une fois la convergence terminée).
- Les MUST maison ne sont jamais dégradés vers la permissivité OKF : `depends_on` reste **typé, validé, acyclique, sans lien cassé** ; les checks restent **bloquants** (`exit 1`).
- `type` reste dans son **enum fermé** ; pas de taxonomie ouverte (évite le drift qu'OKF reconnaît comme sa faiblesse).
- Comportement **identique sous Claude et Codex** : la logique vit dans des scripts bash partagés, pas dupliquée par runtime.
- Aucune régression de l'injection de contexte (`graph-aware-injection`, `features-for-path`) ni côté Claude ni côté Codex.

## Décisions

- **Profil strict, pas migration** : ai_context est un sur-ensemble de gouvernance ; OKF en est un sous-ensemble d'interop descriptif. On expose une vue OKF d'un modèle qu'on possède déjà à ~80 %.
- **Option D rejetée** : OKF impose la permissivité best-effort là où le mesh repose sur des gates bloquants ; reconstruire les gates par-dessus un format permissif coûte XL, est one-way, et la richesse n'est pas préservable hors-spec, pour un bénéfice d'interop identique à un simple export.
- **`type` enum fermé** `feature | contract | workflow | reference` : comble un trou d'axe réel (la nature de l'asset, absente de `scope`=ownership et `status`=cycle de vie) tout en évitant le drift de taxonomie.
- **Rollout `warn → fail` sur 2 releases** : `type` introduit optionnel + warning en vN, rendu requis (`exit 1`) en vN+1. Jamais `optional → required` dans le même release.
- **Backfill Phase 0 = `type` seul** ; `description` reste une option du même script, pas le défaut.
- **`aic migrate okf-type` runtime-agnostique** (bash pur), exposé via le dispatch existant `aic.sh migrate` (pattern `migrate-features.sh`).

## Comportement attendu

Du point de vue d'un mainteneur de projet consommateur, à la réception de la version vN via `copier update` :

1. `copier update` récupère le schema, les checks, les scripts et la commande de migration ; aucune fiche project-owned n'est touchée.
2. La bannière `_message_after_update` invite à lancer `bash .ai/scripts/aic.sh migrate okf-type --apply`.
3. `aic migrate okf-type` (dry-run par défaut) liste les fiches sans `type` ; `--apply` injecte `type: feature` de façon idempotente.
4. `check-features.sh` émettait un **warning** en Phase 0 ; depuis **v1.0 (Phase 1)** `type` est dans `.required` du schéma et son absence **échoue** (`ko`), avec le hint de backfill. Le rollout `warn -> fail` sur 2 releases (v0.14 -> v1.0) est donc respecté.
5. À la version vN+1, `type` devient requis : une fiche sans `type` fait échouer le check, dont le message cite la commande de backfill.

Du point de vue de ce repo (dogfood) : les ~40 fiches existantes reçoivent `type: feature` via la même commande, validées avant tout tag.

## Contrats

- **Frontmatter feature** (`.ai/schema/feature.schema.json`) : ajout `type` (string, enum `feature|contract|workflow|reference`) et `description` (string). En vN : optionnels. En vN+1 : `type` ajouté à `required[]`. `additionalProperties` reste `true` (préservation des extensions, conforme OKF).
- **Index dérivé** (`.ai/.feature-index.json` via `build-feature-index.sh`) : ajout **additif** du champ `type` par feature (défaut `feature` à la lecture quand absent). **Pas de bump `schema_version`** — l'ajout est rétro-compatible (contrat de l'index) et un bump casserait l'assertion `schema_version == "1"` du smoke-test. `description` n'est **pas** exposé dans l'index (frontmatter + schema seulement). Pas de `migrations_pending` : le rappel de backfill passe par le warn per-fiche de `check-features` + la bannière `_message_after_update`.
- **Validation** (`check-features.sh`) : `type` absent ou hors-enum ⇒ `warn` en vN, `ko`/`exit 1` en vN+1. Les autres invariants (clés requises, anti-path-traversal, cycles) inchangés.
- **Commande** : `aic migrate okf-type [--apply] [--type=<valeur>]` — dry-run par défaut, idempotente, **bash pur (awk, aucune dépendance `yq` ni `sed`)**, n'écrase jamais un `type` existant.
- **OKF côté producteur** : chaque fiche conforme = concept OKF valide ; `okf_version: "0.1"` au root de bundle ; champs maison (`scope`, `depends_on`, `progress`, etc.) = extension keys ignorés par un consommateur OKF, préservés en round-trip.

## Validation

- **Acceptance** :
  - (a) Une fiche sans `type` ⇒ `check-features.sh` `warn` et `exit 0` en vN.
  - (b) `aic migrate okf-type --apply` rend toutes les fiches conformes et est **idempotent** (re-run = aucun changement).
  - (c) `build-feature-index.sh` produit un index bien formé exposant `type` par feature, déterministe (idempotent hors `generated_at`, `schema_version` inchangé à `"1"`) ; l'injection Claude (hooks `.claude/settings.json`) et le chemin git-hook Codex restent inchangés.
  - (d) Le message d'échec d'enforce (vN+1) cite explicitement `aic migrate okf-type --apply`.
  - (e) `yq` absent : la migration fonctionne quand même (fallback).
- **Checks** : `bash .ai/scripts/dogfood-update.sh` (dry-run), `bash .ai/scripts/check-features.sh --no-write`, `bash .ai/scripts/check-feature-docs.sh core/okf-strict-profile`, `bash .ai/scripts/check-shims.sh`, `bash tests/smoke-test.sh`, quality gate avant DONE.
- **Cas limites couverts** : consumer Codex-only ; saut direct vN-1 → vN+1 (rate la grâce) ; `yq` absent ; fiche avec `type` déjà présent ou hors-enum ; consommateur de l'index faisant une égalité stricte sur `schema_version`.

## Droits / accès

Aucun contrôle d'accès applicatif : la feature ne touche ni authentification ni autorisation runtime. La seule surface de sécurité concernée est l'**anti-path-traversal** déjà appliqué par `check-features.sh` sur `id`/`scope` (ils servent à construire des chemins de worklog) ; ce contrôle reste **inchangé** et n'est pas relâché par l'ajout de `type`/`description`. La commande `aic migrate okf-type` n'écrit que dans `.docs/features/**` du repo courant et ne modifie jamais de fichier hors repo.

## Données

- **Donnée concernée** : le frontmatter des fiches feature (le champ `type` ajouté, `description` optionnel). C'est une donnée éditoriale versionnée en git, pas une base.
- **Migration / backfill** : `aic migrate okf-type --apply` insère `type: feature` dans les fiches existantes du consommateur. Idempotent, n'écrase pas un `type` présent, ne réordonne pas les clés.
- **Compatibilité** : pendant la fenêtre de grâce (vN → vN+1), `build-feature-index.sh` applique un défaut `type: feature` à la lecture pour qu'aucun consommateur de l'index ne voie de valeur nulle. Ajout **additif**, donc `schema_version` reste `"1"` (pas de bump).
- **Rétention / confidentialité** : sans objet (donnée de structure documentaire, pas de PII).

## UX

Pas d'interface graphique. La surface « utilisateur » se limite à :

- La **CLI** `aic migrate okf-type` : sortie de type dry-run (compte fiches à migrer / déjà conformes), drapeau `--apply`, messages d'erreur actionnables.
- La **bannière** `_message_after_update` de copier, affichée après update, qui pointe vers la commande de backfill.
- Le **message d'échec** de `check-features.sh` en vN+1, qui doit citer la commande de remédiation.

Les copies de ces trois points sont des livrables (claires, en français, actionnables).

## Observabilité

- **Signaux de migration** : le warn per-fiche de `check-features` (`champ 'type' absent`), qui s'efface dès le backfill, plus la bannière `_message_after_update`, tiennent lieu de rappel. (`migrations_pending` écarté : redondant avec le warn, et coûteux en état inter-boucle dans `build-feature-index`.)
- **Sortie des checks** : `check-features.sh` distingue `warn` (vN) et `ko` (vN+1) ; le compte de fiches non conformes est visible dans la sortie.
- **Dogfood drift** : `dogfood-update.sh` / `check-dogfood-drift.sh` détectent une dérive entre le template source et le runtime appliqué avant livraison.
- Pas de métrique runtime ni d'alerte externe : l'observabilité reste au niveau des sorties CLI/CI.

## Déploiement / rollback

- **Cadence** : 2 releases. **vN (introduce)** — `type`/`description` optionnels, `check-features` en `warn`, `type` additif dans l'index (sans bump `schema_version`), commande `aic migrate okf-type`, bannière `_message_after_update`, docs (`MIGRATION.md`, `docs/upgrading.md`, `CHANGELOG.md`). **vN+1 (enforce)** — `type` dans `required[]`, `check-features` en `exit 1`.
- **Migration progressive** : la fenêtre de grâce est le temps passé par un consommateur sur vN avant d'adopter vN+1. Backfill un-coup via `aic migrate okf-type --apply`.
- **Plan de rollback** : les fiches sont project-owned et la migration est git-trackée ⇒ `git revert` du commit de backfill suffit ; `.copier-answers.yml` permet d'épingler la ref de template précédente si besoin de redescendre sous vN.
- **Vérifications post-déploiement** : sur ce repo, dogfood complet (`dogfood-update.sh` → `aic migrate okf-type --apply` → `check-features.sh --no-write` → `tests/smoke-test.sh`) avant tag. Côté consommateur : CI verte en vN, message d'erreur actionnable en vN+1.
- **Compatibilité Claude / Codex** : la bascule warn→fail vit dans `check-features.sh` (source unique appelée par les hooks Claude `.claude/settings.json` ET les git hooks Codex `codex-hooks-parity`/`git-hooks`) ; `aic migrate` est bash pur. Les shims `CLAUDE.md`/`AGENTS.md`/`GEMINI.md` restent cohérents (générés depuis les règles, pas depuis le schema fiche).

## Risques

- **Risques connus** :
  - **(Résolu)** `tests/smoke-test.sh` asserte `schema_version == "1"` → décision de **ne pas bumper** en Phase 0 (ajout additif). Tout futur bump devra mettre à jour cette assertion (surface quality).
  - **(Résolu, appris au smoke)** `check-features.sh` tourne sous `set -euo pipefail` : extraire un champ optionnel via `$(… | grep …)` abort le script quand le champ manque. Corrigé par un guard `grep -q` en condition `if`. Tout futur check d'un champ optionnel doit suivre ce motif.
  - Drift de taxonomie `type` si l'enum n'est pas tenu fermé → mitigé par enum documenté + warn hors-enum.
  - Doublon sémantique potentiel `touches[]` (binding code, bloquant) vs un futur `resource` OKF → clarifier avant d'introduire `resource` (hors Phase 0).
  - Parité `template/**` jumelle : tout ajout doit être répliqué dans `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja` et le schema template, sous peine de dérive.
- **Décisions ouvertes** : reclassement éventuel des fiches non-`feature` (contrats/workflows backfillés en `feature` par défaut) si l'axe `type` doit être affiné — sans impact fonctionnel (enum tolérant en warn).
- **Points à revalider** : déclencheurs de Phase 1 / Phase 2 (apparition d'un consommateur OKF réel ou passage d'OKF en ≥ 1.0).

## Cross-refs

- `core/feature-mesh` : définit le contrat de frontmatter et le graphe `depends_on` que cette feature étend (ajout de `type`/`description`).
- `core/index-contract-v2` : contrat de l'index JSON ; le champ `type` y est ajouté de façon **additive** (sans bump `schema_version`).
- `core/feature-index-cache` : cache dérivé ; tolère le nouveau champ `type` (ajout additif, déterminisme préservé).
- `core/template-engine` : cycle copier install/update et parité `template/**` ; porte la bannière `_message_after_update` et la livraison aux consumers.
- `core/graph-aware-injection` : consommateur de l'index ; doit rester insensible à l'ajout de `type` (injection inchangée sous Claude et Codex).
- **HANDOFF émis** (cross-scope, à confirmer par les scopes cibles) :
  - `quality` — `ci-guard`, `smoke-test`, `check-feature-freshness` ne doivent pas durcir `type` avant vN+1 (grâce CI).
  - `product` — cadence des releases vN/vN+1 (modèle « pas de bump auto ») + claim « OKF-compatible » dans `readme-positioning`.
  - `workflow` — `codex-hooks-parity` (parité de la bascule warn→fail côté git hooks Codex) ; `auto-worklog` si la Phase 1 touche le format worklog ; `subagent-contract`.
- Détail externe non dupliqué : spec OKF référencée via `external_refs.okf_spec` / `external_refs.okf_annotated`.

## Historique / décisions

- 2026-12-21 (traversée par `quality/review-evidence-gate`, correction du guide de migration TFVC) : MIGRATION, entrée « Projet TFVC » : une panne de l'analyse de la commande avec un réglage lisible n'est plus rangée parmi les réglages illisibles ; rien d'autre ne change.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : MIGRATION : entrée « Projet TFVC : barrière avant tf checkin » ; profil strict inchangé.
- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot correctifs post-revues, propriétaire de `build-feature-index.sh`) : le builder n'abandonne plus de témoin `.ai/.feature-index.checked.XXXXXX` (`trap` de nettoyage sur EXIT, gestionnaires INT/TERM/HUP qui nettoient puis terminent avec leur statut, balayage des témoins suffixés de plus de 10 minutes) ; aucun changement du contrat de l'index ni du témoin canonique. Régression : `tests/unit/test-build-feature-index-witness-cleanup.sh`. Ligne dans la fiche, worklog scellé.
- 2026-08-21 : couverture incidente de `MIGRATION.md` pour reformuler le support Copilot Code Review. Aucun schéma, champ `type` ni comportement du profil OKF strict ne change ; manifeste de surface et smoke complet PASS.

- 2026-08-21 : couverture incidente du lot de fraîcheur d'index. Le témoin ajouté à `build-feature-index.sh` ne change ni le schéma OKF, ni le champ `type`, ni le profil strict. Tests de schéma et smoke complet PASS.

- 2026-08-06 : **reliquats de la bascule `warn → fail` nettoyés** (3 fichiers laissés sur la moitié v0.14 du contrat). (1) `tests/unit/test-okf-type.sh` échouait sur HEAD propre : il attendait encore `exit 0` + warn. Arbitrage tranché en faveur du test périmé, pas du gate — le durcissement est un breaking documenté d'une v1.0 déjà releasée (CHANGELOG § [1.0.0]), `type` est dans `.required` du schéma (source du `REQUIRED_FIELDS`), et cette fiche déclarait la Phase 1 livrée. Le desserrer aurait retiré un contrat gelé et exigé un reclassement SemVer. (2) Le test a été **recentré** plutôt que simplement inversé : le contrat de message/sévérité appartient à `test-check-features-type-required.sh` (créé à la bascule) ; `test-okf-type.sh` garde ce que l'autre ne peut pas voir — absence de court-circuit sur deux fiches aux défauts distincts dans une même passe (l'autre n'a qu'une fiche par run), effectivité bout-en-bout du hint de backfill, puis idempotence et garde-fou enum de `migrate okf-type`. (3) Commentaire de `check-features.sh` (+ miroir template) qui annonçait « Phase 0 : optionnel + warn / jamais bloquant » juste au-dessus d'un `ko`. (4) Trou de mesh : `test-check-features-type-required.sh` n'était déclaré dans aucun `touches:` depuis sa création — ajouté ici, sinon les gates freshness/commit ne le couplent pas à cette fiche.
- 2026-07-24 (v1.0, pilotage P16 Bloc A) : **Phase 1 livrée — `type` devient requis** sur décision utilisateur. `type` ajouté à `.required` du schéma (donc bloquant via la boucle générique `REQUIRED_FIELDS`, elle-même dérivée du schéma) ; l'enum reste vérifié séparément ; `$comment` du schéma requalifié. Le rollout annoncé `warn -> fail` sur 2 releases est tenu : warn en v0.14, fail en v1.0. Mesh réel vérifié AVANT durcissement — 67/67 fiches canoniques portent déjà `type` (les 4 `index.md` sans `type` sont des documents réservés, exclus par `is_canonical_feature_doc`), donc zéro fiche à corriger. Régression évitée en cours de route : une revalidation locale de l'absence produisait **deux** `✗` pour le même défaut (générique + locale) — supprimée, et le hint de backfill déplacé sur le message générique ; `tests/unit/test-check-features-type-required.sh` verrouille désormais le non-doublon en plus des 3 cas fonctionnels.
- 2026-06-25 — Cadrage validé (`aic-frame`, niveau high). Décision de routage : feature. Thèse « profil strict d'OKF » retenue ; options C (export) déférée et D (migration native) rejetée. Arbitrages confirmés par l'utilisateur : enum `type` = `feature|contract|workflow|reference` ; cadence 2 releases ; backfill `type` seul. Compatibilité Claude **et** Codex posée en exigence de premier ordre.
- 2026-07-03 — Clôture DONE de la Phase 0 core : `type` reste optionnel en warn-only, `migrate okf-type` est validé, le drift dogfood est propre et l'enforce vN+1 reste une suite dédiée.
- 2026-10-04 (release v1.8.0) : section MIGRATION `v1.7 → v1.8` ajoutée (aucune migration de données ; `aic-ship` exige une preuve de revue, clés optionnelles `quality.full_test_cmd`, `debate.*`, `delivery.pr_create_cmd`).
- 2026-10-04 (release v1.9.0) : section MIGRATION `v1.8 → v1.9` ajoutée (preuves sans `level:` = trivial ; `source: session` réservée au trivial ; `doc.requires` en ligne illisible).
- 2026-10-04 (release v1.9.1) : section MIGRATION `v1.9 → v1.9.1` ajoutée (aucune migration ; `docs_root` non canonique et ignoré reste en erreur explicite).
- 2026-10-05 (release v1.10.0) : section MIGRATION `v1.9.1 → v1.10.0` ajoutée (aucune migration de données ; clé `debate.max_iterations`, grille v3 par défaut, `quality.full_test_cmd` absent fait proposer la session d'aic-dev).
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `MIGRATION.md` — section des trois états de fin de tâche et des avertissements de revue ; profil OKF strict inchangé.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `build-feature-index.sh` (+ jinja) : optimisation mécanique du build ; profil OKF et valeurs par défaut inchangés. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-26 (HANDOFF workflow → core, porteur `core/feature-index-cache`, liens métier de `workflow/knowledge-business-rule-links`) : `build-feature-index.sh` (+ jinja) : le repli sans yq lit les listes sous `external_refs` (en bloc ou en ligne) comme des tableaux ; enveloppe, clés et `schema_version` inchangés.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `feature.schema.json` (et miroir) décrit les clés facultatives `external_refs.knowledge_applies` et `knowledge_proposes` ; `external_refs` reste un objet libre, aucune clé requise ajoutée.
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 1) : `feature.schema.json` (et miroir) décrit les listes facultatives `copy_terms` et `copy_values` d'une fiche `reference` ou `contract` (signatures de copie, 3 à 80 caractères en liste blanche) ; ajout seul, aucune clé requise ni enum changé. Elles sont lues par `knowledge copies` seul : `build-feature-index.sh` et `check-features.sh` sont inchangés.
- 2026-11-27 (HANDOFF workflow → core prévu au lot 2, traversée par `workflow/knowledge-rule-copy-campaign`, réserve 1 de la relecture du lot 1) : `feature.schema.json` (et miroir) porte `dependentRequired` (`copy_values` exige `copy_terms`) et une condition `allOf` qui réserve `copy_terms` aux fiches `reference` et `contract` ; ajout compatible, champs requis et enums existants inchangés.
- 2026-11-30 (traversée par `core/feature-reference-lifecycle-accuracy`) : le schéma accepte le statut `planned` et la propriété `accuracy` (conflict, to_validate, to_propagate, aligned), tous deux réservés aux fiches `reference` et `contract` : `accuracy` par une règle `allOf` du schéma, `planned` par `check-features.sh` (les évaluateurs de schéma du dépôt ne lisent pas une condition `allOf` sur le statut) ; gabarit de fiche documenté. Le champ `type` et son contrôle sont inchangés.
- 2026-12-09 (traversée par `workflow/knowledge-reference-repo-routing`, HANDOFF workflow → core accordé par l'utilisateur) : ajout compatible de la propriété facultative `external_refs.knowledge_parts` au schéma des fiches (et miroir), réservée aux fiches `reference` et `contract` ; champs requis, énumérations et contrat de l'index inchangés.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/schema/feature.schema.json`, `MIGRATION.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la section du lot décrit le verdict par code de retour (0, 10, 11) et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-20 — surface traversée : release v1.33.0 (MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (code de retour de `aic.sh ship`) : consigne dans `MIGRATION.md` ; aucun changement de comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles) : `test-check-features-type-required.sh` couvre aussi les ids génériques signalés et le journal absent signalé ; aucun changement du profil strict `type`.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2) : `test-check-features-type-required.sh` couvre aussi la longueur des champs `progress` ; le contrôle du champ `type` n'est pas modifié. `MIGRATION.md` complété.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `MIGRATION.md` annonce la barrière, qui signale sans refuser ; comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : `MIGRATION.md` annonce la barrière à l'envoi, qui signale sans refuser ; comportement de cette fiche inchangé.
- 2026-12-20 (traversée par le lot « tests intermittents ») : `build-feature-index.sh` lit toute la liste des fiches avant de l'écrire vers `sort` ; profil OKF strict inchangé.
- 2026-12-22 (traversée par `quality/review-evidence-gate`, lot 2 du registre des relectures) : MIGRATION et CHANGELOG, une entrée « relecture non attestée » (attestation par le registre du poste, jamais un refus) ; rien d'autre ne change.
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-28 (traversée par `quality/review-evidence-gate`, gestes de contournement notés) : `MIGRATION.md` gagne une entrée « quatre gestes notés » ; aucun changement de comportement de cette fiche.
