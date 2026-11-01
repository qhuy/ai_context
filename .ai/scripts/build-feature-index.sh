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
if command -v yq >/dev/null 2>&1; then
  if yq --version 2>&1 | grep -qE 'v?4\.'; then
    has_yq=1
  fi
fi
log_debug "yq v4 disponible : $has_yq"

# Extrait le frontmatter YAML (entre la 1ère et la 2ème ligne ---)
extract_frontmatter() {
  awk '/^---$/{c++; next} c==1' "$1"
}

extract_list_awk_raw() {
  local file="$1" key="$2"
  # Borné au 1er bloc frontmatter (---...---) : ne lit JAMAIS le corps markdown
  # (sinon un `key:` dans le body injecte de fausses valeurs). Gère block-style
  # (- item) ET flow-style (key: [a, b]).
  # Limite connue (fallback sans yq) : le strip de commentaire inline ne respecte
  # pas les guillemets — une valeur comme "src/a #1.ts" serait tronquée à "src/a".
  # Accepté : ce parseur n'est utilisé que sans yq, et les valeurs réellement
  # consommées ici (touches/touches_shared/depends_on) ne contiennent pas de `#`
  # dans ce repo. Cf. tests/unit/test-build-feature-index-fallback-frontmatter.sh.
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
  # Variante historique : strip agressif des quotes, réservé aux valeurs
  # techniques (touches/touches_shared/depends_on) sans quote légitime.
  extract_list_awk_raw "$@" \
    | sed -E 's/[[:space:]]+#.*$//; s/["'"'"']//g; s/[[:space:]]+$//' \
    | grep -vE '^$' || true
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
    if (line ~ /^".*"$/) {
      line = substr(line, 2, length(line) - 2)
    } else if (line ~ /^\047.*\047$/) {
      line = substr(line, 2, length(line) - 2)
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
  local folder_scope
  folder_scope=$(basename "$(dirname "$file")")

  local id scope status type touches_json touches_shared_json deps_json external_refs_json
  local title="" keywords_json="[]" capabilities_json="[]"
  local phase="" step="" blockers_json="[]" resume_hint="" updated=""
  local product_json="{}"
  external_refs_json="{}"

  if [[ $has_yq -eq 1 ]]; then
    local fm
    fm=$(extract_frontmatter "$file")
    # Un seul yq (validation + les 16 champs en un objet combiné) au lieu de
    # 16 forks séparés par fiche — mesuré : 1024 forks yq / 69 fiches, ~5s de
    # build (pilotage P11). L'échec de ce yq unique couvre aussi la validation
    # YAML : une fiche malformée est ignorée (warn + return 1) plutôt que de
    # faire planter tout l'index — et en cascade tous les hooks qui l'appellent.
    local combined
    if ! combined=$(printf '%s' "$fm" | yq -o=json -I=0 '{
        "id": (.id // ""),
        "scope": (.scope // ""),
        "title": (.title // ""),
        "status": (.status // ""),
        "type": (.type // ""),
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
      }' 2>/dev/null); then
      echo "⚠️  build-feature-index : frontmatter YAML illisible, fiche ignorée : $rel" >&2
      return 1
    fi
    # Un seul jq lit les 9 scalaires et projette keywords validé/normalisé.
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
      (.blockers | tojson), "\u001e"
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
    touches_json=$(extract_list_awk "$file" "touches" | jq -R . | jq -s .)
    touches_shared_json=$(extract_list_awk "$file" "touches_shared" | jq -R . | jq -s .)
    deps_json=$(extract_list_awk "$file" "depends_on" | jq -R . | jq -s .)
    capabilities_json=$(extract_list_awk "$file" "capabilities" | jq -R . | jq -s .)
    keywords_inline=$(extract_text_scalar_awk "$file" "keywords")
    if [[ -n "$keywords_inline" && ! "$keywords_inline" =~ ^\[.*\]$ ]] \
      || printf '%s' "$keywords_inline" \
        | grep -Eq '(^|\[|,)[[:space:]]*(-?[0-9]+([.][0-9]+)?|true|false|null|~)[[:space:]]*(,|\])'; then
      echo "⚠️  build-feature-index : keywords invalide (tableau de chaînes non vides attendu), normalisé : $rel" >&2
    fi
    keywords_json=$(extract_text_list_awk "$file" "keywords" | jq -R . | jq -s .)
    external_refs_raw=$(awk '
      /^---$/{fence++; next}
      fence!=1{next}
      /^external_refs:/{flag=1; next}
      flag && /^  [A-Za-z0-9_.-]+:/{print; next}
      flag && /^[^[:space:]]/{flag=0}
    ' "$file" | sed -E 's/^[[:space:]]*//; s/[[:space:]]+$//')
    if [[ -n "$external_refs_raw" ]]; then
      external_refs_json=$(printf '%s\n' "$external_refs_raw" | awk '
        /^[A-Za-z0-9_.-]+:/ {
          key=$0
          sub(/:.*/, "", key)
          val=$0
          sub(/^[^:]+:[[:space:]]*/, "", val)
          gsub(/^"|"$/, "", val)
          if (val != "") print key "\t" val
        }
      ' | jq -Rn '
        reduce inputs as $line ({};
          ($line | split("\t")) as $p
          | if ($p|length) >= 2 then . + {($p[0]): $p[1]} else . end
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

  [[ -z "$id" ]] && id=$(basename "$file" .md)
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
      id: $id, scope: $scope, title: $title, status: $status, type: $type, path: $path,
      touches: $touches, touches_shared: $touches_shared, depends_on: $depends_on,
      keywords: $keywords, capabilities: $capabilities,
      product: $product, external_refs: $external_refs,
      progress: {
        phase: $phase, step: $step, blockers: $blockers,
        resume_hint: $resume_hint, updated: $updated
      }
    }'
}

# ─── Construction cohérente de l'index ───
# Un snapshot porte chemins + checksum POSIX de chaque fiche. Le scan n'est
# publié que si le même état est observé avant et après lecture ; sinon il est
# intégralement recommencé. Trois tentatives bornent un mesh continuellement
# modifié sans jamais publier un mélange silencieux.
mesh_snapshot() {
  local file_path
  local -a snap_files=()
  while IFS= read -r file_path; do
    [[ -f "$file_path" ]] || return 1
    snap_files+=("$file_path")
  done < <(
    while IFS= read -r -d '' file_path; do
      printf '%s\n' "$file_path"
    done < <(find_feature_docs "$features_dir") | LC_ALL=C sort
  )
  [[ ${#snap_files[@]} -gt 0 ]] || return 0
  # Un seul `cksum` pour tout le mesh (au lieu d'un fork par fiche, soit
  # ~600 forks par build sur 300 fiches). Sortie « crc taille chemin » ; le
  # checksum « crc taille » est replacé avant le chemin : l'extraction du
  # témoin retire uniquement le premier champ et conserve d'éventuelles
  # tabulations dans le nom. Les retours ligne restent hors contrat.
  # xargs découpe en lots si la liste dépasse la limite d'arguments, ordre conservé.
  # La chaîne est capturée AVANT l'awk : un échec de cksum/xargs (fichier
  # disparu, droit manquant) doit invalider le snapshot, pas produire un
  # snapshot partiel identique avant et après.
  local raw_sums
  raw_sums=$(printf '%s\0' "${snap_files[@]}" | xargs -0 cksum) || return 1
  printf '%s\n' "$raw_sums" | awk -v root="$repo_root/" '
    {
      crc = $1; size = $2
      path = $0
      sub(/^[^ ]+ [^ ]+ /, "", path)
      if (index(path, root) == 1) path = substr(path, length(root) + 1)
      printf "%s %s\t%s\n", crc, size, path
    }'
}

max_attempts=3
attempt=1
stable=0
witness_tmp=""
features_json="[]"
count=0

# Nettoyage du témoin sur sortie anormale (échec sous set -e, SIGTERM d'un hook Stop
# arrivé à son délai, Ctrl-C) : sans cela un `.feature-index.checked.XXXXXX` orphelin
# reste dans .ai/ et fait échouer check-dogfood-drift (extra-runtime). Après le `mv`
# final, witness_tmp est vidé : le trap ne touche jamais au témoin canonique.
cleanup_witness_tmp() { [[ -n "${witness_tmp:-}" && -f "${witness_tmp:-}" ]] && rm -f "$witness_tmp"; return 0; }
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

  before_state="$(mesh_snapshot)" || before_state="__snapshot_error_before__"
  if [[ "$before_state" != __snapshot_error_* ]]; then
    printf '%s\n' "$before_state" \
      | awk 'index($0, "\t") { sub(/^[^\t]*\t/, ""); print }' \
      | jq -R . | jq -s . > "$witness_tmp"
  fi
  features_json="[]"
  count=0
  files=()
  entries=()

  if [[ -d "$features_dir" ]]; then
    # find -print0 pour supporter les noms avec espaces/caractères spéciaux.
    while IFS= read -r -d '' f; do
      files+=("$f")
    done < <(find_feature_docs "$features_dir")

    # Ordre contractuel stable. Les retours ligne dans les noms restent hors
    # contrat, comme pour l'index historique.
    if [[ ${#files[@]} -gt 0 ]]; then
      while IFS= read -r f; do
        # Isolation par fiche : une fiche illisible est ignorée dans features[].
        if entry="$(feature_to_json "$f")"; then
          entries+=("$entry")
          count=$((count + 1))
        fi
      done < <(printf '%s\n' "${files[@]}" | LC_ALL=C sort)
    fi

    if [[ ${#entries[@]} -gt 0 ]]; then
      features_json=$(printf '%s\n' "${entries[@]}" | jq -s .)
    fi
  fi

  # Synchronisation déterministe réservée au test de la fenêtre concurrente.
  if [[ $attempt -eq 1 && -n "${AI_CONTEXT_INDEX_BUILD_TEST_DELAY:-}" ]]; then
    sleep "$AI_CONTEXT_INDEX_BUILD_TEST_DELAY"
  fi
  after_state="$(mesh_snapshot)" || after_state="__snapshot_error_after__"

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
  '{schema_version: $schema_version, project_id: $project_id, generated_at: $generated_at, features: .}')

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
