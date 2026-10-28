#!/bin/bash
# agent-model-guard.sh — Hook PreToolUse(Agent) : refuse une délégation sans modèle.
#
# Quand l'outil `Agent` est appelé sans paramètre `model`, le sous-agent hérite du
# modèle de la session (souvent le plus cher) par simple omission. La règle « barreau
# le moins cher qui tient » existe (.ai/agent/response-style.md) mais rien ne la
# faisait respecter : ce hook refuse l'appel et demande de le relancer avec un
# `model` explicite, choisi et annoncé.
#
# Laisse passer (exit 0, aucune sortie) :
#   - un outil autre que `Agent` ;
#   - `subagent_type: fork` (un fork hérite toujours du modèle parent et ignore `model`) ;
#   - un appel dont `model` est renseigné et non vide ;
#   - AIC_AGENT_MODEL_GUARD=off (ou 0/false/no) : échappatoire explicite ;
#   - `jq` absent, entrée vide ou terminal interactif : on ne casse jamais la session
#     d'un développeur pour un outil manquant (fail-open).
#
# Refuse : JSON {"hookSpecificOutput":{"hookEventName":"PreToolUse",
# "permissionDecision":"deny","permissionDecisionReason":...}} sur stdout, exit 0.
#
# Claude Code uniquement : Codex n'a pas d'équivalent de ce hook (pas d'événement
# avant délégation). La règle reste portée par .ai/agent/response-style.md.
#
# Read-only : aucune écriture.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

# ─── Échappatoire explicite ───
case "${AIC_AGENT_MODEL_GUARD:-on}" in
  off|0|false|no) exit 0 ;;
esac

# Mode hook uniquement (stdin JSON). Sinon no-op.
[[ -t 0 ]] && exit 0
payload="$(cat 2>/dev/null || true)"
[[ -z "$payload" ]] && exit 0
command -v jq >/dev/null 2>&1 || exit 0

tool_name="$(printf '%s' "$payload" | jq -r '.tool_name // ""' 2>/dev/null || echo "")"
[[ "$tool_name" == "Agent" ]] || exit 0

subagent_type="$(printf '%s' "$payload" | jq -r '.tool_input.subagent_type // ""' 2>/dev/null || echo "")"
[[ "$subagent_type" == "fork" ]] && exit 0

model="$(printf '%s' "$payload" | jq -r '.tool_input.model // ""' 2>/dev/null || echo "")"
model="${model//[[:space:]]/}"
[[ -n "$model" ]] && exit 0

reason="Délégation refusée : le paramètre \`model\` est absent, donc le sous-agent hériterait du modèle de la session par simple omission. Relance l'appel avec un \`model\` explicite : sonnet par défaut (implémentation d'un lot cadré, recherche, rédaction) ; opus seulement sur une raison nommée (décision d'architecture, échec répété de vérification). Annonce le modèle choisi et sa raison. Règle : .ai/agent/response-style.md (barreau le moins cher qui tient). Pour désactiver ce garde-fou : AIC_AGENT_MODEL_GUARD=off."

jq -n --arg reason "$reason" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: $reason
  }
}' 2>/dev/null || true
exit 0
