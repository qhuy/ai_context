#!/bin/bash
# _lib.sh — Helpers partagés pour les scripts .ai/scripts/* (ai_context).
#
# Sourcé par les scripts :
#   . "$(dirname "$0")/_lib.sh"
#
# Expose :
#   require_cmd <bin...>        — échoue si une commande manque (stderr + exit 1)
#   log_debug "msg"             — stderr si $AI_CONTEXT_DEBUG=1, sinon silencieux
#   enable_globstar             — active ** (bash ≥4) ou no-op (bash 3.2 macOS)
#   is_canonical_feature_doc <path> [features_root]
#                               — 0 pour une fiche <scope>/<id>.md, hors docs réservés
#   is_feature_worklog <path> [features_root]
#                               — 0 pour un worklog <scope>/<id>.worklog.md
#   find_feature_docs [features_root]
#                               — émet les fiches canoniques en NUL, ordre find
#   feature_docs_newer_than <features_root> <reference>
#                               — 0 si une fiche canonique est plus récente ;
#                                 pour .feature-index.json, utilise le témoin
#                                 .feature-index.checked lorsqu'il existe
#   feature_index_is_fresh <features_root> <index> <checked> <repo_root>
#                               — 0 si témoin, chemins et mtimes sont cohérents
#   with_index_lock <cmd...>    — acquiert un verrou exclusif (portable)
#   path_matches_touch <path> <touch>
#                               — 0 si un chemin repo matche une entrée touches:
#   features_matching_path <index> <path>
#                               — liste scope/id/path des features couvrant un path via touches
#   features_matching_shared_path <index> <path>
#                               — liste scope/id/path des features liées via touches_shared
#   features_related_to_path <index> <path>
#                               — liste kind/scope/id/path (direct|shared)
#   STATUS_ENUM                 — liste des status valides (space-separated)
#   PHASE_ENUM                  — liste des progress.phase valides (space-separated)
#   is_valid_status "s"         — 0 si valide, 1 sinon
#   is_valid_phase "p"          — 0 si valide, 1 sinon
#   ACCURACY_ENUM               — liste des accuracy valides, par gravité décroissante
#   is_valid_accuracy "a"       — 0 si valide, 1 sinon
#
# Source de vérité unique : .ai/schema/feature.schema.json
# Les énums sont dérivés à l'init via jq (fallback hardcodé si schema absent).

AI_CONTEXT_DOCS_ROOT="${AI_CONTEXT_DOCS_ROOT:-.docs}"
AI_CONTEXT_FEATURES_DIR="$AI_CONTEXT_DOCS_ROOT/features"
AI_CONTEXT_SCHEMA_FILE="${AI_CONTEXT_SCHEMA_FILE:-.ai/schema/feature.schema.json}"

# ─── Windows (Git Bash, MSYS2, Cygwin) : programmes natifs ──────────────────
# jq et git y sont des programmes Windows, avec deux pièges :
#   - jq ouvre stdout en mode texte et termine chaque ligne par CRLF : les boucles
#     `read` de ces scripts prendraient le retour chariot pour du contenu (plan de
#     matchers vide, chemin jamais reconnu). `-b` rétablit le mode binaire ;
#   - le shell réécrit tout argument qui ressemble à un chemin POSIX. C'est voulu
#     pour un fichier (`/tmp/x`), jamais pour un texte : `--arg p /c/depot/` devient
#     `C:/depot/`, `git show origin/main:.docs/x.md` devient `origin\main;.docs\x.md`
#     et la fiche semble absente. MSYS2_ARG_CONV_EXCL (débuts d'arguments à laisser
#     intacts, séparés par `;`) protège ces textes-là, et eux seuls.
# Les fonctions sont limitées à ces environnements pour ne rien changer ailleurs, et
# posées seulement si le programme existe, afin que `require_cmd` garde son diagnostic.
# Un `jq` natif n'ouvre pas non plus /dev/fd/N : ne pas lui donner `<(…)` en fichier.

# _aic_conv_excl_add <texte> — ajoute le début du texte à _aic_excl. 64 caractères
# suffisent : la comparaison porte sur le début, et l'environnement reste petit.
_aic_conv_excl_add() {
  local _ace_t="${1%%;*}"
  [[ -z "$_ace_t" ]] || _aic_excl="${_aic_excl:+$_aic_excl;}${_ace_t:0:64}"
}

# _aic_jq_native <arguments de jq…> — un fichier garde sa conversion ; il n'est converti
# ici (cygpath, un processus) que si un texte protégé en est le début.
_aic_jq_native() {
  local _aic_excl="${MSYS2_ARG_CONV_EXCL:-}" _ajn_filter=0 _ajn_i _ajn_p _ajn_rest
  local -a _ajn_a=() _ajn_files=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --arg|--argjson)
        case "${3:-}" in */*) _aic_conv_excl_add "$3" ;; esac
        _ajn_a+=("${@:1:3}"); shift "$(($# < 3 ? $# : 3))" ;;
      --slurpfile|--rawfile)
        _ajn_a+=("${@:1:3}"); _ajn_files+=($((${#_ajn_a[@]} - 1)))
        shift "$(($# < 3 ? $# : 3))" ;;
      -f|--from-file|-L|--indent)
        [[ "$1" != -f && "$1" != --from-file ]] || _ajn_filter=1
        _ajn_a+=("${@:1:2}"); shift "$(($# < 2 ? $# : 2))" ;;
      --args|--jsonargs)
        for _ajn_p in "$@"; do case "$_ajn_p" in */*) _aic_conv_excl_add "$_ajn_p" ;; esac; done
        _ajn_a+=("$@"); break ;;
      -*) _ajn_a+=("$1"); shift ;;
      *)
        if [[ "$_ajn_filter" -eq 0 ]]; then
          _ajn_filter=1
          case "$1" in */*) _aic_conv_excl_add "$1" ;; esac
          _ajn_a+=("$1")
        else
          _ajn_a+=("$1"); _ajn_files+=($((${#_ajn_a[@]} - 1)))
        fi
        shift ;;
    esac
  done
  if [[ -n "$_aic_excl" ]]; then
    for _ajn_i in ${_ajn_files[@]+"${_ajn_files[@]}"}; do
      [[ "${_ajn_a[$_ajn_i]}" == /* ]] || continue
      _ajn_rest="$_aic_excl;"
      while [[ -n "$_ajn_rest" ]]; do
        _ajn_p="${_ajn_rest%%;*}"; _ajn_rest="${_ajn_rest#*;}"
        [[ -n "$_ajn_p" ]] || continue
        if [[ "$_ajn_p" == '*' || "${_ajn_a[$_ajn_i]}" == "$_ajn_p"* ]]; then
          _ajn_a[$_ajn_i]="$(cygpath -m "${_ajn_a[$_ajn_i]}")"
          break
        fi
      done
    done
    MSYS2_ARG_CONV_EXCL="$_aic_excl" command jq -b "${_ajn_a[@]}"
  else
    command jq -b "${_ajn_a[@]}"
  fi
}

# _aic_git_native <arguments de git…> — protège `révision:chemin`, `source:cible`, les
# motifs `:(glob)…` et les messages ; un chemin absolu ou une option reste converti. Le shell
# laisse tel quel un chemin qui contient une apostrophe ou un crochet : il est converti ici.
_aic_git_native() {
  local _aic_excl="${MSYS2_ARG_CONV_EXCL:-}" _agn_p
  local -a _agn_a=()
  for _agn_p in "$@"; do
    case "$_agn_p" in
      /*[\'\`\[\]]*) [[ ! -e "$_agn_p" && ! -d "${_agn_p%/*}" ]] || _agn_p="$(cygpath -m "$_agn_p")" ;;
      /*|-*|[A-Za-z]:[\\/]*) ;;
      *:*) _aic_conv_excl_add "$_agn_p" ;;
    esac
    _agn_a+=("$_agn_p")
  done
  if [[ -n "$_aic_excl" ]]; then
    MSYS2_ARG_CONV_EXCL="$_aic_excl" command git "${_agn_a[@]}"
  else
    command git ${_agn_a[@]+"${_agn_a[@]}"}
  fi
}

case "${OSTYPE:-}" in
  msys*|cygwin*)
    if command -v jq >/dev/null 2>&1; then jq() { _aic_jq_native "$@"; }; fi
    if command -v git >/dev/null 2>&1; then git() { _aic_git_native "$@"; }; fi
    ;;
esac

# ─── Outils sans sous-processus (hooks à délai court) ───────────────────────
# Sous Git Bash (Windows), lancer un processus coûte de 0,2 à 5 s sur certains
# postes (mesuré le 2026-12-12) : un hook d'édition borné à 3 s n'en tient que
# quelques-uns. Les fonctions `_aic_*_to` rendent leur résultat dans la variable
# nommée en premier argument (printf -v), sans substitution de commande. Toutes
# restent compatibles Bash 3.2 : une voie propre à un bash récent garde un repli
# qui lance la même commande qu'avant.

# _aic_bash_at_least <majeure> <mineure>
_aic_bash_at_least() {
  [[ "${BASH_VERSINFO[0]}" -gt "$1" ]] && return 0
  [[ "${BASH_VERSINFO[0]}" -eq "$1" && "${BASH_VERSINFO[1]}" -ge "$2" ]]
}

# _aic_dirname_to <var> <chemin> — même résultat que dirname(1).
_aic_dirname_to() {
  local _adn_p="$2"
  while [[ "$_adn_p" == */ && "$_adn_p" != / ]]; do _adn_p="${_adn_p%/}"; done
  case "$_adn_p" in
    /) ;;
    */*)
      _adn_p="${_adn_p%/*}"
      while [[ "$_adn_p" == */ && "$_adn_p" != / ]]; do _adn_p="${_adn_p%/}"; done
      [[ -n "$_adn_p" ]] || _adn_p=/
      ;;
    *) _adn_p=. ;;
  esac
  printf -v "$1" '%s' "$_adn_p"
}

# _aic_abs_dir_to <var> <dossier> — même résultat que "$(cd <dossier> && pwd)" :
# chemin logique (liens symboliques conservés, `..` résolu sur le texte, comme
# `cd -L`). Code 1 si le dossier n'existe pas ou si le chemin contient `..` :
# `cd -L` retombe alors parfois sur le chemin physique, que seul `cd` sait
# reproduire ; l'appelant garde sa commande d'origine.
_aic_abs_dir_to() {
  local _aad_p="$2" _aad_seg _aad_out=""
  [[ -n "$_aad_p" && -d "$_aad_p" ]] || return 1
  case "/$_aad_p/" in */../*) return 1 ;; esac
  # Hook lancé par git sous Windows : chemin ou PWD de la forme `C:/depot`, que seul `cd` traduit.
  case "$_aad_p" in [A-Za-z]:*) return 1 ;; esac
  [[ "$_aad_p" == /* ]] || _aad_p="${PWD%/}/$_aad_p"
  # `//` initial : racine distincte sous Cygwin/MSYS, laissée à `cd`.
  [[ "$_aad_p" == //* || "$_aad_p" != /* ]] && return 1
  _aad_p="$_aad_p/"
  while [[ -n "$_aad_p" ]]; do
    _aad_seg="${_aad_p%%/*}"
    _aad_p="${_aad_p#*/}"
    case "$_aad_seg" in
      ''|.) ;;
      *) _aad_out="$_aad_out/$_aad_seg" ;;
    esac
  done
  printf -v "$1" '%s' "${_aad_out:-/}"
}

# _aic_script_dirs_to <var_script_dir> <var_repo_root> <$0> — dossier du script
# appelant et racine du dépôt (deux niveaux au-dessus), comme
# "$(cd "$(dirname "$0")" && pwd)" et "$(cd "$script_dir/../.." && pwd)".
_aic_script_dirs_to() {
  local _asd_dir _asd_root
  _aic_dirname_to _asd_dir "$3"
  _aic_abs_dir_to _asd_dir "$_asd_dir" || _asd_dir="$(cd "$(dirname "$3")" && pwd)"
  _aic_dirname_to _asd_root "$_asd_dir"
  _aic_dirname_to _asd_root "$_asd_root"
  [[ -d "$_asd_root" ]] || _asd_root="$(cd "$_asd_dir/../.." && pwd)"
  printf -v "$1" '%s' "$_asd_dir"
  printf -v "$2" '%s' "$_asd_root"
}

# _aic_byte_len_to <var> <texte> — longueur en octets, comme `wc -c`.
_aic_byte_len_to() {
  local LC_ALL=C
  printf -v "$1" '%d' "${#2}"
}

# _aic_read_file_to <var> <fichier> [octets_max] — contenu brut (fins de ligne
# conservées), au plus <octets_max> octets, comme `cat` ou `head -c`. Bash 4.1 et
# plus : `read -N`, sans processus. Code 1 si le fichier est illisible.
_aic_read_file_to() {
  local _arf_v="" _arf_max="${3:-}"
  [[ -f "$2" && -r "$2" ]] || return 1
  if _aic_bash_at_least 4 1; then
    local LC_ALL=C
    IFS= read -r -d '' -N "${_arf_max:-100000000}" _arf_v < "$2" || true
  elif [[ -n "$_arf_max" ]]; then
    _arf_v="$(LC_ALL=C head -c "$_arf_max" "$2" 2>/dev/null; printf x)"
    _arf_v="${_arf_v%x}"
  else
    _arf_v="$(cat "$2" 2>/dev/null; printf x)"
    _arf_v="${_arf_v%x}"
  fi
  printf -v "$1" '%s' "$_arf_v"
}

# _aic_epoch_to <var> — secondes depuis l'époque, comme `date +%s`.
_aic_epoch_to() {
  if _aic_bash_at_least 4 2; then
    printf -v "$1" '%(%s)T' -1
  else
    printf -v "$1" '%s' "$(date +%s 2>/dev/null || echo 0)"
  fi
}

# _aic_now_utc_to <var> — horodatage UTC au format de
# `date -u +%Y-%m-%dT%H:%M:%SZ`. TZ n'est changé que pour ce printf.
_aic_now_utc_to() {
  if _aic_bash_at_least 4 2; then
    TZ=UTC0 printf -v "$1" '%(%Y-%m-%dT%H:%M:%SZ)T' -1
  else
    printf -v "$1" '%s' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  fi
}

# _aic_physical_dir_to <var> <dossier> — comme "$(cd <dossier> && pwd -P)", sans
# sous-shell : `cd -P` dans le shell courant, dossier courant rétabli ensuite.
_aic_physical_dir_to() {
  local _apd_here="$PWD" _apd_dir OLDPWD="${OLDPWD:-}"
  CDPATH= builtin cd -P -- "$2" 2>/dev/null || return 1
  _apd_dir="$PWD"
  CDPATH= builtin cd -- "$_apd_here" 2>/dev/null || true
  printf -v "$1" '%s' "$_apd_dir"
}

# _aic_sanitize_state_token_to <var> <texte> — même résultat que
# sanitize_state_token ; texte hors ASCII imprimable : sanitize_state_token
# lui-même (tr dépend alors de la locale).
_aic_sanitize_state_token_to() {
  local LC_ALL=C _ast_t
  if [[ "$2" == *[![:print:]]* ]]; then
    printf -v "$1" '%s' "$(sanitize_state_token "$2")"
    return 0
  fi
  _ast_t="${2//[![:alnum:]._-]/_}"
  _ast_t="${_ast_t:0:120}"
  case "$_ast_t" in
    .|..) _ast_t="_$_ast_t" ;;
  esac
  printf -v "$1" '%s' "$_ast_t"
}

# _aic_repo_rel_path_to <var> <racine> <chemin> — chemin relatif au dépôt.
# Chemin sous "<racine>/" : préfixe retiré (comportement historique). Chemin
# Windows (C:\…, C:/…, \\serveur\…), que Claude Code transmet sous
# Git Bash : ses dossiers parents sont comparés à la racine (test -ef, qui
# compare les fichiers eux-mêmes) et le premier égal est retiré. Tout autre
# chemin est rendu tel quel, comme avant.
_aic_repo_rel_path_to() {
  local _arr_root="$2" _arr_path="$3" _arr_norm _arr_prefix _arr_rest _arr_comp
  case "$_arr_path" in
    "$_arr_root"/*)
      printf -v "$1" '%s' "${_arr_path#"$_arr_root/"}"
      return 0
      ;;
    # Remplacement sans guillemets ni & : même résultat de Bash 3.2 à 5.x.
    [A-Za-z]:[\\/]*|[\\][\\]*) _arr_norm="${_arr_path//\\//}" ;;
    *)
      printf -v "$1" '%s' "$_arr_path"
      return 0
      ;;
  esac
  case "$_arr_norm" in
    [A-Za-z]:/*) _arr_prefix="${_arr_norm:0:3}"; _arr_rest="${_arr_norm:3}" ;;
    *)
      # Partage réseau : la comparaison commence à //serveur/partage.
      _arr_rest="${_arr_norm#//}"
      _arr_comp="${_arr_rest%%/*}"
      [[ "$_arr_rest" == */* ]] && _arr_rest="${_arr_rest#*/}" || _arr_rest=""
      _arr_prefix="//$_arr_comp/${_arr_rest%%/*}"
      [[ "$_arr_rest" == */* ]] && _arr_rest="${_arr_rest#*/}" || _arr_rest=""
      if [[ -n "$_arr_rest" && "$_arr_prefix" -ef "$_arr_root" ]]; then
        printf -v "$1" '%s' "$_arr_rest"
        return 0
      fi
      _arr_prefix="$_arr_prefix/"
      ;;
  esac
  while [[ "$_arr_rest" == */* ]]; do
    _arr_comp="${_arr_rest%%/*}"
    _arr_rest="${_arr_rest#*/}"
    [[ -n "$_arr_comp" ]] || continue
    _arr_prefix="$_arr_prefix$_arr_comp"
    if [[ -n "$_arr_rest" && "$_arr_prefix" -ef "$_arr_root" ]]; then
      printf -v "$1" '%s' "$_arr_rest"
      return 0
    fi
    _arr_prefix="$_arr_prefix/"
  done
  printf -v "$1" '%s' "$_arr_path"
}

# _aic_hook_payload_read <json> — tool_name, chemin visé et session d'un payload
# de hook, en un seul jq (au lieu d'un par champ) : _AIC_HP_TOOL_NAME,
# _AIC_HP_TARGET (`.tool_input.file_path // .tool_input.path // ""`),
# _AIC_HP_FILE_PATH (`.tool_input.file_path // ""`), _AIC_HP_SESSION_ID. Valeurs
# séparées par NUL : un chemin garde ses tabulations et retours à la ligne.
# Code 1 si jq refuse le texte (les champs restent vides).
_aic_hook_payload_read() {
  local -a _ahr_v=()
  local _ahr_x _ahr_rc=0
  _AIC_HP_TOOL_NAME="" _AIC_HP_TARGET="" _AIC_HP_FILE_PATH="" _AIC_HP_SESSION_ID=""
  while IFS= read -r -d '' _ahr_x; do
    _ahr_v+=("$_ahr_x")
  done < <(printf '%s' "$1" | jq -j '
    [(.tool_name // ""), (.tool_input.file_path // .tool_input.path // ""),
     (.tool_input.file_path // ""), (.session_id // "")]
    | map(tostring) | map(. + "\u0000") | add' 2>/dev/null || printf 'x')
  # Quatre champs exactement, sinon jq a échoué (marqueur `x` sans NUL).
  [[ "${#_ahr_v[@]}" -eq 4 ]] || _ahr_rc=1
  if [[ "$_ahr_rc" -eq 0 ]]; then
    _AIC_HP_TOOL_NAME="${_ahr_v[0]}" _AIC_HP_TARGET="${_ahr_v[1]}"
    _AIC_HP_FILE_PATH="${_ahr_v[2]}" _AIC_HP_SESSION_ID="${_ahr_v[3]}"
  fi
  return "$_ahr_rc"
}

_aic_dirname_to _ai_context_lib_dir "${BASH_SOURCE[0]}"
_aic_abs_dir_to _ai_context_lib_dir "$_ai_context_lib_dir" \
  || _ai_context_lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$_ai_context_lib_dir/_vcs.sh" ]]; then
  # shellcheck source=_vcs.sh
  . "$_ai_context_lib_dir/_vcs.sh"
else
  # Fallback pour fixtures historiques qui copient _lib.sh seul.
  vcs_provider() { echo "git"; }
  vcs_root() { git rev-parse --show-toplevel 2>/dev/null || pwd; }
  vcs_has_staging_area() { return 0; }
  vcs_staged_label() { echo "staged"; }
  vcs_changes_label() { echo "working tree"; }
  vcs_pending_paths() {
    local field status path consume_old=0
    local -a paths=()
    # Lire d'abord, écrire ensuite (voir _vcs_git_status_paths dans _vcs.sh).
    while IFS= read -r -d '' field; do
      if [[ $consume_old -eq 1 ]]; then
        consume_old=0
        continue
      fi
      status="${field:0:2}"
      path="${field:3}"
      case "${status:0:1}" in
        R|C) consume_old=1 ;;
      esac
      [[ -n "$path" ]] && paths+=("$path")
    done < <(git status --porcelain=v1 -z --untracked-files=all 2>/dev/null)
    [[ ${#paths[@]} -gt 0 ]] || return 0
    printf '%s\n' "${paths[@]}" | sort -u
  }
  vcs_staged_paths() { git diff --cached --name-only --no-renames 2>/dev/null || true; }
  vcs_diff_paths() {
    local base_ref="${1:-HEAD~1}"
    local head_ref="${2:-HEAD}"
    git diff --name-only "$base_ref...$head_ref" 2>/dev/null \
      || git diff --name-only "$base_ref" "$head_ref" 2>/dev/null \
      || true
  }
  vcs_ref_exists() { git rev-parse --verify "$1" >/dev/null 2>&1; }
  vcs_path_ts() { git log -1 --format=%ct -- "$1" 2>/dev/null | sed -n 1p; }
  vcs_paths_latest_ts() { git log -1 --format=%ct -- "$@" 2>/dev/null | sed -n 1p; }
fi

# Lit un enum depuis le schema JSON via jq. Fallback hardcodé si schema/jq absent.
# Usage : read_schema_enum <jq-path> <fallback>
# Ex.   : read_schema_enum '.properties.status.enum' "draft active done deprecated archived"
read_schema_enum() {
  local jq_path="$1"
  local fallback="$2"
  if [[ -f "$AI_CONTEXT_SCHEMA_FILE" ]] && command -v jq >/dev/null 2>&1; then
    local out
    out=$(jq -r "$jq_path | join(\" \")" "$AI_CONTEXT_SCHEMA_FILE" 2>/dev/null || true)
    if [[ -n "$out" && "$out" != "null" ]]; then
      echo "$out"
      return 0
    fi
  fi
  echo "$fallback"
}

# Les quatre listes du schéma sont lues par un seul jq (au lieu d'un par liste),
# avec le même résultat que read_schema_enum pour chacune, repli compris. Un
# hook qui ne valide rien pose AI_CONTEXT_LAZY_SCHEMA_ENUMS=1 avant de charger
# cette bibliothèque : la lecture attend alors le premier is_valid_*, et les
# variables gardent d'ici là leur valeur par défaut (jamais indéfinies).
STATUS_ENUM='draft planned active done deprecated archived'
PHASE_ENUM='spec implement test review done blocked'
TYPE_ENUM='feature contract workflow reference'
# Exactitude d'une référence de règle métier (core/feature-reference-lifecycle-accuracy),
# par ordre de gravité décroissante.
ACCURACY_ENUM='conflict to_validate to_propagate aligned'
_AIC_SCHEMA_ENUMS_LOADED=""
_aic_schema_enums_load() {
  _AIC_SCHEMA_ENUMS_LOADED=1
  { [[ -f "$AI_CONTEXT_SCHEMA_FILE" ]] && command -v jq >/dev/null 2>&1; } || return 0
  local _ase_out _ase_part _ase_var
  # Une liste illisible (absente, pas un tableau de textes) donne une ligne vide,
  # donc son défaut, comme l'échec du jq dédié de read_schema_enum.
  _ase_out=$(jq -r '
    def enum(f): (try (f | join(" ")) catch "") // "" | gsub("\n"; " ");
    enum(.properties.status.enum), enum(.properties.progress.properties.phase.enum),
    enum(.properties.type.enum), enum(.properties.accuracy.enum)
  ' "$AI_CONTEXT_SCHEMA_FILE" 2>/dev/null) || return 0
  _ase_out+=$'\n'
  for _ase_var in STATUS_ENUM PHASE_ENUM TYPE_ENUM ACCURACY_ENUM; do
    _ase_part="${_ase_out%%$'\n'*}"
    _ase_out="${_ase_out#*$'\n'}"
    if [[ -n "$_ase_part" && "$_ase_part" != "null" ]]; then
      printf -v "$_ase_var" '%s' "$_ase_part"
    fi
  done
  return 0
}
_aic_schema_enums_ensure() {
  [[ -n "$_AIC_SCHEMA_ENUMS_LOADED" ]] || _aic_schema_enums_load
}
[[ "${AI_CONTEXT_LAZY_SCHEMA_ENUMS:-0}" == "1" ]] || _aic_schema_enums_load

# Retourne la liste JSON des status visibles dans le reminder.
# Par défaut : active + draft (les features en cours / à venir).
# Précédence : AI_CONTEXT_SHOW_ALL_STATUS=1 (tous les status) > context.show_statuses
# de .ai/config.yml > défaut codé. Le fallback '?' (status absent) reste toujours
# visible pour ne rien masquer par accident si le frontmatter est incomplet.
# Lecture via yq uniquement (comme read_config) : sans yq ou sans clé, on retombe
# silencieusement sur le défaut — aucun parseur YAML supplémentaire ajouté ici.
visible_statuses_jq() {
  if [[ "${AI_CONTEXT_SHOW_ALL_STATUS:-0}" == "1" ]]; then
    echo '["draft","active","done","deprecated","archived","?"]'
    return 0
  fi

  local config_file="${AI_CONTEXT_CONFIG_FILE:-.ai/config.yml}"
  if [[ -f "$config_file" ]] && command -v yq >/dev/null 2>&1; then
    local configured
    configured=$(yq -o=json -I=0 '.context.show_statuses' "$config_file" 2>/dev/null || true)
    # Ne retenir qu'un tableau JSON non vide ; sinon défaut.
    if [[ -n "$configured" && "$configured" != "null" && "$configured" == \[*\] && "$configured" != "[]" ]]; then
      echo "$configured"
      return 0
    fi
  fi

  echo '["active","draft","?"]'
}

require_cmd() {
  local missing=()
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || missing+=("$c")
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "❌ Dépendance(s) manquante(s) : ${missing[*]}" >&2
    echo "   Installe-les et relance. Sur macOS : brew install ${missing[*]}" >&2
    exit 1
  fi
}

log_debug() {
  [[ "${AI_CONTEXT_DEBUG:-0}" == "1" ]] || return 0
  echo "[debug $(basename "${BASH_SOURCE[1]:-$0}")] $*" >&2
}

enable_globstar() {
  shopt -s globstar 2>/dev/null || true
}

# Valide la forme exacte <features_root>/<scope>/<fichier>.md. Les noms réservés
# sont classifiés séparément afin que tous les scanners, migrateurs et hooks
# partagent le même contrat au lieu de maintenir leurs propres exclusions find.
_feature_mesh_depth2_md() {
  local file_path="${1#./}"
  local features_root="${2:-$AI_CONTEXT_FEATURES_DIR}"
  local rel scope name

  features_root="${features_root%/}"
  features_root="${features_root#./}"
  case "$file_path" in
    "$features_root"/*) rel="${file_path#"$features_root"/}" ;;
    *) return 1 ;;
  esac

  case "$rel" in
    */*) ;;
    *) return 1 ;;
  esac
  scope="${rel%%/*}"
  name="${rel#*/}"
  [[ -n "$scope" && -n "$name" && "$name" != */* && "$name" == *.md ]]
}

is_feature_worklog() {
  local file_path="$1"
  local features_root="${2:-$AI_CONTEXT_FEATURES_DIR}"
  _feature_mesh_depth2_md "$file_path" "$features_root" || return 1
  [[ "${file_path##*/}" == *.worklog.md ]]
}

is_reserved_feature_doc() {
  local file_path="${1#./}"
  local features_root="${2:-$AI_CONTEXT_FEATURES_DIR}"
  local name
  features_root="${features_root%/}"
  features_root="${features_root#./}"
  case "$file_path" in
    "$features_root"/index.md|"$features_root"/log.md) return 0 ;;
  esac
  _feature_mesh_depth2_md "$file_path" "$features_root" || return 1
  name="${file_path##*/}"
  case "$name" in
    index.md|log.md|*.worklog.md) return 0 ;;
  esac
  return 1
}

is_canonical_feature_doc() {
  local file_path="$1"
  local features_root="${2:-$AI_CONTEXT_FEATURES_DIR}"
  _feature_mesh_depth2_md "$file_path" "$features_root" || return 1
  ! is_reserved_feature_doc "$file_path" "$features_root"
}

# Sortie NUL pour conserver les espaces et caractères spéciaux usuels.
# Les retours ligne dans les noms restent hors contrat, comme pour l'index JSON.
# Préfiltre find : journaux, index.md et log.md sont réservés (is_reserved_feature_doc) ;
# les écarter dès find divise par deux les appels de fonction par fichier, même résultat.
find_feature_docs() {
  local features_root="${1:-$AI_CONTEXT_FEATURES_DIR}"
  local file_path
  [[ -d "$features_root" ]] || return 0
  # find en amont d'un tube, pas en substitution de processus : la boucle qui écrit n'a
  # ainsi aucun enfant. Avec Bash 3.2, la fin d'un enfant pendant une écriture dans un
  # tube la fait échouer (« Interrupted system call ») : une fiche disparaissait de la
  # liste, sans message sous `set -e`. Une erreur de find reste ignorée, comme avant.
  { find "$features_root" -mindepth 2 -maxdepth 2 -type f -name '*.md' \
    ! -name '*.worklog.md' ! -name 'index.md' ! -name 'log.md' -print0 2>/dev/null || true; } \
    | while IFS= read -r -d '' file_path; do
      if is_canonical_feature_doc "$file_path" "$features_root"; then
        printf '%s\0' "$file_path"
      fi
    done
}

feature_docs_newer_than() {
  local features_root="$1"
  local reference="$2"
  local file_path
  [[ -e "$reference" ]] || return 0
  if [[ "${reference##*/}" == ".feature-index.json" ]]; then
    local freshness_file="${reference%.feature-index.json}.feature-index.checked"
    if [[ -f "$freshness_file" ]]; then
      reference="$freshness_file"
    fi
  fi
  [[ -d "$features_root" ]] || return 1
  # Bash 3.2 compare -nt à la seconde sur macOS. find -newer conserve la
  # précision du filesystem et évite un sous-processus par fiche.
  while IFS= read -r -d '' file_path; do
    if is_canonical_feature_doc "$file_path" "$features_root"; then
      return 0
    fi
  done < <(find "$features_root" -mindepth 2 -maxdepth 2 -type f -name '*.md' -newer "$reference" -print0 2>/dev/null)
  return 1
}

# Compare le jeu courant des chemins canoniques au manifeste stocké dans le
# témoin volatil. Un témoin v1.1.0 vide force une reconstruction unique.
feature_index_paths_match() {
  local features_root="$1"
  local checked_file="$2"
  local repo_root="$3"
  local current_paths indexed_paths file_path rel

  [[ -f "$checked_file" ]] || return 1
  indexed_paths=$(jq -ce '
    if type == "array" and all(.[]; type == "string")
    then sort
    else error("manifeste de chemins absent ou invalide")
    end
  ' "$checked_file" 2>/dev/null) || return 1

  # Liste bâtie dans une variable, sans écriture : avec Bash 3.2, une boucle qui
  # écrit dans un tube pendant que son propre processus enfant se termine perd son
  # écriture (« Interrupted system call »). Un sous-processus de moins qu'avant.
  current_paths=""
  while IFS= read -r -d '' file_path; do
    rel="${file_path#"$repo_root/"}"
    current_paths+="$rel"$'\n'
  done < <(find_feature_docs "$features_root")
  current_paths=$(printf '%s' "$current_paths" | jq -Rcs '
    split("\n") | map(select(length > 0)) | sort
  ')

  [[ "$current_paths" == "$indexed_paths" ]]
}

# Une création, suppression ou renommage modifie le mtime du dossier parent ;
# la création/suppression d'un scope modifie celui de features_root. Cette garde
# rapide évite de reconstruire toute la liste des chemins à chaque recherche à
# chaud, tout en déclenchant la comparaison exacte dès qu'une mutation de
# structure a pu avoir lieu.
feature_mesh_dirs_newer_than() {
  local features_root="$1"
  local reference="$2"

  [[ -d "$features_root" ]] || return 0
  find "$features_root" -mindepth 0 -maxdepth 1 -type d -newer "$reference" \
    -print -quit 2>/dev/null | grep . >/dev/null
}

# Un index frais représente le même jeu de chemins que le mesh courant et
# aucune fiche canonique n'est plus récente que le témoin capturé AVANT son
# scan stable. Le témoin n'est publié qu'avec l'index correspondant.
feature_index_is_fresh() {
  local features_root="$1"
  local index_file="$2"
  local checked_file="$3"
  local repo_root="$4"
  # $5 = "readonly" : vérification pure, aucune écriture (ni balayage, ni
  # checkpoint du témoin) — pour les contrôles au contrat « lecture seule ».
  local read_only="${5:-}"
  local checkpoint_tmp=""
  local manifest_file="$checked_file"
  local mesh_root_present_before=0
  local mesh_root_present_after=0

  # La validité JSON est consommée par le jq métier juste après cette garde.
  # Ici, `-s` suffit à distinguer le témoin vide de v1.1.0 sans payer deux
  # parseurs jq supplémentaires sur chaque recherche à chaud. Une mutation de
  # structure déclenche ci-dessous la validation JSON complète du manifeste.
  [[ -s "$index_file" && -s "$checked_file" ]] || return 1
  # Cache non vide mais corrompu : jamais « frais » (sinon les contrôles en voient zéro couverture).
  # L'index doit aussi porter l'empreinte du contenu actuel des fiches du témoin
  # (`mesh_digest`) : un index remplacé derrière un témoin à jour, par exemple
  # restauré depuis une copie plus ancienne, n'était jamais reconstruit (constat
  # bobv2, 2026-12-01), même avec exactement les mêmes chemins. Lecture seule :
  # `cksum` lit les fiches, rien n'est écrit. Fiche illisible ou disparue :
  # empreinte impossible, donc index périmé (reconstruction).
  local mesh_digest
  mesh_digest="$(feature_mesh_digest_from_witness "$checked_file" "$repo_root")" || return 1
  feature_index_is_usable "$index_file" "$mesh_digest" || return 1
  if feature_mesh_dirs_newer_than "$features_root" "$checked_file"; then
    log_debug "feature-index : comparaison du manifeste de chemins"
    [[ -d "$features_root" ]] && mesh_root_present_before=1

    # Filet de sécurité avant d'en créer un nouveau : un checkpoint abandonné —
    # processus tué entre le `mktemp` et le `mv` ci-dessous — resterait
    # indéfiniment à côté du témoin et polluerait `git status`, voire un
    # `git add -A` distrait. Le balayage ne vise que les résidus d'au moins une
    # heure : un checkpoint vivant ne dure que le temps de deux scans, jamais
    # celui d'une session concurrente. Pas de `trap` ici — la fonction est
    # appelée depuis des scripts qui ont le leur, et un `trap EXIT` posé dans une
    # bibliothèque écraserait celui de l'appelant.
    if [[ "$read_only" != "readonly" ]]; then
      find "$(dirname "$checked_file")" -maxdepth 1 \
        -name "$(basename "$checked_file").??????" -type f -mmin +60 \
        -delete 2>/dev/null || true
    fi

    # Un fichier non canonique (worklog, index de scope...) avance aussi le
    # mtime du dossier. Préparer une copie AVANT les validations permet, si le
    # manifeste est inchangé, d'avancer le témoin sans masquer une mutation qui
    # surviendrait pendant les scans. L'échec de cette optimisation ne change
    # pas le verdict de fraîcheur : l'ancien témoin restera simplement en place.
    [[ "$read_only" == "readonly" ]] \
      || checkpoint_tmp=$(mktemp "${checked_file}.XXXXXX" 2>/dev/null || true)
    if [[ -n "$checkpoint_tmp" ]]; then
      if cp "$checked_file" "$checkpoint_tmp" 2>/dev/null; then
        manifest_file="$checkpoint_tmp"
      else
        rm -f "$checkpoint_tmp"
        checkpoint_tmp=""
      fi
    fi

    if ! feature_index_paths_match "$features_root" "$manifest_file" "$repo_root"; then
      [[ -z "$checkpoint_tmp" ]] || rm -f "$checkpoint_tmp"
      return 1
    fi
  fi

  if feature_docs_newer_than "$features_root" "$checked_file"; then
    [[ -z "$checkpoint_tmp" ]] || rm -f "$checkpoint_tmp"
    return 1
  fi

  if [[ -n "$checkpoint_tmp" ]]; then
    # Le temporaire date d'avant la comparaison exacte. Une création,
    # suppression, renommage ou édition canonique intervenue depuis rend donc
    # ce checkpoint impropre à la publication et conserve le fail-closed.
    [[ -d "$features_root" ]] && mesh_root_present_after=1
    if [[ "$mesh_root_present_before" -ne "$mesh_root_present_after" ]]; then
      rm -f "$checkpoint_tmp"
      return 1
    fi
    if [[ "$mesh_root_present_after" -eq 1 ]] \
      && feature_mesh_dirs_newer_than "$features_root" "$checkpoint_tmp"; then
      rm -f "$checkpoint_tmp"
      return 1
    fi
    if feature_docs_newer_than "$features_root" "$checkpoint_tmp"; then
      rm -f "$checkpoint_tmp"
      return 1
    fi

    if mv "$checkpoint_tmp" "$checked_file" 2>/dev/null; then
      log_debug "feature-index : témoin de fraîcheur checkpointé"
    else
      rm -f "$checkpoint_tmp"
      log_debug "feature-index : checkpoint non publié, optimisation ignorée"
    fi
  fi
  return 0
}

# feature_index_is_usable <index_file> [mesh_digest] — l'index est un JSON dont
# l'enveloppe et les champs réellement consommés par les hooks ont le bon type
# (features[] avec id/scope/path en chaîne, touches en tableau). Un JSON valide
# mais hors schéma ferait taire silencieusement l'injection des fiches : il n'est
# jamais « frais ». Avec une empreinte, l'index doit aussi la porter : il a
# alors été construit sur le contenu actuel des fiches (même parseur jq).
feature_index_is_usable() {
  jq -e --arg d "${2:-}" '(.features | type == "array" and all(.[];
    (.id | type == "string") and (.scope | type == "string")
    and (.path | type == "string") and (.touches | type == "array")))
    and ($d == "" or .mesh_digest == $d)' \
    "$1" >/dev/null 2>&1
}


# feature_mesh_snapshot <repo_root> <fiche>... — photographie du mesh : une ligne
# « crc taille<TAB>chemin relatif » par fiche, dans l'ordre reçu. Un seul `cksum`
# pour toutes les fiches (xargs découpe en lots si besoin, ordre conservé).
# Sortie capturée AVANT l'awk : un échec de cksum/xargs (fiche disparue, droit
# manquant) fait échouer la photographie au lieu d'en rendre une partielle.
# Partagée par build-feature-index.sh (stabilité du scan) et la fraîcheur.
feature_mesh_snapshot() {
  local root="$1" raw_sums
  shift
  [[ $# -gt 0 ]] || return 0
  raw_sums=$(printf '%s\0' "$@" | xargs -0 cksum) || return 1
  printf '%s\n' "$raw_sums" | awk -v root="$root/" '
    {
      crc = $1; size = $2
      path = $0
      sub(/^[^ ]+ [^ ]+ /, "", path)
      if (index(path, root) == 1) path = substr(path, length(root) + 1)
      printf "%s %s\t%s\n", crc, size, path
    }'
}

# feature_mesh_snapshot_digest <photographie> — empreinte `cksum` (« crc-taille »)
# d'une photographie : relier l'index au contenu des fiches, pas de sécurité.
feature_mesh_snapshot_digest() {
  printf '%s\n' "$1" | cksum | awk '{ print $1 "-" $2 }'
}

# feature_mesh_digest_from_witness <témoin> <repo_root> — recalcule l'empreinte
# du contenu actuel des fiches listées par le témoin, dans son ordre (celui du
# scan). Code 1 si le témoin est illisible ou si une fiche ne se lit pas.
feature_mesh_digest_from_witness() {
  local witness="$1" root="$2" list rel snapshot expected
  local -a files=()
  list="$(jq -r '.[]' "$witness" 2>/dev/null)" || return 1
  # Lecture par substitution de processus, jamais `<<<` : sous Bash 3.2, une
  # entrée en ligne écrit un fichier temporaire ; sans dossier inscriptible, elle
  # échouait en silence et rendait l'empreinte d'un mesh vide (revue
  # 2026-12-01-finalisation-5). Liste incomplète : échec explicite.
  expected="$(printf '%s\n' "$list" | grep -c . || true)"
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    case "$rel" in
      /*|[A-Za-z]:/*) files+=("$rel") ;;
      *) files+=("$root/$rel") ;;
    esac
  done < <(printf '%s\n' "$list")
  [[ "${#files[@]}" -eq "$expected" ]] || return 1
  # Fiche disparue depuis le témoin : échec attendu (index périmé), sans bruit.
  snapshot="$(feature_mesh_snapshot "$root" ${files[@]+"${files[@]}"} 2>/dev/null)" || return 1
  feature_mesh_snapshot_digest "$snapshot"
}

# _detach_background <commande...> — lance la commande dans sa propre session,
# sans attendre. Un hook tué à son délai (SIGTERM sur son groupe de processus)
# n'emporte alors pas le travail détaché. Repli : perl (setsid). Sans l'un ni
# l'autre, retourne 1 SANS lancer : `nohup` n'isole pas du groupe de processus
# et reproduirait la boucle de délais dépassés ; l'appelant garde l'ancien index.
_detach_background() {
  if command -v setsid >/dev/null 2>&1; then
    setsid "$@" </dev/null >/dev/null 2>&1 &
  elif command -v perl >/dev/null 2>&1; then
    perl -e 'use POSIX qw(setsid); setsid(); exec @ARGV' -- "$@" </dev/null >/dev/null 2>&1 &
  else
    return 1
  fi
  return 0
}

# _aic_feature_index_quick_fresh <features_root> <index_file> <checked_file> <repo_root>
# Contrôle de fraîcheur des hooks d'édition, sans sous-processus : aucune fiche
# canonique plus récente que le témoin et, dès qu'un dossier du maillage a
# changé, même liste de fiches que le témoin. Ne recalcule ni l'empreinte du
# contenu ni la validité de l'index : feature_index_is_fresh le fait au début de
# chaque tour (pre-turn-reminder.sh) et en ligne de commande. Code 1 (« je ne
# sais pas ») : l'appelant fait alors le contrôle complet, comme avant. Exige
# Bash 5.1 : tableaux associatifs, et `-nt` sous la seconde (Bash 3.2 compare à
# la seconde, voir feature_docs_newer_than ; la borne 5.1 est prudente : seules
# 3.2 et 5.3 ont été mesurées).
_aic_feature_index_quick_fresh() {
  local _aqf_root="$1" _aqf_index="$2" _aqf_checked="$3" _aqf_repo="$4"
  local _aqf_f _aqf_d _aqf_dirs_newer=0 _aqf_count=0 _aqf_text _aqf_mcount=0 _aqf_rel _aqf_i
  local _aqf_noglob=0 _aqf_dotglob=0 _aqf_nullglob=0 _aqf_stale=0
  _aic_bash_at_least 5 1 || return 1
  [[ -s "$_aqf_index" && -s "$_aqf_checked" && -d "$_aqf_root" ]] || return 1
  local -A _aqf_current=() _aqf_seen=()
  [[ "$_aqf_root" -nt "$_aqf_checked" ]] && _aqf_dirs_newer=1
  shopt -q dotglob && _aqf_dotglob=1
  shopt -q nullglob && _aqf_nullglob=1
  shopt -s dotglob nullglob
  for _aqf_d in "$_aqf_root"/*/; do
    [[ "${_aqf_d%/}" -nt "$_aqf_checked" ]] && _aqf_dirs_newer=1
  done
  for _aqf_f in "$_aqf_root"/*/*.md; do
    [[ -f "$_aqf_f" ]] || continue
    is_canonical_feature_doc "$_aqf_f" "$_aqf_root" || continue
    if [[ "$_aqf_f" -nt "$_aqf_checked" ]]; then
      _aqf_stale=1
      break
    fi
    _aqf_current["x${_aqf_f#"$_aqf_repo/"}"]=1
    _aqf_count=$((_aqf_count + 1))
  done
  [[ "$_aqf_dotglob" -eq 1 ]] || shopt -u dotglob
  [[ "$_aqf_nullglob" -eq 1 ]] || shopt -u nullglob
  [[ "$_aqf_stale" -eq 0 ]] || return 1
  [[ "$_aqf_dirs_newer" -eq 1 ]] || return 0
  # Un dossier a changé : comparer la liste des fiches au témoin (tableau JSON de
  # chemins écrit par jq). Échappement ou forme inattendue : « je ne sais pas ».
  _aic_read_file_to _aqf_text "$_aqf_checked" || return 1
  [[ "$_aqf_text" != *\\* && "$_aqf_text" == \[* ]] || return 1
  [[ "$-" == *f* ]] && _aqf_noglob=1
  set -f
  local IFS='"'
  local -a _aqf_parts=($_aqf_text)
  IFS=$' \t\n'
  [[ "$_aqf_noglob" -eq 1 ]] || set +f
  _aqf_i=1
  while [[ "$_aqf_i" -lt "${#_aqf_parts[@]}" ]]; do
    _aqf_rel="${_aqf_parts[_aqf_i]}"
    _aqf_i=$((_aqf_i + 2))
    [[ -n "${_aqf_current["x$_aqf_rel"]+x}" ]] || return 1
    if [[ -z "${_aqf_seen["x$_aqf_rel"]+x}" ]]; then
      _aqf_seen["x$_aqf_rel"]=1
      _aqf_mcount=$((_aqf_mcount + 1))
    fi
  done
  [[ "$_aqf_mcount" -eq "$_aqf_count" ]]
}

# _aic_index_marker_reclaim <marqueur> — retire un marqueur de reconstruction
# orphelin. Avec un pid : orphelin si ce processus est mort, ou au-delà d'une
# heure (pid réattribué). Sans pid (lancement en cours, ancien format) : au-delà
# de 2 minutes, comme avant. Auparavant tout marqueur était repris à 2 minutes :
# une reconstruction plus longue (plus de deux minutes mesurées sous Git Bash)
# voyait partir une seconde reconstruction en parallèle.
_aic_index_marker_reclaim() {
  local marker="$1" pid=""
  [[ -d "$marker" ]] || return 0
  if [[ -f "$marker/pid" ]]; then
    IFS= read -r pid < "$marker/pid" 2>/dev/null || true
    if [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null \
      && [[ -z "$(find "$marker" -maxdepth 0 -type d -mmin +60 2>/dev/null)" ]]; then
      return 0
    fi
    rm -f "$marker/pid" 2>/dev/null || true
    rmdir "$marker" 2>/dev/null || true
    return 0
  fi
  find "$marker" -maxdepth 0 -type d -mmin +2 -exec rmdir {} \; 2>/dev/null || true
}

# feature_index_refresh_bounded <features_root> <index_file> <checked_file> <repo_root> <script_dir>
#
# Réservée aux hooks, qui ont un délai court (3 à 5 s) : une reconstruction
# synchrone de l'index dépasse ce délai sur un mesh de plusieurs centaines de
# fiches. Le hook est alors tué AVANT la publication de l'index, qui reste
# périmé, et chaque hook suivant recommence — et échoue — à l'identique.
#
# Ici la reconstruction part en arrière-plan, détachée du hook (elle survit à
# son arrêt), derrière un marqueur qui évite qu'une dizaine de sessions
# parallèles lancent chacune la leur. Le hook attend au plus
# AI_CONTEXT_INDEX_WAIT_DS dixièmes de seconde (défaut 10) puis rend la main :
#   0 = index frais ; 1 = index encore périmé (l'appelant décide du repli).
feature_index_refresh_bounded() {
  local features_root="$1" index_file="$2" checked_file="$3" repo_root="$4" script_dir="$5"
  local budget_ds="${AI_CONTEXT_INDEX_WAIT_DS:-10}" waited=0 marker key
  # Valeur invalide (texte, négative, décimale) → défaut ; plafond 10 (1 s),
  # compatible avec le plus court des hooks (3 s).
  [[ "$budget_ds" =~ ^[0-9]+$ ]] || budget_ds=10
  [[ "$budget_ds" -le 10 ]] || budget_ds=10

  feature_index_is_fresh "$features_root" "$index_file" "$checked_file" "$repo_root" && return 0

  key=$(printf '%s' "$repo_root" | cksum | cut -d' ' -f1)
  marker="${TMPDIR:-/tmp}/.ai-context-$(id -u 2>/dev/null || echo user)-index-building-$key"
  _aic_index_marker_reclaim "$marker"
  if mkdir "$marker" 2>/dev/null; then
    log_debug "index périmé : reconstruction détachée"
    # Le travail détaché note lui-même son pid dans le marqueur et, en sortant,
    # ne retire le marqueur que s'il porte encore ce pid (un marqueur repris
    # entre-temps reste à son nouveau propriétaire). Le lanceur n'écrit rien :
    # un pid noté par lui pourrait être celui d'un intermédiaire déjà mort. Pid déjà noté
    # par un autre : `mkdir` a servi deux appels (voir _aic_lock_take), celui-ci s'arrête.
    _detach_background bash -c \
      'set -C; { printf "%s\n" "$$" > "$1/pid"; } 2>/dev/null || [ ! -e "$1/pid" ] || exit 0; set +C; trap '\''p=""; IFS= read -r p < "$1/pid" 2>/dev/null; if [ "$p" = "$$" ]; then rm -f "$1/pid"; rmdir "$1"; fi 2>/dev/null'\'' EXIT; bash "$2" --write >/dev/null 2>&1' \
      _ "$marker" "$script_dir/build-feature-index.sh" \
      || { rmdir "$marker" 2>/dev/null || true; log_debug "détachement impossible (ni setsid ni perl)"; return 1; }
  fi

  # Attente bornée par des sondes LÉGÈRES (le builder retire son marqueur en
  # sortant) ; une seule vérification complète de fraîcheur à la fin, pour que
  # la durée totale reste ≈ budget + une vérification, jamais budget × scans.
  while [[ "$waited" -lt "$budget_ds" && -d "$marker" ]]; do
    sleep 0.1
    waited=$((waited + 1))
  done
  feature_index_is_fresh "$features_root" "$index_file" "$checked_file" "$repo_root" && return 0
  return 1
}

# is_structural_feature_edit <feature_path> <file_path>
#   — retourne 0 si l'édit est "structurel" pour la feature, 1 sinon.
#
#   Filtre metadata/noise uniquement. NE refait PAS la politique matcher :
#   le caller doit avoir déjà filtré via features_matching_path (touches: direct).
#
#   Exclusions (édits non-structurels) :
#     - tout fichier sous le dossier des fiches, <docs_root>/features/**
#       (AI_CONTEXT_FEATURES_DIR : fiches, worklogs, checkpoints et annexes),
#       ainsi que .docs/features/** quel que soit docs_root (compatibilité)
#     - tout *.worklog.md (worklog hors du dossier des fiches aussi)
#     - .lock partout
#     - .ai/.* fichiers cachés (logs/cache auto : .session-edits.log,
#       .progress-history.jsonl, .context-relevance.jsonl, etc.)
#
#   Override : AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT=".md,.txt" exclut en plus
#   les extensions listées (séparées par virgule). Ne s'applique pas à la
#   liste de base ci-dessus (qui reste exclue par défaut).
#
#   Ne pas exclure .md globalement en v1 : un .md peut être le livrable
#   réel d'une feature documentaire (cf. décision Codex round 1 #4). Le reste
#   de docs_root est écarté seulement pour la transition de phase, par
#   is_implementation_edit ci-dessous : le journal automatique continue de
#   tracer ces documents.
is_structural_feature_edit() {
  local feature_path="$1"
  local file_path="$2"
  [[ -z "$feature_path" || -z "$file_path" ]] && return 1

  # Normaliser : strip leading ./ si présent.
  file_path="${file_path#./}"

  # Exclusions de base (toujours non-structurelles).
  case "$file_path" in
    .docs/features/*) return 1 ;;
    *.worklog.md) return 1 ;;
    *.lock) return 1 ;;
    .ai/.[!.]*|.ai/*/.[!.]*) return 1 ;;
  esac

  # Dossier des fiches réellement configuré (docs_root peut valoir `docs`).
  local features_dir="${AI_CONTEXT_FEATURES_DIR#./}"
  features_dir="${features_dir%/}"
  [[ -n "$features_dir" && "$file_path" == "$features_dir"/* ]] && return 1

  # Override env : extensions exclues additionnelles.
  if [[ -n "${AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT:-}" ]]; then
    local IFS=','
    local ext
    for ext in $AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT; do
      ext="${ext# }"
      ext="${ext% }"
      [[ -z "$ext" ]] && continue
      [[ "$ext" != .* ]] && ext=".$ext"
      [[ "$file_path" == *"$ext" ]] && return 1
    done
  fi

  return 0
}

# is_implementation_edit <feature_path> <file_path> [config_file]
#   — retourne 0 si l'édit prouve un début d'implémentation, 1 sinon.
#
#   Critère de la transition spec → implement (auto-progress.sh) :
#   is_structural_feature_edit, puis exclusion de tout fichier sous docs_root
#   (AI_CONTEXT_DOCS_ROOT) : un cadrage qui écrit sa documentation de référence
#   ne commence pas l'implémentation.
#
#   Opt-out : progress.auto_transitions.docs_count_as_edit: true dans
#   .ai/config.yml (défaut false ; yq absent ⇒ défaut, sens sûr).
is_implementation_edit() {
  local feature_path="$1"
  local file_path="$2"
  local config_file="${3:-}"
  is_structural_feature_edit "$feature_path" "$file_path" || return 1

  file_path="${file_path#./}"
  local docs_root="${AI_CONTEXT_DOCS_ROOT#./}"
  docs_root="${docs_root%/}"
  if [[ -n "$docs_root" && "$docs_root" != "." && "$file_path" == "$docs_root"/* ]]; then
    # config_file vide : read_config retombe sur AI_CONTEXT_CONFIG_FILE puis .ai/config.yml.
    [[ "$(read_config 'progress.auto_transitions.docs_count_as_edit' 'false' "$config_file")" == "true" ]] || return 1
  fi
  return 0
}

# collect_uncommitted_paths
#   — liste les paths locaux modifies selon le provider VCS courant.
#   Git : tracked modifie + staged + untracked + deletions/renames.
#   TFVC : pending changes via `tf status` (best-effort).
#   Sortie : un path par ligne, deduplication via le provider.
collect_uncommitted_paths() {
  vcs_pending_paths
}

# ─── Périmètre "substantiel" (réutilise la config coverage) ───
# Sert au mode --worktree de check-feature-freshness et au gate Stop
# (stop-doc-gate.sh) : un chemin touché ne déclenche le contrôle de fraîcheur
# que s'il est "substantiel" — sous une racine de code, extension de code, hors
# dossier exclu. Source et défauts alignés sur check-feature-coverage.sh
# (section coverage: de .ai/project/config.yml en override, sinon .ai/config.yml).

# _coverage_config_file — chemin de config coverage (override projet prioritaire).
_coverage_config_file() {
  if [[ -f ".ai/project/config.yml" ]]; then
    printf '%s\n' ".ai/project/config.yml"
  else
    printf '%s\n' ".ai/config.yml"
  fi
}

# _read_yaml_list <section> <key> [config_file] — émet une entrée par ligne pour
# une liste YAML en style bloc (`- item`) sous `<section>:`/`<key>:`. Vide si la
# section, la clé ou le fichier sont absents. Pas de dépendance à yq ; le style
# flux (`key: [a, b]`) n'est pas lu. Sert à `coverage.*` (via _read_coverage_list)
# et à `review.risky_paths` (project_config_list).
_read_yaml_list() {
  local section="$1"
  local key="$2"
  local config_file="${3:-$(_coverage_config_file)}"
  [[ -f "$config_file" ]] || return 0
  # Un commentaire (`# …`) n'est retiré qu'après un espace, hors guillemets ; une
  # ligne de commentaire seule ne termine pas la liste.
  awk -v section="$section" -v key="$key" -v sq="'" -v dq='"' '
    $0 ~ ("^" section ":[[:space:]]*(#.*)?$") { in_sec=1; next }
    in_sec && /^[^[:space:]#]/ { in_sec=0; in_list=0 }
    in_sec && $0 ~ ("^[[:space:]]*" key ":[[:space:]]*(#.*)?$") { in_list=1; next }
    in_list {
      if ($0 ~ /^[[:space:]]*#/) next
      if ($0 ~ /^[[:space:]]*-[[:space:]]*/) {
        line=$0
        sub(/^[[:space:]]*-[[:space:]]*/, "", line)
        q=substr(line, 1, 1)
        if (q == sq || q == dq) {
          rest=substr(line, 2)
          k=index(rest, q)
          line=(k > 0) ? substr(rest, 1, k - 1) : rest
        } else {
          if (line ~ /^#/) line=""
          sub(/[[:space:]]+#.*$/, "", line)
          gsub(/[[:space:]]+$/, "", line)
        }
        if (length(line) > 0) print line
        next
      }
      if ($0 ~ /^[[:space:]]*$/) next
      in_list=0
    }
  ' "$config_file"
}

# _read_coverage_list <key> [config_file] — émet une entrée par ligne pour une
# liste YAML sous coverage: (roots|extensions|exclude_dirs). Vide si absente.
# Même parseur que check-feature-coverage.sh (pas de dépendance yq).
_read_coverage_list() {
  _read_yaml_list coverage "$1" "${2:-$(_coverage_config_file)}"
}

# Défauts du périmètre coverage quand la config n'en déclare pas (alignés sur
# check-feature-coverage.sh) ; partagés par path_in_coverage_scope et repo_code_presence.
_COVERAGE_DEFAULT_ROOTS=$'src\napp\nlib'
_COVERAGE_DEFAULT_EXTENSIONS=$'cs\ncshtml\nts\ntsx\njs\njsx\npy\nrb\ngo\nrs\njava\nkt\nswift\nphp'
_COVERAGE_DEFAULT_EXCLUDES=$'bin\nobj\nnode_modules\ndist\nbuild\n.next\nwwwroot\ncoverage\nTestResults'

# path_in_coverage_scope <rel_path> [config_file] — 0 si le chemin est
# "substantiel" (sous une racine coverage, extension de code, hors dossier
# exclu), 1 sinon. Défauts identiques à check-feature-coverage.sh.
path_in_coverage_scope() {
  local path="${1#./}"
  local config_file="${2:-$(_coverage_config_file)}"
  local roots exts excludes
  roots="$(_read_coverage_list roots "$config_file")"
  exts="$(_read_coverage_list extensions "$config_file")"
  excludes="$(_read_coverage_list exclude_dirs "$config_file")"
  [[ -z "$roots" ]] && roots="$_COVERAGE_DEFAULT_ROOTS"
  [[ -z "$exts" ]] && exts="$_COVERAGE_DEFAULT_EXTENSIONS"
  [[ -z "$excludes" ]] && excludes="$_COVERAGE_DEFAULT_EXCLUDES"

  local under_root=1 root
  while IFS= read -r root; do
    [[ -z "$root" ]] && continue
    root="${root%/}"
    if [[ "$path" == "$root" || "$path" == "$root"/* ]]; then
      under_root=0
      break
    fi
  done <<< "$roots"
  [[ "$under_root" -eq 0 ]] || return 1

  local has_ext=1 ext
  while IFS= read -r ext; do
    [[ -z "$ext" ]] && continue
    if [[ "$path" == *".$ext" ]]; then
      has_ext=0
      break
    fi
  done <<< "$exts"
  [[ "$has_ext" -eq 0 ]] || return 1

  local excl
  while IFS= read -r excl; do
    [[ -z "$excl" ]] && continue
    case "/$path/" in
      *"/$excl/"*) return 1 ;;
    esac
  done <<< "$excludes"

  return 0
}

# repo_code_presence [root] — le dépôt contient-il du code ? Rend `present`, `absent`
# ou `unknown` sur stdout (code retour 0). Sert à aic-dev : sur un dépôt qui contient
# du code, une non-régression non vérifiable (`BASELINE: skipped`) n'est jamais tolérée.
# `present` : au moins un fichier versionné (`git ls-files`) est dans le périmètre
# coverage (même lecture que path_in_coverage_scope : racines, extensions, dossiers
# exclus), ou porte une extension de code du périmètre hors des dossiers exclus, des
# dossiers cachés de premier niveau (outillage d'agent et de CI : .ai, .claude,
# .agents, .github…) et de la racine documentaire. Les racines par défaut (src, app,
# lib) ne disent pas où vit le code d'un dépôt qui ne les a pas configurées : mesuré
# sur ticketing.apps (2 493 fichiers .cs sous Apps/ et Services/, aucun sous src/).
# `unknown` (provider non git, liste illisible) : l'appelant le traite comme `present`.
# Une seule passe awk sur la liste : path_in_coverage_scope relit la config à chaque
# appel, trop lent sur des dizaines de milliers de fichiers. Liste lue en `-z` : sans
# lui git entoure de guillemets et échappe tout chemin non ASCII (`core.quotePath`),
# et un code rangé sous un dossier accentué passerait pour absent. awk lit tout (pas
# de sortie anticipée) : une fin prématurée ferait échouer git en SIGPIPE. Un chemin
# qui contient un saut de ligne ne se découpe pas sans ambiguïté : `unknown`.
repo_code_presence() {
  local root="${1:-.}"
  (
    cd "$root" 2>/dev/null || { echo unknown; exit 0; }
    [[ "$(vcs_provider 2>/dev/null)" == "git" ]] || { echo unknown; exit 0; }
    local config_file roots exts excludes verdict
    git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo unknown; exit 0; }
    local newlines
    newlines="$(set -o pipefail; git ls-files -z 2>/dev/null | tr -cd '\n' | wc -c)" || { echo unknown; exit 0; }
    [[ "${newlines//[[:space:]]/}" == "0" ]] || { echo unknown; exit 0; }
    config_file="$(_coverage_config_file)"
    roots="$(_read_coverage_list roots "$config_file")"
    exts="$(_read_coverage_list extensions "$config_file")"
    excludes="$(_read_coverage_list exclude_dirs "$config_file")"
    [[ -z "$roots" ]] && roots="$_COVERAGE_DEFAULT_ROOTS"
    [[ -z "$exts" ]] && exts="$_COVERAGE_DEFAULT_EXTENSIONS"
    [[ -z "$excludes" ]] && excludes="$_COVERAGE_DEFAULT_EXCLUDES"
    verdict="$(set -o pipefail; git ls-files -z 2>/dev/null | tr '\0' '\n' \
      | COV_ROOTS="$roots" COV_EXTS="$exts" COV_EXCLUDES="$excludes" \
      COV_DOCS_ROOT="${AI_CONTEXT_DOCS_ROOT#./}" awk '
      BEGIN {
        nr = split(ENVIRON["COV_ROOTS"], roots, "\n")
        ne = split(ENVIRON["COV_EXTS"], exts, "\n")
        nx = split(ENVIRON["COV_EXCLUDES"], excl, "\n")
        docs = ENVIRON["COV_DOCS_ROOT"]; sub(/\/+$/, "", docs)
      }
      {
        if (found) next
        p = $0; sub(/^\.\//, "", p)
        if (p == "") next
        q = "/" p "/"
        for (i = 1; i <= nx; i++) if (excl[i] != "" && index(q, "/" excl[i] "/") > 0) next
        code = 0
        for (i = 1; i <= ne; i++) {
          if (exts[i] == "") continue
          s = "." exts[i]
          if (length(p) >= length(s) && substr(p, length(p) - length(s) + 1) == s) { code = 1; break }
        }
        if (!code) next
        for (i = 1; i <= nr; i++) {
          r = roots[i]; sub(/\/+$/, "", r)
          if (r != "" && (p == r || index(p, r "/") == 1)) { found = 1; next }
        }
        # Sous un dossier caché de premier niveau (outillage) : pas un fichier caché à la racine.
        if (substr(p, 1, 1) == "." && index(p, "/") > 0) next
        if (docs != "" && (p == docs || index(p, docs "/") == 1)) next
        found = 1
      }
      END { print (found ? "present" : "absent") }')" || { echo unknown; exit 0; }
    printf '%s\n' "$verdict"
  )
}

is_valid_status() {
  _aic_schema_enums_ensure
  local s="$1"
  for valid in $STATUS_ENUM; do
    [[ "$s" == "$valid" ]] && return 0
  done
  return 1
}

# feature_frontmatter_key_state <fiche> <clé> — état d'une clé du frontmatter,
# transporté par le CODE RETOUR (jamais par la valeur) :
#   0 = présente une seule fois (valeur lisible, éventuellement vide)
#   1 = absente (l'appelant peut replier sur un cache)
#   2 = indéterminable : fiche illisible, frontmatter absent, non refermé ou ne commençant
#       pas en ligne 1, ou graphie
#       YAML non canonique de la clé (`status : x`, `"status": x`, `status:x`) — fail-closed
#   3 = dupliquée : clé répétée, ou bloc parent répété (deux états concurrents)
# `clé` est de premier niveau (`status`) ou pointée sur un bloc (`progress.phase`).
feature_frontmatter_key_state() {
  local f="$1" key="$2" parent="" child=""
  [[ -n "$key" ]] || return 2
  [[ -f "$f" && -r "$f" ]] || return 2
  if [[ "$key" == *.* ]]; then parent="${key%%.*}"; child="${key#*.}"; fi
  # Graphie canonique exigée : `clé:` en colonne 0 suivi d'un espace ou de la fin de
  # ligne ; enfant direct du bloc parent indenté d'exactement deux espaces. Analyse
  # sensible à la profondeur : seule la clé RACINE (colonne 0) ou l'ENFANT DIRECT du
  # parent ciblé (première indentation rencontrée dans le bloc) compte ; un homonyme
  # plus profond (`external_refs.ci.status`, `progress.history.phase`, contenu d'un
  # bloc scalaire) est ignoré. Une graphie équivalente non canonique de la clé cible
  # (`status : x`, `"status": x`, `status:x`, tabulation, enfant indenté autrement
  # que deux espaces) rend la clé indéterminable (état 2) : `yq` la lirait, une garde
  # par grep ne la verrait pas — on refuse plutôt que de diverger.
  awk -v top="$key" -v parent="$parent" -v child="$child" -v dq='"' -v sq="'" '
    BEGIN {
      q = "[" dq sq "]?"
      re_top = "^" top ":( |$)";      re_top_nc = "^" q top q "[[:space:]]*:"
      re_par = "^" parent ":( |$)";   re_par_nc = "^" q parent q "[[:space:]]*:"
      re_chi_can = "^" child ":( |$)"; re_chi_any = "^" q child q "[[:space:]]*:"
      cind = -1
    }
    NR == 1 && $0 != "---" { exit 2 }
    /^---$/ { fence++; next }
    fence >= 2 { exit }
    fence != 1 { next }
    /^[^[:space:]]/ { inblk = 0 }
    parent == "" {
      if ($0 ~ re_top) { n++; next }
      if ($0 ~ re_top_nc) { nc++; next }
      next
    }
    $0 ~ re_par { pc++; inblk = 1; cind = -1; next }
    $0 ~ re_par_nc { nc++; next }
    inblk && /^[[:space:]]/ {
      if ($0 ~ /^\t/) { nc++; next }
      match($0, /^ +/); ind = RLENGTH
      if (cind < 0) cind = ind
      if (ind > cind) next
      body = substr($0, ind + 1)
      if (body ~ re_chi_any) { if (ind == cind && cind == 2 && body ~ re_chi_can) n++; else nc++ }
      next
    }
    END { if (fence < 2 || nc > 0) exit 2; if (n > 1 || pc > 1) exit 3; if (n == 1) exit 0; exit 1 }
  ' "$f"
}

# feature_frontmatter_scalar <fiche> <clé> — valeur d'une clé du frontmatter d'une
# fiche feature, lue dans le fichier (source de vérité ; `.ai/.feature-index.json`
# n'est qu'un cache, cf. core/feature-index-cache). Renvoie le code retour de
# feature_frontmatter_key_state et n'imprime une valeur qu'en état 0. Bornée au
# premier bloc `---`…`---`, jamais le corps markdown. Un scalaire quoté n'est
# reconnu que s'il occupe toute la valeur ; une valeur nue perd son commentaire
# inline ; toute autre forme (mal formée) ressort brute, donc hors énumération.
# Aucune valeur sentinelle : l'ambiguïté et l'illisibilité passent par le code retour.
feature_frontmatter_scalar() {
  local f="$1" key="$2" parent="" child="" raw re_dq re_sq sq="'" st
  st=0; feature_frontmatter_key_state "$f" "$key" || st=$?
  [[ "$st" -eq 0 ]] || return "$st"
  if [[ "$key" == *.* ]]; then parent="${key%%.*}"; child="${key#*.}"; fi
  raw=$(awk -v top="$key" -v parent="$parent" -v child="$child" '
    BEGIN { re_top = "^" top ":( |$)"; re_par = "^" parent ":( |$)"; re_chi = "^  " child ":( |$)" }
    NR == 1 && $0 != "---" { exit }
    /^---$/ { fence++; next }
    fence >= 2 { exit }
    fence != 1 { next }
    parent == "" && $0 ~ re_top { sub("^" top ":", ""); print; exit }
    parent != "" && $0 ~ re_par { inblk = 1; next }
    parent != "" && inblk && /^[^[:space:]]/ { inblk = 0 }
    parent != "" && inblk && $0 ~ re_chi { sub("^  " child ":", ""); print; exit }
  ' "$f")
  # Normalisation stricte : un scalaire quoté n'est reconnu que s'il occupe TOUTE
  # la valeur (guillemet ouvrant, contenu, guillemet fermant, puis au plus des
  # espaces et un commentaire) ; les apostrophes doublées d'un scalaire simple
  # sont dépliées. Une valeur nue perd seulement son commentaire inline. Tout
  # le reste (`"active" junk`, `act"ive`, `"active""`) est restitué brut : hors
  # énumération pour les gardes, donc scellé (fail-closed côté appelant).
  raw="${raw#"${raw%%[![:space:]]*}"}"
  raw="${raw%"${raw##*[![:space:]]}"}"
  re_dq='^"([^"]*)"[[:space:]]*(#.*)?$'
  re_sq="^'((''|[^'])*)'[[:space:]]*(#.*)?\$"
  if [[ "$raw" =~ $re_dq ]]; then
    raw="${BASH_REMATCH[1]}"
  elif [[ "$raw" =~ $re_sq ]]; then
    raw="${BASH_REMATCH[1]}"; raw="${raw//$sq$sq/$sq}"
  elif [[ "$raw" != \"* && "$raw" != \'* ]]; then
    raw="${raw%%[[:space:]]#*}"
    raw="${raw%"${raw##*[![:space:]]}"}"
  fi
  printf '%s\n' "$raw"
}

# feature_doc_requires <fiche> <flag> — valeur de `doc.requires.<flag>` du
# frontmatter d'une fiche (`true`/`false`), vide si absente. Bornée au premier
# bloc `---`…`---`. Source unique pour check-feature-docs.sh (sections requises)
# et review-level.sh (signaux de risque d'une fiche couvrante).
feature_doc_requires() {
  local file="$1"
  local flag="$2"
  # Valeur lue sans son commentaire (`# …` après un espace, hors guillemets) :
  # `true # note` vaut `true`. Clé absente : vide. Clé présente sans valeur ou
  # guillemets non fermés : `?` (illisible, jamais assimilé à `false`).
  awk -v flag="$flag" -v sq="'" -v dq='"' '
    /^---$/ { fence++; next }
    fence == 2 { exit }
    # Formes en ligne (doc: {...}, requires: {...}) : non lues, donc signalees illisibles (?)
    # au lieu d etre prises pour une cle absente ; un contrat ecrit ainsi ne disparait jamais.
    fence == 1 && /^doc:[[:space:]]*[^[:space:]#]/ { print "?"; exit }
    fence == 1 && /^doc:[[:space:]]*(#.*)?$/ { in_doc=1; next }
    in_doc && /^[^[:space:]#]/ { in_doc=0; in_requires=0 }
    in_doc && /^[[:space:]]*requires:[[:space:]]*[^[:space:]#]/ { print "?"; exit }
    in_doc && /^[[:space:]]*requires:[[:space:]]*(#.*)?$/ { in_requires=1; next }
    in_requires && /^[[:space:]]{2}[A-Za-z0-9_-]+:/ { in_requires=0 }
    in_requires && $0 ~ "^[[:space:]]*" flag ":" {
      line=$0
      sub("^[[:space:]]*" flag ":[[:space:]]*", "", line)
      q=substr(line, 1, 1)
      if (q == sq || q == dq) {
        rest=substr(line, 2)
        k=index(rest, q)
        line=(k > 0) ? substr(rest, 1, k - 1) : "?"
      } else {
        if (line ~ /^#/) line=""
        sub(/[[:space:]]+#.*$/, "", line)
        gsub(/[[:space:]]+$/, "", line)
      }
      print (length(line) > 0) ? line : "?"
      exit
    }
  ' "$file"
}

# feature_doc_level <fiche> — valeur de `doc.level` du frontmatter d'une fiche
# (`brief`, `standard`, `full` ou valeur brute à valider par l'appelant), vide si
# absente, `?` si la clé est en double (ambiguë). Bornée au premier bloc `---`…`---` ; guillemets et commentaire final
# (`# …`) retirés. Source unique pour check-feature-docs.sh (sections exigées) et
# review-level.sh (fiche critique ⇒ revue risky).
feature_doc_level() {
  local file="$1"
  awk '
    /^---$/ { fence++; next }
    fence == 2 { exit }
    fence == 1 && /^doc:[[:space:]]*(#.*)?$/ { in_doc=1; next }
    in_doc && /^[^[:space:]#]/ { in_doc=0 }
    # Toute indentation (espaces ou tabulation), comme la lecture historique ;
    # une clé en double est ambiguë : `?`, jamais la première valeur en silence.
    in_doc && /^[[:space:]]+level:/ {
      found++
      line=$0
      sub(/^[[:space:]]*level:[[:space:]]*/, "", line)
      sub(/[[:space:]]+#.*$/, "", line)
      if (line ~ /^#/) line=""
      gsub(/["'\''[:space:]]/, "", line)
      value=line
    }
    END { if (found > 1) print "?"; else if (found == 1) print value }
  ' "$file"
}

is_valid_phase() {
  _aic_schema_enums_ensure
  local p="$1"
  for valid in $PHASE_ENUM; do
    [[ "$p" == "$valid" ]] && return 0
  done
  return 1
}

# Profil strict OKF : valide le champ frontmatter `type` (nature de l'asset).
is_valid_type() {
  _aic_schema_enums_ensure
  local t="$1"
  for valid in $TYPE_ENUM; do
    [[ "$t" == "$valid" ]] && return 0
  done
  return 1
}

# Exactitude d'une référence de règle métier : valide le champ `accuracy`.
is_valid_accuracy() {
  _aic_schema_enums_ensure
  local a="$1"
  for valid in $ACCURACY_ENUM; do
    [[ "$a" == "$valid" ]] && return 0
  done
  return 1
}

# _glob_pattern_supported <pattern>
#   — retourne 0 si le pattern est dans la whitelist B2 supportée.
#   Whitelist (cf. quality/features-for-path-ranking-and-matcher-correctness) :
#     - exact file (src/auth/login.ts)
#     - dossier préfixe sans glob (src/)
#     - intra-segment : * ? [abc] (ex : src/*.ts, lib/[ab].js)
#     - prefix/**, glob-prefix/** (aic-*/**)
#     - prefix/**/suffix, **/suffix
#   Unsupported (déclenchent la politique 3 niveaux) :
#     - ** hors segment complet (foo**bar, foo/**bar, foo**/bar)
#     - bracket [ mal formé (déséquilibre)
_glob_pattern_supported() {
  local pattern="$1"
  [[ -z "$pattern" ]] && return 0

  # ** doit être un segment complet : caractère avant/après doit être / ou bord.
  local p="$pattern"
  while [[ "$p" == *'**'* ]]; do
    local before="${p%%\*\**}"
    local after_start=$(( ${#before} + 2 ))
    local after="${p:$after_start}"
    if [[ -n "$before" && "${before: -1}" != "/" ]]; then
      return 1
    fi
    if [[ -n "$after" && "${after:0:1}" != "/" ]]; then
      return 1
    fi
    p="$after"
  done

  # Brackets équilibrés (best-effort : count [ vs ]).
  # Comptés en octets, comme `tr -cd '[' | wc -c`, sans sous-processus.
  local open close
  open="${pattern//[!\[]/}"
  close="${pattern//[!\]]/}"
  _aic_byte_len_to open "$open"
  _aic_byte_len_to close "$close"
  [[ "$open" -ne "$close" ]] && return 1

  # Brackets vides ou contenant uniquement la négation : unsupported.
  [[ "$pattern" == *'[]'* || "$pattern" == *'[!]'* || "$pattern" == *'[^]'* ]] && return 1

  # Les classes [] restent intra-segment : autoriser "/" dans une classe ferait
  # franchir la frontière que * et ? respectent explicitement.
  local i=0 len=${#pattern}
  while [[ $i -lt $len ]]; do
    if [[ "${pattern:$i:1}" == "[" ]]; then
      local j=$((i + 1))
      while [[ $j -lt $len && "${pattern:$j:1}" != ']' ]]; do
        j=$((j + 1))
      done
      [[ $j -ge $len ]] && return 1
      local content="${pattern:$((i + 1)):$((j - i - 1))}"
      [[ "$content" == */* ]] && return 1
      i=$((j + 1))
      continue
    fi
    i=$((i + 1))
  done

  # Backslash glob escape non supporté (sémantique ambiguë avec regex).
  # Note bash : *'\\'* matcherait DEUX backslashes (single-quote literal).
  # Pour matcher UN seul backslash, on utilise *\\* (échappement glob bash :
  # \\ dans un glob non-quoté représente un backslash littéral).
  [[ "$pattern" == *\\* ]] && return 1

  return 0
}

# _glob_to_regex <pattern>
#   — convertit un glob (path-aware) en regex POSIX ancrée (^pattern$).
#   * → [^/]* (n'absorbe pas /)
#   ? → [^/]
#   /**/ → (/[^/]+)*/  (zéro ou plus de segments suivis de /)
#   **/ en début → ([^/]+/)*  (zéro ou plus de segments suivis de /)
#   /** en fin → (/.*)?  (zéro ou un slash suivi de n'importe quoi)
#   [abc] → conservé tel quel
#   . + ^ $ ( ) { } | \ → échappés
_glob_to_regex() {
  local _gtr_out
  _glob_to_regex_to _gtr_out "$1"
  printf '%s\n' "$_gtr_out"
}

# _glob_to_regex_to <var> <pattern> — même conversion, résultat dans <var>, sans
# sous-shell (un par motif auparavant, dans chaque hook d'édition).
_glob_to_regex_to() {
  local pattern="$2"
  local result=""
  local i=0
  local len=${#pattern}

  while [[ $i -lt $len ]]; do
    local rest="${pattern:$i}"
    if [[ "${rest:0:4}" == '/**/' ]]; then
      result+='(/[^/]+)*/'
      i=$((i + 4))
      continue
    fi
    if [[ $i -eq 0 && "${rest:0:3}" == '**/' ]]; then
      result+='([^/]+/)*'
      i=$((i + 3))
      continue
    fi
    if [[ "${rest:0:3}" == '/**' && $((i + 3)) -eq $len ]]; then
      result+='(/.*)?'
      i=$((i + 3))
      continue
    fi
    if [[ "${rest:0:1}" == '*' ]]; then
      result+='[^/]*'
      i=$((i + 1))
      continue
    fi
    if [[ "${rest:0:1}" == '?' ]]; then
      result+='[^/]'
      i=$((i + 1))
      continue
    fi
    if [[ "${rest:0:1}" == '[' ]]; then
      local j=$((i + 1))
      while [[ $j -lt $len && "${pattern:$j:1}" != ']' ]]; do
        j=$((j + 1))
      done
      if [[ $j -ge $len ]]; then
        result+='\['
        i=$((i + 1))
        continue
      fi
      # Convertir [!abc] (négation glob) → [^abc] (négation POSIX ERE).
      local content="${pattern:$((i + 1)):$((j - i - 1))}"
      if [[ "${content:0:1}" == '!' ]]; then
        result+='[^'"${content:1}"']'
      else
        result+="${pattern:$i:$((j - i + 1))}"
      fi
      i=$((j + 1))
      continue
    fi
    local ch="${rest:0:1}"
    case "$ch" in
      .|+|\^|\$|\(|\)|\{|\}|\|) result+='\'"$ch" ;;
      \\) result+='\\\\' ;;
      *) result+="$ch" ;;
    esac
    i=$((i + 1))
  done

  printf -v "$1" '^%s$' "$result"
}

# _set_compiled_touch_matcher <touch>
#   — renseigne _COMPILED_TOUCH_KIND et _COMPILED_TOUCH_VALUE sans sérialiser
#   le motif, afin de préserver aussi les caractères tabulation/newline.
_set_compiled_touch_matcher() {
  local touch="$1"
  local kind matcher normalized prefix regex_rc

  normalized="${touch%/}"
  if [[ "$touch" != *[\*\?\[]* && "$touch" != *\\* ]]; then
    kind="prefix"
    matcher="$normalized"
  elif [[ "$touch" == *'/**' ]]; then
    prefix="${touch%'/**'}"
    if [[ -n "$prefix" && "$prefix" != *[\*\?\[]* ]]; then
      kind="prefix"
      matcher="$prefix"
    elif _glob_pattern_supported "$touch"; then
      kind="regex"
      _glob_to_regex_to matcher "$touch"
    else
      kind="unsupported"
      matcher=""
    fi
  elif _glob_pattern_supported "$touch"; then
    kind="regex"
    _glob_to_regex_to matcher "$touch"
  else
    kind="unsupported"
    matcher=""
  fi

  if [[ "$kind" == "regex" ]]; then
    if [[ "" =~ $matcher ]] 2>/dev/null; then   # Bash 5.3 annonce un motif mal formé
      regex_rc=0
    else
      regex_rc=$?
    fi
    if [[ "$regex_rc" -eq 2 ]]; then
      # La whitelist porte sur la forme glob. Une traduction ERE encore
      # invalide garde le no-match silencieux du matcher Bash historique.
      kind="never"
      matcher=""
    fi
  fi

  _COMPILED_TOUCH_KIND="$kind"
  _COMPILED_TOUCH_VALUE="$matcher"
}

# _compile_touch_matcher <touch>
#   — retourne kind<TAB>matcher pour les plans dont les champs sont déjà
#   échappés par jq @tsv.
_compile_touch_matcher() {
  _set_compiled_touch_matcher "$1"
  printf '%s\t%s\n' "$_COMPILED_TOUCH_KIND" "$_COMPILED_TOUCH_VALUE"
}

# _path_matches_compiled_touch <path> <touch> <kind> <matcher>
#   — équivalent sans recompilation de path_matches_touch.
_path_matches_compiled_touch() {
  local path="$1"
  local touch="$2"
  local kind="$3"
  local matcher="$4"
  local policy="${_FEATURES_MATCHING_POLICY:-warn}"

  [[ -z "$path" || -z "$touch" ]] && return 1
  [[ "$path" == "$touch" ]] && return 0

  case "$kind" in
    prefix)
      [[ "$path" == "$matcher" || "$path" == "$matcher"/* ]] && return 0
      ;;
    regex)
      [[ "$path" =~ $matcher ]] && return 0
      ;;
    unsupported)
      case "$policy" in
        silent) ;;
        strict) printf '[features-matcher] pattern non supporté : %s\n' "$touch" >&2; return 2 ;;
        *)      printf '[features-matcher] pattern non supporté : %s\n' "$touch" >&2 ;;
      esac
      ;;
  esac
  return 1
}

# _compile_feature_matcher_plan <index_json> <plan_tsv>
#   — compile une fois les motifs touches:/touches_shared: pour les callers qui
#   testent plusieurs chemins. Le plan sur disque traverse les sous-shells sans
#   dépendre des tableaux associatifs absents de Bash 3.2.
#   Colonnes : relation, scope, id, feature_path, touch, kind, matcher.
#   L'index est lu via stdin : un chemin /dev/fd/N (substitution de processus)
#   est ouvert par Bash, pas par un jq natif Windows qui ne le connaît pas.
_compile_feature_matcher_plan() {
  local index_file="$1"
  local plan_file="$2"
  local relation scope id feature_path touch kind matcher

  : > "$plan_file"
  while IFS=$'\t' read -r relation scope id feature_path touch; do
    [[ -z "$relation" || -z "$scope" || -z "$touch" ]] && continue
    _set_compiled_touch_matcher "$touch"
    kind="$_COMPILED_TOUCH_KIND"
    matcher="$_COMPILED_TOUCH_VALUE"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$relation" "$scope" "$id" "$feature_path" "$touch" "$kind" "$matcher" \
      >> "$plan_file"
  done < <(jq -r '
    .features[] as $f |
    (
      (($f.touches // [])[] | ["direct", $f.scope, $f.id, $f.path, .]),
      (($f.touches_shared // [])[] | ["shared", $f.scope, $f.id, $f.path, .])
    ) | @tsv
  ' < "$index_file" 2>/dev/null)
}

# _features_matching_path_from_plan <plan_tsv> <path> <direct|shared> <basic|ranked>
#   — applique un plan precompile avec la meme semantique et la meme politique
#   silent/warn/strict que path_matches_touch.
_features_matching_path_from_plan() {
  local plan_file="$1"
  local rel_path="$2"
  local relation="$3"
  local output_mode="$4"
  local policy="${_FEATURES_MATCHING_POLICY:-warn}"

  [[ -z "$rel_path" ]] && return 0

  AIC_MATCH_REL_PATH="$rel_path" awk -F '\t' \
    -v wanted_relation="$relation" \
    -v output_mode="$output_mode" \
    -v policy="$policy" '
      $1 != wanted_relation { next }
      {
        rel_path = ENVIRON["AIC_MATCH_REL_PATH"]
        matched = 0
        if (rel_path == $5) {
          matched = 1
        } else if ($6 == "prefix") {
          matched = (rel_path == $7 || index(rel_path, $7 "/") == 1)
        } else if ($6 == "regex") {
          matched = (rel_path ~ $7)
        } else if ($6 == "unsupported") {
          if (policy != "silent") {
            printf "[features-matcher] pattern non supporté : %s\n", $5 > "/dev/stderr"
          }
          if (policy == "strict") strict_seen = 1
        }

        if (matched) {
          if (output_mode == "ranked") row = $2 "\t" $3 "\t" $4 "\t" $5
          else row = $2 "\t" $3 "\t" $4
          if (!seen[row]++) print row
        }
      }
      END { if (strict_seen) exit 2 }
    ' "$plan_file"
}

# Matching canonique pour les entrées `touches:` (path-aware, whitelist B2).
# Politique sur pattern non supporté : pilotée par _FEATURES_MATCHING_POLICY
# (silent | warn | strict). Défaut : warn.
#   - silent : retourne 1 (no-match) sans message.
#   - warn   : message stderr "[features-matcher] pattern non supporté : $touch", retourne 1.
#   - strict : message stderr et retourne 2 (caller doit propager exit ≠ 0).
# Supporte (whitelist B2) :
#   - fichier exact : src/foo.ts
#   - dossier      : src/auth couvre src/auth/service.ts
#   - glob bash path-aware : src/*.ts, app/*/page.tsx, lib/[ab].js
#   - **/, /**, /**/  : src/**/*.ts, **/x.ts, foo-*/**
path_matches_touch() {
  local path="$1"
  local touch="$2"
  local normalized="${touch%/}"
  local policy="${_FEATURES_MATCHING_POLICY:-warn}"

  [[ -z "$path" || -z "$touch" ]] && return 1
  [[ "$path" == "$touch" ]] && return 0

  # Fast-path : touch sans glob ni backslash → exact ou préfixe dossier. On garde
  # les backslashes sur le chemin lent pour préserver la politique unsupported.
  if [[ "$touch" != *[\*\?\[]* && "$touch" != *\\* ]]; then
    [[ "$path" == "$normalized" || "$path" == "$normalized"/* ]] && return 0
    return 1
  fi

  # Fast-path : `dir/**` (préfixe sans glob) → match dossier récursif en pur
  # bash, sans _glob_pattern_supported (forks tr/wc) ni _glob_to_regex. Même
  # sémantique que le regex équivalent (vérifié différentiellement). Un préfixe
  # contenant un glob (`foo-*/**`) retombe sur le chemin regex ci-dessous.
  if [[ "$touch" == *'/**' ]]; then
    local _ds_prefix="${touch%'/**'}"
    if [[ -n "$_ds_prefix" && "$_ds_prefix" != *[\*\?\[]* ]]; then
      [[ "$path" == "$_ds_prefix" || "$path" == "$_ds_prefix"/* ]] && return 0
      return 1
    fi
  fi

  # Pattern non supporté → politique 3 niveaux.
  if ! _glob_pattern_supported "$touch"; then
    case "$policy" in
      silent) ;;
      strict) printf '[features-matcher] pattern non supporté : %s\n' "$touch" >&2; return 2 ;;
      *)      printf '[features-matcher] pattern non supporté : %s\n' "$touch" >&2 ;;
    esac
    return 1
  fi

  # Avec glob : conversion regex path-aware + match POSIX.
  local regex
  _glob_to_regex_to regex "$touch"
  # Motif mal formé, comme `[z-a]` : aucun fichier ne correspond. Bash 5.3 ajoute un message interne,
  # sans intérêt pour qui lit le contrôle.
  [[ "$path" =~ $regex ]] 2>/dev/null && return 0
  return 1
}

# Écarte d'avance, dans le jq qui lit l'index, les motifs sans joker qui ne couvrent pas `$path` :
# mêmes règles que le premier cas de path_matches_touch, qui reste seul juge du reste. Sur un index
# de 10 000 motifs, une centaine seulement arrive à la boucle bash. Un motif à joker, à barre
# oblique inverse ou à caractère de contrôle passe toujours (avertissement « non supporté » gardé).
_AIC_TOUCH_PREFILTER_JQ='def may_match($path): tostring as $t | ($t | if endswith("/") then .[:-1] else . end) as $n
  | ($t | test("[*?\\[\\\\\t\n\r]")) or $path == $t or $path == $n or ($path | startswith($n + "/"));'

features_matching_path() {
  local index_file="$1"
  local rel_path="$2"
  local strict_seen=0
  local raw_output=""

  [[ -f "$index_file" ]] || return 0

  if [[ -n "${_AI_CONTEXT_FEATURE_MATCHER_PLAN:-}" \
    && -f "$_AI_CONTEXT_FEATURE_MATCHER_PLAN" \
    && "${_AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE:-}" == "$index_file" ]]; then
    _features_matching_path_from_plan \
      "$_AI_CONTEXT_FEATURE_MATCHER_PLAN" "$rel_path" direct basic
    return $?
  fi

  # Note : while ... done | awk crée un subshell qui ne propage pas strict_seen.
  # On stocke d'abord, puis on dédup.
  # Note : path_matches_touch peut retourner 1 (no-match) ou 2 (strict unsupported).
  # On utilise `|| rc=$?` pour capturer sans déclencher `set -e` chez le caller.
  while IFS=$'\t' read -r scope id feature_path touch; do
    [[ -z "$scope" || -z "$touch" ]] && continue
    local rc=0
    path_matches_touch "$rel_path" "$touch" || rc=$?
    case "$rc" in
      0) raw_output+="$scope"$'\t'"$id"$'\t'"$feature_path"$'\n' ;;
      2) strict_seen=1 ;;  # pattern unsupported en mode strict, propager après
      *) ;;
    esac
  done < <(jq -r --arg path "$rel_path" "$_AIC_TOUCH_PREFILTER_JQ"'.features[] | . as $f | ($f.touches // [])[] | select(may_match($path)) | [$f.scope, $f.id, $f.path, .] | @tsv' < "$index_file" 2>/dev/null)

  printf '%s' "$raw_output" | awk '!seen[$0]++'

  # En mode strict, propager exit ≠ 0 si au moins un pattern unsupported.
  [[ "$strict_seen" -eq 1 ]] && return 2
  return 0
}

# features_matching_path_ranked <index> <path>
#   — comme features_matching_path mais retourne 4 colonnes :
#   scope\tid\tfeature_path\ttouch_matched. Le caller peut scorer chaque match
#   par specificity du `touch_matched` pour le ranking.
#   Compat ascendante : features_matching_path à 3 colonnes reste inchangée.
features_matching_path_ranked() {
  local index_file="$1"
  local rel_path="$2"
  local strict_seen=0
  local raw_output=""

  [[ -f "$index_file" ]] || return 0

  if [[ -n "${_AI_CONTEXT_FEATURE_MATCHER_PLAN:-}" \
    && -f "$_AI_CONTEXT_FEATURE_MATCHER_PLAN" \
    && "${_AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE:-}" == "$index_file" ]]; then
    _features_matching_path_from_plan \
      "$_AI_CONTEXT_FEATURE_MATCHER_PLAN" "$rel_path" direct ranked
    return $?
  fi

  # Note : path_matches_touch peut retourner 1 (no-match) ou 2 (strict).
  # `|| rc=$?` capture sans déclencher `set -e` chez le caller.
  while IFS=$'\t' read -r scope id feature_path touch; do
    [[ -z "$scope" || -z "$touch" ]] && continue
    local rc=0
    path_matches_touch "$rel_path" "$touch" || rc=$?
    case "$rc" in
      0) raw_output+="$scope"$'\t'"$id"$'\t'"$feature_path"$'\t'"$touch"$'\n' ;;
      2) strict_seen=1 ;;
      *) ;;
    esac
  done < <(jq -r --arg path "$rel_path" "$_AIC_TOUCH_PREFILTER_JQ"'.features[] | . as $f | ($f.touches // [])[] | select(may_match($path)) | [$f.scope, $f.id, $f.path, .] | @tsv' < "$index_file" 2>/dev/null)

  printf '%s' "$raw_output" | awk '!seen[$0]++'

  [[ "$strict_seen" -eq 1 ]] && return 2
  return 0
}

# _score_touch_pattern <touch>
#   — score numérique pour ranking (plus haut = plus spécifique).
#   Format sortie : "tier prefix_len wildcards" (tab-separated, à trier décroissant
#   sur tier puis prefix_len puis ascendant sur wildcards).
#   tier : 3=exact, 2=dossier sans glob avec slash final, 1=glob.
#   prefix_len : longueur du préfixe non-glob.
#   wildcards : nombre de wildcards pondéré (** compte 2, * compte 1).
_score_touch_pattern() {
  local touch="$1"
  local tier prefix_len wildcards

  if [[ "$touch" != *[\*\?\[]* ]]; then
    # Pas de glob : seul un slash final exprime un dossier. Un fichier comme
    # Makefile ou README reste un exact file même sans extension.
    if [[ "$touch" == */ ]]; then
      tier=2
    else
      tier=3
    fi
    prefix_len=${#touch}
    wildcards=0
  else
    tier=1
    local i=0
    while [[ $i -lt ${#touch} ]]; do
      local ch="${touch:$i:1}"
      [[ "$ch" == "*" || "$ch" == "?" || "$ch" == "[" ]] && break
      i=$((i + 1))
    done
    prefix_len=$i
    local no_dstar="${touch//\*\*/}"
    local doublestar_count=$(( (${#touch} - ${#no_dstar}) / 2 ))
    local no_star="${no_dstar//\*/}"
    local star_count=$(( ${#no_dstar} - ${#no_star} ))
    wildcards=$((doublestar_count * 2 + star_count))
  fi

  printf '%d\t%d\t%d\n' "$tier" "$prefix_len" "$wildcards"
}

features_matching_shared_path() {
  local index_file="$1"
  local rel_path="$2"

  [[ -f "$index_file" ]] || return 0

  # Lire d'abord, écrire ensuite (voir _vcs_git_status_paths dans _vcs.sh) : l'écriture
  # vers awk part d'un processus sans enfant ; autant de processus qu'avant. La boucle
  # ne tourne plus dans un sous-shell : ses variables sont locales.
  local scope id feature_path touch
  local -a matches=()
  while IFS=$'\t' read -r scope id feature_path touch; do
    [[ -z "$scope" || -z "$touch" ]] && continue
    if path_matches_touch "$rel_path" "$touch"; then
      matches+=("$scope"$'\t'"$id"$'\t'"$feature_path")
    fi
  done < <(jq -r --arg path "$rel_path" "$_AIC_TOUCH_PREFILTER_JQ"'.features[] | . as $f | ($f.touches_shared // [])[] | select(may_match($path)) | [$f.scope, $f.id, $f.path, .] | @tsv' < "$index_file" 2>/dev/null)
  [[ ${#matches[@]} -gt 0 ]] || return 0
  printf '%s\n' "${matches[@]}" | awk '!seen[$0]++'
}

features_related_to_path() {
  local index_file="$1"
  local rel_path="$2"
  features_matching_path "$index_file" "$rel_path" | awk -F '\t' 'BEGIN{OFS="\t"} {print "direct",$1,$2,$3}'
  features_matching_shared_path "$index_file" "$rel_path" | awk -F '\t' 'BEGIN{OFS="\t"} {print "shared",$1,$2,$3}'
}

# Vérifie qu'un motif `touches:` reste à l'intérieur du repo.
# Rejette :
#   - chemins absolus Unix (/etc/...)
#   - chemins absolus Windows lettre+drive (C:\..., C:/...)
#   - chemins UNC Windows (\\server\share, //server/share)
#   - chemins absolus backslash (\Windows\System32)
#   - traversées (.., ../foo, foo/../bar, foo/..)
#   - expansion home (~/...)
#   - NUL byte ou caractères de contrôle (newline, tab) dans le motif
# Ne fait pas d'expansion glob — vérifie le motif lui-même.
# Retourne 0 si le motif est sûr, 1 sinon.
is_path_within_repo() {
  local p="$1"
  [[ -z "$p" ]] && return 1
  # Caractères de contrôle (multilignes, tabs). NUL byte n'est pas
  # vérifié car les variables bash ne peuvent pas en contenir.
  [[ "$p" == *$'\n'* || "$p" == *$'\t'* ]] && return 1
  # Absolu Unix ou UNC forward-slash (//server)
  [[ "$p" == /* ]] && return 1
  # Absolu Windows lettre+drive (C:..., C:/..., C:\...)
  [[ "$p" =~ ^[A-Za-z]: ]] && return 1
  # Absolu backslash ou UNC Windows (\Windows, \\server)
  [[ "$p" == \\* ]] && return 1
  [[ "$p" == "~"* ]] && return 1
  case "$p" in
    ..|../*|*/..|*/../*) return 1 ;;
  esac
  return 0
}

# _aic_jobs_to <var> — nombre de parts à lancer ensemble : `AI_CONTEXT_JOBS` (entier de 1 à
# 64), sinon le nombre de processeurs, plafonné à 8 pour laisser le poste utilisable.
_aic_jobs_to() {
  local _aj="${AI_CONTEXT_JOBS:-}"
  if ! [[ "$_aj" =~ ^[1-9][0-9]?$ && "$_aj" -le 64 ]]; then
    _aj="${NUMBER_OF_PROCESSORS:-}"
    [[ "$_aj" =~ ^[1-9][0-9]*$ ]] || _aj="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
    [[ "$_aj" =~ ^[1-9][0-9]*$ ]] || _aj=4
    [[ "$_aj" -le 8 ]] || _aj=8
  fi
  printf -v "$1" '%s' "$_aj"
}

# _aic_parallel_lines <minimum par part> <fonction> [arguments…] — découpe les lignes de
# l'entrée standard en parts contiguës, chacune lue par <fonction> dans un sous-shell, toutes
# lancées ensemble. Les sorties sont rendues part après part : même contenu, même ordre qu'une
# boucle unique, sur chacun des deux flux. Sous Git Bash, où lancer un programme coûte cher, la
# durée est divisée par le nombre de parts (core/hooks-sans-sous-processus).
# Le code de la première part en échec est rendu dans `_aic_parallel_rc`, pas en code retour :
# appelée sans `||`, la fonction garde `set -e` actif dans les parts, donc un arrêt imprévu reste
# un échec. Une variable modifiée par <fonction> ne revient pas à l'appelant.
_aic_parallel_rc=0
_aic_parallel_pids=()
_aic_parallel_dir=""
_aic_parallel_lines() {
  local _ap_min="$1" _ap_fn="$2" _ap_n=0 _ap_jobs _ap_i _ap_from _ap_to _ap_line _ap_st
  local _ap_lines=()
  shift 2
  _aic_parallel_rc=0
  _aic_parallel_pids=()
  while IFS= read -r _ap_line || [[ -n "$_ap_line" ]]; do
    _ap_lines+=("$_ap_line")
    _ap_n=$((_ap_n + 1))
  done
  [[ "$_ap_n" -gt 0 ]] || return 0
  _aic_jobs_to _ap_jobs
  [[ $((_ap_n / _ap_min)) -ge "$_ap_jobs" ]] || _ap_jobs=$((_ap_n / _ap_min))
  [[ "$_ap_jobs" -ge 1 ]] || _ap_jobs=1
  _aic_parallel_dir="$(mktemp -d "${TMPDIR:-/tmp}/aic-parallel.XXXXXX")" || { _aic_parallel_rc=1; return 0; }
  for ((_ap_i = 0; _ap_i < _ap_jobs; _ap_i++)); do
    _ap_from=$((_ap_n * _ap_i / _ap_jobs))
    _ap_to=$((_ap_n * (_ap_i + 1) / _ap_jobs))
    # Une commande en arrière-plan ignore Ctrl-C : sans ce piège, les parts survivraient.
    # Liste lue dans un fichier, pas dans un tube : la part est un seul processus, que
    # _aic_parallel_stop arrête, et rien n'est perdu sous Bash 3.2 quand un enfant se termine.
    printf '%s\n' "${_ap_lines[@]:_ap_from:_ap_to-_ap_from}" > "$_aic_parallel_dir/$_ap_i.in"
    ( trap 'exit 130' INT
      "$_ap_fn" "$@" ) < "$_aic_parallel_dir/$_ap_i.in" \
      > "$_aic_parallel_dir/$_ap_i.out" 2> "$_aic_parallel_dir/$_ap_i.err" &
    _aic_parallel_pids+=("$!")
  done
  for ((_ap_i = 0; _ap_i < _ap_jobs; _ap_i++)); do
    _ap_st=0
    wait "${_aic_parallel_pids[_ap_i]}" || _ap_st=$?
    [[ "$_ap_st" -eq 0 || "$_aic_parallel_rc" -ne 0 ]] || _aic_parallel_rc="$_ap_st"
    [[ ! -s "$_aic_parallel_dir/$_ap_i.out" ]] || cat "$_aic_parallel_dir/$_ap_i.out" || _aic_parallel_rc=1
    [[ ! -s "$_aic_parallel_dir/$_ap_i.err" ]] || cat "$_aic_parallel_dir/$_ap_i.err" >&2
  done
  _aic_parallel_pids=()
  rm -rf "$_aic_parallel_dir"
  _aic_parallel_dir=""
  return 0
}

# _aic_parallel_stop — arrête les parts encore en cours et retire leur dossier ; à appeler dans
# le nettoyage d'un script interrompu.
_aic_parallel_stop() {
  local _ap_pid
  for _ap_pid in ${_aic_parallel_pids[@]+"${_aic_parallel_pids[@]}"}; do
    kill "$_ap_pid" 2>/dev/null || true
  done
  _aic_parallel_pids=()
  [[ -z "$_aic_parallel_dir" ]] || rm -rf "$_aic_parallel_dir"
  _aic_parallel_dir=""
  return 0
}

# yq_v4 — vrai si le yq du PATH est celui de mikefarah, version 4. Le yq écrit en Python (celui
# d'apt et de pip) a une autre syntaxe : sans ce test, son échec passe pour un YAML invalide. Son
# numéro de version ne le distingue pas (il existe en 4.x) : on essaie l'appel dont les scripts ont
# besoin, une fois par processus. À vérifier avant tout `yq -o=json` ; sinon, se replier comme si yq
# était absent.
YQ_V4=""
yq_v4() {
  if [[ -z "$YQ_V4" ]]; then
    YQ_V4=0
    if command -v yq >/dev/null 2>&1 \
      && [[ "$(printf 'a: 1\n' | yq -o=json -I=0 '.' 2>/dev/null || true)" == '{"a":1}' ]]; then YQ_V4=1; fi
  fi
  [[ "$YQ_V4" == 1 ]]
}

# Lit une valeur depuis .ai/config.yml via yq v4.
# Usage : read_config <yaml_path_dotted> <fallback> [config_file]
# Ex.   : read_config 'progress.auto_transitions.spec_to_implement' 'true'
#         read_config 'context.max_tokens_warn' '0'
# Si yq absent ou champ manquant/null, retourne le fallback (pas de bruit stderr).
read_config() {
  local key="$1"
  local fallback="$2"
  local config_file="${3:-${AI_CONTEXT_CONFIG_FILE:-.ai/config.yml}}"
  [[ ! -f "$config_file" ]] && { printf '%s' "$fallback"; return 0; }
  command -v yq >/dev/null 2>&1 || { printf '%s' "$fallback"; return 0; }
  local out
  out=$(yq -r ".${key}" "$config_file" 2>/dev/null || true)
  if [[ -z "$out" || "$out" == "null" ]]; then
    printf '%s' "$fallback"
  else
    printf '%s' "$out"
  fi
}

sanitize_state_token() {
  local token
  token=$(printf '%s' "$1" | tr -c '[:alnum:]._-' '_' | LC_ALL=C cut -c1-120)
  case "$token" in
    .|..) token="_$token" ;;
  esac
  printf '%s' "$token"
}

# ─── État de session des hooks (rappel par tour, garde-fou de taille) ───
# Dossier par session sous .ai/.session-injected-docs/ (même racine que la dédup
# des fiches) ; purge best-effort des sessions mortes au premier appel.
# Usage : session_state_dir <repo_root> <session_id> ; imprime le dossier, ou rien.
session_state_dir() {
  local repo="$1" sid="$2" base dir
  [[ -n "$sid" ]] || return 0
  base="$repo/.ai/.session-injected-docs"
  dir="$base/$(sanitize_state_token "$sid")"
  if [[ ! -d "$dir" ]]; then
    mkdir -p "$dir" 2>/dev/null || return 0
    find "$base" -mindepth 1 -maxdepth 1 -type d -mtime +2 -exec rm -rf {} + 2>/dev/null || true
  fi
  [[ -w "$dir" ]] && printf '%s' "$dir"
  return 0
}

# session_context_tokens <transcript> — taille du contexte à la dernière requête
# de l'assistant (entrée + cache lu + cache écrit), 0 si illisible. Borné aux
# 300 dernières lignes : coût constant quelle que soit la longueur de la session.
session_context_tokens() {
  local transcript="$1" out
  [[ -n "$transcript" && -r "$transcript" ]] || { printf '0'; return 0; }
  out=$(tail -n 300 "$transcript" 2>/dev/null | jq -Rn '
    [inputs | fromjson? | select(.type == "assistant" and (.message.usage // null) != null)]
    | last | (.message.usage // {})
    | (.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0)
  ' 2>/dev/null || true)
  [[ "$out" =~ ^[0-9]+$ ]] && printf '%s' "$out" || printf '0'
}

# _aic_lock_take <chemin> — prend un verrou : crée le fichier, ou échoue s'il existe déjà.
# Le shell le crée lui-même en une seule opération (`set -C`), sans lancer de programme.
# Pas `mkdir` : celui d'Ubuntu 26.04 (uutils 0.8) regarde d'abord si le dossier existe, puis
# rend 0 même quand un autre processus vient de le créer. Deux appels obtenaient le verrou.
_aic_lock_take() {
  local _alt_rc=0 _alt_set=0
  case "$-" in *C*) ;; *) _alt_set=1; set -C ;; esac
  { printf '' > "$1"; } 2>/dev/null || _alt_rc=1
  [[ "$_alt_set" -eq 0 ]] || set +C
  return "$_alt_rc"
}

# _aic_lock_drop <chemin> — rend un verrou, ou retire un verrou orphelin (dossier dans les versions précédentes).
_aic_lock_drop() {
  rm -f "$1" 2>/dev/null || rmdir "$1" 2>/dev/null
}

# Verrou portable — pas de flock sur macOS par défaut.
# Usage : with_index_lock bash build-feature-index.sh --write
with_index_lock() {
  local lock_dir="${AI_CONTEXT_LOCK_DIR:-/tmp/.ai-context-$(id -u 2>/dev/null || echo user)-index.lock}"
  local tries=0
  local max_tries=30  # 3s max (30 × 0.1s)
  local stale_min="${AI_CONTEXT_LOCK_STALE_MIN:-1}"
  while ! _aic_lock_take "$lock_dir"; do
    # Récupération d'un lock orphelin : un process tué brutalement (SIGKILL,
    # crash, coupure) ne déclenche pas le trap et laisse "$lock_dir" derrière
    # lui. Sans cette reprise, tout run ultérieur timeout en 3s (return 75) à
    # perpétuité. Les opérations sous lock étant sub-secondes, un lock plus
    # vieux que stale_min minute(s) est considéré orphelin et récupéré une fois.
    if [[ -e "$lock_dir" ]] && find "$lock_dir" -maxdepth 0 -mmin "+$stale_min" 2>/dev/null | grep . >/dev/null; then
      log_debug "lock orphelin (> ${stale_min}min) récupéré : $lock_dir"
      _aic_lock_drop "$lock_dir" && continue
    fi
    tries=$((tries + 1))
    if [[ $tries -ge $max_tries ]]; then
      log_debug "lock timeout sur $lock_dir"
      return 75
    fi
    sleep 0.1
  done
  # shellcheck disable=SC2064
  trap "_aic_lock_drop '$lock_dir' || true" EXIT INT TERM
  "$@"
  local rc=$?
  _aic_lock_drop "$lock_dir" || true
  trap - EXIT INT TERM
  return $rc
}

# ─── Mode « fiches hors VCS » (core/features-out-of-vcs) ───
# Certains dépôts installent ai_context sans jamais le versionner : `.ai/`,
# `.docs/`, les shims et les hooks y sont exclus via `.git/info/exclude`. Les
# gates de fraîcheur, qui cherchent la fiche dans le delta git, y échouent
# toujours — une fiche exclue n'est ni « staged » ni « pending ».
# La clé project-owned `features.vcs_tracked: false` bascule ces gates sur une
# lecture disque + une baseline de hachage locale. Clé absente ou `true` =
# comportement historique à l'octet près.

# _read_yaml_scalar <section> <key> [config_file] — lit une scalaire YAML de
# premier niveau sous `<section>:`. Même esprit que _read_coverage_list : pas de
# dépendance à yq (absent chez plusieurs consommateurs, et read_config
# retomberait alors silencieusement sur le fallback).
# Valeur entre guillemets simples ou doubles : lue jusqu'au guillemet fermant
# (`#` et espaces internes préservés ; `''` dans une valeur simple et `\"`, `\\`
# dans une valeur double sont déséchappés). Valeur nue : le commentaire n'est
# retiré qu'à partir d'un `#` précédé d'un espace, ou si la valeur commence par `#`.
_read_yaml_scalar() {
  local section="$1"
  local key="$2"
  local config_file="${3:-$(_coverage_config_file)}"
  [[ -f "$config_file" ]] || return 0
  awk -v section="$section" -v key="$key" -v sq="'" -v dq='"' '
    $0 ~ ("^" section ":[[:space:]]*(#.*)?$") { in_sec=1; next }
    in_sec && /^[^[:space:]#]/ { in_sec=0 }
    in_sec && $0 ~ ("^[[:space:]]+" key ":") {
      line=$0
      sub("^[[:space:]]+" key ":[[:space:]]*", "", line)
      q=substr(line, 1, 1)
      if (q == sq || q == dq) {
        out=""
        n=length(line)
        for (i=2; i<=n; i++) {
          c=substr(line, i, 1)
          if (q == dq && c == "\\") {
            nx=substr(line, i+1, 1)
            if (nx == dq || nx == "\\") { out=out nx; i++; continue }
          }
          if (c == q) {
            if (q == sq && substr(line, i+1, 1) == sq) { out=out sq; i++; continue }
            break
          }
          out=out c
        }
        line=out
      } else {
        if (q == "#") { line="" }
        else { sub(/[[:space:]]+#.*$/, "", line) }
        gsub(/[[:space:]]+$/, "", line)
      }
      if (length(line) > 0) { print line; exit }
    }
  ' "$config_file"
}

# _config_read_failed <fichier> — ligne d'erreur commune du lecteur de configuration.
_config_read_failed() {
  printf 'configuration illisible : %s (réglage non lu)\n' "$1" >&2
}

# _config_file_has_key <fichier> <section> <clé> — 0 si le fichier déclare la clé
# sous `<section>:`, même avec une valeur vide (`key: ""`) ; 1 si la clé ou le
# fichier manque ; 2 si le fichier existe mais ne se lit pas (pas un fichier
# ordinaire, droits, `awk` en échec), après une ligne sur la sortie d'erreur.
_config_file_has_key() {
  local found
  [[ -e "$1" ]] || return 1
  if [[ -f "$1" && -r "$1" ]] && found="$(awk -v section="$2" -v key="$3" '
    $0 ~ ("^" section ":[[:space:]]*(#.*)?$") { in_sec=1; next }
    in_sec && /^[^[:space:]#]/ { in_sec=0 }
    in_sec && $0 ~ ("^[[:space:]]+" key ":") { print "oui"; exit }
  ' "$1")"; then
    [[ "$found" == oui ]] && return 0
    return 1
  fi
  _config_read_failed "$1"
  return 2
}

# project_config_has <section> <key> [ENV_VAR] [root] — 0 si la clé est DÉFINIE
# (même vide), 1 si elle est absente, 2 si un fichier de configuration présent ne
# se lit pas (une ligne d'erreur le nomme). Distingue « absent » de « explicitement
# vide » : une valeur vide posée volontairement (variable d'environnement définie,
# `key: ""` dans un fichier) est un opt-out, pas un oubli. Même précédence que
# project_config_scalar : variable, `.ai/project/config.yml`, `.ai/config.yml`.
project_config_has() {
  local section="$1" key="$2" env_name="${3:-}" root="${4:-.}" file rc
  if [[ -n "$env_name" && -n "${!env_name+x}" ]]; then
    return 0
  fi
  for file in "$root/.ai/project/config.yml" "$root/.ai/config.yml"; do
    rc=0; _config_file_has_key "$file" "$section" "$key" || rc=$?
    [[ "$rc" -eq 1 ]] || return "$rc"
  done
  return 1
}

# project_config_scalar <section> <key> [ENV_VAR] [root] — valeur d'une clé
# project-owned, par précédence : variable d'environnement ENV_VAR si elle est
# définie (même vide : opt-out explicite), puis `.ai/project/config.yml`, puis
# `.ai/config.yml`. Le premier fichier qui déclare la clé l'emporte, y compris
# avec une valeur vide (vide explicite, pas de repli sur le suivant). `root` vaut
# `.` par défaut ; les hooks passent la racine du dépôt, sans dépendre du
# répertoire courant. Sert aux clés `debate.*`, `delivery.*`, `review.*` et
# `knowledge.*` (dette : utilitaire historique sans fiche de contrat, décrit dans
# quality/review-evidence-gate). Trois issues :
#   valeur trouvée            code 0, la valeur sur la sortie standard ;
#   clé ou fichiers absents   code 0, une ligne vide ;
#   lecture en échec          code 2, rien sur la sortie standard, une ligne
#                             d'erreur qui nomme le fichier. Un fichier présent
#                             mais illisible (pas un fichier ordinaire, droits,
#                             `awk` en échec) arrête la lecture : pas de repli
#                             sur le fichier suivant.
# Un appelant qui écrit `x="$(project_config_scalar …)"` sous `set -e` s'arrête
# sur l'échec ; `local x="$(…)"`, un `$(…)` dans une condition ou un `|| true`
# le masquent et retombent sur la valeur vide.
project_config_scalar() {
  local section="$1" key="$2" env_name="${3:-}" root="${4:-.}" file value="" rc
  if [[ -n "$env_name" && -n "${!env_name+x}" ]]; then
    printf '%s\n' "${!env_name}"
    return 0
  fi
  for file in "$root/.ai/project/config.yml" "$root/.ai/config.yml"; do
    rc=0; _config_file_has_key "$file" "$section" "$key" || rc=$?
    [[ "$rc" -ne 1 ]] || continue
    [[ "$rc" -eq 0 ]] || return 2
    value="$(_read_yaml_scalar "$section" "$key" "$file")" || { _config_read_failed "$file"; return 2; }
    break
  done
  printf '%s\n' "$value"
}

# project_config_list <section> <key> [root] — éléments d'une liste YAML en style
# bloc d'une clé project-owned, un par ligne. Même précédence de fichiers que
# project_config_scalar (`.ai/project/config.yml`, puis `.ai/config.yml`) : le
# premier fichier qui déclare la clé l'emporte, y compris avec une liste vide
# (`key:` sans élément = aucune entrée, pas de repli sur le suivant). Sert à
# `review.risky_paths` (quality/review-depth-by-risk). Mêmes trois issues que
# project_config_scalar : liste (code 0), rien (code 0, clé ou fichiers
# absents), lecture en échec (code 2, rien sur la sortie standard, une ligne
# d'erreur qui nomme le fichier).
project_config_list() {
  local section="$1" key="$2" root="${3:-.}" file items rc
  for file in "$root/.ai/project/config.yml" "$root/.ai/config.yml"; do
    rc=0; _config_file_has_key "$file" "$section" "$key" || rc=$?
    [[ "$rc" -ne 1 ]] || continue
    [[ "$rc" -eq 0 ]] || return 2
    items="$(_read_yaml_list "$section" "$key" "$file")" || { _config_read_failed "$file"; return 2; }
    [[ -z "$items" ]] || printf '%s\n' "$items"
    return 0
  done
  return 0
}

# debate_review_candidates <trivial|standard|risky> [root] — candidats de
# revue ordonnés sous `debate.review_<niveau>`, au format
# `agent|modele|effort`. Une liste
# explicitement vide reste vide. Les défauts ne s'appliquent que lorsque la clé
# du niveau est absente ; aic-dev-probe.sh conserve séparément la compatibilité
# des anciennes clés `debate.codex_args` / `debate.claude_args`.
debate_review_candidates() {
  local level="$1" root="${2:-.}" key="review_$1"
  case "$level" in
    trivial|standard|risky) ;;
    *) printf 'niveau de revue invalide : %s\n' "$level" >&2; return 2 ;;
  esac
  if project_config_has debate "$key" "" "$root"; then
    project_config_list debate "$key" "$root"
    return 0
  fi
  case "$level" in
    trivial)
      printf '%s\n' 'codex|gpt-5.6-luna|low' 'claude|sonnet|low' ;;
    standard)
      printf '%s\n' 'codex|gpt-6-astra|medium' 'claude|sonnet|medium' ;;
    risky)
      printf '%s\n' 'claude|opus|high' 'codex|gpt-6-astra|high' ;;
  esac
}

# debate_candidate_args <agent> <modele> <effort> — arguments opaques compris
# par le cockpit. `none` omet l'effort sans omettre le modèle.
debate_candidate_args() {
  local agent="$1" model="$2" effort="$3"
  case "$agent" in
    codex)
      if [[ "$effort" == "none" ]]; then printf '%s\n' "-m $model"
      else printf '%s\n' "-m $model -c model_reasoning_effort=$effort"; fi ;;
    claude)
      if [[ "$effort" == "none" ]]; then printf '%s\n' "--model $model"
      else printf '%s\n' "--model $model --effort $effort"; fi ;;
    *) printf 'agent de revue invalide : %s\n' "$agent" >&2; return 2 ;;
  esac
}

# invoke_readonly_agent <codex|claude> <prompt> <modèle> <effort> <sortie> <journal>
# — appel CLI commun à la revue adverse et à la sonde directe d'aic-dev.
# La sortie utile va dans <sortie>, les diagnostics dans <journal>, stdin reste
# fermé et les permissions sont limitées à la lecture. Un modèle vide laisse la
# CLI choisir son défaut ; `none` omet l'effort.
invoke_readonly_agent() {
  local agent="$1" prompt="$2" model="$3" effort="$4" output="$5" log="$6"
  local -a model_args=()
  case "$agent" in
    codex)
      [[ -z "$model" ]] || model_args+=(-m "$model")
      [[ "$effort" == none ]] || model_args+=(-c "model_reasoning_effort=$effort")
      AI_CONTEXT_ADVERSE_REVIEW=0 codex exec "${model_args[@]+"${model_args[@]}"}" \
        -s read-only --skip-git-repo-check -o "$output" "$prompt" \
        </dev/null >"$log" 2>&1
      ;;
    claude)
      [[ -z "$model" ]] || model_args+=(--model "$model")
      [[ "$effort" == none ]] || model_args+=(--effort "$effort")
      AI_CONTEXT_ADVERSE_REVIEW=0 claude "${model_args[@]+"${model_args[@]}"}" \
        -p "$prompt" \
        --permission-mode plan --settings '{"disableAllHooks":true}' \
        --strict-mcp-config --disable-slash-commands --tools "Read,Grep,Glob,Bash" \
        --allowedTools "Read Grep Glob Bash(git diff:*) Bash(git status:*)" \
        </dev/null >"$output" 2>"$log"
      ;;
    *)
      printf 'agent de revue invalide : %s\n' "$agent" >&2
      return 2
      ;;
  esac
}

_aic_process_tree() {
  local parent="$1" child
  for child in $(pgrep -P "$parent" 2>/dev/null); do _aic_process_tree "$child"; done
  printf '%s\n' "$parent"
}

_aic_kill_process_tree() {
  local root_pid="$1" pids grace=0 p alive
  pids="$(_aic_process_tree "$root_pid")"
  for p in $pids; do kill -TERM "$p" 2>/dev/null || true; done
  while [[ "$grace" -lt "${KILL_GRACE:-5}" ]]; do
    alive=0
    for p in $pids; do kill -0 "$p" 2>/dev/null && alive=1; done
    [[ "$alive" -eq 0 ]] && return 0
    sleep 1
    grace=$((grace + 1))
  done
  for p in $pids; do kill -KILL "$p" 2>/dev/null || true; done
  sleep 1
}

# run_supervised <délai secondes> <commande...> — exécute une commande avec
# arrêt de tout son arbre au dépassement. Retourne 124 sur délai dépassé.
run_supervised() {
  local timeout="$1" pid waited=0 rc=0
  shift
  "$@" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [[ "$waited" -ge "$timeout" ]]; then
      _aic_kill_process_tree "$pid"
      wait "$pid" 2>/dev/null || true
      return 124
    fi
    sleep 1
    waited=$((waited + 1))
  done
  wait "$pid" || rc=$?
  return "$rc"
}

# freshness_shared_exact_policy [root] — politique des propriétaires exacts ou
# dossiers ex æquo. Absente : primary ; déclarée mais illisible, ou fichier de
# configuration illisible : erreur explicite.
freshness_shared_exact_policy() {
  local root="${1:-.}" value has_rc=0
  project_config_has freshness shared_exact_policy "" "$root" || has_rc=$?
  if [[ "$has_rc" -eq 1 ]]; then
    printf 'primary\n'
    return 0
  fi
  if [[ "$has_rc" -ne 0 ]]; then
    printf 'freshness.shared_exact_policy illisible : fichier de configuration illisible (voir le message ci-dessus)\n' >&2
    return 1
  fi
  value="$(project_config_scalar freshness shared_exact_policy "" "$root")"
  case "$value" in
    primary|all) printf '%s\n' "$value" ;;
    *)
      printf 'freshness.shared_exact_policy illisible : « %s » (primary ou all attendu)\n' "$value" >&2
      return 1 ;;
  esac
}

# debate_max_turns [root] — budget de tours du débat d'aic-dev : `debate.max_turns`
# (entier strictement positif), sinon 10.
debate_max_turns() {
  local value
  value="$(project_config_scalar debate max_turns "" "${1:-.}")"
  case "$value" in
    ''|*[!0-9]*|0|00*) printf '10\n' ;;
    *) printf '%s\n' "$value" ;;
  esac
}

# debate_max_iterations [root] — plafond d'itérations **par discussion** du débat
# d'aic-dev (`ai-debate new --max-iterations`) : `debate.max_iterations`, entier au
# moins égal à 5 (le parcours minimal d'une discussion `arbitration: auto`), sinon 8
# (parcours nominal de cinq tours plus une ronde de correction de trois tours).
# Contrairement aux autres clés du débat, une valeur déclarée mais illisible (non
# entière, hors de 5 à 9999, zéro initial, vide) n'est jamais remplacée par le défaut :
# rien sur stdout, la raison sur stderr, code 1.
debate_max_iterations() {
  local root="${1:-.}" value
  if ! project_config_has debate max_iterations "" "$root"; then
    printf '8\n'
    return 0
  fi
  value="$(project_config_scalar debate max_iterations "" "$root")"
  case "$value" in
    [1-9]|[1-9][0-9]|[1-9][0-9][0-9]|[1-9][0-9][0-9][0-9])
      if [[ "$value" -ge 5 ]]; then
        printf '%s\n' "$value"
        return 0
      fi ;;
  esac
  printf 'debate.max_iterations illisible : « %s » (entier au moins égal à 5 attendu)\n' "$value" >&2
  return 1
}

# debate_timeout_seconds [root] — délai par tour du débat d'aic-dev (`run
# --timeout-seconds`) : `debate.timeout_seconds` ou AI_CONTEXT_DEBATE_TIMEOUT (entier
# strictement positif), sinon 900. La sonde du cockpit ne mesure pas un vrai tour :
# le délai par défaut du cockpit (120 s) est trop court pour un tour de revue réel.
debate_timeout_seconds() {
  local value
  value="$(project_config_scalar debate timeout_seconds AI_CONTEXT_DEBATE_TIMEOUT "${1:-.}")"
  case "$value" in
    ''|*[!0-9]*|0|00*) printf '900\n' ;;
    *) printf '%s\n' "$value" ;;
  esac
}

# debate_grid_version [root] — version de la grille de décision du débat d'aic-dev
# (`new --grid`) : `debate.grid_version` ou AI_CONTEXT_DEBATE_GRID_VERSION (entier
# strictement positif), sinon 3 (grille du cockpit qui porte la liste D de dev.md).
debate_grid_version() {
  local value
  value="$(project_config_scalar debate grid_version AI_CONTEXT_DEBATE_GRID_VERSION "${1:-.}")"
  case "$value" in
    ''|*[!0-9]*|0|00*) printf '3\n' ;;
    *) printf '%s\n' "$value" ;;
  esac
}

# features_vcs_tracked — 0 si les fiches sont versionnées (défaut historique),
# 1 si le dépôt est en mode « fiches hors VCS ».
# Précédence : .ai/project/config.yml (project-owned) > .ai/config.yml.
# Override d'environnement pour les tests : AI_CONTEXT_FEATURES_VCS_TRACKED.
features_vcs_tracked() {
  local value="${AI_CONTEXT_FEATURES_VCS_TRACKED:-}"
  if [[ -z "$value" && -f ".ai/project/config.yml" ]]; then
    value="$(_read_yaml_scalar features vcs_tracked ".ai/project/config.yml")"
  fi
  if [[ -z "$value" ]]; then
    value="$(_read_yaml_scalar features vcs_tracked ".ai/config.yml")"
  fi
  case "$value" in
    false|False|FALSE|no|No|0) return 1 ;;
    *) return 0 ;;
  esac
}

AI_CONTEXT_DOCS_BASELINE_FILE="${AI_CONTEXT_DOCS_BASELINE_FILE:-.ai/.docs-baseline.json}"

# _file_sha256 <path> — hachage portable (macOS, Linux, Git Bash). Vide si le
# fichier est illisible ou si aucun outil n'est disponible.
_file_sha256() {
  local path="$1"
  [[ -f "$path" ]] || return 0
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$path" 2>/dev/null | awk 'NR == 1 { print $1 }'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$path" 2>/dev/null | awk 'NR == 1 { print $1 }'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$path" 2>/dev/null | awk 'NR == 1 { print $NF }'
  else
    return 0
  fi
}

# _stdin_sha256 — même empreinte pour l'entrée standard. Code 1 si aucun outil n'est
# disponible : `shasum` manque dans un Git Bash non interactif, celui des hooks.
_stdin_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | awk '{ print $1 }'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{ print $1 }'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 | awk '{ print $NF }'
  else
    return 1
  fi
}

# decision_proposal <fichier> <id> — proposition d'une décision structurante : le
# titre `### <id> — …` et les lignes Question, Options, Recommandation et Faits du
# bloc, sous la section `## Décisions structurantes`. Contre-avis, Choix et Réponse
# au contre-avis sont omis : les remplir ne change ni la proposition ni son empreinte.
# Les blocs de code ne portent ni section ni décision (un exemple de gabarit n'est pas
# une décision). Code 1 et motif sur stderr : bloc absent, désigné deux fois, rubrique
# absente ou sans mot, ou ligne hors format (texte avant la première rubrique, puce non
# décalée d'un autre nom) : elle pourrait souffler le choix au relecteur.
decision_proposal() {
  LC_ALL=C awk -v id="$2" '
    { sub(/\r$/, ""); gsub(/\302\240|\342\200\257/, " "); sub(/[ \t]+$/, "") }
    match($0, /^ ? ? ?(```+|~~~+)/) {
      mark = substr($0, RSTART, RLENGTH); sub(/^ +/, "", mark)
      if (fence == "") fence = mark
      else if (index(mark, fence) == 1 && RLENGTH == length($0)) fence = ""
      if (block && field == "" && stray == "") stray = $0
      if (block && keep) print
      next
    }
    fence == "" && /^##? / { section = ($0 == "## Décisions structurantes"); block = 0; next }
    fence == "" && /^### / {
      block = (section && index($0, "### " id " — ") == 1)
      if (block) { seen++; keep = 1; field = ""; print }
      next
    }
    !block { next }
    fence == "" && match($0, /^- (Question|Options|Recommandation|Faits|Contre-avis|Choix|Réponse au contre-avis) *:/) {
      field = substr($0, 3, RLENGTH - 3); sub(/ +$/, "", field)
      keep = (field ~ /^(Question|Options|Recommandation|Faits)$/)
      if (substr($0, RLENGTH + 1) ~ /[[:alnum:]]/) filled[field] = 1
      if (keep) print
      next
    }
    !/[^ \t]/ && field == "" { next }
    field == "" || (fence == "" && /^[-*+] /) { if (stray == "") stray = $0; next }
    { if (/[[:alnum:]]/) filled[field] = 1; if (keep) print }
    END {
      if (!seen) { print "décision " id " introuvable sous « ## Décisions structurantes »" > "/dev/stderr"; exit 1 }
      if (seen > 1) { print "décision " id " désignée " seen " fois" > "/dev/stderr"; exit 1 }
      if (stray != "") { print "décision " id " : ligne hors format « " stray " » (décaler les sous-puces)" > "/dev/stderr"; exit 1 }
      n = split("Question Options Recommandation Faits", want, " ")
      for (i = 1; i <= n; i++) if (!(want[i] in filled)) {
        print "décision " id " : rubrique « " want[i] " » absente ou vide" > "/dev/stderr"; exit 1
      }
    }
  ' "$1"
}

# decision_fingerprint <proposition> — `sha256:<hex>` du texte rendu par
# decision_proposal, toute suite d'espaces et de sauts de ligne comptant pour une
# espace. Code 1 si aucun outil de hachage n'est disponible.
decision_fingerprint() {
  local tmp hash
  tmp="$(mktemp "${TMPDIR:-/tmp}/aic-decision.XXXXXX")" || return 1
  printf '%s' "$1" | LC_ALL=C tr -s ' \t\r\n' ' ' > "$tmp"
  hash="$(_file_sha256 "$tmp")"
  rm -f "$tmp"
  [[ -n "$hash" ]] && printf 'sha256:%s\n' "$hash"
}

# decision_review_complete <fichier> — vrai si un contre-avis porte ses trois
# rubriques, chacune avec au moins un mot. Verdict, sous-titre, balise de code,
# commentaire HTML d'une ligne et signes seuls (`---`, `…`) ne comptent pas.
decision_review_complete() {
  LC_ALL=C awk '
    { sub(/\r$/, ""); sub(/[ \t]+$/, "") }
    /^## / { title = substr($0, 4); next }
    /^[*_ \t]*VERDICT[ \t]*:/ || /^ *(#|```|~~~|<!--.*-->$)/ { next }
    /[[:alnum:]]/ { filled[title] = 1 }
    END { exit !(("Objection" in filled) && ("Coût si la décision est fausse" in filled) \
      && ("Meilleur argument contre la recommandation" in filled)) }
  ' "$1"
}

# review_registry_file — emplacement du registre des relectures, où adverse-review.sh ajoute
# une ligne par preuve de delta déposée (core/aic-shell-review-evidence-deposit). Seul endroit
# qui en décide : AI_CONTEXT_REVIEW_REGISTRY s'il est posé (tests, poste particulier), sinon
# `$XDG_STATE_HOME/ai-context/relectures.registre` si XDG_STATE_HOME est absolu, sinon
# `$HOME/.local/state/ai-context/relectures.registre`. Hors du dépôt : commun aux copies de
# travail du poste, sous Git comme sous TFVC, jamais versionné. Code 1 sans dossier utilisateur.
review_registry_file() {
  local base
  if [[ -n "${AI_CONTEXT_REVIEW_REGISTRY:-}" ]]; then
    printf '%s\n' "$AI_CONTEXT_REVIEW_REGISTRY"
    return 0
  fi
  base="${XDG_STATE_HOME:-}"
  if [[ "$base" != /* ]]; then
    [[ -n "${HOME:-}" ]] || return 1
    base="$HOME/.local/state"
  fi
  printf '%s/ai-context/relectures.registre\n' "${base%/}"
}

# review_evidence_decisive_fingerprint <preuve> — `sha256:<hex>` des lignes d'une preuve de
# relecture qui décident pour check-review-evidence.sh : la ligne `---` d'ouverture, chaque
# ligne de l'en-tête, la ligne `---` de fermeture, puis chaque ligne du corps qui commence par
# `VERDICT` suivi de `:` (casse et espaces tolérés, `*`, `_`, `>` ou blancs devant : le motif de
# body_verdicts). Chaque ligne perd son retour chariot et ses blancs de fin. Le reste du corps,
# le nom et l'emplacement du fichier n'y entrent pas : retirer un chemin d'une phrase ou
# renommer la preuve ne la change pas ; retoucher un champ d'en-tête ou une ligne `VERDICT:`
# la change. Code 1 si le fichier ne commence pas par `---`, si l'en-tête n'est pas fermé ou
# si aucun outil de hachage n'est disponible.
review_evidence_decisive_fingerprint() {
  local tmp hash
  tmp="$(mktemp "${TMPDIR:-/tmp}/aic-preuve.XXXXXX")" || return 1
  if ! LC_ALL=C awk '
      { sub(/[ \t\r]+$/, "") }
      NR == 1 { if ($0 != "---") exit 1; print; next }
      !closed && $0 == "---" { closed = 1; print; next }
      !closed { print; next }
      /^[*>_[:space:]]*[Vv][Ee][Rr][Dd][Ii][Cc][Tt][[:space:]]*:/ { print }
      END { if (!closed) exit 1 }
    ' "$1" > "$tmp" 2>/dev/null; then
    rm -f "$tmp"
    return 1
  fi
  hash="$(_file_sha256 "$tmp")"
  rm -f "$tmp"
  [[ -n "$hash" ]] || return 1
  printf 'sha256:%s\n' "$hash"
}

# feature_docs_on_disk — énumère fiches et worklogs depuis le disque (jamais
# via git). Un chemin relatif par ligne, trié.
feature_docs_on_disk() {
  [[ -d "$AI_CONTEXT_FEATURES_DIR" ]] || return 0
  find "$AI_CONTEXT_FEATURES_DIR" -type f -name '*.md' 2>/dev/null \
    | sed 's|^\./||' | LC_ALL=C sort
}

# docs_changed_since_baseline — émet les docs feature dont le contenu diffère de
# `.ai/.docs-baseline.json` (ou qui en sont absentes : doc créée depuis le
# dernier commit). Baseline absente => aucune sortie : le gate reste mordant
# plutôt que muet, et le remède est affiché par l'appelant.
docs_changed_since_baseline() {
  local baseline="${1:-$AI_CONTEXT_DOCS_BASELINE_FILE}"
  [[ -f "$baseline" ]] || return 0
  command -v jq >/dev/null 2>&1 || return 0
  local path recorded actual
  local -a paths=()
  # Lire d'abord, écrire ensuite (voir _vcs_git_status_paths dans _vcs.sh) : la boucle
  # qui écrit n'a plus d'enfant en cours ; autant de processus qu'avant.
  while IFS= read -r path; do
    paths+=("$path")
  done < <(feature_docs_on_disk)
  for path in ${paths[@]+"${paths[@]}"}; do
    [[ -z "$path" ]] && continue
    recorded="$(jq -r --arg p "$path" '.[$p] // ""' "$baseline" 2>/dev/null || true)"
    if [[ -z "$recorded" ]]; then
      printf '%s\n' "$path"
      continue
    fi
    actual="$(_file_sha256 "$path")"
    [[ "$actual" == "$recorded" ]] || printf '%s\n' "$path"
  done
}

# docs_added_since_baseline — émet les docs feature absentes de la baseline :
# docs créées depuis le dernier commit (sous-ensemble de docs_changed_since_baseline).
# Baseline absente => aucune sortie, comme docs_changed_since_baseline.
docs_added_since_baseline() {
  local baseline="${1:-$AI_CONTEXT_DOCS_BASELINE_FILE}"
  [[ -f "$baseline" ]] || return 0
  command -v jq >/dev/null 2>&1 || return 0
  local path recorded docs
  # Liste lue seule (l'échec de la lecture n'est pas masqué par une substitution
  # de processus) ; une baseline illisible fait échouer la fonction (code 1) :
  # jamais « tous les documents sont nouveaux ».
  docs="$(feature_docs_on_disk)" || return 1
  while IFS= read -r path; do
    [[ -z "$path" ]] && continue
    recorded="$(jq -r --arg p "$path" '.[$p] // ""' "$baseline" 2>/dev/null)" || return 1
    [[ -n "$recorded" ]] || printf '%s\n' "$path"
  done <<<"$docs"
}

# docs_baseline_missing_hint — message de remède commun aux gates.
docs_baseline_missing_hint() {
  echo "  ⚠️  mode « fiches hors VCS » actif mais baseline absente ($AI_CONTEXT_DOCS_BASELINE_FILE)." >&2
  echo "     Remède : bash .ai/scripts/docs-baseline.sh --write (puis git config core.hooksPath .githooks)." >&2
}

# _dev_unattended_label — état de l'option de chantier autonome
# (workflow/aic-dev-chantier-autonome). La variable est lue seule, dans
# l'environnement : ni read_config ni project_config_scalar, qui consultent
# aussi les fichiers de configuration du dépôt. Seule la valeur exacte 1
# allume l'option ; aucun fichier ne peut l'allumer. Seul endroit qui lit la
# variable : aic.sh, dev-batch.sh et check-review-evidence.sh passent par ici
# (lot 5 de la fiche).
_dev_unattended_label() {
  if [[ -z "${AI_CONTEXT_DEV_UNATTENDED+x}" ]]; then
    printf 'éteinte (variable absente, défaut)'
  elif [[ "$AI_CONTEXT_DEV_UNATTENDED" == "1" ]]; then
    printf "allumée (variable AI_CONTEXT_DEV_UNATTENDED=1) ; arrêts levés : la planification d'un chantier (aic.sh dev plan) crée sa branche de suivi et sa PR en brouillon sans accord ; la ronde unique de correction devient une boucle sans plafond (aic.sh dev round), et un lot qui ne progresse plus part en PR en brouillon « non abouti » ; les cas D, le go et les passages de relais suivent le classement des situations d'arrêt (dev-chantier.md : choix inscrit, lot complémentaire, relance, ou blocage) ; en fin de chantier, aic.sh dev finish dépose le compte rendu sur la branche de suivi et sort sa PR du brouillon"
  else
    printf "éteinte (valeur « %s » ignorée : seule la valeur 1 allume l'option)" "$AI_CONTEXT_DEV_UNATTENDED"
  fi
}

# dev_unattended_on — vrai si l'option de chantier autonome est allumée.
dev_unattended_on() { [[ "$(_dev_unattended_label)" == allumée* ]]; }

# ─── Contenu hors documentation (tests rapides et essai réel) ───
# content_tree : arbre Git du contenu courant, fichiers non suivis compris, par une copie de l'index.
content_tree() (
  index="$(mktemp "${TMPDIR:-/tmp}/aic-content-tree.XXXXXX")" || exit 1
  trap 'rm -f "$index"' EXIT
  real="$(git rev-parse --git-path index)"
  if [[ -f "$real" ]]; then cp -p "$real" "$index" || exit 1; else rm -f "$index"; fi
  export GIT_INDEX_FILE="$index"
  git add -A -- . >/dev/null 2>&1 && git write-tree 2>/dev/null
)

# content_key <arbre> [sans-tests] : empreinte de l'arbre sans la documentation, ni les dossiers de tests si demandé.
content_key() {
  local listing
  listing="$(git -c core.quotepath=off ls-tree -r "$1" 2>/dev/null)" || return 1
  awk -F '\t' -v docs="${AI_CONTEXT_DOCS_ROOT#./}/" -v filtre="${2:-}" \
    'index($2, docs) != 1 && $2 !~ /\.md$/ && !(filtre == "sans-tests" && $2 ~ /(^|\/)(tests?|__tests__|specs?)\//)' <<< "$listing" | git hash-object --stdin
}

# content_base_key [sans-tests] : empreinte du point de départ de la branche ; vide si aucun n'existe.
content_base_key() {
  local candidate base
  for candidate in "$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" origin/main origin/master main master HEAD; do
    [[ -n "$candidate" ]] || continue
    base="$(git merge-base "$candidate" HEAD 2>/dev/null)" && { content_key "$base" "${1:-}"; return; }
  done
}
