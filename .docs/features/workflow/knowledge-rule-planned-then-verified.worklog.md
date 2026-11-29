# Worklog — workflow/knowledge-rule-planned-then-verified

## 2026-11-29 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Valider une règle métier avant son code, la vérifier à la clôture et suivre son exactitude
- Cadrage : `.docs/frames/2026-11-29-regle-validee-a-implementer.md` (lot 2 sur 2, dépend du lot core)

## 2026-11-30 — réserve de revue à traiter au plan du lot 2
- Revue adverse croisée (Codex, gpt-6-astra, niveau risky) du delta documentaire : go avec réserves.
- Réserve N1 : `changed_files_for_report` (`.ai/scripts/aic.sh:266`) ne retient que les fichiers staged dès qu'il en existe, alors que `check-links --reviews` lit l'arbre de travail (`knowledge.sh:803`). Définir le périmètre de `--changed` (toutes les modifications locales, ou lecture des seules versions staged) et tester un fichier staged plus une référence contradictoire modifiée hors index.
