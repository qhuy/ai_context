#!/bin/bash
# aic-dev-debate-loop.sh — Joue un débat tour par tour et s'arrête au renvoi du juge.
# Usage : bash .ai/scripts/aic-dev-debate-loop.sh --discussion=<id> --author=<claude|codex> --state-file=<fichier> [--first-agent=<agent>] [--first-prev=<issue>] [--codex-model=<m>] [--codex-effort=<n>] [--claude-model=<m>] [--claude-effort=<n>] [--status-file=<fichier>] [--root=<dépôt>]

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

discussion="" author="" state_file="" first_agent="" first_prev="" status_file="" root="."
codex_model="" codex_effort="none" claude_model="" claude_effort="none"
for arg in "$@"; do
  case "$arg" in
    --discussion=*) discussion="${arg#*=}" ;;
    --author=*) author="${arg#*=}" ;;
    --state-file=*) state_file="${arg#*=}" ;;
    --first-agent=*) first_agent="${arg#*=}" ;;
    --first-prev=*) first_prev="${arg#*=}" ;;
    --codex-model=*) codex_model="${arg#*=}" ;;
    --codex-effort=*) codex_effort="${arg#*=}" ;;
    --claude-model=*) claude_model="${arg#*=}" ;;
    --claude-effort=*) claude_effort="${arg#*=}" ;;
    --status-file=*) status_file="${arg#*=}" ;;
    --root=*) root="${arg#*=}" ;;
    -h|--help) sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "aic-dev-debate-loop.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
[[ "$discussion" =~ ^[0-9A-Za-z][0-9A-Za-z._-]*$ && "$author" =~ ^(claude|codex)$ && -n "$state_file" ]] || {
  echo "aic-dev-debate-loop.sh : --discussion, --author et --state-file sont requis" >&2; exit 2;
}
[[ -z "$first_agent" || "$first_agent" =~ ^(claude|codex)$ ]] || { echo "aic-dev-debate-loop.sh : --first-agent invalide" >&2; exit 2; }
[[ -z "$first_prev" || "$first_prev" =~ ^(in_progress|awaiting_judge)$ ]] || { echo "aic-dev-debate-loop.sh : --first-prev invalide" >&2; exit 2; }
# `legacy` désignait les anciennes clés opaques ; la sonde ne l'annonce plus
# (refus en code 40 sans debate.review_<niveau>). Le modèle et l'effort sont
# refusés de la même façon, avant tout appel : jamais `-m legacy`.
for value in "$codex_model" "$codex_effort" "$claude_model" "$claude_effort"; do
  [[ "$value" != legacy ]] || {
    echo "aic-dev-debate-loop.sh : valeur legacy refusée ; configurer debate.review_<niveau> et transmettre le triple qualifié annoncé par aic-dev-probe.sh" >&2; exit 2;
  }
done
for effort in "$codex_effort" "$claude_effort"; do
  [[ "$effort" =~ ^(none|low|medium|high|xhigh|max|ultra)$ ]] || { echo "aic-dev-debate-loop.sh : effort invalide '$effort'" >&2; exit 2; }
done
root="$(cd "$root" 2>/dev/null && pwd)" || { echo "aic-dev-debate-loop.sh : dépôt introuvable '$root'" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "aic-dev-debate-loop.sh : jq est requis" >&2; exit 2; }

state_parent="$(dirname "$state_file")"
[[ -d "$state_parent" ]] || { echo "DEBATE_LOOP: error reason=state-parent-absent played=0 run_rc=0"; exit 1; }
[[ -f "$state_file" && -r "$state_file" ]] || { echo "DEBATE_LOOP: error reason=state-illisible played=0 run_rc=0"; exit 1; }
[[ -w "$state_file" && -w "$state_parent" ]] || { echo "DEBATE_LOOP: error reason=state-non-inscriptible played=0 run_rc=0"; exit 1; }

cockpit="$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT "$root")"
case "$cockpit" in "~"|"~/"*) cockpit="$HOME${cockpit#\~}" ;; /*|[A-Za-z]:[\\/]*) ;; *) cockpit="$root/$cockpit" ;; esac
[[ -x "$cockpit/bin/ai-debate" ]] || { echo "aic-dev-debate-loop.sh : cockpit injoignable" >&2; exit 2; }
codex_args="$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root")"
claude_args="$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root")"
[[ -z "$codex_model" ]] || codex_args="$(debate_candidate_args codex "$codex_model" "$codex_effort")"
[[ -z "$claude_model" ]] || claude_args="$(debate_candidate_args claude "$claude_model" "$claude_effort")"
agent_args=()
if [[ -n "$codex_model" ]] || project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root"; then agent_args+=(--codex-args "$codex_args"); fi
if [[ -n "$claude_model" ]] || project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root"; then agent_args+=(--claude-args "$claude_args"); fi
max_turns="$(debate_max_turns "$root")"
timeout="$(debate_timeout_seconds "$root")"

tmp_status=0
if [[ -z "$status_file" ]]; then status_file="$(mktemp "${TMPDIR:-/tmp}/aic-dev-status.XXXXXX")" || exit 2; tmp_status=1; fi
before_status="$(mktemp "${TMPDIR:-/tmp}/aic-dev-status-before.XXXXXX")" || exit 2
cleanup() { rm -f "$before_status"; [[ "$tmp_status" -eq 0 ]] || rm -f "$status_file"; }
trap cleanup EXIT

state_set() {
  local key="$1" value="$2" tmp
  tmp="$(mktemp "${state_file}.XXXXXX")" || return 1
  if ! awk -F= -v key="$key" '$1 != key { print }' "$state_file" 2>/dev/null > "$tmp" ||
     ! printf '%s=%s\n' "$key" "$value" >> "$tmp" ||
     ! mv "$tmp" "$state_file"; then
    rm -f "$tmp"
    return 1
  fi
}

state_write_error() {
  echo "DEBATE_LOOP: error reason=state-ecriture played=$played run_rc=$run_rc"
  exit 1
}

next="${first_agent:-$author}"; prev="$first_prev"; played=0; renvoi=0; outcome=""; run_rc=0
while [[ "$played" -lt "$max_turns" ]]; do
  if [[ -n "$prev" ]] && ! state_set prev_outcome "$prev"; then state_write_error; fi
  if ! (cd "$cockpit" && bin/ai-debate status "$discussion" --json) > "$before_status"; then
    echo "DEBATE_LOOP: error reason=status-initial-illisible played=$played run_rc=0"; exit 1
  fi
  before_iteration="$(jq -er '.iteration | if type == "number" and . >= 0 and floor == . then . else empty end' "$before_status" 2>/dev/null)" || {
    echo "DEBATE_LOOP: error reason=progression-illisible played=$played run_rc=0"; exit 1;
  }
  before_turn="$(jq -er '.last_turn_id | strings' "$before_status" 2>/dev/null)" || {
    echo "DEBATE_LOOP: error reason=progression-illisible played=$played run_rc=0"; exit 1;
  }
  run_rc=0
  (cd "$cockpit" && bin/ai-debate run "$discussion" --next "$next" --max-turns 1 \
    --timeout-seconds "$timeout" --context-mode read-only --allow-real-agents \
    "${agent_args[@]+"${agent_args[@]}"}") || run_rc=$?
  played=$((played + 1))
  if ! (cd "$cockpit" && bin/ai-debate status "$discussion" --json) > "$status_file"; then
    echo "DEBATE_LOOP: error reason=status-illisible played=$played run_rc=$run_rc"; exit 1
  fi
  outcome="$(jq -er '.outcome | strings' "$status_file" 2>/dev/null)" || {
    echo "DEBATE_LOOP: error reason=outcome-illisible played=$played run_rc=$run_rc"; exit 1;
  }
  next="$(jq -er '.next_agent | strings' "$status_file" 2>/dev/null)" || next=""
  after_iteration="$(jq -er '.iteration | if type == "number" and . >= 0 and floor == . then . else empty end' "$status_file" 2>/dev/null)" || {
    echo "DEBATE_LOOP: error reason=progression-illisible played=$played run_rc=$run_rc"; exit 1;
  }
  after_turn="$(jq -er '.last_turn_id | strings' "$status_file" 2>/dev/null)" || {
    echo "DEBATE_LOOP: error reason=progression-illisible played=$played run_rc=$run_rc"; exit 1;
  }
  case "$outcome" in
    in_progress|awaiting_judge)
      if [[ "$after_iteration" -le "$before_iteration" || -z "$after_turn" || "$after_turn" == "$before_turn" ]]; then
        echo "DEBATE_LOOP: error reason=tour-non-progresse played=$played run_rc=$run_rc"; exit 1
      fi
      if [[ "$prev" == awaiting_judge && "$outcome" == in_progress && "$next" == "$author" ]]; then renvoi=1; break; fi
      prev="$outcome"
      ;;
    *) break ;;
  esac
done
if [[ -n "$prev" ]] && ! state_set prev_outcome "$prev"; then state_write_error; fi
printf 'DEBATE_LOOP: outcome=%s next_agent=%s played=%s renvoi=%s run_rc=%s status=%s\n' \
  "$outcome" "${next:--}" "$played" "$renvoi" "$run_rc" "$status_file"
