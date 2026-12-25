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
#   features-search.sh --rules <mots...>       # quelle règle métier s'applique ?
#   features-search.sh --near <mots...>        # phrase libre : fiches les plus proches
#   features-search.sh [options] [--] <mots...>  # `--` autorise une requête commençant par `--`
#
# --rules (core/rule-reference-search) : seulement les fiches reference et
# contract ; cherche aussi dans leurs sections Règle, Périmètre et Exceptions ;
# classées par nombre de mots trouvés, puis les applicables (active, done)
# d'abord ; les autres sont étiquetées non applicables.
#
# --near (_features-near.sh) : classement par rareté des mots, titre, mots-clés et
# « Résumé » compris, sans seuil de couverture : utile pour une phrase entière.
# En texte, la recherche ordinaire ajoute jusqu'à trois de ces fiches proches après
# ses résultats ; son JSON et son code de sortie n'en tiennent pas compte.
#
# Dépôts déclarés (.ai/neighbors.local, AI_CONTEXT_NEIGHBOR_REPOS,
# knowledge.reference_repos) : leurs fiches reference et contract sont cherchées
# aussi et rendues après celles du dépôt courant, avec `repo`, `uri` (lien à
# recopier) et `applicable`. Trois au plus ; --limit N borne chaque liste à part :
# N fiches du dépôt courant, et N références voisines. Un dépôt déclaré mais
# illisible rend la recherche « incomplète » (sortie d'erreur avec --json).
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
neighbor_limit=3
status_filter=""
rules=0
near=0
query=""
end_options=0

while [[ $# -gt 0 ]]; do
  if [[ "$end_options" -eq 1 ]]; then
    if [[ -z "$query" ]]; then query="$1"; else query="$query $1"; fi
    shift
    continue
  fi
  case "$1" in
    --) end_options=1; shift ;;
    --json) json=1; shift ;;
    --rules) rules=1; shift ;;
    --near) near=1; shift ;;
    --limit) limit="${2:?--limit requiert un entier}"; neighbor_limit="$limit"; shift 2 ;;
    --limit=*) limit="${1#--limit=}"; neighbor_limit="$limit"; shift ;;
    --status) status_filter="${2:?--status requiert une liste}"; shift 2 ;;
    --status=*) status_filter="${1#--status=}"; shift ;;
    -h|--help)
      sed -n '2,44p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --*)
      echo "Argument inconnu : $1" >&2
      echo "Usage : $0 [--json] [--rules|--near] [--limit N] [--status a,b] [--] <mots...>" >&2
      exit 2
      ;;
    *)
      if [[ -z "$query" ]]; then query="$1"; else query="$query $1"; fi
      shift
      ;;
  esac
done

if [[ -z "$query" ]]; then
  echo "Usage : $0 [--json] [--rules] [--limit N] [--status a,b] [--] <mots...>" >&2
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

# Fiches proches : lib facultative, absente d'un projet mis à jour à moitié.
near_ready=0
if [[ -f "$script_dir/_features-near.sh" ]]; then
  # shellcheck source=_features-near.sh
  # `set +e` : sous Bash 3.2 (macOS), une erreur de syntaxe dans le fichier chargé
  # arrête tout le script malgré un `&&`.
  set +e
  . "$script_dir/_features-near.sh"
  near_rc=$?
  set -e
  [[ "$near_rc" -ne 0 ]] || near_ready=1
fi

status_json="[]"
if [[ -n "$status_filter" ]]; then
  status_json=$(printf '%s' "$status_filter" | jq -R 'split(",") | map(select(length > 0))')
fi

log_debug "features-search : query='$query' limit=$limit status='${status_filter:-*}' rules=$rules"

# print_near <lignes> : fiches proches, une ligne lisible et son chemin.
print_near() {
  awk -F '\t' '{ printf "  • %s — %s [%s] (%s mot(s) trouvé(s))\n    %s\n", $1, $4, $3, $6, $2 }' <<< "$1"
}

if [[ "$near" -eq 1 ]]; then
  if [[ "$rules" -eq 1 ]]; then
    echo "--near et --rules ne se combinent pas" >&2
    exit 2
  fi
  if [[ "$near_ready" -ne 1 ]]; then
    echo "❌ features-search --near : .ai/scripts/_features-near.sh absent ou en erreur" >&2
    exit 1
  fi
  near_lines="$(features_near "$index_file" "$repo_root" "$query" "$limit" "$status_json")"
  if [[ "$json" -eq 1 ]]; then
    printf '%s' "$near_lines" | jq -Rn '[inputs | split("\t") | {
      scope: (.[0] | split("/")[0]), id: (.[0] | split("/")[1:] | join("/")), title: .[3],
      status: .[2], path: .[1], score: (.[4] | tonumber), matched: (.[5] | tonumber)}]'
  elif [[ -n "$near_lines" ]]; then
    echo "Fiches les plus proches de « $query » (mots rares d'abord, à confirmer) :"
    print_near "$near_lines"
  else
    echo "Aucune fiche proche de « $query »."
  fi
  [[ -n "$near_lines" ]]
  exit $?
fi

# Mode --rules (core/rule-reference-search) : texte des sections Règle,
# Périmètre et Exceptions des seules fiches reference et contract, lu en un
# passage awk (chemins sur l'entrée standard), hors frontmatter. Aide au
# rappel, jamais l'autorité : le texte d'un bloc de code compte, mais un titre
# écrit dans un bloc de code ne change pas de section. Rangé dans un fichier
# temporaire : le volume peut dépasser la taille maximale d'un argument.
# Lecteur des références (capacité aic-shell/knowledge-reference-review) :
# état de relecture, et règle des blocs de code partagée avec --rules.
reader=0
if [[ -f "$script_dir/_knowledge-review.sh" ]]; then
  # shellcheck source=_knowledge-review.sh
  . "$script_dir/_knowledge-review.sh" && reader=1
fi

rule_texts_file=/dev/null
if [[ "$rules" -eq 1 ]]; then
  # Sans le lecteur, les sections ne peuvent pas être lues de façon fiable :
  # échec explicite plutôt qu'un résultat incomplet présenté comme complet.
  if [[ "$reader" -ne 1 || -z "${KNOWLEDGE_MD_FENCE_AWK:-}" ]]; then
    echo "❌ features-search --rules : lecteur des références absent ou en erreur (.ai/scripts/_knowledge-review.sh)" >&2
    exit 1
  fi
  rule_texts_file="$(mktemp "${TMPDIR:-/tmp}/aic-features-search-rules.XXXXXX")"
  trap 'rm -f "$rule_texts_file"' EXIT
  jq -r '.features[] | select(.type == "reference" or .type == "contract") | .path' "$index_file" \
    | awk -v root="$repo_root" "$KNOWLEDGE_MD_FENCE_AWK"'
        $0 == "" { next }
        {
          path = root "/" $0; text = ""; n = 0; infm = 0; cap = 0; md_fence = 0
          while ((getline line < path) > 0) {
            n++
            sub(/\r$/, "", line)
            if (n == 1 && line == "---") { infm = 1; continue }
            if (infm) { if (line == "---") infm = 0; continue }
            if (md_fence_line(line)) continue
            if (!md_fence && line ~ /^##?[ \t]/) {
              cap = (line ~ /^##[ \t]+(Règle|Périmètre|Exceptions)([ \t]|$)/)
              continue
            }
            if (cap) text = text " " line
          }
          close(path)
          gsub(/\t/, " ", text)
          print $0 "\t" text
        }' \
    | jq -Rn '[inputs | split("\t") | {key: .[0], value: (.[1:] | join(" "))}] | from_entries' \
    > "$rule_texts_file"
fi

# search_index <refs> <rules> : classe les fiches de l'index lu sur l'entrée
# standard. refs=1 : fiches reference et contract seulement, avec leur
# applicabilité ; rules=1 : cherche aussi dans le texte de leurs règles et, à
# nombre de mots trouvés égal, fait passer les applicables devant.
search_index() {
  jq --arg q "$query" --argjson statuses "$status_json" --argjson refs "$1" --argjson rules "$2" \
  --slurpfile rule_texts "$rule_texts_file" '
  # Minuscules sans accent ; tout autre caractère devient un espace. Table par
  # code de caractère, sans expression régulière : sur le texte des règles,
  # elles prenaient plus de dix secondes (core/rule-reference-search).
  ("abcdefghijklmnopqrstuvwxyz0123456789_ABCDEFGHIJKLMNOPQRSTUVWXYZàâäÀÂÄéèêëÉÈÊËîïÎÏôöÔÖùûüÙÛÜçÇ"
   | explode) as $from
  | ("abcdefghijklmnopqrstuvwxyz0123456789_abcdefghijklmnopqrstuvwxyzaaaaaaeeeeeeeeiiiioooouuuuuucc"
     | explode) as $to
  | (reduce range(0; $from | length) as $i ([range(0; 256) | 32]; .[$from[$i]] = $to[$i])) as $letters
  | def fold: explode | map($letters[.] // 32) | implode;
  def words_folded: split(" ") | map(select(length > 0));
  # Les égalités complètes rendent tirets et underscores équivalents. La
  # tokenisation conserve `_` afin que BIL_SPORT reste un alias atomique.
  def phrase_words: .[] | split("_")[] | select(length > 0);
  def term_kind($text; $text_words; $term):
    if ($text_words | index($term)) != null then 2
    elif ($term | length) > 2 and ($text | contains($term)) then 1
    else 0
    end;
  def kind_bonus($kind):
    if $kind == "keyword" or $kind == "title_keyword" or $kind == "id_keyword" then 40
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
  def hit_count($kinds):
    [$kinds[] | select(. > 0)] | length;
  def analyze_form($kind; $text; $matched_keyword; $terms; $query_words):
    (($text // "") | fold) as $folded
    | ($folded | words_folded) as $words
    | ([$terms[] | . as $term | term_kind($folded; $words; $term)]) as $kinds
    | {
        kind: $kind,
        text: ($text // ""),
        matched_keyword: $matched_keyword,
        candidate_sources: [$kind],
        kinds: $kinds,
        hits: hit_count($kinds),
        # Un mot de plus que la requête suffit à conclure, même sur un long texte.
        exact_phrase: ($query_words != []
          and [limit(($query_words | length) + 1; $words | phrase_words)] == $query_words)
      };
  # Un candidat compose utilise exactement une ancre structurelle et un seul
  # keyword. Leur union doit couvrir davantage de termes que chaque partie
  # prise seule : les recouvrements ne fabriquent donc aucun gain artificiel.
  def combine_forms($anchor; $keyword; $term_count):
    ([range(0; $term_count) as $i
      | ([$anchor.kinds[$i], $keyword.kinds[$i]] | max)
     ]) as $kinds
    | (hit_count($kinds)) as $hits
    | select($hits > $anchor.hits and $hits > $keyword.hits)
    | {
        kind: ($anchor.kind + "_keyword"),
        text: ($anchor.text + " | " + $keyword.text),
        matched_keyword: $keyword.matched_keyword,
        candidate_sources: [$anchor.kind, "keyword"],
        kinds: $kinds,
        hits: $hits,
        exact_phrase: false
      };
  def score_candidate($candidate; $term_count):
    ($candidate.kinds | map(select(. == 2)) | length) as $exact_terms
    | ($candidate.kinds | map(select(. == 1)) | length) as $partial_terms
    | $candidate + {
        exact_terms: $exact_terms,
        score: (
          (if $candidate.exact_phrase then exact_bonus($candidate.kind) else 0 end)
          + ($candidate.hits * 100) + ($exact_terms * 20) + $partial_terms
          + (if $candidate.hits == $term_count and $candidate.hits > 0 then 200 else 0 end)
          + kind_bonus($candidate.kind)
        )
      };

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
  # Une répétition ne représente pas une couverture supplémentaire. Dédupliquer
  # avant le seuil empêche `foo foo foo x y z` de valider artificiellement 3/6.
  | ((if ($meaningful | length) > 0 then $meaningful
      elif ($usable | length) > 0 then $usable
      else $all_terms
      end) | unique) as $terms
  | ($terms | length) as $term_count
  | (if $term_count <= 1 then 1 else ((($term_count + 1) / 2) | floor) end) as $required_matches
  | [$all_terms | phrase_words] as $query_words
  | [ .features[]
      | select($statuses == [] or (.status as $s | $statuses | index($s)))
      | select($refs == 0 or .type == "reference" or .type == "contract")
      | . as $f
      | (((if ($f.keywords | type) == "array" then $f.keywords else [] end) + (if ($f.capabilities | type) == "array" then $f.capabilities else [] end))
         | if type == "array"
           then [ .[] | select(type == "string") | select(length > 0) ]
           else []
           end) as $keywords
      # Les formulations seules conservent leurs bonus exacts. Pour chaque
      # keyword pris séparément, titre et id peuvent compléter son signal ;
      # aucun candidat ne contient deux keywords.
      | ([
           analyze_form("id"; ($f.id // ""); null; $terms; $query_words),
           analyze_form("id"; (($f.id // "") | gsub("-"; "_")); null; $terms; $query_words),
           analyze_form("title"; ($f.title // ""); null; $terms; $query_words)
         ]) as $anchors
      | (analyze_form("scope"; ($f.scope // ""); null; $terms; $query_words)) as $scope_form
      | ($keywords | map(. as $keyword
          | analyze_form("keyword"; $keyword; $keyword; $terms; $query_words))) as $keyword_forms
      | ([$keyword_forms[] as $keyword
          | $anchors[] as $anchor
          | combine_forms($anchor; $keyword; $term_count)]) as $combined_forms
      # Mode --rules : un candidat réunit id, titre, keywords et texte des
      # sections de la règle ; sans bonus de type, les signaux de
      # métadonnées gardent leur avance.
      | (if $rules == 1
         then [analyze_form("rule_text";
                 ([($f.id // ""), ($f.title // "")] + $keywords
                  + [(($rule_texts[0] // {})[$f.path] // "")]) | join(" ");
                 null; $terms; $query_words)]
         else [] end) as $rule_forms
      | (($anchors + [$scope_form] + $keyword_forms + $combined_forms + $rule_forms)
         | map(score_candidate(.; $term_count))
         | sort_by(-.score, -.hits, -.exact_terms, .kind, .text, (.matched_keyword // ""))
         | .[0]) as $best
      | select($best.hits >= $required_matches)
      | {
          id: $f.id, scope: $f.scope, title: $f.title, status: $f.status,
          _type: ($f.type // ""),
          _accuracy: ($f.accuracy // ""),
          path: $f.path, matched: $best.hits, terms: $term_count,
          required_matches: $required_matches,
          coverage: {matched: $best.hits, required: $required_matches, total: $term_count},
          score: $best.score, exact_terms: $best.exact_terms,
          match_kind: (if $best.exact_phrase then "exact_" + $best.kind else $best.kind end),
          candidate_sources: $best.candidate_sources,
          matched_keyword: $best.matched_keyword,
          confidence: (if $best.exact_phrase then "exact_phrase"
                       elif $best.hits == $term_count then "complete_coverage"
                       else "coverage" end)
        }
      # Référence applicable seulement au statut active ou done.
      + (if $refs == 1 then {applicable: ($f.status == "active" or $f.status == "done")} else {} end)
      # Règles métier liées (workflow/knowledge-business-rule-links) : champ
      # additif, présent seulement quand la fiche porte un lien ; sans effet
      # sur le classement.
      + ((($f.external_refs // {}) | if type == "object" then . else {} end) as $r
         | def link_uris: if type == "array" then map(tostring)
             elif type == "string" then (ltrimstr("[") | rtrimstr("]") | split(","))
             else [] end
             | map(gsub("^[\\s\"]+|[\\s\"]+$"; "")) | map(select(length > 0));
           {applies: (($r.knowledge_applies // null) | link_uris),
            proposes: (($r.knowledge_proposes // null) | link_uris)}
         | if (.applies | length) + (.proposes | length) > 0 then {rules: .} else {} end)
    ]
  # --rules : à nombre de mots trouvés égal, une référence applicable passe
  # devant une autre ; toujours devant, elle cacherait sous la coupure un
  # brouillon au nom exact de la règle. Sans --rules, ces clés sont égales.
  | sort_by((if $rules == 1 then [-.matched, (if .applicable then 0 else 1 end)] else [] end),
            -.score, -.matched, -.exact_terms, .scope, .id)
'
}

results=$(search_index "$rules" "$rules" < "$index_file")
total=$(printf '%s' "$results" | jq 'length')
results=$(printf '%s' "$results" | jq --argjson limit "$limit" '.[0:$limit]')

# Relecture et incohérences ouvertes (workflow/knowledge-reference-extraction,
# lot 3) : champ additif `review`, calculé depuis le corps de la fiche, sans
# effet sur le classement. Posé sur toute fiche `reference`, et sur une fiche
# `contract` seulement si son corps déclare un état de relecture
# (`rule_state`) : un contrat technique n'en reçoit pas.
# Lecteur absent ou en erreur : jamais un silence. Toute fiche `reference` ou
# `contract` reçoit `review: {unavailable: true}` (« état de relecture
# inconnu ») : on ne peut pas savoir si un contrat porte une règle.
review_map='{}'
while IFS= read -r ref_path; do
  [[ -n "$ref_path" ]] || continue
  if [[ "$reader" -eq 1 ]] \
      && review_json="$(knowledge_reference_review_json "$repo_root/$ref_path")" \
      && printf '%s' "$review_json" | jq -e 'type == "object"' >/dev/null 2>&1; then
    :
  else
    review_json='{"unavailable":true}'
  fi
  review_map="$(printf '%s' "$review_map" | jq -c --arg p "$ref_path" --argjson r "$review_json" '. + {($p): $r}')"
done < <(printf '%s' "$results" | jq -r '.[] | select(._type == "reference" or ._type == "contract") | .path')
# Exactitude (core/feature-reference-lifecycle-accuracy) : champ additif
# `accuracy` (valeur déclarée, null si absente) posé sur les mêmes fiches que
# `review`, et sur une fiche reference ou contract qui le déclare.
results="$(printf '%s' "$results" | jq --argjson m "$review_map" \
  'map((if $m[.path] and (._type == "reference" or $m[.path].unavailable == true
            or $m[.path].rule_state)
        then . + {review: $m[.path]} else . end)
       | (if .review != null or ((._type == "reference" or ._type == "contract") and ._accuracy != "")
          then . + {accuracy: (if ._accuracy == "" then null else ._accuracy end)} else . end)
       | del(._type, ._accuracy))')"

print_results() {
  printf '%s' "$1" | jq -r '
  .[] | "  • " + .scope + "/" + .id + " — " + (.title // "(sans titre)")
        + " [" + .status + "] (" + (.matched|tostring) + "/" + (.terms|tostring) + " termes)"
        + "\n    " + .path
        + (if .uri == null then "" else "\n    dépôt : " + .repo + " ; lien : " + .uri end)
        + (if .applicable == null then ""
           elif .applicable then "\n    applicable : oui"
           else "\n    applicable : non ("
             + ({draft: "brouillon", planned: "règle prévue, pas encore codée",
                 deprecated: "retirée", archived: "archivée"}[.status] // .status) + ")" end)
        + ((.rules.applies // []) | map("\n    règle appliquée : " + .) | join(""))
        + ((.rules.proposes // []) | map("\n    changement de règle proposé : " + .) | join(""))
        + (if .status == "planned" then "\n    cycle de vie : prévue, pas encore codée" else "" end)
        + (if (.accuracy // null) == null then ""
           else "\n    exactitude : "
             + ({conflict: "en conflit", to_validate: "à valider par le métier",
                 to_propagate: "à répercuter", aligned: "alignée"}[.accuracy] // .accuracy) end)
        + (if .review == null or .review.unavailable then ""
           elif .review.validated then "\n    validation : règle validée le " + .review.validated_at + " par " + .review.validated_by
           elif .review.validation_present then "\n    validation : trace non valide (" + (.review.validation_problem // "?") + ")"
           elif .status == "planned" then "\n    validation : aucune trace de validation"
           else "" end)
        + (if .review == null then ""
           elif .review.unavailable then "\n    relecture : état inconnu (lecteur des relectures absent ou en erreur)"
           else "\n    relecture : "
             + (if .review.reviewed then "relue le " + .review.reviewed_at + " par " + .review.reviewed_by
                else "non relue par le métier"
                  + (if .review.review_present then " (signature sans rapport de vérification valide : " + (.review.review_problem // "?") + ")" else "" end)
                  + (if .review.banner then " (règle décrite d'"'"'après le code)" else "" end)
                  + (if .review.cross_reviewed
                     then " ; relecture croisée par " + .review.cross_reviewed_by + " le " + .review.cross_reviewed_at
                     elif .review.cross_review_present then " ; relecture croisée non valide"
                     else " ; sans relecture croisée" end) end)
             + (if .review.open_issues > 0
                then "\n    incohérences ouvertes : " + (.review.open_issues | tostring)
                  + " (" + ([.review.issues[].id] | join(", ")) + "), voir la section « Incohérences ouvertes »"
                else "" end)
           end)
'
}

# Références des dépôts déclarés, en lecture seule. Une copie de travail Git
# neuve n'a pas la liste des voisins (non versionnée) : celle de la copie
# principale sert alors, et cette copie n'est jamais son propre voisin.
neighbors='[]'
neighbors_count=0
neighbors_omitted=0
neighbors_read=""
neighbors_missing=""
project_root="$(cd "$repo_root" && pwd -P)"
main_root="$project_root"
git_common=""
git_prefix=""
{ IFS= read -r git_common && IFS= read -r git_prefix; } \
  < <(cd "$project_root" && git rev-parse --git-common-dir --show-prefix 2>/dev/null) || true
if [[ -n "$git_common" ]]; then
  main_root="$(cd "$project_root" && cd "$git_common/.." 2>/dev/null && cd "./$git_prefix" 2>/dev/null && pwd -P)" \
    || main_root="$project_root"
fi
neighbors_root="$project_root"
if [[ ! -e "$project_root/.ai/neighbors.local" && -z "${AI_CONTEXT_NEIGHBOR_REPOS+x}" ]]; then
  neighbors_root="$main_root"
fi
if [[ -e "$neighbors_root/.ai/neighbors.local" || -L "$neighbors_root/.ai/neighbors.local" \
  || -n "${AI_CONTEXT_NEIGHBOR_REPOS:-}" ]] \
  || _config_file_has_key "$project_root/.ai/project/config.yml" knowledge reference_repos; then
  # shellcheck source=_knowledge.sh
  if [[ -f "$script_dir/_knowledge.sh" ]] && . "$script_dir/_knowledge.sh" \
    && neighbor_map="$(neighbor_map_json "$neighbors_root" own)" \
    && checkouts="$(neighbor_checkouts "$neighbor_map")" \
    && declared="$(reference_repos_json "$project_root")"; then
    while IFS=$'\t' read -r name path; do
      [[ -n "$name" && "$path" != "$main_root" ]] || continue
      # Résultats passés par l'entrée standard, jamais en argument : leur
      # volume peut dépasser la taille maximale d'un argument.
      if found="$(neighbor_feature_index "$path" "$name" | search_index 1 0 \
        | jq -c --arg repo "$name" --arg root "$path" 'map(
          . + {repo: $repo, uri: ("feature://" + $repo + "/" + .scope + "/" + .id), path: ($root + "/" + .path)}
          + (if ._accuracy == "" then {} else {accuracy: ._accuracy} end) | del(._type, ._accuracy))')"; then
        neighbors_read+="${neighbors_read:+, }$name"
        neighbors+=$'\n'"$found"
      else
        neighbors_missing+="${neighbors_missing:+, }$name"
      fi
    done < <(printf '%s\n' "$checkouts")
    while IFS= read -r name; do
      [[ -z "$name" ]] || neighbors_missing+="${neighbors_missing:+, }$name"
    done < <(printf '%s' "$declared" | jq -r --argjson known "$neighbor_map" \
      '[.[].repo] | unique[] | select(. as $n | $known | has($n) | not)')
  else
    neighbors_missing="liste des dépôts, voir l'erreur ci-dessus"
  fi
  neighbors="$(printf '%s' "$neighbors" | jq -s 'add | sort_by(-.score, -.matched, -.exact_terms, .repo, .scope, .id)')"
  neighbors_omitted=$(printf '%s' "$neighbors" | jq 'length')
  neighbors="$(printf '%s' "$neighbors" | jq --argjson limit "$neighbor_limit" '.[0:$limit]')"
  neighbors_count=$(printf '%s' "$neighbors" | jq 'length')
  neighbors_omitted=$((neighbors_omitted - neighbors_count))
fi

# Coupure et lecture partielle : jamais un silence qui ferait croire qu'aucune
# autre référence n'existe.
neighbors_notes() {
  if [[ "$neighbors_omitted" -gt 0 ]]; then
    echo "  … $neighbors_omitted autre(s) référence(s) non affichée(s) dans les dépôts déclarés (--limit pour élargir)"
  fi
  if [[ -n "$neighbors_missing" ]]; then
    echo "⚠️ Recherche incomplète, dépôts déclarés non lus sur ce poste : $neighbors_missing (chemins à indiquer dans .ai/neighbors.local)"
  fi
}

print_neighbors() {
  if [[ "$neighbors_count" -gt 0 ]]; then
    echo "Références des dépôts déclarés (lecture seule) :"
    print_results "$neighbors"
  elif [[ -n "$neighbors_read" ]]; then
    echo "Aucune référence correspondante dans les dépôts déclarés : $neighbors_read."
  fi
  neighbors_notes
}

count=$(printf '%s' "$results" | jq 'length')
found_total=$((count + neighbors_count))
omitted=$((total - count))
# Modèle non exécutable : la requête n'est jamais recopiée dans une commande.
hub_hint="Règle héritée du hub : bash .ai/scripts/aic.sh knowledge search <termes>"

if [[ "$json" -eq 1 ]]; then
  if [[ "$neighbors_count" -gt 0 ]]; then
    printf '%s\n%s\n' "$results" "$neighbors" | jq -s 'add'
  else
    printf '%s\n' "$results"
  fi
  neighbors_notes >&2
  # Coupure signalée hors du tableau, dont la forme reste inchangée.
  if [[ "$rules" -eq 1 && "$omitted" -gt 0 ]]; then
    echo "features-search : $omitted autre(s) fiche(s) non affichée(s) (--limit pour élargir)" >&2
  fi
  if [[ "$rules" -eq 1 && "$found_total" -eq 0 ]]; then
    echo "features-search : aucune fiche de référence ou de contrat. $hub_hint" >&2
  fi
  [[ "$found_total" -gt 0 ]]
  exit $?
fi

if [[ "$count" -gt 0 ]]; then
  if [[ "$rules" -eq 1 ]]; then
    echo "Références de règle métier correspondant à « $query » (par nombre de mots trouvés, puis applicables d'abord) :"
  else
    echo "Fiches correspondant à « $query » :"
  fi
  print_results "$results"
  if [[ "$rules" -eq 1 && "$omitted" -gt 0 ]]; then
    echo "  … $omitted autre(s) fiche(s) non affichée(s) (--limit pour élargir)"
  fi
elif [[ "$found_total" -gt 0 ]]; then
  echo "Aucune fiche de ce dépôt ne correspond à « $query »."
elif [[ "$rules" -eq 1 ]]; then
  echo "Aucune fiche de référence ou de contrat ne correspond à « $query »."
else
  echo "Aucune fiche ne matche « $query »."
  echo "Pistes : élargir les mots, ou ajouter des \`keywords:\` métier au frontmatter de la fiche concernée."
fi
# Fiches proches non citées ci-dessus : deux mots trouvés au moins.
if [[ "$rules" -eq 0 && "$near_ready" -eq 1 ]]; then
  shown=$'\n'"$(printf '%s' "$results" | jq -r '.[] | .scope + "/" + .id')"$'\n'
  near_lines=""
  near_count=0
  while IFS= read -r near_line; do
    [[ -n "$near_line" && "$near_count" -lt 3 ]] || continue
    [[ "$shown" != *$'\n'"${near_line%%$'\t'*}"$'\n'* ]] || continue
    near_lines+="${near_lines:+$'\n'}$near_line"
    near_count=$((near_count + 1))
  done < <(features_near "$index_file" "$repo_root" "$query" $((limit + 3)) "$status_json" 2)
  if [[ -n "$near_lines" ]]; then
    echo "Fiches proches (mots rares, titre et résumé ; à confirmer) :"
    print_near "$near_lines"
  fi
fi
print_neighbors
if [[ "$rules" -eq 1 ]]; then echo "$hub_hint"; fi
[[ "$found_total" -gt 0 ]]
