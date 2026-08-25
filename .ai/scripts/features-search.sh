#!/bin/bash
# features-search.sh — Retrouve une fiche feature à partir de mots d'intention (ai_context).
#
# Pendant `intent` de features-for-path.sh, qui couvre le déclencheur `paths`.
# Le contrat .ai/index.md annonce les deux ; ce script outille le premier.
#
# Recherche lexicale déterministe sur id, title, keywords et scope, lus dans
# .ai/.feature-index.json (compilé par build-feature-index.sh). Pas d'embedding,
# pas de recherche sémantique : le rappel dépend du titre et des `keywords:`
# rédigés dans le frontmatter de la fiche.
#
# Tous les statuts sont cherchés par défaut, y compris `done` : la connaissance
# capitalisée vit surtout dans les fiches closes, et les masquer reproduirait
# exactement le trou que ce script comble.
#
# Usage :
#   features-search.sh <mots...>                # texte brut sur stdout
#   features-search.sh --json <mots...>         # JSON pour consommation outillée
#   features-search.sh --status active,draft <mots...>
#   features-search.sh --limit 5 <mots...>
#
# Sortie : code 0 si au moins une fiche matche, 1 sinon (utilisable en garde).
#
# Debug : AI_CONTEXT_DEBUG=1 bash features-search.sh <mots...>

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq

json=0
limit=5
status_filter=""
query=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json=1; shift ;;
    --limit) limit="${2:?--limit requiert un entier}"; shift 2 ;;
    --limit=*) limit="${1#--limit=}"; shift ;;
    --status) status_filter="${2:?--status requiert une liste}"; shift 2 ;;
    --status=*) status_filter="${1#--status=}"; shift ;;
    -h|--help)
      sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --*)
      echo "Argument inconnu : $1" >&2
      echo "Usage : $0 [--json] [--limit N] [--status a,b] <mots...>" >&2
      exit 2
      ;;
    *)
      if [[ -z "$query" ]]; then query="$1"; else query="$query $1"; fi
      shift
      ;;
  esac
done

if [[ -z "$query" ]]; then
  echo "Usage : $0 [--json] [--limit N] [--status a,b] <mots...>" >&2
  exit 2
fi

if [[ ! "$limit" =~ ^[0-9]+$ ]] || [[ "$limit" -eq 0 ]]; then
  echo "--limit attend un entier strictement positif (reçu : $limit)" >&2
  exit 2
fi

repo_root="$(cd "$script_dir/../.." && pwd)"
features_dir="$repo_root/$AI_CONTEXT_FEATURES_DIR"
index_file="$repo_root/.ai/.feature-index.json"
checked_file="$repo_root/.ai/.feature-index.checked"

# Fraîcheur stricte : témoin de snapshot + jeu des chemins + mtimes. Un rebuild
# requis qui échoue est bloquant ; réutiliser l'ancien index fabriquerait un
# résultat plausible mais faux.
if ! feature_index_is_fresh "$features_dir" "$index_file" "$checked_file" "$repo_root"; then
  log_debug "features-search : reconstruction requise"
  if ! bash "$script_dir/build-feature-index.sh" --write; then
    echo "❌ features-search : reconstruction de l'index échouée ; ancien index refusé" >&2
    exit 1
  fi
  if ! feature_index_is_fresh "$features_dir" "$index_file" "$checked_file" "$repo_root"; then
    echo "❌ features-search : index reconstruit mais snapshot de fraîcheur incohérent" >&2
    exit 1
  fi
fi

status_json="[]"
if [[ -n "$status_filter" ]]; then
  status_json=$(printf '%s' "$status_filter" | jq -R 'split(",") | map(select(length > 0))')
fi

log_debug "features-search : query='$query' limit=$limit status='${status_filter:-*}'"

results=$(jq --arg q "$query" --argjson statuses "$status_json" --argjson limit "$limit" '
  def fold:
    gsub("[àâä]"; "a"; "i") | gsub("[éèêë]"; "e"; "i") | gsub("[îï]"; "i"; "i")
    | gsub("[ôö]"; "o"; "i") | gsub("[ùûü]"; "u"; "i") | gsub("[ç]"; "c"; "i")
    | ascii_downcase;
  # Les égalités complètes rendent tirets et underscores équivalents. La
  # tokenisation conserve `_` afin que BIL_SPORT reste un alias atomique.
  def phrase_norm_folded:
    gsub("[^a-z0-9]+"; " ") | gsub(" +"; " ")
    | sub("^ "; "") | sub(" $"; "");
  def words_folded: [splits("[^a-z0-9_]+")] | map(select(length > 0));
  def term_kind($text; $text_words; $term):
    if ($text_words | index($term)) != null then 2
    elif ($term | length) > 2 and ($text | contains($term)) then 1
    else 0
    end;
  def kind_bonus($kind):
    if $kind == "keyword" then 40
    elif $kind == "title" then 30
    elif $kind == "id" then 20
    else 0
    end;
  def exact_bonus($kind):
    if $kind == "keyword" then 10000
    elif $kind == "title" then 9500
    elif $kind == "id" then 9000
    else 8500
    end;

  # Mots vides et fragments de mots elides ("j", "d", "le", "sur") matcheraient
  # tout haystack par substring et domineraient le classement. On les ecarte,
  # mais on conserve les acronymes courts quand la requete contient aussi des
  # mots longs ("probleme UI"). Repli progressif pour ne jamais renvoyer zero
  # terme sur une requete entierement composee de mots vides. (Commentaire sans
  # apostrophe : ce bloc jq est passe entre quotes simples au shell.)
  ["le","la","les","un","une","des","du","de","au","aux","et","ou","ne","pas",
   "ce","cet","cette","dans","sur","sous","pour","par","avec","sans","plus","moins",
   "mais","donc","car","the","and","for","with","that","this","from","not","was",
   "are","have","has","how","why","when","what","ai"] as $stop
  | ($q | fold) as $query_folded
  | ($query_folded | words_folded) as $all_terms
  | ($all_terms | map(select(length > 1))) as $usable
  | ($usable | map(select(. as $w | $stop | index($w) | not))) as $meaningful
  | (if ($meaningful | length) > 0 then $meaningful
     elif ($usable | length) > 0 then $usable
     else $all_terms
     end) as $terms
  | ($query_folded | phrase_norm_folded) as $query_norm
  | [ .features[]
      | select($statuses == [] or (.status as $s | $statuses | index($s)))
      | . as $f
      | (($f.keywords // [])
         | if type == "array"
           then [ .[] | select(type == "string") | select(length > 0) ]
           else []
           end) as $keywords
      # Chaque formulation est scorée isolément ; seul son meilleur score est
      # retenu. Un terme répété dans plusieurs keywords ne se cumule donc pas.
      | ([
           {kind: "id", text: ($f.id // "")},
           {kind: "id", text: (($f.id // "") | gsub("-"; "_"))},
           {kind: "title", text: ($f.title // "")},
           {kind: "scope", text: ($f.scope // "")}
         ] + ($keywords | map({kind: "keyword", text: .}))) as $forms
      | ($forms | map(
          . as $form
          | (($form.text // "") | fold) as $text
          | ($text | words_folded) as $text_words
          | ([$terms[] | . as $term | term_kind($text; $text_words; $term)]) as $kinds
          | ($kinds | map(select(. > 0)) | length) as $hits
          | ($kinds | map(select(. == 2)) | length) as $exact_terms
          | ($kinds | map(select(. == 1)) | length) as $partial_terms
          | (($text | phrase_norm_folded) == $query_norm and $query_norm != "") as $exact_phrase
          | {
              kind: $form.kind,
              text: $form.text,
              hits: $hits,
              exact_terms: $exact_terms,
              exact_phrase: $exact_phrase,
              score: (
                (if $exact_phrase then exact_bonus($form.kind) else 0 end)
                + ($hits * 100) + ($exact_terms * 20) + $partial_terms
                + (if $hits == ($terms | length) and $hits > 0 then 200 else 0 end)
                + kind_bonus($form.kind)
              )
            }
        ) | sort_by(-.score, -.hits, -.exact_terms, .kind, .text) | .[0]) as $best
      | select($best.hits > 0)
      | {
          id: $f.id, scope: $f.scope, title: $f.title, status: $f.status,
          path: $f.path, matched: $best.hits, terms: ($terms | length),
          score: $best.score, exact_terms: $best.exact_terms,
          match_kind: (if $best.exact_phrase then "exact_" + $best.kind else $best.kind end)
        }
    ]
  | sort_by(-.score, -.matched, -.exact_terms, .scope, .id)
  | .[0:$limit]
' "$index_file")

count=$(printf '%s' "$results" | jq 'length')

if [[ "$json" -eq 1 ]]; then
  printf '%s\n' "$results"
  [[ "$count" -gt 0 ]]
  exit $?
fi

if [[ "$count" -eq 0 ]]; then
  echo "Aucune fiche ne matche « $query »."
  echo "Pistes : élargir les mots, ou ajouter des \`keywords:\` métier au frontmatter de la fiche concernée."
  exit 1
fi

echo "Fiches correspondant à « $query » :"
printf '%s' "$results" | jq -r '
  .[] | "  • " + .scope + "/" + .id + " — " + (.title // "(sans titre)")
        + " [" + .status + "] (" + (.matched|tostring) + "/" + (.terms|tostring) + " termes)"
        + "\n    " + .path
'
exit 0
