#!/bin/bash
# build-knowledge-index.sh — Génère l'index JSON d'un hub knowledge.
#
# Usage:
#   bash .ai/scripts/build-knowledge-index.sh [--write] [hub_root]
#
# Par défaut, écrit le JSON sur stdout. Avec --write, écrit hub_root/index.json.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"
# shellcheck source=_knowledge.sh
. "$script_dir/_knowledge.sh"

require_cmd jq

usage() {
  sed -n '1,9p' "$0" | sed 's/^# \{0,1\}//'
}

write=0
hub_root="."
hub_set=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --write)
      write=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      if [[ "$hub_set" -eq 0 ]]; then
        hub_root="$1"
        hub_set=1
      else
        echo "Argument inconnu: $1" >&2
        usage >&2
        exit 2
      fi
      ;;
  esac
  shift
done

if [[ ! -d "$hub_root" ]]; then
  echo "❌ hub introuvable: $hub_root" >&2
  exit 1
fi
hub_root="$(cd "$hub_root" && pwd)"

# Une passe de lecture pour tout le hub (knowledge_collect_records), une
# validation sans processus par fiche, un seul jq pour l'index : la recherche
# du hub reconstruit cet index à chaque appel.
generate_index() {
  local records objects generated_at line issues rc
  records="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-records.XXXXXX")"
  objects="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-objects.XXXXXX")"
  trap 'rm -f "$records" "$objects"' RETURN

  knowledge_find_files "$hub_root" | knowledge_collect_records "$records"
  while IFS= read -r line; do
    knowledge_split_record "$line"
    set +e
    issues="$(knowledge_validate_record "$hub_root")"
    rc=$?
    set -e
    if [[ "$rc" -ne 0 ]]; then
      echo "$issues" >&2
      return 1
    fi
    printf '%s\n' "$line" >> "$objects"
  done < "$records"

  generated_at="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  # Champs optionnels (freshness.status, freshness.evidence, canonical_ref) :
  # présents seulement quand la fiche les renseigne.
  jq -Rn \
    --arg hub_prefix "$hub_root/" \
    --arg schema_version "$KNOWLEDGE_SCHEMA_VERSION" \
    --arg generated_at "$generated_at" '
      def items: if . == "" then [] else split("\u001e") end;
      {
        schema_version: $schema_version,
        generated_at: $generated_at,
        knowledge: [
          inputs | split("\u001f")
          | {
              id: .[3],
              type: .[4],
              title: .[5],
              summary: .[6],
              source_project: .[7],
              owner: .[8],
              confidence: .[9],
              freshness: ({checked_at: .[10]}
                + (if .[11] == "" then {} else {status: .[11]} end)
                + (if .[12] == "" then {} else {evidence: .[12]} end)),
              sensitivity: .[13],
              source_refs: (.[16] | items),
              usable_by: (.[17] | items),
              status: .[14]
            }
            + (if .[15] == "" then {} else {canonical_ref: .[15]} end)
            + {
              path: (.[0] | ltrimstr($hub_prefix)),
              uri: ("knowledge://" + .[7] + "/" + .[3])
            }
        ]
      }
    ' < "$objects"
}

if [[ "$write" -eq 0 ]]; then
  generate_index
  exit 0
fi

output="$hub_root/index.json"
# Le hub racine peut être un lien (résolu plus haut), mais sa destination
# index.json doit être un fichier régulier ou absente. Refuser avant tout
# temporaire/génération évite de suivre un lien, remplacer un lien cassé ou
# tenter de déplacer le résultat sur un dossier/périphérique.
if [[ -L "$output" ]]; then
  echo "❌ index refusé : index.json ne doit pas être un lien symbolique" >&2
  exit 1
fi
if [[ -e "$output" && ! -f "$output" ]]; then
  echo "❌ index refusé : index.json existe mais n'est pas un fichier régulier" >&2
  exit 1
fi
tmp_output="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-index.XXXXXX")"
trap 'rm -f "$tmp_output"' EXIT
generate_index > "$tmp_output"

if [[ -f "$output" ]]; then
  existing_contract="$(jq -S 'del(.generated_at)' "$output" 2>/dev/null || true)"
  new_contract="$(jq -S 'del(.generated_at)' "$tmp_output")"
  if [[ -n "$existing_contract" && "$existing_contract" == "$new_contract" ]]; then
    echo "index inchangé : ${output#$hub_root/}"
    exit 0
  fi
fi

mv "$tmp_output" "$output"
echo "index écrit : ${output#$hub_root/}"
