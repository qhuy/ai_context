#!/bin/bash
# check-commit-perimeter.sh — Compare le périmètre prévu d'un commit à ce que
# git a réellement stagé ou commité, après le passage des hooks.
#
# Pourquoi : le pre-commit peut ajouter des fiches et worklogs à un commit, et
# un checkout partagé peut contenir des fichiers d'une autre tâche. Ce contrôle
# rend visible tout fichier entré hors de l'intention annoncée, avant push.
#
# Usage :
#   bash .ai/scripts/check-commit-perimeter.sh --expected FILE [--commit REV]   # défaut : HEAD
#   bash .ai/scripts/check-commit-perimeter.sh --expected FILE --staged
#   git diff --cached --name-only | bash .ai/scripts/check-commit-perimeter.sh --expected - --commit HEAD
#
# FILE : un chemin ou glob par ligne (même sémantique que `touches:`), `#` = commentaire,
# `-` = lecture sur stdin. Capturer la liste AVANT le commit :
#   git diff --cached --name-only > "$liste"
#
# Sortie : fichiers hors périmètre (présents, non attendus) → exit 1 ;
# fichiers attendus absents (chemins exacts seulement) → ⚠️ informatif ; sinon exit 0.
# Lecture seule : aucune écriture dans le dépôt.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

expected_src=""
mode="commit"
rev="HEAD"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --expected) expected_src="${2:-}"; shift 2 ;;
    --staged) mode="staged"; shift ;;
    --commit) mode="commit"; rev="${2:-HEAD}"; shift 2 ;;
    -h|--help)
      sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "argument inconnu : $1" >&2; exit 2 ;;
  esac
done

[[ -n "$expected_src" ]] || { echo "usage : --expected FILE|- [--staged | --commit REV]" >&2; exit 2; }

if [[ "$expected_src" == "-" ]]; then
  expected=$(cat)
else
  [[ -f "$expected_src" ]] || { echo "liste attendue introuvable : $expected_src" >&2; exit 2; }
  expected=$(cat "$expected_src")
fi
expected=$(printf '%s\n' "$expected" | sed 's/[[:space:]]*$//' | grep -v -e '^#' -e '^$' || true)

if [[ "$mode" == "staged" ]]; then
  actual=$(git diff --cached --name-only 2>/dev/null)
  label="stagé"
else
  git rev-parse --verify --quiet "$rev^{commit}" >/dev/null || { echo "révision introuvable : $rev" >&2; exit 2; }
  actual=$(git diff-tree --no-commit-id -r --name-only "$rev" 2>/dev/null)
  label="commité ($rev)"
fi

outside=""
while IFS= read -r path; do
  [[ -z "$path" ]] && continue
  matched=1
  while IFS= read -r pattern; do
    [[ -z "$pattern" ]] && continue
    if path_matches_touch "$path" "$pattern"; then matched=0; break; fi
  done <<< "$expected"
  [[ $matched -eq 0 ]] || outside+="$path"$'\n'
done <<< "$actual"

missing=""
while IFS= read -r pattern; do
  [[ -z "$pattern" ]] && continue
  [[ "$pattern" == *[\*\?\[]* ]] && continue
  printf '%s\n' "$actual" | grep -Fx -- "$pattern" >/dev/null 2>&1 || missing+="$pattern"$'\n'
done <<< "$expected"

echo "═══ check-commit-perimeter ($label) ═══"
status=0
if [[ -n "$outside" ]]; then
  echo "❌ hors périmètre prévu ($(printf '%s' "$outside" | grep -c .)) :"
  printf '%s' "$outside" | sed 's/^/  - /'
  status=1
fi
if [[ -n "$missing" ]]; then
  echo "⚠️  attendus mais absents ($(printf '%s' "$missing" | grep -c .)) :"
  printf '%s' "$missing" | sed 's/^/  - /'
fi
[[ $status -eq 0 && -z "$missing" ]] && echo "✅ périmètre réel = périmètre prévu ($(printf '%s\n' "$actual" | grep -c .) fichier(s))"
exit $status
