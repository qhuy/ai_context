#!/bin/bash
# Non-régression : les matchers précompilés gardent la sémantique canonique.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
. .ai/scripts/_lib.sh
review_tmp=$(mktemp -d /tmp/aic-review-stop-probes.XXXXXX) || exit 1
trap 'rm -rf "$review_tmp"' EXIT
plan="$review_tmp/plan.tsv"
diffs=0
cases=0
check_equal() {
  local label="$1" expected="$2" actual="$3" erc="$4" arc="$5"
  cases=$((cases + 1))
  if [[ "$expected" != "$actual" || "$erc" != "$arc" ]]; then
    printf 'FAIL %s expected_rc=%s actual_rc=%s expected=%q actual=%q\n' "$label" "$erc" "$arc" "$expected" "$actual"
    diffs=$((diffs + 1))
  fi
}
patterns=('src/[ab].ts' 'src/[!ab].ts' 'src/[^ab].ts' 'src/[[:alpha:]].ts' 'src/[[:digit:]].ts' 'src/[[:bogus:]].ts' 'src/[]a].ts' 'src/[a-].ts' 'src/[[].ts' 'src/[]].ts' 'src/[a[]].ts' 'src/[z-a].ts' 'src/?.ts' 'src/**/*.ts' 'src/**' 'src/' 'src/*' 'src/***' '**' '**/**' 'src/[=a=].ts')
paths=('src/a.ts' 'src/b.ts' 'src/c.ts' 'src/1.ts' 'src/é.ts' 'src/ab.ts' 'src/.ts' 'src/].ts' 'src/[.ts' 'src/-.ts' 'src//.ts' 'src/x/y.ts' '' 'src/\t.ts' 'src/\n.ts')
for p in "${patterns[@]}"; do
  _compile_feature_matcher_plan <(jq -n --arg t "$p" '{features:[{scope:"s",id:"i",path:"f.md",touches:[$t]}]}') "$plan"
  for rel in "${paths[@]}"; do
    expected=$(_FEATURES_MATCHING_POLICY=silent path_matches_touch "$rel" "$p" 2>/dev/null && printf 's\ti\tf.md')
    actual=$(_FEATURES_MATCHING_POLICY=silent _features_matching_path_from_plan "$plan" "$rel" direct basic 2>/dev/null)
    check_equal "plan pattern=$p path=$rel" "$expected" "$actual" 0 0
  done
done
baseline_one() {
  local rc=0
  path_matches_touch "$1" "$2" || rc=$?
  [[ "$rc" == 0 ]] && printf 's\ti\tf.md\n'
  [[ "$rc" == 2 ]] && return 2
  return 0
}
for p in 'foo**bar' 'src[/]x.ts' 'src/[ab' 'src/[z-a].ts' 'src/[[:bogus:]].ts' 'src/*.ts'; do
  _compile_feature_matcher_plan <(jq -n --arg t "$p" '{features:[{scope:"s",id:"i",path:"f.md",touches:[$t]}]}') "$plan"
  for rel in "$p" 'src/a.ts' ''; do
    for policy in silent warn strict; do
      expected=$(_FEATURES_MATCHING_POLICY=$policy baseline_one "$rel" "$p" 2>&1); erc=$?
      actual=$(_FEATURES_MATCHING_POLICY=$policy _features_matching_path_from_plan "$plan" "$rel" direct basic 2>&1); arc=$?
      check_equal "policy=$policy pattern=$p path=$rel" "$expected" "$actual" "$erc" "$arc"
    done
  done
done
patterns=($'src/a\tb.ts' $'src/a\nb.ts' $'src/a\t*/**' 'foo**bar' 'src/[[:bogus:]].ts' 'src/[z-a].ts' 'src/**' 'src/?.ts')
paths=($'src/a\tb.ts' $'src/a\nb.ts' $'src/a\tx/y.ts' 'foo**bar' 'src/.ts' 'src/\t.ts' '' 'src/a.ts')
for p in "${patterns[@]}"; do
  noise=$(_set_compiled_touch_matcher "$p" 2>&1)
  check_equal "préparation muette pattern=$p" '' "$noise" 0 0
  _set_compiled_touch_matcher "$p"
  for rel in "${paths[@]}"; do
    for policy in silent warn strict; do
      expected=$(_FEATURES_MATCHING_POLICY=$policy path_matches_touch "$rel" "$p" 2>&1); erc=$?
      actual=$(_FEATURES_MATCHING_POLICY=$policy _path_matches_compiled_touch "$rel" "$p" "$_COMPILED_TOUCH_KIND" "$_COMPILED_TOUCH_VALUE" 2>&1); arc=$?
      check_equal "raw policy=$policy pattern=$p path=$rel" "$expected" "$actual" "$erc" "$arc"
    done
  done
done
# A cached plan for index A must not shadow a different requested index B.
jq -n '{features:[{scope:"s",id:"a",path:"a.md",touches:["src/a.ts"]}]}' > "$review_tmp/a.json"
jq -n '{features:[{scope:"s",id:"b",path:"b.md",touches:["src/b.ts"]}]}' > "$review_tmp/b.json"
_compile_feature_matcher_plan "$review_tmp/a.json" "$plan"
actual=$(_AI_CONTEXT_FEATURE_MATCHER_PLAN="$plan" _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE="$review_tmp/a.json" features_matching_path "$review_tmp/b.json" src/b.ts); arc=$?
check_equal 'plan/index identity' $'s\tb\tb.md' "$actual" 0 "$arc"
# Un seul plan volumineux exerce le cas Bash 3.2 qui provoquait un Bus error
# avec une substitution de processus par motif.
jq -n '[range(0;400) | "src/p\(.)/*.ts"] as $touches |
  {features:[{scope:"s",id:"stress",path:"stress.md",touches:$touches}]}' \
  > "$review_tmp/stress.json"
_compile_feature_matcher_plan "$review_tmp/stress.json" "$plan"
actual=$(wc -l < "$plan" | tr -d '[:space:]'); arc=$?
check_equal 'single plan with 400 patterns' '400' "$actual" 0 "$arc"
actual=$(_AI_CONTEXT_FEATURE_MATCHER_PLAN="$plan" \
  _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE="$review_tmp/stress.json" \
  features_matching_path "$review_tmp/stress.json" src/p399/x.ts); arc=$?
check_equal 'last pattern in large plan' $'s\tstress\tstress.md' "$actual" 0 "$arc"
# Real coverage filenames: raw tab in touch and newline in a filename.
fixture="$review_tmp/coverage"
mkdir -p "$fixture/.ai/scripts" "$fixture/.docs/features/s" "$fixture/src/newlines"
cp .ai/scripts/{_lib.sh,build-feature-index.sh,check-feature-coverage.sh} "$fixture/.ai/scripts/"
printf '%s\n' '---' 'id: a' 'scope: s' 'status: active' 'touches:' $'  - src/tab\tname.ts' '  - src/newlines/**' '---' > "$fixture/.docs/features/s/a.md"
printf x > "$fixture/src/"$'tab\tname.ts'
printf x > "$fixture/src/newlines/"$'\n'"a.ts"
actual=$(/bin/bash "$fixture/.ai/scripts/check-feature-coverage.sh" --strict 2>&1); arc=$?
check_equal 'coverage tab/newline fixture' $'═══ check-feature-coverage ═══\n  fichiers scannés : 2\n  couverts         : 2\n  orphelins        : 0\n\n✅ OK' "$actual" 0 "$arc"
printf 'Differential probes: %s cases; %s failures\n' "$cases" "$diffs"
[[ "$diffs" -eq 0 ]] || exit 1
