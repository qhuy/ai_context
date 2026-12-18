# Worklog — workflow/knowledge-rule-planned-then-verified

## 2026-11-29 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Valider une règle métier avant son code, la vérifier à la clôture et suivre son exactitude
- Cadrage : `.docs/frames/2026-11-29-regle-validee-a-implementer.md` (lot 2 sur 2, dépend du lot core)

## 2026-11-30 — réserve de revue à traiter au plan du lot 2
- Revue adverse croisée (Codex, gpt-6-astra, niveau risky) du delta documentaire : go avec réserves.
- Réserve N1 : `changed_files_for_report` (`.ai/scripts/aic.sh:266`) ne retient que les fichiers staged dès qu'il en existe, alors que `check-links --reviews` lit l'arbre de travail (`knowledge.sh:803`). Définir le périmètre de `--changed` (toutes les modifications locales, ou lecture des seules versions staged) et tester un fichier staged plus une référence contradictoire modifiée hors index.

## 2026-11-30 — aic-dev : plan
- Base : `BASE_SHA=5b2bb33c` (fusion de la PR 46, lot 1). Branche `aic/workflow-knowledge-rule-planned-then-verified`.
- Conventions lues : aucune (`.ai/rules/` ne porte ni back, front, architecture, security, tech-* ni stack-*). `conventions=` vide.
- Niveau estimé : risky (contrôle des liens bloquant en gate, procédure de clôture, appel de la gate).
- Surfaces et ordre :
  1. `knowledge.sh` : `check-links --reviews` (validation_invalid, applies_unverified, accuracy_mismatch, `planned` exclu des manques « non relue »), option `--changed`, `impacts` (statut, exactitude, livrables bloqués).
  2. `auto-worklog-flush.sh`, `auto-progress.sh`, `resume-features.sh` : `planned` ouvert.
  3. `business-knowledge.md` (section cycle de vie et exactitude), `feature-done.md` (une ligne, HANDOFF intentional-skills), `quality-gate.md` (une ligne `--changed`, HANDOFF quality).
  4. Miroirs `template/*.jinja`.
  5. `tests/unit/test-knowledge-rule-lifecycle.sh`.
- Réserve N1 tranchée : `--changed` prend l'union des fichiers indexés, modifiés et non suivis (`vcs_staged_paths` + `vcs_pending_paths`, `_vcs.sh`), car `check-links` lit l'arbre de travail ; `changed_files_for_report` (staged seul dès qu'il existe) ne convient pas.
- Lecture des valeurs : statut, type, exactitude et phase viennent de l'index des fiches (lecture YAML de `build-feature-index.sh`), la trace de validation du lecteur strict du lot 1 (`knowledge_reference_review_json`) ; aucun second lecteur.
- Reliquat lot 1 : `audit-features.sh` appartient à `core/dogfood-runtime-sync`, hors de cette fiche ; signalé dans la PR.

## 2026-11-30 — aic-dev : implémentation, revue passe 1 et ronde de correction
- Tests dérivés d'abord (`tests/unit/test-knowledge-rule-lifecycle.sh`), rouge constaté avant le code, puis vert.
- Table des comportements :
  | Comportement | Test |
  |---|---|
  | livrable en review sur règle planned : gate bloquée, puis verte après vérification | `test-knowledge-rule-lifecycle.sh::scénario règle nouvelle` |
  | planned sans trace valide : validation_invalid motivé | `::cas limites` (trace absente, validateur claude, texte modifié) |
  | aligned avec incohérence : bloquant dans le changement, signalé hors | `::portée --changed` |
  | `knowledge_applies` vers planned accepté | `::scénario règle nouvelle`, étape 2 |
  | impacts : statut, exactitude, livrables bloqués | `::scénario règle nouvelle`, étapes 2 et 3 |
  | planned ouvert (worklog, progression, reprise) | `::planned ouvert` |
  | scénario reprise | `::scénario reprise` |
- Revue adverse croisée, passe 1 (Codex, gpt-6-astra, high, niveau risky) : go avec réserves, un constat majeur : avec `--changed`, une lecture git en échec rendait une liste vide sans erreur. Corrigé (codes git vérifiés dans `knowledge.sh`), test d'échec injecté (rouge sur la version relue, vert après).
- Correction de l'auteur : un brouillon sans exactitude n'est plus lu (comportement d'avant ce lot).

## 2026-11-30 — aic-dev : PR ouverte (cycle planned puis vérifiée, exactitude)

Niveau de revue `risky` (raisons : `gate`, car `check-links --reviews` bloque la gate sur `validation_invalid`, `applies_unverified` et `accuracy_mismatch` ; `contract`, car `feature-done.md`, `quality-gate.md` et `business-knowledge.md` changent la procédure de clôture et de gate). Revue adverse croisée Codex (gpt-6-astra, effort high), deux passes : passe 1 `go avec réserves` (un constat majeur corrigé avec test d'échec injecté), passe 2 `go` sans constat ; règle d'arrêt de deux passes atteinte. Écart tracé : la procédure prévoit un débat AI Debate pour `risky` ; la consigne de la session parente imposait la revue adverse Codex ; consigne suivie. Preuve : `review/2026-11-30-f2b8dd84.md` (empreinte `sha256:f2b8dd84…`), sans discussion. Validation : test du lot et quinze tests voisins verts, gate phases 1 à 3 verte, fraîcheur `--staged --strict` verte, non-régression contre `origin/main`.

À vérifier avant merge :

- [ ] Conflit attendu avec la branche `feat/regles-metier-code-fait-foi` du checkout principal, qui porte des modifications non commitées de `knowledge.sh`, `business-knowledge.md` et de leurs miroirs. (à résoudre lors de la reprise de cette branche)
- [ ] Reliquat du lot 1 : `audit-features.sh` appartient à `core/dogfood-runtime-sync`, hors de cette fiche. (suite à traiter dans ce scope)
- [ ] HANDOFF quality : la ligne `--changed` de `quality-gate.md` et son miroir sont à confirmer par les fiches `quality/agent-config-validation` et `quality/read-only-checks-contract` (co-propriétaires non tracées).
- [ ] HANDOFF intentional-skills : la ligne ajoutée à `feature-done.md` est à confirmer par `workflow/intentional-skills`.

## 2026-11-30 — aic-dev : URL de la PR
- PR : https://github.com/qhuy/ai_context/pull/47 (non fusionnée ; fusion humaine).

## 2026-11-30 12:07 — DONE

### Evidence
- Build : sans objet (scripts shell et documentation).
- Tests : `bash .ai/scripts/aic-release.sh` sur la branche de version v1.25.0 ✅ (126 passed, smoke-test et rendus Copier PASS).
- Revue du delta : `.docs/features/workflow/knowledge-rule-planned-then-verified/review/2026-11-30-67e328d9.md` (claude, go, niveau trivial).
- Non-régression : `check-baseline-regression.sh --reuse` → ok (suite verte).

### Résumé livré
- `check-links --reviews` : `validation_invalid`, `applies_unverified`, `accuracy_mismatch` ; option `--changed`.
- `knowledge impacts` : statut, exactitude, livrables bloqués.
- Worklog automatique, progression et reprise traitent `planned` comme ouvert.
- Fusionné par qhuy/ai_context#47, publié en v1.25.0 ; Contrats corrigés sur l'`accuracy` absente à la clôture.

### Résidus
- HANDOFF hors dépôt vers le serveur de consultation.
- HANDOFF quality (ligne `--changed` de `quality-gate.md`) et intentional-skills (ligne de `feature-done.md`) restés à confirmer par leurs fiches.

### Commit suggéré
docs(workflow): clôturer la fiche knowledge-rule-planned-then-verified

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-knowledge-rule-lifecycle.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
