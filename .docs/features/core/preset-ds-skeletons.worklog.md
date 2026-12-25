# Worklog — core/preset-ds-skeletons

## 2026-04-24 — création
- Feature créée par /aic-feature-new
- Scope : core
- Intent initial : Squelettes bootstrap pour DS registry et atomic map
- Contexte : après enrichissement V1 des presets technos (commit 19b3798), la règle `tech-react` exige un `docs/design-system-registry.md` mais aucun squelette n'est moissonné par le template. À corriger pour rendre la convention vivante dès le bootstrap.

## 2026-05-04 — freshness
- Impact indirect : `copier.yml` ajoute l'exclusion conditionnelle `.agents` sans modifier les squelettes DS.
- Validation associée : smoke-test complet PASS.
## 2026-05-05 — freshness
- Impact transversal : `copier.yml` change hors logique DS, avec conservation des exclusions/presets existants.
- Validation associée : smoke-test matrice Copier PASS.

## 2026-05-06 — freshness
- Impact indirect : `copier.yml` expose la nouvelle commande `/aic-document-feature` sans toucher aux squelettes design-system.
- Aucun changement sur les presets DS ni sur les fichiers générés associés.
- Validation associée : smoke-test PASS.
## 2026-05-06 — freshness
- Intent : tracer l'impact Copier indirect pendant la canonisation de la surface `aic`.
- Validation : couvert par `check-features` et `tests/smoke-test.sh`.

## 2026-05-06 22:50 — freshness
- Impact indirect : `copier.yml` ajoute la mention « internes/fallback » des wrappers Codex pendant le durcissement post-cross-check (round 4 workflow/intentional-skills).
- Aucun changement sur les squelettes DS ni sur les fichiers générés associés.
- Validation associée : `check-feature-freshness.sh` (staged) PASS attendu.

## 2026-06-01 — copier.yml : ajout _min_copier_version (audit U10)

- `copier.yml` reçoit un plancher `_min_copier_version: "9.0.0"` (setting moteur, porté par core/template-engine). Aucun impact sur le périmètre de cette feature ; entrée de traçabilité car `copier.yml` reste dans son `touches:`.

## 2026-07-03 — done
- Intent : clôturer `core/preset-ds-skeletons` après confirmation que la V1 est livrée.
- Fichiers/surfaces : `.docs/features/core/preset-ds-skeletons.md`, `.docs/features/core/preset-ds-skeletons.worklog.md`.
- Décision : statut `done`; le `resume_hint` historique décrivait encore le travail initial alors que les deux squelettes existent et que l'exclusion `tech_profile` est couverte par le smoke.
- Validation : inspection ciblée de `template/docs/design-system-registry.md.jinja`, `template/docs/atomic-design-map.md.jinja`, `copier.yml` et `tests/smoke-test.sh`; `bash tests/smoke-test.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh --strict core/preset-ds-skeletons` et gate repo exécutés pendant la clôture.
- Next : aucune action immédiate ; rouvrir si les conventions DS React ou le contrat `tech_profile` changent.
