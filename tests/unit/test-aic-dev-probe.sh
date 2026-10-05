#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-probe.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/.ai/project" "$tmp/cockpit/bin"
cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
printf '%s\n' "$*" >> "$(dirname "$0")/../call.log"
case "$* ${FAKE_MODE:-}" in
  *gpt-5.6-sol*)
    printf 'PROBE claude: structural unavailable - remediation: installer claude\n'
    printf 'PROBE codex: structural model - remediation: choisir un modèle autorisé - detail: not supported\n'
    exit 40 ;;
  *sonnet*)
    printf 'PROBE claude: ok 0.1s\n'
    printf 'PROBE codex: structural unavailable - remediation: installer codex\n'
    exit 40 ;;
  *codex-only*)
    printf 'PROBE claude: structural auth - remediation: reauthentifier claude\n'
    printf 'PROBE codex: ok 0.1s\n'
    exit 40 ;;
  *none*)
    printf 'PROBE claude: structural auth - remediation: reauthentifier claude\n'
    printf 'PROBE codex: structural auth - remediation: reauthentifier codex\n'
    exit 40 ;;
  *)
    printf 'PROBE claude: ok 0.1s\nPROBE codex: ok 0.1s\n' ;;
esac
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"

# Compatibilité : sans table, les arguments historiques sont transmis et un
# seul agent qui répond suffit malgré le code 40 du cockpit.
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m test"\n  claude_args: ""\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" --author=claude)"
grep -qF 'AIC_DEV_PROBE: ok' <<<"$out"
grep -qF 'run 0000 --probe-only --allow-real-agents --codex-args -m test --claude-args ' "$tmp/cockpit/call.log"

out="$(cd "$tmp/project" && FAKE_MODE=codex-only bash "$source_root/.ai/scripts/aic-dev-probe.sh" --author=codex)"
grep -qF 'selected=codex:legacy:legacy' <<<"$out"
grep -qF 'crossed=no' <<<"$out"

# Aucun agent : arrêt 40 et remédiations exactes du cockpit conservées.
rc=0
out="$(cd "$tmp/project" && FAKE_MODE=none bash "$source_root/.ai/scripts/aic-dev-probe.sh" 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]]
grep -qF 'AIC_DEV_PROBE: unavailable' <<<"$out"
grep -qF 'reauthentifier claude' <<<"$out"
grep -qF 'reauthentifier codex' <<<"$out"

# Table ordonnée : le premier modèle refusé ne bloque pas, le second est retenu
# et la raison « not supported » figure dans l'annonce.
printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n    - codex|gpt-5.6-sol|medium\n    - claude|sonnet|medium\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex)"
grep -qF 'PROBE_CANDIDATE codex gpt-5.6-sol medium: refused' <<<"$out"
grep -qF 'selected=claude:sonnet:medium' <<<"$out"
grep -qF 'codex gpt-5.6-sol refusé : structural model' <<<"$out"
grep -qF 'not supported' <<<"$out"

# Liste explicitement vide : aucun agent configuré, remédiation actionnable.
printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
rc=0
out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]]
grep -qF 'configurer au moins un candidat debate.review_standard' <<<"$out"

mv "$tmp/project/.ai/project/config.yml" "$tmp/project/.ai/project/config.yml.off"
rc=0
(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]
echo "PASS: aic-dev-probe"
