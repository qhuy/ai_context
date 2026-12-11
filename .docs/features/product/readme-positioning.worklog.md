# Worklog — product/readme-positioning

## 2026-05-06 — création
- Feature créée via `.ai/workflows/document-feature.md`.
- Scope : product.
- Intent initial : rendre le README racine plus accessible, plus vendeur et toujours exact.

## 2026-05-06 — implementation
- Intent : remplacer le README exhaustif et dense par une page d'accueil orientée valeur, adoption et usage quotidien.
- Fichiers/surfaces : `README.md`.
- Décision : garder un seul README, mais séparer clairement promesse, quickstart, workflow `aic`, limites runtime, feature mesh et référence.
- Validation : `check-ai-references`, `check-product-links`, `check-features`, `check-feature-docs product/readme-positioning`.
- Next : relire le delta staged puis commit dédié si freshness OK.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : README enrichi avec les contrats subagents, hooks Codex et MCP pour clarifier l'adoption sans changer le positionnement produit.
- Aucun changement sur le quickstart ou la promesse principale.
- Validation : `check-ai-references`, `check-features` et smoke-test PASS.

## 2026-06-30 — README mentionne aic-pilot
- README racine enrichi avec `aic-pilot` dans la promesse multi-agent, le bootstrap post-install et le flux recommandé.
- Reclassification freshness `(a')` : `README.md` garde `product/readme-positioning` comme propriétaire exact unique ; les autres features le référencent en `touches_shared`.

## 2026-07-03 — A5/A10 + pitch C1
- Intent : fermer les points README restants du frame de remédiation 2026-06-28.
- Fichiers/surfaces : `README.md`, fiche `product/readme-positioning`.
- Décision : `README.md` est nommé comme porte d'entrée canonique du repo source ; `README_AI_CONTEXT.md` reste le guide rendu dans les projets consommateurs. La première promesse explicite l'asymétrie runtime : Claude Code est le plus automatisé, Codex est le pilote multi-agent le mieux outillé après Claude, les autres agents reposent surtout sur `AGENTS.md`, hooks et checks.
- Validation : `check-ai-references` PASS ; `check-product-links` OK en warn (signal connu : initiative docs sans dev slice) ; `check-feature-docs --strict product/readme-positioning` PASS ; `check-features` PASS avec warnings OKF préexistants ; `check-feature-freshness --worktree --strict` OK ; `git diff --check` OK.
- Next : relire le delta README puis décider si la fiche peut passer DONE ; traiter séparément le signal `product-review` sur les initiatives docs sans dev slice si nécessaire.

## 2026-07-03 12:36 — DONE

### Evidence
- Build : `bash .ai/scripts/check-features.sh --no-write` PASS (warnings OKF préexistants, non bloquants) ; `bash .ai/scripts/check-shims.sh` PASS ; `bash .ai/scripts/check-agent-config.sh` PASS
- Tests/docs : `bash .ai/scripts/check-ai-references.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh --strict product/readme-positioning` PASS ; `bash .ai/scripts/check-feature-coverage.sh` OK avec 6 orphelins historiques ; `bash .ai/scripts/check-feature-freshness.sh --worktree --warn` OK ; `bash .ai/scripts/check-touches-breadth.sh` advisory ; `bash .ai/scripts/measure-context-size.sh` OK 2040 chars, reverse_deps=0
- Doc Impact Decision : C — fiche feature mise à jour et README racine déjà commité.

### Résumé livré
- README racine repositionné comme porte d'entrée canonique du repo source.
- `README_AI_CONTEXT.md` clarifié comme guide généré pour les projets consommateurs.
- Honnêteté runtime remontée en tête : Claude Code automatisé, Codex pilote outillé, autres agents via shims/hooks/checks.
- Pitch C1 reflété sans rouvrir le scope core : `AGENTS.md` entrée agent standard, `.ai/index.md` source lean juste-à-temps.

### Commit suggéré
docs(product): clôturer le repositionnement README

## 2026-07-06 — couverture incidente (workflow/codex-hooks-parity)
- `README.md` : table « Honnêteté runtime » mise à jour — « Injection automatique au début du tour » et nouvelle ligne « Gate de fraîcheur doc en fin de tour » passent à « Opt-in (enable_codex_hooks) » côté Codex ; auto-worklog reste « Non » (honnêteté préservée, invariant respecté : pas de fausse parité). Conclusion, contrats multi-agent, arbre généré et FAQ alignés.
- Validation portée par `workflow/codex-hooks-parity`.

## 2026-07-06 12:03 — auto
- Fichiers modifiés :
  - README.md

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2)
- `README.md` : table Honnêteté runtime — la ligne « Shim racine » devient « Entrée racine (AGENTS.md ou shim dédié) » avec le statut réel par agent ; conclusion mise à jour (Cursor/Copilot natifs, shims retirés/opt-in). Invariant respecté : les limites restent visibles (auto-worklog Non, claude pending). Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 15:08 — auto
- Fichiers modifiés :
  - README.md

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - README.md

## 2026-07-24 — couverture incidente (pilotage P13)
- Ajout d'un pointeur vers le nouveau `GLOSSARY.md` (table intro + section Documentation). N'affecte pas le repositionnement du README ; simple lien de vocabulaire.

## 2026-07-24 — hygiène onboarding (pilotage P14)
- Alignement `--no-write` : `check-features.sh` du quickstart et de la table « Checks utiles » écrivait l'index au premier run, en contradiction avec le contrat read-only v0.13.
- Ajout du pointeur `examples/` (réponses Copier pré-remplies) dans la section Documentation.
- Aucun changement de structure ou de positionnement du README.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `README.md` : colonne Gemini retirée du tableau « Honnêteté runtime » (5 → 4 agents), mentions cross-agent et arborescence générée alignées. Le positionnement et l'invariant d'honnêteté runtime sont inchangés — la table reste explicite sur les écarts de capacité entre agents.

## 2026-07-28 15:51 — auto
- Fichiers modifiés :
  - README.md

## 2026-08-07 14:27 — auto
- Fichiers modifiés :
  - README.md

## 2026-08-13 10:49 — auto
- Fichiers modifiés :
  - README.md

## 2026-08-20 — couverture incidente (workflow/ecosystem-usage-watch)

- HANDOFF workflow → product accepté pour une édition documentaire minimale de `README.md`.
- Ajout, dans la section Documentation, des deux routines mainteneur versionnées : audit interne (`docs/audit/REVIEW_PROMPT.md`) et veille externe technique + usages (`docs/veille/WATCH_PROMPT.md`).
- Le positionnement, la promesse et le quickstart restent inchangés ; `product/readme-positioning` demeure `done` et propriétaire exact de `README.md`.
- Validation portée conjointement par `workflow/ecosystem-usage-watch` et les checks documentaires du README.

## 2026-09-01 — couverture incidente (workflow/ecosystem-usage-watch)

- Recentrage de la veille : la description de la routine dans la section Documentation perd « et les usages IA métiers » (2 lignes reformulées, liens inchangés).
- L'entrée du 2026-08-20 ci-dessus reste valide : les deux routines restent référencées. Positionnement, promesse et quickstart inchangés ; `product/readme-positioning` demeure propriétaire de `README.md`.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `README.md`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`README.md` : une ligne de la table des commandes pour `/aic-dev` (mener une fiche cadrée jusqu'à la PR). Positionnement, promesse et structure inchangés.

## 2026-10-28 — garde-fou du modèle des sous-agents (surface traversée)

- `README.md` : variable `AIC_AGENT_MODEL_GUARD=off`, ligne « Garde-fou du modèle des sous-agents » du tableau Honnêteté runtime et mention Claude-only ; positionnement inchangé. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-11-25 — presets techniques par scope (surface traversée)

- `README.md` : tableau des presets techniques réécrit par scope (`back_tech`, `front_tech`), mention du socle commun et du protocole d'authentification, rappel que le template ne génère pas de code applicatif. Positionnement et promesse inchangés. Référence : [core/tech-stack-presets](../core/tech-stack-presets.md) ; cette fiche n'évolue pas.

## 2026-12-11 — skill aic-autopilote (surface traversée)

- `README.md` : une ligne ajoutée au tableau des usages, pour le skill expérimental `aic-autopilote`. Positionnement et promesse inchangés. Référence : [workflow/aic-autopilote](../workflow/aic-autopilote.md) ; cette fiche n'évolue pas.
