# Worklog — product/product-portfolio-loop

## 2026-05-04 — freshness
- Impact indirect : `copier.yml` et `tests/smoke-test.sh` restent compatibles avec la traceability product.
- Aucun changement de contrat product.
- Validation associée : smoke-test complet PASS.

## 2026-05-04 — freshness
- Impact documentaire : `.docs/FEATURE_TEMPLATE.md` garde le lien product inchangé tout en précisant la granularité des features dev.
- Changement porté par `workflow/feature-granularity`.
- Validation associée : quality gate `workflow/feature-granularity` PASS.

## 2026-05-04 — freshness
- Impact template : `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja` garde le contrat product inchangé après propagation de la granularité.
- Changement porté par dogfood runtime sync.
- Validation associée : `check-dogfood-drift.sh` PASS.
## 2026-05-05 — freshness
- Impact transversal : l'overlay projet stable touche l'index et les messages template déjà couverts par cette feature produit.
- Validation associée : `check-features.sh`, `check-shims.sh`, `check-dogfood-drift.sh` PASS.

## 2026-05-06 — freshness
- Impact indirect : les scripts source-only de dogfooding synchronisent désormais `.agents/**`.
- Aucun changement sur les commandes product-status/product-portfolio/product-review ni sur la traceability produit.

## 2026-05-06 — freshness
- Impact indirect : `README_AI_CONTEXT.md`, `copier.yml`, le template README et le smoke-test évoluent pour exposer `/aic-document-feature`.
- Aucun changement sur le contrat initiative/roadmap/traceability produit.
- Validation associée : smoke-test PASS.

## 2026-05-06 — retours review
- Intent : aligner le contrat product avec la migration publique `aic`.
- Fichiers/surfaces : `.docs/features/product/product-portfolio-loop.md`.
- Décision : la surface commune Claude/Codex product passe par `aic.sh product-*`, sans ancien wrapper.
- Validation : prévue via `check-feature-docs product/product-portfolio-loop` et `check-ai-references`.

## 2026-05-06 22:50 — freshness
- Impact indirect : `copier.yml` mis à jour pendant le durcissement post-cross-check (round 4 workflow/intentional-skills).
- Aucun changement sur le contrat initiative/roadmap/traceability produit.
- Validation associée : `check-feature-freshness.sh` (staged) PASS attendu.

## 2026-05-07 14:20 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh

## 2026-05-08 — freshness
- Impact indirect : nettoyage drift README runtime/template + note mainteneur PROJECT_STATE (driver core/dogfood-runtime-sync).
- Aucun changement de contrat propre a cette feature.

## 2026-05-12 — impact partagé test lock index

- Fichiers/surfaces : `tests/smoke-test.sh`.
- Contexte : `quality/index-lock-contract` renforce la suite smoke commune.
- Impact : aucun changement du portfolio produit ; validation commune etendue au lock d'index.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-12 — impact partagé conventions commit

- Fichiers/surfaces : `.ai/index.md`, `template/.ai/index.md.jinja`.
- Contexte : l'item AI Debate `0013/Q3` documente les conventions de type de commit et de niveau documentaire.
- Impact : aucun changement du product loop ; l'index precise seulement comment choisir entre feature, correction, maintenance et documentation.
- Validation portée par les checks Q3.

## 2026-05-12 — impact Q4 régressions ciblées

- Surface : `tests/smoke-test.sh`.
- Impact : ajout d'une prevalidation Q4 dans le smoke global ; les assertions product portfolio existantes restent inchangées.
- Validation : `bash tests/smoke-test.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : README runtime/template et smoke-test restent compatibles avec la traceability product pendant l'ajout des contrats workflow/quality.
- Aucun changement sur `product-status`, `product-portfolio`, `product-review` ni sur les contrats initiative/roadmap.
- Validation : `check-features` et smoke-test PASS.

## 2026-05-14 — implement / rapports product read-only

- Intent : rendre effectif le contrat déjà documenté "les scripts produit sont read-only".
- Fichiers/surfaces : `check-product-links.sh`, `product-status.sh`, `product-portfolio.sh`, `product-review.sh` et leurs templates.
- Décision : les scripts product génèrent un index temporaire via stdout de `build-feature-index.sh`; en cas d'échec, ils peuvent lire un cache existant avec warning, mais ne lancent plus `--write`.
- Test : ajout de `tests/unit/test-product-reports-read-only.sh`.
- Validation : `test-product-reports-read-only` PASS, `check-product-links --strict` PASS, `aic.sh product-status` PASS, `aic.sh product-portfolio` PASS, `aic.sh product-review product/ai-context-stability-migration` PASS.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/index.md
  - .ai/scripts/check-dogfood-drift.sh
  - template/.ai/index.md.jinja

## 2026-06-19 14:24 — auto
- Fichiers modifiés :
  - .ai/scripts/check-dogfood-drift.sh

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - .ai/scripts/dogfood-update.sh
  - tests/smoke-test.sh

## 2026-06-19 18:03 — auto
## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - template/.ai/schema/feature.schema.json
  - template/.ai/scripts/aic.sh.jinja
  - template/.ai/scripts/build-feature-index.sh.jinja
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja

## 2026-06-26 11:34 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-26 — couverture incidente (workflow/auto-worklog fix churn date)
- Surface partagée touchée (tests/smoke-test.sh, gabarit flush, ou tests/unit) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 16:56 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-26 — couverture incidente (core/feature-index-cache fix robustesse)
- Surface partagée touchée (build-feature-index.sh + jinja, tests, ou tests/smoke-test.sh) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 20:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja

## 2026-06-28 — couverture incidente (Phase 0 audit : exclusion guardrails dans check-dogfood-drift)
- Surface partagée touchée (`.ai/scripts/check-dogfood-drift.sh` : ajout `.ai/guardrails.md` aux exclusions). Aucun changement de comportement propre à cette feature. (Coût de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- Surface partagée touchée (`tests/unit/**` ou `build-feature-index.sh.jinja`) via glob `touches:`. Aucun changement de comportement propre à cette feature. (Taxe de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — HANDOFF depuis core (clôture A1 : résiduel fallback build-feature-index)
- `build-feature-index.sh` + `.jinja` touchés via glob `touches:` (bornage external_refs/product/progress du fallback). L'extraction `product.portfolio.*` consommée par cette boucle était DÉJÀ fence-aware (`extract_product_portfolio_scalar_awk`) et reste inchangée ; seuls les scalaires product inline / external_refs / progress sont bornés. Aucun impact sur le portfolio loop. (Taxe de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (fix .session-docs.log dans exclusions drift)
- Surface partagee touchee (check-dogfood-drift.sh). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (C2a-doc : role du schema)
- Surface partagee touchee (feature.schema.json via .ai/** ou touches:). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-07-07 — couverture incidente audit
- `build-feature-index.sh` touché pour fallback/frontmatter et robustesse id/scope. Les champs `product.portfolio.*` consommés par cette boucle restent inchangés.
- Décision : aucune réouverture produit ; entrée de freshness uniquement.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja

## 2026-07-24 — couverture incidente (v1.0, type requis)
- `FEATURE_TEMPLATE.md` (+ miroir template) : `type` documenté comme requis depuis v1.0 (commentaire inline + liste « Frontmatter obligatoire »). Aucun changement des champs `product.*` ni de la boucle portfolio.

## 2026-08-06 19:05 — auto
- Fichiers modifiés :
  - .ai/scripts/check-product-links.sh

## 2026-08-20 — handoff core vers product / propriété documentaire

- Intent : corriger la propriété des schémas génériques du feature mesh sans rouvrir l'initiative produit.
- Fichiers/surfaces : `.ai/schema/feature.schema.json`, `template/.ai/schema/feature.schema.json` et frontmatter de `product/product-portfolio-loop`.
- Décision : déplacer les deux schémas de `touches` vers `touches_shared` ; un changement générique comme le contrat optionnel `keywords` ne modifie ni la boucle de traceability produit ni ses rapports.
- Validation : `check-feature-freshness.sh --staged --strict` et wrapper de commit à relancer après reconstruction de l'index.
- Next : aucun travail produit ; la validation et la clôture reviennent au scope primaire `core/feature-intent-retrieval`.

## 2026-08-21 — HANDOFF depuis core / starter keywords

- `.docs/FEATURE_TEMPLATE.md` et son miroir énumèrent le champ générique `keywords`; aucun champ
  `product.*`, aucun score et aucun rapport portfolio ne changent.
- Freshness uniquement, due à la co-propriété historique du starter. Le scope produit n'est pas
  rouvert ; validation et décision restent dans `core/feature-intent-retrieval`.

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.docs/FEATURE_TEMPLATE.md`, `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.
