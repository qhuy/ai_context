---
id: agent-model-guard
scope: workflow
title: Garde-fou du modèle des sous-agents (Claude Code)
status: done
type: feature
description: "Hook PreToolUse(Agent) qui refuse une délégation lancée sans paramètre model, pour que le sous-agent n'hérite pas par omission du modèle de la session."
depends_on:
  - workflow/agent-behavior
  - workflow/subagent-contract
  - workflow/codex-hooks-parity
touches:
  - .ai/scripts/agent-model-guard.sh
  - template/.ai/scripts/agent-model-guard.sh.jinja
  - tests/unit/test-agent-model-guard.sh
touches_shared:
  - .claude/settings.json
  - template/.claude/settings.json.jinja
  - README.md
product: {}
keywords:
  - délégation sans model
  - sous-agent hérite du modèle de la session
  - paramètre model de l'outil Agent
  - refus de délégation
  - modèle le moins cher qui tient
  - fork hérite du modèle parent
  - AIC_AGENT_MODEL_GUARD=off
  - consommation Opus par oubli
  - hook PreToolUse Agent
  - Codex sans équivalent
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: done
  step: "hook, déclaration Claude, test unitaire et documentation livrés (v1.16.0) ; efficacité à confirmer à l'usage"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir si Claude Code change le protocole PreToolUse ou si un équivalent Codex devient possible"
  updated: 2026-10-28
---

# Garde-fou du modèle des sous-agents (Claude Code)

## Résumé

Quand Claude Code délègue une tâche à un sous-agent avec l'outil `Agent` sans préciser le paramètre `model`, le sous-agent reprend le modèle de la session, souvent le plus cher. Un hook `PreToolUse` sur l'outil `Agent` refuse cet appel et demande de le relancer avec un `model` explicite, choisi et annoncé.

## Objectif

La règle « barreau le moins cher qui tient » existe déjà dans `.ai/agent/response-style.md` (`workflow/agent-behavior`) mais rien ne la faisait respecter. Mesure du 2026-10-27 sur un projet consommateur : quatre délégations d'implémentation lancées par oubli sans `model` ont pesé environ 30 % de la consommation de la journée. Le hook transforme l'oubli en refus immédiat et explicite, sans attendre une revue humaine.

## Périmètre

### Inclus

- `agent-model-guard.sh` : lit l'entrée JSON du hook sur stdin et refuse l'appel quand `tool_name` vaut `Agent`, que le type n'est pas `fork` et que `tool_input.model` est absent, vide ou blanc.
- Déclaration comme entrée `PreToolUse` à matcher `Agent` dans `.claude/settings.json` (et son modèle Jinja), ajoutée sans rien retirer.
- Échappatoire explicite : variable d'environnement `AIC_AGENT_MODEL_GUARD=off` (ou `0`, `false`, `no`), sur le modèle de `AIC_DOC_GATE=off`.
- Test unitaire `tests/unit/test-agent-model-guard.sh`.

### Hors périmètre

- **Codex** : aucun équivalent de ce hook n'est livré. Les sous-agents Codex restent couverts par la seule consigne de `.ai/agent/response-style.md` et par `.codex/hooks.json` tel que décrit dans `workflow/codex-hooks-parity`.
- **Choix du modèle à la place de l'agent** : le hook ne décide jamais du modèle, il impose seulement qu'un choix soit fait et annoncé.
- **Contrôle de la valeur de `model`** : toute valeur non vide est acceptée (alias ou identifiant complet).
- Cursor, Copilot, Gemini : pas de hooks, rien à faire.

### Granularité / nommage

Une surface = un hook de refus sur une seule condition. Distinct de `workflow/agent-behavior` (la règle, en texte) et de `workflow/subagent-contract` (le contrat de briefing des sous-agents) : la fiche ne porte que le contrôle déterministe.

## Invariants

- **Seul cas de refus** : outil `Agent`, type différent de `fork`, `model` absent ou vide. Tout le reste passe sans sortie, code 0.
- **Jamais de code de sortie non nul** : le refus passe par le JSON `permissionDecision: deny` sur stdout, code 0.
- **Fail-open** : `jq` absent, entrée vide, JSON invalide ou terminal interactif donnent `exit 0` sans bloquer. On ne casse pas la session d'un développeur pour un outil manquant.
- **Un fork est exempté** : il hérite toujours du modèle parent et ignore `model`, exiger le paramètre n'aurait aucun effet.
- **Read-only** : aucune écriture.

## Décisions

- **Refus plutôt que rappel** : un rappel advisory (`additionalContext`) a le même défaut que la règle texte, il peut être ignoré. Le refus est cheap : l'agent relance l'appel avec le paramètre.
- **Nouvelle fiche plutôt qu'extension de `agent-behavior`** : cette dernière porte la règle et les consignes de rédaction (`.ai/agent/**`) ; le hook a son propre cycle de vie (script, déclaration, test), comme `feature-consolidation-nudge` pour la consolidation des fiches.
- **Sonnet par défaut dans le message** : c'est le barreau qui tient implémentation d'un lot cadré, recherche et rédaction ; `opus` seulement sur une raison nommée. Aligné sur `.ai/agent/response-style.md`.
- **Nom de variable `AIC_AGENT_MODEL_GUARD`** : même famille que `AIC_DOC_GATE`, même ensemble de valeurs d'arrêt (`off|0|false|no`). Toute autre valeur laisse le garde actif.
- **Source de `_lib.sh`** : comme les autres hooks, pour bénéficier du correctif `jq -b` des environnements Windows (Git Bash, MSYS2, Cygwin).
- **Texte du refus en français** : langue de restitution du projet ; il cite la règle et l'échappatoire.

## Comportement attendu

1. `PreToolUse(Agent)` : Claude Code envoie `{tool_name, tool_input}` sur stdin.
2. Sortie immédiate (code 0, rien sur stdout) si `AIC_AGENT_MODEL_GUARD` vaut `off|0|false|no`, si `jq` est absent, si l'entrée est vide, si l'outil n'est pas `Agent`, si `subagent_type` vaut `fork`, ou si `model` est renseigné.
3. Sinon, imprime `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"…"}}` et sort avec le code 0. Claude Code annule l'appel et affiche le motif à l'agent, qui relance avec `model` explicite.

## Contrats

- Entrée : payload `PreToolUse` JSON sur stdin (`tool_name`, `tool_input.subagent_type`, `tool_input.model`).
- Sortie : rien, ou le JSON de refus ci-dessus. Code de sortie 0 dans tous les cas.
- Déclaration : `{"matcher": "Agent", "hooks": [{"type": "command", "command": "bash .ai/scripts/agent-model-guard.sh", "timeout": 5}]}`, présente seulement là où `.claude/` est rendu (Claude sélectionné).
- Opt-out : `export AIC_AGENT_MODEL_GUARD=off` dans l'environnement qui lance Claude Code.

## Validation

`tests/unit/test-agent-model-guard.sh` (découvert par `tests/run-unit-tests.sh`) :
1. Sans `model` : refus, motif qui cite `model`, `sonnet` et `response-style.md`.
2. `model` vide ou blanc : refus.
3. `model` renseigné : rien.
4. `subagent_type: fork` sans `model` : rien.
5. Autre outil : rien.
6. `AIC_AGENT_MODEL_GUARD=off|0|false|no` : rien ; `on` : refus.
7. Entrée vide ou JSON invalide : rien, code 0.
8. `jq` absent (PATH réduit) : rien, code 0.

Preuves de clôture 2026-10-28 : voir le worklog.

## Risques

- **Contournement par une valeur fantaisiste** : `model: "x"` passe le garde. Le hook garantit qu'un choix a été fait, pas qu'il est bon.
- **Protocole PreToolUse de Claude Code** : le refus repose sur `permissionDecision: deny` dans `hookSpecificOutput`. Si le protocole change, le hook devient silencieusement inopérant (fail-open) ; le test vérifie la forme de la sortie, pas son effet dans Claude Code.
- **Friction** : un appel refusé coûte un tour. Atténué par un message qui dit exactement quoi faire.
- **Parité Codex absente** : un développeur Codex n'a aucune protection équivalente.

## Cross-refs

- `workflow/agent-behavior` : porte la règle « barreau le moins cher qui tient » que ce hook fait respecter.
- `workflow/subagent-contract` : contrat de délégation (briefing, preuves).
- `workflow/codex-hooks-parity` : périmètre des hooks Codex ; ce garde-fou n'y figure pas.
- `workflow/feature-consolidation-nudge` : même famille (hook `PreToolUse` Claude-only à early-exit), advisory là où celui-ci refuse.
- `workflow/stop-turn-doc-gate` : origine de la convention d'échappatoire `AIC_*=off`.

## Historique / décisions

- 2026-10-28 : création et livraison (v1.16.0). Cadrage à partir de la mesure du 2026-10-27 (environ 30 % de la consommation d'une journée dans quatre délégations sans `model`). Hook refus, échappatoire `AIC_AGENT_MODEL_GUARD=off`, fail-open sans `jq`, fork exempté, pas d'équivalent Codex.
