#!/bin/bash
# test-pre-turn-reminder-compact.sh — coût borné de l'inventaire par défaut.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-reminder-compact.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.docs/features/back"
for script in _lib.sh build-feature-index.sh pre-turn-reminder.sh; do
  cp "$source_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$source_root/.ai/reminder.md" "$tmp/.ai/reminder.md"
printf 'docs_root: ".docs"\nproject_id: "reminder-compact-test"\ncontext:\n  max_tokens_warn: 0\n' > "$tmp/.ai/config.yml"

for i in $(seq -w 1 100); do
  cat > "$tmp/.docs/features/back/feature-$i.md" <<MD
---
id: feature-$i
scope: back
title: Titre très détaillé de la fonctionnalité numéro $i
keywords: []
status: active
type: feature
depends_on: []
touches: []
---
MD
done

(
  cd "$tmp"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  default_out="$(bash .ai/scripts/pre-turn-reminder.sh)"
  default_chars="${#default_out}"
  focused_out="$(bash .ai/scripts/pre-turn-reminder.sh --focus=back)"

  printf 'default_chars=%s focused_chars=%s\n' "$default_chars" "${#focused_out}"
  if [[ "${AI_CONTEXT_MEASURE_ONLY:-0}" == "1" ]]; then
    exit 0
  fi

  [[ "$default_chars" -lt 3500 ]] \
    || fail "inventaire par défaut encore trop volumineux : $default_chars caractères"
  ! printf '%s' "$default_out" | grep -q 'Titre très détaillé' \
    || fail "les titres détaillés restent injectés sans focus explicite"
  printf '%s' "$default_out" | grep -q 'features-search.sh' \
    || fail "le rappel compact ne renvoie pas vers la recherche intentionnelle"
  printf '%s' "$default_out" | grep -q 'non affichée' \
    || fail "le plafonnement de l'inventaire n'est pas signalé"

  printf '%s' "$focused_out" | grep -q 'Titre très détaillé' \
    || fail "un focus explicite n'affiche pas les titres utiles"
)

echo "✅ test-pre-turn-reminder-compact PASS"
