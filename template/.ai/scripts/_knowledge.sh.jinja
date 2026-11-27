#!/bin/bash
# _knowledge.sh — Helpers du contrat knowledge source.

KNOWLEDGE_SCHEMA_VERSION="1"
KNOWLEDGE_CONFIDENCE_ENUM="low medium high"
KNOWLEDGE_SENSITIVITY_ENUM="public internal restricted"
KNOWLEDGE_STATUS_ENUM="draft published deprecated retracted"
KNOWLEDGE_FRESHNESS_STATUS_ENUM="verified stale unknown"

# Règle unique des URI feature:// (workflow/knowledge-business-rule-links),
# partagée par knowledge.sh (check-links, impacts) et check-features.sh :
# 2 segments (fiche locale) ou 3 (autre dépôt), chacun non vide en
# ^[a-z0-9][a-z0-9._-]*$ ; sinon invalid.
# shellcheck disable=SC2034  # lu par knowledge.sh et check-features.sh.
KNOWLEDGE_FEATURE_URI_JQ='
  def feature_uri_parts:
    (ltrimstr("feature://") | split("/")) as $s
    | if ($s | length) >= 2 and ($s | length) <= 3 and all($s[]; test("^[a-z0-9][a-z0-9._-]*$"))
      then {kind: (if ($s | length) == 2 then "local" else "external" end), segments: $s}
      else {kind: "invalid", segments: $s} end;
'

# Normalise une valeur scalaire : espaces, commentaire final et guillemets
# englobants retirés. Le commentaire n'est cherché qu'après une valeur entre
# guillemets fermés ; sinon, une espace suivie de « # » ouvre le commentaire.
# Entre guillemets, les échappements YAML qui cachent un faux guillemet fermant
# sont décodés comme le fait yq : « '' » entre apostrophes, « \" » et « \\ »
# entre guillemets doubles ; les autres échappements restent tels quels.
KNOWLEDGE_STRIP_SCALAR_AWK='
    function strip_scalar(v,   q, n, i, c, out, closed) {
      sub(/^[[:space:]]*/, "", v)
      # Valeur entre guillemets fermés, suivie au plus d un commentaire : le
      # contenu est gardé, « # » compris (« "Revue PR #123" », « \047L\047\047audit #1\047 »).
      q = substr(v, 1, 1)
      if (q == "\"" || q == "\047") {
        n = length(v); out = ""; closed = 0
        for (i = 2; i <= n; i++) {
          c = substr(v, i, 1)
          if (c == q) {
            if (q == "\047" && substr(v, i + 1, 1) == q) { out = out q; i++; continue }
            closed = i; break
          }
          if (q == "\"" && c == "\\" && i < n) {
            c = substr(v, i + 1, 1)
            if (c == "\"" || c == "\\") { out = out c; i++; continue }
            c = "\\"
          }
          out = out c
        }
        if (closed && substr(v, closed + 1) ~ /^[[:space:]]*(#.*)?$/) return out
      }
      sub(/[[:space:]]+#.*$/, "", v); sub(/[[:space:]]*$/, "", v)
      sub(/^"/, "", v); sub(/"$/, "", v); sub(/^\047/, "", v); sub(/\047$/, "", v)
      return v
    }
'
knowledge_strip_scalar() {
  awk "$KNOWLEDGE_STRIP_SCALAR_AWK"'{ print strip_scalar($0) }'
}

knowledge_frontmatter() {
  awk '/^---$/{c++; next} c==1' "$1"
}

knowledge_fm_scalar() {
  local file="$1"
  local key="$2"
  awk -v k="^${key}:[[:space:]]*" '
    /^---$/ { fence++; next }
    fence == 1 && $0 ~ k {
      line=$0
      sub(k, "", line)
      print line
      exit
    }
    fence >= 2 { exit }
  ' "$file" | knowledge_strip_scalar
}

knowledge_fm_nested_scalar() {
  local file="$1"
  local parent="$2"
  local key="$3"
  awk -v parent="^${parent}:[[:space:]]*$" -v key="^[[:space:]]+${key}:[[:space:]]*" '
    /^---$/ { fence++; next }
    fence != 1 { next }
    $0 ~ parent { in_parent=1; next }
    in_parent && /^[^[:space:]]/ { in_parent=0 }
    in_parent && $0 ~ key {
      line=$0
      sub(key, "", line)
      print line
      exit
    }
  ' "$file" | knowledge_strip_scalar
}

knowledge_fm_list() {
  local file="$1"
  local key="$2"
  awk -v k="^${key}:" '
    /^---$/ { fence++; next }
    fence != 1 { next }
    $0 ~ k {
      if ($0 ~ /\[.*\]/) {
        line=$0
        sub(/^[^[]*\[/, "", line)
        sub(/[[:space:]]*#.*$/, "", line)
        sub(/\][[:space:]]*$/, "", line)
        n=split(line, arr, ",")
        for (i=1; i<=n; i++) {
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[i])
          if (arr[i] != "") print "- " arr[i]
        }
        flag=0
        next
      }
      flag=1
      next
    }
    flag && /^[[:space:]]*-/ { print; next }
    flag && /^[^[:space:]]/ { flag=0 }
  ' "$file" \
    | sed -E 's/^[[:space:]]*-[[:space:]]*//; s/^"//; s/"$//; s/^'\''//; s/'\''$//; s/[[:space:]]+$//' \
    | grep -vE '^$|^\[\]$' || true
}

knowledge_find_files() {
  local hub_root="$1"
  local knowledge_dir="$hub_root/knowledge"
  [[ -d "$knowledge_dir" ]] || return 0
  find "$knowledge_dir" -mindepth 2 -maxdepth 2 -type f -name '*.md' | LC_ALL=C sort
}

# --- Lecture en une passe ----------------------------------------------------
# Un appel de knowledge_fm_* par champ et par fiche coûtait une centaine de
# processus par fiche (93 s pour 1 000 fiches). knowledge_extract_records lit
# toutes les fiches en un seul awk, avec exactement les règles de lecture de
# knowledge_frontmatter, knowledge_fm_scalar, knowledge_fm_nested_scalar et
# knowledge_fm_list (équivalence vérifiée par test-knowledge-source-contract).
#
# Enregistrement : une ligne par fiche, champs séparés par KNOWLEDGE_FS, éléments
# de liste par KNOWLEDGE_LS ; ces deux caractères de contrôle sont remplacés par
# une espace dans les valeurs. Le dernier champ est une sentinelle (« . ») pour
# que bash garde les champs vides en fin de ligne.
KNOWLEDGE_FS=$'\037'
# shellcheck disable=SC2034 # public : lu par les appelants et les tests
KNOWLEDGE_LS=$'\036'
KR_FILE=0
KR_HAS_FM=1
KR_RISKY=2
KR_ID=3
KR_TYPE=4
KR_TITLE=5
KR_SUMMARY=6
KR_SOURCE_PROJECT=7
KR_OWNER=8
KR_CONFIDENCE=9
KR_CHECKED_AT=10
KR_FRESHNESS_STATUS=11
# shellcheck disable=SC2034 # public : lu par les appelants et les tests
KR_EVIDENCE=12
KR_SENSITIVITY=13
KR_STATUS=14
# shellcheck disable=SC2034 # public : lu par les appelants et les tests
KR_CANONICAL_REF=15
KR_SOURCE_REFS=16
KR_USABLE_BY=17
KR_YAML=18

# knowledge_extract_records <flux_yaml> : lit la liste des fichiers sur stdin,
# écrit un enregistrement par fichier (sans l'état YAML) et ajoute au fichier
# <flux_yaml> le frontmatter de chaque fiche sûre à concaténer (voir risky).
knowledge_extract_records() {
  local stream="$1"
  : > "$stream"
  awk -v stream="$stream" "$KNOWLEDGE_STRIP_SCALAR_AWK"'
    function list_item(v) {
      sub(/^[[:space:]]*-[[:space:]]*/, "", v); sub(/^"/, "", v); sub(/"$/, "", v)
      sub(/^\047/, "", v); sub(/\047$/, "", v); sub(/[[:space:]]+$/, "", v)
      return v
    }
    function add_item(k, v) {
      v = list_item(v)
      if (v == "" || v == "[]") return
      v = safe(v)
      lv[k] = (k in ln) ? lv[k] LS v : v
      ln[k] = 1
    }
    function safe(v) { gsub(/[\036\037]/, " ", v); return v }
    function process(file,   line, fence, has_fm, risky, fm, in_p, i, j, k, v, n, arr) {
      fence = 0; has_fm = 0; risky = 0; fm = ""; in_p = 0
      split("", sv); split("", nv); split("", lv); split("", ln); split("", lflag)
      while ((getline line < file) > 0) {
        if (line ~ /^---$/) { fence++; if (fence >= 2) break; continue }
        if (fence != 1) continue
        if (length(line) > 0) has_fm = 1
        # Marqueurs de document, directives ou retour chariot interne : la fiche
        # serait mal découpée dans le flux concaténé, elle est vérifiée seule.
        if (line ~ /^(---|\.\.\.|%)/ || line ~ /\r./) risky = 1
        fm = fm line "\n"
        # Scalaires racine : première ligne « clé: » (knowledge_fm_scalar).
        for (i = 1; i <= ns; i++) {
          k = skeys[i]
          if (!(k in sv) && index(line, k ":") == 1) sv[k] = strip_scalar(substr(line, length(k) + 2))
        }
        # Sous freshness: (knowledge_fm_nested_scalar).
        if (line ~ /^freshness:[[:space:]]*$/) {
          in_p = 1
        } else {
          if (in_p && line ~ /^[^[:space:]]/) in_p = 0
          if (in_p) {
            for (i = 1; i <= nn; i++) {
              k = nkeys[i]
              if (!(k in nv) && match(line, "^[[:space:]]+" k ":[[:space:]]*")) nv[k] = strip_scalar(substr(line, RSTART + RLENGTH))
            }
          }
        }
        # Listes (knowledge_fm_list).
        for (i = 1; i <= nl; i++) {
          k = lkeys[i]
          if (index(line, k ":") == 1) {
            if (line ~ /\[.*\]/) {
              v = line
              sub(/^[^[]*\[/, "", v); sub(/[[:space:]]*#.*$/, "", v); sub(/\][[:space:]]*$/, "", v)
              n = split(v, arr, ",")
              for (j = 1; j <= n; j++) {
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[j])
                if (arr[j] != "") add_item(k, "- " arr[j])
              }
              lflag[k] = 0
            } else {
              lflag[k] = 1
            }
          } else if (lflag[k] && line ~ /^[[:space:]]*-/) {
            add_item(k, line)
          } else if (lflag[k] && line ~ /^[^[:space:]]/) {
            lflag[k] = 0
          }
        }
      }
      close(file)
      if (has_fm && !risky) printf "---\n%s", fm >> stream
      # Ordre des champs : indices KR_* ci-dessus.
      print safe(file), has_fm, risky, \
        safe(sv["id"]), safe(sv["type"]), safe(sv["title"]), safe(sv["summary"]), \
        safe(sv["source_project"]), safe(sv["owner"]), safe(sv["confidence"]), \
        safe(nv["checked_at"]), safe(nv["status"]), safe(nv["evidence"]), \
        safe(sv["sensitivity"]), safe(sv["status"]), safe(sv["canonical_ref"]), \
        lv["source_refs"], lv["usable_by"], "."
    }
    BEGIN {
      OFS = "\037"; LS = "\036"
      ns = split("id type title summary source_project owner confidence sensitivity status canonical_ref", skeys, " ")
      nn = split("checked_at status evidence", nkeys, " ")
      nl = split("source_refs usable_by", lkeys, " ")
    }
    { if ($0 != "") process($0) }
  '
}

knowledge_in_enum() {
  local value="$1"
  local enum="$2"
  case " $enum " in
    *" $value "*) return 0 ;;
    *) return 1 ;;
  esac
}

knowledge_rel_path() {
  local file="$1"
  local hub_root="$2"
  local rel="${file#"$hub_root"/}"
  printf '%s\n' "$rel"
}

# knowledge_add_yaml_state <enregistrements> <flux_yaml> : réécrit chaque
# enregistrement avec son état YAML (champ KR_YAML) : ok, invalid, ou none (yq
# absent ou frontmatter vide). Même verdict que la règle historique
# `knowledge_frontmatter | yq -e -o=json .` : un document null ou false, ou non
# convertible en JSON, est invalide. Toutes les fiches sûres passent par un seul
# appel à yq ; si ce flux échoue ou ne rend pas une ligne par document (un
# frontmatter fait de commentaires n'en produit aucune), chaque fiche est
# revérifiée seule, ce qui garde le verdict et le message exacts.
knowledge_add_yaml_state() {
  local records="$1" stream="$2"
  local has_yq=0 batch_ok=0 expected=0 got=0 line state doc yq_out
  local -a docs
  command -v yq >/dev/null 2>&1 && has_yq=1
  if [[ "$has_yq" -eq 1 ]]; then
    while IFS= read -r line; do
      knowledge_split_record "$line"
      [[ "${KR[$KR_HAS_FM]}" == 1 && "${KR[$KR_RISKY]}" == 0 ]] && expected=$((expected + 1))
    done < "$records"
    if [[ "$expected" -eq 0 ]]; then
      batch_ok=1
    elif yq_out="$(yq -o=json -I=0 '.' < "$stream" 2>/dev/null)"; then
      while IFS= read -r doc; do
        docs[got]="$doc"
        got=$((got + 1))
      done <<< "$yq_out"
      [[ "$got" -eq "$expected" ]] && batch_ok=1
    fi
  fi
  got=0
  while IFS= read -r line; do
    knowledge_split_record "$line"
    state=none
    if [[ "$has_yq" -eq 1 && "${KR[$KR_HAS_FM]}" == 1 ]]; then
      if [[ "$batch_ok" -eq 1 && "${KR[$KR_RISKY]}" == 0 ]]; then
        doc="${docs[$got]}"
        got=$((got + 1))
        if [[ "$doc" == "null" || "$doc" == "false" ]]; then state=invalid; else state=ok; fi
      elif knowledge_frontmatter "${KR[$KR_FILE]}" | yq -e -o=json '.' >/dev/null 2>&1; then
        state=ok
      else
        state=invalid
      fi
    fi
    printf '%s%s%s%s.\n' "${line%"${KNOWLEDGE_FS}."}" "$KNOWLEDGE_FS" "$state" "$KNOWLEDGE_FS"
  done < "$records"
}

# Découpe un enregistrement dans le tableau global KR (indices KR_*).
knowledge_split_record() {
  local IFS="$KNOWLEDGE_FS"
  # shellcheck disable=SC2034
  read -r -a KR <<< "$1"
}

# knowledge_collect_records <sortie> : lit la liste des fichiers sur stdin et
# écrit dans <sortie> leurs enregistrements complets, état YAML compris.
knowledge_collect_records() {
  local out="$1" stream raw rc=0
  stream="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-fm.XXXXXX")"
  raw="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-rec.XXXXXX")"
  knowledge_extract_records "$stream" > "$raw" \
    && knowledge_add_yaml_state "$raw" "$stream" > "$out" || rc=$?
  rm -f "$stream" "$raw"
  return "$rc"
}

# Valide l'enregistrement courant (KR) ; messages et ordre identiques à la
# validation historique fiche par fiche.
knowledge_validate_record() {
  local hub_root="$1"
  local rel source_dir filename file_id
  local fail=0

  rel="${KR[$KR_FILE]#"$hub_root"/}"
  if [[ "$rel" =~ ^knowledge/([^/]+)/([^/]+)\.md$ ]]; then
    source_dir="${BASH_REMATCH[1]}"
    filename="${BASH_REMATCH[2]}"
  else
    echo "$rel : path attendu knowledge/<source_project>/<id>.md"
    return 1
  fi

  if [[ "${KR[$KR_HAS_FM]}" != 1 ]]; then
    echo "$rel : frontmatter YAML manquant"
    return 1
  fi

  if [[ "${KR[$KR_YAML]}" == invalid ]]; then
    echo "$rel : frontmatter YAML invalide"
    return 1
  fi

  local id="${KR[$KR_ID]}" type="${KR[$KR_TYPE]}" source_project="${KR[$KR_SOURCE_PROJECT]}"
  local confidence="${KR[$KR_CONFIDENCE]}" checked_at="${KR[$KR_CHECKED_AT]}"
  local sensitivity="${KR[$KR_SENSITIVITY]}" status="${KR[$KR_STATUS]}"
  local freshness_status="${KR[$KR_FRESHNESS_STATUS]}"

  local key idx
  for key in id type title summary source_project owner confidence sensitivity status; do
    case "$key" in
      id) idx=$KR_ID ;;
      type) idx=$KR_TYPE ;;
      title) idx=$KR_TITLE ;;
      summary) idx=$KR_SUMMARY ;;
      source_project) idx=$KR_SOURCE_PROJECT ;;
      owner) idx=$KR_OWNER ;;
      confidence) idx=$KR_CONFIDENCE ;;
      sensitivity) idx=$KR_SENSITIVITY ;;
      status) idx=$KR_STATUS ;;
    esac
    if [[ -z "${KR[$idx]}" ]]; then
      echo "$rel : champ obligatoire '$key' manquant"
      fail=1
    fi
  done

  if [[ -z "$checked_at" ]]; then
    echo "$rel : champ obligatoire 'freshness.checked_at' manquant"
    fail=1
  fi

  if [[ -z "${KR[$KR_SOURCE_REFS]}" ]]; then
    echo "$rel : liste obligatoire 'source_refs' vide ou manquante"
    fail=1
  fi
  if [[ -z "${KR[$KR_USABLE_BY]}" ]]; then
    echo "$rel : liste obligatoire 'usable_by' vide ou manquante"
    fail=1
  fi

  if [[ -n "$id" && ! "$id" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    echo "$rel : id='$id' invalide (kebab-case attendu)"
    fail=1
  fi
  if [[ -n "$type" && ! "$type" =~ ^[a-z][a-z0-9_]*$ ]]; then
    echo "$rel : type='$type' invalide (snake_case attendu)"
    fail=1
  fi
  if [[ -n "$source_project" && ! "$source_project" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    echo "$rel : source_project='$source_project' invalide (kebab-case attendu)"
    fail=1
  fi
  if [[ -n "$confidence" ]] && ! knowledge_in_enum "$confidence" "$KNOWLEDGE_CONFIDENCE_ENUM"; then
    echo "$rel : confidence='$confidence' hors enum ($KNOWLEDGE_CONFIDENCE_ENUM)"
    fail=1
  fi
  if [[ -n "$sensitivity" ]] && ! knowledge_in_enum "$sensitivity" "$KNOWLEDGE_SENSITIVITY_ENUM"; then
    echo "$rel : sensitivity='$sensitivity' hors enum ($KNOWLEDGE_SENSITIVITY_ENUM)"
    fail=1
  fi
  if [[ -n "$status" ]] && ! knowledge_in_enum "$status" "$KNOWLEDGE_STATUS_ENUM"; then
    echo "$rel : status='$status' hors enum ($KNOWLEDGE_STATUS_ENUM)"
    fail=1
  fi
  if [[ -n "$checked_at" && ! "$checked_at" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    echo "$rel : freshness.checked_at='$checked_at' invalide (YYYY-MM-DD attendu)"
    fail=1
  fi

  if [[ -n "$freshness_status" ]] && ! knowledge_in_enum "$freshness_status" "$KNOWLEDGE_FRESHNESS_STATUS_ENUM"; then
    echo "$rel : freshness.status='$freshness_status' hors enum ($KNOWLEDGE_FRESHNESS_STATUS_ENUM)"
    fail=1
  fi

  if [[ -n "$id" && "$filename" != "$id" ]]; then
    echo "$rel : nom de fichier '$filename' different de id='$id'"
    fail=1
  fi
  if [[ -n "$source_project" && "$source_dir" != "$source_project" ]]; then
    echo "$rel : dossier source '$source_dir' different de source_project='$source_project'"
    fail=1
  fi

  file_id="$source_project/$id"
  if [[ "$file_id" == "/" ]]; then
    fail=1
  fi

  return "$fail"
}

# Validation d'une seule fiche (interface historique).
knowledge_validate_file() {
  local file="$1"
  local hub_root="$2"
  local records rc=0
  records="$(mktemp "${TMPDIR:-/tmp}/aic-knowledge-one.XXXXXX")"
  printf '%s\n' "$file" | knowledge_collect_records "$records" || { rm -f "$records"; return 1; }
  knowledge_split_record "$(cat "$records")"
  rm -f "$records"
  knowledge_validate_record "$hub_root" || rc=$?
  return "$rc"
}
