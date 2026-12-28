#!/bin/bash
# controles-github.sh — Dit si les contrôles GitHub sont verts et complets sur un commit, avant de publier
# (quality/gate-rapide, RELEASE.md § 6). Lecture seule.
#
# Usage : bash .ai/project/scripts/controles-github.sh [<commit>]   (défaut : HEAD)
#
# Une demande de fusion ne joue qu'une partie des tests : seul compte un passage de la branche principale, planifié
# ou à la demande. Windows signale sans bloquer : un passage peut être vert avec des tests rouges sous Windows.
# Sortie : une ligne par contrôle, puis `CONTROLES: ok|refus commit=<sha>`.
# Code : 0 si les quatre sont verts, 1 sinon, 2 si GitHub ou le commit est illisible.

set -uo pipefail

controles="ai-context-check template-smoke-test starters-matrix copier-floor"

[[ $# -le 1 ]] || { sed -n '5p' "$0" | sed 's/^# //' >&2; exit 2; }
for c in git gh jq; do command -v "$c" >/dev/null 2>&1 || { echo "controles-github.sh : $c introuvable" >&2; exit 2; }; done
sha="$(git rev-parse --verify -q "${1:-HEAD}^{commit}")" || { echo "controles-github.sh : commit inconnu '${1:-HEAD}'" >&2; exit 2; }
depot="$(git remote get-url origin 2>/dev/null | sed -E 's#/$##; s#\.git$##; s#^.*[:/]([^/:]+/[^/]+)$#\1#')"
[[ "$depot" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || { echo "controles-github.sh : dépôt GitHub introuvable dans origin" >&2; exit 2; }

passages="$(gh api "repos/$depot/actions/runs?head_sha=$sha&per_page=100")" \
  && jq -e '.workflow_runs | type == "array"' >/dev/null 2>&1 <<<"$passages" \
  || { echo "controles-github.sh : passages GitHub illisibles pour $depot" >&2; exit 2; }

refus=0
for c in $controles; do
  # Dernier passage complet : ni une demande de fusion, ni un essai à vide de starters-matrix.
  etat="$(jq -r --arg c "$c" '[.workflow_runs[] | select(.name == $c and .event != "pull_request"
    and ((.display_title // "") | contains("(essai à vide)") | not))]
    | sort_by(.created_at) | last | if . == null then "absent" else (.conclusion // .status) + " " + .html_url end' <<<"$passages")"
  case "$etat" in
    success\ *) echo "✅ $c : ${etat#* }" ;;
    absent) echo "❌ $c : aucun passage complet ; le lancer sur la branche principale : gh workflow run $c.yml"; refus=1 ;;
    *) echo "❌ $c : $etat"; refus=1 ;;
  esac
done
[[ "$refus" -eq 0 ]] && { echo "CONTROLES: ok commit=$sha"; exit 0; }
echo "CONTROLES: refus commit=$sha"
exit 1
