#!/bin/bash
# aic-dev-probe.sh — Sélectionne un agent/modèle de revue par appel réel.
# Usage : bash .ai/scripts/aic-dev-probe.sh [--level=trivial|standard|risky] [--author=claude|codex] [--root=<dépôt>] [--for-adverse]

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

root="." level="standard" author="" for_adverse=0
for arg in "$@"; do
  case "$arg" in
    --root=*) root="${arg#*=}" ;;
    --level=*) level="${arg#*=}" ;;
    --author=*) author="${arg#*=}" ;;
    --for-adverse) for_adverse=1 ;;
    -h|--help) sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "aic-dev-probe.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
case "$level" in trivial|standard|risky) ;; *) echo "aic-dev-probe.sh : niveau invalide '$level'" >&2; exit 2 ;; esac
case "$author" in ''|claude|codex) ;; *) echo "aic-dev-probe.sh : auteur invalide '$author'" >&2; exit 2 ;; esac
root="$(cd "$root" 2>/dev/null && pwd)" || { echo "aic-dev-probe.sh : dépôt introuvable '$root'" >&2; exit 2; }

cockpit="$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT "$root")"
cockpit_available=0 cockpit_contract=""
if [[ -n "$cockpit" ]]; then
  case "$cockpit" in "~"|"~/"*) cockpit="$HOME${cockpit#\~}" ;; /*) ;; *) cockpit="$root/$cockpit" ;; esac
  if [[ -x "$cockpit/bin/ai-debate" ]]; then
    cockpit_contract="$(cd "$cockpit" && bin/ai-debate contract-version 2>/dev/null | head -1 || true)"
    [[ "$cockpit_contract" == "ai-debate-contract 1" ]] && cockpit_available=1
  fi
fi

legacy_codex="$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root")"
legacy_claude="$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root")"

probe_call() {
  local candidate_agent="$1" candidate_args="$2" out rc=0
  local -a args=()
  if [[ "$candidate_agent" == codex ]]; then
    args+=(--codex-args "$candidate_args")
  elif project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root"; then
    args+=(--codex-args "$legacy_codex")
  fi
  if [[ "$candidate_agent" == claude ]]; then
    args+=(--claude-args "$candidate_args")
  elif project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root"; then
    args+=(--claude-args "$legacy_claude")
  fi
  out="$(cd "$cockpit" && bin/ai-debate run 0000 --probe-only --allow-real-agents \
    "${args[@]+"${args[@]}"}")" || rc=$?
  printf '%s\n' "$out"
  return "$rc"
}

probe_tmp=""
if [[ "$cockpit_available" -eq 0 ]]; then
  probe_tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-probe-direct.XXXXXX")" || {
    echo "aic-dev-probe.sh : impossible de créer le dossier temporaire de sonde" >&2
    exit 2
  }
  trap 'rm -rf "$probe_tmp"' EXIT
fi

probe_first_detail() {
  awk '
    /[^[:space:]]/ {
      gsub(/[[:space:]]+/, " ")
      sub(/^ /, ""); sub(/ $/, "")
      print substr($0, 1, 240)
      exit
    }
  ' "$@"
}

probe_rejection_marker() {
  awk '
    {
      low = tolower($0)
      if (low ~ /not supported/ || $0 ~ /(^|[^0-9])401([^0-9]|$)/) {
        gsub(/[[:space:]]+/, " ")
        sub(/^ /, ""); sub(/ $/, "")
        print substr($0, 1, 240)
        exit
      }
    }
  ' "$@"
}

probe_cli_in_root() {
  local candidate_agent="$1" model="$2" effort="$3" out="$4" log="$5"
  cd "$root" && invoke_readonly_agent "$candidate_agent" \
    "Réponds uniquement par OK." "$model" "$effort" "$out" "$log"
}

# Sonde directe quand le cockpit est absent ou introuvable. La commande est la
# même primitive en lecture seule que celle d'adverse-review.sh.
probe_agent_cli() {
  local candidate_agent="$1" model="$2" effort="$3" out log rc=0 marker detail
  out="$probe_tmp/response"; log="$probe_tmp/log"
  : > "$out"; : > "$log"
  if ! command -v "$candidate_agent" >/dev/null 2>&1; then
    printf 'binaire absent : %s introuvable dans le PATH\n' "$candidate_agent"
    return 1
  fi
  run_supervised 120 probe_cli_in_root "$candidate_agent" "$model" "$effort" "$out" "$log" || rc=$?
  marker="$(probe_rejection_marker "$out" "$log")"
  if [[ -n "$marker" ]]; then
    printf '%s\n' "$marker"
    return 1
  fi
  if [[ "$rc" -eq 124 || "$rc" -eq 142 ]]; then
    printf 'délai dépassé (120 s)\n'
    return 1
  fi
  if [[ "$rc" -ne 0 ]]; then
    detail="$(probe_first_detail "$log" "$out")"
    printf 'appel en échec (code %s)%s\n' "$rc" "${detail:+ — $detail}"
    return 1
  fi
  if ! grep -q '[^[:space:]]' "$out" 2>/dev/null; then
    printf 'sortie vide\n'
    return 1
  fi
  printf 'ok\n'
}

selected_agent="" selected_model="" selected_effort="" failures="" selection_failures=""
ok_claude_model="" ok_claude_effort="" ok_codex_model="" ok_codex_effort=""
key="review_$level"
legacy=0 legacy_configured=0
if ! project_config_has debate "$key" "" "$root" && {
  project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root" ||
  project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root";
}; then legacy_configured=1; fi
# Le cockpit peut sonder des arguments opaques ; la revue adverse reçoit des
# triples explicites. Ne jamais remplacer un modèle sondé par le défaut de la CLI.
if [[ "$legacy_configured" -eq 1 && "$for_adverse" -eq 1 ]]; then
  echo "AIC_DEV_PROBE: unavailable level=$level remediation=arguments historiques opaques sans modèle qualifié pour la revue adverse ; configurer debate.$key"
  exit 40
fi
if [[ "$legacy_configured" -eq 1 && "$cockpit_available" -eq 0 ]]; then
  echo "AIC_DEV_PROBE: unavailable level=$level remediation=arguments historiques opaques sans cockpit compatible ; configurer debate.$key"
  exit 40
fi
[[ "$legacy_configured" -eq 0 ]] || legacy=1

if [[ "$legacy" -eq 1 ]]; then
  legacy_args=()
  if project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$root"; then legacy_args+=(--codex-args "$legacy_codex"); fi
  if project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$root"; then legacy_args+=(--claude-args "$legacy_claude"); fi
  probe_out=""; probe_rc=0
  probe_out="$(cd "$cockpit" && bin/ai-debate run 0000 --probe-only --allow-real-agents \
    "${legacy_args[@]+"${legacy_args[@]}"}")" || probe_rc=$?
  printf '%s\n' "$probe_out"
  claude_line="$(printf '%s\n' "$probe_out" | sed -n '/^PROBE claude:/p' | head -1)"
  codex_line="$(printf '%s\n' "$probe_out" | sed -n '/^PROBE codex:/p' | head -1)"
  if [[ "$claude_line" == "PROBE claude: ok"* ]]; then ok_claude_model="legacy"; ok_claude_effort="legacy"; fi
  if [[ "$codex_line" == "PROBE codex: ok"* ]]; then ok_codex_model="legacy"; ok_codex_effort="legacy"; fi
  if [[ -n "$ok_claude_model" ]]; then selected_agent="claude"; selected_model="legacy"; selected_effort="legacy"
  elif [[ -n "$ok_codex_model" ]]; then selected_agent="codex"; selected_model="legacy"; selected_effort="legacy"; fi
  [[ "$claude_line" == "PROBE claude: ok"* || -z "$claude_line" ]] || failures="${claude_line#PROBE claude: }"
  if [[ "$codex_line" != "PROBE codex: ok"* && -n "$codex_line" ]]; then
    [[ -z "$failures" ]] || failures+=" ; "
    failures+="${codex_line#PROBE codex: }"
  fi
  selection_failures="$failures"
else
  candidates="$(debate_review_candidates "$level" "$root")" || exit $?
  [[ -n "$candidates" ]] || {
    echo "AIC_DEV_PROBE: unavailable level=$level remediation=configurer au moins un candidat debate.$key"
    exit 40
  }
  while IFS= read -r candidate; do
    [[ -n "$candidate" ]] || continue
    IFS='|' read -r agent model effort extra <<< "$candidate"
    if [[ -n "${extra:-}" || ! "$agent" =~ ^(claude|codex)$ || ! "$model" =~ ^[A-Za-z0-9._:-]+$ || ! "$effort" =~ ^(none|low|medium|high|xhigh|max|ultra)$ ]]; then
      echo "aic-dev-probe.sh : candidat invalide '$candidate' (agent|modèle|effort attendu)" >&2
      exit 2
    fi
    probe_out=""; probe_rc=0
    if [[ "$cockpit_available" -eq 1 ]]; then
      args="$(debate_candidate_args "$agent" "$model" "$effort")" || exit $?
      probe_out="$(probe_call "$agent" "$args")" || probe_rc=$?
      line="$(printf '%s\n' "$probe_out" | sed -n "/^PROBE $agent:/p" | head -1)"
    else
      detail="$(probe_agent_cli "$agent" "$model" "$effort")" || probe_rc=$?
      if [[ "$probe_rc" -eq 0 ]]; then line="PROBE $agent: ok"
      else line="PROBE $agent: $detail"; fi
    fi
    if [[ "$line" == "PROBE $agent: ok"* ]]; then
      echo "PROBE_CANDIDATE $agent $model $effort: ok"
      if [[ -z "$selected_agent" ]]; then
        selected_agent="$agent"; selected_model="$model"; selected_effort="$effort"
        selection_failures="$failures"
      fi
      if [[ "$agent" == claude && -z "$ok_claude_model" ]]; then ok_claude_model="$model"; ok_claude_effort="$effort"; fi
      if [[ "$agent" == codex && -z "$ok_codex_model" ]]; then ok_codex_model="$model"; ok_codex_effort="$effort"; fi
    else
      detail="${line#PROBE $agent: }"
      [[ -n "$detail" ]] || detail="appel en échec (code $probe_rc)"
      echo "PROBE_CANDIDATE $agent $model $effort: refused — $detail"
      if [[ -n "$failures" ]]; then failures="$failures ; "; fi
      failures+="$agent $model refusé : $detail"
    fi
  done <<< "$candidates"
fi

if [[ -z "$selected_agent" ]]; then
  echo "AIC_DEV_PROBE: unavailable level=$level remediation=${failures:-aucun agent disponible ; vérifier les CLI, modèles et authentifications}"
  exit 40
fi

reviewer_agent="$selected_agent" reviewer_model="$selected_model" reviewer_effort="$selected_effort"
if [[ "$author" == codex && -n "$ok_claude_model" ]]; then
  reviewer_agent="claude"; reviewer_model="$ok_claude_model"; reviewer_effort="$ok_claude_effort"
elif [[ "$author" == claude && -n "$ok_codex_model" ]]; then
  reviewer_agent="codex"; reviewer_model="$ok_codex_model"; reviewer_effort="$ok_codex_effort"
fi
crossed="unknown"
if [[ -n "$author" ]]; then if [[ "$reviewer_agent" == "$author" ]]; then crossed="no"; else crossed="yes"; fi; fi
available=""
[[ -z "$ok_claude_model" ]] || available="claude:$ok_claude_model:$ok_claude_effort"
if [[ -n "$ok_codex_model" ]]; then [[ -z "$available" ]] || available+=","; available+="codex:$ok_codex_model:$ok_codex_effort"; fi
reason="premier candidat disponible"; [[ -z "$selection_failures" ]] || reason="$selection_failures"
printf 'AIC_DEV_PROBE: ok level=%s selected=%s:%s:%s reviewer=%s:%s:%s crossed=%s available=%s reason=%s\n' \
  "$level" "$selected_agent" "$selected_model" "$selected_effort" \
  "$reviewer_agent" "$reviewer_model" "$reviewer_effort" "$crossed" "$available" "$reason"
