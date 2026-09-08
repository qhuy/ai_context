#!/bin/bash
# docs-search.sh — Recherche lexicale bornée dans les documents configurés.
#
# Ce script complète features-search.sh sans remplacer le Feature Mesh. Il ne
# décide pas si la documentation est suffisante : il retourne des extraits et
# le périmètre effectivement recherché pour que l'agent puisse le qualifier.
#
# Usage :
#   bash .ai/scripts/docs-search.sh --json --stage features \
#     --term IsDownloadable --term GetTicketInfo
#   bash .ai/scripts/docs-search.sh --json --stage other-docs \
#     --term IsDownloadable
#
# Bornes ajustables pour les tests et les appels spécialisés :
#   --max-docs 10 --max-matches 20 --max-chars 12000
#   --max-excerpt-chars 1000 --context-lines 2
#   Les bornes en « chars » comptent des caractères, quelle que soit la locale.
#
# Stages :
#   features    Corps des fiches sous AI_CONTEXT_FEATURES_DIR.
#   other-docs  Reste de AI_CONTEXT_DOCS_ROOT, puis racines complémentaires.
#
# Codes retour : 0 résultats, 1 recherche complète vide, 2 erreur fatale,
# 3 recherche partielle (racine/config invalide ou sortie tronquée).

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

if ! command -v jq >/dev/null 2>&1; then
  echo "❌ Dépendance manquante : jq" >&2
  exit 2
fi

json=0
stage=""
engine="auto"
max_docs=10
max_matches=20
max_chars=12000
max_excerpt_chars=1000
context_lines=2
terms=()

usage() {
  # Tout le bloc de commentaires d'en-tête, jusqu'à la première ligne hors commentaire.
  awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json=1; shift ;;
    --stage) stage="${2:?--stage requiert features ou other-docs}"; shift 2 ;;
    --stage=*) stage="${1#--stage=}"; shift ;;
    --term) terms+=("${2:?--term requiert une valeur}"); shift 2 ;;
    --term=*) terms+=("${1#--term=}"); shift ;;
    --engine) engine="${2:?--engine requiert auto, rg ou grep}"; shift 2 ;;
    --engine=*) engine="${1#--engine=}"; shift ;;
    --max-docs) max_docs="${2:?--max-docs requiert un entier}"; shift 2 ;;
    --max-docs=*) max_docs="${1#--max-docs=}"; shift ;;
    --max-matches) max_matches="${2:?--max-matches requiert un entier}"; shift 2 ;;
    --max-matches=*) max_matches="${1#--max-matches=}"; shift ;;
    --max-chars) max_chars="${2:?--max-chars requiert un entier}"; shift 2 ;;
    --max-chars=*) max_chars="${1#--max-chars=}"; shift ;;
    --max-excerpt-chars) max_excerpt_chars="${2:?--max-excerpt-chars requiert un entier}"; shift 2 ;;
    --max-excerpt-chars=*) max_excerpt_chars="${1#--max-excerpt-chars=}"; shift ;;
    --context-lines) context_lines="${2:?--context-lines requiert un entier}"; shift 2 ;;
    --context-lines=*) context_lines="${1#--context-lines=}"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Argument inconnu : $1" >&2; usage >&2; exit 2 ;;
  esac
done

case "$stage" in
  features|other-docs) ;;
  *) echo "--stage attend features ou other-docs" >&2; exit 2 ;;
esac
case "$engine" in
  auto|rg|grep) ;;
  *) echo "--engine attend auto, rg ou grep" >&2; exit 2 ;;
esac
for value in "$max_docs" "$max_matches" "$max_chars" "$max_excerpt_chars" "$context_lines"; do
  [[ "$value" =~ ^[0-9]+$ ]] || { echo "Les bornes attendent des entiers positifs" >&2; exit 2; }
done
[[ "$max_docs" -gt 0 && "$max_matches" -gt 0 && "$max_chars" -gt 0 && "$max_excerpt_chars" -gt 0 ]] \
  || { echo "Les bornes doivent être strictement positives" >&2; exit 2; }
[[ "${#terms[@]}" -gt 0 ]] || { echo "Au moins un --term est requis" >&2; exit 2; }
for term in "${terms[@]}"; do
  [[ -n "$term" && "$term" != *$'\n'* && "$term" != *$'\t'* ]] \
    || { echo "Chaque --term doit être une chaîne non vide sur une ligne" >&2; exit 2; }
done

if [[ "$engine" == "auto" ]]; then
  if command -v rg >/dev/null 2>&1; then engine="rg"; else engine="grep"; fi
elif [[ "$engine" == "rg" ]]; then
  command -v rg >/dev/null 2>&1 || { echo "❌ Moteur rg demandé mais introuvable" >&2; exit 2; }
else
  command -v grep >/dev/null 2>&1 || { echo "❌ Moteur grep demandé mais introuvable" >&2; exit 2; }
fi

repo_root="$(cd "$script_dir/../.." && pwd -P)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-docs-search.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

# Les racines héritées de _lib.sh peuvent porter un préfixe `./`, un slash final
# ou un double slash (`./docs/` + `/features`). Les chemins relatifs issus de
# `find` n'en ont jamais : l'exclusion des fiches au second étage et le saut du
# frontmatter comparent donc des formes normalisées.
normalize_rel_dir() {
  local p="$1"
  while [[ "$p" == *//* ]]; do p="${p%%//*}/${p#*//}"; done
  while [[ "$p" == ./* ]]; do p="${p#./}"; done
  while [[ "$p" == */ ]]; do p="${p%/}"; done
  printf '%s\n' "$p"
}
docs_root_rel="$(normalize_rel_dir "$AI_CONTEXT_DOCS_ROOT")"
features_dir_rel="$(normalize_rel_dir "$AI_CONTEXT_FEATURES_DIR")"

issues_file="$tmp/issues.ndjson"
raw_file="$tmp/raw.tsv"
matches_file="$tmp/matches.ndjson"
: > "$issues_file"
: > "$raw_file"
: > "$matches_file"

add_issue() {
  local kind="$1" message="$2" path="${3:-}"
  jq -cn --arg kind "$kind" --arg message "$message" --arg path "$path" \
    '{kind:$kind,message:$message} + (if $path == "" then {} else {path:$path} end)' \
    >> "$issues_file"
}

# Longueur et préfixe en points de code. `${#…}` et `${…:0:n}` comptent des
# octets quand la locale du shell n'est pas UTF-8 (hooks d'agents, CI) : la
# coupe tranchait un caractère accentué et le budget variait selon l'environnement.
char_length() {
  printf '%s' "$1" | jq -Rs 'length'
}

char_prefix() {
  printf '%s' "$1" | jq -Rrs --argjson n "$2" '.[:$n]'
}

# Lit uniquement context.retrieval.additional_roots. Sans yq, le fallback
# accepte la forme block-style et `[]`; toute autre forme ciblée est invalide.
# Sortie JSON : {state:"absent|valid|invalid", values:[], message:"..."}.
read_additional_roots() {
  local config_file="$1" raw rc parsed state values
  if [[ ! -f "$config_file" ]]; then
    jq -cn '{state:"absent",values:[]}'
    return 0
  fi

  if command -v yq >/dev/null 2>&1; then
    set +e
    raw=$(yq -o=json -I=0 '.context.retrieval.additional_roots' "$config_file" 2>"$tmp/yq.err")
    rc=$?
    set -e
    if [[ "$rc" -ne 0 ]]; then
      jq -cn --arg message "YAML illisible : $(head -1 "$tmp/yq.err")" \
        '{state:"invalid",values:[],message:$message}'
    elif [[ "$raw" == "null" || -z "$raw" ]]; then
      jq -cn '{state:"absent",values:[]}'
    elif printf '%s' "$raw" | jq -e 'type == "array" and all(.[]; type == "string" and length > 0)' >/dev/null 2>&1; then
      printf '%s' "$raw" | jq -c '{state:"valid",values:.}'
    else
      jq -cn '{state:"invalid",values:[],message:"context.retrieval.additional_roots doit être une liste de chaînes non vides"}'
    fi
    return 0
  fi

  parsed=$(awk '
    function trim(s) {
      sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s
    }
    function unquote(s, first, last) {
      s=trim(s); first=substr(s,1,1); last=substr(s,length(s),1)
      if ((first == "\"" && last == "\"") || (first == "\047" && last == "\047")) {
        s=substr(s,2,length(s)-2)
      }
      return s
    }
    BEGIN { in_context=0; in_retrieval=0; in_list=0; found=0; invalid=0; count=0 }
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    /^context:[[:space:]]*$/ { in_context=1; in_retrieval=0; in_list=0; next }
    /^[^[:space:]]/ {
      if ($0 ~ /^context[[:space:]]*:/ && $0 !~ /^context:[[:space:]]*$/) invalid=1
      in_context=0; in_retrieval=0; in_list=0
    }
    in_context && /^  retrieval:[[:space:]]*$/ { in_retrieval=1; in_list=0; next }
    in_context && /^  [^[:space:]]/ {
      if ($0 ~ /^  retrieval[[:space:]]*:/ && $0 !~ /^  retrieval:[[:space:]]*$/) invalid=1
      in_retrieval=0; in_list=0
    }
    in_retrieval && /^    additional_roots:[[:space:]]*/ {
      if (found) { invalid=1; next }
      found=1
      line=$0; sub(/^    additional_roots:[[:space:]]*/, "", line); line=trim(line)
      if (line == "[]") { in_list=0; next }
      if (line == "") { in_list=1; next }
      invalid=1; in_list=0; next
    }
    in_list && /^      -[[:space:]]*/ {
      line=$0; sub(/^      -[[:space:]]*/, "", line); line=unquote(line)
      if (line == "" || line == "null" || line ~ /^\[/ || line ~ /^\{/) invalid=1
      else values[++count]=line
      next
    }
    in_list && /^    [^[:space:]]/ { in_list=0 }
    /additional_roots[[:space:]]*:/ && !found { invalid=1 }
    END {
      if (invalid) print "invalid"
      else if (!found) print "absent"
      else {
        print "valid"
        for (i=1; i<=count; i++) print values[i]
      }
    }
  ' "$config_file")

  state=$(printf '%s\n' "$parsed" | sed -n '1p')
  if [[ "$state" == "valid" ]]; then
    values=$(printf '%s\n' "$parsed" | sed -n '2,$p' | jq -Rsc 'split("\n") | map(select(length > 0))')
    jq -cn --argjson values "$values" '{state:"valid",values:$values}'
  elif [[ "$state" == "absent" ]]; then
    jq -cn '{state:"absent",values:[]}'
  else
    jq -cn '{state:"invalid",values:[],message:"forme YAML non supportée sans yq pour context.retrieval.additional_roots"}'
  fi
}

additional_roots='[]'
config_source="default"
if [[ "$stage" == "other-docs" ]]; then
  project_config="$repo_root/.ai/project/config.yml"
  generic_config="$repo_root/.ai/config.yml"
  project_result=$(read_additional_roots "$project_config")
  project_state=$(printf '%s' "$project_result" | jq -r '.state')
  if [[ "$project_state" == "valid" ]]; then
    additional_roots=$(printf '%s' "$project_result" | jq -c '.values')
    config_source=".ai/project/config.yml"
  elif [[ "$project_state" == "invalid" ]]; then
    config_source=".ai/project/config.yml"
    add_issue "config" "$(printf '%s' "$project_result" | jq -r '.message')" ".ai/project/config.yml"
  else
    generic_result=$(read_additional_roots "$generic_config")
    generic_state=$(printf '%s' "$generic_result" | jq -r '.state')
    if [[ "$generic_state" == "valid" ]]; then
      additional_roots=$(printf '%s' "$generic_result" | jq -c '.values')
      config_source=".ai/config.yml"
    elif [[ "$generic_state" == "invalid" ]]; then
      config_source=".ai/config.yml"
      add_issue "config" "$(printf '%s' "$generic_result" | jq -r '.message')" ".ai/config.yml"
    fi
  fi
fi

root_paths=()
root_kinds=()
root_statuses=()
root_physical=()

register_root() {
  local input="$1" kind="$2" path physical i duplicate=0
  path="${input#./}"
  while [[ "$path" == */ ]]; do path="${path%/}"; done

  if [[ -z "$path" || "$path" == "." ]] || ! is_path_within_repo "$path"; then
    root_paths+=("$input"); root_kinds+=("$kind"); root_statuses+=("rejected"); root_physical+=("")
    add_issue "root" "racine refusée : chemin non borné ou hors dépôt" "$input"
    return 0
  fi
  case "$path" in
    *'*'*|*'?'*|*'['*)
      root_paths+=("$path"); root_kinds+=("$kind"); root_statuses+=("rejected"); root_physical+=("")
      add_issue "root" "racine refusée : les globs ne sont pas acceptés" "$path"
      return 0
      ;;
  esac
  if [[ ! -e "$repo_root/$path" ]]; then
    root_paths+=("$path"); root_kinds+=("$kind"); root_statuses+=("missing"); root_physical+=("")
    add_issue "root" "racine configurée absente" "$path"
    return 0
  fi
  if [[ ! -d "$repo_root/$path" || -L "$repo_root/$path" ]]; then
    root_paths+=("$path"); root_kinds+=("$kind"); root_statuses+=("rejected"); root_physical+=("")
    add_issue "root" "racine refusée : dossier réel attendu, lien symbolique interdit" "$path"
    return 0
  fi
  physical=$(cd "$repo_root/$path" 2>/dev/null && pwd -P) || physical=""
  case "$physical" in
    "$repo_root"/*) ;;
    *)
      root_paths+=("$path"); root_kinds+=("$kind"); root_statuses+=("rejected"); root_physical+=("")
      add_issue "root" "racine refusée : résolution physique hors dépôt" "$path"
      return 0
      ;;
  esac
  for ((i=0; i<${#root_physical[@]}; i++)); do
    if [[ -n "${root_physical[$i]}" && "${root_physical[$i]}" == "$physical" ]]; then
      duplicate=1
      break
    fi
  done
  if [[ "$duplicate" -eq 1 ]]; then
    root_paths+=("$path"); root_kinds+=("$kind"); root_statuses+=("duplicate"); root_physical+=("$physical")
    return 0
  fi
  root_paths+=("$path"); root_kinds+=("$kind"); root_statuses+=("pending"); root_physical+=("$physical")
}

if [[ "$stage" == "features" ]]; then
  register_root "$features_dir_rel" "features"
else
  register_root "$docs_root_rel" "docs"
  while IFS= read -r root; do
    [[ -n "$root" ]] && register_root "$root" "additional"
  done < <(printf '%s' "$additional_roots" | jq -r '.[]')
fi

pattern_args=()
for term in "${terms[@]}"; do pattern_args+=("-e" "$term"); done

searched_count=0
for ((root_index=0; root_index<${#root_paths[@]}; root_index++)); do
  [[ "${root_statuses[$root_index]}" == "pending" ]] || continue
  searched_count=$((searched_count + 1))
  physical="${root_physical[$root_index]}"
  file_list="$tmp/files.$root_index"
  find_err="$tmp/find.$root_index.err"
  set +e
  find -P "$physical" -type f \( -name '*.md' -o -name '*.mdx' \) -print > "$file_list" 2> "$find_err"
  find_rc=$?
  set -e
  if [[ "$find_rc" -ne 0 ]]; then
    root_statuses[$root_index]="partial"
    add_issue "search" "parcours incomplet : $(head -1 "$find_err")" "${root_paths[$root_index]}"
  else
    root_statuses[$root_index]="searched"
  fi

  LC_ALL=C sort "$file_list" | while IFS= read -r file; do
    rel="${file#"$repo_root"/}"
    if [[ "$stage" == "other-docs" ]]; then
      case "$rel" in "$features_dir_rel"/*) continue ;; esac
    fi
    body_start=1
    if [[ "$stage" == "features" ]] \
       && is_canonical_feature_doc "$rel" "$features_dir_rel" \
       && [[ "$(sed -n '1p' "$file" 2>/dev/null)" == "---" ]]; then
      frontmatter_end=$(awk 'NR > 1 && $0 == "---" { print NR; exit }' "$file" 2>/dev/null || true)
      if [[ "$frontmatter_end" =~ ^[0-9]+$ ]]; then
        body_start=$((frontmatter_end + 1))
      fi
    fi
    line_file="$tmp/lines.$root_index"
    set +e
    if [[ "$engine" == "rg" ]]; then
      rg --no-filename --color never -n -i -F "${pattern_args[@]}" -- "$file" > "$line_file" 2> "$tmp/search.err"
    else
      grep -n -i -F "${pattern_args[@]}" -- "$file" > "$line_file" 2> "$tmp/search.err"
    fi
    search_rc=$?
    set -e
    if [[ "$search_rc" -gt 1 ]]; then
      printf '%s\n' "$rel" >> "$tmp/search-errors.$root_index"
      continue
    fi
    while IFS= read -r hit; do
      [[ -n "$hit" ]] || continue
      line_no="${hit%%:*}"
      [[ "$line_no" -ge "$body_start" ]] || continue
      line_text="${hit#*:}"
      line_text="${line_text//$'\t'/ }"
      printf '%s\t%s\t%s\t%s\t%s\n' "$root_index" "$rel" "$line_no" "$body_start" "$line_text" >> "$raw_file"
    done < "$line_file"
  done
  if [[ -f "$tmp/search-errors.$root_index" ]]; then
    root_statuses[$root_index]="partial"
    add_issue "search" "lecture impossible pour au moins un document" "${root_paths[$root_index]}"
  fi
done

sorted_file="$tmp/sorted.tsv"
if [[ -s "$raw_file" ]]; then
  LC_ALL=C sort -t $'\t' -k1,1n -k2,2 -k3,3n "$raw_file" \
    | awk -F '\t' '!seen[$2 FS $3]++' > "$sorted_file"
else
  : > "$sorted_file"
fi

terms_json=$(printf '%s\n' "${terms[@]}" | jq -Rsc 'split("\n") | map(select(length > 0))')
seen_docs=$'\n'
doc_count=0
match_count=0
total_chars=0
truncated=false
stop_collecting=false
truncate_reasons='[]'

while IFS=$'\t' read -r root_index rel line_no body_start line_text; do
  [[ -n "$rel" ]] || continue
  if [[ "$match_count" -ge "$max_matches" ]]; then
    truncated=true
    truncate_reasons=$(printf '%s' "$truncate_reasons" | jq -c '. + ["max_matches"] | unique')
    break
  fi
  case "$seen_docs" in
    *$'\n'"$rel"$'\n'*) ;;
    *)
      if [[ "$doc_count" -ge "$max_docs" ]]; then
        truncated=true
        truncate_reasons=$(printf '%s' "$truncate_reasons" | jq -c '. + ["max_docs"] | unique')
        break
      fi
      seen_docs+="$rel"$'\n'
      doc_count=$((doc_count + 1))
      ;;
  esac

  start=$((line_no - context_lines)); [[ "$start" -lt 1 ]] && start=1
  [[ "$start" -lt "$body_start" ]] && start="$body_start"
  end=$((line_no + context_lines))
  set +e
  excerpt=$(sed -n "${start},${end}p" "$repo_root/$rel" 2>/dev/null)
  excerpt_rc=$?
  set -e
  if [[ "$excerpt_rc" -ne 0 ]]; then
    root_statuses[$root_index]="partial"
    add_issue "search" "document devenu illisible pendant l'extraction" "$rel"
    continue
  fi
  excerpt_len=$(char_length "$excerpt")
  excerpt_truncated=false
  if [[ "$excerpt_len" -gt "$max_excerpt_chars" ]]; then
    excerpt=$(char_prefix "$excerpt" "$max_excerpt_chars")
    excerpt_len=$(char_length "$excerpt")
    excerpt_truncated=true
    truncated=true
    truncate_reasons=$(printf '%s' "$truncate_reasons" | jq -c '. + ["max_excerpt_chars"] | unique')
  fi
  remaining=$((max_chars - total_chars))
  if [[ "$remaining" -le 0 ]]; then
    truncated=true
    truncate_reasons=$(printf '%s' "$truncate_reasons" | jq -c '. + ["max_chars"] | unique')
    break
  fi
  if [[ "$excerpt_len" -gt "$remaining" ]]; then
    excerpt=$(char_prefix "$excerpt" "$remaining")
    excerpt_len=$(char_length "$excerpt")
    excerpt_truncated=true
    truncated=true
    stop_collecting=true
    truncate_reasons=$(printf '%s' "$truncate_reasons" | jq -c '. + ["max_chars"] | unique')
  fi

  matched_terms="$tmp/matched-terms"
  : > "$matched_terms"
  for term in "${terms[@]}"; do
    if printf '%s\n' "$line_text" | grep -i -F -q -- "$term"; then
      printf '%s\n' "$term" >> "$matched_terms"
    fi
  done
  matched_terms_json=$(jq -Rsc 'split("\n") | map(select(length > 0))' "$matched_terms")
  jq -cn \
    --arg path "$rel" \
    --arg root "${root_paths[$root_index]}" \
    --arg root_kind "${root_kinds[$root_index]}" \
    --argjson line "$line_no" \
    --argjson excerpt_start "$start" \
    --argjson excerpt_end "$end" \
    --arg excerpt "$excerpt" \
    --argjson matched_terms "$matched_terms_json" \
    --argjson excerpt_truncated "$excerpt_truncated" \
    '{path:$path,line:$line,root:$root,root_kind:$root_kind,matched_terms:$matched_terms,
      excerpt:{start_line:$excerpt_start,end_line:$excerpt_end,text:$excerpt,truncated:$excerpt_truncated}}' \
    >> "$matches_file"
  match_count=$((match_count + 1))
  total_chars=$((total_chars + excerpt_len))
  [[ "$stop_collecting" == "true" ]] && break
done < "$sorted_file"

roots_file="$tmp/roots.ndjson"
: > "$roots_file"
for ((i=0; i<${#root_paths[@]}; i++)); do
  jq -cn --arg path "${root_paths[$i]}" --arg kind "${root_kinds[$i]}" --arg status "${root_statuses[$i]}" \
    '{path:$path,kind:$kind,status:$status}' >> "$roots_file"
done

matches_json=$(jq -sc '.' "$matches_file")
roots_json=$(jq -sc '.' "$roots_file")
issues_json=$(jq -sc '.' "$issues_file")
issue_count=$(printf '%s' "$issues_json" | jq 'length')

if [[ "$searched_count" -eq 0 ]]; then
  result_status="error"
  exit_code=2
elif [[ "$issue_count" -gt 0 || "$truncated" == "true" ]]; then
  result_status="partial"
  exit_code=3
elif [[ "$match_count" -gt 0 ]]; then
  result_status="matches"
  exit_code=0
else
  result_status="empty"
  exit_code=1
fi

result=$(jq -cn \
  --argjson schema_version "1" \
  --arg stage "$stage" \
  --arg status "$result_status" \
  --arg engine "$engine" \
  --arg config_source "$config_source" \
  --argjson query_terms "$terms_json" \
  --argjson searched_roots "$roots_json" \
  --argjson matches "$matches_json" \
  --argjson issues "$issues_json" \
  --argjson truncated "$truncated" \
  --argjson truncate_reasons "$truncate_reasons" \
  --argjson max_docs "$max_docs" \
  --argjson max_matches "$max_matches" \
  --argjson max_chars "$max_chars" \
  --argjson max_excerpt_chars "$max_excerpt_chars" \
  --argjson context_lines "$context_lines" \
  '{schema_version:$schema_version,stage:$stage,status:$status,engine:$engine,
    config_source:$config_source,query_terms:$query_terms,searched_roots:$searched_roots,
    matches:$matches,issues:$issues,truncated:$truncated,truncate_reasons:$truncate_reasons,
    limits:{max_docs:$max_docs,max_matches:$max_matches,max_chars:$max_chars,
      max_excerpt_chars:$max_excerpt_chars,context_lines:$context_lines}}')

if [[ "$json" -eq 1 ]]; then
  printf '%s\n' "$result"
else
  printf 'Recherche documentaire : %s (%s)\n' "$result_status" "$stage"
  printf '%s' "$matches_json" | jq -r '.[] | "  • " + .path + ":" + (.line|tostring) + " — " + (.matched_terms|join(", "))'
  if [[ "$issue_count" -gt 0 ]]; then
    printf '%s' "$issues_json" | jq -r '.[] | "  ⚠ " + .message + (if .path then " (" + .path + ")" else "" end)' >&2
  fi
  [[ "$truncated" == "true" ]] && echo "  ⚠ Résultats tronqués : $(printf '%s' "$truncate_reasons" | jq -r 'join(", ")')" >&2
fi

exit "$exit_code"
