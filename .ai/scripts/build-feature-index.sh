#!/bin/bash
# build-feature-index.sh — Compile le maillage features en JSON (ai_context).
#
# Scanne .docs/features/*/*.md et extrait pour chaque feature :
#   id, scope, status, touches[], touches_shared[], depends_on[], product{}, external_refs{}, path (relatif au repo).
#
# Parsing YAML :
#   - si `yq` (v4) est disponible → parsing propre du frontmatter
#   - sinon → fallback awk/sed (même logique que check-features.sh)
#
# Usage :
#   build-feature-index.sh           # écrit le JSON sur stdout
#   build-feature-index.sh --write   # écrit dans .ai/.feature-index.json (atomique, lock)
#
# Debug : AI_CONTEXT_DEBUG=1 bash build-feature-index.sh --write

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq

repo_root="$(cd "$script_dir/../.." && pwd)"
features_dir="$repo_root/$AI_CONTEXT_FEATURES_DIR"
index_file="$repo_root/.ai/.feature-index.json"
checked_file="$repo_root/.ai/.feature-index.checked"

write=0
[[ "${1:-}" == "--write" ]] && write=1

# ─── Détection yq v4 ───
has_yq=0
if yq_v4; then has_yq=1; fi
log_debug "yq v4 disponible : $has_yq"

# Projection yq du frontmatter : la même chaîne sert au traitement par fiche et à la
# lecture groupée, pour que les deux chemins lisent exactement les mêmes champs.
yq_projection='{
      "id": (.id // ""),
      "scope": (.scope // ""),
      "title": (.title // ""),
      "status": (.status // ""),
      "type": (.type // ""),
      "accuracy": (.accuracy // ""),
      "phase": (.progress.phase // ""),
      "step": (.progress.step // ""),
      "resume_hint": (.progress.resume_hint // ""),
      "updated": (.progress.updated // ""),
      "touches": (.touches // []),
      "touches_shared": (.touches_shared // []),
      "depends_on": (.depends_on // []),
      "keywords": (.keywords // []),
      "capabilities": (.capabilities // []),
      "product": (.product // {}),
      "external_refs": (.external_refs // {}),
      "blockers": (.progress.blockers // [])
    }'

# Extrait le frontmatter YAML (entre la 1ère et la 2ème ligne ---)
extract_frontmatter() {
  awk '/^---$/{c++; next} c==1' "$1"
}

extract_list_awk_raw() {
  local file="$1" key="$2"
  # Borné au 1er bloc frontmatter (---...---) : ne lit JAMAIS le corps markdown
  # (sinon un `key:` dans le body injecte de fausses valeurs). Gère block-style
  # (- item) ET flow-style (key: [a, b]).
  # Limite connue (fallback sans yq) : en flow-style, une virgule ou un « ] » placé
  # entre quotes coupe la valeur.
  awk -v k="^${key}:" '
    /^---$/ { fence++; next }
    fence != 1 { next }
    $0 ~ k {
      if ($0 ~ /\[.*\]/) {
        line=$0; sub(/^[^[]*\[/, "", line); sub(/\].*/, "", line)
        n=split(line, arr, ",")
        for (i=1; i<=n; i++) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[i]); if (arr[i] != "") print "- " arr[i] }
        flag=0; next
      }
      flag=1; next
    }
    flag && /^  *-/ {print; next}
    flag && /^[^[:space:]]/ {flag=0}
  ' "$file" \
    | sed -E 's/^[[:space:]]*-[[:space:]]*//' \
    | grep -vE '^$|^\[\]$' || true
}

extract_list_awk() {
  # Valeurs techniques (touches/touches_shared/depends_on). Un chemin peut contenir
  # des quotes, par exemple une condition Jinja dans un nom de dossier : seules les
  # quotes englobantes sont retirées.
  extract_list_awk_raw "$@" | _sanitize_text_value_awk | grep -v '^$' || true
}

_sanitize_text_value_awk() {
  # Assainit une valeur de texte libre (title, keywords) issue du fallback awk.
  # Contrairement à extract_scalar_awk/extract_list_awk, ne supprime PAS les
  # quotes internes : « Conditions d'exposition » doit garder son apostrophe,
  # sinon la recherche par intention perd le mot. Retire uniquement les quotes
  # ENGLOBANTES ; le strip de commentaire inline (conforme YAML : espace + #)
  # ne s'applique qu'aux valeurs non quotées.
  # \047 = apostrophe, pour garder le script awk sans quote littérale.
  # Limite connue, alignée sur le reste du fallback : une valeur non quotée
  # contenant " #" est tronquée à cet endroit.
  awk '{
    line=$0
    sub(/^[[:space:]]+/, "", line)
    sub(/[[:space:]]+$/, "", line)
    # Commentaire placé après une valeur quotée : la quote fermante fait foi.
    if (line ~ /^"[^"]*"[[:space:]]+#/) sub(/"[[:space:]]+#.*$/, "\"", line)
    else if (line ~ /^\047[^\047]*\047[[:space:]]+#/) sub(/\047[[:space:]]+#.*$/, "\047", line)
    if (line ~ /^".*"$/) {
      line = substr(line, 2, length(line) - 2)
    } else if (line ~ /^\047.*\047$/) {
      line = substr(line, 2, length(line) - 2)
      gsub(/\047\047/, "\047", line)
    } else {
      sub(/[[:space:]]+#.*$/, "", line)
      sub(/[[:space:]]+$/, "", line)
    }
    print line
  }'
}

extract_text_scalar_awk() {
  local file="$1" key="$2"
  awk -v k="^${key}:" '
    /^---$/ { fence++; next }
    fence == 1 && $0 ~ k { sub(k, ""); print; exit }
    fence >= 2 { exit }
  ' "$file" | _sanitize_text_value_awk
}

extract_text_list_awk() {
  local file="$1" key="$2"
  extract_list_awk_raw "$file" "$key" | _sanitize_text_value_awk | grep -v '^$' || true
}

extract_scalar_awk() {
  local file="$1" key="$2"
  # Borné au 1er bloc frontmatter (---...---) : ne lit JAMAIS le corps markdown.
  # Même limite connue que extract_list_awk sur le strip de commentaire inline
  # (non quote-aware) ; sans risque ici, id/scope/status/type sont validés par
  # regex kebab-case/énum fermée après extraction (aucun `#` légitime possible).
  awk -v k="^${key}:" '
    /^---$/ { fence++; next }
    fence == 1 && $0 ~ k { sub(k, ""); print; exit }
    fence >= 2 { exit }
  ' "$file" \
    | sed -E 's/^[[:space:]]*//; s/[[:space:]]+#.*$//; s/["'"'"']//g; s/[[:space:]]+$//'
}

extract_product_portfolio_scalar_awk() {
  local file="$1" key="$2"
  awk -v key="$key" '
    /^---$/ { fence++; next }
    fence == 2 { exit }
    fence != 1 { next }
    /^product:[[:space:]]*$/ { in_product=1; next }
    in_product && /^[^[:space:]]/ { in_product=0; in_portfolio=0 }
    in_product && /^  portfolio:[[:space:]]*$/ { in_portfolio=1; next }
    in_portfolio && /^  [A-Za-z0-9_.-]+:/ { in_portfolio=0 }
    in_portfolio && $0 ~ ("^    " key ":[[:space:]]*") {
      line=$0
      sub("^    " key ":[[:space:]]*", "", line)
      print line
      exit
    }
  ' "$file" | sed -E 's/^[[:space:]]*//; s/^"//; s/"$//; s/^'\''//; s/'\''$//; s/[[:space:]]+$//'
}

feature_to_json() {
  local file="$1"
  local rel="${file#"$repo_root/"}"
  # Expansions de paramètres plutôt que basename/dirname : deux programmes de moins par fiche.
  local folder_scope="${file%/*}"
  folder_scope="${folder_scope##*/}"

  local id scope status type touches_json touches_shared_json deps_json external_refs_json
  local title="" keywords_json="[]" capabilities_json="[]"
  local phase="" step="" blockers_json="[]" resume_hint="" updated="" accuracy=""
  local product_json="{}"
  external_refs_json="{}"

  if [[ $has_yq -eq 1 ]]; then
    local fm
    fm=$(extract_frontmatter "$file")
    # Un seul yq (validation + les 17 champs en un objet combiné) au lieu de
    # 16 forks séparés par fiche — mesuré : 1024 forks yq / 69 fiches, ~5s de
    # build (pilotage P11). L'échec de ce yq unique couvre aussi la validation
    # YAML : une fiche malformée est ignorée (warn + return 1) plutôt que de
    # faire planter tout l'index — et en cascade tous les hooks qui l'appellent.
    local combined
    if ! combined=$(printf '%s' "$fm" | yq -o=json -I=0 "$yq_projection" 2>/dev/null); then
      echo "⚠️  build-feature-index : frontmatter YAML illisible, fiche ignorée : $rel" >&2
      return 1
    fi
    # Un seul jq lit les 9 scalaires et projette keywords validé/normalisé (accuracy, ajouté plus tard, est lu en dernier).
    # Découpage par Record Separator (0x1e), non-blanc : contrairement à
    # `IFS=$'\t'`, Bash ne collapse pas deux séparateurs consécutifs, donc les
    # champs vides restent en place. `read -d` préserve aussi un saut de ligne
    # éventuel dans un titre. Le séparateur est généré au runtime pour ne pas
    # embarquer de caractère de contrôle littéral dans le fichier source.
    # Volontairement pas de découpage par tabulation `@tsv` :
    # bash `read` avec `IFS=$'\t'` COLLAPSE les tabulations consécutives même
    # sur un champ vide isolé (bug réel rencontré ici, tab reste classé
    # IFS-whitespace même seul dans IFS) — un `step` vide décalait tous les
    # champs suivants.
    local _lineno=0 _line _field_sep keywords_projection=""
    _field_sep=$(printf '\036')
    while IFS= read -r -d "$_field_sep" _line; do
      case "$_lineno" in
        0) id="$_line" ;;
        1) scope="$_line" ;;
        2) status="$_line" ;;
        3) type="$_line" ;;
        4) phase="$_line" ;;
        5) step="$_line" ;;
        6) resume_hint="$_line" ;;
        7) updated="$_line" ;;
        8) title="$_line" ;;
        9) keywords_projection="$_line" ;;
        10) capabilities_json="$_line" ;;
        11) touches_json="$_line" ;;
        12) touches_shared_json="$_line" ;;
        13) deps_json="$_line" ;;
        14) product_json="$_line" ;;
        15) external_refs_json="$_line" ;;
        16) blockers_json="$_line" ;;
        17) accuracy="$_line" ;;
      esac
      _lineno=$((_lineno + 1))
    done < <(printf '%s' "$combined" | jq -jr '
      .id, "\u001e", .scope, "\u001e", .status, "\u001e", .type, "\u001e",
      .phase, "\u001e", .step, "\u001e", .resume_hint, "\u001e",
      .updated, "\u001e", .title, "\u001e",
      (if ((.keywords | type) == "array"
           and all(.keywords[]; if type == "string" then length > 0 else false end))
       then "1" + (.keywords | tojson)
       else "0" + ((
         if (.keywords | type) == "array"
         then [ .keywords[] | select(type == "string") | select(length > 0) ]
         else []
         end
       ) | tojson)
       end), "\u001e",
      (.capabilities | tojson), "\u001e", (.touches | tojson), "\u001e",
      (.touches_shared | tojson), "\u001e", (.depends_on | tojson), "\u001e",
      (.product | tojson), "\u001e", (.external_refs | tojson), "\u001e",
      (.blockers | tojson), "\u001e",
      (.accuracy | if type == "string" then . else tostring end), "\u001e"
    ')
    # Les 7 blobs JSON sortent du même jq que les scalaires (un fork par
    # fiche au lieu de huit) et sont relus dans l'ordre ci-dessous.
    # Le premier caractère de keywords_projection porte la validité, le reste
    # le tableau JSON.
    if [[ "${keywords_projection:0:1}" != "1" ]]; then
      echo "⚠️  build-feature-index : keywords invalide (tableau de chaînes non vides attendu), normalisé : $rel" >&2
    fi
    keywords_json="${keywords_projection:1}"
  else
    id=$(extract_scalar_awk "$file" "id")
    scope=$(extract_scalar_awk "$file" "scope")
    title=$(extract_text_scalar_awk "$file" "title")
    status=$(extract_scalar_awk "$file" "status")
    type=$(extract_scalar_awk "$file" "type")
    accuracy=$(extract_scalar_awk "$file" "accuracy")
    touches_json=$(extract_list_awk "$file" "touches" | jq -R . | jq -s .)
    touches_shared_json=$(extract_list_awk "$file" "touches_shared" | jq -R . | jq -s .)
    deps_json=$(extract_list_awk "$file" "depends_on" | jq -R . | jq -s .)
    capabilities_json=$(extract_list_awk "$file" "capabilities" | jq -R . | jq -s .)
    keywords_inline=$(extract_text_scalar_awk "$file" "keywords")
    if [[ -n "$keywords_inline" && ! "$keywords_inline" =~ ^\[.*\]$ ]] \
      || printf '%s' "$keywords_inline" \
        | grep -E '(^|\[|,)[[:space:]]*(-?[0-9]+([.][0-9]+)?|true|false|null|~)[[:space:]]*(,|\])' >/dev/null; then
      echo "⚠️  build-feature-index : keywords invalide (tableau de chaînes non vides attendu), normalisé : $rel" >&2
    fi
    keywords_json=$(extract_text_list_awk "$file" "keywords" | jq -R . | jq -s .)
    # external_refs : clés à deux espaces. Une valeur scalaire reste une chaîne
    # (lecture historique) ; une liste, en bloc (« - x » sous une clé sans
    # valeur, à toute indentation) ou en ligne (« [x, y] »), devient un tableau
    # comme avec yq. Une clé sans valeur suivie d'un objet imbriqué reste
    # ignorée. Lignes émises : S clé valeur | L clé (liste ouverte) | I clé élément.
    external_refs_raw=$(awk '
      function clean(v) {
        sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+#.*$/, "", v); sub(/[[:space:]]+$/, "", v)
        sub(/^"/, "", v); sub(/"$/, "", v); sub(/^\047/, "", v); sub(/\047$/, "", v)
        gsub(/\t/, " ", v)
        return v
      }
      /^---$/{fence++; next}
      fence!=1{next}
      /^external_refs:/{flag=1; key=""; next}
      flag && /^[^[:space:]]/{flag=0}
      !flag{next}
      /^  [A-Za-z0-9_.-]+:/ {
        line=$0
        sub(/^[[:space:]]*/, "", line); sub(/[[:space:]]+$/, "", line)
        k=line; sub(/:.*/, "", k)
        val=line; sub(/^[^:]+:[[:space:]]*/, "", val)
        # Valeur réduite à un commentaire : vide pour YAML, une liste en bloc peut suivre.
        if (val ~ /^#/) val=""
        key=""
        flow=val; sub(/[[:space:]]+#.*$/, "", flow)
        if (flow ~ /^\[.*\]$/) {
          sub(/^\[/, "", flow); sub(/\]$/, "", flow)
          print "L\t" k
          n=split(flow, parts, ",")
          for (i = 1; i <= n; i++) { v = clean(parts[i]); if (v != "") print "I\t" k "\t" v }
          next
        }
        gsub(/^"|"$/, "", val)
        if (val != "") print "S\t" k "\t" val
        else key=k
        next
      }
      key != "" && /^[[:space:]]*-([[:space:]]|$)/ {
        v=$0; sub(/^[[:space:]]*-/, "", v); v=clean(v)
        if (!(key in opened)) { print "L\t" key; opened[key]=1 }
        if (v != "") print "I\t" key "\t" v
        next
      }
      key != "" && /^[[:space:]]*(#.*)?$/ {next}
      {key=""}
    ' "$file")
    if [[ -n "$external_refs_raw" ]]; then
      external_refs_json=$(printf '%s\n' "$external_refs_raw" | jq -Rn '
        reduce inputs as $line ({};
          ($line | split("\t")) as $p
          | if $p[0] == "S" and ($p|length) >= 3 then . + {($p[1]): $p[2]}
            elif $p[0] == "L" then . + {($p[1]): []}
            elif $p[0] == "I" and ($p|length) >= 3
              then .[$p[1]] = ((.[$p[1]] | if type == "array" then . else [] end) + [$p[2]])
            else . end
        )')
    fi
    product_type=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  type:/{sub(/^  type:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_initiative=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  initiative:/{sub(/^  initiative:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_contribution=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  contribution:/{sub(/^  contribution:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_evidence=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  evidence:/{sub(/^  evidence:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_bet=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  bet:/{sub(/^  bet:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_target_user=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  target_user:/{sub(/^  target_user:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_success_metric=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  success_metric:/{sub(/^  success_metric:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_leading_indicator=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  leading_indicator:/{sub(/^  leading_indicator:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_decision_state=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  decision_state:/{sub(/^  decision_state:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_next_decision_date=$(awk '/^---$/{fence++; next} fence!=1{next} /^product:/{flag=1; next} flag && /^  next_decision_date:/{sub(/^  next_decision_date:[[:space:]]*/, ""); print; exit} flag && /^[^[:space:]]/{flag=0}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    product_portfolio_appetite=$(extract_product_portfolio_scalar_awk "$file" "appetite")
    product_portfolio_confidence=$(extract_product_portfolio_scalar_awk "$file" "confidence")
    product_portfolio_expected_impact=$(extract_product_portfolio_scalar_awk "$file" "expected_impact")
    product_portfolio_urgency=$(extract_product_portfolio_scalar_awk "$file" "urgency")
    product_portfolio_strategic_fit=$(extract_product_portfolio_scalar_awk "$file" "strategic_fit")
    product_portfolio_json=$(jq -n \
      --arg appetite "$product_portfolio_appetite" \
      --arg confidence "$product_portfolio_confidence" \
      --arg expected_impact "$product_portfolio_expected_impact" \
      --arg urgency "$product_portfolio_urgency" \
      --arg strategic_fit "$product_portfolio_strategic_fit" \
      '{
        appetite: $appetite, confidence: $confidence, expected_impact: $expected_impact,
        urgency: $urgency, strategic_fit: $strategic_fit
      } | with_entries(select(.value != ""))')
    product_json=$(jq -n \
      --arg type "$product_type" \
      --arg initiative "$product_initiative" \
      --arg contribution "$product_contribution" \
      --arg evidence "$product_evidence" \
      --arg bet "$product_bet" \
      --arg target_user "$product_target_user" \
      --arg success_metric "$product_success_metric" \
      --arg leading_indicator "$product_leading_indicator" \
      --arg decision_state "$product_decision_state" \
      --arg next_decision_date "$product_next_decision_date" \
      --argjson portfolio "$product_portfolio_json" \
      '{
        type: $type, initiative: $initiative, contribution: $contribution, evidence: $evidence,
        bet: $bet, target_user: $target_user, success_metric: $success_metric,
        leading_indicator: $leading_indicator, decision_state: $decision_state,
        next_decision_date: $next_decision_date, portfolio: $portfolio
      } | with_entries(select(if (.value | type) == "object" then (.value | length) > 0 else .value != "" end))')
    # progress.* : parsing best-effort en fallback awk (yq recommandé pour précision)
    phase=$(awk '/^---$/{fence++; next} fence!=1{next} /^progress:/{flag=1; next} flag && /^  phase:/{sub(/^  phase:[[:space:]]*/, ""); print; exit}' "$file" | sed -E 's/["'"'"']//g; s/[[:space:]]+$//')
    step=$(awk '/^---$/{fence++; next} fence!=1{next} /^progress:/{flag=1; next} flag && /^  step:/{sub(/^  step:[[:space:]]*/, ""); print; exit}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    resume_hint=$(awk '/^---$/{fence++; next} fence!=1{next} /^progress:/{flag=1; next} flag && /^  resume_hint:/{sub(/^  resume_hint:[[:space:]]*/, ""); print; exit}' "$file" | sed -E 's/^"//; s/"$//; s/[[:space:]]+$//')
    updated=$(awk '/^---$/{fence++; next} fence!=1{next} /^progress:/{flag=1; next} flag && /^  updated:/{sub(/^  updated:[[:space:]]*/, ""); print; exit}' "$file" | sed -E 's/["'"'"']//g; s/[[:space:]]+$//')
    # progress.blockers : liste sous progress:, items indentés de 4 espaces
    blockers_raw=$(awk '
      /^---$/{fence++; next}
      fence!=1{next}
      /^progress:/{flag=1; next}
      flag && /^  blockers:/{bf=1; next}
      bf && /^    -/{print; next}
      bf && /^  [^ ]/{bf=0}
      flag && /^[^[:space:]]/{flag=0}
    ' "$file" | sed -E 's/^[[:space:]]*-[[:space:]]*//; s/^"//; s/"$//; s/[[:space:]]+$//' | awk 'NF')
    if [[ -n "$blockers_raw" ]]; then
      blockers_json=$(printf '%s\n' "$blockers_raw" | jq -R . | jq -s .)
    else
      blockers_json="[]"
    fi
  fi

  if [[ -z "$id" ]]; then
    id="${file##*/}"
    [[ "$id" == ".md" ]] || id="${id%.md}"
  fi
  [[ -z "$scope" ]] && scope="$folder_scope"
  [[ -z "$status" ]] && status="?"

  if [[ ! "$id" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    echo "⚠️  $rel : id='$id' invalide, fiche exclue de l'index" >&2
    return 0
  fi
  if [[ ! "$scope" =~ ^[a-z0-9][a-z0-9_-]*$ ]]; then
    echo "⚠️  $rel : scope='$scope' invalide, fiche exclue de l'index" >&2
    return 0
  fi

  if [[ "$status" != "?" ]] && ! is_valid_status "$status"; then
    echo "⚠️  $rel : status='$status' hors enum ($STATUS_ENUM)" >&2
  fi

  # Profil strict OKF : type par défaut 'feature' si la fiche ne le déclare pas
  # (lecture tolérante pendant la fenêtre de grâce vN ; ajout additif au contrat d'index).
  [[ -z "$type" ]] && type="feature"

  jq -n \
    --arg id "$id" \
    --arg scope "$scope" \
    --arg status "$status" \
    --arg type "$type" \
    --arg accuracy "$accuracy" \
    --arg title "$title" \
    --arg path "$rel" \
    --argjson touches "$touches_json" \
    --argjson touches_shared "$touches_shared_json" \
    --argjson depends_on "$deps_json" \
    --argjson keywords "$keywords_json" \
    --argjson capabilities "$capabilities_json" \
    --argjson product "$product_json" \
    --argjson external_refs "$external_refs_json" \
    --arg phase "$phase" \
    --arg step "$step" \
    --argjson blockers "$blockers_json" \
    --arg resume_hint "$resume_hint" \
    --arg updated "$updated" \
    '{
      id: $id, scope: $scope, title: $title, status: $status, type: $type,
      accuracy: $accuracy, path: $path,
      touches: $touches, touches_shared: $touches_shared, depends_on: $depends_on,
      keywords: $keywords, capabilities: $capabilities,
      product: $product, external_refs: $external_refs,
      progress: {
        phase: $phase, step: $step, blockers: $blockers,
        resume_hint: $resume_hint, updated: $updated
      }
    }'
}

# ─── Lecture groupée des fiches (yq présent) ───
# Le traitement par fiche lance environ six programmes par fiche (awk, yq, deux jq,
# basename, dirname) : 1,8 s pour 89 fiches, mesuré le 2026-11-22. La lecture
# groupée en lance un nombre fixe pour tout le mesh : un awk, un yq, deux jq.
# Contrat : features[] et messages d'avertissement identiques au traitement par
# fiche (feature_to_json), qui reste le repli :
#   - par fiche : frontmatter sans ligne de contenu ou illisible, frontmatter
#     que yq refuse (isolé en coupant le paquet, voir _aic_yq_batch_part),
#     plusieurs documents YAML, champ texte (id, scope, status, type, title,
#     progress.*) qui n'est pas une chaîne ou qui contient un séparateur 0x1e
#     ou 0x00 ;
#   - pour tout le mesh : échec de jq, ou de yq au-delà du budget de découpage ;
#     les avertissements déjà calculés sont alors jetés, jamais doublés.
# AI_CONTEXT_INDEX_BATCH=0 force le traitement par fiche (tests d'équivalence).
# Remplit batch_entries[] et batch_count ; code non nul = repli global.
batch_tmp=""
batch_entries=()
batch_count=0

# _aic_yq_batch_part <dossier> <expression> <fichier>… — ajoute à yq_out (variable
# de batch_feature_entries) la projection des fichiers. yq refuse tout l'appel dès
# qu'un fichier est illisible : le paquet est alors coupé en deux jusqu'à isoler
# ce fichier, qui reste sans document et part seul au traitement par fiche
# (étape 3), avec son avertissement habituel. Auparavant, une seule fiche au YAML
# invalide renvoyait tout le mesh au traitement par fiche (plus d'une heure sous
# Git Bash pour 527 fiches). Chaque appel refusé consomme une unité de
# yq_split_budget (variable de l'appelant) ; le refus qui le rend négatif (le
# 33e pour 32 : yq hors d'usage ou nombreuses fiches illisibles) donne le code 1,
# donc le repli global d'avant.
_aic_yq_batch_part() {
  local dir="$1" expr="$2" part half
  shift 2
  if part=$(cd "$dir" && yq -o=json -I=0 "$expr" "$@" 2>/dev/null); then
    yq_out+="$part"$'\n'
    return 0
  fi
  yq_split_budget=$((yq_split_budget - 1))
  [[ $yq_split_budget -ge 0 ]] || return 1
  [[ $# -gt 1 ]] || return 0
  half=$(( $# / 2 ))
  _aic_yq_batch_part "$dir" "$expr" "${@:1:half}" || return 1
  _aic_yq_batch_part "$dir" "$expr" "${@:half+1}"
}
batch_feature_entries() {
  local -a sorted=("$@")
  local n=${#sorted[@]} i f rel name folder skipped yq_out="" stage1 stage2
  local mark id scope status type kw entry k json sep
  local -a skip_flag=() yml_files=() dec_args=() fb_entry=() fb_set=() ok_entry=() ok_set=()
  sep=$(printf '\036')
  batch_entries=()
  batch_count=0
  batch_tmp=$(mktemp -d "${TMPDIR:-/tmp}/aic-feature-index.batch.XXXXXX") || return 1

  # 1. Frontmatters : même règle qu'extract_frontmatter (lignes entre le 1er et le
  #    2e `---`), retours ligne finaux retirés comme le fait $(...) dans
  #    feature_to_json. Sortie : indices des fiches renvoyées au traitement par fiche.
  skipped=$(printf '%s\n' "${sorted[@]}" | awk -v dir="$batch_tmp" '
    {
      f = $0; c = 0; buf = ""; content = 0
      while ((r = (getline line < f)) > 0) {
        # Après le 2e `---`, plus aucune ligne ne compte : inutile de lire le corps.
        if (line ~ /^---$/) { if (++c >= 2) break; continue }
        if (c == 1) { buf = buf line "\n"; if (line ~ /^[^#[:space:]]/) content = 1 }
      }
      close(f)
      if (r < 0 || !content) { print NR - 1; next }
      sub(/\n+$/, "", buf)
      out = dir "/" (NR - 1) ".yml"
      printf "%s", buf > out
      close(out)
    }') || return 1
  for i in $skipped; do skip_flag[i]=1; done
  for ((i = 0; i < n; i++)); do
    [[ -n "${skip_flag[i]:-}" ]] || yml_files+=("$i.yml")
  done

  # 2. yq, même projection que feature_to_json, chaque document marqué par son
  #    fichier et son rang dans le fichier. Noms courts lus depuis le dossier
  #    temporaire, par paquets bornés : sous Windows une ligne de commande est
  #    limitée à 32 Ko, que des chemins absolus dépassent dès quelques centaines
  #    de fiches (« Argument list too long », donc repli global auparavant). Un
  #    seul yq jusqu'à environ 1 400 fiches. AI_CONTEXT_INDEX_YQ_ARGS_BYTES
  #    (réglage de test) change la borne de 12 000 octets de noms par appel.
  if [[ ${#yml_files[@]} -gt 0 ]]; then
    local yq_expr yml chunk_len=0 yq_split_budget=32 chunk_max="${AI_CONTEXT_INDEX_YQ_ARGS_BYTES:-12000}"
    local -a yq_chunk=()
    [[ "$chunk_max" =~ ^[1-9][0-9]*$ ]] || chunk_max=12000
    yq_expr="(filename) as \$aic_f | (documentIndex) as \$aic_d | $yq_projection | . + {\"__aic_f\": \$aic_f, \"__aic_d\": \$aic_d}"
    for yml in "${yml_files[@]}"; do
      if [[ ${#yq_chunk[@]} -gt 0 && $((chunk_len + ${#yml} + 1)) -gt $chunk_max ]]; then
        _aic_yq_batch_part "$batch_tmp" "$yq_expr" "${yq_chunk[@]}" || return 1
        yq_chunk=()
        chunk_len=0
      fi
      yq_chunk+=("$yml")
      chunk_len=$((chunk_len + ${#yml} + 1))
    done
    _aic_yq_batch_part "$batch_tmp" "$yq_expr" "${yq_chunk[@]}" || return 1
  fi

  # 3. Un jq : pour chaque fiche, B + id, scope, status, type, validité de keywords,
  #    ou F (repli par fiche). Six champs terminés par 0x1e par fiche.
  stage1=$(printf '%s\n' "$yq_out" | jq -nj --argjson n "$n" '
    def key: .__aic_f | split("/") | last | rtrimstr(".yml");
    (reduce inputs as $x ({}; .[$x | key] += [$x])) as $by
    | range(0; $n) as $i
    | ($by[$i | tostring] // []) as $docs
    | if ($docs | length) == 1 and $docs[0].__aic_d == 0
         and ([$docs[0] | .id, .scope, .status, .type, .title, .phase, .step, .resume_hint, .updated]
              | all(type == "string" and (test("[\u001e\u0000]") | not)))
      then $docs[0]
        | "B", "\u001e", .id, "\u001e", .scope, "\u001e", .status, "\u001e", .type, "\u001e",
          (if ((.keywords | type) == "array"
               and all(.keywords[]; if type == "string" then length > 0 else false end))
           then "1" else "0" end), "\u001e"
      else "F\u001e\u001e\u001e\u001e\u001e\u001e"
      end
  ') || return 1

  # 4. Défauts, contrôles et avertissements : même code et même ordre que
  #    feature_to_json. Les avertissements sont gardés jusqu'au succès complet.
  : > "$batch_tmp/err"
  for ((i = 0; i < n; i++)); do
    IFS= read -r -d "$sep" mark || return 1
    IFS= read -r -d "$sep" id || return 1
    IFS= read -r -d "$sep" scope || return 1
    IFS= read -r -d "$sep" status || return 1
    IFS= read -r -d "$sep" type || return 1
    IFS= read -r -d "$sep" kw || return 1
    f="${sorted[i]}"
    if [[ "$mark" != "B" ]]; then
      if entry="$(feature_to_json "$f" 2>>"$batch_tmp/err")"; then
        fb_entry[i]="$entry"; fb_set[i]=1
        batch_count=$((batch_count + 1))
      fi
      continue
    fi
    rel="${f#"$repo_root/"}"
    if [[ "$kw" != "1" ]]; then
      echo "⚠️  build-feature-index : keywords invalide (tableau de chaînes non vides attendu), normalisé : $rel" >> "$batch_tmp/err"
    fi
    folder="${f%/*}"; folder="${folder##*/}"
    if [[ -z "$id" ]]; then
      name="${f##*/}"
      [[ "$name" == ".md" ]] || name="${name%.md}"
      id="$name"
    fi
    [[ -z "$scope" ]] && scope="$folder"
    [[ -z "$status" ]] && status="?"
    # Une fiche exclue compte comme dans le traitement par fiche (entrée vide).
    batch_count=$((batch_count + 1))
    if [[ ! "$id" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
      echo "⚠️  $rel : id='$id' invalide, fiche exclue de l'index" >> "$batch_tmp/err"
      continue
    fi
    if [[ ! "$scope" =~ ^[a-z0-9][a-z0-9_-]*$ ]]; then
      echo "⚠️  $rel : scope='$scope' invalide, fiche exclue de l'index" >> "$batch_tmp/err"
      continue
    fi
    if [[ "$status" != "?" ]] && ! is_valid_status "$status"; then
      echo "⚠️  $rel : status='$status' hors enum ($STATUS_ENUM)" >> "$batch_tmp/err"
    fi
    [[ -z "$type" ]] && type="feature"
    dec_args+=("$i" "$id" "$scope" "$status" "$type" "$rel")
  done <<< "$stage1"

  # 5. Un jq assemble les entrées retenues, champs et ordre des clés de feature_to_json.
  if [[ ${#dec_args[@]} -gt 0 ]]; then
    # Valeurs lues dans un fichier et non en arguments (même limite de 32 Ko
    # sous Windows). Séparateur 0x1e : absent des id et scope (validés) et des
    # status et type (écartés à l'étape 3) ; un chemin qui le contiendrait
    # renvoie au traitement par fiche.
    [[ "${dec_args[*]}" != *$'\036'* ]] || return 1
    printf '%s\036' "${dec_args[@]}" > "$batch_tmp/args" || return 1
    stage2=$(printf '%s\n' "$yq_out" | jq -nrc --rawfile aic_args "$batch_tmp/args" '
      def key: .__aic_f | split("/") | last | rtrimstr(".yml");
      (reduce inputs as $x ({}; .[$x | key] = $x)) as $by
      | ($aic_args | split("\u001e") | .[:-1]) as $a
      | range(0; $a | length; 6) as $k
      | $by[$a[$k]] as $d
      | $a[$k] + "\t" + ({
          id: $a[$k + 1], scope: $a[$k + 2], title: $d.title, status: $a[$k + 3],
          type: $a[$k + 4],
          accuracy: ($d.accuracy | if type == "string" then . else tostring end),
          path: $a[$k + 5],
          touches: $d.touches, touches_shared: $d.touches_shared, depends_on: $d.depends_on,
          keywords: ($d | if ((.keywords | type) == "array"
                              and all(.keywords[]; if type == "string" then length > 0 else false end))
                          then .keywords
                          elif (.keywords | type) == "array"
                          then [ .keywords[] | select(type == "string") | select(length > 0) ]
                          else [] end),
          capabilities: $d.capabilities,
          product: $d.product, external_refs: $d.external_refs,
          progress: {
            phase: $d.phase, step: $d.step, blockers: $d.blockers,
            resume_hint: $d.resume_hint, updated: $d.updated
          }
        } | tojson)
    ') || return 1
    while IFS=$'\t' read -r k json; do
      [[ -n "$k" ]] || continue
      ok_entry[k]="$json"; ok_set[k]=1
    done <<< "$stage2"
  fi

  for ((i = 0; i < n; i++)); do
    if [[ -n "${fb_set[i]:-}" ]]; then
      batch_entries+=("${fb_entry[i]}")
    elif [[ -n "${ok_set[i]:-}" ]]; then
      batch_entries+=("${ok_entry[i]}")
    fi
  done
  [[ -s "$batch_tmp/err" ]] && cat "$batch_tmp/err" >&2
  return 0
}

# Traitement par fiche, joué par parts (_aic_parallel_lines). Isolation par fiche : une fiche
# illisible est ignorée dans features[].
feature_entries_lines() {
  local file entry
  while IFS= read -r file; do
    if entry="$(feature_to_json "$file")"; then
      printf '%s\n' "$entry"
    fi
  done
  return 0
}

cleanup_batch_tmp() { [[ -n "${batch_tmp:-}" && -d "${batch_tmp:-}" ]] && rm -rf "$batch_tmp"; batch_tmp=""; return 0; }

# ─── Construction cohérente de l'index ───
# Un snapshot porte chemins + checksum POSIX de chaque fiche. Le scan n'est
# publié que si le même état est observé avant et après lecture ; sinon il est
# intégralement recommencé. Trois tentatives bornent un mesh continuellement
# modifié sans jamais publier un mélange silencieux.
# La liste triée est dressée dans le shell courant (snapshot_files) puis relue par
# mesh_snapshot, appelé dans $(...) : la même liste sert ensuite à la lecture des
# fiches, sans second parcours du mesh (un parcours coûte ~0,05 s sur 178 fiches).
snapshot_files=()
mesh_list_files() {
  local file_path found=()
  snapshot_files=()
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube
  # pendant que son propre processus enfant se termine perd son écriture
  # (« Interrupted system call »). Ici, celui qui écrit vers sort n'a pas d'enfant.
  while IFS= read -r -d '' file_path; do
    found+=("$file_path")
  done < <(find_feature_docs "$features_dir")
  [[ ${#found[@]} -gt 0 ]] || return 0
  while IFS= read -r file_path; do
    [[ -f "$file_path" ]] || return 1
    snapshot_files+=("$file_path")
  done < <(printf '%s\n' "${found[@]}" | LC_ALL=C sort)
}
mesh_snapshot() {
  [[ ${#snapshot_files[@]} -gt 0 ]] || return 0
  # Photographie partagée avec la fraîcheur (`feature_mesh_snapshot`, _lib.sh) :
  # l'empreinte inscrite dans l'index doit se recalculer à l'identique.
  feature_mesh_snapshot "$repo_root" "${snapshot_files[@]}"
}

max_attempts=3
attempt=1
stable=0
witness_tmp=""
entries_tmp=""
features_json="[]"
count=0

# Nettoyage du témoin sur sortie anormale (échec sous set -e, SIGTERM d'un hook Stop
# arrivé à son délai, Ctrl-C) : sans cela un `.feature-index.checked.XXXXXX` orphelin
# reste dans .ai/ et fait échouer check-dogfood-drift (extra-runtime). Après le `mv`
# final, witness_tmp est vidé : le trap ne touche jamais au témoin canonique.
cleanup_witness_tmp() { [[ -n "${witness_tmp:-}" && -f "${witness_tmp:-}" ]] && rm -f "$witness_tmp"; [[ -z "${entries_tmp:-}" ]] || rm -f "$entries_tmp"; _aic_parallel_stop; cleanup_batch_tmp; return 0; }
# Un gestionnaire de signal qui se contente de « retourner » laisse bash REPRENDRE le
# script après le signal : le build continuerait et publierait après que l'appelant
# le croit arrêté. Les signaux nettoient puis terminent avec leur statut conventionnel
# (128 + numéro) ; EXIT garde le seul nettoyage.
trap cleanup_witness_tmp EXIT
trap 'cleanup_witness_tmp; exit 130' INT
trap 'cleanup_witness_tmp; exit 143' TERM
trap 'cleanup_witness_tmp; exit 129' HUP

while [[ $attempt -le $max_attempts ]]; do
  if [[ $write -eq 1 ]]; then
    mkdir -p "$(dirname "$checked_file")"
    # Balayage des témoins orphelins laissés par un processus tué avant son trap
    # (SIGKILL) : un témoin vivant a quelques secondes, au-delà de 10 minutes c'est
    # un résidu. Le témoin canonique (sans suffixe) n'est jamais concerné.
    find "$(dirname "$checked_file")" -maxdepth 1 -name "$(basename "$checked_file").??????" -mmin +10 -delete 2>/dev/null || true
    witness_tmp=$(mktemp "${checked_file}.XXXXXX")
  else
    witness_tmp=$(mktemp "${TMPDIR:-/tmp}/aic-feature-index.checked.XXXXXX")
  fi

  before_state="__snapshot_error_before__"
  if mesh_list_files; then
    before_state="$(mesh_snapshot)" || before_state="__snapshot_error_before__"
  fi
  if [[ "$before_state" != __snapshot_error_* ]]; then
    printf '%s\n' "$before_state" \
      | awk 'index($0, "\t") { sub(/^[^\t]*\t/, ""); print }' \
      | jq -Rn '[inputs]' > "$witness_tmp"
  fi
  features_json="[]"
  count=0
  entries=()

  if [[ -d "$features_dir" ]]; then
    # Liste de la photographie « avant » : find -print0 (espaces et caractères
    # spéciaux), ordre contractuel stable `LC_ALL=C sort`. Si elle est incomplète
    # (fiche disparue), la tentative est de toute façon rejouée. Les retours ligne
    # dans les noms restent hors contrat, comme pour l'index historique.
    if [[ ${#snapshot_files[@]} -gt 0 ]]; then
      sorted_files=("${snapshot_files[@]}")
      if [[ $has_yq -eq 1 && "${AI_CONTEXT_INDEX_BATCH:-1}" != "0" ]] \
        && batch_feature_entries "${sorted_files[@]}"; then
        entries=()
        if [[ ${#batch_entries[@]} -gt 0 ]]; then
          entries=("${batch_entries[@]}")
        fi
        count=$batch_count
        log_debug "lecture groupée : $count fiche(s)"
      else
        [[ $has_yq -eq 1 && "${AI_CONTEXT_INDEX_BATCH:-1}" != "0" ]] \
          && log_debug "lecture groupée en échec : traitement par fiche"
        entries_tmp=$(mktemp "${TMPDIR:-/tmp}/aic-feature-index.entries.XXXXXX")
        _aic_parallel_lines 8 feature_entries_lines < <(printf '%s\n' "${sorted_files[@]}") > "$entries_tmp"
        if [[ "$_aic_parallel_rc" -ne 0 ]]; then
          echo "❌ build-feature-index : lecture des fiches interrompue ; aucun index publié" >&2
          exit 1
        fi
        features_json=$(jq -s . "$entries_tmp")
        count=$(jq length <<<"$features_json")
        rm -f "$entries_tmp"
        entries_tmp=""
      fi
      cleanup_batch_tmp
    fi

    if [[ ${#entries[@]} -gt 0 ]]; then
      features_json=$(printf '%s\n' "${entries[@]}" | jq -s .)
    fi
  fi

  # Synchronisation déterministe réservée au test de la fenêtre concurrente.
  if [[ $attempt -eq 1 && -n "${AI_CONTEXT_INDEX_BUILD_TEST_DELAY:-}" ]]; then
    sleep "$AI_CONTEXT_INDEX_BUILD_TEST_DELAY"
  fi
  after_state="__snapshot_error_after__"
  if mesh_list_files; then
    after_state="$(mesh_snapshot)" || after_state="__snapshot_error_after__"
  fi

  if [[ "$before_state" == "$after_state" && "$before_state" != __snapshot_error_* ]]; then
    stable=1
    break
  fi

  echo "⚠️  build-feature-index : mesh modifié pendant la construction, nouvelle tentative ($attempt/$max_attempts)" >&2
  rm -f "$witness_tmp"
  witness_tmp=""
  attempt=$((attempt + 1))
done

if [[ $stable -ne 1 ]]; then
  echo "❌ build-feature-index : mesh instable après $max_attempts tentatives ; aucun index publié" >&2
  exit 1
fi

generated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
# Empreinte du contenu des fiches de ce scan (photographie stable, identique
# avant et après lecture) : la fraîcheur la recalcule sur les fiches actuelles
# (feature_index_is_fresh). Ajout compatible : MINOR, sans bump.
mesh_digest="$(feature_mesh_snapshot_digest "$before_state")"
config_file="$repo_root/.ai/config.yml"
project_id="$(read_config 'project_id' "$(basename "$repo_root")" "$config_file")"

# schema_version: contrat stable du JSON émis (élément 5 du contrat public v1.0).
# Politique SemVer, dans les deux sens :
#   - breaking (renommer/supprimer un champ, changer la sémantique d'un type)
#     -> MAJOR côté template ET bump de schema_version ici ;
#   - ajout rétro-compatible d'un champ -> MINOR, SANS bump.
# Le snapshot de clés de tests/unit/test-build-feature-index-contract.sh applique
# cette politique : il échoue sur tout changement de clés pour forcer la décision,
# sans présumer laquelle des deux branches s'applique.
output=$(printf '%s\n' "$features_json" | jq \
  --arg schema_version "1" \
  --arg project_id "$project_id" \
  --arg generated_at "$generated_at" \
  --arg mesh_digest "$mesh_digest" \
  '{schema_version: $schema_version, project_id: $project_id, generated_at: $generated_at, mesh_digest: $mesh_digest, features: .}')

log_debug "features scannées : $count"

write_index() {
  mkdir -p "$(dirname "$index_file")"
  local needs_write=1
  if [[ -f "$index_file" ]]; then
    local existing_contract output_contract
    existing_contract=$(jq -S 'del(.generated_at)' "$index_file" 2>/dev/null || true)
    output_contract=$(printf '%s\n' "$output" | jq -S 'del(.generated_at)' 2>/dev/null || true)
    if [[ -n "$existing_contract" && "$existing_contract" == "$output_contract" ]]; then
      log_debug "index inchangé : $index_file"
      needs_write=0
    fi
  fi
  if [[ $needs_write -eq 1 ]]; then
    local tmp
    # Balayage des temporaires d'index orphelins (processus tué entre le mktemp
    # et le mv ; `with_index_lock` remplace nos traps pendant cette section).
    find "$(dirname "$index_file")" -maxdepth 1 -name "$(basename "$index_file").??????" \
      -type f -mmin +10 -delete 2>/dev/null || true
    tmp=$(mktemp "${index_file}.XXXXXX")
    printf '%s\n' "$output" > "$tmp"
    mv "$tmp" "$index_file"
    log_debug "index écrit : $index_file"
  fi
  # `witness_tmp` a été créé AVANT le snapshot stable : mv conserve son mtime.
  # Toute édition après cette capture restera donc plus récente au prochain tour.
  mv "$witness_tmp" "$checked_file"
  witness_tmp=""
}

if [[ $write -eq 1 ]]; then
  if with_index_lock write_index; then
    :
  else
    rc=$?
    rm -f "$witness_tmp"
    exit "$rc"
  fi
else
  printf '%s\n' "$output"
  rm -f "$witness_tmp"
fi
