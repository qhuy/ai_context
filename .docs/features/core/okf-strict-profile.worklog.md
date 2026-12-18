# Worklog — core/okf-strict-profile

## 2026-10-06 — fraîcheur de MIGRATION.md

- La note de migration documente la disparition de l'ancien opt-in de revue dégradée ; le profil OKF strict reste inchangé.

## 2026-06-25 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core
- Intent initial : Profil strict OKF (Open Knowledge Format) des fiches feature
- Cadrage source : `aic-frame` niveau high — thèse « profil strict d'OKF » (OKF = plancher d'interop, règles maison = plafond de gouvernance MUST), non-lossy, livré aux consumers via `copier update` en `warn → fail`, compatible Claude et Codex.
- Arbitrages confirmés utilisateur : enum `type` = `feature|contract|workflow|reference` ; cadence 2 releases (warn vN → fail vN+1) ; backfill `type` seul (`description` en option).
- Phasage : Phase 0 = convergence non-cassante (cette fiche) ; Phase 1 (bundle) et Phase 2 (consommateurs) déférées ; option C déférée, option D rejetée.

## 2026-06-25 — HANDOFF quality/ci-guard, quality/smoke-test, quality/doc-freshness
- Besoin : pendant la fenêtre de grâce (vN → vN+1), les checks CI ne doivent PAS durcir le champ `type` (régime `--warn`), sinon les consumers cassent au premier `copier update`.
- Changement limité : `type` absent ⇒ warning, jamais `exit 1`, jusqu'au release d'enforce vN+1.
- Confirmation : à valider par le scope quality avant implémentation.

## 2026-06-25 — HANDOFF product/readme-positioning, product/product-portfolio-loop
- Besoin : cadence des releases vN (introduce) / vN+1 (enforce) sous le modèle « pas de bump auto » ; claim « OKF-compatible » à positionner au README.
- Changement limité : décision de cadence + formulation marketing ; aucun code.
- Confirmation : à valider par le scope product.

## 2026-06-25 — HANDOFF workflow/codex-hooks-parity, workflow/auto-worklog
- Besoin : garantir que la bascule `warn → fail` se comporte identiquement côté git hooks Codex (pas de logique dupliquée hors `check-features.sh`) ; `auto-worklog` impacté seulement si la Phase 1 touche le format worklog (déférée).
- Changement limité : vérification de parité ; pas de modification de format worklog en Phase 0.
- Confirmation : à valider par le scope workflow.

## 2026-06-25 — implémentation Phase 0 (auto-pilot)
- Sources template éditées (vérité = `template/**`), runtime rendu via `dogfood-update.sh --apply` puis frames restaurés :
  - schema (+ jumeau template) : champs optionnels `type` (enum `feature|contract|workflow|reference`) + `description`.
  - `_lib.sh.jinja` : `TYPE_ENUM` (via `read_schema_enum`) + `is_valid_type`.
  - `check-features.sh.jinja` : warn (jamais `exit 1`) si `type` absent/hors-enum.
  - `build-feature-index.sh.jinja` : `type` exposé par feature (défaut `feature`). **Pas de bump `schema_version`** (additif) ni `migrations_pending` (redondant).
  - `migrate-okf-type.sh.jinja` (neuf, bash pur) + dispatch `aic migrate okf-type` (rétro-compat `migrate` nu).
  - `FEATURE_TEMPLATE.md.jinja` : nouvelles fiches en `type: feature`. Bannière `_message_after_update`. Docs MIGRATION/upgrading/CHANGELOG.
- Backfill dogfood : `aic migrate okf-type --apply` → `type: feature` sur 48 fiches du repo (idempotent).
- **Bug attrapé par le smoke [11/28] et corrigé** : `check-features.sh` sous `set -euo pipefail` ; extraire `type` via `$(… | grep …)` abort le script quand le champ manque (le warn devenait un abort sur exactement le scénario consumer en grâce). Corrigé par guard `grep -q` en condition `if`. Fix appliqué source `.jinja` + rendu `.sh` (drift propre).
- Décision assumée (déviation du plan) : pas de bump `schema_version` (smoke asserte `== "1"`, ajout additif) ; pas de `migrations_pending` (warn per-fiche + bannière suffisent) ; `description` hors index.
- Evidence : `check-features --no-write` exit 0 / 0 warn ; `check-feature-docs core/okf-strict-profile` PASS ; `check-dogfood-drift` aligné ; `smoke-test` PASS ; 18/18 tests unitaires PASS.
- Compatibilité Claude/Codex : bascule warn→fail dans `check-features.sh` (source unique appelée par hooks Claude ET git hooks Codex) ; `aic migrate` bash pur ; shims régénérés cohérents par le rendu dogfood.
- Co-impact même scope core (documenté ici ; fiches co-détentrices inchangées car couvertes par les `touches` de cette feature et `check-feature-freshness --staged` est OK) : `index-contract-v2` (index gagne `type`, additif), `feature-mesh` (frontmatter gagne `type` + warn check-features), `feature-index-cache` (cache tolère `type`), `template-engine` (nouveau `.jinja` + bannière copier).
- Note staging : 4 fichiers étaient modifiés avant la session (bumps `progress.updated` + entrées worklog auto de `aic-surface-canonical`/`template-engine`) ; drift bénin de hooks, inclus dans ce commit faute de séparation propre.

## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - .ai/scripts/check-features.sh
  - CHANGELOG.md
  - MIGRATION.md
  - copier.yml
  - docs/upgrading.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja

## 2026-06-25 — revue adverse « tout est carré ? » + durcissement
- Vérification adverse read-only (5 dimensions + synthèse) : verdict « carré avec réserves », zéro defect technique, non-cassant prouvé en isolation, parité template↔rendu OK.
- Réserves traitées :
  - **Test de régression ajouté** : `tests/unit/test-okf-type.sh` (non-cassant sous set -euo pipefail, warn type absent/hors-enum sans abort, idempotence migrate, garde-fou enum). Comble l'absence de couverture unitaire ciblée (la suite passe de 18 à 19).
  - Doc corrigée : contrat « fallback awk/sed si yq » → migrate est bash pur (awk, sans yq ni sed) ; `progress.step` « 18 → 19 tests ».
- Drift de hooks absorbé : ~39 fichiers `.docs/features/**` (bumps `progress.updated` + entrées worklog auto) générés par auto-progress/auto-worklog pendant la session — bénins, commités pour rendre l'arbre propre.
- Angles non couverts à exercer avant Phase 1 (issus de la critique de complétude) : `copier update` incrémental sur un consumer **existant** (pré-type) ; robustesse backfill sur frontmatter atypiques (CRLF, type imbriqué) ; chemin git-hook **Codex** réel ; non-staleness du cache feature-index après re-typage.

## 2026-06-26 11:17 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-06-26 15:48 — auto
- Fichiers modifiés :
  - CHANGELOG.md

## 2026-06-26 — couverture incidente (core/feature-index-cache fix robustesse)
- Surface partagée touchée (build-feature-index.sh + jinja, tests, ou tests/smoke-test.sh) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 20:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja

## 2026-06-26 — couverture incidente (CHANGELOG clôture session)
- `CHANGELOG.md` (entrées [Unreleased] des features de la session) couvert par le glob `touches:` de cette feature. Aucun changement de comportement propre. (CHANGELOG.md = candidat touches_shared, cf. quality/touches-breadth-guard.)

## 2026-06-28 21:09 — auto
- Fichiers modifiés :
  - CHANGELOG.md

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- `build-feature-index.sh.jinja` touché via glob `touches:`. Aucun changement propre à cette feature. (Taxe sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (clôture A1 : résiduel fallback build-feature-index)
- `build-feature-index.sh` + `.jinja` touchés via glob `touches:`. Le champ `type` (profil strict) n'est PAS concerné (déjà borné en A1 via `extract_scalar_awk`) ; ce delta borne external_refs/product/progress. Aucun changement propre à cette feature. (Taxe sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (C2b : reconciliation id schema/checker)
- Surface partagee touchee (check-features.sh via .ai/** ou touches:, ou tests/unit/**). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (C2a-doc : role du schema)
- Surface partagee touchee (feature.schema.json via .ai/** ou touches:). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — HANDOFF quality/touches-breadth-guard
- `check-features.sh` runtime + jinja passent de `touches:` direct à `touches_shared:` pour cette fiche : OKF reste lié en review, mais ne porte plus l'obligation de fraîcheur documentaire sur chaque évolution du checker.
- Aucun changement de contrat OKF propre ; propriétaire direct du checker : `core/feature-mesh`.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `_lib.sh` ajoute l'abstraction VCS et conserve un fallback Git. Aucun changement du profil OKF.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-03 — done
- Intent : clôturer la Phase 0 core du profil strict OKF.
- Fichiers/surfaces : `.docs/features/core/okf-strict-profile.md`, `.docs/features/core/okf-strict-profile.worklog.md`.
- Décision : statut `done`; le régime vN reste warn-only, l'enforce vN+1 (`type` dans `required[]` + exit 1) doit être une suite dédiée et non un reliquat de cette fiche.
- Validation : `bash tests/unit/test-okf-type.sh` ; `bash .ai/scripts/aic.sh migrate okf-type` ; `bash .ai/scripts/check-dogfood-drift.sh` ; `bash .ai/scripts/check-feature-docs.sh --strict core/okf-strict-profile` ; `bash tests/smoke-test.sh` PASS dans le tour courant.
- Note : `aic migrate okf-type` signale encore `.docs/features/workflow/project-overlay-onboarding.md` sans `type`; c'est accepté par Phase 0 (warn-only) et routé comme nettoyage metadata workflow, pas comme blocage core.
- Next : aucune action core immédiate ; rouvrir une fiche dédiée pour l'enforce vN+1, un export OKF ou un consommateur réel.

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2)
- `MIGRATION.md` : ajout d'un § « Shims Copilot / Cursor » avant le § OKF — aucun changement du contrat OKF. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 15:08 — auto
- Fichiers modifiés :
  - MIGRATION.md

## 2026-07-07 — couverture incidente (fix post-review, core/agents-md-shim-canonical)
- MIGRATION.md / docs/upgrading.md : sémantique `copier update` des shims élagués corrigée sur preuve empirique (copier update ne supprime jamais un chemin `_exclude`). Aucun changement du contrat propre de cette fiche. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh
  - MIGRATION.md
  - template/.ai/scripts/build-feature-index.sh.jinja

## 2026-07-16 — HANDOFF phase index Markdown
- Co-propriété directe de `build-feature-index.sh` et `migrate-okf-type.sh` conservée ; `_lib.sh` est reclassé en dépendance partagée.
- La projection Markdown tolère toujours `type` absent en vN et reste découplée de la migration `okf-type`.
- Validation : tests `okf-type`, index Markdown et smoke Copier PASS.

## 2026-07-24 — couverture incidente (release v0.14.0)
- `MIGRATION.md` reçoit une nouvelle section « Cockpit de migrations post-Copier (v0.14+) », propriété de `core/migration-orchestrator`. Aucun changement du contrat `type`/profil OKF de cette fiche ; la section « Profil strict OKF — champ type » n'est pas modifiée.

## 2026-07-24 — couverture incidente (pilotage P11)
- `build-feature-index.sh` (+ miroir) : consolidation des forks yq/jq par fiche (propriété substantielle `core/feature-index-cache`). Le champ `type` (profil OKF Phase 0, warn-only) reste extrait à l'identique dans l'objet combiné ; aucun changement de comportement.

## 2026-07-24 — v1.0 / Phase 1 : type requis (pilotage P16 Bloc A)
- Décision utilisateur (Bloc A, question 3) : `type` requis dès v1.0 plutôt que reporté à un premier MAJOR.
- Livré : `type` ajouté à `.required` du schéma + `$comment` requalifié ; `check-features.sh` (+ miroir template) passe l'absence en `ko` via la boucle générique, avec hint `aic migrate okf-type --apply` ; `FEATURE_TEMPLATE.md` (+ miroir) documente `type` comme requis ; nouveau `tests/unit/test-check-features-type-required.sh` branché en `[0q2/28]`.
- Vérifié AVANT durcissement : 67/67 fiches canoniques ont déjà `type` (classification via `find_feature_docs` du `_lib.sh`, pas un `find` naïf — les 4 `index.md` de scope sont des documents réservés, pas des fiches). Zéro migration nécessaire sur ce repo.
- Régression détectée et corrigée pendant l'implémentation : la présence de `type` étant désormais couverte par la boucle `REQUIRED_FIELDS` (dérivée du schéma, prouvé par `test-schema-driven-required.sh`), ma revalidation locale produisait 2 diagnostics pour 1 défaut. Branche `else` retirée ; le hint de backfill vit maintenant sur le message générique, conditionné à la clé `type`. Le test dédié assert explicitement `count == 1`.
- Validation : les 3 cas (absent / hors enum / valide) + garde schéma PASS ; check-features sur le mesh réel PASS ; tests schema/enum/yaml/id existants PASS.

## 2026-07-24 — couverture incidente (v1.0, B8)
- `build-feature-index.sh` (+ miroir) : commentaire `schema_version` reformulé pour énoncer les deux branches de la politique SemVer (breaking → MAJOR + bump ; ajout compatible → MINOR sans bump). Aucun changement de l'émission du champ `type` ni du profil OKF.

## 2026-07-24 — couverture incidente (v1.0, MIGRATION)
- `MIGRATION.md` § v0.14 → v1.0, cas 2 : documente `type` devenu requis et la commande de backfill `aic migrate okf-type --apply`, avec la mention que le message d'erreur de `check-features` rappelle la commande. Aucun changement du profil OKF lui-même.

## 2026-08-06 — reliquats de la bascule warn → fail (test rouge sur HEAD propre)
- Symptôme : `tests/unit/test-okf-type.sh:69` échouait sur HEAD propre (reproduit par stash sur f14ab3a) en attendant `rc=0` de `check-features.sh --no-write` sur une fiche sans `type` et une fiche `type: bogus`.
- Arbitrage : **le test était périmé, pas le gate**. Preuves : `CHANGELOG.md:46` documente `type` requis comme breaking de v1.0 avec rollout `warn (v0.14) → fail (v1.0)` tenu ; `.ai/schema/feature.schema.json:8` porte `type` dans `.required`, d'où le `REQUIRED_FIELDS` de `check-features.sh:93` (desserrer le gate seul l'aurait désynchronisé du schéma) ; v1.0.0 est releasée et gelée (d00aed5, moratoire de surface 169e4a9), donc retirer le durcissement aurait exigé un reclassement SemVer d'un contrat public. Cette fiche déclarait déjà « Phase 1 livrée ».
- Recentrage plutôt qu'inversion : `test-check-features-type-required.sh` (créé à la bascule) possède déjà le contrat de message/sévérité (absent → ✗ + hint, hors-enum → ✗, valide → PASS, non-doublon, garde schéma). Inverser les assertions de `test-okf-type.sh` aurait dupliqué ce contrat. `test-okf-type.sh` couvre désormais ce que l'autre ne peut pas voir : (a) absence de court-circuit — deux fiches aux défauts `type` distincts diagnostiquées dans la MÊME passe + verdict final atteint (l'autre test n'a qu'une fiche par run, il ne verrait pas un abort de boucle sous `set -euo pipefail`) ; (b) effectivité bout-en-bout du hint — `migrate okf-type --apply` fait réellement disparaître le ✗ conseillé, puis fiches conformes → `exit 0` (discrimination du rc=1) ; (c) idempotence, non-écrasement et garde-fou `--type` de `migrate-okf-type.sh`. Un commentaire d'en-tête nomme le test propriétaire pour éviter la re-duplication.
- Couverture incidente : commentaire de `check-features.sh:189` (+ miroir `template/.ai/scripts/check-features.sh.jinja`) qui annonçait « Phase 0 : optionnel + warn ; deviendra requis en vN+1 » et « Jamais bloquant ici » **juste au-dessus du `ko` bloquant** — reformulé sur le régime v1.0. Commentaire seul, aucun changement de comportement, donc pas d'entrée CHANGELOG.
- Trou de mesh corrigé : `features-for-path.sh tests/unit/test-check-features-type-required.sh` → « Aucune feature ne référence » ; le test qui verrouille le contrat v1.0 n'était couvert par aucun `touches:` depuis sa création (le worklog du 2026-07-24 le disait « branché en [0q2/28] » côté CI seulement). Ajouté aux `touches:` de cette fiche.
- Validation : mutation testing sur les deux tests — 6 mutations, chacune détectée par le test qui en porte la responsabilité. M1 (missing-type `ko`→`warn`) et M2 (hors-enum `ko`→`warn`) : détectées par les deux (le marqueur ✗ dans les motifs de `test-okf-type.sh` distingue `ko` de `warn`, textes identiques) ; M3 (hint retiré) : test propriétaire ; M4 (guard `grep -q` retiré → abort pipefail historique), M5 (ligne de verdict final absente), M6 (`migrate` écrit `type` dans le corps au lieu du frontmatter — invisible au `grep '^type: feature'` seul) : `test-okf-type.sh` uniquement. `check-features.sh` restauré bit-à-bit après chaque mutation (`diff -q` vérifié).
- Evidence : suite `tests/unit/*.sh` 55/55 PASS ; `check-dogfood-drift.sh` PASS (parité runtime/template après le miroir) ; `test-surface-manifest.sh` PASS ; `check-features.sh --no-write` PASS sur le mesh réel.

## 2026-08-20 — impact core/feature-intent-retrieval

- `keywords` ajouté au schema comme champ **optionnel** (array de strings) : mots-clés métier
  servant la récupération par intention quand la fiche est nommée d'après le code.
- Aucune fiche existante à migrer, aucun champ requis ajouté ; `additionalProperties: true` rend
  le rollback non cassant pour les fiches déjà rédigées.

## 2026-08-21 — couverture incidente du starter

- `FEATURE_TEMPLATE.md` et son miroir énumèrent désormais `keywords` et posent `keywords: []` comme
  décision visible. Le champ reste optionnel dans le schéma ; aucun changement du profil `type`
  requis ni de ses règles strictes.
- Le checker avertit sur `[]` mais ne bloque que les types invalides : compatibilité du contrat OKF
  conservée.

## 2026-08-25 — couverture incidente du builder

- Le snapshot cohérent encadre le scan sans modifier le schéma, les champs requis, l'enum `type`
  ni le parser de frontmatter. Le contrat OKF strict reste identique.

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.docs/FEATURE_TEMPLATE.md`, `.ai/schema/feature.schema.json`, `.ai/scripts/build-feature-index.sh`, `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja`, `template/.ai/schema/feature.schema.json`, `template/.ai/scripts/build-feature-index.sh.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

`MIGRATION.md` : ajout d'une section de version, sans changement du profil OKF ni du schéma de fiche.

## 2026-10-28 — release v1.16.0 (surface traversée)

- `MIGRATION.md` : section v1.16.0 ajoutée ; le profil strict ne change pas. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-11-07 — release v1.17.0 (surface traversée)

- `MIGRATION.md` : section v1.17.0 ajoutée ; le profil strict ne change pas. Référence : [core/aic-shell-detached-index-refresh](aic-shell-detached-index-refresh.md) ; cette fiche n'évolue pas.

## 2026-11-22 — rappel dédupliqué par défaut (surface traversée)

- `MIGRATION.md` : section de la version suivante ajoutée ; le profil strict ne change pas. Référence : [workflow/pre-turn-reminder](../workflow/pre-turn-reminder.md) ; cette fiche n'évolue pas.

- 2026-11-24 — surface traversée : release v1.19.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-25 — surface traversée : release v1.20.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-27 — surface traversée : release v1.22.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-29 — surface traversée : release v1.23.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-29 — surface traversée : release v1.24.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-30 — surface traversée : release v1.25.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).
## 2026-11-26 — code de départ (surface traversée)

- `MIGRATION.md` : section « v1.20.0 → version suivante » complétée (Copier 9.14.3 minimum, activation de `starter_code`, intégration de `starter.mk` et de `.env` dans un `Makefile` ou `.gitignore` existants) ; schéma de fiche et profil OKF inchangés. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/build-feature-index.sh`, `.ai/scripts/migrate-okf-type.sh`, `template/.ai/scripts/build-feature-index.sh.jinja`, `template/.ai/scripts/migrate-okf-type.sh.jinja`, `tests/unit/test-check-features-type-required.sh`, `tests/unit/test-okf-type.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
