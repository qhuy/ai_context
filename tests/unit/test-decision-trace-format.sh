#!/bin/bash
# Contrat éditorial : le format imposé des décisions prises par l'agent
# (workflow/decision-trace-format) figure dans la procédure de mise à jour de
# fiche et dans le contrat d'initiative, dépôt et modèle, avec son crédit.

set -euo pipefail

cd "$(dirname "$0")/../.."

fail() { echo "✗ $*" >&2; exit 1; }

assert_contains() {
  local file="$1" pattern="$2"
  grep -F -q -- "$pattern" "$file" || fail "$file : règle absente ($pattern)"
}

for update in .ai/workflows/feature-update.md template/.ai/workflows/feature-update.md.jinja; do
  [[ -f "$update" ]] || fail "$update introuvable"
  assert_contains "$update" '- Décision : <ce qui est décidé> — <raison> — <coût si elle est fausse>'
  assert_contains "$update" 'par choix que l'"'"'agent a tranché sans l'"'"'utilisateur'
  assert_contains "$update" 'ambiguïté levée, écart au plan, option écartée. Les trois parties sont'
  assert_contains "$update" 'reportée dans la section Décisions de la fiche.'
  # La ligne libre d'avant ce lot ne revient pas.
  if grep -F -q -- '<décision prise, si relevant>' "$update"; then
    fail "$update : l'ancienne ligne libre est revenue"
  fi
done

for document in .ai/workflows/document-feature.md template/.ai/workflows/document-feature.md.jinja; do
  [[ -f "$document" ]] || fail "$document introuvable"
  assert_contains "$document" '- Décision : <ce qui est décidé> — <raison> — <coût si elle est fausse>'
  assert_contains "$document" 'sans décision, elle est omise.'
  if grep -F -q -- '<décision importante ou "aucune">' "$document"; then
    fail "$document : l'ancienne ligne libre est revenue"
  fi
done

for contract in .ai/agent/initiative-contract.md template/.ai/agent/initiative-contract.md.jinja; do
  [[ -f "$contract" ]] || fail "$contract introuvable"
  assert_contains "$contract" '## Décision prise sans l'"'"'utilisateur'
  assert_contains "$contract" 'est dite dans la réponse du tour où elle est prise'
  assert_contains "$contract" '« Décision : <ce qui est décidé> — <raison> — <coût si elle est fausse> »'
  assert_contains "$contract" 'Sans fiche couvrante, la ligne'
done

# Les passages ajoutés sont identiques entre le dépôt et le modèle.
section() { sed -n '/^## Décision prise sans l'"'"'utilisateur$/,/^## Diagnostic proactif$/p' "$1"; }
[[ "$(section .ai/agent/initiative-contract.md)" == "$(section template/.ai/agent/initiative-contract.md.jinja)" ]] \
  || fail "contrat d'initiative : la section diverge entre le dépôt et le modèle"

# L'avis de licence cite la source de la forme.
assert_contains THIRD_PARTY_NOTICES.md 'skills/executing-plans/SKILL.md'
assert_contains THIRD_PARTY_NOTICES.md '.docs/features/workflow/decision-trace-format.md'
assert_contains THIRD_PARTY_NOTICES.md '`.ai/workflows/document-feature.md`'
assert_contains THIRD_PARTY_NOTICES.md 'Copyright (c) 2025 Jesse Vincent'

echo "✅ test-decision-trace-format PASS"
