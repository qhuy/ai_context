#!/bin/bash
# aic-dev-export-evidence.sh — Valide, copie et indexe les preuves de revue d'aic-dev.
# Usage : bash .ai/scripts/aic-dev-export-evidence.sh --scope=<scope> --id=<id> --fingerprint=<sha256:hex> --proof=<fichier> [--discussion=<fichier> --discussion-id=<id>]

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
# L'empreinte attendue est celle de delta-fingerprint.sh (`sha256:<hex>`), telle
# que l'écrit l'en-tête `delta:` d'adverse-review.sh. Un hexadécimal nu est
# accepté et normalisé avec le même préfixe des deux côtés avant comparaison.
normalize_fingerprint() {
  local value="$1"
  value="${value#sha256:}"
  [[ "$value" =~ ^[0-9a-fA-F]{8,}$ ]] || return 1
  printf 'sha256:%s\n' "$(printf '%s' "$value" | tr 'A-F' 'a-f')"
}
fingerprint="$(normalize_fingerprint "$fingerprint")" || fingerprint=""
[[ "$scope" =~ ^[a-z0-9][a-z0-9_-]*$ && "$feature_id" =~ ^[a-z0-9][a-z0-9_-]*$ && -n "$fingerprint" && -f "$proof" ]] || {
  echo "aic-dev-export-evidence.sh : scope, id, empreinte (sha256:<hex>) et preuve valides sont requis" >&2; exit 2;
}
if [[ -n "$discussion" || -n "$discussion_id" ]]; then
  [[ -f "$discussion" && "$discussion_id" =~ ^[0-9A-Za-z._-]+$ ]] || {
    echo "aic-dev-export-evidence.sh : discussion et discussion-id doivent être fournis ensemble" >&2; exit 2;
  }
fi
# Toute la valeur après `delta:` : `sha256:<hex>` contient lui-même un deux-points.
proof_fingerprint="$(awk '/^delta:/ { sub(/^delta:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit }' "$proof")"
proof_fingerprint="$(normalize_fingerprint "$proof_fingerprint")" || proof_fingerprint=""
[[ -n "$proof_fingerprint" && "$proof_fingerprint" == "$fingerprint" ]] || {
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
fingerprint_hex="${fingerprint#sha256:}"
proof_dest="$review_dir/$(date +%F)-${fingerprint_hex:0:8}.md"
discussion_dest=""
if [[ -n "$discussion" ]]; then discussion_dest="$review_dir/discussion-$discussion_id.md"; fi

# Refuser avant mutation toute collision, destination ignorée ou entrée déjà
# possédée par l'index alors que son fichier de travail est absent.
validate_destination() {
  local source="$1" destination="$2" label="$3" ignore_rc=0
  if [[ -e "$destination" ]] && ! cmp -s "$source" "$destination"; then
    echo "aic-dev-export-evidence.sh : $label déjà présente avec un contenu différent" >&2
    return 1
  fi
  if [[ ! -e "$destination" ]] && git ls-files --error-unmatch -- "$destination" >/dev/null 2>&1; then
    echo "aic-dev-export-evidence.sh : $label absente du worktree mais déjà présente dans l'index" >&2
    return 1
  fi
  git check-ignore -q -- "$destination" >/dev/null 2>&1 || ignore_rc=$?
  case "$ignore_rc" in
    0) echo "aic-dev-export-evidence.sh : destination de $label ignorée par git" >&2; return 1 ;;
    1) return 0 ;;
    *) echo "aic-dev-export-evidence.sh : impossible de vérifier la destination de $label" >&2; return 1 ;;
  esac
}
validate_destination "$proof" "$proof_dest" preuve || exit 1
[[ -z "$discussion" ]] || validate_destination "$discussion" "$discussion_dest" discussion || exit 1

transaction_tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-export.XXXXXX")" || exit 1
trap 'rm -rf "$transaction_tmp"' EXIT
git ls-files --stage -- "$proof_dest" > "$transaction_tmp/proof.index" || exit 1
if [[ -n "$discussion_dest" ]]; then
  git ls-files --stage -- "$discussion_dest" > "$transaction_tmp/discussion.index" || exit 1
else
  : > "$transaction_tmp/discussion.index"
fi
proof_created=0 discussion_created=0 review_dir_created=0
[[ -d "$review_dir" ]] || review_dir_created=1

restore_index_path() {
  local destination="$1" snapshot="$2"
  git update-index --force-remove -- "$destination" >/dev/null 2>&1 || return 1
  [[ ! -s "$snapshot" ]] || git update-index --index-info < "$snapshot" >/dev/null 2>&1
}
rollback_export() {
  local rollback_rc=0
  restore_index_path "$proof_dest" "$transaction_tmp/proof.index" || rollback_rc=1
  if [[ -n "$discussion_dest" ]]; then
    restore_index_path "$discussion_dest" "$transaction_tmp/discussion.index" || rollback_rc=1
  fi
  [[ "$discussion_created" -eq 0 ]] || rm -f "$discussion_dest" || rollback_rc=1
  [[ "$proof_created" -eq 0 ]] || rm -f "$proof_dest" || rollback_rc=1
  if [[ "$review_dir_created" -eq 1 ]]; then rmdir "$review_dir" 2>/dev/null || true; fi
  return "$rollback_rc"
}
export_failed() {
  local message="$1"
  if ! rollback_export; then
    echo "aic-dev-export-evidence.sh : $message ; restauration locale incomplète" >&2
  else
    echo "aic-dev-export-evidence.sh : $message ; index et fichiers antérieurs restaurés" >&2
  fi
  exit 1
}

mkdir -p "$review_dir" || exit 1
if [[ ! -e "$proof_dest" ]]; then
  proof_created=1
  cp "$proof" "$proof_dest" || export_failed "copie de la preuve impossible"
fi
if [[ -n "$discussion" && ! -e "$discussion_dest" ]]; then
  discussion_created=1
  cp "$discussion" "$discussion_dest" || export_failed "copie de la discussion impossible"
fi
git add -- "$proof_dest" || export_failed "indexation de la preuve impossible"
if [[ -n "$discussion_dest" ]]; then
  git add -- "$discussion_dest" || export_failed "indexation de la discussion impossible"
fi
printf 'EVIDENCE_EXPORT: proof=%s' "$proof_dest"
[[ -z "$discussion_dest" ]] || printf ' discussion=%s' "$discussion_dest"
printf '\n'
