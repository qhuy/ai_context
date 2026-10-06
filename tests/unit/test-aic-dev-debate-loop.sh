#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-loop.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/.ai/project" "$tmp/cockpit/bin"
cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
root="$(dirname "$0")/.."
case "$1" in
  run)
    printf '%s\n' "$*" >> "$root/calls.log"
    if [[ "${UNCHANGED_STATUS:-0}" -ne 1 ]]; then
      n="$(cat "$root/count" 2>/dev/null || echo 0)"; n=$((n + 1)); printf '%s\n' "$n" > "$root/count"
    fi
    exit "${RUN_RC:-0}"
    ;;
  status)
    if [[ "${BAD_STATUS:-0}" -eq 1 ]]; then printf '{}\n'; exit 0; fi
    n="$(cat "$root/count" 2>/dev/null || echo 0)"
    if [[ "${UNCHANGED_STATUS:-0}" -eq 1 ]]; then
      printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":7,"last_turn_id":"0042-t7-codex"}\n'
    elif [[ "${ITERATION_ONLY:-0}" -eq 1 ]]; then
      if [[ "$n" -eq 0 ]]; then iteration=7; else iteration=8; fi
      printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":%s,"last_turn_id":"0042-t7-codex"}\n' "$iteration"
    elif [[ "${TURN_ID_ONLY:-0}" -eq 1 ]]; then
      if [[ "$n" -eq 0 ]]; then turn=0042-t7-codex; else turn=0042-t8-codex; fi
      printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":7,"last_turn_id":"%s"}\n' "$turn"
    elif [[ "${TERMINAL_STATUS:-0}" -eq 1 ]]; then
      if [[ "$n" -eq 0 ]]; then
        printf '{"contract":1,"outcome":"in_progress","next_agent":"codex","iteration":7,"last_turn_id":"0042-t7-claude"}\n'
      else
        printf '{"contract":1,"outcome":"consensus_auto","next_agent":"none","iteration":8,"last_turn_id":"0042-t8-codex"}\n'
      fi
    elif [[ "$n" -eq 0 ]]; then printf '{"contract":1,"outcome":"not_started","next_agent":"","iteration":0,"last_turn_id":""}\n';
    elif [[ "$n" -eq 1 ]]; then printf '{"contract":1,"outcome":"awaiting_judge","next_agent":"codex","iteration":1,"last_turn_id":"0042-t1-claude"}\n';
    else printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":2,"last_turn_id":"0042-t2-codex"}\n'; fi
    ;;
esac
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"
printf 'debate:\n  cockpit_path: "%s"\n  max_turns: 5\n  timeout_seconds: 77\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
printf 'step=review\n' > "$tmp/state"

out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude --state-file="$tmp/state" \
  --codex-model=gpt-6-astra --codex-effort=high --claude-model=opus --claude-effort=high)"
grep -qF 'DEBATE_LOOP: outcome=in_progress next_agent=claude played=2 renvoi=1' <<<"$out"
grep -qF 'run 0042 --next claude --max-turns 1 --timeout-seconds 77 --context-mode read-only --allow-real-agents' "$tmp/cockpit/calls.log"
grep -qF 'run 0042 --next codex --max-turns 1 --timeout-seconds 77 --context-mode read-only --allow-real-agents' "$tmp/cockpit/calls.log"
grep -qF -- '--codex-args -m gpt-6-astra -c model_reasoning_effort=high --claude-args --model opus --effort high' "$tmp/cockpit/calls.log"
grep -qF 'prev_outcome=awaiting_judge' "$tmp/state"

# Un run échoué sans nouveau tour ne peut pas transformer un ancien
# `awaiting_judge` en renvoi de correction.
rm -f "$tmp/cockpit/count"
rc=0
unchanged_out="$(cd "$tmp/project" && UNCHANGED_STATUS=1 RUN_RC=23 \
  bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
  --state-file="$tmp/state" --first-agent=codex --first-prev=awaiting_judge)" || rc=$?
if [[ "$rc" -ne 1 ]]; then
  echo "FAIL: statut inchangé et run_rc=23 accepté (rc=$rc, sortie=$unchanged_out)"
  exit 1
fi
grep -qF 'DEBATE_LOOP: error reason=tour-non-progresse played=1 run_rc=23' <<<"$unchanged_out"
! grep -qF 'renvoi=1' <<<"$unchanged_out"

# Un seul marqueur qui bouge ne suffit pas : un tour réel fait progresser à la
# fois le compteur et l'identifiant du dernier tour agent.
for mode in ITERATION_ONLY TURN_ID_ONLY; do
  rm -f "$tmp/cockpit/count"
  rc=0
  partial_out="$(cd "$tmp/project" && env "$mode=1" RUN_RC=23 \
    bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
    --state-file="$tmp/state" --first-agent=codex --first-prev=awaiting_judge)" || rc=$?
  [[ "$rc" -eq 1 ]]
  grep -qF 'DEBATE_LOOP: error reason=tour-non-progresse played=1 run_rc=23' <<<"$partial_out"
  ! grep -qF 'renvoi=1' <<<"$partial_out"
done

# Le code de `run` ne tranche pas une issue terminale : si un tour a bien été
# persisté, le statut terminal reste la source de vérité.
rm -f "$tmp/cockpit/count"
rc=0
terminal_out="$(cd "$tmp/project" && TERMINAL_STATUS=1 RUN_RC=23 \
  bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
  --state-file="$tmp/state" --first-agent=codex --first-prev=in_progress)" || rc=$?
[[ "$rc" -eq 0 ]]
grep -qF 'DEBATE_LOOP: outcome=consensus_auto next_agent=none played=1 renvoi=0 run_rc=23' <<<"$terminal_out"

rm -f "$tmp/cockpit/count"
rc=0
(cd "$tmp/project" && BAD_STATUS=1 bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude --state-file="$tmp/state" >/dev/null) || rc=$?
[[ "$rc" -eq 1 ]]

rc=0
(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=--option --author=claude --state-file="$tmp/state" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]
echo "PASS: aic-dev-debate-loop"
