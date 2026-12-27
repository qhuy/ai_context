#!/bin/bash
# audit-features.sh — Audit agent-agnostique du mesh (MVP discover only).
#
# Usage :
#   bash .ai/scripts/audit-features.sh discover <scope>
#   bash .ai/scripts/audit-features.sh --help
#
# Périmètre actuel (MVP) :
#   - mode `discover <scope>` uniquement
#   - lecture seule : propose, n'écrit aucune fiche
#   - aucun mode `refresh` ; pas de filtrage `--since`
#
# Pour une UX plus riche (refresh, --interactive, déléguer à `.ai/workflows/feature-new.md`),
# utiliser la procédure interne `.ai/workflows/feature-audit.md`. Voir aussi la
# feature `workflow/feature-audit`.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq git
enable_globstar

repo_root="$(cd "$script_dir/../.." && pwd)"
cd "$repo_root"

mode="${1:-}"
target="${2:-}"
# La procédure de création vient du module « procedures ».
how=""
if module_installed procedures; then how=" : .ai/workflows/feature-new.md"; fi
for arg in "$@"; do
  case "$arg" in
    --apply) echo "--apply n'existe plus : créer chaque fiche après accord$how." >&2; exit 1 ;;
    -h|--help) mode="help" ;;
  esac
done

usage() {
  cat <<'USAGE'
Usage: bash .ai/scripts/audit-features.sh discover <scope>

MVP discover only — pas de mode `refresh`, pas de mode interactif.
Lecture seule : propose des fiches, n'en crée aucune.

Options :
  -h, --help    affiche cette aide
USAGE
}

if [[ "$mode" == "help" ]]; then
  usage
  exit 0
fi

if [[ "$mode" != "discover" || -z "$target" ]]; then
  usage >&2
  exit 1
fi

scope="$target"
features_scope_dir="$AI_CONTEXT_FEATURES_DIR/$scope"
if [[ ! -d "$features_scope_dir" ]]; then
  echo "❌ scope inconnu: $scope (dossier absent: $features_scope_dir)" >&2
  exit 1
fi

index_file=".ai/.feature-index.json"
if [[ ! -f "$index_file" ]]; then
  bash "$script_dir/build-feature-index.sh" --write >/dev/null 2>&1 || true
fi
if [[ ! -f "$index_file" ]]; then
  echo "❌ index absent: $index_file" >&2
  exit 1
fi

touches=()
while IFS= read -r t; do
  [[ -n "$t" ]] && touches+=("$t")
done < <(jq -r --arg s "$scope" '
  .features[]
  | select(.scope == $s and (.status == "active" or .status == "draft" or .status == "planned"))
  | (.touches // [])[]
' "$index_file" | sort -u)

exclude_path() {
  local p="$1"
  [[ "$p" == .ai/* ]] && return 0
  [[ "$p" == .docs/* ]] && return 0
  [[ "$p" == docs/* ]] && return 0
  [[ "$p" == .githooks/* ]] && return 0
  [[ "$p" == .github/* ]] && return 0
  [[ "$p" == .claude/* ]] && return 0
  [[ "$p" == node_modules/* ]] && return 0
  [[ "$p" == dist/* ]] && return 0
  [[ "$p" == build/* ]] && return 0
  [[ "$p" == coverage/* ]] && return 0
  return 1
}

tracked=()
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  while IFS= read -r f; do
    [[ -n "$f" ]] && tracked+=("$f")
  done < <(git ls-files --cached --others --exclude-standard)
else
  # Fallback hors repo git (scaffold neuf, smoke-test) : find filtré.
  while IFS= read -r f; do
    [[ -n "$f" ]] && tracked+=("$f")
  done < <(find . -type f \
    -not -path './.git/*' \
    -not -path './.ai/*' \
    -not -path './.docs/*' \
    -not -path './docs/*' \
    -not -path './.githooks/*' \
    -not -path './.github/*' \
    -not -path './.claude/*' \
    -not -path './node_modules/*' \
    -not -path './dist/*' \
    -not -path './build/*' \
    -not -path './coverage/*' \
    | sed 's|^\./||')
fi
orphans=()
if [[ "${#tracked[@]}" -gt 0 ]]; then
  for f in "${tracked[@]}"; do
    exclude_path "$f" && continue
    [[ -f "$f" ]] || continue
    covered=0
    if [[ "${#touches[@]}" -gt 0 ]]; then
      for t in "${touches[@]}"; do
        if path_matches_touch "$f" "$t"; then
          covered=1
          break
        fi
      done
    fi
    [[ "$covered" -eq 0 ]] && orphans+=("$f")
  done
fi

echo "═══ audit-features discover <$scope> ═══"
echo "dry-run: yes"
echo

if [[ "${#orphans[@]}" -eq 0 ]]; then
  echo "✓ Aucun orphelin détecté."
  exit 0
fi

# Regroupement après la sortie « aucun orphelin » : sous bash 3.2 avec set -u,
# parcourir une liste vide échoue (« unbound variable »).
groups=()
group_keys=""
for f in "${orphans[@]}"; do
  d="$(dirname "$f")"
  [[ "$d" == "." ]] && d="$scope"
  if ! grep -Fxq "$d" <<<"$group_keys"; then
    groups+=("$d")
    group_keys+="$d"$'\n'
  fi
done

echo "| Fichiers orphelins | id proposé | title inféré |"
echo "|---|---|---|"
for g in "${groups[@]}"; do
  id_guess="$(basename "$g" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')"
  [[ -z "$id_guess" ]] && id_guess="todo-feature"
  title_guess="$(echo "$id_guess" | sed -E 's/-+/ /g; s/\b(.)/\U\1/g')"
  first_file=""
  for f in "${orphans[@]}"; do
    d="$(dirname "$f")"
    [[ "$d" == "." ]] && d="$scope"
    if [[ "$d" == "$g" ]]; then
      first_file="$f"
      break
    fi
  done
  echo "| $first_file | $id_guess | $title_guess |"
done

echo
echo "ℹ️ Rien n'a été écrit. Créer chaque fiche après accord$how."
