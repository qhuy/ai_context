#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-probe.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/.ai/project" "$tmp/cockpit/bin"
cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
printf '%s\n' "$*" > "$(dirname "$0")/../call.log"
printf 'PROBE claude: ok\nPROBE codex: ok\n'
exit "${FAKE_RC:-0}"
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m test"\n  claude_args: ""\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"

out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh")"
grep -qF 'PROBE claude: ok' <<<"$out"
grep -qF 'PROBE codex: ok' <<<"$out"
grep -qF 'run 0000 --probe-only --allow-real-agents --codex-args -m test --claude-args ' "$tmp/cockpit/call.log"

rc=0
(cd "$tmp/project" && FAKE_RC=40 bash "$source_root/.ai/scripts/aic-dev-probe.sh" >/dev/null) || rc=$?
[[ "$rc" -eq 40 ]]
mv "$tmp/project/.ai/project/config.yml" "$tmp/project/.ai/project/config.yml.off"
rc=0
(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]
echo "PASS: aic-dev-probe"
