#!/bin/bash
# aic-dev-probe.sh — Sonde les deux agents AI Debate avec la configuration du dépôt.
# Usage : bash .ai/scripts/aic-dev-probe.sh [--root=<dépôt>]

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

root="."
for arg in "$@"; do
  case "$arg" in
    --root=*) root="${arg#*=}" ;;
    -h|--help) sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "aic-dev-probe.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
root="$(cd "$root" 2>/dev/null && pwd)" || { echo "aic-dev-probe.sh : dépôt introuvable '$root'" >&2; exit 2; }

cockpit="$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT "$root")"
[[ -n "$cockpit" ]] || { echo "aic-dev-probe.sh : cockpit non configuré" >&2; exit 2; }
case "$cockpit" in
  "~"|"~/"*) cockpit="$HOME${cockpit#\~}" ;;
  /*) ;;
  *) cockpit="$root/$cockpit" ;;
esac
[[ -x "$cockpit/bin/ai-debate" ]] || { echo "aic-dev-probe.sh : $cockpit/bin/ai-debate introuvable ou non exécutable" >&2; exit 2; }

codex_args="$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root")"
claude_args="$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root")"
agent_args=()
if project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root"; then agent_args+=(--codex-args "$codex_args"); fi
if project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root"; then agent_args+=(--claude-args "$claude_args"); fi

(cd "$cockpit" && bin/ai-debate run 0000 --probe-only --allow-real-agents \
  "${agent_args[@]+"${agent_args[@]}"}")
