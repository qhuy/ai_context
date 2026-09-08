#!/bin/bash
# check-feature-coverage.sh — Détecte le code orphelin (non couvert par feature).
#
# Pour chaque répertoire surveillé (COVERAGE_ROOTS), liste les fichiers qui
# ne sont référencés par aucune entrée `touches:` de feature.
#
# Comportement :
#   - exit 0 : tout est couvert, OU mode --warn (par défaut) → sortie informative
#   - exit 1 : mode --strict ET orphelins détectés
#
# Usage :
#   bash .ai/scripts/check-feature-coverage.sh            # warn (exit 0 même avec orphelins)
#   bash .ai/scripts/check-feature-coverage.sh --strict   # exit 1 si orphelins
#
# Config :
#   - defaults ci-dessous (compatibilité)
#   - override optionnel via .ai/config.yml (section coverage)

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq
enable_globstar

repo_root="$(cd "$script_dir/../.." && pwd)"
cd "$repo_root"

index_file=".ai/.feature-index.json"
index_tmp=""
config_file=".ai/config.yml"
# Override projet drift-safe : `.ai/project/` est `_skip_if_exists` (copier) et
# ignoré par check-dogfood-drift, donc un repo dont le code ne vit pas sous
# src/app/lib peut adapter ses roots de couverture sans diverger du template.
[[ -f ".ai/project/config.yml" ]] && config_file=".ai/project/config.yml"
mode="${1:---warn}"

# Zones de code à auditer. Ajuste selon ton repo.
COVERAGE_ROOTS=(
  "src"
  "app"
  "lib"
)

# Dossiers générés / dépendances à ignorer même s'ils vivent sous COVERAGE_ROOTS.
COVERAGE_EXCLUDE_DIRS=(
  "bin"
  "obj"
  "node_modules"
  "dist"
  "build"
  ".next"
  "wwwroot"
  "coverage"
  "TestResults"
)

# Extensions prises en compte
COVERAGE_EXTS="cs cshtml ts tsx js jsx py rb go rs java kt swift php"

read_coverage_list_from_config() {
  local key="$1"
  awk -v key="$key" '
    /^coverage:[[:space:]]*$/ { in_cov=1; next }
    in_cov && /^[^[:space:]]/ { in_cov=0; in_list=0 }
    in_cov && $0 ~ ("^[[:space:]]*" key ":[[:space:]]*$") { in_list=1; next }
    in_list {
      if ($0 ~ /^[[:space:]]*-[[:space:]]*/) {
        sub(/^[[:space:]]*-[[:space:]]*/, "", $0)
        gsub(/[[:space:]]+$/, "", $0)
        gsub(/^["'\'']|["'\'']$/, "", $0)
        if (length($0) > 0) print $0
        next
      }
      if ($0 ~ /^[[:space:]]*$/) next
      in_list=0
    }
  ' "$config_file"
}

if [[ -f "$config_file" ]]; then
  cfg_roots=()
  while IFS= read -r line; do
    [[ -n "$line" ]] && cfg_roots+=("$line")
  done < <(read_coverage_list_from_config "roots")

  cfg_exts=()
  while IFS= read -r line; do
    [[ -n "$line" ]] && cfg_exts+=("$line")
  done < <(read_coverage_list_from_config "extensions")

  cfg_excludes=()
  while IFS= read -r line; do
    [[ -n "$line" ]] && cfg_excludes+=("$line")
  done < <(read_coverage_list_from_config "exclude_dirs")

  if [[ ${#cfg_roots[@]} -gt 0 ]]; then
    COVERAGE_ROOTS=("${cfg_roots[@]}")
  fi
  if [[ ${#cfg_exts[@]} -gt 0 ]]; then
    COVERAGE_EXTS="${cfg_exts[*]}"
  fi
  if [[ ${#cfg_excludes[@]} -gt 0 ]]; then
    COVERAGE_EXCLUDE_DIRS=("${cfg_excludes[@]}")
  fi
fi

# Génère un index temporaire pour préserver le contrat read-only.
cleanup_tmp() {
  [[ -z "${index_tmp:-}" ]] || rm -f "$index_tmp"
  return 0
}
trap cleanup_tmp EXIT

index_tmp="$(mktemp "${TMPDIR:-/tmp}/aic-feature-index.XXXXXX")"
if bash "$script_dir/build-feature-index.sh" > "$index_tmp" 2>/dev/null; then
  index_file="$index_tmp"
elif [[ -f "$index_file" ]]; then
  echo "  ⚠️  génération index temporaire impossible, lecture du cache existant" >&2
else
  echo "  ⚠️  pas d'index feature, rien à vérifier" >&2
  echo "     Action : vérifier les fiches puis lancer explicitement 'bash .ai/scripts/build-feature-index.sh --write' si un cache est nécessaire." >&2
  exit 0
fi

# Toutes les entrées touches:, dédupliquées
touches=()
while IFS= read -r t; do
  [[ -n "$t" ]] && touches+=("$t")
done < <(jq -r '.features[].touches[]?' "$index_file" | sort -u)

if [[ ${#touches[@]} -eq 0 ]]; then
  echo "  ⚠️  aucun touches: déclaré dans les features" >&2
  [[ "$mode" == "--strict" ]] && exit 1
  exit 0
fi

# Compiler les motifs une seule fois. Contrairement au plan feature TSV, cette
# source reste le flux jq raw historique de coverage afin de ne pas modifier la
# semantique des backslashes via @tsv.
matcher_kinds=()
matcher_values=()
for touch in "${touches[@]}"; do
  _set_compiled_touch_matcher "$touch"
  matcher_kinds+=("$_COMPILED_TOUCH_KIND")
  matcher_values+=("$_COMPILED_TOUCH_VALUE")
done

# Construit les prédicats find pour les extensions
ext_args=()
first=1
for ext in $COVERAGE_EXTS; do
  if [[ $first -eq 1 ]]; then
    ext_args+=( -name "*.$ext" )
    first=0
  else
    ext_args+=( -o -name "*.$ext" )
  fi
done

echo "═══ check-feature-coverage ═══"

total=0
orphans=()
for root in "${COVERAGE_ROOTS[@]}"; do
  [[ -d "$root" ]] || continue
  prune_args=()
  for excluded in "${COVERAGE_EXCLUDE_DIRS[@]}"; do
    if [[ ${#prune_args[@]} -gt 0 ]]; then
      prune_args+=( -o )
    fi
    prune_args+=( -name "$excluded" )
  done
  while IFS= read -r -d '' file; do
    total=$((total + 1))
    covered=0
    for ((i = 0; i < ${#touches[@]}; i++)); do
      if _path_matches_compiled_touch \
        "$file" "${touches[$i]}" "${matcher_kinds[$i]}" "${matcher_values[$i]}"; then
        covered=1
        break
      fi
    done
    [[ $covered -eq 0 ]] && orphans+=("$file")
  done < <(find "$root" \( "${prune_args[@]}" \) -type d -prune -o -type f \( "${ext_args[@]}" \) -print0 2>/dev/null)
done

covered_count=$((total - ${#orphans[@]}))
echo "  fichiers scannés : $total"
echo "  couverts         : $covered_count"
echo "  orphelins        : ${#orphans[@]}"

if [[ ${#orphans[@]} -gt 0 ]]; then
  echo
  echo "  Orphelins (aucune feature.touches ne les couvre) :"
  for f in "${orphans[@]}"; do
    echo "    - $f"
  done
  if [[ "$mode" == "--strict" ]]; then
    echo
    echo "❌ FAIL (--strict)"
    exit 1
  fi
fi

echo
echo "✅ OK"
exit 0
