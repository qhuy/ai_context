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

## 2026-09-01 — fix post-review
- Intent : corriger la réserve [minor] d'aic-review — la fiche promettait la re-présentation pour « id (ou scope/périmètre) », la clause feature-new P2 ne nommait que l'id.
- Fichiers/surfaces : .ai/workflows/feature-new.md + template/.ai/workflows/feature-new.md.jinja (clause élargie : id, scope, périmètre, touches).
- Décision : élargissement côté clause (plutôt que resserrage de la fiche) — l'auto-correction agent d'un élément structurant post-go redemande validation.
- Validation : check-dogfood-drift, check-feature-freshness --staged --strict au commit.
- Next : push des 3 commits ; acceptance comportementale sur les prochains cadrages réels.

## 2026-09-07 — couverture incidente (core/feature-intent-retrieval)

- Les dix surfaces de création/cadrage sont touchées pour imposer une recherche progressive avant proposition.
- La direction sémantique de l'id et la re-présentation après changement structurant restent inchangées.
- Validation ciblée : `test-context-retrieval-guidance.sh` PASS ; cette entrée ne clôt pas la feature active.

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- La présentation de `aic-frame` et `document-feature`, sur leurs copies Claude/Codex et templates, devient adaptée au message.
- Les règles de nommage, de re-présentation après changement d'id et de confirmation avant création restent inchangées. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.docs/FEATURE_TEMPLATE.md`, `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-23 — Édition coordonnée du workflow aic-frame (lot pistes 2-3)
- `.claude/skills/aic-frame/workflow.md` et ses trois copies, déclarés en `touches:` de cette fiche, reçoivent trois clauses portées par `workflow/aic-frame-external-reference` (challenge lexical, explorer avant de demander, critères `adr`). Aucune clause de nommage d'id modifiée ; la re-présentation après `go` reste inchangée. Acceptation comportementale de cette fiche toujours à observer.

- 2026-12-06 — surface traversée : `template/.claude/skills/aic-frame/workflow.md.jinja`, règles de dialogue du cadrage ajoutées (`workflow/aic-frame-dialogue-intention`) ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : `.ai/workflows/document-feature.md` et sa copie du modèle, ligne « Décision » du modèle d'entrée alignée sur la forme imposée (`workflow/decision-trace-format`) ; aucune clause de nommage modifiée.

- 2026-12-07 — surface traversée : `template/.claude/skills/aic-frame/workflow.md.jinja`, règle « demande déjà complète » précisée (`workflow/aic-frame-dialogue-intention`) ; aucune clause de nommage modifiée.

- 2026-12-07 — surface traversée : `template/.claude/skills/aic-frame/workflow.md.jinja`, ligne de fin de procédure retirée (`workflow/aic-frame-dialogue-intention`) ; aucune clause de nommage modifiée.

## 2026-12-11 18:00 — DONE

### Evidence
- Build : sans objet (fiche documentaire, aucun code).
- Tests : `bash .ai/scripts/check-baseline-regression.sh --reuse` ✅ `BASELINE: ok reason=suite-verte` (143 tests unitaires, yq v4.44.3, la version fixée par l'intégration continue) ; `check-dogfood-drift.sh`, `check-features.sh --no-write`, `check-feature-docs.sh --strict workflow/feature-id-naming-guard` ✅.
- Acceptation comportementale : essai du 2026-12-11 par un agent neuf, en lecture seule (`feature-id-naming-guard/essai-2026-12-11.md`) ✅.
- Revue du delta : `review/2026-12-11-2326b4c8.md` (claude, go avec réserves, revue non croisée).
- Non-régression : ok.

### Résumé livré
- L'id d'une fiche nomme le périmètre engagé, jamais le non-couvert, la cause racine différée ou une piste future.
- Un id qui change après validation fait tomber le `go` : re-présentation courte avant toute écriture.
- Clauses en place dans les dix fichiers de `touches` (procédures `feature-new` et `document-feature`, modèle de fiche, workflow `aic-frame`, et leurs gabarits).

### Clôture
- Décidée par l'humain le 2026-12-11, au titre de la règle B0, en contrepartie de la création de `workflow/aic-autopilote` : à la question posée avec cette fiche recommandée, il a répondu « go ».
- Choix de la fiche : parmi les fiches `workflow` en phase `review`, c'est celle dont `progress.updated` est le plus ancien (2026-09-01 ; la suivante, `ecosystem-usage-watch`, date du 2026-09-10).
- Réserves de la revue laissées telles quelles : la limite relevée par l'essai (`go` après un changement d'id envisagé puis abandonné) n'est pas tranchée dans `feature-new.md` ; une tâche séparée est proposée à l'humain.

### Commit
docs(workflow): clôture de feature-id-naming-guard au titre de la règle B0
