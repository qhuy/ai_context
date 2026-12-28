#!/bin/bash
# test-agent-model-guard.sh — workflow/agent-model-guard.
#
# Le hook PreToolUse(Agent) refuse une délégation lancée sans `model` explicite
# (le sous-agent hériterait du modèle de la session) et laisse passer tout le reste :
# autre outil, fork, model renseigné, échappatoire AIC_AGENT_MODEL_GUARD=off, jq absent.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-agent-model-guard.XXXXXX")" || { echo "✗ mktemp a échoué" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

command -v jq >/dev/null 2>&1 || { echo "⚠ jq absent : test ignoré"; exit 0; }

mkdir -p "$tmp/.ai/scripts"
cp "$repo_root/.ai/scripts/agent-model-guard.sh" "$tmp/.ai/scripts/"
cp "$repo_root/.ai/scripts/_lib.sh" "$tmp/.ai/scripts/"
[[ -f "$repo_root/.ai/scripts/_vcs.sh" ]] && cp "$repo_root/.ai/scripts/_vcs.sh" "$tmp/.ai/scripts/"
cd "$tmp"

guard() { printf '%s' "$1" | bash .ai/scripts/agent-model-guard.sh; }

assert_deny() {
  local label="$1" out="$2"
  [[ -n "$out" ]] || fail "$label : un refus était attendu, sortie vide"
  [[ "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.hookEventName')" == "PreToolUse" ]] || fail "$label : hookEventName incorrect"
  [[ "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision')" == "deny" ]] || fail "$label : permissionDecision devrait être deny"
  local reason
  reason="$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecisionReason')"
  case "$reason" in *model*) ;; *) fail "$label : le motif devrait nommer le paramètre model" ;; esac
  case "$reason" in *sonnet*) ;; *) fail "$label : le motif devrait recommander sonnet" ;; esac
  case "$reason" in *response-style.md*) ;; *) fail "$label : le motif devrait citer la règle response-style.md" ;; esac
}

assert_silent() {
  local label="$1" out="$2"
  [[ -z "$out" ]] || fail "$label : aucune sortie attendue, reçu : $out"
}

# Cas 1 : Agent sans model → refus.
out="$(guard '{"tool_name":"Agent","tool_input":{"description":"x","prompt":"y"}}')"
assert_deny "sans model" "$out"

# Cas 2 : Agent avec model vide (ou blanc) → refus.
out="$(guard '{"tool_name":"Agent","tool_input":{"prompt":"y","model":""}}')"
assert_deny "model vide" "$out"
out="$(guard '{"tool_name":"Agent","tool_input":{"prompt":"y","model":"  "}}')"
assert_deny "model blanc" "$out"

# Cas 3 : Agent avec model renseigné → rien.
out="$(guard '{"tool_name":"Agent","tool_input":{"prompt":"y","model":"sonnet"}}')"
assert_silent "model renseigné" "$out"

# Cas 4 : fork sans model → rien (le fork hérite toujours du modèle parent).
out="$(guard '{"tool_name":"Agent","tool_input":{"subagent_type":"fork","prompt":"y"}}')"
assert_silent "fork" "$out"

# Cas 5 : autre outil → rien.
out="$(guard '{"tool_name":"Bash","tool_input":{"command":"ls"}}')"
assert_silent "autre outil" "$out"

# Cas 6 : échappatoire off (et variantes) → rien, même sans model.
for v in off 0 false no; do
  out="$(printf '%s' '{"tool_name":"Agent","tool_input":{"prompt":"y"}}' | AIC_AGENT_MODEL_GUARD="$v" bash .ai/scripts/agent-model-guard.sh)"
  assert_silent "AIC_AGENT_MODEL_GUARD=$v" "$out"
done
# Une valeur inconnue n'est pas une échappatoire.
out="$(printf '%s' '{"tool_name":"Agent","tool_input":{"prompt":"y"}}' | AIC_AGENT_MODEL_GUARD=on bash .ai/scripts/agent-model-guard.sh)"
assert_deny "AIC_AGENT_MODEL_GUARD=on" "$out"

# Cas 7 : entrée vide ou JSON invalide → rien, sortie 0 (ne casse jamais la session).
out="$(guard '')"; assert_silent "entrée vide" "$out"
out="$(guard 'pas du json')"; assert_silent "JSON invalide" "$out"

# Cas 8 : jq absent → rien, sortie 0 (fail-open). PATH réduit à des liens vers les
# outils indispensables, sans jq.
mkdir -p "$tmp/bin-nojq"
for t in bash cat dirname basename env sed grep tr cut head tail sort mktemp rm uname git; do
  p="$(type -P "$t" 2>/dev/null || true)"
  [[ -n "$p" ]] && link_tool "$p" "$tmp/bin-nojq" "$t"
done
PATH="$tmp/bin-nojq" type -P jq >/dev/null 2>&1 && fail "jq absent : le PATH réduit expose encore jq"
set +e
out="$(printf '%s' '{"tool_name":"Agent","tool_input":{"prompt":"y"}}' | PATH="$tmp/bin-nojq" "$tmp/bin-nojq/bash" .ai/scripts/agent-model-guard.sh)"
rc=$?
set -e
[[ "$rc" -eq 0 ]] || fail "jq absent : code de sortie $rc au lieu de 0"
assert_silent "jq absent" "$out"

echo "✅ test-agent-model-guard PASS"
