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
            local-copy knowledge (--strict exits 1 when any; --gate is
            strict only when knowledge.links_strict is true).
            feature://<repo>/... is checked when <repo> is declared under
            .ai/neighbors.local or AI_CONTEXT_NEIGHBOR_REPOS (read-only).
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
# `freshness.evidence` et `canonical_ref` sont portés par index.json (contrat
# core/knowledge-source-contract), présents seulement quand la fiche les
# renseigne ; ils sont recopiés ici à plat (`evidence`, `canonical_ref`, chaîne
# vide si absents), forme lue par la recherche et sa sortie JSON.

# Index du hub enrichi des champs d'autorité, calculés pour chaque entrée :
#   authority    reference | local_copy | draft | deprecated | retracted
#   applicable   vrai seulement pour une règle publiée qui n'est pas une copie
#   verification verified | claimed_without_evidence | stale | unverified
#   divergence   copie locale dont le résumé diffère de la source applicable
load_authority_index_json() {
  local hub_root="$1"
  load_index_json "$hub_root" | jq '
    def norm_uri: if test("^[a-z][a-z0-9+.-]*://") then . elif contains("/") then "knowledge://" + . else . end;
    (.knowledge | map(.evidence = (.freshness.evidence // "")
      | .canonical_ref = ((.canonical_ref // "") | if . == "" then "" else norm_uri end))) as $entries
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

# Index des fiches feature, calculé en mémoire (jamais réécrit sur disque).
# Un échec du constructeur est propagé (code 1, diagnostic sur stderr) : un
# index vide ne doit jamais passer pour un résultat valide.
load_feature_index_json() {
  local index
  index="$(bash "$script_dir/build-feature-index.sh")" || return 1
  printf '%s\n' "$index" | jq -e '.features | type == "array"' >/dev/null 2>&1 || return 1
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

# Arrêt commun quand la liste des voisins du dépôt courant est illisible :
# jamais de repli silencieux sur « aucun voisin » (les liens deviendraient
# external, non vérifiés).
neighbors_unavailable() {
  local json="${1:-0}"
  if [[ "$json" -eq 1 ]]; then
    jq -nc '{error: "neighbor_repos_unreadable"}' >&2
  fi
  die "liste des dépôts voisins illisible (voir le message ci-dessus)"
}

# Liens métier d'une fiche, toutes formes admises : liste YAML, liste en
# ligne restée chaîne (repli sans yq), chaîne seule. Le lien historique
# `knowledge` est lu comme relation non qualifiée.
# feature_uri_parts : règle unique de _knowledge.sh (KNOWLEDGE_FEATURE_URI_JQ).
FEATURE_LINKS_JQ="$KNOWLEDGE_FEATURE_URI_JQ"'
  def norm_uri: if test("^[a-z][a-z0-9+.-]*://") then . elif contains("/") then "knowledge://" + . else . end;
  def as_uris:
    (if type == "array" then map(tostring)
     elif type == "string" then (ltrimstr("[") | rtrimstr("]") | split(","))
     else [] end)
    | map(gsub("^[\\s\"'"'"']+|[\\s\"'"'"']+$"; "")) | map(select(length > 0)) | map(norm_uri);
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

# Racine du projet courant (même racine que build-feature-index.sh).
project_root="$(cd "$script_dir/../.." && pwd -P)"

# Chemins des dépôts voisins : propres à chaque poste, jamais versionnés.
# Lignes `nom=chemin` de <racine>/.ai/neighbors.local (lignes vides et lignes
# qui commencent par « # » ignorées) ; pour le dépôt courant seulement,
# AI_CONTEXT_NEIGHBOR_REPOS (paires `nom=chemin` séparées par « ; ») prime dès
# qu'elle est définie, même vide. Rendus en JSON {nom: chemin absolu} ; chemin
# relatif : relatif à la racine ; `~` : dossier personnel. Source absente : {}.
# Liste blanche : toute autre ligne, nom invalide ou nom en double fait
# échouer la lecture (code 1, message sur stderr), jamais ignorée.
# $1 : racine ; $2 : `own` pour le dépôt courant.
NEIGHBORS_FILE=".ai/neighbors.local"
neighbor_map_json() {
  local root="$1" mode="${2:-}" source entry name path abs out='{}' n=0
  local entries=() LC_ALL=C
  if [[ "$mode" == "own" && -n "${AI_CONTEXT_NEIGHBOR_REPOS+x}" ]]; then
    source="AI_CONTEXT_NEIGHBOR_REPOS"
    entry="$AI_CONTEXT_NEIGHBOR_REPOS"
    if [[ "$entry" == *$'\n'* ]]; then
      echo "knowledge: $source : paires séparées par « ; », sur une seule ligne" >&2
      return 1
    fi
    while [[ -n "$entry" ]]; do
      entries+=("${entry%%;*}")
      if [[ "$entry" == *";"* ]]; then entry="${entry#*;}"; else entry=""; fi
    done
  else
    source="$NEIGHBORS_FILE"
    if [[ -e "$root/$NEIGHBORS_FILE" || -L "$root/$NEIGHBORS_FILE" ]]; then
      if [[ ! -f "$root/$NEIGHBORS_FILE" || ! -r "$root/$NEIGHBORS_FILE" ]]; then
        echo "knowledge: $source : fichier illisible" >&2
        return 1
      fi
      while IFS= read -r entry || [[ -n "$entry" ]]; do
        entries+=("${entry%$'\r'}")
      done < "$root/$NEIGHBORS_FILE"
    fi
  fi
  for entry in ${entries[@]+"${entries[@]}"}; do
    n=$((n + 1))
    [[ "$entry" =~ ^[[:space:]]*$ || "$entry" == "#"* ]] && continue
    name="${entry%%=*}"
    path="${entry#*=}"
    if [[ "$entry" != *=* || "$path" == *=* || -z "$path" || "$path" == *[\"\']* \
      || "$path" =~ ^[[:space:]] || "$path" =~ [[:space:]]$ ]]; then
      echo "knowledge: $source : entrée $n refusée, attendu « nom=chemin » (un seul « = », chemin sans guillemets ni espace au bord) : $entry" >&2
      return 1
    fi
    if [[ ! "$name" =~ ^[a-z0-9][a-z0-9._-]*$ ]]; then
      echo "knowledge: $source : nom invalide (minuscules, chiffres, . _ -) : $name" >&2
      return 1
    fi
    if jq -e --arg n "$name" 'has($n)' >/dev/null <<<"$out"; then
      echo "knowledge: $source : nom en double : $name" >&2
      return 1
    fi
    # shellcheck disable=SC2088  # `~` littéral écrit dans le fichier local.
    case "$path" in
      "~") path="$HOME" ;;
      "~/"*) path="$HOME/${path#\~/}" ;;
      /*|[A-Za-z]:*) ;;
      *) path="$root/$path" ;;
    esac
    abs="$(cd "$path" 2>/dev/null && pwd -P)" || abs="$path"
    out="$(jq -c --arg n "$name" --arg p "$abs" '. + {($n): $p}' <<<"$out")"
  done
  printf '%s\n' "$out"
}

# La liste ne s'écrit plus dans la configuration versionnée : une clé restée là
# arrête la commande au lieu d'être ignorée.
refuse_versioned_neighbors() {
  local json="${1:-0}" file
  for file in .ai/config.yml .ai/project/config.yml; do
    [[ -f "$project_root/$file" ]] || continue
    if grep -Eq "^([^#]*[^A-Za-z0-9_#])?neighbor_repos[\"']?[[:space:]]*:" "$project_root/$file"; then
      echo "knowledge: $file : la clé neighbor_repos n'est plus lue ; déplacer chaque voisin dans $NEIGHBORS_FILE (une ligne « nom=chemin », non versionnée)" >&2
      neighbors_unavailable "$json"
    fi
  done
}

# Index des fiches d'un dépôt voisin, sur stdout. Aucun script du voisin n'est
# exécuté et rien n'y est écrit : ses seules fiches (et sa configuration, lue
# comme donnée) sont copiées dans un dossier temporaire, où le constructeur
# d'index du dépôt courant les lit. Code non nul : voisin illisible.
neighbor_feature_index() {
  local root="$1" docs shadow rc=0
  docs="$(_read_yaml_top_scalar docs_root "$root/.ai/config.yml")"
  docs="${docs:-.docs}"
  docs="${docs#./}"
  docs="${docs%/}"
  case "$docs" in
    /*|..|../*|*/..|*/../*|"") return 1 ;;
  esac
  [[ -d "$root/$docs/features" ]] || return 1
  shadow="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-neighbor.XXXXXX")" || return 1
  mkdir -p "$shadow/.ai/scripts" "$shadow/.ai/schema" "$shadow/$docs"
  cp "$script_dir/_lib.sh" "$script_dir/_vcs.sh" "$script_dir/build-feature-index.sh" "$shadow/.ai/scripts/" \
    && { [[ ! -f "$script_dir/../schema/feature.schema.json" ]] || cp "$script_dir/../schema/feature.schema.json" "$shadow/.ai/schema/"; } \
    && { [[ ! -f "$root/.ai/config.yml" ]] || cp "$root/.ai/config.yml" "$shadow/.ai/config.yml"; } \
    && cp -RP "$root/$docs/features" "$shadow/$docs/" \
    && AI_CONTEXT_DOCS_ROOT="$docs" bash "$shadow/.ai/scripts/build-feature-index.sh" 2>/dev/null || rc=1
  rm -rf "$shadow"
  return "$rc"
}

# Valeur d'une clé de premier niveau d'un fichier YAML (`docs_root: ".docs"`),
# guillemets retirés ; vide si absente.
_read_yaml_top_scalar() {
  [[ -f "$2" ]] || return 0
  awk -v key="$1" '
    $0 ~ ("^" key ":") {
      v = $0; sub("^" key ":[[:space:]]*", "", v); sub(/[[:space:]]+#.*$/, "", v)
      gsub(/^["\047]|["\047]$/, "", v); print v; exit
    }' "$2"
}

# Dépôts lus pour résoudre les liens feature:// : le dépôt courant (name null),
# puis chaque voisin déclaré, dans un fichier JSON (tableau). Un voisin est lu
# en lecture seule (neighbor_feature_index) ; dossier absent, sans fiches ou
# illisible : available false.
# $1 : index des fiches du dépôt courant ; $2 : fichier de sortie ;
# $3 (optionnel) : noms à lire, séparés par des espaces (défaut : tous).
load_repos_json() {
  local features="$1" out="$2" only="${3-__all__}" own name path idx nb lines seen_roots=""
  own="$(neighbor_map_json "$project_root" own)" || return 1
  lines="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-repos.XXXXXX")"
  jq -c --arg root "$project_root" --argjson nb "$own" \
    '{name: null, root: $root, available: true, neighbors: $nb, features: .features}' <<<"$features" > "$lines"
  while IFS=$'\t' read -r name path; do
    [[ -n "$name" ]] || continue
    if [[ "$only" != "__all__" && " $only " != *" $name "* ]]; then
      continue
    fi
    # Un même checkout déclaré sous plusieurs noms n'est lu qu'une fois : les
    # alias restent dans la table des voisins pour résoudre les liens.
    if [[ "$path" == "$project_root" || " $seen_roots " == *" $path "* ]]; then
      continue
    fi
    seen_roots+=" $path"
    if [[ -d "$path" ]] && idx="$(neighbor_feature_index "$path")" \
      && jq -e '.features | type == "array"' >/dev/null 2>&1 <<<"$idx"; then
      nb="$(neighbor_map_json "$path")" || nb='{}'
      jq -c --arg n "$name" --arg root "$path" --argjson nb "$nb" \
        '{name: $n, root: $root, available: true, neighbors: $nb, features: .features}' <<<"$idx" >> "$lines"
    else
      jq -nc --arg n "$name" --arg root "$path" \
        '{name: $n, root: $root, available: false, neighbors: {}, features: []}' >> "$lines"
    fi
  done < <(jq -r 'to_entries[] | [.key, .value] | @tsv' <<<"$own")
  jq -s '.' "$lines" > "$out"
  rm -f "$lines"
}

# Résolution d'un lien feature:// vu depuis un dépôt : {root, scope, id, repo}
# ou null (autre dépôt non déclaré dans ce dépôt).
REPOS_JQ='
  def link_target($repo):
    feature_uri_parts as $p
    | if $p.kind == "local" then {root: $repo.root, scope: $p.segments[0], id: $p.segments[1], repo: $repo.name}
      elif $p.kind == "external" then
        ($repo.neighbors[$p.segments[0]] // null) as $r
        | if $r == null then null else {root: $r, scope: $p.segments[1], id: $p.segments[2], repo: $p.segments[0]} end
      else null end;
  def repo_at($repos; $root): [$repos[] | select(.root == $root)] | first // null;
  def fiche_in($repo; $t): [$repo.features[] | select(.scope == $t.scope and .id == $t.id)] | first // null;
'

# Cible de lien vers une fiche feature : feature://<scope>/<id> (dépôt
# courant) ou feature://<dépôt>/<scope>/<id> (autre dépôt). Un autre dépôt
# indiqué dans .ai/neighbors.local et présent sur le poste est résolu, et
# ses fiches qui citent la même fiche sont listées ; sinon il reste non
# vérifiable ici.
run_impacts_feature() {
  local ref="$1" json="$2" features result repos_file
  [[ "$(jq -n --arg uri "$ref" "$FEATURE_LINKS_JQ"'$uri | feature_uri_parts | .kind')" != '"invalid"' ]] \
    || die "lien feature mal formé: $ref (feature://<scope>/<id> ou feature://<depot>/<scope>/<id>, segments en minuscules)"
  features="$(load_feature_index_json)" || index_unavailable "$json"
  repos_file="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-repos-json.XXXXXX")"
  load_repos_json "$features" "$repos_file" || { rm -f "$repos_file"; neighbors_unavailable "$json"; }
  result="$(jq -n --arg uri "$ref" --slurpfile repos "$repos_file" "$FEATURE_LINKS_JQ$REPOS_JQ"'
    $repos[0] as $repos
    | $repos[0] as $self
    | ($uri | link_target($self)) as $t
    | (if $t == null then null else repo_at($repos; $t.root) end) as $trepo
    | (if $trepo != null and $trepo.available then fiche_in($trepo; $t) else null end) as $target
    | ($uri | feature_uri_parts | .segments | length) as $nseg
    | {
        uri: $uri,
        known: (if $nseg == 2 then ($target != null)
                elif $trepo != null and $trepo.available then ($target != null)
                else null end),
        status: (if $target == null then null else $target.status end),
        type: (if $target == null then null else $target.type end),
        target_kind: (if $nseg == 3 then "external_feature" else "feature" end),
        repo: (if $nseg == 3 then ($uri | feature_uri_parts | .segments[0]) else null end),
        repo_available: (if $nseg == 3 then (if $trepo == null then null else $trepo.available end) else null end),
        impacts: (
          [ $repos[] as $r
            | select($r.available)
            | $r.features[] as $f
            | ($f | feature_links[])
            | select(if $t == null then ($r.name == null and .uri == $uri)
                     else ((.uri | startswith("feature://")) and ((.uri | link_target($r)) as $lt
                           | $lt != null and $lt.root == $t.root and $lt.scope == $t.scope and $lt.id == $t.id))
                     end)
            | {
                feature: ($f.scope + "/" + $f.id),
                status: $f.status,
                relation: .relation,
                via: null,
                path: $f.path,
                repo: $r.name
              }
          ] | sort_by(.repo // "", .relation, .feature))
      }')"
  rm -f "$repos_file"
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
      + (if .known == null and .repo_available == false then " (dépôt voisin " + .repo + " illisible sur ce poste : indiquer le chemin de " + .repo + " dans .ai/neighbors.local ou AI_CONTEXT_NEIGHBOR_REPOS)"
         elif .known == null then " (fiche d'"'"'un autre dépôt, non vérifiable ici : indiquer le chemin de " + .repo + " dans .ai/neighbors.local ou AI_CONTEXT_NEIGHBOR_REPOS)"
         elif .known then " (fiche de type : " + .type + ", statut : " + .status + ")"
         else " (fiche absente" + (if .repo then " du dépôt " + .repo else " de l'"'"'index" end) + ")" end),
    (if (.impacts | length) == 0 then "Aucun livrable lié."
     else (.impacts[] | "- " + (if .repo then "[" + .repo + "] " else "" end) + .feature + " [" + .status + "] " + (.relation | relation_label))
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
  refuse_versioned_neighbors "$json"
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
  local hub json strict gate index features issues count repos_file needed
  hub="$(default_hub_root)"
  json=0
  strict=0
  gate=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      --strict) strict=1; shift ;;
      --gate) gate=1; shift ;;
      -h|--help)
        echo "Usage: knowledge check-links [--hub <path>] [--json] [--strict | --gate]"
        echo "  --gate : bloquant seulement si knowledge.links_strict vaut true (.ai/config.yml), sinon informatif."
        exit 0
        ;;
      *) die "argument check-links inconnu: $1" ;;
    esac
  done
  if [[ "$gate" -eq 1 ]]; then
    case "$(project_config_scalar knowledge links_strict AI_CONTEXT_KNOWLEDGE_LINKS_STRICT "$project_root")" in
      true|1|yes) strict=1 ;;
      *) strict=0 ;;
    esac
  fi
  refuse_versioned_neighbors "$json"
  hub="$(resolve_hub_root "$hub")"
  index="$(load_authority_index_json "$hub")"
  features="$(load_feature_index_json)" || index_unavailable "$json"
  # Seuls les dépôts voisins cités par un lien sont lus.
  needed="$(jq -r "$FEATURE_LINKS_JQ"'
    [.features[] | feature_links[] | .uri | select(startswith("feature://"))
     | feature_uri_parts | select(.kind == "external") | .segments[0]] | unique | join(" ")' <<<"$features")"
  repos_file="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-repos-json.XXXXXX")"
  load_repos_json "$features" "$repos_file" "$needed" || { rm -f "$repos_file"; neighbors_unavailable "$json"; }
  issues="$(jq -n --argjson index "$index" --slurpfile repos "$repos_file" "$FEATURE_LINKS_JQ$REPOS_JQ"'
    $repos[0] as $repos
    | $repos[0] as $self
    | ($index.knowledge | map({(.uri): .}) | add // {}) as $by_uri
    | [ $self.features[] as $f
        | ($f | feature_links[]) as $l
        | ($by_uri[$l.uri] // null) as $k
        | (if ($l.uri | startswith("feature://")) then ($l.uri | feature_uri_parts) else null end) as $fp
        | (if $fp != null and $fp.kind != "invalid" then ($l.uri | link_target($self)) else null end) as $t
        | (if $t == null then null else repo_at($repos; $t.root) end) as $trepo
        | (if $trepo != null and $trepo.available then fiche_in($trepo; $t) else null end) as $ft
        | (if $fp != null and $fp.kind == "invalid" then "invalid"
           elif $fp != null and $t == null then "external"
           elif $fp != null and ($trepo == null or ($trepo.available | not)) then "neighbor_unavailable"
           elif $fp != null then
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
           repo: (if $fp != null and $fp.kind == "external" then $fp.segments[0] else null end),
           canonical_ref: (if $k == null or $k.canonical_ref == "" then null else $k.canonical_ref end)}
      ]')"
  rm -f "$repos_file"
  # En --strict, tout problème compte, external et neighbor_unavailable
  # compris : un lien qui n'a pas pu être vérifié ne passe jamais, quelle que
  # soit la liste des voisins.
  count="$(printf '%s\n' "$issues" | jq 'length')"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$issues"
  elif [[ "$(printf '%s\n' "$issues" | jq 'length')" -eq 0 ]]; then
    echo "Liens métier : aucun problème."
  else
    printf '%s\n' "$issues" | jq -r '.[] |
      "- " + .feature + " -> " + .uri + " : "
      + (if .problem == "unknown" and .repo != null then "fiche absente du dépôt " + .repo
         elif .problem == "unknown" and (.uri | startswith("feature://")) then "fiche absente de l'"'"'index"
         elif .problem == "unknown" then "référence absente du hub"
         elif .problem == "invalid" then "lien feature mal formé"
         elif .problem == "external" then "fiche d'"'"'un autre dépôt, non vérifiable ici : indiquer le chemin de " + .repo + " dans .ai/neighbors.local ou AI_CONTEXT_NEIGHBOR_REPOS"
         elif .problem == "neighbor_unavailable" then "dépôt voisin " + .repo + " illisible sur ce poste : indiquer le chemin de " + .repo + " dans .ai/neighbors.local ou AI_CONTEXT_NEIGHBOR_REPOS"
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
