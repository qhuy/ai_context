#!/bin/bash
# migrate-reference-accuracy.sh — Pose le champ `accuracy` sur les références de
# règle métier existantes (core/feature-reference-lifecycle-accuracy).
#
# Usage :
#   bash .ai/scripts/migrate-reference-accuracy.sh            # dry-run
#   bash .ai/scripts/migrate-reference-accuracy.sh --apply    # écrit accuracy là où il manque
#
# Fiches visées : `type: reference`, ou `type: contract` dont le corps déclare un
# état de relecture (contrat qui porte une règle métier), de statut draft,
# planned, active ou done, sans `accuracy`. La valeur posée est la plus grave
# que l'état lisible établit :
#   conflict     : la section « Incohérences ouvertes » porte au moins une ligne ;
#   to_validate  : le bandeau « non relue par le métier » est présent ;
#   to_propagate : une relecture signée valide existe (rapport de vérification).
# Jamais `aligned` : les outils ne voient pas l'alignement des livrables, c'est
# au propriétaire de la règle de le déclarer. Une fiche sans état lisible, ou
# dont la valeur établie est refusée pour son statut (brouillon et
# to_propagate, planned et to_validate), est signalée « à décider », jamais
# modifiée. Les références closes (deprecated, archived) gardent leur état.
#
# Idempotent : n'écrase jamais une `accuracy` déclarée. Écrit la ligne juste
# après `status:`, sans toucher au reste de la fiche. Lecture de l'état par le
# lecteur de relecture (`_knowledge-review.sh`) ; jq requis.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

enable_globstar

repo_root="$(cd "$script_dir/../.." && pwd)"
cd "$repo_root"

apply=0
for arg in "$@"; do
  case "$arg" in
    --apply) apply=1 ;;
    *) echo "⚠️  argument ignoré : $arg" >&2 ;;
  esac
done

if ! command -v jq >/dev/null 2>&1 || [[ ! -f "$script_dir/_knowledge-review.sh" ]]; then
  echo "❌ lecteur de relecture indisponible (jq ou _knowledge-review.sh absent) : état des références illisible" >&2
  exit 1
fi
# shellcheck source=_knowledge-review.sh
. "$script_dir/_knowledge-review.sh"

features_dir="$AI_CONTEXT_FEATURES_DIR"
if [[ ! -d "$features_dir" ]]; then
  echo "⚠️  $features_dir absent, rien à migrer"
  exit 0
fi

files=()
while IFS= read -r -d '' f; do
  files+=("$f")
done < <(find_feature_docs "$features_dir")

echo "═══ migrate-reference-accuracy ═══"
echo "mode: $([[ "$apply" -eq 1 ]] && echo "apply" || echo "dry-run")"
echo

changed=0
undecided=0
for f in "${files[@]}"; do
  state=0; feature_frontmatter_key_state "$f" type || state=$?
  [[ "$state" -eq 0 ]] || continue
  ftype="$(feature_frontmatter_scalar "$f" type)"
  [[ "$ftype" == "reference" || "$ftype" == "contract" ]] || continue

  state=0; feature_frontmatter_key_state "$f" status || state=$?
  [[ "$state" -eq 0 ]] || continue
  fstatus="$(feature_frontmatter_scalar "$f" status)"
  case "$fstatus" in
    draft|planned|active|done) ;;
    *) continue ;;
  esac

  # Idempotence : une accuracy présente (même invalide ou dupliquée) n'est
  # jamais réécrite ; check-features.sh signale les formes fautives.
  state=0; feature_frontmatter_key_state "$f" accuracy || state=$?
  [[ "$state" -eq 1 ]] || continue

  if ! review="$(knowledge_reference_review_json "$f")"; then
    echo "⚠️  $f : état de relecture illisible, à décider à la main"
    undecided=$((undecided + 1))
    continue
  fi
  if [[ "$ftype" == "contract" ]] && ! jq -e '.rule_state' >/dev/null <<<"$review"; then
    continue
  fi

  value=""; reason=""
  if jq -e '.open_issues > 0' >/dev/null <<<"$review"; then
    value="conflict"; reason="incohérence ouverte"
  elif jq -e '.banner' >/dev/null <<<"$review"; then
    value="to_validate"; reason="bandeau « non relue »"
  elif jq -e '.reviewed' >/dev/null <<<"$review"; then
    value="to_propagate"; reason="relecture signée valide"
  fi

  if [[ -z "$value" ]]; then
    echo "⚠️  $f : aucun état lisible (ni incohérence, ni bandeau, ni relecture signée valide), à décider à la main"
    undecided=$((undecided + 1))
    continue
  fi
  case "$fstatus:$value" in
    draft:to_propagate|draft:aligned|planned:to_validate|planned:aligned)
      echo "⚠️  $f : $value ($reason) refusé pour le statut $fstatus, à décider à la main"
      undecided=$((undecided + 1))
      continue ;;
  esac

  changed=$((changed + 1))
  echo "- $f"
  echo "    • add accuracy: $value ($reason)"
  if [[ "$apply" -eq 1 ]]; then
    tmp_file="$(mktemp "${TMPDIR:-/tmp}/aic-migrate-accuracy.XXXXXX")"
    awk -v v="$value" '
      NR == 1 && $0 == "---" { fm = 1; print; next }
      fm == 1 && $0 == "---" { fm = 0 }
      { print }
      fm == 1 && !done && /^status:/ { print "accuracy: " v; done = 1 }
    ' "$f" > "$tmp_file"
    cat "$tmp_file" > "$f"
    rm -f "$tmp_file"
  fi
done

echo
if [[ "$undecided" -gt 0 ]]; then
  echo "ℹ️ $undecided référence(s) à décider à la main (voir ⚠️ ci-dessus) ; la migration ne pose jamais aligned."
fi
if [[ "$changed" -eq 0 ]]; then
  echo "✓ Aucune référence à compléter automatiquement"
  exit 0
fi

if [[ "$apply" -eq 1 ]]; then
  bash "$script_dir/build-feature-index.sh" --write >/dev/null 2>&1 || true
  echo "✓ accuracy posé sur $changed fiche(s)"
else
  echo "ℹ️ Dry-run: $changed fiche(s) à compléter (relancer avec --apply)."
fi
