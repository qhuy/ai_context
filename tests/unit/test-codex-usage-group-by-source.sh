#!/bin/bash
# test-codex-usage-group-by-source.sh — product/agent-efficacy-benchmark.
#
# `codex-usage.sh --group-by-source` doit tourner sous le bash du système
# (bash 3.2 sur macOS : pas de `declare -A`) et regrouper les rollouts par
# `thread_source` avec des compteurs exacts, sans dédoublonner à tort.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-codex-usage.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "⏭️  test-codex-usage-group-by-source SKIP (jq absent)"; exit 0; }

rollout() {
  # $1 fichier, $2 thread_source, $3 input, $4 cache, $5 output, $6 response_id
  {
    printf '{"type":"session_meta","payload":{"id":"%s","thread_source":"%s","cwd":"/x"}}\n' "$6" "$2"
    printf '{"type":"turn_context","payload":{"model":"m","effort":"low"}}\n'
    printf '{"type":"token_usage_record","payload":{"response_id":"%s","usage":{"input_tokens":%d,"cached_input_tokens":%d,"output_tokens":%d},"thread_token_usage":{"input_tokens":%d,"cached_input_tokens":%d,"output_tokens":%d}}}\n' \
      "$6" "$3" "$4" "$5" "$3" "$4" "$5"
  } > "$1"
}

rollout "$tmp/u.jsonl" user 1000 800 50 r-user
rollout "$tmp/s1.jsonl" subagent 2000 1500 70 r-s1
rollout "$tmp/s2.jsonl" subagent 3000 2500 80 r-s2

out="$(bash "$repo_root/.ai/scripts/codex-usage.sh" --group-by-source "$tmp/u.jsonl" "$tmp/s1.jsonl" "$tmp/s2.jsonl" 2>&1)" \
  || fail "le regroupement doit réussir sous $BASH_VERSION : $out"

grep -q '=== thread_source=subagent' <<< "$out" || fail "bucket subagent attendu : $out"
grep -q '=== thread_source=user' <<< "$out" || fail "bucket user attendu : $out"
[[ "$(grep -c '=== thread_source=' <<< "$out")" -eq 2 ]] || fail "exactement deux buckets attendus : $out"

sub="$(awk '/thread_source=subagent/{p=1;next} /thread_source=/{p=0} p' <<< "$out")"
grep -q 'appels=2 ' <<< "$sub" || fail "bucket subagent : 2 appels attendus : $sub"
grep -q 'input=5000 ' <<< "$sub" || fail "bucket subagent : input=5000 attendu : $sub"
grep -q 'hors_cache=1000 ' <<< "$sub" || fail "bucket subagent : hors_cache=1000 attendu : $sub"
grep -q 'sorties=150 ' <<< "$sub" || fail "bucket subagent : sorties=150 attendu : $sub"

usr="$(awk '/thread_source=user/{p=1;next} /thread_source=/{p=0} p' <<< "$out")"
grep -q 'appels=1 ' <<< "$usr" || fail "bucket user : 1 appel attendu : $usr"
grep -q 'input=1000 ' <<< "$usr" || fail "bucket user : input=1000 attendu : $usr"

grep -q 'declare' <<< "$out" && fail "aucune erreur declare attendue : $out"

echo "✅ test-codex-usage-group-by-source PASS"
