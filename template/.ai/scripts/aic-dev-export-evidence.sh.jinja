#!/bin/bash
# aic-dev-export-evidence.sh — Valide, copie et indexe les preuves de revue d'aic-dev.
# Usage : bash .ai/scripts/aic-dev-export-evidence.sh --scope=<scope> --id=<id> --fingerprint=<empreinte> --proof=<fichier> [--discussion=<fichier> --discussion-id=<id>]

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

scope="" feature_id="" fingerprint="" proof="" discussion="" discussion_id=""
for arg in "$@"; do
  case "$arg" in
    --scope=*) scope="${arg#*=}" ;;
    --id=*) feature_id="${arg#*=}" ;;
    --fingerprint=*) fingerprint="${arg#*=}" ;;
    --proof=*) proof="${arg#*=}" ;;
    --discussion=*) discussion="${arg#*=}" ;;
    --discussion-id=*) discussion_id="${arg#*=}" ;;
    -h|--help) sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "aic-dev-export-evidence.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
[[ "$scope" =~ ^[a-z0-9][a-z0-9_-]*$ && "$feature_id" =~ ^[a-z0-9][a-z0-9_-]*$ && "$fingerprint" =~ ^[0-9a-fA-F]{8,}$ && -f "$proof" ]] || {
  echo "aic-dev-export-evidence.sh : scope, id, empreinte et preuve valides sont requis" >&2; exit 2;
}
if [[ -n "$discussion" || -n "$discussion_id" ]]; then
  [[ -f "$discussion" && "$discussion_id" =~ ^[0-9A-Za-z._-]+$ ]] || {
    echo "aic-dev-export-evidence.sh : discussion et discussion-id doivent être fournis ensemble" >&2; exit 2;
  }
fi
proof_fingerprint="$(awk -F': *' '$1 == "delta" { print $2; exit }' "$proof")"
[[ "$proof_fingerprint" == "$fingerprint" ]] || {
  echo "aic-dev-export-evidence.sh : l'empreinte de la preuve ne correspond pas" >&2; exit 1;
}

secret_re='(bearer|basic)[[:space:]]+[A-Za-z0-9._~+/=-]{16,}|(^|[^[:alnum:]])(sk|pk|rk)-[A-Za-z0-9_-]{8,}|gh[pousr]_[A-Za-z0-9]{20,}|eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}|(api[_-]?key|access[_-]?token|refresh[_-]?token|token|secret|password|passwd|authorization)[^[:alnum:][:space:]:=]?[[:space:]]*[:=][[:space:]]*[^[:space:]]'
scan() {
  local file="$1" rc=0
  grep -EiI -e "$secret_re" "$file" >/dev/null || rc=$?
  case "$rc" in
    0) echo "aic-dev-export-evidence.sh : secret potentiel détecté dans $(basename "$file")" >&2; return 1 ;;
    1) return 0 ;;
    *) echo "aic-dev-export-evidence.sh : scan impossible pour $(basename "$file")" >&2; return 2 ;;
  esac
}
scan "$proof" || exit 1
[[ -z "$discussion" ]] || scan "$discussion" || exit 1

review_dir="$AI_CONTEXT_FEATURES_DIR/$scope/$feature_id/review"
proof_dest="$review_dir/$(date +%F)-${fingerprint:0:8}.md"
discussion_dest=""
# Valider les deux destinations avant toute copie ou indexation.
if [[ -e "$proof_dest" ]] && ! cmp -s "$proof" "$proof_dest"; then
  echo "aic-dev-export-evidence.sh : preuve déjà présente avec un contenu différent" >&2; exit 1
fi
if [[ -n "$discussion" ]]; then
  discussion_dest="$review_dir/discussion-$discussion_id.md"
  if [[ -e "$discussion_dest" ]] && ! cmp -s "$discussion" "$discussion_dest"; then
    echo "aic-dev-export-evidence.sh : discussion déjà présente avec un contenu différent" >&2; exit 1
  fi
fi
mkdir -p "$review_dir" || exit 1
[[ -e "$proof_dest" ]] || cp "$proof" "$proof_dest" || exit 1
git add -- "$proof_dest" || exit 1
if [[ -n "$discussion" ]]; then
  [[ -e "$discussion_dest" ]] || cp "$discussion" "$discussion_dest" || exit 1
  git add -- "$discussion_dest" || exit 1
fi
printf 'EVIDENCE_EXPORT: proof=%s' "$proof_dest"
[[ -z "$discussion_dest" ]] || printf ' discussion=%s' "$discussion_dest"
printf '\n'
