#!/bin/bash
# docs-baseline.sh — Baseline de hachage des fiches et worklogs feature.
#
# Sert le mode « fiches hors VCS » (core/features-out-of-vcs) : quand les fiches
# ne sont pas versionnées, git ne peut pas dire ce qui a bougé depuis le dernier
# commit. Ce script enregistre l'empreinte de chaque doc au moment du commit ;
# les gates de fraîcheur comparent ensuite l'empreinte courante à la baseline.
#
# Format : objet JSON { "<chemin relatif>": "<sha256>" }.
# Fichier local, jamais versionné (cf. .ai/.gitignore).
#
# Usage :
#   bash .ai/scripts/docs-baseline.sh --write     # (re)génère la baseline, et l'état des
#                                                 # blocages que lit check-delivery-barrier.sh
#   bash .ai/scripts/docs-baseline.sh --changed   # docs modifiées depuis
#   bash .ai/scripts/docs-baseline.sh --status    # résumé lisible
#
# Sans argument : --status.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

repo_root="$(vcs_root)"
cd "$repo_root"

baseline="$AI_CONTEXT_DOCS_BASELINE_FILE"
action="--status"

for arg in "$@"; do
  case "$arg" in
    --write|--changed|--status) action="$arg" ;;
    *)
      echo "Usage: bash .ai/scripts/docs-baseline.sh [--write|--changed|--status]" >&2
      exit 2
      ;;
  esac
done

write_baseline() {
  command -v jq >/dev/null 2>&1 || {
    echo "docs-baseline: jq requis" >&2
    return 1
  }
  local tmp path hash
  local -a records=()
  tmp="$(mktemp "${TMPDIR:-/tmp}/aic-docs-baseline.XXXXXX")"
  # Un enregistrement TSV par doc, converti en objet JSON en une passe jq.
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube
  # pendant que son propre processus enfant se termine perd son écriture
  # (« Interrupted system call »), et une fiche manquait à la base sans message.
  # L'écriture vers jq part d'un processus sans enfant ; autant de processus qu'avant.
  while IFS= read -r path; do
    [[ -z "$path" ]] && continue
    hash="$(_file_sha256 "$path")"
    [[ -z "$hash" ]] && continue
    records+=("$path"$'\t'"$hash")
  done < <(feature_docs_on_disk)
  printf '%s\n' ${records[@]+"${records[@]}"} \
    | jq -R -s 'split("\n") | map(select(length > 0) | split("\t"))
                | map({ (.[0]): .[1] }) | add // {}' > "$tmp"
  mkdir -p "$(dirname "$baseline")"
  mv "$tmp" "$baseline"
}

case "$action" in
  --write)
    write_baseline
    # Même moment, même raison : sans Git, rien d'autre ne dit quels blocages étaient ouverts au
    # dernier commit. Tous les post-commit livrés appellent --write dans ce mode.
    [[ ! -f "$script_dir/check-delivery-barrier.sh" ]] \
      || bash "$script_dir/check-delivery-barrier.sh" snapshot >/dev/null </dev/null || true
    echo "baseline écrite : $baseline ($(feature_docs_on_disk | grep -c . || true) doc(s))"
    ;;
  --changed)
    docs_changed_since_baseline "$baseline"
    ;;
  --status)
    if features_vcs_tracked; then
      echo "features.vcs_tracked: true — fiches versionnées (mode historique)"
    else
      echo "features.vcs_tracked: false — mode « fiches hors VCS » actif"
    fi
    if [[ -f "$baseline" ]]; then
      echo "baseline : $baseline"
      changed="$(docs_changed_since_baseline "$baseline" | grep -c . || true)"
      echo "docs modifiées depuis le dernier commit : $changed"
    else
      echo "baseline : absente ($baseline)"
      echo "remède : bash .ai/scripts/docs-baseline.sh --write"
    fi
    ;;
esac

exit 0
