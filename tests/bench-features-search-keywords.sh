#!/bin/bash
# Benchmark exhaustif des keywords d'un corpus Git, avec le runtime candidat.
# Le corpus est lu via `git archive` dans une copie temporaire : aucune écriture
# n'est effectuée dans le dépôt passé en argument.

set -euo pipefail

usage() {
  echo "Usage : $0 <corpus-git> <chemin-features>" >&2
  echo "Exemple : $0 /path/to/project docs/features" >&2
}

[[ $# -eq 2 ]] || { usage; exit 2; }

corpus_repo="$1"
feature_root="$2"
candidate_root="$(cd "$(dirname "$0")/.." && pwd)"

case "$feature_root" in
  /*|..|../*|*/../*|*/..)
    echo "chemin-features doit être relatif et rester dans le corpus : $feature_root" >&2
    exit 2
    ;;
  features) docs_root="." ;;
  */features) docs_root="${feature_root%/features}" ;;
  *)
    echo "chemin-features doit désigner un dossier nommé features : $feature_root" >&2
    exit 2
    ;;
esac

command -v git >/dev/null 2>&1 || { echo "git requis" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "jq requis" >&2; exit 2; }
command -v tar >/dev/null 2>&1 || { echo "tar requis" >&2; exit 2; }

corpus_commit="$(git -C "$corpus_repo" rev-parse --verify HEAD)"
bench_root="$(mktemp -d "${TMPDIR:-/tmp}/aic-intent-keywords.XXXXXX")"
cleanup() {
  case "$bench_root" in
    "${TMPDIR:-/tmp}"/aic-intent-keywords.*) rm -rf -- "$bench_root" ;;
    *) echo "refus de nettoyer un répertoire temporaire inattendu : $bench_root" >&2 ;;
  esac
}
trap cleanup EXIT

git -C "$corpus_repo" archive "$corpus_commit" "$feature_root" | tar -x -C "$bench_root"
mkdir -p "$bench_root/.ai/scripts" "$bench_root/.ai/schema"
for script in _lib.sh build-feature-index.sh features-search.sh; do
  cp "$candidate_root/.ai/scripts/$script" "$bench_root/.ai/scripts/$script"
done
cp "$candidate_root/.ai/schema/feature.schema.json" "$bench_root/.ai/schema/feature.schema.json"
printf 'docs_root: "%s"\nproject_id: "intent-keywords-benchmark"\n' "$docs_root" \
  > "$bench_root/.ai/config.yml"

AI_CONTEXT_DOCS_ROOT="$docs_root" \
  bash "$bench_root/.ai/scripts/build-feature-index.sh" --write >/dev/null

index_file="$bench_root/.ai/.feature-index.json"
rows_file="$bench_root/keywords.tsv"
jq -r '
  [.features[] as $feature
   | ($feature.keywords // [])[]?
   | select(type == "string")
   | {expected: ($feature.scope + "/" + $feature.id), query: .}]
  | sort_by(.query, .expected)
  | group_by(.query)[]
  | length as $owners
  | .[]
  | [.expected, .query, ($owners | tostring)]
  | @tsv
' "$index_file" > "$rows_file"

total=0
top1=0
top5=0
unique_total=0
unique_top1=0
duplicate_occurrences=0
search_failures=0

while IFS=$'\t' read -r expected query owners; do
  total=$((total + 1))
  if [[ "$owners" -eq 1 ]]; then
    unique_total=$((unique_total + 1))
  else
    duplicate_occurrences=$((duplicate_occurrences + 1))
  fi

  if ! result=$(AI_CONTEXT_DOCS_ROOT="$docs_root" \
      bash "$bench_root/.ai/scripts/features-search.sh" --json --limit 5 "$query"); then
    search_failures=$((search_failures + 1))
    continue
  fi

  first=$(printf '%s' "$result" | jq -r \
    'if length > 0 then .[0].scope + "/" + .[0].id else "" end')
  if [[ "$first" == "$expected" ]]; then
    top1=$((top1 + 1))
    if [[ "$owners" -eq 1 ]]; then
      unique_top1=$((unique_top1 + 1))
    fi
  fi
  if printf '%s' "$result" | jq -e --arg expected "$expected" \
      'any(.[]; (.scope + "/" + .id) == $expected)' >/dev/null; then
    top5=$((top5 + 1))
  fi
done < "$rows_file"

feature_count=$(jq '.features | length' "$index_file")
duplicate_query_count=$(jq '
  [.features[] as $feature
   | ($feature.keywords // [])[]?
   | select(type == "string")
   | {expected: ($feature.scope + "/" + $feature.id), query: .}]
  | sort_by(.query, .expected)
  | group_by(.query)
  | map(select(length > 1))
  | length
' "$index_file")
expected_top1=$((unique_total + duplicate_query_count))

printf 'INTENT_KEYWORDS_BENCH corpus_commit=%s features=%d total=%d top1=%d/%d top5=%d unique_top1=%d/%d duplicate_queries=%d duplicate_occurrences=%d search_failures=%d\n' \
  "$corpus_commit" "$feature_count" "$total" "$top1" "$expected_top1" \
  "$top5" "$unique_top1" "$unique_total" "$duplicate_query_count" \
  "$duplicate_occurrences" "$search_failures"

[[ "$top5" -eq "$total" \
  && "$top1" -eq "$expected_top1" \
  && "$unique_top1" -eq "$unique_total" \
  && "$search_failures" -eq 0 ]]
