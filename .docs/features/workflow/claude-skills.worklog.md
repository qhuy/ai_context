# Worklog — workflow/claude-skills

## 2026-10-06 — contrats de revue à un fournisseur

- Les workflows Claude `aic-review` et `aic-ship` acceptent une revue risquée du même fournisseur dans un contexte neuf, explicitement marquée « revue non croisée ».


## 2026-04-24 16:37 — auto
- Fichiers modifiés :
  - template/.claude/skills/aic-feature-audit/SKILL.md.jinja
  - template/.claude/skills/aic-feature-audit/workflow.md.jinja

## 2026-04-28 11:57 — auto
- Fichiers modifiés :
  - template/.claude/skills/aic-project-guardrails/SKILL.md.jinja
  - template/.claude/skills/aic-project-guardrails/workflow.md.jinja

## 2026-05-04 — freshness
- Impact template : `template/.ai/workflows/feature-new.md.jinja` reste compatible avec les skills Claude qui délèguent aux workflows canoniques.
- Changement porté par dogfood runtime sync.
- Validation associée : `check-dogfood-drift.sh` PASS.

## 2026-05-06 — update
- Ajout du skill public Claude `/aic-document-feature`.
- Le wrapper reste mince (`SKILL.md` + `workflow.md`) et délègue à `.ai/workflows/document-feature.md`.
- Validation prévue : `check-dogfood-drift.sh`, `check-shims.sh`, `check-features.sh`, smoke-test.

## 2026-05-06 21:57 — update
- Intent : aligner le catalogue public avec les garde-fous DONE.
- Changement : `/aic done` et `/aic force done` passent par `feature-done` avec quality gate et evidence.
- Validation : incluse dans la passe `workflow/intentional-skills`.

## 2026-05-06 22:46 — auto
- Fichiers modifiés :
  - template/.claude/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-ship/SKILL.md.jinja
  - template/.claude/skills/aic-status/SKILL.md.jinja

## 2026-05-11 — aic-frame durable
- Impact Claude : `/aic-frame` precise le challenge IA, les questions de cadrage, le routage et la sortie durable `execution_ref`.
- Garde-fou : le skill reste sans code et sans creation de feature avant confirmation humaine.
- Validation : `check-dogfood-drift`, `check-features`, `check-feature-docs workflow/aic-frame-external-reference`, smoke sur copie Git propre.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : templates de workflows canoniques ajoutes pour les contrats subagents/hooks/MCP ; aucun nouveau skill Claude expose.
- Les skills Claude existants restent des wrappers minces vers `.ai/workflows/**`.
- Validation : `check-dogfood-drift`, `check-shims` et smoke-test PASS.

## 2026-06-02 00:27 — auto
- Fichiers modifiés :
  - template/.claude/skills/aic/SKILL.md.jinja

## 2026-06-02 10:13 — auto
- Fichiers modifiés :
  - template/.claude/skills/aic-ship/SKILL.md.jinja

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - template/.ai/workflows/project-overlay-sync.md.jinja
  - template/.claude/skills/aic-onboard/SKILL.md.jinja
  - template/.claude/skills/aic-onboard/workflow.md.jinja
## 2026-06-26 — impact workflow/stop-turn-doc-gate
- `template/.ai/workflows/quality-gate.md.jinja` (+ runtime) : ajout d'une ligne inspecteur `check-feature-freshness.sh --worktree --warn` (fraîcheur fin de tour, informatif). Aucune logique de skill modifiée.

## 2026-06-26 — couverture incidente (workflow/codex-hooks-parity)
- `template/.ai/workflows/codex-hooks-parity.md.jinja` (couvert par le glob `touches:`) : recette parité fraîcheur Codex. Aucune logique de skill modifiée.

## 2026-06-26 — couverture incidente (workflow/feature-consolidation-nudge)
- Surface partagée touchée (.claude/settings.json, jinjas template, ou .ai/workflows/feature-update.md) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - template/.ai/workflows/feature-update.md.jinja

## 2026-07-03 — done
- Intent : clôturer le catalogue `/aic*` après vérification que les workflows internes restent accessibles sans être chargés par défaut.
- Fichiers/surfaces : `.docs/features/workflow/claude-skills.md`, `.docs/features/workflow/claude-skills.worklog.md`.
- Décision : statut `done`; catalogue public et procédures internes restent on-demand, hors contexte Codex obligatoire.
- Validation : `bash .ai/scripts/check-shims.sh`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash .ai/scripts/check-feature-docs.sh --strict workflow/claude-skills`; `bash .ai/scripts/check-features.sh --no-write`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-07 — audit mesh
- Intent : traiter le stale artificiel signalé par l'audit 2026-07-07.
- Changement : `touches:` ne prend plus tout `template/.ai/workflows/**`; les workflows internes réellement consommés par le catalogue `/aic*` sont listés en `touches_shared`.
- Décision : un changement de procédure interne ne réouvre cette fiche que s'il change le catalogue ou le routage public des skills Claude.
- Validation prévue : `check-features --no-write`, `check-feature-docs --strict workflow/claude-skills`, `check-feature-coverage --strict`, freshness finale du delta.

## 2026-08-07 12:35 — auto
- Fichiers modifiés :
  - .claude/skills/aic-review/workflow.md
  - .claude/skills/aic-ship/workflow.md
  - template/.claude/skills/aic-review/workflow.md.jinja
  - template/.claude/skills/aic-ship/workflow.md.jinja

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - .claude/skills/aic-frame/workflow.md
  - template/.claude/skills/aic-frame/workflow.md.jinja

## 2026-09-07 — restitution commune, workflow/agent-behavior

- Présentation des réponses et questions alignée dans les workflows Claude/Codex et leurs templates. Le catalogue, le routage et les procédures internes restent inchangés.
- Validation portée par workflow/agent-behavior : check-shims, check-skills-parity, rendu Copier et gate documentaire.

## 2026-09-15 11:49 — auto
- Fichiers modifiés :
  - .claude/skills/aic-review/workflow.md

## 2026-11-24 — `aic-ship` lance la dérive et l'hygiène du texte (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (`.agents` et `.claude`, gabarits compris, copies identiques) : `check-dogfood-drift.sh` et `check-text-hygiene.sh`, gardés par l'existence du script (dépôt source seulement) ; échec, y compris « copier introuvable », ⇒ NO-GO. Constat de la relecture Codex : sans cela, la dérive retirée de « Modification vérifiée » n'était pas garantie sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` aligné sur la validation complète (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (quatre copies identiques) : ajout de `check-skills-parity.sh`, `check-agent-config.sh` et `check-feature-docs.sh --strict <scope/id>` (fiche principale du delta), constat de la deuxième relecture Codex : ces protections, retirées de « Modification vérifiée », n'étaient pas garanties sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` applique les Phases 1 à 3 de la gate (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Troisième relecture Codex : une liste partielle de contrôles dans `aic-ship` laissait passer des cas que la validation complète refuse (fiche `done` incomplète, orphelin en mode strict, blocages déclarés). L'étape 2 applique maintenant les Phases 1 à 3 de `.ai/workflows/quality-gate.md` avec `<scope/id>`, comme `feature-done` ; la liste ajoutée plus tôt le même jour est retirée (doublon). Les entrées précédentes du jour qui parlaient d'« alignement » sont dépassées par celle-ci.
