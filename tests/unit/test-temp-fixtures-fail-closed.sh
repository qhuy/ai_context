#!/bin/bash
# Vérifie qu'un refus de mktemp arrête les tests avant toute écriture de fixture.

set -uo pipefail

cd "$(dirname "$0")/../.." || exit 1
repo_root=$(pwd)
source_mode="${TEMP_FIXTURE_TEST_SOURCE:-worktree}"

case "$source_mode" in
  worktree|HEAD) ;;
  *) echo "source de test inconnue : $source_mode" >&2; exit 2 ;;
esac

copy_source() {
  local source_path="$1" destination="$2"
  if [[ "$source_mode" == "HEAD" ]]; then
    git -C "$repo_root" show "HEAD:$source_path" > "$destination"
  else
    cp "$repo_root/$source_path" "$destination"
  fi
}

snapshot_tree() {
  local root="$1"
  if [[ ! -e "$root" ]]; then
    printf '<absent>\n'
    return 0
  fi
  {
    find "$root" -print
    find "$root" -type f -exec cksum {} \;
  } | LC_ALL=C sort
}

suite_tmp=$(mktemp -d /tmp/aic-temp-fixtures.XXXXXX) || exit 1
cleanup() { rm -rf "$suite_tmp"; }
trap cleanup EXIT

targets=(
  test-review-delta-uncommitted.sh
  test-vcs-provider.sh
  test-context-relevance.sh
  test-stop-hook-idempotence.sh
  test-auto-progress-filter.sh
  test-matcher-multi-level.sh
)

failures=0
for target in "${targets[@]}"; do
  case_dir="$suite_tmp/${target%.sh}"
  fixture="$case_dir/repo"
  caller="$case_dir/caller"
  guard_parent="$case_dir/guard-parent"
  sentinel="$guard_parent/sentinel"
  isolated_home="$case_dir/home"
  isolated_tmp="$case_dir/tmp"
  fake_bin="$case_dir/bin"
  harness="$case_dir/harness"
  mkdir -p "$fixture/tests/unit" "$fixture/.ai/scripts" "$caller" "$sentinel" \
    "$isolated_home" "$isolated_tmp" "$fake_bin" "$harness" || exit 1
  copy_source "tests/unit/$target" "$fixture/tests/unit/$target" || exit 1

  case "$target" in
    test-vcs-provider.sh)
      copy_source ".ai/scripts/_vcs.sh" "$fixture/.ai/scripts/_vcs.sh" || exit 1
      ;;
    test-review-delta-uncommitted.sh|test-auto-progress-filter.sh|test-matcher-multi-level.sh)
      copy_source ".ai/scripts/_lib.sh" "$fixture/.ai/scripts/_lib.sh" || exit 1
      ;;
    test-context-relevance.sh)
      copy_source ".ai/scripts/context-relevance-log.sh" "$fixture/.ai/scripts/context-relevance-log.sh" || exit 1
      copy_source ".ai/scripts/context-relevance-report.sh" "$fixture/.ai/scripts/context-relevance-report.sh" || exit 1
      printf 'journal utilisateur à préserver\n' > "$fixture/.ai/.context-relevance.jsonl"
      ;;
  esac

  printf 'caller intact\n' > "$caller/marker"
  printf 'sentinelle intacte\n' > "$sentinel/marker"
  printf 'home intact\n' > "$isolated_home/marker"
  printf 'tmp intact\n' > "$isolated_tmp/marker"
  : > "$harness/agent-calls.log"

  cat > "$fake_bin/mktemp" <<'FAKE_MKTEMP'
#!/bin/sh
attempt=0
if [ -f "$FAIL_MKTEMP_STATE" ]; then
  IFS= read -r attempt < "$FAIL_MKTEMP_STATE"
fi
attempt=$((attempt + 1))
printf '%s\n' "$attempt" > "$FAIL_MKTEMP_STATE"
if [ "$attempt" -le "${FAIL_MKTEMP_AFTER:-0}" ]; then
  temporary="$TMPDIR/fake-mktemp-$attempt"
  is_directory=false
  for argument in "$@"; do
    [ "$argument" = "-d" ] && is_directory=true
  done
  if [ "$is_directory" = true ]; then
    mkdir "$temporary" || exit 74
  else
    : > "$temporary" || exit 74
  fi
  printf '%s\n' "$temporary"
  exit 0
fi
if [ "$attempt" -eq "$(( ${FAIL_MKTEMP_AFTER:-0} + 1 ))" ]; then
  printf '%s\n' "$FAIL_MKTEMP_TARGET"
fi
exit 73
FAKE_MKTEMP
  cat > "$fake_bin/claude" <<'FAKE_AGENT'
#!/bin/sh
printf '%s\n' "$0 $*" >> "$AGENT_CALL_LOG"
exit 97
FAKE_AGENT
  cp "$fake_bin/claude" "$fake_bin/codex" || exit 1
  chmod +x "$fake_bin/mktemp" "$fake_bin/claude" "$fake_bin/codex" || exit 1

  before_fixture=$(snapshot_tree "$fixture")
  before_caller=$(snapshot_tree "$caller")
  before_parent=$(snapshot_tree "$guard_parent")
  before_sentinel=$(snapshot_tree "$sentinel")
  before_home=$(snapshot_tree "$isolated_home")
  before_tmp=$(snapshot_tree "$isolated_tmp")
  fail_after=0
  [[ "$target" == "test-context-relevance.sh" ]] && fail_after=8
  (
    cd "$caller" || exit 1
    PATH="$fake_bin:/usr/bin:/bin:/usr/sbin:/sbin" \
      HOME="$isolated_home" \
      TMPDIR="$isolated_tmp" \
      FAIL_MKTEMP_STATE="$harness/mktemp.state" \
      FAIL_MKTEMP_TARGET="$sentinel" \
      FAIL_MKTEMP_AFTER="$fail_after" \
      AGENT_CALL_LOG="$harness/agent-calls.log" \
      AI_CONTEXT_ADVERSE_REVIEW=0 \
      AI_CONTEXT_RELEVANCE_DISABLED=1 \
      /bin/bash "$fixture/tests/unit/$target"
  ) > "$harness/output.log" 2>&1
  rc=$?
  after_fixture=$(snapshot_tree "$fixture")
  after_caller=$(snapshot_tree "$caller")
  after_parent=$(snapshot_tree "$guard_parent")
  after_sentinel=$(snapshot_tree "$sentinel")
  after_home=$(snapshot_tree "$isolated_home")
  after_tmp=$(snapshot_tree "$isolated_tmp")
  mutations=""
  [[ "$before_fixture" == "$after_fixture" ]] || mutations="$mutations copie"
  [[ "$before_caller" == "$after_caller" ]] || mutations="$mutations appelant"
  [[ "$before_parent" == "$after_parent" ]] || mutations="$mutations parent"
  [[ "$before_sentinel" == "$after_sentinel" ]] || mutations="$mutations sentinelle"
  [[ "$before_home" == "$after_home" ]] || mutations="$mutations HOME"
  [[ "$before_tmp" == "$after_tmp" ]] || mutations="$mutations TMPDIR"

  if [[ $rc -eq 0 ]]; then
    printf 'FAIL: %s accepte le refus de mktemp (source=%s)\n' "$target" "$source_mode" >&2
    failures=$((failures + 1))
  elif [[ -n "$mutations" ]]; then
    printf 'FAIL: %s modifie:%s après le refus de mktemp (source=%s)\n' \
      "$target" "$mutations" "$source_mode" >&2
    failures=$((failures + 1))
  elif [[ -s "$harness/agent-calls.log" ]]; then
    printf 'FAIL: %s appelle Claude ou Codex après le refus de mktemp (source=%s)\n' \
      "$target" "$source_mode" >&2
    failures=$((failures + 1))
  else
    printf 'PASS: %s refuse mktemp sans écriture parasite ni appel agent (source=%s)\n' \
      "$target" "$source_mode"
  fi
done

if [[ $failures -gt 0 ]]; then
  printf '%s échec(s)\n' "$failures" >&2
  exit 1
fi

echo "OK"
