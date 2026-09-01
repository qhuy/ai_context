# Worklog — workflow/feature-id-naming-guard

## 2026-09-01 — création

- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : garde-fou de nommage des ids de fiche (id = périmètre engagé, jamais le non-couvert) + re-présentation obligatoire si l'id change après un go
- Origine : cadrage `aic-frame` niveau high, déclenché par un incident réel projet consommateur (bob-cadrage) — id renommé post-go vers la cause racine non couverte
- Proposition validée par l'utilisateur (« go ») avant écriture

## 2026-09-01 — update
- Intent : insertion des deux clauses (nommage sémantique de l'id, invalidation du go si l'id change) dans les procédures de création
- Fichiers/surfaces : .ai/workflows/feature-new.md, .ai/workflows/document-feature.md, .docs/FEATURE_TEMPLATE.md, .claude/skills/aic-frame/workflow.md, .agents/skills/aic-frame/workflow.md + les 5 miroirs template/*.jinja
- Décision : insertions tenues à 1-2 lignes par point d'ancrage ; texte strictement identique entre les 4 copies aic-frame
- Validation : check-dogfood-drift PASS, check-features PASS, check-feature-docs --strict PASS
- Next : aic-ship (quality gate + commit feat(workflow))
