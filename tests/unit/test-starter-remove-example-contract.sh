#!/bin/bash
# test-starter-remove-example-contract.sh — core/starter-engine.
#
# `make remove-example` retire l'exemple `notes` du contrat OpenAPI avec yq v4. L'expression de
# chaque application est extraite de son Makefile et jouée sur le contrat livré,
# sans Docker : une coupure de ligne dans l'expression la faisait refuser par yq, après que
# les dossiers de l'exemple avaient déjà été supprimés.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $*" >&2; exit 1; }

( . "$repo_root/.ai/scripts/_lib.sh"; yq_v4 ) || { echo "⏭️  test-starter-remove-example-contract SKIP (yq v4 absent)"; exit 0; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-remove-example.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
contract="$repo_root/template/apps/api/openapi.yaml"

count=0
for makefile in "$repo_root"/template/apps/*/Makefile; do
  name="$(basename "$(dirname "$makefile")")"
  # L'expression entre apostrophes, avec les « $$ » de make rendus au shell.
  perl -0777 -ne 'print $1 if /\$\$yq \x27([^\x27]*)\x27/' "$makefile" | sed 's/\$\$/$/g' > "$tmp/expression"
  [[ -s "$tmp/expression" ]] || fail "$name : appel de yq introuvable dans remove-example"
  yq "$(cat "$tmp/expression")" - < "$contract" > "$tmp/apres.yaml" 2> "$tmp/err" \
    || fail "$name : yq refuse l'expression de remove-example : $(cat "$tmp/err")"
  ! grep -nE '/v1/notes|NoteCreate|NotePage|NoteId' "$tmp/apres.yaml" || fail "$name : l'exemple reste dans le contrat"
  [[ "$(yq '.paths | length' "$tmp/apres.yaml")" -gt 0 ]] || fail "$name : le contrat est vidé"
  count=$((count + 1))
done
[[ "$count" -eq 6 ]] || fail "$count applications contrôlées, 6 attendues"
echo "✅ test-starter-remove-example-contract PASS"
