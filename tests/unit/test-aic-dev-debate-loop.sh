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
    n="$(cat "$root/count" 2>/dev/null || echo 0)"; n=$((n + 1)); printf '%s\n' "$n" > "$root/count"
    ;;
  status)
    if [[ "${BAD_STATUS:-0}" -eq 1 ]]; then printf '{}\n'; exit 0; fi
    n="$(cat "$root/count" 2>/dev/null || echo 0)"
    if [[ "$n" -eq 1 ]]; then printf '{"contract":1,"outcome":"awaiting_judge","next_agent":"codex"}\n';
    else printf '{"contract":1,"outcome":"in_progress","next_agent":"claude"}\n'; fi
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

rm -f "$tmp/cockpit/count"
rc=0
(cd "$tmp/project" && BAD_STATUS=1 bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude --state-file="$tmp/state" >/dev/null) || rc=$?
[[ "$rc" -eq 1 ]]

rc=0
(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=--option --author=claude --state-file="$tmp/state" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]
echo "PASS: aic-dev-debate-loop"
