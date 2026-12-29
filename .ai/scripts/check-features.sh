#!/bin/bash
# check-features.sh — Valide le maillage de features (ai_context).
#
# Vérifie pour chaque fichier sous .docs/features/*/*.md :
#   - présence du frontmatter YAML
#   - clés obligatoires : id, scope, title, status, depends_on, touches
#     (depends_on / touches peuvent valoir [] mais doivent être déclarées)
#   - status ∈ {draft, planned, active, done, deprecated, archived} (bloquant si hors enum)
#   - planned et accuracy réservés à reference/contract, combinaisons refusées (bloquant)
#   - progress.phase ∈ {spec, implement, test, review, done, blocked} (warn si hors enum)
#   - keywords, si présent, est un tableau de chaînes non vides
#   - scope == nom du dossier parent
#   - chaque depends_on pointe vers un fichier existant
#   - chaque touches / touches_shared pointe vers un chemin existant (fichier, dossier, ou glob)
#
# Rafraîchit .ai/.feature-index.json si tout passe, sauf --no-write.
#
# Usage :
#   bash .ai/scripts/check-features.sh
#   bash .ai/scripts/check-features.sh --no-write

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

enable_globstar

cd "$script_dir/../.."

FEATURES_DIR="$AI_CONTEXT_FEATURES_DIR"
write_index=1

for arg in "$@"; do
  case "$arg" in
    --no-write) write_index=0 ;;
    -h|--help)
      sed -n '1,19p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Usage: bash .ai/scripts/check-features.sh [--no-write]" >&2
      exit 2
      ;;
  esac
done

fail=0
ok() { printf "  \033[32m✓\033[0m %s\n" "$1"; }
ko() { printf "  \033[31m✗\033[0m %s\n" "$1" >&2; fail=1; }
warn() { printf "  \033[33m⚠\033[0m %s\n" "$1" >&2; }

check_progressive_indexes() {
  [[ -f "$script_dir/check-feature-indexes.sh" ]] || return 0
  bash "$script_dir/check-feature-indexes.sh"
}

# fm_list : éléments d'une liste du frontmatter. Seuls les guillemets qui
# entourent la valeur sont retirés : un chemin peut porter des apostrophes
# (dossiers de techno du gabarit, {% if back_tech == 'go' %}).
fm_list() {
  local file="$1"
  local key="$2"
  awk -v k="^${key}:" -v sq="'" '
    function emit(v,   n, c) {
      sub(/^[[:space:]]*-[[:space:]]*/, "", v)
      sub(/[[:space:]]+$/, "", v)
      for (c = 1; c <= 2; c++) {
        n = length(v)
        if (n >= 2 && substr(v, 1, 1) == (c == 1 ? "\"" : sq) && substr(v, n, 1) == (c == 1 ? "\"" : sq)) v = substr(v, 2, n - 2)
      }
      if (v != "" && v != "[]") print v
    }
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
          if (arr[i] != "") emit("- " arr[i])
        }
        flag=0
        next
      }
      flag=1
      next
    }
    flag && /^[[:space:]]*-/ { emit($0); next }
    flag && /^[^[:space:]]/ { flag=0 }
  ' "$file" || true
}

# fm_has <clé> : vrai si une ligne du frontmatter lu ($fm) commence par « clé: ».
fm_has() { [[ $'\n'"$fm" == *$'\n'"$1:"* ]]; }

# fm_compact_to <var> <clé> [first] : valeur d'une clé de premier niveau de $fm, sans guillemets
# ni blancs ; clé répétée : valeurs accolées, ou la première seule avec `first`. En bash pur :
# ces lectures lançaient une vingtaine de programmes par fiche.
fm_compact_to() {
  local _fc_line _fc_out=""
  while IFS= read -r _fc_line; do
    [[ "$_fc_line" == "$2:"* ]] || continue
    _fc_line="${_fc_line#"$2:"}"
    _fc_out+="${_fc_line//[\"\'[:space:]]/}"
    [[ "${3:-}" != "first" ]] || break
  done <<<"$fm"
  printf -v "$1" '%s' "$_fc_out"
}

# Clés requises dérivées du schéma (.required) via read_schema_enum (lecture jq
# générique + fallback hardcodé si schéma/jq absent). Durcissement P3
# (quality/feature-schema-validator) : ajouter une clé requise dans
# feature.schema.json l'exige ici sans rééditer ce script — fin de la dérive
# heuristique/schéma sur les clés obligatoires. Éthos conservé : bash/jq, zéro
# dépendance validateur externe.
REQUIRED_FIELDS="$(read_schema_enum '.required' 'id scope title status depends_on touches')"

echo "═══ check-features ═══"
# Un autre yq que la v4 refuse toute fiche, même saine : lecture de repli, annoncée.
if command -v yq >/dev/null 2>&1 && ! yq_v4; then
  warn "le yq du PATH ($(yq --version 2>&1 | sed -n 1p)) n'est pas yq v4 de mikefarah : syntaxe YAML des fiches non contrôlée — installer yq v4 (https://github.com/mikefarah/yq)"
fi

if [[ ! -d "$FEATURES_DIR" ]]; then
  echo "  ⚠️  $FEATURES_DIR absent (aucune feature documentée)"
  check_progressive_indexes
  exit 0
fi

files=()
while IFS= read -r -d '' f; do
  files+=("$f")
done < <(find_feature_docs "$FEATURES_DIR")

if [[ ${#files[@]} -eq 0 ]]; then
  echo "  ⚠️  aucune feature sous $FEATURES_DIR"
  check_progressive_indexes
  exit 0
fi

# Journal sans fiche : signalé seulement.
while IFS= read -r -d '' wl; do
  [[ -f "${wl%.worklog.md}.md" ]] || warn "$wl : journal sans fiche (fiche .md absente)"
done < <(find "$FEATURES_DIR" -mindepth 2 -maxdepth 2 -type f -name '*.worklog.md' -print0 2>/dev/null)

# Contrôle d'une fiche. Joué par parts dans des sous-shells (_aic_parallel_lines) : seuls les
# messages et le code de la part reviennent, jamais une variable.
check_feature_file() {
  local f="$1"
  file_fail=0

  fm=$(awk '/^---$/{c++;next} c==1' "$f")
  if [[ -z "$fm" ]]; then
    ko "$f : frontmatter manquant"
    return 0
  fi

  # YAML strict (parité build-feature-index.sh) : une fiche dont le frontmatter
  # ne parse pas est silencieusement EXCLUE de l'index par le builder (warn +
  # skip), et avec elle ses touches: — les gates freshness/commit cessent alors
  # de couvrir ses fichiers, sans bruit. Le gate doit BLOQUER ici. Conditionné à
  # yq v4 (même condition que le drop côté builder ; le fallback awk ne valide pas).
  if yq_v4; then
    if ! fm_json=$(printf '%s' "$fm" | yq -e -o=json -I=0 '.' 2>/dev/null); then
      ko "$f : frontmatter YAML invalide (illisible par yq) — la fiche serait exclue de l'index"
      return 0
    fi
  fi

  # `keywords` est optionnel, mais son type est contractuel : le consommateur
  # de recherche doit pouvoir itérer sans qu'une seule fiche neutralise tout le
  # rappel. Un tableau vide reste valide mais produit un nudge : le template le
  # pose volontairement pour forcer la décision « renseigner ou retirer ».
  if fm_has keywords; then
    keywords_state="valid"
    if yq_v4 && command -v jq >/dev/null 2>&1; then
      keywords_state=$(
        jq -r '
              if (has("keywords") | not)
                 or ((.keywords | type) != "array")
                 or (all(.keywords[]; if type == "string" then length > 0 else false end) | not)
              then "invalid"
              elif (.keywords | length) == 0 then "empty"
              else "valid"
              end
            ' <<<"$fm_json"
      ) || keywords_state="invalid"
    else
      keywords_inline=$(awk '
        /^keywords:/ { sub(/^keywords:[[:space:]]*/, ""); print; exit }
      ' <<<"$fm")
      if [[ -n "$keywords_inline" && ! "$keywords_inline" =~ ^\[.*\]$ ]]; then
        keywords_state="invalid"
      elif printf '%s' "$keywords_inline" \
        | grep -E '(^|\[|,)[[:space:]]*(-?[0-9]+([.][0-9]+)?|true|false|null|~)[[:space:]]*(,|\])' >/dev/null; then
        # Sans parseur YAML, bloquer au moins les types non-string évidents en
        # flow style (`[123]`, `[true]`, `[null]`).
        keywords_state="invalid"
      elif [[ "$keywords_inline" == "[]" ]]; then
        keywords_state="empty"
      fi
    fi
    if [[ "$keywords_state" == "invalid" ]]; then
      ko "$f : keywords invalide (attendu : tableau de chaînes non vides)"
      file_fail=1
    elif [[ "$keywords_state" == "empty" ]]; then
      warn "$f : keywords vide — renseigner du vocabulaire métier ou retirer la clé si id/title suffisent"
    fi
  fi


  # Metadata opt-in, strict when present, including the no-yq fallback.
  if fm_has capabilities; then
    capability_valid=1
    if yq_v4; then
      jq -e '
        .capabilities | type == "array" and
        all(.[]; type == "string" and test("^[a-z0-9]+(-[a-z0-9]+)*/[a-z0-9]+(-[a-z0-9]+)*$"))
      ' <<<"$fm_json" >/dev/null || capability_valid=0
    else
      capability_inline=$(printf '%s\n' "$fm" | sed -n 's/^capabilities:[[:space:]]*//p' | sed -E 's/[[:space:]]+#.*$//; s/[[:space:]]+$//')
      capability_values=$(fm_list "$f" capabilities)
      # Empty string elements must not disappear through the historical list parser.
      if printf '%s\n' "$fm" | awk '
        /^capabilities:/ { inside=1; print; next }
        inside && /^[^[:space:]]/ { inside=0 }
        inside { print }
      ' | grep -E "[\"'][\"']" >/dev/null; then
        capability_valid=0
      fi
      if [[ -n "$capability_inline" && "$capability_inline" != '[]' && ! "$capability_inline" =~ ^\[.*\]$ ]]; then
        capability_valid=0
      elif [[ -z "$capability_values" && "$capability_inline" != '[]' ]]; then
        capability_valid=0
      elif [[ -n "$capability_values" ]] && grep -qEv '^[a-z0-9]+(-[a-z0-9]+)*/[a-z0-9]+(-[a-z0-9]+)*$' <<<"$capability_values"; then
        capability_valid=0
      fi
    fi
    if [[ "$capability_valid" -ne 1 ]]; then
      ko "$f : capabilities invalide (tableau environnement/nom attendu)"
      file_fail=1
    fi
  fi

  for key in $REQUIRED_FIELDS; do
    if ! fm_has "$key"; then
      if [[ "$key" == "type" ]]; then
        ko "$f : clé frontmatter 'type' manquante (requise depuis v1.0) — backfill : bash .ai/scripts/aic.sh migrate okf-type --apply"
      else
        ko "$f : clé frontmatter '$key' manquante"
      fi
      file_fail=1
    fi
  done

  folder_scope="${f%/*}"
  folder_scope="${folder_scope##*/}"
  fm_compact_to declared_scope scope
  if [[ -n "$declared_scope" && "$declared_scope" != "$folder_scope" ]]; then
    ko "$f : scope '$declared_scope' ne matche pas le dossier '$folder_scope'"
    file_fail=1
  fi

  # id / scope : regex stricte. Sécu : ces deux champs servent à construire
  # des chemins worklog et des clés "scope/id" (auto-worklog-flush, auto-progress).
  # Un id="../foo" ou scope avec espace ouvrirait un path traversal sur le worklog.
  fm_compact_to declared_id id
  if [[ -n "$declared_id" && ! "$declared_id" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    ko "$f : id='$declared_id' invalide (attendu : kebab-case strict ^[a-z0-9]+(-[a-z0-9]+)*$, aligné sur feature.schema.json)"
    file_fail=1
  fi
  if [[ -n "$declared_scope" && ! "$declared_scope" =~ ^[a-z0-9][a-z0-9_-]*$ ]]; then
    ko "$f : scope='$declared_scope' invalide (attendu : ^[a-z0-9][a-z0-9_-]*$)"
    file_fail=1
  fi
  # Ids génériques signalés (liste exacte, jamais une sous-chaîne : `passage-partner` reste valide).
  # Avertissement seulement : une fiche existante peut porter un de ces ids.
  case "$declared_id" in
    passage|global|misc|common)
      warn "$f : id='$declared_id' trop générique (passage, global, misc, common) — nommer le livrable couvert" ;;
  esac

  # status enum (bloquant)
  # Extraction par la capacité aic-shell/feature-frontmatter-scalar : espaces internes et
  # formes mal formées conservés (`"act ive"` reste `act ive`, donc hors enum).
  # L'état de la clé passe par le code retour (0 unique, 1 absente, 2 frontmatter
  # illisible/absent, 3 dupliquée) ; une clé présente mais vide est hors enum.
  status_state=0
  declared_status=$(feature_frontmatter_scalar "$f" status) || status_state=$?
  case "$status_state" in
    0|1) : ;;
    2) ko "$f : frontmatter illisible, absent, non refermé ou graphie non canonique de 'status:' (indéterminable)"; file_fail=1 ;;
    3) ko "$f : clé 'status:' dupliquée dans le frontmatter (deux états concurrents, hors enum $STATUS_ENUM)"; file_fail=1 ;;
    *) ko "$f : état inattendu ($status_state) pour 'status' — traité comme bloquant"; file_fail=1 ;;
  esac
  if [[ "$status_state" -eq 0 ]] && ! is_valid_status "$declared_status"; then
    ko "$f : status='$declared_status' hors enum ($STATUS_ENUM)"
    file_fail=1
  fi

  # progress.phase enum (warn, pas fail) — aligné avec .ai/schema/feature.schema.json
  # Extraction par la capacité aic-shell/feature-frontmatter-scalar : un `phase:` dupliqué ou
  # un bloc `progress:` dupliqué (état 3) et une graphie indéterminable (état 2 : `progress :`,
  # `phase` mal indentée, frontmatter non refermé) sont bloquants — le runtime les scelle, le
  # gate doit les rejeter ; une valeur présente (même vide) mais hors enum reste un warning.
  phase_state=0
  declared_phase=$(feature_frontmatter_scalar "$f" progress.phase) || phase_state=$?
  case "$phase_state" in
    0|1) : ;;
    2) ko "$f : 'progress.phase' indéterminable (graphie non canonique de 'progress:'/'phase:', frontmatter illisible ou non refermé)"; file_fail=1 ;;
    3) ko "$f : clé 'progress.phase' ou bloc 'progress:' dupliqué dans le frontmatter (deux états concurrents)"; file_fail=1 ;;
    *) ko "$f : état inattendu ($phase_state) pour 'progress.phase' — traité comme bloquant"; file_fail=1 ;;
  esac
  if [[ "$phase_state" -eq 0 ]] && ! is_valid_phase "$declared_phase"; then
    warn "$f : progress.phase='$declared_phase' hors enum ($PHASE_ENUM)"
  fi

  # Profil strict OKF — champ `type` (Phase 1 / v1.0 : requis, bloquant). Le rollout
  # annoncé warn → fail est tenu : warn en v0.14, ✗ + exit 1 depuis v1.0 ; le hint de
  # backfill (`aic migrate okf-type --apply`) est porté par le message d'erreur pour un
  # consommateur qui vient de faire `copier update`.
  # Guard `grep -q` (en condition `if`, exempté de set -e) : le champ peut être absent
  # et `set -o pipefail` ferait échouer une extraction directe — le ✗ deviendrait un abort.
  if fm_has type; then
    fm_compact_to declared_type type
    if ! is_valid_type "$declared_type"; then
      ko "$f : type='$declared_type' hors enum ($TYPE_ENUM)"
      file_fail=1
    fi
  fi
  # L'ABSENCE de 'type' n'est pas revalidée ici : depuis v1.0 la clé est dans
  # .required du schéma, donc la boucle REQUIRED_FIELDS ci-dessus la signale
  # déjà (avec le hint de backfill). Dupliquer produirait deux ✗ pour un défaut.

  # Cycle de vie et exactitude d'une référence de règle métier
  # (core/feature-reference-lifecycle-accuracy). `planned` et `accuracy` sont
  # réservés aux fiches reference et contract ; combinaisons refusées :
  # draft avec to_propagate ou aligned, planned avec to_validate ou aligned ;
  # deprecated et archived gardent leur dernière valeur sans contrôle.
  # Fenêtre de migration : l'absence d'accuracy sur une référence active ou
  # planned est seulement signalée (contrat technique sans règle : rien).
  fm_compact_to rule_type type first
  rule_holder=0
  [[ "$rule_type" == "reference" || "$rule_type" == "contract" ]] && rule_holder=1
  # Journal : une fiche de type feature a son .worklog.md. Signalé seulement : il naît au
  # premier commit qui touche la fiche, un projet neuf n'en a donc pas encore.
  if [[ "$rule_type" == "feature" && ! -f "${f%.md}.worklog.md" ]]; then
    warn "$f : journal .worklog.md absent (créer avec la fiche, voir feature-new)"
  fi
  if [[ "$status_state" -eq 0 && "$declared_status" == "planned" && "$rule_holder" -eq 0 ]]; then
    ko "$f : status='planned' réservé aux fiches de type reference ou contract (type='${rule_type:-?}')"
    file_fail=1
  fi
  accuracy_state=0
  declared_accuracy=$(feature_frontmatter_scalar "$f" accuracy) || accuracy_state=$?
  case "$accuracy_state" in
    0|1) : ;;
    # Frontmatter illisible : déjà signalé par le contrôle de status.
    2) if [[ "$status_state" -ne 2 ]]; then
         ko "$f : 'accuracy' indéterminable (graphie non canonique de 'accuracy:')"; file_fail=1
       fi ;;
    3) ko "$f : clé 'accuracy:' dupliquée dans le frontmatter (deux exactitudes concurrentes)"; file_fail=1 ;;
    *) ko "$f : état inattendu ($accuracy_state) pour 'accuracy' — traité comme bloquant"; file_fail=1 ;;
  esac
  if [[ "$accuracy_state" -eq 0 ]]; then
    if ! is_valid_accuracy "$declared_accuracy"; then
      ko "$f : accuracy='$declared_accuracy' hors enum ($ACCURACY_ENUM)"
      file_fail=1
    elif [[ "$rule_holder" -eq 0 ]]; then
      ko "$f : accuracy réservé aux fiches de type reference ou contract (type='${rule_type:-?}')"
      file_fail=1
    else
      case "$declared_status:$declared_accuracy" in
        draft:to_propagate|draft:aligned|planned:to_validate|planned:aligned)
          ko "$f : combinaison refusée : status='$declared_status' avec accuracy='$declared_accuracy'"
          file_fail=1 ;;
      esac
    fi
  elif [[ "$accuracy_state" -eq 1 && "$rule_holder" -eq 1 ]] \
      && [[ "$declared_status" == "active" || "$declared_status" == "planned" ]]; then
    # Un contrat ne porte une règle métier que si son corps déclare un état de
    # relecture (lecteur de relecture, `rule_state`) ; lecteur absent : rien.
    rule_bearing=0
    if [[ "$rule_type" == "reference" ]]; then
      rule_bearing=1
    else
      if [[ -z "${review_reader:-}" ]]; then
        review_reader=0
        if [[ -f "$script_dir/_knowledge-review.sh" ]] && command -v jq >/dev/null 2>&1; then
          # shellcheck source=_knowledge-review.sh
          . "$script_dir/_knowledge-review.sh" && review_reader=1
        fi
      fi
      if [[ "$review_reader" -eq 1 ]] \
          && knowledge_reference_review_json "$f" 2>/dev/null | jq -e '.rule_state' >/dev/null 2>&1; then
        rule_bearing=1
      fi
    fi
    if [[ "$rule_bearing" -eq 1 ]]; then
      warn "$f : accuracy absent sur une référence de règle métier '$declared_status' (fenêtre de migration, avertissement seulement) — backfill : bash .ai/scripts/aic.sh migrate reference-accuracy --apply"
    fi
  fi

  deps=$(fm_list "$f" "depends_on")
  while IFS= read -r dep; do
    [[ -z "$dep" ]] && continue
    [[ "$dep" == "[]" ]] && continue
    if ! is_path_within_repo "$dep"; then
      ko "$f : depends_on '$dep' hors repo (chemin absolu, traversée .. ou ~ rejetés ; format attendu : scope/id)"
      file_fail=1
      continue
    fi
    target="$FEATURES_DIR/$dep.md"
    if [[ ! -f "$target" ]]; then
      ko "$f : depends_on '$dep' → $target introuvable"
      file_fail=1
    else
      # Warn si current feature active/planned/draft dépend d'une feature deprecated/archived
      # Statut de la dépendance lu par la capacité aic-shell/feature-frontmatter-scalar
      # (état 0 seulement ; une fiche cible indéterminable ou dupliquée est déjà
      # signalée quand elle est elle-même contrôlée).
      dep_status=$(feature_frontmatter_scalar "$target" status) || dep_status=""
      if [[ "$dep_status" == "deprecated" || "$dep_status" == "archived" ]]; then
        if [[ "$declared_status" == "active" || "$declared_status" == "planned" || "$declared_status" == "draft" || -z "$declared_status" ]]; then
          warn "$f : depends_on '$dep' est '$dep_status' (envisager de migrer)"
        fi
      fi
    fi
  done <<< "$deps"

  for touch_key in touches touches_shared; do
    tchs=$(fm_list "$f" "$touch_key")
    while IFS= read -r t; do
      [[ -z "$t" ]] && continue
      [[ "$t" == "[]" ]] && continue
      if ! is_path_within_repo "$t"; then
        ko "$f : $touch_key '$t' hors repo (chemin absolu, traversée .. ou ~ rejetés)"
        file_fail=1
        continue
      fi
      # shellcheck disable=SC2206
      matches=( $t )
      if [[ ${#matches[@]} -eq 0 ]] || [[ ! -e "${matches[0]}" && ! -d "${matches[0]}" ]]; then
        if [[ -e "$t" || -d "$t" ]]; then
          :
        else
          ko "$f : $touch_key '$t' ne résout aucun chemin réel"
          file_fail=1
        fi
      fi
    done <<< "$tchs"
  done

  [[ "$file_fail" -ne 0 ]] || ok "$f"
}

check_feature_files() {
  local file
  while IFS= read -r file; do
    check_feature_file "$file"
  done
  return "$fail"
}

# Lus une fois ici, hérités par les parts.
yq_v4 || true
_aic_schema_enums_ensure
trap _aic_parallel_stop EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
_aic_parallel_lines 8 check_feature_files < <(printf '%s\n' "${files[@]}")
[[ "$_aic_parallel_rc" -eq 0 ]] || fail=1

echo
# Diagnostic : AI_CONTEXT_KEEP_FEATURE_INDEX=<fichier> conserve une copie de l'index
# temporaire réellement contrôlé, pour enquêter sur un échec intermittent de la
# détection des cycles sans reconstruire un autre index ; sans la variable, rien ne change.
discard_index_tmp() {
  [[ -n "$index_tmp" ]] || return 0
  if [[ -n "${AI_CONTEXT_KEEP_FEATURE_INDEX:-}" ]]; then
    cp "$index_tmp" "$AI_CONTEXT_KEEP_FEATURE_INDEX" 2>/dev/null || true
  fi
  rm -f "$index_tmp"
}

if [[ "$fail" -eq 0 ]]; then
  index_tmp=""
  if [[ "$write_index" -eq 1 ]]; then
    bash "$script_dir/build-feature-index.sh" --write >/dev/null 2>&1 || true
    cycle_idx="$script_dir/../.feature-index.json"
  else
    index_tmp=$(mktemp "${TMPDIR:-/tmp}/ai-context-feature-index.XXXXXX")
    if ! bash "$script_dir/build-feature-index.sh" > "$index_tmp" 2>/dev/null; then
      discard_index_tmp
      ko "index temporaire impossible à générer"
      echo "❌ FAIL"
      exit 1
    fi
    cycle_idx="$index_tmp"
  fi

  # Same read-only capability gate for CI and both agent quality gates.
  # Mêmes gardes que la détection de cycles ci-dessous : en mode write l'échec du
  # build d'index est toléré (`|| true`), donc `$cycle_idx` peut manquer — absence
  # d'index et absence de jq sont des environnements dégradés, pas des maillages
  # invalides. Sans ces gardes, `check-features.sh` sortait 1 sans `❌ FAIL`.
  if [[ -f "$script_dir/check-utility-capabilities.sh" && -f "$cycle_idx" ]] \
    && command -v jq >/dev/null 2>&1; then
    if ! bash "$script_dir/check-utility-capabilities.sh" --index "$cycle_idx"; then
      ko "capacités techniques : déclarations invalides (détail ci-dessus)"
      discard_index_tmp
      echo "❌ FAIL"
      exit 1
    fi
  fi

  # Liens vers les règles métier (workflow/knowledge-business-rule-links) :
  # forme invalide signalée, jamais bloquante, depuis l'index seul (ni hub ni
  # dépôt voisin). Les URI feature:// suivent la règle unique de _knowledge.sh.
  # knowledge_parts (workflow/knowledge-reference-repo-routing) : liens
  # feature:// seulement, sur une fiche reference ou contract ; ailleurs le
  # champ est ignoré par knowledge copies, donc signalé.
  if [[ -f "$cycle_idx" ]] && command -v jq >/dev/null 2>&1; then
    feature_uri_jq=""
    if [[ -f "$script_dir/_knowledge.sh" ]]; then
      # shellcheck source=_knowledge.sh
      feature_uri_jq="$(. "$script_dir/_knowledge.sh" && printf '%s' "$KNOWLEDGE_FEATURE_URI_JQ")"
    fi
    [[ -n "$feature_uri_jq" ]] || feature_uri_jq='def feature_uri_parts: {kind: "unknown"};'
    while IFS= read -r link_warning; do
      [[ -n "$link_warning" ]] && warn "$link_warning"
    done < <(jq -r "$feature_uri_jq"'
      .features[] as $f | ($f.external_refs // {}) as $r | select(($r | type) == "object")
      | ("knowledge_applies", "knowledge_proposes", "knowledge_not_copy", "knowledge_parts") as $k
      | ($r[$k] // null) as $v | select($v != null)
      | if $k == "knowledge_parts" and $f.type != "reference" and $f.type != "contract"
           and ($v | if type == "array" then length > 0 elif type == "string" then (gsub("[\\[\\]\\s]"; "") != "") else true end) then
          "\($f.path) : external_refs.knowledge_parts ignoré : seule une fiche de type reference ou contract déclare des parts"
        elif ($v | type) != "string" and ($v | type) != "array" then
          "\($f.path) : external_refs.\($k) : liste de liens attendue (\($v | type) trouvé)"
        else
          (if ($v | type) == "array" then $v[] else ($v | ltrimstr("[") | rtrimstr("]") | split(",")[]) end)
          | if type != "string" then "\($f.path) : external_refs.\($k) : chaque lien doit être une chaîne"
            else gsub("^[\\s\"]+|[\\s\"]+$"; "") as $u
              | select($u != "")
              | if $k == "knowledge_parts" and ($u | test("^feature://") | not) then
                  "\($f.path) : external_refs.knowledge_parts : « \($u) » n'"'"'est pas une part (feature://[<dépôt>/]<scope>/<id> attendu)"
                elif ($u | test("^feature://")) then
                  (if ($u | feature_uri_parts | .kind) == "invalid"
                   then "\($f.path) : external_refs.\($k) : lien feature mal formé « \($u) » (feature://[<dépôt>/]<scope>/<id>, segments en minuscules)"
                   else empty end)
                elif ($u | test("^knowledge://[^/\\s]+/[^/\\s]+$")) then empty
                elif ($u | test("^knowledge://")) then
                  "\($f.path) : external_refs.\($k) : lien « \($u) » mal formé (knowledge://<projet>/<id> attendu)"
                elif ($u | test("^[a-z][a-z0-9+.-]*://")) then
                  "\($f.path) : external_refs.\($k) : « \($u) » n'"'"'est pas un lien de règle (knowledge:// ou feature:// attendu)"
                elif ($u | test("^[^/:\\s]+/[^/\\s]+$")) then empty
                else "\($f.path) : external_refs.\($k) : lien « \($u) » mal formé (knowledge://<projet>/<id> ou feature://[<dépôt>/]<scope>/<id> attendu)" end
            end
        end' "$cycle_idx" 2>/dev/null)
  fi

  # En-têtes longs (workflow/knowledge-business-rule-links, « Champs d'en-tête ») :
  # une seule ligne pour tout le maillage, jamais bloquante. jq compte des caractères,
  # quelle que soit la langue du poste.
  if [[ -f "$cycle_idx" ]] && command -v jq >/dev/null 2>&1; then
    long_fields="$(jq -r '
      [ .features[] as $f | ("step", "resume_hint") as $k
        | (($f.progress // {})[$k] // "" | tostring | length) as $n | select($n > 200)
        | "\($f.scope)/\($f.id) \($k) \($n)" ]
      | if length > 0 then "\(length) champ(s) progress de plus de 200 caractères (détail au journal) : " + join(", ") else empty end
    ' "$cycle_idx" 2>/dev/null || true)"
    [[ -z "$long_fields" ]] || warn "$long_fields"
  fi

  # Détection des cycles dans depends_on (via l'index JSON)
  if [[ -f "$cycle_idx" ]] && command -v jq >/dev/null 2>&1; then
    # Tri topologique de Kahn (point fixe) : O(V+E), sans récursion. L'ancienne
    # DFS ré-explorait chaque nœud une fois par chemin → coût exponentiel sur un
    # DAG en diamant (audit A13 ; mesure : k=20 ≈ 76s, k≥22 timeout). On résout
    # itérativement tout nœud dont toutes les deps sont déjà résolues ; le reste
    # est impliqué dans un cycle. Arête pendante ignorée (filtrée aux nœuds
    # existants) : ce n'est pas un cycle (contrat cycle-detection).
    # Fermeture en cas d'erreur : un jq en échec (index illisible, processus
    # interrompu) ne doit jamais se lire comme « aucun cycle ».
    if ! cycle=$(jq -r '
      (.features | map({key: (.scope + "/" + .id), value: (.depends_on // [])}) | from_entries) as $graph
      | ($graph | keys) as $nodes
      | ($graph | map_values(map(select(. as $d | $nodes | index($d))))) as $g
      | ({ resolved: [], changed: true }
         | until(.changed == false;
             . as $st
             | [ $nodes[]
                 | select((. as $n | $st.resolved | index($n)) | not)
                 | select(($g[.] // []) | all(. as $d | $st.resolved | index($d))) ] as $newly
             | { resolved: ($st.resolved + $newly), changed: (($newly | length) > 0) })
         | .resolved) as $resolved
      | [ $nodes[] | select((. as $n | $resolved | index($n)) | not) ]
      | if (length > 0) then (sort | join(", ")) else empty end
    ' "$cycle_idx" 2>/dev/null); then
      ko "détection des cycles impossible : jq a échoué sur l'index"
      discard_index_tmp
      echo "❌ FAIL"
      exit 1
    fi
    if [[ -n "$cycle" ]]; then
      ko "cycle détecté dans depends_on (features impliquées) : $cycle"
      discard_index_tmp
      echo "❌ FAIL"
      exit 1
    fi
  fi
  discard_index_tmp

  check_progressive_indexes
  echo "✅ PASS"
  exit 0
else
  echo "❌ FAIL"
  exit 1
fi
