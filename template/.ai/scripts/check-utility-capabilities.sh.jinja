#!/bin/bash
# check-utility-capabilities.sh — Validate capabilities in the Feature Mesh.
# --index <file> is an internal reuse of the freshly built mesh (not a second registry).
# No config + no capabilities: compatible no-op. Declared capabilities require roots.
set -euo pipefail
script_dir="$(cd "$(dirname "$0")" && pwd)"
. "$script_dir/_lib.sh"
require_cmd jq
cd "$script_dir/../.."
repo_root="$(pwd -P)"
if [[ $# -eq 0 ]]; then
  # The public entry validates raw YAML too; --index is internal to check-features.
  exec bash "$script_dir/check-features.sh" --no-write
elif [[ $# -eq 2 && "$1" == '--index' ]]; then
  index="$2"
else
  echo 'Usage: check-utility-capabilities.sh [--index <fresh-index>]' >&2; exit 2
fi
config=.ai/project/utility-roots.json
fail() { echo "❌ utility-capabilities: $*" >&2; exit 1; }
jq -e '.features | type == "array"' "$index" >/dev/null || fail 'invalid mesh'
# Même filtre de statut que la validation : un fournisseur retiré ne compte pas,
# et ne réclame donc pas de configuration de racines.
count=$(jq '[.features[]
  | select(.status != "archived" and .status != "deprecated")
  | select((.capabilities // []) != [])] | length' "$index")
if [[ ! -f "$config" ]]; then
  [[ "$count" -eq 0 ]] || fail 'missing .ai/project/utility-roots.json'
  echo '✓ utility-capabilities: no declared capabilities (legacy adoption pending)'; exit 0
fi
jq -e '
  .version == 1 and (.roots | type == "array") and
  all(.roots[]; (.environment | type == "string") and
    (.environment | test("^[a-z0-9]+(-[a-z0-9]+)*$")) and
    (.root | type == "string" and length > 0)) and
  ([.roots[].environment] | length == (unique | length))
' "$config" >/dev/null || fail 'invalid roots / duplicate environment'
while IFS=$'\t' read -r environment root; do
  is_path_within_repo "$root" || fail "unsafe root for $environment: $root"
  case "$root" in .|*/|*\\*|*'*'*|*'?'*|*'['*|*/./*|./*|*//*|*$'\r'*) fail "noncanonical root for $environment: $root" ;; esac
  [[ -d "$root" ]] || fail "missing root for $environment: $root"
  resolved=$(cd "$root" && pwd -P)
  [[ "$resolved" == "$repo_root/"* ]] || fail "root outside repository for $environment: $root"
done < <(jq -r '.roots[] | [.environment,.root] | @tsv' "$config")
errors=$(jq -r --slurpfile config "$config" '
  def relevant: .status != "archived" and .status != "deprecated";
  [.features[] | select(relevant) | . as $f | (.capabilities // [])[] |
    {key: ., feature: ($f.scope+"/"+$f.id), type: $f.type, status: $f.status,
     touches: $f.touches, keywords: $f.keywords}] as $caps |
  ($caps | group_by(.key)[] | select(length > 1) |
    "duplicate provider: \(.[0].key) -> \(map(.feature)|join(", "))"),
  # Chaque touch est confronte a la racine de CHACUNE des capacites de la fiche :
  # deux environnements sur une meme fiche sont structurellement impossibles.
  # Le dire explicitement plutot que via un message de racine trompeur.
  # (Pas d apostrophe ici : ce commentaire vit dans un litteral shell simple.)
  ($caps | group_by(.feature)[] |
    ([.[].key | split("/")[0]] | unique) as $envs |
    select(($envs|length) > 1) |
    "one environment per document: \(.[0].feature) -> \($envs|join(", "))"),
  ($caps[] | . as $c |
    if (.key | type) != "string" then "invalid capability key"
    elif (.key | test("^[a-z0-9]+(-[a-z0-9]+)*/[a-z0-9]+(-[a-z0-9]+)*$") | not) then "invalid capability: \(.key)"
    else ([ $config[0].roots[] | select(.environment == ($c.key|split("/")[0])) ]) as $roots |
      if ($roots|length) != 1 then "missing environment: \(.key)"
      elif .type != "contract" then "capability requires type contract: \(.feature)"
      elif (.keywords|length) == 0 then "capability requires search keywords: \(.feature)"
      elif (.touches|length) == 0 then "capability requires implementation touches: \(.feature)"
      else .touches[] | select(startswith($roots[0].root+"/") | not) |
        "implementation outside canonical root: \($c.feature) -> \(.)"
      end
    end)
' "$index") || fail 'invalid capability metadata'
[[ -z "$errors" ]] || fail "$errors"
# Check lexical and physical containment; directories/globs cannot hide symlinks.
while IFS=$'\t' read -r root touch; do
  is_path_within_repo "$touch" || fail "unsafe implementation: $touch"
  case "$touch" in *\\*|*/./*|*//*|*$'\r'*) fail "noncanonical implementation: $touch" ;; esac
  case "$touch" in *'*'*|*'?'*|*'['*) fail "capability touches must name files, not globs: $touch" ;; esac
  [[ -f "$touch" && ! -L "$touch" ]] || fail "implementation file absent or linked: $touch"
  parent=$(cd "$(dirname "$touch")" && pwd -P)
  physical_root=$(cd "$root" && pwd -P)
  [[ "$parent" == "$physical_root" || "$parent" == "$physical_root/"* ]] || fail "implementation outside canonical root: $touch"
done < <(jq -r --slurpfile config "$config" '
  .features[] | select(.status != "archived" and .status != "deprecated") |
  . as $f | (.capabilities // [])[] | split("/")[0] as $env |
  $config[0].roots[] | select(.environment == $env) | .root as $root |
  $f.touches[] | [$root,.] | @tsv
' "$index" | sort -u)
echo "✓ utility-capabilities: $count provider documents checked"
