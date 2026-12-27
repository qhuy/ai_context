#!/bin/bash
# _vcs.sh — Abstraction source-control minimale pour ai_context.
#
# Providers supportes :
#   - git  : comportement historique, staging area distincte.
#   - tfvc : pending changes TFVC/TFS via `tf status` (pas de staging area).
#   - none : fallback read-only quand aucun VCS n'est detecte.

# Chargé par _lib.sh : son dossier est déjà calculé, sans sous-processus (sous
# Git Bash, chaque processus peut coûter plusieurs secondes).
if [[ -n "${_ai_context_lib_dir:-}" && "${BASH_SOURCE[0]}" == "$_ai_context_lib_dir/_vcs.sh" ]]; then
  _vcs_script_dir="$_ai_context_lib_dir"
else
  _vcs_script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
_vcs_provider_cache_key=""
_vcs_provider_cache_value=""
_vcs_root_cache_key=""
_vcs_root_cache_value=""

_vcs_config_provider_from_file() {
  local config_file="$1"
  [[ -f "$config_file" ]] || return 1

  awk '
    function clean(v) {
      sub(/[[:space:]]+#.*/, "", v)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
      gsub(/^["'\''"]|["'\''"]$/, "", v)
      return v
    }
    /^vcs_provider:[[:space:]]*/ {
      v=$0
      sub(/^vcs_provider:[[:space:]]*/, "", v)
      v=clean(v)
      if (length(v) > 0) { print v; exit }
    }
    /^vcs:[[:space:]]*$/ { in_vcs=1; next }
    in_vcs && /^[^[:space:]]/ { in_vcs=0 }
    in_vcs && /^[[:space:]]*provider:[[:space:]]*/ {
      v=$0
      sub(/^[[:space:]]*provider:[[:space:]]*/, "", v)
      v=clean(v)
      if (length(v) > 0) { print v; exit }
    }
  ' "$config_file"
}

_vcs_config_file() {
  local root="${AI_CONTEXT_REPO_ROOT:-}"
  if [[ -z "$root" ]]; then
    root="$(_vcs_find_ai_root "$PWD" 2>/dev/null || true)"
  fi
  if [[ -z "$root" ]]; then
    root="$(cd "$_vcs_script_dir/../.." && pwd)"
  fi

  local project_config="$root/.ai/project/config.yml"
  local base_config="$root/.ai/config.yml"
  local provider

  # L'overlay projet est prioritaire seulement s'il définit réellement le
  # provider. Un overlay limité à `coverage:` ne doit pas masquer la config
  # runtime globale.
  if [[ -f "$project_config" ]]; then
    provider="$(_vcs_config_provider_from_file "$project_config" 2>/dev/null || true)"
    if [[ -n "$provider" ]]; then
      printf '%s\n' "$project_config"
      return 0
    fi
  fi

  [[ -f "$base_config" ]] || return 1
  printf '%s\n' "$base_config"
}

_vcs_config_provider() {
  if [[ -n "${AI_CONTEXT_VCS_PROVIDER:-}" ]]; then
    printf '%s\n' "$AI_CONTEXT_VCS_PROVIDER"
    return 0
  fi

  local config_file
  config_file="$(_vcs_config_file 2>/dev/null || true)"
  [[ -n "$config_file" && -f "$config_file" ]] || return 1
  _vcs_config_provider_from_file "$config_file"
}

# Sous Windows, un hook lancé par git reçoit un PWD de la forme `C:/depot` : la remontée finit
# à `C:`, jamais à `/`. Elle s'arrête donc dès qu'il ne reste plus de dossier parent à retirer.
_vcs_find_ai_root() {
  local dir="${1:-$PWD}" parent
  while [[ "$dir" != "/" && -n "$dir" ]]; do
    if [[ -f "$dir/.ai/index.md" ]]; then
      printf '%s\n' "$dir"
      return 0
    fi
    parent="${dir%/*}"
    [[ "$parent" != "$dir" ]] || break
    dir="$parent"
  done
  return 1
}

_vcs_tf_cmd() {
  command -v tf 2>/dev/null || command -v tf.exe 2>/dev/null || true
}

# Fonctions de chemin sans sous-processus : la lecture de `tf status` les appelle pour chaque
# ligne, et quatre programmes par ligne prenaient 26 s pour 788 changements sur un Mac, bien plus
# sous Git Bash. Les variantes `_to` rendent leur résultat dans la variable nommée en premier
# argument ; leurs variables locales portent un préfixe propre, à ne pas donner à cette variable.
_vcs_normalize_path_to() {
  local _vnp_path="$2" _vnp_unc="" _vnp_sl="/" _vnp_bs='\'
  _vnp_path="${_vnp_path//$'\r'/}"
  # Backslashes -> slashes (chemins Windows/TFVC), puis collapse des slashes répétés. Motif et
  # remplacement passent par des variables : la forme `${path//\/\//\/}` insère un backslash
  # littéral au lieu de collapser (vérifié empiriquement — `/a/b//c` devenait `/a/b\/c`), ce qui
  # rendait le gate de fraîcheur TFVC PASSANT au lieu de bloquant (fail-open).
  _vnp_path="${_vnp_path//"$_vnp_bs"/$_vnp_sl}"
  # Chemin réseau Windows (UNC, `\\Serveur\Partage\…`) : conserver le double
  # séparateur initial, puis réduire les séparateurs répétés du reste.
  case "$_vnp_path" in
    //[!/]*) _vnp_unc="//"; _vnp_path="${_vnp_path#//}" ;;
  esac
  while [[ "$_vnp_path" == *//* ]]; do
    _vnp_path="${_vnp_path//"$_vnp_sl$_vnp_sl"/$_vnp_sl}"
  done
  _vnp_path="$_vnp_unc$_vnp_path"
  printf -v "$1" '%s' "${_vnp_path#./}"
}

_vcs_normalize_path() {
  local _vn_out
  _vcs_normalize_path_to _vn_out "$1"
  printf '%s\n' "$_vn_out"
}

_vcs_trim_to() {
  local _vt_value="$2"
  _vt_value="${_vt_value#"${_vt_value%%[![:space:]]*}"}"
  _vt_value="${_vt_value%"${_vt_value##*[![:space:]]}"}"
  printf -v "$1" '%s' "$_vt_value"
}

# _vcs_has_prefix <chemin> <préfixe> <libre|exacte> — préfixe littéral, casse ignorée (`libre`) ou
# non. L'état de nocasematch de l'appelant est rétabli.
_vcs_has_prefix() {
  local _vhp_saved="-u" _vhp_rc=1
  shopt -q nocasematch && _vhp_saved="-s"
  if [[ "$3" == "libre" ]]; then shopt -s nocasematch; else shopt -u nocasematch; fi
  [[ "$1" == "$2"* ]] && _vhp_rc=0
  shopt "$_vhp_saved" nocasematch
  return "$_vhp_rc"
}

_vcs_relativize_path_to() {
  local _vrp_root _vrp_path _vrp_prefix _vrp_case=exacte
  _vcs_normalize_path_to _vrp_root "$2"
  _vcs_normalize_path_to _vrp_path "$3"
  # Git Bash et Cygwin écrivent la racine `/c/Work/Repo` ou `/cygdrive/c/Work/Repo`, tf.exe
  # `C:\Work\Repo\…` : sans cette conversion, aucun changement en attente n'était vu sous Windows.
  case "$_vrp_root|$_vrp_path" in
    /cygdrive/[A-Za-z]/*\|[A-Za-z]:/*|/cygdrive/[A-Za-z]\|[A-Za-z]:/*) _vrp_root="${_vrp_root#/cygdrive}" ;;
  esac
  case "$_vrp_root|$_vrp_path" in
    /[A-Za-z]/*\|[A-Za-z]:/*|/[A-Za-z]\|[A-Za-z]:/*) _vrp_root="${_vrp_root:1:1}:${_vrp_root:2}" ;;
  esac
  # Préfixe de comparaison terminé par un seul séparateur, que la racine soit
  # saisie avec ou sans séparateur final (`C:\Work\Repo\`, `/a/b/`) ou soit la
  # racine d'un lecteur (`C:\`) ou du système (`/`).
  _vrp_prefix="${_vrp_root%/}/"

  # Les chemins Windows sont insensibles à la casse. nocasematch suit la locale
  # active, y compris pour Unicode sous une locale UTF-8, sans modifier le
  # suffixe rendu par TFVC. Le slash ajouté protège Repo de Repo2.
  # Lecteur (`C:/…`) ou chemin réseau (`//serveur/…`) : comparaison Windows.
  # Ailleurs : sensible à la casse, même si l'appelant a activé nocasematch.
  case "$_vrp_root|$_vrp_path" in
    [A-Za-z]:/*\|[A-Za-z]:/*|[A-Za-z]:\|[A-Za-z]:/*|//*\|//*) _vrp_case=libre ;;
  esac
  if _vcs_has_prefix "$_vrp_path" "$_vrp_prefix" "$_vrp_case"; then
    _vrp_path="${_vrp_path:${#_vrp_prefix}}"
  else
    _vrp_path="${_vrp_path#./}"
  fi
  printf -v "$1" '%s' "$_vrp_path"
}

_vcs_relativize_path() {
  local _vr_out
  _vcs_relativize_path_to _vr_out "$1" "$2"
  printf '%s\n' "$_vr_out"
}

# module_installed <nom> [racine] — vrai sauf si `.ai/modules.tsv` déclare le module
# « absent » (core/noyau-et-modules). Fichier ou ligne manquants : vrai, le contrôle reste
# exigé. Le fichier d'un module supprimé à la main ne le désactive donc pas.
# Placée ici parce que aic.sh charge ce fichier sans charger _lib.sh.
module_installed() {
  local kind name state rest
  while IFS=$'\t' read -r kind name state rest || [[ -n "$kind" ]]; do
    [[ "$kind" != module || "$name" != "$1" ]] || { [[ "${state%$'\r'}" != absent ]]; return; }
  done 2>/dev/null < "${2:-.}/.ai/modules.tsv"
  return 0
}

vcs_provider() {
  local cache_key="${AI_CONTEXT_VCS_PROVIDER:-}|${AI_CONTEXT_REPO_ROOT:-}|$PWD"
  if [[ "$cache_key" == "$_vcs_provider_cache_key" && -n "$_vcs_provider_cache_value" ]]; then
    printf '%s\n' "$_vcs_provider_cache_value"
    return 0
  fi

  local configured
  local resolved
  configured="$(_vcs_config_provider 2>/dev/null || true)"
  configured="${configured:-auto}"

  case "$configured" in
    auto|"")
      if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        resolved="git"
      elif [[ -n "$(_vcs_tf_cmd)" ]]; then
        resolved="tfvc"
      else
        resolved="none"
      fi
      ;;
    git|tfvc|none) resolved="$configured" ;;
    *)
      resolved="none"
      ;;
  esac
  _vcs_provider_cache_key="$cache_key"
  _vcs_provider_cache_value="$resolved"
  printf '%s\n' "$resolved"
}

vcs_root() {
  local provider
  provider="$(vcs_provider)"
  local cache_key="$provider|${AI_CONTEXT_REPO_ROOT:-}|$PWD"
  if [[ "$cache_key" == "$_vcs_root_cache_key" && -n "$_vcs_root_cache_value" ]]; then
    printf '%s\n' "$_vcs_root_cache_value"
    return 0
  fi
  local resolved
  case "$provider" in
    git)
      resolved="$(git rev-parse --show-toplevel 2>/dev/null || _vcs_find_ai_root "$PWD" || pwd)"
      ;;
    tfvc|none|*)
      if [[ -n "${AI_CONTEXT_REPO_ROOT:-}" ]]; then
        resolved="$AI_CONTEXT_REPO_ROOT"
      else
        resolved="$(_vcs_find_ai_root "$PWD" || printf '%s\n' "$(cd "$_vcs_script_dir/../.." && pwd)")"
      fi
      ;;
  esac
  _vcs_root_cache_key="$cache_key"
  _vcs_root_cache_value="$resolved"
  printf '%s\n' "$resolved"
}

vcs_has_staging_area() {
  [[ "$(vcs_provider)" == "git" ]]
}

vcs_staged_label() {
  if vcs_has_staging_area; then
    printf '%s\n' "staged"
  else
    printf '%s\n' "pending"
  fi
}

vcs_changes_label() {
  case "$(vcs_provider)" in
    tfvc) printf '%s\n' "pending changes" ;;
    git) printf '%s\n' "working tree" ;;
    *) printf '%s\n' "local changes" ;;
  esac
}

_vcs_git_status_paths() {
  local field status path consume_old=0
  local -a paths=()
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube
  # pendant que son propre processus enfant (ici git) se termine perd son écriture
  # (« Interrupted system call ») et le chemin disparaît. L'écriture vers sort part
  # d'un processus qui n'a pas d'enfant ; autant de processus qu'avant.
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

_vcs_tf_status_output() {
  local tf_cmd status_tmp
  # Relevé déjà obtenu par check-delivery-barrier.sh pour tous ses contrôles.
  if [[ -n "${AI_CONTEXT_TFVC_STATUS_FILE:-}" ]]; then
    cat "$AI_CONTEXT_TFVC_STATUS_FILE"
    return
  fi
  tf_cmd="$(_vcs_tf_cmd)"
  if [[ -z "$tf_cmd" ]]; then
    echo "❌ TFVC : client tf/tf.exe introuvable dans le PATH." >&2
    echo '   Ajouter le répertoire du wrapper au PATH du hook/CI (ex. export PATH="$HOME/.local/bin:$PATH").' >&2
    return 1
  fi

  status_tmp="$(mktemp "${TMPDIR:-/tmp}/ai-context-tfvc-status.XXXXXX")" || {
    echo "❌ TFVC : impossible de créer le fichier temporaire pour tf status." >&2
    return 1
  }

  # Options à tiret d'abord. Git Bash et MSYS2 réécrivent `/recursive` en chemin Windows
  # (`C:/Program Files/Git/recursive`) : `tf` peut alors répondre « aucun changement » sans erreur,
  # et les contrôles passent à tort. Les deux variables coupent cette réécriture pour les formes à
  # barre oblique, gardées pour un client qui refuserait le tiret.
  # Format détaillé seulement : le format bref ne donne aucun chemin lisible par la boucle
  # ci-dessous. Y retomber changeait un échec de `tf` en liste vide, donc en contrôles acceptés.
  if "$tf_cmd" status -recursive -format:detailed >"$status_tmp" 2>/dev/null \
    || MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' "$tf_cmd" status /recursive /format:detailed >"$status_tmp" 2>/dev/null; then
    cat "$status_tmp"
    rm -f "$status_tmp"
    return 0
  fi

  rm -f "$status_tmp"
  echo "❌ TFVC : échec de tf status avec le client '$tf_cmd'." >&2
  echo "   Vérifier le workspace, l'authentification TFS et la disponibilité du serveur." >&2
  return 1
}

# Extraction des pending changes depuis `tf status /format:detailed`.
#
# Décision STRUCTURELLE et non lexicale : on n'exige plus un libellé anglais
# (`Local item:`…). Le client TEE est traduit selon la locale — un client FR
# émet des libellés français, et matcher l'anglais renverrait alors ZÉRO chemin,
# donc un gate de fraîcheur qui ne bloque jamais (fail-open silencieux).
# Règle retenue, indépendante de la langue : une ligne compte si la valeur après
# le premier `:` est un chemin absolu local QUI SE RELATIVISE sous la racine du
# workspace. Cela exclut mécaniquement les chemins serveur (`$/Projet/...`), les
# valeurs non-chemin (`Change: edit`, `Verrou : aucun`) et tout ce qui est hors
# workspace, sans avoir à énumérer les locales.
_vcs_tfvc_pending_paths() {
  local root status_output line value value_norm rel
  root="$(vcs_root)"
  if ! status_output="$(_vcs_tf_status_output)"; then
    return 1
  fi

  while IFS= read -r line; do
    line="${line%$'\r'}"
    case "$line" in
      *:*) ;;
      *) continue ;;
    esac

    value="${line#*:}"
    _vcs_trim_to value "$value"
    [[ -z "$value" || "$value" == "<null>" || "$value" == "(null)" ]] && continue

    # Team Explorer Everywhere peut préfixer le chemin local avec la machine :
    # `[MacBook-Pro-de-Huy] /workspace/fichier` ou `[BUILD-01] C:\...`.
    case "$value" in
      \[*\]\ *) value="${value#*] }" ;;
    esac

    # Chemin serveur TFVC : jamais un chemin local.
    case "$value" in
      '$/'*) continue ;;
    esac

    # La valeur doit ressembler à un chemin absolu local (Unix ou lettre de lecteur
    # Windows). `Change: edit` ou `État : modifié` sont écartés ici.
    _vcs_normalize_path_to value_norm "$value"
    case "$value_norm" in
      /*) ;;
      [A-Za-z]:/*) ;;
      *) continue ;;
    esac

    # N'accepter que ce qui est réellement SOUS la racine : hors workspace,
    # _vcs_relativize_path_to rend le chemin inchangé (donc encore absolu).
    _vcs_relativize_path_to rel "$root" "$value"
    [[ -z "$rel" ]] && continue
    case "$rel" in
      /*|[A-Za-z]:/*) continue ;;
      # Journal de la barrière : `tf status` liste aussi les fichiers non ajoutés ; le compter
      # périmerait la relecture à chaque ligne écrite.
      .ai/.barriere.journal) continue ;;
    esac
    printf '%s\n' "$rel"
  done <<< "$status_output" | sort -u
}

vcs_pending_paths() {
  case "$(vcs_provider)" in
    git) _vcs_git_status_paths ;;
    tfvc) _vcs_tfvc_pending_paths ;;
    none|*) return 0 ;;
  esac
}

vcs_staged_paths() {
  case "$(vcs_provider)" in
    git) git diff --cached --name-only --no-renames 2>/dev/null || true ;;
    tfvc) vcs_pending_paths ;;
    none|*) return 0 ;;
  esac
}

vcs_diff_paths() {
  local base_ref="${1:-HEAD~1}"
  local head_ref="${2:-HEAD}"
  case "$(vcs_provider)" in
    git)
      git diff --name-only "$base_ref...$head_ref" 2>/dev/null \
        || git diff --name-only "$base_ref" "$head_ref" 2>/dev/null \
        || true
      ;;
    tfvc|none|*) return 0 ;;
  esac
}

vcs_ref_exists() {
  local ref="$1"
  case "$(vcs_provider)" in
    git) git rev-parse --verify "$ref" >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

vcs_path_ts() {
  local path="$1"
  case "$(vcs_provider)" in
    git) git log -1 --format=%ct -- "$path" 2>/dev/null | sed -n 1p ;;
    *) echo 0 ;;
  esac
}

vcs_paths_latest_ts() {
  case "$(vcs_provider)" in
    git) git log -1 --format=%ct -- "$@" 2>/dev/null | sed -n 1p ;;
    *) echo 0 ;;
  esac
}
