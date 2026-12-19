#!/bin/bash
# knowledge.sh — Flux workflow pour hub knowledge Git/Markdown.
#
# Usage:
#   bash .ai/scripts/knowledge.sh <publish|search|link|impacts|check-links|copies|repos|import|freshness> [options]

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"
# shellcheck source=_knowledge.sh
. "$script_dir/_knowledge.sh"
# Lecteur de relecture des références (capacité aic-shell/knowledge-reference-review),
# livré avec ce script ; absent d'une copie partielle, check-links saute le
# contrôle `stale_divergence`.
if [[ -f "$script_dir/_knowledge-review.sh" ]]; then
  # shellcheck source=_knowledge-review.sh
  . "$script_dir/_knowledge-review.sh"
fi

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
            check-links --declaration [--created] [--changed] [--staged]
            [<scope>/<id>...] : a feature answers on business rules
            (external_refs knowledge_applies, knowledge_proposes or
            knowledge_none) when created or closed, and its links resolve.
  copies    Read-only inventory of the features whose body carries a
            copy_terms signature of a reference (feature:// or hub rule),
            except linked, closed features and the reference itself.
            --check <feature>:<start>-<end> checks one range of whole
            passages before a rewrite: exit 0 faithful (every copy_values
            found), 2 divergent, 3 reference not verified against the code
            or not applicable (draft or planned feature, unpublished hub
            rule) (no rewrite whatever the verdict; next = « vérifier la
            référence »), 1 error.
  repos     Read-only list of the declared « application → repo → folder »
            mapping (knowledge.reference_repos in .ai/project/config.yml,
            lines application|repo|folder, folder optional); none declared:
            empty, exit 0.
  fingerprint <feature path>
            Print the report header lines that bind a verification report
            to a reference: reference_sha256 (fingerprint of the rule, without
            frontmatter, banner and the three excluded sections « ## Historique
            / décisions », « ## Incohérences ouvertes » and « ## Copies
            remplacées ») and revision (as
            declared by « Révision du code lue : »). Read-only.
  import    Print a local markdown synthesis with provenance.
  freshness List checked_at/status metadata for the hub.

Common options:
  --hub <path>   Hub root. Defaults to AI_CONTEXT_KNOWLEDGE_HUB or current repo.
  --json         JSON output for search/link/impacts/check-links/copies/import/freshness.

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

# Index partagés le temps d'un `check-links --copies` (dossier posé par
# copies_remaining_json, vide sinon). Toujours remis à vide ici : une variable
# d'environnement ne change jamais une sortie.
COPIES_CACHE=""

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
  if [[ -n "$COPIES_CACHE" ]]; then
    cat "$COPIES_CACHE/hub.json"
    return
  fi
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
  # Exception « pas une copie » : références dont la fiche se déclare non
  # copie. Jamais un lien de règle (ni plan, ni statut, ni recherche).
  def feature_not_copy:
    (.external_refs // {}) as $r
    | (if ($r | type) == "object" then $r else {} end) as $r
    | [($r.knowledge_not_copy // null) | as_uris[]];
  # Parts de la même règle, codées dans les autres dépôts
  # (workflow/knowledge-reference-repo-routing) : chaque part déclare les
  # autres. Jamais un lien de règle (ni plan, ni statut, ni recherche).
  def feature_parts:
    (.external_refs // {}) as $r
    | (if ($r | type) == "object" then $r else {} end) as $r
    | [($r.knowledge_parts // null) | as_uris[]];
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
  local json="${1:-0}" file root="${2:-$project_root}"
  for file in .ai/config.yml .ai/project/config.yml; do
    [[ -f "$root/$file" ]] || continue
    if grep -Eq "^([^#]*[^A-Za-z0-9_#])?neighbor_repos[\"']?[[:space:]]*:" "$root/$file"; then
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

# Voisins à lire, un par checkout : lignes « nom<TAB>chemin » de la table $1,
# dans son ordre, sans le dépôt courant ni un chemin déjà rendu sous un autre
# nom (les alias restent dans la table pour résoudre les liens) ;
# $2 (optionnel) : noms retenus, séparés par des espaces (défaut : tous).
neighbor_checkouts() {
  local own="$1" only="${2-__all__}" name path seen_roots="" rows
  rows="$(jq -r 'to_entries[] | [.key, .value] | @tsv' <<<"$own")" || return 1
  while IFS=$'\t' read -r name path; do
    [[ -n "$name" ]] || continue
    if [[ "$only" != "__all__" && " $only " != *" $name "* ]]; then
      continue
    fi
    if [[ "$path" == "$project_root" || " $seen_roots " == *" $path "* ]]; then
      continue
    fi
    seen_roots+=" $path"
    printf '%s\t%s\n' "$name" "$path"
  done <<<"$rows"
}

# Dépôts lus pour résoudre les liens feature:// : le dépôt courant (name null),
# puis chaque voisin déclaré, dans un fichier JSON (tableau). Un voisin est lu
# en lecture seule (neighbor_feature_index) ; dossier absent, sans fiches ou
# illisible : available false.
# $1 : index des fiches du dépôt courant ; $2 : fichier de sortie ;
# $3 (optionnel) : noms à lire, séparés par des espaces (défaut : tous).
load_repos_json() {
  local features="$1" out="$2" only="${3-__all__}" own name path idx nb lines checkouts
  own="$(neighbor_map_json "$project_root" own)" || return 1
  checkouts="$(neighbor_checkouts "$own" "$only")" || return 1
  lines="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-repos.XXXXXX")" || return 1
  jq -c --arg root "$project_root" --argjson nb "$own" \
    '{name: null, root: $root, available: true, neighbors: $nb, features: .features}' <<<"$features" > "$lines" \
    || { rm -f "$lines"; return 1; }
  while IFS=$'\t' read -r name path; do
    [[ -n "$name" ]] || continue
    if [[ -d "$path" ]] && idx="$(neighbor_feature_index "$path")" \
      && jq -e '.features | type == "array"' >/dev/null 2>&1 <<<"$idx"; then
      nb="$(neighbor_map_json "$path")" || nb='{}'
      jq -c --arg n "$name" --arg root "$path" --argjson nb "$nb" \
        '{name: $n, root: $root, available: true, neighbors: $nb, features: .features}' <<<"$idx" >> "$lines"
    else
      jq -nc --arg n "$name" --arg root "$path" \
        '{name: $n, root: $root, available: false, neighbors: {}, features: []}' >> "$lines"
    fi
  done <<<"$checkouts"
  jq -s '.' "$lines" > "$out" || { rm -f "$lines"; return 1; }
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
        accuracy: (if $target == null or (($target.accuracy // "") == "") then null else $target.accuracy end),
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
                phase: ($f.progress.phase // ""),
                relation: .relation,
                via: null,
                path: $f.path,
                repo: $r.name,
                # Clôture bloquée (applies_unverified) : livrable en phase
                # review ou done, ou au statut done, qui applique une règle prévue.
                blocked: (.relation == "applies" and $target != null and $target.status == "planned"
                  and (($f.progress.phase // "") == "review" or ($f.progress.phase // "") == "done" or $f.status == "done"))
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
         elif .known then " (fiche de type : " + .type + ", statut : " + .status
           + (if .accuracy then ", exactitude : " + .accuracy else "" end) + ")"
         else " (fiche absente" + (if .repo then " du dépôt " + .repo else " de l'"'"'index" end) + ")" end),
    (if (.impacts | length) == 0 then "Aucun livrable lié."
     else (.impacts[] | "- " + (if .repo then "[" + .repo + "] " else "" end) + .feature + " [" + .status + "] " + (.relation | relation_label)
       + (if .blocked then " — clôture bloquée tant que la règle est prévue (planned)" else "" end))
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
    --slurpfile index_s <(printf '%s\n' "$index") \
    --slurpfile features_s <(printf '%s\n' "$features") \
    '$index_s[0] as $index | $features_s[0] as $features | '"$FEATURE_LINKS_JQ"'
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

# Copies restantes (check-links --copies) : pour chaque référence signée
# (copy_terms) du dépôt courant, des dépôts voisins indiqués sur le poste (un
# nom par checkout) et du hub, une ligne JSON par candidate de son inventaire
# (problème unlinked_copy) ; une référence lisible dont l'inventaire échoue
# donne copies_unavailable avec le premier message d'erreur. Un voisin
# illisible est ignoré : ses références ne sont pas connues, et le contrôle des
# liens le signale (neighbor_unavailable) dès qu'une fiche le cite. Les index
# (fiches, voisins, hub) sont construits une fois pour toutes les références.
# $1 : hub résolu ; $2 : index du hub ; $3 : index des fiches.
copies_remaining_json() {
  local hub="$1" index="$2" features="$3" own refs name nroot idx uri file cache rc
  own="$(neighbor_map_json "$project_root" own)" || return 1
  cache="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-copies-cache.XXXXXX")" || return 1
  { printf '%s\n' "$features" > "$cache/features.json" \
      && printf '%s\n' "$own" > "$cache/own.json" \
      && load_index_json "$hub" > "$cache/hub.json"; } || { rm -rf "$cache"; return 1; }
  local COPIES_CACHE="$cache"
  refs="$(jq -r '.features[] | select((.type == "reference" or .type == "contract")
      and .status != "deprecated" and .status != "archived")
    | ["feature://" + .scope + "/" + .id, .path] | @tsv' <<<"$features")"
  while IFS=$'\t' read -r name nroot; do
    [[ -n "$name" ]] || continue
    [[ -d "$nroot" ]] && idx="$(neighbor_feature_index "$nroot")" \
      && jq -e '.features | type == "array"' >/dev/null 2>&1 <<<"$idx" || continue
    printf '%s\n' "$idx" > "$cache/neighbor-$name.json"
    refs+=$'\n'"$(jq -r --arg n "$name" --arg r "$nroot" '.features[] | select((.type == "reference" or .type == "contract")
        and .status != "deprecated" and .status != "archived")
      | ["feature://" + $n + "/" + .scope + "/" + .id, $r + "/" + .path] | @tsv' <<<"$idx")"
  done < <(neighbor_checkouts "$own")
  refs+=$'\n'"$(jq -r --arg h "$hub" '.knowledge[] | select(.type == "business_rule" and .canonical_ref == ""
      and .status != "deprecated" and .status != "retracted")
    | [.uri, $h + "/" + .path] | @tsv' <<<"$index")"
  while IFS=$'\t' read -r uri file; do
    [[ -n "$uri" ]] || continue
    [[ "$file" == /* ]] || file="$project_root/$file"
    awk 'NR == 1 && $0 != "---" { exit 1 } NR > 1 && $0 == "---" { exit 1 } /^copy_terms:/ { found = 1; exit 0 } END { exit !found }' "$file" 2>/dev/null || continue
    rc=0
    # Même code que `copies <référence>`, dans un sous-shell : son arrêt ne
    # concerne que cette référence.
    ( run_copies "$uri" --hub "$hub" --json ) > "$cache/out" 2> "$cache/err" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
      jq -c '.reference as $r | .candidates[] | {feature: (.scope + "/" + .id), path, uri: $r.uri,
        relation: "copy", problem: "unlinked_copy", repo: $r.repo, canonical_ref: null,
        passages: [.passages[] | {line, end_line}]}' "$cache/out"
    else
      jq -nc --arg u "$uri" --arg d "$(sed -n '1s/^knowledge: //p' "$cache/err")" '{feature: null, path: null, uri: $u,
        relation: "copy", problem: "copies_unavailable", repo: null, canonical_ref: null,
        detail: (if $d == "" then "inventaire impossible" else $d end)}'
    fi
  done <<<"$refs"
  rm -rf "$cache"
}

# Une ligne JSON par incohérence ouverte (section « Incohérences ouvertes »
# d'une fiche reference ou contract locale) qui cite une fiche locale absente
# de l'index, obsolète ou archivée. Les liens vers un autre dépôt ne sont pas
# vérifiés ici.
stale_divergences_json() {
  local features="$1" ref_uri ref_path review reader=1
  declare -F knowledge_reference_review_json >/dev/null || reader=0
  while IFS=$'\t' read -r ref_uri ref_path; do
    [[ -n "$ref_uri" ]] || continue
    # Lecteur absent ou fiche illisible : jamais un silence, la fiche est
    # signalée `divergences_unavailable` (incohérences non contrôlées).
    if [[ "$reader" -eq 0 ]] \
        || ! review="$(knowledge_reference_review_json "$project_root/$ref_path")" \
        || ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$review"; then
      jq -nc --arg ref "$ref_uri" --arg path "$ref_path" --arg d "$([[ "$reader" -eq 0 ]] && echo "lecteur de relecture absent (.ai/scripts/_knowledge-review.sh)" || echo "lecture de la fiche impossible")" '
        {feature: ($ref | ltrimstr("feature://")), path: $path, uri: $ref,
         relation: "divergence", problem: "divergences_unavailable", repo: null,
         canonical_ref: null, detail: $d}'
      continue
    fi
    jq -c --arg ref "$ref_uri" --arg path "$ref_path" --argjson r "$review" "$KNOWLEDGE_FEATURE_URI_JQ"'
      (.features | map({("feature://" + .scope + "/" + .id): .status}) | add // {}) as $st
      | $r.issues[] as $i | $i.uris[] as $u
      | select(($u | feature_uri_parts).kind == "local")
      | ($st[$u] // null) as $s
      | select($s == null or $s == "deprecated" or $s == "archived")
      | {feature: ($ref | ltrimstr("feature://")), path: $path, uri: $u,
         relation: "divergence", problem: "stale_divergence", repo: null,
         canonical_ref: null, issue: $i.id, target_status: $s}' <<<"$features"
  done < <(jq -r '.features[] | select((.type == "reference" or .type == "contract")
      and .status != "deprecated" and .status != "archived")
    | ["feature://" + .scope + "/" + .id, .path] | @tsv' <<<"$features")
}

# État de relecture des règles publiées du dépôt courant
# (workflow/knowledge-reference-extraction, lot 3), avec --reviews : toute
# fiche `reference`, et tout `contract` dont le corps déclare un état de
# relecture, au statut ni brouillon ni clos, sans relecture métier valide.
# - review_invalid : signature métier dont le rapport de vérification n'est
#   pas valide (mêmes motifs, sauf ceux propres à la relecture croisée) ; la
#   règle est ensuite contrôlée comme non relue ;
# - cross_review_invalid : relecture croisée consignée mais non valide
#   (motif rendu par knowledge_reference_review_json : rapport absent, hors
#   du dossier <id>/review/, sans en-tête reviewer/verdict, verdict non
#   favorable, ligne qui contredit le rapport, révision absente ou
#   différente, production non comparée, empreinte périmée, extracteur non
#   déclaré ou du même fournisseur que le relecteur) ;
# - review_unavailable : lecture de la fiche impossible ;
# - cross_review_missing : bandeau « non relue » sans relecture croisée ;
# - banner_missing, issues_section_missing : publication non relue (relecture
#   croisée consignée ou bandeau) à laquelle manque le bandeau ou la section
#   « ## Incohérences ouvertes » ; chaque élément absent est signalé ;
# - unreviewed_reference : ni relecture métier, ni relecture croisée
#   consignée, ni bandeau (une référence rapatriée sans signature reprise,
#   par exemple).
#
# Cycle de vie et exactitude (workflow/knowledge-rule-planned-then-verified),
# toujours avec --reviews :
# - validation_invalid : référence `planned` sans trace de validation valide
#   (motifs du lecteur knowledge_validation_problem) ; une référence `planned`
#   n'est pas contrôlée comme publiée non relue ;
# - accuracy_mismatch : exactitude déclarée (`accuracy`) contredite par l'état
#   lisible de la fiche (motifs dans accuracy_mismatch_detail) ; une exactitude
#   absente reste informative (fenêtre de migration) et ne produit rien ici ;
# - applies_unverified (contrôle des liens, run_check_links) : livrable en
#   phase review ou done, ou au statut done, qui applique une règle `planned`.
# Avec --changed, validation_invalid et accuracy_mismatch d'une référence
# hors du changement en cours portent `informative: true` et ne bloquent pas.
#
# review_problem_line <uri> <chemin> <problème> <détail> [informatif 0|1]
review_problem_line() {
  jq -nc --arg ref "$1" --arg path "$2" --arg pb "$3" --arg d "$4" --arg inf "${5:-0}" '
    {feature: ($ref | ltrimstr("feature://")), path: $path, uri: $ref,
     relation: "review", problem: $pb, repo: null, canonical_ref: null}
    + (if $d == "" then {} else {detail: $d} end)
    + (if $inf == "1" then {informative: true} else {} end)'
}

# validation_problem_detail <motif> : explication d'une trace de validation
# refusée (motifs de knowledge_validation_problem, lot core).
validation_problem_detail() {
  case "$1" in
    absente) echo "trace de validation absente ou introuvable (ligne « règle validée, à implémenter, par <validateur> — \`<id>/review/<date>-validation.md\` » et son fichier)" ;;
    entete_incomplet) echo "en-tête de la trace incomplet ou mal formé (kind: validation, validator:, decision:, reference_sha256:)" ;;
    empreinte_differente) echo "la règle a changé depuis sa validation (reference_sha256 absent ou différent : knowledge fingerprint)" ;;
    validateur_modele) echo "validateur désigné par un nom de modèle : la validation revient au propriétaire de la règle" ;;
    *) echo "motif de validation inconnu : ${1:-vide}" ;;
  esac
}

# accuracy_mismatch_detail <statut> <exactitude> <relecture JSON> <propositions ouvertes>
# : motifs, séparés par « ; », qui contredisent l'exactitude déclarée ; vide
# si elle est cohérente. Seules des contradictions certaines sont relevées.
accuracy_mismatch_detail() {
  jq -r --arg st "$1" --arg acc "$2" --argjson open "$4" '
    [ (if .open_issues > 0 and ($acc == "aligned" or $acc == "to_propagate")
       then "incohérence ouverte (## Incohérences ouvertes) avec l'"'"'exactitude " + $acc else empty end),
      (if $acc == "aligned" and $open > 0
       then "proposition de changement encore ouverte (knowledge_proposes d'"'"'une fiche non close) avec l'"'"'exactitude aligned" else empty end),
      (if $acc == "aligned" and $st == "planned"
       then "règle prévue, pas encore codée, déclarée aligned" else empty end),
      (if ($acc == "aligned" or $acc == "to_propagate") and $st != "planned" and ((.reviewed or .validated) | not)
       then "exactitude " + $acc + " sans relecture signée ni décision consignée (trace de validation)" else empty end),
      (if .banner and ($acc == "aligned" or $acc == "to_propagate")
       then "bandeau « non relue » présent avec l'"'"'exactitude " + $acc else empty end),
      (if (.banner | not) and $acc == "to_validate" and $st == "active"
       then "exactitude to_validate sur une règle publiée sans bandeau « non relue »" else empty end)
    ] | join(" ; ")' <<<"$3"
}

# changed_paths_for_check : fichiers du changement en cours, relatifs à la
# racine du projet : union des fichiers indexés, modifiés et non suivis, car
# check-links lit l'arbre de travail. Code 1 si une lecture échoue : jamais
# une liste vide prise pour « rien n'est touché ». Sous git, chaque commande
# est appelée ici et son code vérifié (vcs_staged_paths et vcs_pending_paths
# de _vcs.sh rendent 0 même quand git échoue) ; chemins en -z, relatifs au
# projet (--relative, ls-files depuis la racine du projet).
changed_paths_for_check() {
  local prefix="" list vroot proot raw
  case "$(vcs_provider)" in
    git)
      raw="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-changed-raw.XXXXXX")" || return 1
      if ! { git -C "$project_root" diff --cached --name-only --no-renames --relative -z \
          && git -C "$project_root" diff --name-only --no-renames --relative -z \
          && git -C "$project_root" ls-files --others --exclude-standard -z; } > "$raw"; then
        rm -f "$raw"
        return 1
      fi
      tr '\0' '\n' < "$raw" | awk 'NF' | sort -u
      rm -f "$raw"
      return 0
      ;;
    tfvc)
      vroot="$(cd "$project_root" && vcs_root)" || return 1
      vroot="$(cd "$vroot" && pwd -P)" || return 1
      proot="$(cd "$project_root" && pwd -P)" || return 1
      [[ "$proot" == "$vroot" ]] || prefix="${proot#"$vroot"/}/"
      # _vcs_tfvc_pending_paths propage l'échec de `tf status`.
      list="$(cd "$project_root" && vcs_pending_paths)" || return 1
      ;;
    *) return 1 ;;
  esac
  printf '%s\n' "$list" | awk -v p="$prefix" 'NF && (p == "" || index($0, p) == 1) { print substr($0, length(p) + 1) }' | sort -u
}

# in_changed_set <chemin de fiche> : vrai si la fiche ou un fichier de son
# dossier <id>/ figure dans la liste du changement en cours ($changed_file).
in_changed_set() {
  local path="$1" dir
  [[ -n "${changed_file:-}" ]] || return 0
  dir="${path%.md}/"
  awk -v p="$path" -v d="$dir" '$0 == p || index($0, d) == 1 { found = 1; exit } END { exit !found }' "$changed_file"
}

# review_problem_detail <motif> <chemin cité> : explication d'un rapport de
# vérification refusé (motifs de knowledge_review_report_problem).
review_problem_detail() {
  case "$1" in
    verdict) echo "verdict du rapport absent ou non favorable (go ou go avec réserves attendu)" ;;
    preuve_contredit) echo "la ligne d'historique n'annonce pas le verdict du rapport" ;;
    relecteur_contredit) echo "la ligne d'historique et l'en-tête du rapport ne nomment pas le même fournisseur de relecteur" ;;
    preuve_absente) echo "rapport cité introuvable : ${2:-aucun chemin entre accents graves}" ;;
    preuve_hors_dossier) echo "rapport hors du dossier <id>/review/ de la fiche" ;;
    production_ecart_absent) echo "production: différente sans production_incoherence: nommant une incohérence ouverte de la fiche" ;;
    rapport_sans_elements) echo "rapport sans section « ## Éléments vérifiés » citant au moins une source \`<fichier>:<ligne>\`" ;;
    extracteur_ambigu) echo "deux modèles extracteurs différents à la même date la plus récente" ;;
    preuve_sans_entete) echo "rapport sans en-tête reviewer: et verdict:" ;;
    revision_absente) echo "révision du code non déclarée par la fiche (« Révision du code lue : ») ou par le rapport (revision:)" ;;
    revision_differente) echo "le rapport porte sur une autre révision du code que celle déclarée par la fiche" ;;
    production_non_comparee) echo "révision non comparée à la production (production: identique ou différente attendu)" ;;
    empreinte_differente) echo "la règle a changé depuis le rapport (reference_sha256 absent ou différent : knowledge fingerprint)" ;;
    fournisseur_inconnu) echo "fournisseur du relecteur ou de l'extracteur illisible" ;;
    meme_modele) echo "relecteur du même fournisseur que le modèle extracteur" ;;
    *) echo "modèle extracteur non déclaré (ligne « règle extraite du code par <modèle> »)" ;;
  esac
}

review_problems_json() {
  local features="$1" ref_uri ref_path ref_type ref_status ref_accuracy open_proposes review detail inf
  while IFS=$'\t' read -r ref_uri ref_path ref_type ref_status ref_accuracy open_proposes; do
    [[ -n "$ref_uri" ]] || continue
    [[ "$ref_accuracy" == "-" ]] && ref_accuracy=""
    # Brouillon sans exactitude déclarée : rien à contrôler (comportement
    # d'avant ce lot, sans lecture de la fiche).
    [[ "$ref_status" == "draft" && -z "$ref_accuracy" ]] && continue
    detail=""
    inf=0
    in_changed_set "$ref_path" || inf=1
    if ! review="$(knowledge_reference_review_json "$project_root/$ref_path")" \
        || ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$review"; then
      jq -nc --arg ref "$ref_uri" --arg path "$ref_path" '
        {feature: ($ref | ltrimstr("feature://")), path: $path, uri: $ref,
         relation: "review", problem: "review_unavailable", repo: null,
         canonical_ref: null, detail: "lecture de la fiche impossible"}'
      continue
    fi
    # Exactitude déclarée : contradictions certaines seulement, quel que soit
    # le statut (hors deprecated et archived, exclus de la liste).
    if [[ -n "$ref_accuracy" ]]; then
      detail="$(accuracy_mismatch_detail "$ref_status" "$ref_accuracy" "$review" "$open_proposes")" \
        || return 1
      [[ -z "$detail" ]] || review_problem_line "$ref_uri" "$ref_path" accuracy_mismatch "$detail" "$inf"
      detail=""
    fi
    # Règle prévue : seule la trace de validation est exigée ; elle n'est pas
    # contrôlée comme une publication non relue.
    if [[ "$ref_status" == "planned" ]]; then
      jq -e '.validated' >/dev/null <<<"$review" \
        || review_problem_line "$ref_uri" "$ref_path" validation_invalid \
          "$(validation_problem_detail "$(jq -r '.validation_problem // ""' <<<"$review")")" "$inf"
      continue
    fi
    [[ "$ref_status" == "draft" ]] && continue
    if [[ "$ref_type" == "contract" ]] && ! jq -e '.rule_state' >/dev/null <<<"$review"; then
      continue
    fi
    jq -e '.reviewed' >/dev/null <<<"$review" && continue
    # Signature présente mais sans rapport de vérification valide : signalée,
    # puis la règle est contrôlée comme non relue.
    if jq -e '.review_present' >/dev/null <<<"$review"; then
      review_problem_line "$ref_uri" "$ref_path" review_invalid \
        "$(review_problem_detail "$(jq -r '.review_problem' <<<"$review")" "$(jq -r '.review_proof_path // ""' <<<"$review")")"
    fi
    # Sans relecture métier, une publication exige ensemble une relecture
    # croisée valide, le bandeau et la section des incohérences ; chaque
    # élément absent est signalé, en une seule passe. Ni relecture croisée
    # consignée ni bandeau : `unreviewed_reference` s'ajoute en synthèse,
    # sans masquer les manques détaillés.
    if ! jq -e '.cross_review_present or .banner' >/dev/null <<<"$review"; then
      review_problem_line "$ref_uri" "$ref_path" unreviewed_reference ""
    fi
    if jq -e '.cross_reviewed' >/dev/null <<<"$review"; then
      :
    elif jq -e '.cross_review_present' >/dev/null <<<"$review"; then
      detail="$(review_problem_detail "$(jq -r '.cross_review_problem' <<<"$review")" "$(jq -r '.cross_proof_path // ""' <<<"$review")")"
      review_problem_line "$ref_uri" "$ref_path" cross_review_invalid "$detail"
    else
      review_problem_line "$ref_uri" "$ref_path" cross_review_missing ""
    fi
    jq -e '.banner' >/dev/null <<<"$review" \
      || review_problem_line "$ref_uri" "$ref_path" banner_missing ""
    jq -e '.issues_section' >/dev/null <<<"$review" \
      || review_problem_line "$ref_uri" "$ref_path" issues_section_missing ""
  done < <(jq -r "$FEATURE_LINKS_JQ"'
    # Propositions ouvertes par référence : fiches non closes qui portent
    # knowledge_proposes vers elle.
    ([.features[] | select(.status != "done" and .status != "deprecated" and .status != "archived")
      | feature_links[] | select(.relation == "proposes") | .uri]) as $proposed
    | .features[] | select((.type == "reference" or .type == "contract")
      and .status != "deprecated" and .status != "archived")
    | ("feature://" + .scope + "/" + .id) as $u
    | [$u, .path, .type, .status,
       (if (.accuracy // "") == "" then "-" else (.accuracy | tostring) end),
       ([$proposed[] | select(. == $u)] | length | tostring)] | @tsv' <<<"$features")
}

# ─── Déclaration des règles métier d'une fiche de fonction ───
# (workflow/rangement-regles-metier-et-decisions). Une fiche de type feature
# répond, dans external_refs, par l'une des trois formes : knowledge_applies,
# knowledge_proposes ou knowledge_none (motif en une phrase). Le contrôle
# prouve qu'on a répondu, pas qu'on a bien répondu. Il porte sur la fiche créée
# dans le changement, sur la fiche qu'on clôt (identifiant passé en argument) et
# sur la fiche copiée du gabarit dont la réponse est restée vide ; une simple
# retouche n'exige jamais de déclaration. Les liens des fiches du changement
# sont contrôlés dans le même passage (forme, fiche absente).

# declaration_mode [racine] : required (défaut) ou off. `knowledge.rule_declaration:
# off` (configuration projet, ou AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION) dispense
# un dépôt dont les fiches ne portent pas de règle métier. La racine est celle où
# lire la configuration (au commit : le contenu de l'index).
declaration_mode() {
  local value
  value="$(project_config_scalar knowledge rule_declaration AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION "${1:-$project_root}")" \
    || return 1
  case "$value" in
    off|false|no|0) printf 'off\n' ;;
    *) printf 'required\n' ;;
  esac
}

# Verdict de `check-links --declaration` : le code de retour seul. Les hooks et
# les procédures ne lisent jamais le texte de la sortie : aucune donnée venue
# d'une fiche (lien, motif) ne peut influencer le verdict, le diagnostic
# l'affiche à titre d'information.
#   0  conforme ;
#   10 non conforme (réponse absente ou contradictoire, lien cassé) ;
#   11 contrôle impossible (lecture, index, git, fiche illisible) : fermé en
#      cas de doute, jamais une liste vide prise pour « rien n'est touché ».
# Chaque lecture est récupérée seule, son code de retour vérifié, puis assemblée :
# aucune lecture n'est imbriquée dans une substitution dont le code serait masqué.
DECLARATION_REFUSED=10
DECLARATION_IMPOSSIBLE=11

# git_paths_z <arguments git> : chemins NUL de la commande, un par ligne, triés.
# Code 1 si git échoue.
git_paths_z() {
  local out
  out="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-paths.XXXXXX")" || return 1
  if ! git -C "$project_root" "$@" > "$out"; then
    rm -f "$out"
    return 1
  fi
  tr '\0' '\n' < "$out" | awk 'NF' | sort -u
  rm -f "$out"
}

# created_paths_for_check <staged 0|1> : fichiers ajoutés par le changement en
# cours, relatifs à la racine du projet. Git : états A et ?? de l'arbre de
# travail, ou lot indexé seul. Autres gestions de version : rien (le client TFVC
# est traduit, l'état d'un fichier ne se lit pas sans libellé). Code 1 si git
# échoue.
created_paths_for_check() {
  local staged="$1" prefix raw field path st consume_old=0 vcs
  vcs="$(vcs_provider)" || return 1
  [[ "$vcs" == "git" ]] || return 0
  if [[ "$staged" -eq 1 ]]; then
    git_paths_z diff --cached --name-only -M --diff-filter=A --relative -z
    return
  fi
  prefix="$(git -C "$project_root" rev-parse --show-prefix)" || return 1
  raw="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-status.XXXXXX")" || return 1
  if ! git -C "$project_root" status --porcelain=v1 -z --untracked-files=all > "$raw"; then
    rm -f "$raw"
    return 1
  fi
  while IFS= read -r -d '' field; do
    if [[ "$consume_old" -eq 1 ]]; then consume_old=0; continue; fi
    st="${field:0:2}"
    path="${field:3}"
    case "${st:0:1}" in R|C) consume_old=1 ;; esac
    case "$st" in "A "|AM|AD|"??") ;; *) continue ;; esac
    if [[ -n "$prefix" ]]; then
      [[ "$path" == "$prefix"* ]] || continue
      path="${path#"$prefix"}"
    fi
    printf '%s\n' "$path"
  done < "$raw" | sort -u
  rm -f "$raw"
}

# baseline_paths_for_check <added|changed> : fiches hors gestion de version
# (features.vcs_tracked: false, décidé par l'appelant) ajoutées ou modifiées depuis
# la baseline des empreintes. Baseline absente : rien à
# comparer, état connu (le remède est dans docs_baseline_missing_hint). Baseline
# présente mais illisible : code 1, jamais « toutes les fiches sont nouvelles ».
baseline_paths_for_check() {
  (
    cd "$project_root" || exit 1
    if [[ -f "$AI_CONTEXT_DOCS_BASELINE_FILE" ]]; then
      jq -e 'type == "object"' "$AI_CONTEXT_DOCS_BASELINE_FILE" >/dev/null 2>&1 || {
        echo "knowledge: baseline des empreintes illisible : $AI_CONTEXT_DOCS_BASELINE_FILE" >&2
        exit 1
      }
    fi
    # Les fonctions de la bibliothèque avalent les erreurs de lecture du dossier
    # des fiches : il est lu une fois ici, une erreur arrête le contrôle.
    if [[ -d "$AI_CONTEXT_FEATURES_DIR" ]]; then
      find "$AI_CONTEXT_FEATURES_DIR" -type f -name '*.md' -print >/dev/null || {
        echo "knowledge: dossier des fiches illisible : $AI_CONTEXT_FEATURES_DIR" >&2
        exit 1
      }
    fi
    if [[ "$1" == "added" ]]; then docs_added_since_baseline; else docs_changed_since_baseline; fi
  )
}

# json_list_has <tableau JSON> <valeur> : code 0 si la valeur y figure, 1 sinon ;
# code 2 si la lecture du JSON échoue (jamais confondu avec « absente »).
json_list_has() {
  local r
  r="$(jq -r --arg v "$2" 'index($v) != null' <<<"$1")" || return 2
  [[ "$r" == "true" ]]
}

# index_tracked <chemin> : affiche le chemin s'il est dans l'index git, rien sinon ;
# code 1 si git échoue (une absence n'est pas une erreur).
index_tracked() {
  git -C "$project_root" ls-files --cached -- "$1"
}

# stage_config <dossier> : projet minimal dont la configuration est celle que le
# commit enregistre : chaque fichier de configuration suivi par git est écrit tel
# que l'index le contient (git show ":./<chemin>"), un fichier non suivi (propre au
# poste, hors du commit) est copié du disque ; les scripts sont reliés par un lien
# (l'outil n'est pas du contenu du dépôt). Une valeur lue ici est celle du commit.
stage_config() {
  local dir="$1" cfg tracked
  mkdir -p "$dir/.ai/project" || return 1
  ln -s "$script_dir" "$dir/.ai/scripts" || return 1
  for cfg in .ai/config.yml .ai/project/config.yml; do
    tracked="$(index_tracked "$cfg")" || return 1
    if [[ -n "$tracked" ]]; then
      git -C "$project_root" show ":./$cfg" > "$dir/$cfg" || return 1
    elif [[ -f "$project_root/$cfg" ]]; then
      cp "$project_root/$cfg" "$dir/$cfg" || return 1
    fi
  done
}

# stage_fiches <dossier> <chemin...> : chaque fiche du lot indexé est écrite dans
# le projet minimal telle que l'index git la contient. Aucune reconstruction de
# l'index des fiches du dépôt : seules les fiches du lot sont lues.
stage_fiches() {
  local dir="$1" p
  shift
  for p in "$@"; do
    mkdir -p "$dir/${p%/*}" || return 1
    git -C "$project_root" show ":./$p" > "$dir/$p" || return 1
  done
}

# run_check_declaration <json> <staged> <created> <changed> [<scope/id>...]
# Identifiant en argument : clôture, demandée explicitement (déclaration
# exigée, liens contrôlés, proposition vers une référence absente refusée si le
# dépôt est lisible). La clôture n'est jamais devinée d'un statut.
# --created : fiches ajoutées au changement ; --changed : fiches du changement ;
# --staged : lot indexé tel que l'index git le contient, quand les fiches sont
# versionnées ; fiches hors gestion de version (features.vcs_tracked: false) : les
# fichiers de travail comparés aux empreintes, comme à la fin de tour. Sortie :
# lignes lisibles ou JSON ; code de retour 0, 10 ou 11 (voir DECLARATION_*).
run_check_declaration() (
  local json="$1" staged="$2" created_opt="$3" changed_opt="$4"
  shift 4
  local mode features closing=0 n_ids=0 id key path ftype fstatus read_path evaluate provider
  local changed_list="" created_list="" base_changed="" base_added="" changed_json created_json ids_json='[]'
  local targets_json targets_rows paths_json none_state none_value problem decl_issues='[]' link_issues='[]'
  local needed repos_file known_raw known_json blocking_total=0 total hub hub_index proot hub_rel kdir
  local all_paths targets_n hub_arg decl_n snap="" read_root="" cfg_root="$project_root" use_index=0 tracked_mode=0 localok_json='[]' lk p stage_files local_keys
  local cited uri rest hproj hid file_p present hub_snap all
  local -a ids=() lot=()
  trap '[[ -z "$snap" ]] || rm -rf "$snap"' EXIT
  for id in "$@"; do
    [[ "$id" =~ ^[a-z0-9][a-z0-9_-]*/[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "identifiant de fiche attendu (<scope>/<id>) : $id"
    ids+=("$id")
    n_ids=$((n_ids + 1))
    ids_json="$(jq -c --arg i "$id" '. + [$i]' <<<"$ids_json")" || die "lecture des identifiants impossible"
  done
  [[ "$n_ids" -eq 0 ]] || closing=1
  [[ "$closing" -eq 1 || "$created_opt" -eq 1 || "$changed_opt" -eq 1 ]] \
    || die "check-links --declaration requiert <scope/id>, --created ou --changed"
  cd "$project_root"
  provider="$(vcs_provider)" || die "gestion de version illisible"
  if [[ "$staged" -eq 1 ]]; then
    [[ "$n_ids" -eq 0 ]] || die "--staged n'accepte pas d'identifiant de fiche (la clôture se demande par <scope>/<id> seul)"
    [[ "$provider" == "git" ]] || die "--staged requiert git"
    # Commit sous git : tout ce qui appartient au dépôt courant et sert au verdict
    # (configuration, y compris le réglage qui choisit la source des fiches, hub du
    # dépôt courant, fiches suivies par git) est lu dans le contenu préparé pour le
    # commit. Seul ce qui est hors du dépôt (hub extérieur, dépôts voisins, fichier
    # de voisins du poste) reste lu sur le disque.
    snap="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-stage.XXXXXX")" || die "dossier temporaire indisponible"
    stage_config "$snap" || die "lecture de l'index git impossible pour la configuration"
    cfg_root="$snap"
  fi
  # Source des fiches : réglage de la configuration du commit (au commit) ou du
  # disque (hors commit), lu avant tout choix de source.
  if (cd "$cfg_root" && features_vcs_tracked); then tracked_mode=1; fi
  [[ "$staged" -eq 1 && "$tracked_mode" -eq 1 ]] && use_index=1

  if [[ "$use_index" -eq 1 ]]; then
    # Ce que le commit enregistre : lot lu dans l'index, fiches du lot seules.
    changed_list="$(git_paths_z diff --cached --name-only -M --diff-filter=ACMR --relative -z)" \
      || die "lecture du lot indexé impossible (git diff --cached a échoué)"
    created_list="$(created_paths_for_check 1)" \
      || die "lecture des fichiers ajoutés au lot indexé impossible (git diff --cached a échoué)"
    while IFS= read -r p; do
      [[ -n "$p" ]] || continue
      if is_canonical_feature_doc "$p" "$AI_CONTEXT_FEATURES_DIR"; then lot+=("$p"); fi
    done <<<"$changed_list"
    stage_fiches "$snap" ${lot[@]+"${lot[@]}"} || die "lecture de l'index git impossible pour une fiche du lot"
    read_root="$snap/"
    features="$(cd "$snap" && bash .ai/scripts/build-feature-index.sh)" || index_unavailable "$json"
    printf '%s\n' "$features" | jq -e '.features | type == "array"' >/dev/null 2>&1 || index_unavailable "$json"
  else
    features="$(load_feature_index_json)" || index_unavailable "$json"
    if [[ "$changed_opt" -eq 1 || "$created_opt" -eq 1 ]]; then
      case "$provider" in
        git|tfvc)
          changed_list="$(changed_paths_for_check)" \
            || die "lecture des fichiers du changement impossible (git ou tf a échoué)"
          created_list="$(created_paths_for_check 0)" \
            || die "lecture des fichiers ajoutés impossible (git status a échoué)"
          ;;
        none) ;;
        *) die "gestion de version non prise en charge : $provider" ;;
      esac
      if [[ "$tracked_mode" -eq 0 ]]; then
        base_changed="$(baseline_paths_for_check changed)" || die "lecture de la baseline des fiches impossible"
        base_added="$(baseline_paths_for_check added)" || die "lecture de la baseline des fiches impossible"
      fi
      changed_list="$(printf '%s\n%s\n' "$changed_list" "$base_changed")" || die "assemblage des fichiers du changement impossible"
      created_list="$(printf '%s\n%s\n' "$created_list" "$base_added")" || die "assemblage des fichiers ajoutés impossible"
    fi
  fi
  mode="$(declaration_mode "$cfg_root")" || die "lecture de knowledge.rule_declaration impossible"
  changed_json="$(printf '%s\n' "$changed_list" | jq -R -s -c 'split("\n") | map(select(length > 0))')" \
    || die "assemblage des fichiers du changement impossible"
  created_json="$(printf '%s\n' "$created_list" | jq -R -s -c 'split("\n") | map(select(length > 0))')" \
    || die "assemblage des fichiers ajoutés impossible"
  paths_json="$(jq -c '[.features[].path]' <<<"$features")" || die "lecture de l'index des fiches impossible"

  # Une fiche du changement absente de l'index (en-tête illisible, par exemple)
  # n'est jamais ignorée : le contrôle devient impossible.
  all_paths="$(jq -r --argjson a "$changed_json" --argjson b "$created_json" -n '($a + $b) | unique | .[]')" \
    || die "lecture des fichiers du changement impossible"
  while IFS= read -r p; do
    [[ -n "$p" ]] || continue
    is_canonical_feature_doc "$p" "$AI_CONTEXT_FEATURES_DIR" || continue
    [[ -f "$read_root$p" ]] || continue
    json_list_has "$paths_json" "$p" || {
      [[ "$?" -ne 2 ]] || die "lecture de l'index des fiches impossible"
      die "fiche absente de l'index des fiches (en-tête illisible ?) : $p"
    }
  done <<<"$all_paths"

  for id in ${ids[@]+"${ids[@]}"}; do
    jq -e --arg i "$id" '[.features[] | select(.scope + "/" + .id == $i)] | length == 1' >/dev/null <<<"$features" \
      || die "fiche introuvable dans l'index : $id"
  done
  targets_json="$(jq -c --argjson ids "$ids_json" --argjson paths "$changed_json" --argjson created "$created_json" \
    '[.features[] | select(((.scope + "/" + .id) as $k | $ids | index($k)) != null
       or (.path as $p | $paths | index($p)) != null
       or (.path as $p | $created | index($p)) != null) | .scope + "/" + .id]' <<<"$features")" \
    || die "sélection des fiches du contrôle impossible"
  targets_rows="$(jq -r --argjson t "$targets_json" '.features[] | select((.scope + "/" + .id) as $k | $t | index($k) != null)
    | [.scope + "/" + .id, .path, .type, .status] | @tsv' <<<"$features")" \
    || die "lecture des fiches du contrôle impossible"

  while IFS=$'\t' read -r key path ftype fstatus; do
    [[ -n "$key" ]] || continue
    [[ "$mode" == "required" && "$ftype" == "feature" ]] || continue
    read_path="$read_root$path"
    # Seules les relations applies et proposes valent réponse ; l'ancien champ
    # knowledge (relation references) reste un lien contrôlé, jamais une réponse.
    decl_n="$(jq -r --arg k "$key" "$FEATURE_LINKS_JQ"'[.features[] | select(.scope + "/" + .id == $k) | feature_links[] | select(.relation != "references")] | length' <<<"$features")" \
      || die "lecture des liens de $key impossible"
    none_state=0
    feature_frontmatter_key_state "$read_path" external_refs.knowledge_none || none_state=$?
    none_value=""
    if [[ "$none_state" -eq 0 ]]; then
      none_value="$(feature_frontmatter_scalar "$read_path" external_refs.knowledge_none)" \
        || die "lecture de knowledge_none impossible dans $path"
      none_value="${none_value#"${none_value%%[![:space:]]*}"}"
      none_value="${none_value%"${none_value##*[![:space:]]}"}"
    fi
    evaluate=0
    if json_list_has "$ids_json" "$key"; then evaluate=1
    elif [[ "$?" -eq 2 ]]; then die "lecture des identifiants impossible"
    elif json_list_has "$created_json" "$path"; then evaluate=1
    elif [[ "$?" -eq 2 ]]; then die "lecture des fichiers ajoutés impossible"
    # Réponse du gabarit laissée vide : jamais sur une fiche déjà close (une
    # simple retouche d'une fiche close ne déclenche rien).
    elif [[ "$none_state" -eq 0 && -z "$none_value" && "$decl_n" -eq 0 && "$fstatus" != "done" ]]; then evaluate=1
    fi
    [[ "$evaluate" -eq 1 ]] || continue
    problem=""
    case "$none_state" in
      0|1)
        if [[ -n "$none_value" && "$decl_n" -gt 0 ]]; then problem="contradiction"
        elif [[ -z "$none_value" && "$decl_n" -eq 0 ]]; then
          if [[ "$none_state" -eq 0 ]]; then problem="unanswered"; else problem="missing"; fi
        fi
        ;;
      *) problem="unreadable" ;;
    esac
    [[ -n "$problem" ]] || continue
    decl_issues="$(jq -c --arg k "$key" --arg p "$path" --arg pr "$problem" \
      '. + [{kind: "declaration", feature: $k, path: $p, problem: $pr, blocking: true}]' <<<"$decl_issues")" \
      || die "assemblage du diagnostic impossible"
  done <<<"$targets_rows"

  targets_n="$(jq 'length' <<<"$targets_json")" || die "lecture des fiches du contrôle impossible"
  if [[ "$targets_n" -gt 0 ]]; then
    refuse_versioned_neighbors "$json" "$cfg_root"
    known_raw="$(reference_repos_json "$cfg_root")" || die "lecture de knowledge.reference_repos impossible (voir le message ci-dessus)"
    known_json="$(jq -c '[.[].repo] | unique' <<<"$known_raw")" || die "lecture de knowledge.reference_repos impossible"
    needed="$(jq -r --argjson t "$targets_json" "$FEATURE_LINKS_JQ"'
      [.features[] | select((.scope + "/" + .id) as $k | $t | index($k) != null) | feature_links[] | .uri
       | select(startswith("feature://")) | feature_uri_parts | select(.kind == "external") | .segments[0]]
      | unique | join(" ")' <<<"$features")" || die "lecture des liens impossible"
    repos_file="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-repos-json.XXXXXX")" || die "fichier temporaire indisponible"
    load_repos_json "$features" "$repos_file" "$needed" || { rm -f "$repos_file"; neighbors_unavailable "$json"; }
    # Lot indexé : l'existence d'une fiche locale citée se lit dans l'index git,
    # pas sur le disque.
    if [[ "$use_index" -eq 1 ]]; then
      # Clés des fiches citées qui désignent le dépôt courant, quelle que soit la
      # forme du lien (courte, ou qualifiée par un nom qui résout vers ce dépôt).
      local_keys="$(jq -r --slurpfile repos "$repos_file" --argjson t "$targets_json" "$FEATURE_LINKS_JQ$REPOS_JQ"'
        $repos[0] as $repos | $repos[0] as $self
        | [$self.features[] | select((.scope + "/" + .id) as $k | $t | index($k) != null) | feature_links[] | .uri
           | select(startswith("feature://")) | select((feature_uri_parts | .kind) != "invalid")
           | link_target($self) | select(. != null and .root == $self.root) | .scope + "/" + .id]
        | unique | .[]' <<<'null')" || { rm -f "$repos_file"; die "lecture des liens impossible"; }
      while IFS= read -r lk; do
        [[ -n "$lk" ]] || continue
        stage_files="$(index_tracked "$AI_CONTEXT_FEATURES_DIR/$lk.md")" \
          || { rm -f "$repos_file"; die "lecture de l'index git impossible pour la fiche citée $lk"; }
        if [[ -n "$stage_files" ]]; then
          localok_json="$(jq -c --arg k "$lk" '. + [$k]' <<<"$localok_json")" || { rm -f "$repos_file"; die "assemblage impossible"; }
        fi
      done <<<"$local_keys"
    fi
    # Liens knowledge:// : la règle citée doit exister dans le hub. Le hub n'est lu
    # que si une fiche du contrôle en cite une. Hub du dépôt courant et versionné
    # par git : lu dans l'index au commit (seules les règles citées sont copiées).
    # Hub extérieur au dépôt (AI_CONTEXT_KNOWLEDGE_HUB) : lu sur le disque.
    hub_index='{"knowledge":[]}'
    cited="$(jq -r --argjson t "$targets_json" "$FEATURE_LINKS_JQ"'
      [.features[] | select((.scope + "/" + .id) as $k | $t | index($k) != null) | feature_links[] | .uri
       | select(startswith("knowledge://"))] | unique | .[]' <<<"$features")" || { rm -f "$repos_file"; die "lecture des liens impossible"; }
    if [[ -n "$cited" ]]; then
      hub_arg="$(default_hub_root)" || { rm -f "$repos_file"; die "hub illisible"; }
      hub="$(resolve_hub_root "$hub_arg")" || { rm -f "$repos_file"; die "hub illisible"; }
      proot="$(pwd -P)" || { rm -f "$repos_file"; die "racine du projet illisible"; }
      if [[ "$staged" -eq 1 && ( "$hub" == "$proot" || "$hub" == "$proot/"* ) ]]; then
        # Hub du dépôt courant : toujours lu dans l'index, même sans aucun fichier
        # suivi (seules les règles citées sont copiées, une règle absente de
        # l'index est une règle absente du commit).
        hub_rel="${hub#"$proot"}"
        hub_rel="${hub_rel#/}"
        kdir="${hub_rel:+$hub_rel/}knowledge"
        hub_snap="$snap/hub"
        mkdir -p "$hub_snap/knowledge" || { rm -f "$repos_file"; die "dossier temporaire indisponible"; }
        while IFS= read -r uri; do
          [[ -n "$uri" ]] || continue
          rest="${uri#knowledge://}"
          hproj="${rest%%/*}"
          hid="${rest#*/}"
          [[ "$uri" =~ ^knowledge://[^/[:space:]]+/[^/[:space:]]+$ && "$hproj" != *..* && "$hid" != *..* ]] || continue
          file_p="$kdir/$hproj/$hid.md"
          present="$(index_tracked "$file_p")" || { rm -f "$repos_file"; die "lecture de l'index git impossible pour la règle $uri"; }
          [[ -n "$present" ]] || continue
          mkdir -p "$hub_snap/knowledge/$hproj" || { rm -f "$repos_file"; die "dossier temporaire indisponible"; }
          git -C "$project_root" show ":./$file_p" > "$hub_snap/knowledge/$hproj/$hid.md" \
            || { rm -f "$repos_file"; die "lecture de l'index git impossible pour la règle $uri"; }
        done <<<"$cited"
        hub="$hub_snap"
      fi
      hub_index="$(load_authority_index_json "$hub")" || { rm -f "$repos_file"; die "index du hub illisible"; }
    fi
    link_issues="$(jq -n --slurpfile repos "$repos_file" --argjson t "$targets_json" --argjson known "$known_json" \
      --argjson closing "$closing" --argjson hubidx "$hub_index" --argjson staged_mode "$use_index" \
      --argjson localok "$localok_json" "$FEATURE_LINKS_JQ$REPOS_JQ"'
      $repos[0] as $repos | $repos[0] as $self
      | ($hubidx.knowledge | map({(.uri): .}) | add // {}) as $by_uri
      | [ $self.features[] as $f
          | select($t | index($f.scope + "/" + $f.id) != null)
          | ($f | feature_links[]) as $l
          | $l.uri as $u
          | (if ($u | startswith("feature://")) then ($u | feature_uri_parts) else null end) as $fp
          | (if $fp != null and $fp.kind != "invalid" then ($u | link_target($self)) else null end) as $tg
          | (if $tg == null then null else repo_at($repos; $tg.root) end) as $trepo
          | (if $staged_mode == 1 and $tg != null and $tg.root == $self.root
             then (if ($localok | index($tg.scope + "/" + $tg.id)) != null then {} else null end)
             elif $trepo != null and $trepo.available then fiche_in($trepo; $tg) else null end) as $ft
          | (if $fp != null and $fp.kind == "invalid" then "invalid"
             elif ($u | startswith("knowledge://")) then
               (if ($u | test("^knowledge://[^/\\s]+/[^/\\s]+$")) | not then "invalid"
                elif ($by_uri[$u] // null) == null then "unknown"
                else null end)
             elif $fp == null then "invalid"
             elif $fp.kind == "local" then (if $ft == null then "unknown" else null end)
             elif $tg == null then "external"
             elif ($trepo == null or ($trepo.available | not)) then "neighbor_unavailable"
             elif $ft == null then "unknown_neighbor"
             else null end) as $p
          | select($p != null)
          | (if $fp != null and $fp.kind == "external" then $fp.segments[0] else null end) as $repo
          | (if $p == "unknown_neighbor" and $l.relation == "proposes" and ($known | index($repo)) != null
             then (if $closing == 1 then "unresolved" else "to_create" end)
             elif $p == "unknown_neighbor" then "unknown"
             else $p end) as $problem
          | {kind: "link", feature: ($f.scope + "/" + $f.id), path: $f.path, uri: $u, relation: $l.relation,
             problem: $problem, repo: $repo,
             blocking: ($problem == "invalid" or $problem == "unknown" or $problem == "unresolved")}
        ]')" || { rm -f "$repos_file"; die "contrôle des liens impossible"; }
    rm -f "$repos_file"
  fi

  all="$(jq -c -n --argjson d "$decl_issues" --argjson l "$link_issues" '$d + $l')" || die "assemblage du diagnostic impossible"
  total="$(jq 'length' <<<"$all")" || die "lecture du diagnostic impossible"
  blocking_total="$(jq '[.[] | select(.blocking)] | length' <<<"$all")" || die "lecture du diagnostic impossible"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$all"
  elif [[ "$total" -gt 0 ]]; then
    jq -r '.[] | (if .blocking then "REFUS " else "Info  " end) + .feature + " (" + .path + ") : "
      + (if .kind == "declaration" then
           (if .problem == "contradiction" then "knowledge_none déclaré en même temps qu'"'"'un lien de règle : garder l'"'"'un ou l'"'"'autre"
            elif .problem == "unreadable" then "knowledge_none illisible ou en double dans l'"'"'en-tête : corriger la clé"
            else "aucune réponse sur les règles métier. Répondre dans external_refs par l'"'"'une des trois formes : knowledge_applies (règle appliquée), knowledge_proposes (règle nouvelle ou à changer), ou knowledge_none: \"<motif en une phrase>\" (aucune règle métier). Voir .ai/workflows/business-knowledge.md, « Déclarer les règles d'"'"'une fiche »" end)
         else
           (.uri + " : "
            + (if .problem == "invalid" then "lien mal formé (feature://[<dépôt>/]<scope>/<id> ou knowledge://<projet>/<id>)"
               elif .problem == "unknown" then "référence absente : créer la fiche citée, ou corriger le lien"
               elif .problem == "unresolved" then "proposition dont la référence reste absente du dépôt " + .repo + " : la créer avant de clore"
               elif .problem == "to_create" then "référence à créer dans le dépôt " + .repo + " (proposition acceptée au cadrage, à créer avant le développement)"
               elif .problem == "external" then "dépôt non vérifiable ici : indiquer son chemin dans .ai/neighbors.local (non bloquant)"
               else "dépôt voisin illisible sur ce poste (non bloquant)" end)) end)' <<<"$all" \
      || die "affichage du diagnostic impossible"
  fi
  [[ "$blocking_total" -eq 0 ]] || exit "$DECLARATION_REFUSED"
  exit 0
)

# run_declaration_verdict <arguments de run_check_declaration> : traduit toute
# sortie de run_check_declaration en 0, 10 ou 11. Une erreur (die, commande en
# échec) devient « contrôle impossible » : jamais un succès.
run_declaration_verdict() {
  local rc=0
  set +e
  ( set -e; run_check_declaration "$@" )
  rc=$?
  set -e
  case "$rc" in
    0) return 0 ;;
    "$DECLARATION_REFUSED") return "$DECLARATION_REFUSED" ;;
    *)
      echo "Contrôle de la déclaration impossible (code $rc) : la cause est nommée ci-dessus." >&2
      return "$DECLARATION_IMPOSSIBLE"
      ;;
  esac
}

run_check_links() {
  local hub json strict gate index features issues count repos_file needed
  local copies=0 copies_strict=0 copy_issues='[]' copy_count
  local reviews=0 reviews_strict=0 review_issues='[]' review_count review_total
  local changed=0 changed_file=""
  local declaration=0 created=0 staged=0
  local -a ids=()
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
      --copies) copies=1; shift ;;
      --reviews) reviews=1; shift ;;
      --changed) changed=1; shift ;;
      --declaration) declaration=1; shift ;;
      --created) created=1; shift ;;
      --staged) staged=1; shift ;;
      */*) ids+=("$1"); shift ;;
      -h|--help)
        echo "Usage: knowledge check-links --declaration [--created] [--changed] [--staged] [--json] [<scope>/<id>...]"
        echo "  --declaration : une fiche de type feature répond sur les règles métier (external_refs :"
        echo "  knowledge_applies, knowledge_proposes ou knowledge_none) et ses liens sont lisibles. Exigée pour une"
        echo "  fiche passée en argument (clôture), pour une fiche ajoutée au changement (--created) et pour une"
        echo "  fiche copiée du gabarit dont knowledge_none est resté vide ; jamais pour une simple retouche."
        echo "  Liens des fiches du changement (--changed) : forme invalide et fiche absente bloquent ; une"
        echo "  proposition vers une référence à créer dans un dépôt déclaré (knowledge.reference_repos) est"
        echo "  acceptée, sauf à la clôture. Dépôt dispensé : knowledge.rule_declaration: off."
        echo "Usage: knowledge check-links [--hub <path>] [--json] [--strict | --gate] [--copies] [--reviews [--changed]]"
        echo "  --gate : bloquant seulement si knowledge.links_strict vaut true (.ai/config.yml), sinon informatif."
        echo "  --copies : signale aussi les copies restantes (candidates de knowledge copies) de chaque référence"
        echo "  signée (copy_terms) du dépôt courant, des dépôts voisins indiqués et du hub ; avec --gate, bloquant"
        echo "  seulement si knowledge.copies_strict vaut true. Une fiche repérée à tort se déclare dans"
        echo "  external_refs.knowledge_not_copy."
        echo "  --reviews : signale aussi les règles publiées du dépôt courant sans relecture métier ni relecture"
        echo "  croisée valide (unreviewed_reference, review_invalid, cross_review_missing, cross_review_invalid, banner_missing,"
        echo "  issues_section_missing, review_unavailable), le cycle d'une règle prévue (validation_invalid :"
        echo "  règle planned sans trace de validation valide ; applies_unverified : livrable en phase review ou"
        echo "  done qui applique une règle encore planned) et l'exactitude déclarée contredite (accuracy_mismatch) ;"
        echo "  avec --gate, bloquant sauf si knowledge.reviews_strict vaut false."
        echo "  --changed (avec --reviews) : validation_invalid et accuracy_mismatch d'une référence que le"
        echo "  changement en cours ne touche pas (fichiers indexés, modifiés ou non suivis) sont signalés sans"
        echo "  bloquer ; applies_unverified bloque toujours."
        exit 0
        ;;
      *) die "argument check-links inconnu: $1" ;;
    esac
  done
  if [[ "$declaration" -eq 1 ]]; then
    run_declaration_verdict "$json" "$staged" "$created" "$changed" ${ids[@]+"${ids[@]}"}
    return $?
  fi
  [[ "$created" -eq 0 && "$staged" -eq 0 && ${#ids[@]} -eq 0 ]] || die "--created, --staged et <scope>/<id> requièrent --declaration"
  if [[ "$gate" -eq 1 ]]; then
    case "$(project_config_scalar knowledge links_strict AI_CONTEXT_KNOWLEDGE_LINKS_STRICT "$project_root")" in
      true|1|yes) strict=1 ;;
      *) strict=0 ;;
    esac
    case "$(project_config_scalar knowledge copies_strict AI_CONTEXT_KNOWLEDGE_COPIES_STRICT "$project_root")" in
      true|1|yes) copies_strict=1 ;;
      *) copies_strict=0 ;;
    esac
    # Bloquant par défaut (décision utilisateur du 2026-11-28) : seul un
    # « false » explicite le rend informatif.
    case "$(project_config_scalar knowledge reviews_strict AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT "$project_root")" in
      false|0|no) reviews_strict=0 ;;
      *) reviews_strict=1 ;;
    esac
  else
    copies_strict="$strict"
    reviews_strict="$strict"
  fi
  refuse_versioned_neighbors "$json"
  hub="$(resolve_hub_root "$hub")"
  index="$(load_authority_index_json "$hub")"
  features="$(load_feature_index_json)" || index_unavailable "$json"
  if [[ "$changed" -eq 1 && "$reviews" -eq 1 ]]; then
    changed_file="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-changed.XXXXXX")"
    changed_paths_for_check > "$changed_file" || {
      # Changement illisible : jamais de repli silencieux sur « rien n'est
      # touché » ; tout reste bloquant.
      echo "check-links --changed : liste du changement en cours illisible ; contrôle appliqué à toutes les références." >&2
      rm -f "$changed_file"
      changed_file=""
    }
  fi
  # Seuls les dépôts voisins cités par un lien sont lus.
  needed="$(jq -r "$FEATURE_LINKS_JQ"'
    [.features[] | feature_links[] | .uri | select(startswith("feature://"))
     | feature_uri_parts | select(.kind == "external") | .segments[0]] | unique | join(" ")' <<<"$features")"
  repos_file="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-repos-json.XXXXXX")"
  load_repos_json "$features" "$repos_file" "$needed" || { rm -f "$repos_file"; neighbors_unavailable "$json"; }
  issues="$(jq -n --slurpfile index_s <(printf '%s\n' "$index") --slurpfile repos "$repos_file" \
    --argjson reviews "$reviews" \
    '$index_s[0] as $index | '"$FEATURE_LINKS_JQ$REPOS_JQ"'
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
              elif $reviews == 1 and $l.relation == "applies" and $ft.status == "planned"
                and (($f.progress.phase // "") == "review" or ($f.progress.phase // "") == "done" or $f.status == "done")
                then "applies_unverified"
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
  # Incohérences ouvertes d'une référence du dépôt courant qui citent une fiche
  # locale absente ou close (workflow/knowledge-reference-extraction, lot 3) :
  # la divergence inscrite ne correspond plus à rien et doit être relue.
  issues="$( { printf '%s\n' "$issues"; stale_divergences_json "$features" | jq -s '.'; } | jq -s '.[0] + .[1]')"
  if [[ "$copies" -eq 1 ]]; then
    copy_issues="$(copies_remaining_json "$hub" "$index" "$features" | jq -s 'sort_by(.uri, (.feature // ""))')" \
      || die "contrôle des copies restantes impossible"
    issues="$( { printf '%s\n' "$issues"; printf '%s\n' "$copy_issues"; } | jq -s '.[0] + .[1]')"
  fi
  copy_count="$(jq 'length' <<<"$copy_issues")"
  if [[ "$reviews" -eq 1 ]]; then
    declare -F knowledge_reference_review_json >/dev/null \
      || die "check-links --reviews : lecteur de relecture absent (.ai/scripts/_knowledge-review.sh)"
    review_issues="$(review_problems_json "$features" | jq -s '.')" \
      || { [[ -z "$changed_file" ]] || rm -f "$changed_file"; die "check-links --reviews : contrôle de relecture impossible"; }
    issues="$( { printf '%s\n' "$issues"; printf '%s\n' "$review_issues"; } | jq -s '.[0] + .[1]')"
  fi
  [[ -z "$changed_file" ]] || rm -f "$changed_file"
  # Famille --reviews : problèmes de relecture et applies_unverified (cycle de
  # la règle) ; seuls ceux sans `informative` bloquent.
  review_total="$(jq '[.[] | select(.relation == "review" or .problem == "applies_unverified")] | length' <<<"$issues")"
  review_count="$(jq '[.[] | select((.relation == "review" or .problem == "applies_unverified") and .informative != true)] | length' <<<"$issues")"
  # En --strict, tout problème compte, external et neighbor_unavailable
  # compris : un lien qui n'a pas pu être vérifié ne passe jamais, quelle que
  # soit la liste des voisins.
  count="$(( $(printf '%s\n' "$issues" | jq 'length') - copy_count - review_total ))"
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$issues"
  elif [[ "$(printf '%s\n' "$issues" | jq 'length')" -eq 0 ]]; then
    echo "Liens métier : aucun problème."
  else
    printf '%s\n' "$issues" | jq -r '.[] |
      if .problem == "copies_unavailable" then "- " + .uri + " : copies restantes non contrôlées : " + .detail
      else
      "- " + .feature + " -> " + .uri + " : "
      + (if .problem == "unlinked_copy" then
           "copie probable sans lien ("
           + ([.passages[] | "l." + (.line | tostring) + (if .end_line > .line then "-" + (.end_line | tostring) else "" end)] | join(", "))
           + ") : reprendre (campagne), lier, ou déclarer external_refs.knowledge_not_copy"
         elif .problem == "unknown" and .repo != null then "fiche absente du dépôt " + .repo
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
         elif .problem == "applies_unverified" then "applique une règle encore prévue (planned), pas encore vérifiée contre le code : la clôture attend sa vérification et son passage en active"
         elif .problem == "validation_invalid" then "règle prévue sans trace de validation valide : " + (.detail // "?")
         elif .problem == "accuracy_mismatch" then "exactitude déclarée contredite : " + (.detail // "?")
         elif .problem == "cross_review_missing" then "référence publiée non relue sans relecture croisée : la faire relire par un second modèle et consigner « relecture croisée par <relecteur> — <preuve>, verdict go »"
         elif .problem == "cross_review_invalid" then "relecture croisée non valide : " + (.detail // "?")
         elif .problem == "review_invalid" then "signature métier sans rapport de vérification valide : " + (.detail // "?")
         elif .problem == "banner_missing" then "règle publiée non relue sans le bandeau « > Règle décrite d'"'"'après le code, non relue par le métier. »"
         elif .problem == "issues_section_missing" then "règle publiée non relue sans section « ## Incohérences ouvertes »"
         elif .problem == "review_unavailable" then "état de relecture illisible : " + (.detail // "?")
         elif .problem == "divergences_unavailable" then "incohérences ouvertes non contrôlées : " + (.detail // "?")
         elif .problem == "unreviewed_reference" then "règle publiée sans relecture métier, sans relecture croisée ni bandeau « non relue » : la faire relire, ou la repasser en brouillon"
         elif .problem == "stale_divergence" then "incohérence ouverte " + .issue + " : fiche citée " + (if .target_status == null then "absente" else "close (" + .target_status + ")" end) + " ; relire et retirer ou corriger la ligne"
         else "applique une règle obsolète" end)
      + (if .informative == true then " (référence hors du changement en cours : signalé, non bloquant)" else "" end)
      end'
  fi
  if [[ "$strict" -eq 1 && "$count" -gt 0 ]]; then
    return 1
  fi
  if [[ "$copies_strict" -eq 1 && "$copy_count" -gt 0 ]]; then
    return 1
  fi
  if [[ "$reviews_strict" -eq 1 && "$review_count" -gt 0 ]]; then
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
  results="$(jq -n --arg q "$query" --slurpfile index_s <(printf '%s\n' "$index") \
    --slurpfile features_s <(printf '%s\n' "$features") \
    '$index_s[0] as $index | $features_s[0] as $features | '"$FEATURE_LINKS_JQ"'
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

--type business_rule is refused: the hub no longer receives new business
rules; write a reference fiche in the repository whose code carries the rule
(.ai/workflows/business-knowledge.md, "Créer la référence d'un projet").
HELP
        exit 0
        ;;
      *) die "argument publish inconnu: $1" ;;
    esac
  done

  # Hub fermé aux nouvelles règles métier (décision du 2026-12-01) : une règle
  # métier va dans une fiche `reference` du dépôt dont le code porte la règle.
  # Une destination existante étant déjà refusée, le type n'a plus d'usage ici.
  if [[ "$publish_type" == "business_rule" ]]; then
    die "publish refuse --type business_rule : le hub ne reçoit plus de nouvelle règle métier ; créer une fiche reference dans le dépôt dont le code porte la règle (.ai/workflows/business-knowledge.md, « Créer la référence d'un projet »)"
  fi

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
  [[ -n "$publish_freshness_status" ]] || publish_freshness_status="verified"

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

# --- Copies d'une règle : inventaire (lot 1) --------------------------------
# Contrat : .docs/features/workflow/knowledge-rule-copy-campaign.md.
# Une référence (fiche reference/contract, ou règle du hub) déclare ses
# signatures en deux listes de premier niveau du frontmatter : copy_terms
# (repérage : un terme dans le corps suffit à rendre une fiche candidate) et
# copy_values (fidélité, jugée au lot 2). Liste blanche, sans lecteur YAML
# général : une valeur par ligne « - texte » ; forme en ligne, clé en double,
# liste vide, valeur hors liste blanche ou de longueur hors bornes : erreur.

# copy_signatures <fichier> <clé> : une signature par ligne sur stdout ; rien
# si la clé est absente ; code 1 et message sur stderr si la liste est refusée.
#
# Lettres accentuées admises : U+00C0 à U+00FF hors « × » et « ÷ », plus
# « Œ », « œ » et « Ÿ » ; tout autre caractère non ASCII est refusé (emoji,
# « € », apostrophe typographique). Même liste que le motif des schémas.
COPY_ACCENTED_RE="$(printf '\303[\200-\226\230-\266\270-\277]')"
COPY_LIGATURE_RE="$(printf '\305[\222\223\270]')"
copy_signatures() {
  local file="$1" key="$2" raw kind value rest norm chars seen="" n=0 shown
  local -a copy_seen_values=()
  raw="$(LC_ALL=C awk -v key="$key" '
    { sub(/\r$/, "") }
    FNR == 1 && $0 != "---" { exit }
    /^---$/ { fence++; if (fence == 2) exit; next }
    inlist && /^[[:space:]]*$/ { next }
    inlist && /^[[:space:]]*-[[:space:]]/ {
      v = $0
      sub(/^[[:space:]]*-[[:space:]]+/, "", v)
      sub(/[[:space:]]+$/, "", v)
      print "V\t" v
      next
    }
    inlist && /^[[:space:]]/ { print "E\tligne inattendue dans la liste " key " : " $0; exit }
    inlist && /^-/ { print "E\tligne inattendue dans la liste " key " : " $0; exit }
    { inlist = 0 }
    index($0, key ":") == 1 {
      seen++
      if (seen > 1) { print "E\tclé " key " en double"; exit }
      rest = substr($0, length(key) + 2)
      if (rest ~ /^[[:space:]]*$/) { inlist = 1; print "K\t"; next }
      if (rest ~ /^[[:space:]]*\[/) { print "E\tliste en ligne refusée pour " key " : une valeur par ligne « - texte »"; exit }
      print "E\t" key " doit être une liste, une valeur par ligne « - texte »"
      exit
    }
  ' "$file")" || { echo "knowledge: lecture impossible : $file" >&2; return 1; }
  shown="${file#"$project_root"/}"
  while IFS=$'\t' read -r kind value; do
    case "$kind" in
      E) echo "knowledge: $shown : $value" >&2; return 1 ;;
      K) seen="key" ;;
      V)
        # Longueur en caractères : octets hors octets de continuation UTF-8.
        chars="$(printf '%s' "$value" | LC_ALL=C tr -d '\200-\277' | LC_ALL=C wc -c | tr -d ' ')"
        if [[ "$chars" -lt 3 || "$chars" -gt 80 ]]; then
          echo "knowledge: $shown : signature « $value » : de 3 à 80 caractères attendus" >&2
          return 1
        fi
        # Lettres accentuées latines ramenées à « a » (octets UTF-8), puis
        # seuls restent admis lettres sans accent, chiffres et la ponctuation listée.
        norm="$(printf '%s' "$value" | LC_ALL=C sed -e "s/$COPY_ACCENTED_RE/a/g" -e "s/$COPY_LIGATURE_RE/a/g")"
        rest="$(printf '%s' "$norm" | LC_ALL=C tr -d "A-Za-z0-9 '.,%/()+_-")"
        if [[ -n "$rest" ]] || [[ -n "$(printf '%s' "$norm" | LC_ALL=C cut -c1 | LC_ALL=C tr -d 'A-Za-z0-9')" ]]; then
          echo "knowledge: $shown : signature « $value » : caractère hors liste blanche (lettres latines, accents compris, chiffres, espace et ' . , % / ( ) + _ - ; commence par une lettre ou un chiffre)" >&2
          return 1
        fi
        if printf '%s\n' "${copy_seen_values[@]+"${copy_seen_values[@]}"}" | grep -xF -- "$value" >/dev/null; then
          echo "knowledge: $shown : signature « $value » en double dans $key" >&2
          return 1
        fi
        copy_seen_values+=("$value")
        n=$((n + 1))
        printf '%s\n' "$value"
        ;;
    esac
  done <<<"$raw"
  if [[ "$seen" == "key" && "$n" -eq 0 ]]; then
    echo "knowledge: $shown : liste $key vide" >&2
    return 1
  fi
}

# Exclusion de chaque fiche du dépôt courant pour une référence : reference
# (la fiche elle-même), linked (un lien, quelle que soit sa relation, résolu
# vers la référence), not_copy (external_refs.knowledge_not_copy résolu vers
# la référence), part (un lien vers une autre part de la même règle : part
# déclarée par la référence dans external_refs.knowledge_parts, ou fiche du
# dépôt courant qui déclare la référence parmi ses parts), closed (deprecated
# ou archived), sinon chaîne vide. Sans knowledge_parts nulle part, aucune
# fiche n'est classée part : l'inventaire est celui d'avant. Seule une fiche de
# type reference ou contract déclare des parts : le même champ posé sur une
# autre fiche n'exclut rien.
COPIES_EXCLUSION_JQ='
  def declares_parts: .type == "reference" or .type == "contract";
  def names_ref($self; $ref):
    [.[] | if $ref.kind == "feature" then
             (select(startswith("feature://")) | link_target($self)
              | select(. != null and .root == $ref.root and .scope == $ref.scope and .id == $ref.id))
           else select(. == $ref.uri) end] | length > 0;
  def same_target($a; $b): $a.root == $b.root and $a.scope == $b.scope and $a.id == $b.id;
  def other_part($self; $ref; $refparts; $index):
    . as $f
    | [feature_links[] | .uri | select(startswith("feature://")) | link_target($self) | select(. != null)] as $ts
    | $ref.kind == "feature"
      and (any($refparts[]; same_target(.; {root: $self.root, scope: $f.scope, id: $f.id}))
           or (($f | declares_parts) and ($f | feature_parts | names_ref($self; $ref)))
           or any($ts[]; . as $t | any($refparts[]; same_target(.; $t)))
           or any($ts[] | select(.root == $self.root); . as $t
                  | ([$index[] | select(.scope == $t.scope and .id == $t.id)] | first // null) as $other
                  | $other != null and ($other | declares_parts)
                    and any($other | feature_parts[] | link_target($self) | select(. != null); same_target(.; $ref))));
  def exclusion($self; $ref; $refparts; $index):
    . as $f
    | if ($ref.kind == "feature" and $ref.root == $self.root and $f.path == $ref.path) then "reference"
      elif ([$f | feature_links[] | .uri] | names_ref($self; $ref)) then "linked"
      elif ($f | feature_not_copy | names_ref($self; $ref)) then "not_copy"
      elif ($f | other_part($self; $ref; $refparts; $index)) then "part"
      elif ($f.status == "deprecated" or $f.status == "archived") then "closed"
      else "" end;
'

# Passages du corps des fiches (frontmatter exclu) : lignes consécutives non
# vides, une ligne de tableau, d'élément de liste ou de titre ouvrant un
# nouveau passage ; blancs ramenés à une espace, si bien qu'un terme coupé par
# un retour à la ligne est trouvé. Une ligne TSV par passage qui porte un terme
# ou une valeur (tous les passages si AIC_COPY_ALL=1) : fichier, lignes de
# début et de fin, rangs des termes et des valeurs trouvés, texte.
COPIES_PASSAGES_AWK='
      function squeeze(s) { gsub(/[[:space:]]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
      # Tout caractère non ASCII compte comme lettre, sauf une liste fermée de
      # bornes : espace insécable (C2 A0), guillemets (C2 AB, C2 BB), et après
      # E2 80 : tirets (93, 94), apostrophes et guillemets (98, 99, 9C, 9D),
      # points de suspension (A6), espace fine insécable (AF). Le doute penche
      # vers « divergente », jamais vers « fidèle ».
      function borne_at(s, i,   l, c, d) {
        l = ord[substr(s, i, 1)]; c = ord[substr(s, i + 1, 1)]
        if (l == 194) return c == 160 || c == 171 || c == 187
        if (l != 226 || c != 128) return 0
        d = ord[substr(s, i + 2, 1)]
        return d == 147 || d == 148 || d == 152 || d == 153 || d == 156 || d == 157 || d == 166 || d == 175
      }
      # Le caractère qui finit juste avant la position p est-il de mot ?
      function word_before(s, p,   c, i) {
        if (p <= 1) return 0
        c = substr(s, p - 1, 1)
        if (ord[c] < 128) return c ~ /[A-Za-z0-9_]/
        i = p - 1
        while (i > 1 && ord[substr(s, i, 1)] >= 128 && ord[substr(s, i, 1)] <= 191) i--
        return !borne_at(s, i)
      }
      # Le caractère qui commence à la position q est-il de mot ?
      function word_after(s, q,   c) {
        c = substr(s, q, 1)
        if (c == "") return 0
        if (ord[c] < 128) return c ~ /[A-Za-z0-9_]/
        return !borne_at(s, q)
      }
      # Valeur délimitée : ni précédée ni suivie d un caractère de mot, et un
      # nombre ne se prolonge pas par « . » ou « , » suivi d un chiffre ;
      # « 48 h » est absent de « 148 h », « version 2. » de « version 2.1 ».
      function has_value(s, x,   n, off, p, q) {
        n = length(x); off = 0
        while ((p = index(substr(s, off + 1), x)) > 0) {
          p += off; q = p + n
          if (!word_before(s, p) && !word_after(s, q) \
              && !(substr(x, 1, 1) ~ /[0-9]/ && p > 2 && substr(s, p - 1, 1) ~ /[.,]/ && substr(s, p - 2, 1) ~ /[0-9]/) \
              && !(substr(x, n, 1) ~ /[0-9]/ && substr(s, q, 1) ~ /[.,]/ && substr(s, q + 1, 1) ~ /[0-9]/)) return 1
          off = p
        }
        return 0
      }
      function flush(   low, ht, hv, i) {
        if (ptext != "") {
          low = tolower(ptext); ht = ""; hv = ""
          for (i = 1; i <= nt; i++) if (index(low, t[i]) > 0) ht = ht (ht == "" ? "" : ",") i
          for (i = 1; i <= nv; i++) if (has_value(low, v[i])) hv = hv (hv == "" ? "" : ",") i
          if (ht != "" || hv != "" || all) print pfile "\t" pstart "\t" pend "\t" ht "\t" hv "\t" ptext
        }
        ptext = ""
      }
      BEGIN {
        all = (ENVIRON["AIC_COPY_ALL"] == "1")
        for (i = 1; i <= 255; i++) ord[sprintf("%c", i)] = i
        nt = split(ENVIRON["AIC_COPY_TERMS"], t, "\n")
        nv = (ENVIRON["AIC_COPY_VALUES"] == "") ? 0 : split(ENVIRON["AIC_COPY_VALUES"], v, "\n")
        for (i = 1; i <= nt; i++) t[i] = squeeze(tolower(t[i]))
        for (i = 1; i <= nv; i++) v[i] = squeeze(tolower(v[i]))
      }
      FNR == 1 { flush(); infm = 0; if ($0 ~ /^---\r?$/) { infm = 1; next } }
      { sub(/\r$/, "") }
      infm { if ($0 == "---") infm = 0; next }
      /^[[:space:]]*$/ { flush(); next }
      /^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]/ || /^[[:space:]]*[|#]/ { flush() }
      {
        s = squeeze($0)
        if (ptext == "") { ptext = s; pstart = FNR; pfile = FILENAME } else ptext = ptext " " s
        pend = FNR
      }
      END { flush() }'

# Passages TSV (stdin) -> JSON, rangs remplacés par les signatures.
COPIES_HITS_JQ='
  def ranks($s; $all): if $s == "" then [] else ($s | split(",") | map(tonumber - 1) | map($all[.])) end;
  def hits($raw; $T; $V):
    [$raw | split("\n")[] | select(length > 0) | split("\t")
     | {path: .[0], line: (.[1] | tonumber), end_line: (.[2] | tonumber),
        terms: ranks(.[3]; $T), values: ranks(.[4]; $V), text: (.[5:] | join(" "))}];
'

# Libellé d'un motif d'exclusion (sortie texte et erreurs).
COPIES_REASON_LABELS='{"linked": "déjà liée à la référence", "not_copy": "déclarée pas une copie (knowledge_not_copy)", "part": "liée à une autre part de la règle (knowledge_parts)", "closed": "fiche close", "reference": "la référence elle-même"}'

# Contrôle de fidélité (copies --check), appelé par run_copies une fois la
# référence, ses signatures et les exclusions connues (variables locales de
# run_copies : ref_json, terms, values, tmpd, cfile, cstart, cend, json). La
# plage doit être faite de passages entiers du corps d'une fiche inventoriable
# du dépôt courant ; les valeurs sont cherchées passage par passage, puis
# réunies sur la plage. Code 0 fidèle, 2 divergente, 1 erreur. La sortie rend
# aussi le texte exact de la plage (before), que l'agent recopie au registre
# avant de remplacer une copie que le code contredit, et la suite (next).
# Avant toute consigne de remplacement, la référence doit être vérifiée contre
# le code (champ reference_verification) ; sinon code 3 et suite
# « vérifier la référence », quel que soit le verdict. Une règle héritée du
# hub ne se vérifie pas : code 3 et suite « s'arrêter et demander ».
copies_check() {
  local fiche_json rc
  fiche_json="$(jq -c --arg p "$cfile" '[.[] | select(.path == $p)] | first // null' "$tmpd/fiches.json")"
  if [[ "$fiche_json" == "null" ]]; then
    rm -rf "$tmpd"; die "--check : fiche inconnue du dépôt courant : $cfile"
  fi
  if [[ -n "$(jq -r '.reason' <<<"$fiche_json")" ]]; then
    rm -rf "$tmpd"
    die "--check : fiche exclue ($(jq -r --argjson l "$COPIES_REASON_LABELS" '.reason + " : " + $l[.reason]' <<<"$fiche_json")) : $cfile"
  fi
  ( cd "$project_root" && env AIC_COPY_TERMS="$terms" AIC_COPY_VALUES="$values" AIC_COPY_ALL=1 \
      LC_ALL=C awk "$COPIES_PASSAGES_AWK" "$cfile" ) > "$tmpd/check.tsv" \
    || { rm -rf "$tmpd"; die "--check : lecture impossible : $cfile"; }
  ( cd "$project_root" && sed -n "${cstart},${cend}p" "$cfile" ) > "$tmpd/before.txt" \
    || { rm -rf "$tmpd"; die "--check : lecture impossible : $cfile"; }
  jq -n --argjson ref "$ref_json" --argjson f "$fiche_json" --arg terms "$terms" --arg values "$values" \
    --rawfile hits "$tmpd/check.tsv" --rawfile before "$tmpd/before.txt" --argjson ver "$verif_json" \
    --argjson a "$cstart" --argjson b "$cend" "$COPIES_HITS_JQ"'
    ($terms | split("\n") | map(select(length > 0))) as $T
    | ($values | split("\n") | map(select(length > 0))) as $V
    | hits($hits; $T; $V) as $all
    | [$all[] | select(.line >= $a and .end_line <= $b) | del(.path)] as $p
    | ([$p[].values[]] | unique) as $vf | ([$p[].terms[]] | unique) as $tf
    | {start_ok: any($all[]; .line == $a), end_ok: any($all[]; .end_line == $b),
       reference: ($ref | del(.kind, .root)),
       fiche: ($f | {path, scope, id, status}),
       line: $a, end_line: $b,
       verdict: (if ([$V[] | select(. as $x | $vf | index($x) | not)] | length) == 0 then "fidèle" else "divergente" end),
       values_found: [$V[] | select(. as $x | $vf | index($x))],
       values_missing: [$V[] | select(. as $x | $vf | index($x) | not)],
       terms_found: [$T[] | select(. as $x | $tf | index($x))],
       passages: $p,
       before: ($before | sub("\n$"; "")),
       reference_verification: $ver}
    | .next = (if $ver.type == "hub" then "s'"'"'arrêter et demander"
               elif ($ver.verified | not) then "vérifier la référence"
               elif .verdict == "fidèle" then "confirmer puis remplacer" else "comparer au code" end)' > "$tmpd/check.json" || { rm -rf "$tmpd"; die "--check : assemblage du résultat impossible"; }
  if ! jq -e '.start_ok' "$tmpd/check.json" >/dev/null; then
    rm -rf "$tmpd"; die "--check : l.$cstart n'est pas un début de passage du corps de $cfile"
  fi
  if ! jq -e '.end_ok' "$tmpd/check.json" >/dev/null; then
    rm -rf "$tmpd"; die "--check : l.$cend n'est pas une fin de passage du corps de $cfile"
  fi
  if [[ "$json" -eq 1 ]]; then
    jq 'del(.start_ok, .end_ok)' "$tmpd/check.json"
  else
    jq -r '
      def list($none): if length == 0 then $none else join(" ; ") end;
      "knowledge copies --check : \(.reference.uri) — \(.fiche.path) l.\(.line)-\(.end_line)",
      "Verdict : \(.verdict)",
      "valeurs trouvées : \(.values_found | list("aucune")) ; valeurs manquantes : \(.values_missing | list("aucune"))",
      "termes trouvés : \(.terms_found | list("aucun"))",
      "Référence vérifiée contre le code : \(if .reference_verification.verified then "oui" else "non (" + ([.reference_verification.problems[] | .problem + (if .detail then " : " + .detail else "" end)] | join(" ; ")) + ")" end)",
      "Suite : \(if .reference_verification.type == "hub" then "aucune reprise (code 3) : règle héritée du hub, jamais une référence de campagne ; sa migration en fiche reference n'"'"'a pas de procédure : s'"'"'arrêter et demander à l'"'"'utilisateur"
        elif (.reference_verification.verified | not) then "aucune reprise (code 3) : vérifier d'"'"'abord la référence contre le code (relecture métier signée ou relecture croisée valide, rapport scellé par l'"'"'empreinte, comme check-links --reviews), puis relancer --check"
        elif .verdict == "fidèle" then "après confirmation de l'"'"'agent (la copie ne dit rien de plus que la référence : ni condition, ni exception), remplacer la plage par le renvoi et poser le lien"
        else "comparer la copie au code ; même sens que la référence, seule l'"'"'écriture diffère ou une valeur est tue : poser le lien sans retoucher le texte ; contredite par le code : consigner le texte avant (--json, champ before) et les lignes de code, puis remplacer par le renvoi qui cite l'"'"'écart ; code qui ne permet pas de trancher : fiche intacte, écart consigné" end)",
      "Passages contrôlés :",
      (.passages[] | "    l.\(.line)\(if .end_line > .line then "-\(.end_line)" else "" end) : \(.text)")
    ' "$tmpd/check.json"
  fi
  rc=0
  [[ "$(jq -r '.verdict' "$tmpd/check.json")" == "fidèle" ]] || rc=2
  jq -e '.reference_verification.verified' "$tmpd/check.json" >/dev/null || rc=3
  rm -rf "$tmpd"
  return "$rc"
}

# copies_feature_verification <racine> <index des fiches> <chemin> : état de
# vérification contre le code d'une référence fiche, locale ou voisine, sur
# une ligne JSON {verified, problems: [{problem, detail?}]}. Vérifiée =
# relue (rapport scellé par l'empreinte et cité par la signature métier) ou,
# publiée non relue, relecture croisée valide (rapport scellé, relecteur d'un
# autre fournisseur que l'extracteur, bandeau et section des incohérences ;
# décision utilisateur du 2026-11-30), et aucun problème de relecture : mêmes
# règles que check-links --reviews, appliquées dans le dépôt de la référence,
# sans --changed (tout problème bloque). La référence doit aussi être
# applicable : statut active ou done (un brouillon ou une règle prévue ne
# l'est pas ; motif reference_not_applicable). Code 1 si le lecteur de
# relecture manque ou échoue.
copies_feature_verification() {
  local root="$1" index="$2" path="$3" status="$4" review problems reduced
  declare -F knowledge_reference_review_json >/dev/null || return 1
  review="$(knowledge_reference_review_json "$root/$path")" || return 1
  jq -e 'type == "object"' >/dev/null 2>&1 <<<"$review" || return 1
  # Seule la référence est contrôlée ; les autres fiches restent pour compter
  # les propositions ouvertes (knowledge_proposes) qui la visent.
  reduced="$(jq -c --arg p "$path" '.features |= map(select((.type != "reference" and .type != "contract") or .path == $p))' <<<"$index")" \
    || return 1
  problems="$( project_root="$root"; changed_file=""; review_problems_json "$reduced" )" || return 1
  jq -nc --argjson r "$review" --arg raw "$problems" --arg st "$status" '
    ([$raw | split("\n")[] | select(length > 0) | fromjson | {problem} + (if .detail then {detail} else {} end)]
     + (if $st == "active" or $st == "done" then []
        else [{problem: "reference_not_applicable", detail: ("statut " + $st + " : seule une référence active ou done s'"'"'applique")}] end)) as $pb
    | ($r.reviewed or $r.cross_reviewed) as $ok
    | ($pb + (if $ok or ($pb | map(.problem) | index("review_invalid")) then []
              else [{problem: "review_missing", detail: "ni relecture métier signée ni relecture croisée valide (rapport de vérification scellé par reference_sha256 et cité par la ligne « règle relue par » ou « relecture croisée par »)"}] end)) as $all
    | {verified: ($ok and ($all | length) == 0), problems: $all}'
}

# copies_hub_verification <entrée du hub> : une règle héritée du hub n'est
# jamais une référence de campagne (décision du 2026-12-01 : la fiche
# reference est la seule destination des nouvelles règles métier). Elle rend
# toujours hub_rule_to_migrate, donc le code 3 ; ses autres défauts (statut,
# fraîcheur, preuve) restent signalés pour préparer la migration.
copies_hub_verification() {
  jq -c '
    (.freshness.status // "unknown") as $s | (.freshness.evidence // "") as $e
    | [ {problem: "hub_rule_to_migrate", detail: "règle héritée du hub, jamais une référence de campagne : sa migration en fiche reference n'"'"'a pas de procédure, s'"'"'arrêter et demander à l'"'"'utilisateur"},
        (if (.status // "") != "published" then {problem: "reference_not_applicable", detail: ("statut " + (.status // "absent") + " : seule une règle published s'"'"'applique")} else empty end),
        (if $s != "verified" then {problem: "freshness_unverified", detail: ("freshness.status vaut " + $s + " : verified attendu")} else empty end),
        (if $e == "" then {problem: "evidence_missing", detail: "freshness.evidence absente : preuve de la dernière vérification attendue"} else empty end) ] as $pb
    | {verified: (($pb | length) == 0), problems: $pb}' <<<"$1"
}

run_copies() {
  local ref="" hub json=0 features own parts kind name nroot idx fiche ref_json ref_file entry status
  local terms values tmpd check="" cfile="" cstart="" cend="" verif_json="" vkind=""
  local ref_ctx="null" ref_fiche="null"
  hub="$(default_hub_root)"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hub) hub="${2:?--hub requiert un chemin}"; shift 2 ;;
      --json) json=1; shift ;;
      --check) check="${2:?--check requiert <fiche>:<début>-<fin>}"; shift 2 ;;
      -h|--help)
        echo "Usage: knowledge copies <référence> [--hub <path>] [--check <fiche>:<début>-<fin>] [--json]"
        echo "  <référence> : feature://<scope>/<id>, feature://<dépôt>/<scope>/<id> ou règle du hub."
        echo "  Lecture seule. Liste les fiches du dépôt courant dont le corps porte un terme copy_terms"
        echo "  de la référence, hors fiches liées, closes et la référence ; signatures trouvées et manquantes."
        echo "  --check : contrôle de fidélité d'une plage de passages entiers d'une fiche du dépôt courant,"
        echo "  avant de la remplacer par un renvoi : code 0 fidèle (toutes les valeurs copy_values trouvées),"
        echo "  2 divergente (à comparer au code : le code fait foi), 3 référence non vérifiée contre le code"
        echo "  (aucune reprise, quel que soit le verdict ; suite « vérifier la référence », ou « s'arrêter et"
        echo "  demander » pour une règle héritée du hub), 1 erreur."
        echo "  Vérifiée : fiche locale ou voisine relue (signature métier) ou publiée non relue avec une"
        echo "  relecture croisée valide, rapport scellé par l'empreinte, sans problème de relecture (règles"
        echo "  de check-links --reviews), statut active ou done. Une règle héritée du hub rend toujours le"
        echo "  code 3 (hub_rule_to_migrate) : sa migration n'a pas de procédure, s'arrêter et demander."
        echo "  --json rend l'état (reference_verification) et le texte exact de la plage (before), à"
        echo "  consigner avant de remplacer une copie que le code contredit."
        exit 0
        ;;
      -*) die "argument copies inconnu: $1" ;;
      *) [[ -z "$ref" ]] || die "copies attend une seule référence"; ref="$1"; shift ;;
    esac
  done
  [[ -n "$ref" ]] || die "copies requiert une référence (feature://... ou règle du hub)"
  if [[ -n "$check" ]]; then
    [[ "$check" =~ ^(.+):([0-9]+)(-([0-9]+))?$ ]] \
      || die "--check attend <fiche>:<début>-<fin> (chemin de la fiche depuis la racine du dépôt, lignes du corps) : $check"
    cfile="${BASH_REMATCH[1]#./}" cstart="${BASH_REMATCH[2]}" cend="${BASH_REMATCH[4]:-${BASH_REMATCH[2]}}"
    cstart=$((10#$cstart)) cend=$((10#$cend))
    [[ "$cend" -ge "$cstart" ]] || die "--check : fin avant le début ($cstart-$cend)"
  fi
  refuse_versioned_neighbors "$json"
  if [[ -n "$COPIES_CACHE" ]]; then
    features="$(cat "$COPIES_CACHE/features.json")" || index_unavailable "$json"
    own="$(cat "$COPIES_CACHE/own.json")" || neighbors_unavailable "$json"
  else
    features="$(load_feature_index_json)" || index_unavailable "$json"
    own="$(neighbor_map_json "$project_root" own)" || neighbors_unavailable "$json"
  fi

  case "$ref" in
    feature://*)
      parts="$(jq -nc --arg uri "$ref" "$FEATURE_LINKS_JQ"'$uri | feature_uri_parts')"
      kind="$(jq -r '.kind' <<<"$parts")"
      case "$kind" in
        local) nroot="$project_root"; name=""; idx="$features"; vkind=local ;;
        external)
          name="$(jq -r '.segments[0]' <<<"$parts")"; vkind=neighbor
          nroot="$(jq -r --arg n "$name" '.[$n] // empty' <<<"$own")"
          [[ -n "$nroot" ]] || die "dépôt voisin $name non indiqué dans $NEIGHBORS_FILE ou AI_CONTEXT_NEIGHBOR_REPOS : impossible de lire $ref"
          if [[ -n "$COPIES_CACHE" && -f "$COPIES_CACHE/neighbor-$name.json" ]]; then
            idx="$(cat "$COPIES_CACHE/neighbor-$name.json")"
          elif [[ ! -d "$nroot" ]] || ! idx="$(neighbor_feature_index "$nroot")"; then
            die "dépôt voisin $name illisible sur ce poste ($nroot) : impossible de lire $ref"
          fi
          ;;
        *) die "lien mal formé: $ref (feature://<scope>/<id> ou feature://<depot>/<scope>/<id>, segments en minuscules)" ;;
      esac
      fiche="$(jq -c --argjson p "$parts" '
        ($p.segments | if length == 3 then .[1:] else . end) as $s
        | [.features[] | select(.scope == $s[0] and .id == $s[1])] | first // null' <<<"$idx")"
      [[ "$fiche" != "null" ]] || die "fiche introuvable : $ref"
      case "$(jq -r '.type' <<<"$fiche")" in
        reference|contract) ;;
        *) die "$ref : type $(jq -r '.type' <<<"$fiche"), ni reference ni contract : seule une référence porte des signatures" ;;
      esac
      status="$(jq -r '.status' <<<"$fiche")"
      case "$status" in
        deprecated|archived) die "référence retirée ($status) : $ref" ;;
      esac
      ref_file="$nroot/$(jq -r '.path' <<<"$fiche")"
      # Contexte de la référence, pour lire ses parts (knowledge_parts) : un
      # lien local d'une référence voisine désigne une fiche de ce voisin.
      ref_fiche="$fiche"
      ref_ctx="$(jq -nc --arg root "$nroot" --arg repo "$name" --argjson nb "$own" \
        '{name: (if $repo == "" then null else $repo end), root: $root, neighbors: $nb}')"
      ref_json="$(jq -c --arg uri "$ref" --arg root "$nroot" --arg repo "$name" '{
          kind: "feature", uri: $uri, repo: (if $repo == "" then null else $repo end),
          root: $root, path, scope, id, type, status, title}' <<<"$fiche")"
      ;;
    *)
      hub="$(resolve_hub_root "$hub")"
      entry="$(require_entry_json "$hub" "$ref" "$json")" || exit 1
      status="$(jq -r '.status' <<<"$entry")"
      [[ "$status" != "deprecated" ]] || die "référence retirée (deprecated) : $(jq -r '.uri' <<<"$entry")"
      # Seule une règle métier qui fait autorité sert de référence : une copie
      # locale (canonical_ref) renvoie à sa source, jamais lue à sa place.
      [[ "$(jq -r '.type // ""' <<<"$entry")" == "business_rule" ]] \
        || die "$(jq -r '.uri' <<<"$entry") : type $(jq -r '.type // "absent"' <<<"$entry"), pas business_rule : seule une règle métier du hub porte des signatures"
      [[ -z "$(jq -r '.canonical_ref // ""' <<<"$entry")" ]] \
        || die "$(jq -r '.uri' <<<"$entry") : copie locale de $(jq -r '.canonical_ref' <<<"$entry") : lancer copies sur la source"
      ref_file="$hub/$(jq -r '.path' <<<"$entry")"
      ref_json="$(jq -c '{kind: "knowledge", uri, repo: null, root: null, path, scope: null, id, type, status, title}' <<<"$entry")"
      vkind=hub
      ;;
  esac

  terms="$(copy_signatures "$ref_file" copy_terms)" || exit 1
  [[ -n "$terms" ]] || die "$ref : aucune signature copy_terms déclarée sur la référence ($ref_file)"
  values="$(copy_signatures "$ref_file" copy_values)" || exit 1
  if [[ -n "$check" && -z "$values" ]]; then
    die "$ref : aucune valeur copy_values déclarée sur la référence : contrôle de fidélité impossible, aucune reprise automatique ($ref_file)"
  fi
  # Vérification contre le code de la référence, exigée avant toute consigne
  # de remplacement (--check) : locale ou voisine, rapport scellé et signé ;
  # hub, preuve de fraîcheur.
  if [[ -n "$check" ]]; then
    case "$vkind" in
      hub) verif_json="$(copies_hub_verification "$entry")" ;;
      *) verif_json="$(copies_feature_verification "$nroot" "$idx" "$(jq -r '.path' <<<"$fiche")" "$status")" ;;
    esac || die "$ref : vérification de la référence contre le code impossible (lecteur de relecture absent ou en échec) : aucune reprise"
    verif_json="$(jq -c --arg k "$vkind" '{type: $k} + .' <<<"$verif_json")" \
      || die "$ref : vérification de la référence contre le code impossible : aucune reprise"
  fi

  tmpd="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-copies.XXXXXX")"
  # Fiches du dépôt courant avec leur motif d'exclusion.
  jq -c --argjson ref "$ref_json" --arg root "$project_root" --argjson nb "$own" \
    --argjson refctx "$ref_ctx" --argjson reffiche "$ref_fiche" \
    "$FEATURE_LINKS_JQ$REPOS_JQ$COPIES_EXCLUSION_JQ"'
    {name: null, root: $root, neighbors: $nb} as $self
    | [$reffiche | select(. != null) | feature_parts[] | link_target($refctx) | select(. != null)] as $refparts
    | .features as $index
    | [.features[] | . + {reason: exclusion($self; $ref; $refparts; $index)}]' <<<"$features" > "$tmpd/fiches.json" \
    || { rm -rf "$tmpd"; die "calcul des exclusions impossible"; }
  if [[ -n "$check" ]]; then
    copies_check
    return
  fi
  jq -r '.[].path' "$tmpd/fiches.json" > "$tmpd/paths" || { rm -rf "$tmpd"; die "lecture des fiches impossible"; }
  # Préfiltre : un passage ne change du texte que les blancs et la casse ASCII,
  # donc une fiche ne porte un terme que si son texte brut contient, à la casse
  # ASCII près, le plus long morceau sans blanc de ce terme. Seules ces fiches
  # sont lues passage par passage : la sortie est identique, et le coût par
  # référence ne dépend plus de la taille du corpus quand les termes sont
  # spécifiques. Une erreur de lecture (code 2 de grep) arrête comme avant.
  printf '%s\n' "$terms" | LC_ALL=C awk 'NF { best = ""; for (i = 1; i <= NF; i++) if (length($i) > length(best)) best = $i; print tolower(best) }' > "$tmpd/chunks"
  ( cd "$project_root" && tr '\n' '\0' < "$tmpd/paths" | LC_ALL=C xargs -0 sh -c 'grep -l -i -F -f "$0" -- "$@"; [ $? -le 1 ]' "$tmpd/chunks" ) > "$tmpd/paths.hit" \
    || { rm -rf "$tmpd"; die "lecture des fiches impossible"; }
  # Une passe sur le corps de toutes les fiches (frontmatter exclu), passage
  # par passage : lignes consécutives non vides, une ligne de tableau, d'élément
  # de liste ou de titre ouvrant un nouveau passage ; blancs ramenés à une
  # espace, si bien qu'un terme coupé par un retour à la ligne est trouvé. Une
  # ligne par passage qui porte un terme ou une valeur, avec ses lignes de
  # début et de fin et les rangs trouvés.
  ( cd "$project_root" && tr '\n' '\0' < "$tmpd/paths.hit" | xargs -0 env \
      AIC_COPY_TERMS="$terms" AIC_COPY_VALUES="$values" AIC_COPY_ALL=0 LC_ALL=C awk "$COPIES_PASSAGES_AWK" /dev/null ) > "$tmpd/hits.tsv" || { rm -rf "$tmpd"; die "lecture des fiches impossible"; }

  jq -n --argjson ref "$ref_json" --slurpfile fiches "$tmpd/fiches.json" \
    --arg terms "$terms" --arg values "$values" --rawfile hits "$tmpd/hits.tsv" "$COPIES_HITS_JQ"'
    ($terms | split("\n") | map(select(length > 0))) as $T
    | ($values | split("\n") | map(select(length > 0))) as $V
    | (hits($hits; $T; $V)
       | map(.text |= (if length > 300 then .[0:300] + "…" else . end))
       | group_by(.path) | map({key: .[0].path, value: .}) | from_entries) as $by_path
    | [ $fiches[0][] | . as $f | ($by_path[$f.path] // []) as $p
        | ([$p[].terms[]] | unique) as $tf | ([$p[].values[]] | unique) as $vf
        | select(($tf | length) > 0)
        | {path, scope, id, status, reason,
           terms_found: [$T[] | select(. as $x | $tf | index($x))],
           terms_missing: [$T[] | select(. as $x | $tf | index($x) | not)],
           values_found: [$V[] | select(. as $x | $vf | index($x))],
           values_missing: [$V[] | select(. as $x | $vf | index($x) | not)],
           passages: $p} ] as $matched
    | {reference: ($ref | del(.kind, .root)),
       signatures: {terms: $T, values: $V},
       candidates: [$matched[] | select(.reason == "") | del(.reason)] | sort_by(.path),
       excluded: [$matched[] | select(.reason != "")
                  | {path, scope, id, status, reason, terms_found}] | sort_by(.path)}
  ' > "$tmpd/result.json" || { rm -rf "$tmpd"; die "assemblage du résultat impossible"; }

  if [[ "$json" -eq 1 ]]; then
    cat "$tmpd/result.json"
  else
    jq -r --argjson labels "$COPIES_REASON_LABELS" '
      def list($none): if length == 0 then $none else join(" ; ") end;
      "knowledge copies : \(.reference.uri) (\(.reference.path)"
        + (if .reference.repo then ", dépôt \(.reference.repo)" else "" end)
        + ", \(.reference.type), \(.reference.status))",
      "Termes : \(.signatures.terms | list("aucun")) — valeurs : \(.signatures.values | list("aucune"))",
      "\(.candidates | length) fiche(s) candidate(s), lecture seule :",
      (.candidates[]
        | "- \(.path) [\(.status)]",
          "    termes trouvés : \(.terms_found | list("aucun")) ; termes manquants : \(.terms_missing | list("aucun"))",
          "    valeurs trouvées : \(.values_found | list("aucune")) ; valeurs manquantes : \(.values_missing | list("aucune"))",
          (.passages[] | "    l.\(.line)\(if .end_line > .line then "-\(.end_line)" else "" end) : \(.text)")),
      (if (.excluded | length) > 0 then
        "Exclues (signature présente, hors inventaire) :",
        (.excluded[] | "- \(.path) : "
          + ($labels[.reason])
          + " (termes : \(.terms_found | list("aucun")))")
       else empty end)
    ' "$tmpd/result.json"
  fi
  rm -rf "$tmpd"
}

# repos : correspondance déclarée « application → dépôt → dossier des
# références » (workflow/knowledge-reference-repo-routing). Lue seulement dans
# la couche projet `.ai/project/config.yml` (jamais réécrite par copier
# update), clé knowledge.reference_repos, liste en style bloc de lignes
# `application|dépôt|dossier`, dossier facultatif. Sans déclaration : aucune
# entrée, code 0, et la procédure reste celle d'avant (demander le dépôt).
REPOS_DECL_FILE=".ai/project/config.yml"
REPOS_NAME_RE='^[a-z0-9][a-z0-9._-]*$'
REPOS_FOLDER_RE='^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$'

reference_repos_json() {
  local root="${1:-$project_root}"
  local file="$root/$REPOS_DECL_FILE" shared="$root/.ai/config.yml" line app repo folder rest out="[]" n=0
  local -a seen=()
  if _config_file_has_key "$shared" knowledge reference_repos; then
    echo "knowledge: .ai/config.yml : knowledge.reference_repos refusée dans la configuration partagée, la déclarer dans $REPOS_DECL_FILE" >&2
    return 1
  fi
  _config_file_has_key "$file" knowledge reference_repos || { printf '[]\n'; return 0; }
  if awk '
      /^knowledge:[[:space:]]*(#.*)?$/ { s=1; next }
      s && /^[^[:space:]#]/ { s=0 }
      s && /^[[:space:]]+reference_repos:[[:space:]]*\[[[:space:]]*\][[:space:]]*(#.*)?$/ { next }
      s && /^[[:space:]]+reference_repos:[[:space:]]*[^[:space:]#]/ { bad=1 }
      END { exit bad ? 0 : 1 }' "$file"; then
    echo "knowledge: $REPOS_DECL_FILE : knowledge.reference_repos attend une liste en style bloc (une ligne « - application|dépôt|dossier » par application)" >&2
    return 1
  fi
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    n=$((n + 1))
    IFS='|' read -r app repo folder rest <<<"$line"
    if [[ "$line" == *"|"*"|"*"|"* ]]; then
      echo "knowledge: $REPOS_DECL_FILE : knowledge.reference_repos, ligne « $line » : trois champs au plus (application|dépôt|dossier)" >&2
      return 1
    fi
    if [[ "$line" != *"|"* ]] || ! [[ "$app" =~ $REPOS_NAME_RE ]] || ! [[ "$repo" =~ $REPOS_NAME_RE ]]; then
      echo "knowledge: $REPOS_DECL_FILE : knowledge.reference_repos, ligne « $line » : application et dépôt attendus, noms courts en minuscules (lettres, chiffres, . _ -), forme application|dépôt|dossier" >&2
      return 1
    fi
    if [[ -n "$folder" ]] && { ! [[ "$folder" =~ $REPOS_FOLDER_RE ]] || [[ "/$folder/" == *"/../"* || "/$folder/" == *"/./"* ]]; }; then
      echo "knowledge: $REPOS_DECL_FILE : knowledge.reference_repos, ligne « $line » : dossier relatif à la racine du dépôt attendu, sans « . » ni « .. » (lettres, chiffres, . _ - et /)" >&2
      return 1
    fi
    if printf '%s\n' "${seen[@]+"${seen[@]}"}" | grep -xF -- "$app" >/dev/null; then
      echo "knowledge: $REPOS_DECL_FILE : knowledge.reference_repos : application « $app » déclarée deux fois" >&2
      return 1
    fi
    seen+=("$app")
    out="$(jq -c --arg a "$app" --arg r "$repo" --arg f "$folder" \
      '. + [{application: $a, repo: $r, folder: (if $f == "" then null else $f end)}]' <<<"$out")"
  done < <(_read_yaml_list knowledge reference_repos "$file")
  printf '%s\n' "$out"
}

run_repos() {
  local json=0 repos
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      -h|--help)
        echo "Usage: knowledge repos [--json]"
        echo "  Lecture seule. Liste la correspondance « application → dépôt → dossier des références »"
        echo "  déclarée dans $REPOS_DECL_FILE (knowledge.reference_repos, lignes application|dépôt|dossier,"
        echo "  dossier facultatif). Sans déclaration : aucune entrée, code 0 (demander le dépôt de chaque"
        echo "  référence). Ligne mal formée ou application en double : code 1."
        exit 0
        ;;
      *) die "argument repos inconnu: $1" ;;
    esac
  done
  repos="$(reference_repos_json)" || exit 1
  if [[ "$json" -eq 1 ]]; then
    printf '%s\n' "$repos"
    return 0
  fi
  if [[ "$(jq 'length' <<<"$repos")" -eq 0 ]]; then
    echo "knowledge repos : aucune déclaration (knowledge.reference_repos absente ou vide dans $REPOS_DECL_FILE) : demander le dépôt de chaque référence."
    return 0
  fi
  jq -r --arg f "$REPOS_DECL_FILE" '
    "knowledge repos : \(length) application(s) déclarée(s) dans \($f)",
    (.[] | "- \(.application) → dépôt \(.repo), "
      + (if .folder then "dossier \(.folder)" else "dossier à fixer à la première référence" end))
  ' <<<"$repos"
}

# fingerprint <fiche> : lignes d'en-tête à recopier dans le rapport de
# vérification (workflow/knowledge-reference-extraction, lot 3).
run_fingerprint() {
  local file="${1:-}" fp rev
  [[ "$file" != -h && "$file" != --help ]] || {
    echo "Usage: knowledge fingerprint <chemin de la fiche reference>"; exit 0; }
  [[ -n "$file" ]] || die "fingerprint requiert le chemin d'une fiche"
  [[ -f "$file" ]] || file="$project_root/$file"
  [[ -f "$file" ]] || die "fiche introuvable : ${1}"
  declare -F knowledge_reference_fingerprint >/dev/null \
    || die "fingerprint : lecteur de relecture absent (.ai/scripts/_knowledge-review.sh)"
  fp="$(knowledge_reference_fingerprint "$file")" || die "fingerprint : empreinte impossible (fiche illisible ou outil sha256 absent)"
  rev="$(knowledge_reference_review_json "$file" | jq -r '.revision // ""')" || die "fingerprint : lecture de la fiche impossible"
  printf 'reference_sha256: %s\n' "$fp"
  if [[ -n "$rev" ]]; then
    printf 'revision: %s\n' "$rev"
  else
    echo "knowledge fingerprint : la fiche ne déclare pas « Révision du code lue : <révision> »" >&2
    exit 1
  fi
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
  copies) run_copies "$@" ;;
  repos) run_repos "$@" ;;
  fingerprint) run_fingerprint "$@" ;;
  import) run_import "$@" ;;
  freshness) run_freshness "$@" ;;
  *)
    echo "Commande knowledge inconnue: $cmd" >&2
    usage >&2
    exit 1
    ;;
esac
