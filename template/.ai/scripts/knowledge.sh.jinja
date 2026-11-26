#!/bin/bash
# knowledge.sh — Flux workflow pour hub knowledge Git/Markdown.
#
# Usage:
#   bash .ai/scripts/knowledge.sh <publish|search|link|import|freshness> [options]

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"
# shellcheck source=_knowledge.sh
. "$script_dir/_knowledge.sh"

require_cmd jq

usage() {
  cat <<'HELP'
Usage: bash .ai/scripts/knowledge.sh <command> [options]

Commands:
  publish   Build a knowledge markdown candidate; writes only with --apply.
  search    Search the local knowledge hub (every term must match);
            each result says whether it is applicable and verified.
  link      Print an external_refs snippet for a knowledge URI
            (--relation applies|proposes for a business rule).
  impacts   List the features that apply or propose to change a rule,
            computed from the feature index (never maintained by hand).
  check-links  Report feature links to unknown, retracted, draft or
            local-copy knowledge (--strict exits 1 when any).
  import    Print a local markdown synthesis with provenance.
  freshness List checked_at/status metadata for the hub.

Common options:
  --hub <path>   Hub root. Defaults to AI_CONTEXT_KNOWLEDGE_HUB or current repo.
  --json         JSON output for search/link/impacts/check-links/import/freshness.

Business rules: see .ai/workflows/business-knowledge.md.

Reference forms:
  knowledge://<source_project>/<id>
  <source_project>/<id>
  <id> if unambiguous in the hub
HELP
}

die() {
  echo "knowledge: $*" >&2
  exit 1
}

default_hub_root() {
  if [[ -n "${AI_CONTEXT_KNOWLEDGE_HUB:-}" ]]; then
    printf '%s\n' "$AI_CONTEXT_KNOWLEDGE_HUB"
  else
    printf '%s\n' "."
  fi
}

resolve_hub_root() {
  local hub="$1"
  [[ -d "$hub" ]] || die "hub introuvable: $hub"
  (cd "$hub" && pwd -P)
}

# Politique d'écriture : le hub racine peut être un lien, déjà canonisé par
# resolve_hub_root. Sous cette racine, les destinations mutables doivent être
# des chemins réels : aucun lien symbolique n'est suivi, même s'il reste dans le
# hub. Ce contrôle décrit l'état observé ; il ne protège pas d'un processus
# concurrent qui remplacerait un chemin après la vérification.
guard_publish_destinations() {
  local hub_root="$1"
  local source_project="$2"
  local knowledge_id="$3"
  local hub_prefix="${hub_root%/}/"
  local knowledge_dir="${hub_prefix}knowledge"
  local source_dir="$knowledge_dir/$source_project"
  local target="$source_dir/$knowledge_id.md"
  local index_file="${hub_prefix}index.json"
  local physical

  [[ ! -L "$knowledge_dir" ]] || die "destination knowledge/ refusee: lien symbolique"
  if [[ -e "$knowledge_dir" ]]; then
    [[ -d "$knowledge_dir" ]] || die "destination knowledge/ invalide: dossier attendu"
    physical="$(cd "$knowledge_dir" && pwd -P)"
    [[ "$physical" == "$hub_root" || "$physical" == "$hub_prefix"* ]] \
      || die "destination knowledge/ hors du hub canonique"
  fi

  [[ ! -L "$source_dir" ]] || die "destination source refusee: lien symbolique ($source_project)"
  if [[ -e "$source_dir" ]]; then
    [[ -d "$source_dir" ]] || die "destination source invalide: dossier attendu ($source_project)"
    physical="$(cd "$source_dir" && pwd -P)"
    [[ "$physical" == "$hub_root" || "$physical" == "$hub_prefix"* ]] \
      || die "destination source hors du hub canonique: $source_project"
  fi

  if [[ -e "$target" || -L "$target" ]]; then
    if [[ -f "$target" && ! -L "$target" ]]; then
      die "la connaissance existe deja: ${target#"$hub_prefix"}"
    fi
    die "destination de connaissance refusee: lien ou dossier existant (${target#"$hub_prefix"})"
  fi

  [[ ! -L "$index_file" ]] || die "destination index.json refusee: lien symbolique"
  if [[ -e "$index_file" && ! -f "$index_file" ]]; then
    die "destination index.json invalide: fichier attendu"
  fi
}

yaml_quote() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '"%s"' "$value"
}

append_line() {
  local current="$1"
  local value="$2"
  if [[ -n "$current" ]]; then
    printf '%s\n%s\n' "$current" "$value"
  else
    printf '%s\n' "$value"
  fi
}

emit_yaml_list() {
  local values="$1"
  printf '%s\n' "$values" | while IFS= read -r value; do
    [[ -n "$value" ]] || continue
    printf '  - '
    yaml_quote "$value"
    printf '\n'
  done
}

load_index_json() {
  local hub_root="$1"
  bash "$script_dir/build-knowledge-index.sh" "$hub_root"
}

entry_matches_json() {
  local hub_root="$1"
  local ref="$2"
  load_index_json "$hub_root" | jq --arg ref "$ref" '
    [
      .knowledge[]
      | select(
          .uri == $ref
          or ((.source_project + "/" + .id) == $ref)
          or (.id == $ref)
        )
    ]
  '
}

require_entry_json() {
  local hub_root="$1"
  local ref="$2"
  local json="${3:-0}"
  local matches count entry status uri
  matches="$(entry_matches_json "$hub_root" "$ref")"
  count="$(printf '%s\n' "$matches" | jq 'length')"
  if [[ "$count" -eq 0 ]]; then
    die "connaissance introuvable: $ref"
  fi
  if [[ "$count" -gt 1 ]]; then
    printf '%s\n' "$matches" | jq -r '.[] | "- " + .uri' >&2
    die "reference ambigue: $ref"
  fi
  entry="$(printf '%s\n' "$matches" | jq '.[0]')"
  status="$(printf '%s\n' "$entry" | jq -r '.status')"
  if [[ "$status" == "retracted" ]]; then
    uri="$(printf '%s\n' "$entry" | jq -r '.uri')"
    if [[ "$json" -eq 1 ]]; then
      jq -nc --arg uri "$uri" '{error: "knowledge_retracted", status: "retracted", uri: $uri}' >&2
    else
      echo "knowledge: connaissance retiree: $uri" >&2
    fi
    return 1
  fi
  printf '%s\n' "$entry"
}

# --- Règles métier : autorité, liens feature -> règle, impacts -------------
# Contrat : .docs/features/workflow/knowledge-business-rule-links.md.
# `freshness.evidence` et `canonical_ref` ne sont pas (encore) portés par
# index.json (contrat core) : la V1 les lit dans le Markdown avec les helpers
# de _knowledge.sh. HANDOFF core ouvert pour les porter dans l'index.

# Index du hub enrichi des champs d'autorité, calculés pour chaque entrée :
#   authority    reference | local_copy | draft | deprecated | retracted
#   applicable   vrai seulement pour une règle publiée qui n'est pas une copie
#   verification verified | claimed_without_evidence | stale | unverified
#   divergence   copie locale dont le résumé diffère de la source applicable
load_authority_index_json() {
  local hub_root="$1"
  local index extras
  index="$(load_index_json "$hub_root")"
  # Une seule passe awk sur toutes les fiches (mêmes règles de lecture que
  # knowledge_fm_scalar / knowledge_fm_nested_scalar) : un appel par fiche
  # coûtait 2,4 fois la recherche historique sur un hub de 1 000 fiches.
  # Les chemins sont sûrs pour xargs : id et projet sont validés en kebab-case.
  # /dev/null en premier fichier : awk ne lit jamais l'entrée standard, même
  # quand le hub est vide.
  extras="$(
    printf '%s\n' "$index" | jq -r '.knowledge[].path' \
      | (cd "$hub_root" && xargs awk '
          function clean(v) {
            sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+#.*$/, "", v); sub(/[[:space:]]+$/, "", v)
            sub(/^"/, "", v); sub(/"$/, "", v); sub(/^\047/, "", v); sub(/\047$/, "", v)
            gsub(/\t/, " ", v)
            return v
          }
          function flush() { if (file != "") printf "%s\t%s\t%s\n", file, ev, can }
          FNR == 1 { flush(); file = FILENAME; fence = 0; in_fresh = 0; ev = ""; can = "" }
          /^---$/ { fence++; next }
          fence != 1 { next }
          /^freshness:[[:space:]]*$/ { in_fresh = 1; next }
          in_fresh && /^[^[:space:]]/ { in_fresh = 0 }
          in_fresh && ev == "" && /^[[:space:]]+evidence:/ { v = $0; sub(/^[[:space:]]+evidence:/, "", v); ev = clean(v) }
          can == "" && /^canonical_ref:/ { v = $0; sub(/^canonical_ref:/, "", v); can = clean(v) }
          END { flush() }
        ' /dev/null 2>/dev/null) \
      | jq -Rn '[inputs | split("\t") | {(.[0]): {evidence: (.[1] // ""), canonical_ref: (.[2] // "")}}] | add // {}'
  )"
  printf '%s\n' "$index" | jq --argjson extras "$extras" '
    def norm_uri: if test("^[a-z][a-z0-9+.-]*://") then . elif contains("/") then "knowledge://" + . else . end;
    (.knowledge | map(. + ($extras[.path] // {evidence: "", canonical_ref: ""})
      | .canonical_ref = (if .canonical_ref == "" then "" else (.canonical_ref | norm_uri) end))) as $entries
    | ($entries | map({(.uri): .}) | add // {}) as $by_uri
    | .knowledge = ($entries | map(
        . as $e
        | ($by_uri[$e.canonical_ref] // null) as $canonical
        | . + {
            authority: (
              if $e.status == "retracted" then "retracted"
              elif $e.canonical_ref != "" then "local_copy"
              elif $e.status == "published" then "reference"
              else $e.status end),
            verification: (
              if ($e.freshness.status // "") == "verified" and $e.evidence != "" then "verified"
              elif ($e.freshness.status // "") == "verified" then "claimed_without_evidence"
              elif ($e.freshness.status // "") == "stale" then "stale"
              else "unverified" end),
            canonical_status: (
              if $e.canonical_ref == "" then null
              elif $canonical == null then "missing"
              else $canonical.status end),
            divergence: ($e.canonical_ref != "" and $canonical != null and $canonical.summary != $e.summary)
          }
        | .applicable = (.authority == "reference")
      ))
  '
}

# Détection yq v4 : même règle que build-feature-index.sh (has_yq).
knowledge_has_yq() {
  command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -qE 'v?4\.'
}

# Sans yq, le repli awk de build-feature-index.sh ne lit que la valeur placée sur
# la ligne de la clé : une liste en bloc sous external_refs sort vide. Cette
# lecture dédiée complète l'index pour les trois clés de liens métier, en une
# seule passe awk pour toutes les fiches. À retirer quand l'index saura lire ces
# listes (HANDOFF core).
# Entrée : index JSON (stdin). Sortie : index dont external_refs.knowledge,
# knowledge_applies et knowledge_proposes sont remplacés par les listes lues.
complete_feature_links_without_yq() {
  local index root links
  index="$(cat)"
  root="$(cd "$script_dir/../.." && pwd)"
  links="$(
    printf '%s\n' "$index" | jq -j '.features[].path | . + "\u0000"' \
      | (cd "$root" && xargs -0 awk '
          function clean(v) {
            sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+#.*$/, "", v); sub(/[[:space:]]+$/, "", v)
            sub(/^"/, "", v); sub(/"$/, "", v); sub(/^\047/, "", v); sub(/\047$/, "", v)
            gsub(/\t/, " ", v)
            return v
          }
          function emit(k, v) { if (v != "") printf "%s\t%s\t%s\n", FILENAME, k, v }
          function seen(k) { printf "%s\t%s\t\n", FILENAME, k }
          FNR == 1 { fence = 0; in_refs = 0; indent = -1; key = "" }
          /^---[[:space:]]*$/ { fence++; next }
          fence != 1 { next }
          /^external_refs:/ { in_refs = 1; indent = -1; key = ""; next }
          in_refs && /^[^[:space:]#]/ { in_refs = 0; key = "" }
          !in_refs { next }
          /^[[:space:]]*(#.*)?$/ { next }
          {
            line = $0
            match(line, /^[[:space:]]*/); lead = RLENGTH
            if (key != "" && line ~ /^[[:space:]]*-([[:space:]]|$)/) {
              v = line; sub(/^[[:space:]]*-[[:space:]]*/, "", v); emit(key, clean(v)); next
            }
            if (indent < 0) indent = lead
            if (lead != indent) { key = ""; next }
            key = ""
            if (match(line, /^[[:space:]]*(knowledge|knowledge_applies|knowledge_proposes):/)) {
              k = line; sub(/^[[:space:]]*/, "", k); sub(/:.*$/, "", k)
              v = line; sub(/^[[:space:]]*[a-z_]+:/, "", v); v = clean(v)
              seen(k)
              if (v == "") { key = k }
              else if (v ~ /^\[/) {
                sub(/^\[/, "", v); sub(/\][[:space:]]*$/, "", v)
                n = split(v, parts, ",")
                for (i = 1; i <= n; i++) emit(k, clean(parts[i]))
              } else emit(k, v)
            }
          }
        ' /dev/null) \
      | jq -Rn '
          [inputs | split("\t") | {path: .[0], key: .[1], value: (.[2] // "")}]
          | group_by(.path)
          | map({key: .[0].path,
                 value: (group_by(.key) | map({key: .[0].key, value: [.[].value | select(. != "")]}) | from_entries)})
          | from_entries'
  )" || return 1
  printf '%s\n' "$index" | jq --argjson links "$links" '
    .features |= map(
      ($links[.path] // {}) as $l
      | .external_refs = (((.external_refs // {}) | if type == "object" then . else {} end)
          | del(.knowledge, .knowledge_applies, .knowledge_proposes) + $l)
    )'
}

# Index des fiches feature, calculé en mémoire (jamais réécrit sur disque).
# Un échec du constructeur est propagé (code 1, diagnostic sur stderr) : un
# index vide ne doit jamais passer pour un résultat valide.
load_feature_index_json() {
  local index
  index="$(bash "$script_dir/build-feature-index.sh")" || return 1
  printf '%s\n' "$index" | jq -e '.features | type == "array"' >/dev/null 2>&1 || return 1
  if ! knowledge_has_yq; then
    index="$(printf '%s\n' "$index" | complete_feature_links_without_yq)" || return 1
  fi
  printf '%s\n' "$index"
}

# Arrêt commun d'impacts et check-links quand l'index des fiches manque.
index_unavailable() {
  local json="${1:-0}"
  if [[ "$json" -eq 1 ]]; then
    jq -nc '{error: "feature_index_unavailable"}' >&2
  fi
  die "index des fiches indisponible"
}

# Liens métier d'une fiche, toutes formes admises : liste YAML, liste en
# ligne restée chaîne (repli sans yq), chaîne seule. Le lien historique
# `knowledge` est lu comme relation non qualifiée.
FEATURE_LINKS_JQ='
  def norm_uri: if test("^[a-z][a-z0-9+.-]*://") then . elif contains("/") then "knowledge://" + . else . end;
  def as_uris:
    (if type == "array" then map(tostring)
     elif type == "string" then (ltrimstr("[") | rtrimstr("]") | split(","))
     else [] end)
    | map(gsub("^[\\s\"'"'"']+|[\\s\"'"'"']+$"; "")) | map(select(length > 0)) | map(norm_uri);
  # Règle unique des URI feature:// : 2 segments (fiche locale) ou 3 (autre
  # dépôt), chacun non vide en kebab-case ; sinon invalid.
  def feature_uri_parts:
    (ltrimstr("feature://") | split("/")) as $s
    | if ($s | length) >= 2 and ($s | length) <= 3 and all($s[]; test("^[a-z0-9][a-z0-9._-]*$"))
      then {kind: (if ($s | length) == 2 then "local" else "external" end), segments: $s}
      else {kind: "invalid", segments: $s} end;
  def feature_links:
    (.external_refs // {}) as $r
    | (if ($r | type) == "object" then $r else {} end) as $r
    | [ (($r.knowledge_applies // null) | as_uris[] | {uri: ., relation: "applies"}),
        (($r.knowledge_proposes // null) | as_uris[] | {uri: ., relation: "proposes"}),
        (($r.knowledge // null) | as_uris[] | {uri: ., relation: "references"}) ];
'

normalize_ref_uri() {
  local ref="$1"
  case "$ref" in
    knowledge://*) printf '%s\n' "$ref" ;;
    */*) printf 'knowledge://%s\n' "$ref" ;;
    *) printf '%s\n' "" ;;
  esac
}

# Cible de lien vers une fiche feature : feature://<scope>/<id> (dépôt
# courant) ou feature://<dépôt>/<scope>/<id> (autre dépôt, non vérifiable ici).
run_impacts_feature() {
  local ref="$1" json="$2" path features result
  path="${ref#feature://}"
  [[ "$(jq -n --arg uri "$ref" "$FEATURE_LINKS_JQ"'$uri | feature_uri_parts | .kind')" != '"invalid"' ]] \
    || die "lien feature mal formé: $ref (feature://<scope>/<id> ou feature://<depot>/<scope>/<id>, segments en minuscules)"
  features="$(load_feature_index_json)" || index_unavailable "$json"
  result="$(jq -n --arg uri "$ref" --arg path "$path" --argjson features "$features" "$FEATURE_LINKS_JQ"'
    ($path | split("/")) as $seg
    | (if ($seg | length) == 2 then
        ([$features.features[] | select(.scope == $seg[0] and .id == $seg[1])] | first // null)
      else null end) as $target
    | {
        uri: $uri,
        known: (if ($seg | length) == 3 then null else ($target != null) end),
        status: (if $target == null then null else $target.status end),
        type: (if $target == null then null else $target.type end),
        target_kind: (if ($seg | length) == 3 then "external_feature" else "feature" end),
        impacts: [
          $features.features[] as $f
          | ($f | feature_links[])
          | select(.uri == $uri)
          | {
              feature: ($f.scope + "/" + $f.id),
              status: $f.status,
              relation: .relation,
              via: null,
              path: $f.path
            }
        ] | sort_by(.relation, .feature)
      }')"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$result"
    return 0
  fi
  printf '%s\n' "$result" | jq -r '
    def relation_label:
      if . == "applies" then "applique la règle"
      elif . == "proposes" then "propose de changer la règle"
      else "cite la règle (relation non qualifiée)" end;
    "Livrables liés à " + .uri
      + (if .known == null then " (fiche d'"'"'un autre dépôt, non vérifiable ici)"
         elif .known then " (fiche de type : " + .type + ", statut : " + .status + ")"
         else " (fiche absente de l'"'"'index)" end),
    (if (.impacts | length) == 0 then "Aucun livrable lié."
     else (.impacts[] | "- " + .feature + " [" + .status + "] " + (.relation | relation_label))
     end)'
}

run_impacts() {
  local hub ref json index matches count uri entry features result
  hub="$(default_hub_root)"
  ref=""
  json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      -h|--help)
        echo "Usage: knowledge impacts [--hub <path>] [--json] <knowledge-ref>"
        exit 0
        ;;
      *)
        [[ -z "$ref" ]] || die "impacts accepte une seule reference"
        ref="$1"
        shift
        ;;
    esac
  done
  [[ -n "$ref" ]] || die "impacts requiert une reference knowledge"
  if [[ "$ref" == feature://* ]]; then
    run_impacts_feature "$ref" "$json"
    return 0
  fi
  hub="$(resolve_hub_root "$hub")"
  index="$(load_authority_index_json "$hub")"
  # Une règle retirée reste interrogeable : ses livrables sont justement ceux à revoir.
  matches="$(printf '%s\n' "$index" | jq --arg ref "$ref" '
    [ .knowledge[] | select(.uri == $ref or ((.source_project + "/" + .id) == $ref) or (.id == $ref)) ]')"
  count="$(printf '%s\n' "$matches" | jq 'length')"
  if [[ "$count" -gt 1 ]]; then
    printf '%s\n' "$matches" | jq -r '.[] | "- " + .uri' >&2
    die "reference ambigue: $ref"
  fi
  if [[ "$count" -eq 1 ]]; then
    entry="$(printf '%s\n' "$matches" | jq '.[0]')"
    uri="$(printf '%s\n' "$entry" | jq -r '.uri')"
  else
    entry='null'
    uri="$(normalize_ref_uri "$ref")"
    [[ -n "$uri" ]] || die "connaissance introuvable: $ref (utiliser knowledge://<projet>/<id>)"
  fi
  features="$(load_feature_index_json)" || index_unavailable "$json"
  result="$(jq -n \
    --arg uri "$uri" \
    --argjson entry "$entry" \
    --argjson index "$index" \
    --argjson features "$features" "$FEATURE_LINKS_JQ"'
    # Une feature qui cite une copie locale de la règle est impactée elle aussi.
    ([$index.knowledge[] | select(.canonical_ref == $uri) | .uri]) as $copies
    | {
        uri: $uri,
        known: ($entry != null),
        status: (if $entry == null then null else $entry.status end),
        authority: (if $entry == null then null else $entry.authority end),
        impacts: [
          $features.features[] as $f
          | ($f | feature_links[])
          | select(.uri == $uri or (.uri as $u | $copies | index($u)))
          | {
              feature: ($f.scope + "/" + $f.id),
              status: $f.status,
              relation: .relation,
              via: (if .uri == $uri then null else .uri end),
              path: $f.path
            }
        ] | sort_by(.relation, .feature)
      }')"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$result"
    return 0
  fi
  printf '%s\n' "$result" | jq -r '
    def relation_label:
      if . == "applies" then "applique la règle"
      elif . == "proposes" then "propose de changer la règle"
      else "cite la règle (relation non qualifiée)" end;
    "Livrables liés à " + .uri
      + (if .known then " (statut : " + .status + ")" else " (référence absente du hub)" end),
    (if (.impacts | length) == 0 then "Aucun livrable lié."
     else (.impacts[] | "- " + .feature + " [" + .status + "] " + (.relation | relation_label)
       + (if .via then " via la copie locale " + .via else "" end))
     end)'
}

run_check_links() {
  local hub json strict index features issues count
  hub="$(default_hub_root)"
  json=0
  strict=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      --strict) strict=1; shift ;;
      -h|--help)
        echo "Usage: knowledge check-links [--hub <path>] [--json] [--strict]"
        exit 0
        ;;
      *) die "argument check-links inconnu: $1" ;;
    esac
  done
  hub="$(resolve_hub_root "$hub")"
  index="$(load_authority_index_json "$hub")"
  features="$(load_feature_index_json)" || index_unavailable "$json"
  issues="$(jq -n --argjson index "$index" --argjson features "$features" "$FEATURE_LINKS_JQ"'
    ($index.knowledge | map({(.uri): .}) | add // {}) as $by_uri
    | [ $features.features[] as $f
        | ($f | feature_links[]) as $l
        | ($by_uri[$l.uri] // null) as $k
        | (if ($l.uri | startswith("feature://")) then ($l.uri | feature_uri_parts) else null end) as $fp
        | (if $fp != null and $fp.kind == "local"
           then ([$features.features[] | select(.scope == $fp.segments[0] and .id == $fp.segments[1])] | first // null)
           else null end) as $ft
        | (if $fp != null and $fp.kind == "invalid" then "invalid"
           elif $fp != null and $fp.kind == "external" then "external"
           elif $fp != null and $fp.kind == "local" then
             (if $ft == null then "unknown"
              elif ($ft.status == "deprecated" or $ft.status == "archived") then "retired"
              elif $l.relation == "applies" and $ft.status == "draft" then "applies_draft"
              elif ($ft.type != "reference" and $ft.type != "contract") then "not_reference"
              else null end)
           elif $k == null then "unknown"
           elif $k.status == "retracted" then "retracted"
           elif $k.authority == "local_copy" then "local_copy"
           elif $l.relation == "applies" and $k.status == "draft" then "applies_draft"
           elif $l.relation == "applies" and $k.status == "deprecated" then "applies_deprecated"
           else null end) as $problem
        | select($problem != null)
        | {feature: ($f.scope + "/" + $f.id), path: $f.path, uri: $l.uri,
           relation: $l.relation, problem: $problem,
           canonical_ref: (if $k == null or $k.canonical_ref == "" then null else $k.canonical_ref end)}
      ]')"
  count="$(printf '%s\n' "$issues" | jq '[.[] | select(.problem != "external")] | length')"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$issues"
  elif [[ "$(printf '%s\n' "$issues" | jq 'length')" -eq 0 ]]; then
    echo "Liens métier : aucun problème."
  else
    printf '%s\n' "$issues" | jq -r '.[] |
      "- " + .feature + " -> " + .uri + " : "
      + (if .problem == "unknown" and (.uri | startswith("feature://")) then "fiche absente de l'"'"'index"
         elif .problem == "unknown" then "référence absente du hub"
         elif .problem == "invalid" then "lien feature mal formé"
         elif .problem == "external" then "fiche d'"'"'un autre dépôt, non vérifiable ici"
         elif .problem == "retired" then "fiche obsolète ou archivée"
         elif .problem == "not_reference" then "fiche de livrable citée comme source de règle (type reference ou contract attendu)"
         elif .problem == "retracted" then "règle retirée"
         elif .problem == "local_copy" then "copie locale citée ; source applicable : " + (.canonical_ref // "?")
         elif .problem == "applies_draft" then "applique un brouillon, non applicable"
         else "applique une règle obsolète" end)'
  fi
  if [[ "$strict" -eq 1 && "$count" -gt 0 ]]; then
    return 1
  fi
  return 0
}

run_search() {
  local hub query json index features results count
  hub="$(default_hub_root)"
  query=""
  json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      -h|--help)
        echo "Usage: knowledge search [--hub <path>] [--json] <query>"
        exit 0
        ;;
      *)
        if [[ -z "$query" ]]; then
          query="$1"
        else
          query="$query $1"
        fi
        shift
        ;;
    esac
  done
  [[ -n "$query" ]] || die "search requiert une requete"
  hub="$(resolve_hub_root "$hub")"
  query="$(printf '%s' "$query" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
  index="$(load_authority_index_json "$hub")"
  if ! features="$(load_feature_index_json)"; then
    echo "knowledge: propositions de changement non calculées : index des fiches indisponible" >&2
    features='{"features": []}'
  fi
  # Tous les termes doivent figurer (avant : la phrase entière). Toute entrée
  # trouvée par phrase l'est encore ; les accents sont repliés des deux côtés
  # (même repli que features-search.sh). Ordre : règles applicables, puis
  # phrase exacte, puis termes trouvés dans le titre, puis ordre de l'index.
  results="$(jq -n --arg q "$query" --argjson index "$index" --argjson features "$features" "$FEATURE_LINKS_JQ"'
    def fold:
      gsub("[àâä]"; "a"; "i") | gsub("[éèêë]"; "e"; "i") | gsub("[îï]"; "i"; "i")
      | gsub("[ôö]"; "o"; "i") | gsub("[ùûü]"; "u"; "i") | gsub("[ç]"; "c"; "i")
      | ascii_downcase;
    ($q | fold) as $phrase
    | ($phrase | [splits("\\s+")] | map(select(length > 0))) as $terms
    | ($index.knowledge | map({(.uri): .}) | add // {}) as $by_uri
    | [ $features.features[] as $f
        | select(["done", "deprecated", "archived"] | index($f.status) | not)
        | ($f | feature_links[]) | select(.relation == "proposes")
        | {uri, feature: ($f.scope + "/" + $f.id), status: $f.status}
      ] as $proposals
    | [ $index.knowledge | to_entries[]
        | .key as $pos | .value
        | select(.status != "retracted")
        | ([.id, .uri, .type, .title, .summary, .source_project, .owner, .status] | map(. // "") | join(" ") | fold) as $hay
        | select(all($terms[]; . as $t | $hay | contains($t)))
        | (.title | fold) as $title
        | . + {
            pending_proposals: [ .uri as $u | $proposals[] | select(.uri == $u) | {feature, status} ],
            _rank: [ (if .applicable then 0 else 1 end),
                     (if ($hay | contains($phrase)) then 0 else 1 end),
                     (0 - ([$terms[] | . as $t | select($title | contains($t))] | length)),
                     $pos ]
          }
      ] as $hits
    # Une copie locale trouvée renvoie à sa source applicable, même si la
    # source elle-même ne contient pas les termes cherchés.
    | ([$hits[] | .uri]) as $hit_uris
    | ([ $hits[] | select(.authority == "local_copy") | .canonical_ref
         | select(. as $c | $hit_uris | index($c) | not)
         | $by_uri[.] // empty | select(.applicable)
         | . + {matched_via: "canonical_ref",
                pending_proposals: [ .uri as $u | $proposals[] | select(.uri == $u) | {feature, status} ],
                _rank: [0, 1, 0, -1]} ] | unique_by(.uri)) as $sources
    | ($hits + $sources) | sort_by(._rank) | map(del(._rank))
  ')"
  count="$(printf '%s\n' "$results" | jq 'length')"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$results"
    [[ "$count" -gt 0 ]]
    return
  fi
  if [[ "$count" -eq 0 ]]; then
    echo "Aucun resultat."
    return 1
  fi
  printf '%s\n' "$results" | jq -r '.[] |
    "- " + .uri
    + " | " + .title
    + " | status=" + .status
    + " confidence=" + .confidence
    + " sensitivity=" + .sensitivity
    + " checked_at=" + .freshness.checked_at,
    "    " + (
      if .authority == "reference" then "règle applicable"
      elif .authority == "local_copy" then "copie locale, non applicable ; source applicable : " + .canonical_ref
        + (if .canonical_status == "missing" then " (introuvable dans le hub)"
           elif .canonical_status != "published" then " (statut " + .canonical_status + ")"
           elif .divergence then " ; ÉCART : le résumé diffère de la source"
           else "" end)
      elif .authority == "draft" then "brouillon, non applicable"
      elif .authority == "deprecated" then "obsolète, non applicable"
      else .authority end)
    + " ; " + (
      if .verification == "verified" then "vérifiée le " + .freshness.checked_at + " (preuve : " + .evidence + ")"
      elif .verification == "claimed_without_evidence" then "vérification non prouvée"
      elif .verification == "stale" then "vérification périmée"
      else "non vérifiée" end)
    + (if .matched_via == "canonical_ref" then " ; ajoutée comme source de la copie trouvée" else "" end),
    (.pending_proposals[] | "    changement proposé par " + .feature + " [" + .status + "], non en vigueur")'
}

emit_candidate_markdown() {
  printf '%s\n' "---"
  printf 'id: %s\n' "$publish_id"
  printf 'type: %s\n' "$publish_type"
  printf 'title: '; yaml_quote "$publish_title"; printf '\n'
  printf 'summary: '; yaml_quote "$publish_summary"; printf '\n'
  printf 'source_project: %s\n' "$publish_source_project"
  printf 'owner: '; yaml_quote "$publish_owner"; printf '\n'
  printf 'confidence: %s\n' "$publish_confidence"
  printf '%s\n' "freshness:"
  printf '  status: %s\n' "$publish_freshness_status"
  printf '  checked_at: %s\n' "$publish_checked_at"
  if [[ -n "$publish_evidence" ]]; then
    printf '  evidence: '; yaml_quote "$publish_evidence"; printf '\n'
  fi
  printf 'sensitivity: %s\n' "$publish_sensitivity"
  printf '%s\n' "source_refs:"
  emit_yaml_list "$publish_source_refs"
  printf '%s\n' "usable_by:"
  emit_yaml_list "$publish_usable_by"
  printf 'status: %s\n' "$publish_status"
  printf '%s\n\n' "---"
  printf '# %s\n\n' "$publish_title"
  printf '%s\n' "$publish_summary"
}

validate_candidate_file() (
  local candidate="$1"
  local tmp_hub
  tmp_hub="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-publish.XXXXXX")"
  trap 'rm -rf "$tmp_hub"' EXIT
  mkdir -p "$tmp_hub/knowledge/$publish_source_project"
  cp "$candidate" "$tmp_hub/knowledge/$publish_source_project/$publish_id.md"
  bash "$script_dir/check-knowledge.sh" "$tmp_hub" >/dev/null
)

run_publish() (
  local hub hub_prefix apply candidate target
  hub="$(default_hub_root)"
  apply=0
  publish_id=""
  publish_type=""
  publish_title=""
  publish_summary=""
  publish_source_project=""
  publish_owner=""
  publish_confidence=""
  publish_checked_at="$(date -u +%F)"
  publish_freshness_status=""
  publish_evidence=""
  publish_sensitivity=""
  publish_status="draft"
  publish_source_refs=""
  publish_usable_by=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --apply) apply=1; shift ;;
      --id) publish_id="${2:?--id requiert une valeur}"; shift 2 ;;
      --type) publish_type="${2:?--type requiert une valeur}"; shift 2 ;;
      --title) publish_title="${2:?--title requiert une valeur}"; shift 2 ;;
      --summary) publish_summary="${2:?--summary requiert une valeur}"; shift 2 ;;
      --source-project) publish_source_project="${2:?--source-project requiert une valeur}"; shift 2 ;;
      --owner) publish_owner="${2:?--owner requiert une valeur}"; shift 2 ;;
      --confidence) publish_confidence="${2:?--confidence requiert une valeur}"; shift 2 ;;
      --checked-at) publish_checked_at="${2:?--checked-at requiert une valeur}"; shift 2 ;;
      --freshness-status) publish_freshness_status="${2:?--freshness-status requiert une valeur}"; shift 2 ;;
      --evidence) publish_evidence="${2:?--evidence requiert une valeur}"; shift 2 ;;
      --sensitivity) publish_sensitivity="${2:?--sensitivity requiert une valeur}"; shift 2 ;;
      --status) publish_status="${2:?--status requiert une valeur}"; shift 2 ;;
      --source-ref) publish_source_refs="$(append_line "$publish_source_refs" "${2:?--source-ref requiert une valeur}")"; shift 2 ;;
      --usable-by) publish_usable_by="$(append_line "$publish_usable_by" "${2:?--usable-by requiert une valeur}")"; shift 2 ;;
      -h|--help)
        cat <<'HELP'
Usage: knowledge publish --hub <path> --id <id> --type <type> --title <title>
       --summary <text> --source-project <project> --owner <owner>
       --confidence <low|medium|high> --sensitivity <public|internal|restricted>
       --source-ref <ref>... --usable-by <target>... [--checked-at YYYY-MM-DD]
       [--freshness-status verified|stale|unknown] [--evidence <text>]
       [--status draft|published|deprecated|retracted] [--apply]

A business_rule is never marked verified by default: without --evidence its
freshness status is unknown, and --freshness-status verified requires --evidence.
HELP
        exit 0
        ;;
      *) die "argument publish inconnu: $1" ;;
    esac
  done

  for pair in \
    "id:$publish_id" \
    "type:$publish_type" \
    "title:$publish_title" \
    "summary:$publish_summary" \
    "source-project:$publish_source_project" \
    "owner:$publish_owner" \
    "confidence:$publish_confidence" \
    "sensitivity:$publish_sensitivity"; do
    key="${pair%%:*}"
    value="${pair#*:}"
    [[ -n "$value" ]] || die "publish requiert --$key"
  done
  [[ -n "$publish_source_refs" ]] || die "publish requiert au moins un --source-ref"
  [[ -n "$publish_usable_by" ]] || die "publish requiert au moins un --usable-by"
  [[ "$publish_id" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] \
    || die "id='$publish_id' invalide (kebab-case attendu)"
  [[ "$publish_source_project" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] \
    || die "source_project='$publish_source_project' invalide (kebab-case attendu)"
  # Règle métier : la date d'import n'est jamais une preuve de vérification.
  # Les autres types gardent leur défaut historique (verified).
  if [[ -z "$publish_freshness_status" ]]; then
    if [[ "$publish_type" == "business_rule" && -z "$publish_evidence" ]]; then
      publish_freshness_status="unknown"
    else
      publish_freshness_status="verified"
    fi
  fi
  if [[ "$publish_type" == "business_rule" && "$publish_freshness_status" == "verified" && -z "$publish_evidence" ]]; then
    die "business_rule verified requiert --evidence (preuve de la derniere verification)"
  fi

  hub="$(resolve_hub_root "$hub")"
  hub_prefix="${hub%/}/"
  target="${hub_prefix}knowledge/$publish_source_project/$publish_id.md"
  if [[ "$apply" -eq 1 ]]; then
    guard_publish_destinations "$hub" "$publish_source_project" "$publish_id"
  fi
  candidate="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-candidate.XXXXXX")"
  trap 'rm -f "$candidate"' EXIT
  emit_candidate_markdown > "$candidate"
  validate_candidate_file "$candidate" || die "candidate invalide"

  if [[ "$apply" -eq 0 ]]; then
    echo "Mode: dry-run (ajoute --apply pour ecrire)"
    echo "Path: ${target#"$hub_prefix"}"
    echo
    sed -n '1,220p' "$candidate"
    return 0
  fi

  bash "$script_dir/check-knowledge.sh" "$hub" >/dev/null || die "hub existant invalide"
  guard_publish_destinations "$hub" "$publish_source_project" "$publish_id"
  mkdir -p "$(dirname "$target")"
  mv "$candidate" "$target"
  echo "knowledge ecrite: ${target#"$hub_prefix"}"
  bash "$script_dir/build-knowledge-index.sh" --write "$hub"
  bash "$script_dir/check-knowledge.sh" "$hub"
)

feature_path_for_ref() {
  local feature_ref="$1"
  local target="$AI_CONTEXT_FEATURES_DIR/$feature_ref.md"
  [[ -f "$target" ]] || return 1
  printf '%s\n' "$target"
}

run_link() {
  local hub ref feature json entry feature_path uri relation refs_key status
  hub="$(default_hub_root)"
  ref=""
  feature=""
  json=0
  relation=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --feature) feature="${2:?--feature requiert scope/id}"; shift 2 ;;
      --json) json=1; shift ;;
      --relation) relation="${2:?--relation requiert applies ou proposes}"; shift 2 ;;
      -h|--help)
        echo "Usage: knowledge link [--hub <path>] [--feature scope/id] [--relation applies|proposes] [--json] <knowledge-ref>"
        exit 0
        ;;
      *)
        [[ -z "$ref" ]] || die "link accepte une seule reference"
        ref="$1"
        shift
        ;;
    esac
  done
  [[ -n "$ref" ]] || die "link requiert une reference knowledge"
  case "$relation" in
    "") refs_key="knowledge" ;;
    applies) refs_key="knowledge_applies" ;;
    proposes) refs_key="knowledge_proposes" ;;
    *) die "relation='$relation' invalide (applies ou proposes)" ;;
  esac
  hub="$(resolve_hub_root "$hub")"
  entry="$(require_entry_json "$hub" "$ref" "$json")"
  uri="$(printf '%s\n' "$entry" | jq -r '.uri')"
  status="$(printf '%s\n' "$entry" | jq -r '.status')"
  # Appliquer un brouillon ou une règle obsolète est permis mais signalé :
  # seule une règle publiée est en vigueur. Proposer un changement l'est toujours.
  if [[ "$relation" == "applies" && "$status" != "published" ]]; then
    echo "knowledge: attention, $uri est $status : non applicable en l'etat" >&2
  fi
  feature_path=""
  if [[ -n "$feature" ]]; then
    feature_path="$(feature_path_for_ref "$feature" 2>/dev/null || true)"
    [[ -n "$feature_path" ]] || die "feature introuvable: $feature"
  fi
  if [[ "$json" -eq 1 ]]; then
    jq -n --arg uri "$uri" --arg feature "$feature" --arg feature_path "$feature_path" \
      --arg key "$refs_key" --arg relation "${relation:-references}" \
      '{uri: $uri, feature: $feature, feature_path: $feature_path, relation: $relation, external_refs: {($key): [$uri]}}'
    return 0
  fi
  echo "Knowledge link"
  echo "- uri: $uri"
  [[ -n "$feature" ]] && echo "- feature: $feature ($feature_path)"
  echo
  if [[ -z "$relation" ]]; then
    cat <<EOF
external_refs:
  knowledge:
    - $uri
EOF
    return 0
  fi
  # Forme en ligne : sans yq, l'index des fiches ne lit sous external_refs
  # que les valeurs écrites sur la ligne de la clé (repli awk).
  cat <<EOF
external_refs:
  $refs_key: [$uri]
EOF
}

run_import() {
  local hub ref json entry
  hub="$(default_hub_root)"
  ref=""
  json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      -h|--help)
        echo "Usage: knowledge import [--hub <path>] [--json] <knowledge-ref>"
        exit 0
        ;;
      *)
        [[ -z "$ref" ]] || die "import accepte une seule reference"
        ref="$1"
        shift
        ;;
    esac
  done
  [[ -n "$ref" ]] || die "import requiert une reference knowledge"
  hub="$(resolve_hub_root "$hub")"
  entry="$(require_entry_json "$hub" "$ref" "$json")"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$entry"
    return 0
  fi
  printf '%s\n' "$entry" | jq -r '
    "## " + .title,
    "",
    "Source: `" + .uri + "`",
    "Owner: `" + .owner + "`",
    "Confidence: `" + .confidence + "`",
    "Sensitivity: `" + .sensitivity + "`",
    "Checked at: `" + .freshness.checked_at + "`",
    "",
    .summary,
    "",
    "Source refs:",
    (.source_refs[] | "- `" + . + "`"),
    "",
    "Usable by:",
    (.usable_by[] | "- `" + . + "`")
  '
}

run_freshness() {
  local hub json index
  hub="$(default_hub_root)"
  json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      -h|--help)
        echo "Usage: knowledge freshness [--hub <path>] [--json]"
        exit 0
        ;;
      *) die "argument freshness inconnu: $1" ;;
    esac
  done
  hub="$(resolve_hub_root "$hub")"
  index="$(load_index_json "$hub")"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$index" | jq '[.knowledge[] | {uri, title, owner, status, confidence, sensitivity, freshness}]'
    return 0
  fi
  if [[ "$(printf '%s\n' "$index" | jq '.knowledge | length')" -eq 0 ]]; then
    echo "Aucune connaissance."
    return 0
  fi
  printf '%s\n' "$index" | jq -r '.knowledge[] |
    "- " + .uri
    + " | checked_at=" + .freshness.checked_at
    + " status=" + (.freshness.status // "unknown")
    + " owner=" + .owner
    + " confidence=" + .confidence
    + " sensitivity=" + .sensitivity'
}

cmd="${1:-}"
case "$cmd" in
  ""|-h|--help|help)
    usage
    exit 0
    ;;
esac
shift

case "$cmd" in
  publish) run_publish "$@" ;;
  search) run_search "$@" ;;
  link) run_link "$@" ;;
  impacts) run_impacts "$@" ;;
  check-links) run_check_links "$@" ;;
  import) run_import "$@" ;;
  freshness) run_freshness "$@" ;;
  *)
    echo "Commande knowledge inconnue: $cmd" >&2
    usage >&2
    exit 1
    ;;
esac
