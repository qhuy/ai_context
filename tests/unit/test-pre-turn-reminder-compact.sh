#!/bin/bash
# test-pre-turn-reminder-compact.sh — coût borné de l'inventaire par défaut.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-reminder-compact.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts"
for script in _lib.sh build-feature-index.sh pre-turn-reminder.sh; do
  cp "$source_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$source_root/.ai/reminder.md" "$tmp/.ai/reminder.md"
printf 'docs_root: ".docs"\nproject_id: "reminder-compact-test"\ncontext:\n  max_tokens_warn: 0\n' > "$tmp/.ai/config.yml"

for scope_count in "back|32" "front|57" "product|4" "security|7"; do
  scope="${scope_count%%|*}"
  count="${scope_count##*|}"
  mkdir -p "$tmp/.docs/features/$scope"
  for i in $(seq -w 1 "$count"); do
    cat > "$tmp/.docs/features/$scope/feature-$i.md" <<MD
---
id: feature-$i
scope: $scope
title: Titre très détaillé de la fonctionnalité $scope numéro $i
keywords: []
status: active
type: feature
depends_on: []
touches: []
---
MD
  done
done

(
  cd "$tmp"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  default_out="$(bash .ai/scripts/pre-turn-reminder.sh)"
  default_out_again="$(bash .ai/scripts/pre-turn-reminder.sh)"
  default_chars="${#default_out}"
  focused_out="$(bash .ai/scripts/pre-turn-reminder.sh --focus=front)"

  printf 'default_chars=%s focused_chars=%s\n' "$default_chars" "${#focused_out}"
  if [[ "${AI_CONTEXT_MEASURE_ONLY:-0}" == "1" ]]; then
    exit 0
  fi

  [[ "$default_chars" -lt 3500 ]] \
    || fail "inventaire par défaut encore trop volumineux : $default_chars caractères"
  ! printf '%s' "$default_out" | grep 'Titre très détaillé' >/dev/null \
    || fail "les titres détaillés restent injectés sans focus explicite"
  printf '%s' "$default_out" | grep 'features-search.sh' >/dev/null \
    || fail "le rappel compact ne renvoie pas vers la recherche intentionnelle"
  printf '%s' "$default_out" | grep 'non affichée' >/dev/null \
    || fail "le plafonnement de l'inventaire n'est pas signalé"
  [[ "$default_out" == "$default_out_again" ]] \
    || fail "la sélection globale n'est pas déterministe"
  for scope in back front product security; do
    printf '%s' "$default_out" | grep "  • $scope/" >/dev/null \
      || fail "le scope $scope est absent de l'inventaire équilibré"
  done
  selected_count="$(printf '%s' "$default_out" | grep -o ' (active)' | wc -l | tr -d '[:space:]')"
  [[ "$selected_count" -eq 20 ]] \
    || fail "la limite globale ne contient pas exactement 20 fiches : $selected_count"
  for expected in "back|6" "front|5" "product|4" "security|5"; do
    scope="${expected%%|*}"
    expected_count="${expected##*|}"
    scope_line="$(printf '%s\n' "$default_out" | grep "^  • $scope/")"
    scope_selected_count="$(printf '%s' "$scope_line" | grep -o ' (active)' | wc -l | tr -d '[:space:]')"
    [[ "$scope_selected_count" -eq "$expected_count" ]] \
      || fail "quota round-robin inattendu pour $scope : $scope_selected_count au lieu de $expected_count"
  done
  printf '%s' "$default_out" | grep '80 fiche(s) active(s) non affichée(s)' >/dev/null \
    || fail "le nombre d'omissions n'est pas 80"

  printf '%s' "$focused_out" | grep 'Titre très détaillé' >/dev/null \
    || fail "un focus explicite n'affiche pas les titres utiles"

  # Nudge aic-dev (workflow/aic-dev-skill) : une ligne avec ou sans cockpit, budget tenu.
  nudge_out="$(AI_CONTEXT_DEBATE_COCKPIT=/cockpit-de-test bash .ai/scripts/pre-turn-reminder.sh)"
  printf '%s' "$nudge_out" | grep 'Exécution : aic-dev' >/dev/null \
    || fail "le nudge aic-dev est absent alors que le cockpit est configuré"
  [[ "${#nudge_out}" -lt 3500 ]] \
    || fail "le nudge aic-dev fait dépasser le budget du reminder : ${#nudge_out} caractères"
  printf '%s' "$default_out" | grep 'Exécution : aic-dev' >/dev/null \
    || fail "le nudge aic-dev direct est absent sans cockpit configuré"
  [[ "$(printf '%s\n' "$default_out" | grep -c 'Exécution : aic-dev' || true)" -eq 1 ]] \
    || fail "le nudge aic-dev direct n'apparaît pas exactement une fois"
)

echo "✅ test-pre-turn-reminder-compact PASS"
