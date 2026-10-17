#!/bin/bash
# delta-fingerprint.sh — Empreinte déterministe d'un delta (périmètre de revue).
#
# Sert de clé entre une revue et le changement qu'elle a relu : une preuve de
# revue ne vaut que pour l'empreinte exacte qu'elle porte (voir
# check-review-evidence.sh, adverse-review.sh).
#
# Usage :
#   bash .ai/scripts/delta-fingerprint.sh [--staged | --base=<ref> --head=<ref>] [--list] [--include-review-artifacts]
#
# Sans option : delta non commité (index + worktree + fichiers non suivis).
# --staged    : la zone indexée (TFVC : pending changes).
# --base/--head : changements entre deux références (git uniquement).
# --list      : au lieu de l'empreinte, une ligne par fichier du périmètre,
#               `<ajoutées><TAB><supprimées><TAB><chemin>` (`?` quand le compte est
#               illisible : fichier binaire, TFVC). Même lecture, mêmes exclusions,
#               mêmes erreurs : c'est la lecture de delta de review-level.sh.
# --include-review-artifacts : inclut les preuves de revue et les worklogs suivis
#               ou non ignorés par Git, ou déclarés pending par TFVC. Mode interne
#               pour la clé de non-régression ; sans cette option, le périmètre de
#               revue et ses exclusions restent inchangés.
#
# Sortie : une ligne sur stdout (avec --list : une ligne par fichier).
#   sha256:<hex>              empreinte du delta
#   DELTA: empty              rien à relire (code 0)
#   DELTA: error reason=<…>   empreinte impossible : ref inexistante, git ou
#                             `tf status` en échec, provider sans périmètre (code 1)
# Une erreur n'est JAMAIS rendue comme un delta vide.
# Codes : 0 empreinte ou delta vide ; 1 erreur ; 2 erreur d'usage.
#
# L'empreinte couvre la liste triée des chemins et le diff binaire (git) ou le
# hash de chaque fichier (TFVC). Par défaut, deux familles de fichiers sont
# exclues, à profondeur exacte : les preuves de revue
# `<docs_root>/features/<scope>/<id>/review/<nom>.md` (les déposer ne doit pas
# périmer la revue qu'elles attestent) et les worklogs
# `<docs_root>/features/**/*.worklog.md` (journaux append-only, sans effet de
# comportement). `--include-review-artifacts` les réintègre toutes deux. Tout
# autre fichier, même sous `review/`, compte dans les deux modes.
# Lecture seule sur le dépôt : le non commité passe par un index temporaire, sans
# hooks git.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

err() {
  echo "DELTA: error reason=$1"
  [[ -z "${2:-}" ]] || echo "delta-fingerprint.sh : $2" >&2
  exit 1
}

mode="uncommitted"
base=""
head_ref=""
list=0
include_review_artifacts=0
for arg in "$@"; do
  case "$arg" in
    --staged)  mode="staged" ;;
    --list)    list=1 ;;
    --include-review-artifacts) include_review_artifacts=1 ;;
    --base=*)  base="${arg#*=}"; mode="range" ;;
    --head=*)  head_ref="${arg#*=}"; mode="range" ;;
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
    *) echo "delta-fingerprint.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
if [[ "$mode" == "range" ]]; then
  [[ -n "$base" && -n "$head_ref" ]] || { echo "delta-fingerprint.sh : --base et --head vont ensemble." >&2; exit 2; }
fi

provider="$(vcs_provider)"
case "$provider" in
  git)  git rev-parse --git-dir >/dev/null 2>&1 || err "depot-git-absent" "aucun dépôt git." ;;
  tfvc) ;;
  *)    err "provider-sans-perimetre" "provider '$provider' sans périmètre exploitable." ;;
esac
if [[ "$mode" == "range" && "$provider" != "git" ]]; then
  echo "delta-fingerprint.sh : --base/--head n'existe qu'avec git." >&2
  exit 2
fi

features_dir="$AI_CONTEXT_FEATURES_DIR"

# Preuve de revue : <features>/<scope>/<id>/review/<nom>.md, profondeur exacte.
is_evidence_path() {
  local rest a b c d extra
  case "$1" in "$features_dir"/*) rest="${1#"$features_dir"/}" ;; *) return 1 ;; esac
  IFS=/ read -r a b c d extra <<< "$rest"
  [[ -n "$a" && -n "$b" && "$c" == "review" && "$d" == *.md && -z "$extra" ]]
}
# Worklog : <features>/**/*.worklog.md.
is_worklog_path() {
  case "$1" in "$features_dir"/*.worklog.md) return 0 ;; *) return 1 ;; esac
}
is_excluded_path() {
  [[ "$include_review_artifacts" -eq 0 ]] || return 1
  is_evidence_path "$1" || is_worklog_path "$1"
}

# Mêmes exclusions côté git (`glob` : `*` ne traverse pas les niveaux).
ex_evidence=":(exclude,glob)$features_dir/*/*/review/*.md"
ex_worklog=":(exclude,glob)$features_dir/**/*.worklog.md"
# Variante pour `git add` : mêmes fichiers exclus, premier caractère du dossier
# en classe (`[.]docs/...`). Quand tout `<docs_root>/` est ignoré (mode « fiches
# hors VCS »), un motif d'exclusion au préfixe littéral ignoré fait sortir
# `git add` en erreur (« paths are ignored ») ; sans préfixe littéral, non.
# Seulement pour un chemin canonique : relatif, sans `:`, sans segment vide, `.` ou `..`,
# premier caractère dans une liste explicite (pas d'intervalle : il suivrait la
# collation de la locale). Toute autre écriture garde le motif du diff, octet pour
# octet (un `docs_root` non canonique et ignoré reste en `git-add-en-echec`).
add_ex_evidence="$ex_evidence"
add_ex_worklog="$ex_worklog"
case "/$features_dir/" in
  //*|*//*|*/./*|*/../*|*:*) ;;
  *)
    case "${features_dir:0:1}" in
      [abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-])
        add_dir="[${features_dir:0:1}]${features_dir:1}"
        add_ex_evidence=":(exclude,glob)$add_dir/*/*/review/*.md"
        add_ex_worklog=":(exclude,glob)$add_dir/**/*.worklog.md"
        ;;
    esac
    ;;
esac

diff_pathspec=(.)
add_pathspec=(.)
if [[ "$include_review_artifacts" -eq 0 ]]; then
  diff_pathspec+=("$ex_evidence" "$ex_worklog")
  add_pathspec+=("$add_ex_evidence" "$add_ex_worklog")
fi

# Git : chemins et contenu viennent du même diff, avec des options figées
# (l'abréviation des index, les préfixes et les renommages dépendent de la
# config locale et de la taille du dépôt, pas du delta). Le mode n'entre pas
# dans l'empreinte : un delta relu non commité puis stagé en entier garde la
# même empreinte. Le non commité passe par un index temporaire (copie de
# l'index réel + `git add -A`, fichiers non suivis compris) : l'index du dépôt
# n'est jamais touché. TFVC : pending changes, hash de chaque fichier.
tmp="$(mktemp "${TMPDIR:-/tmp}/delta-fingerprint.XXXXXX")" || err "tmp-indisponible" "mktemp a échoué."
tmp_index="$tmp.index"
trap 'rm -f "$tmp" "$tmp_index"' EXIT

# Rend le code de git : un échec n'est jamais un diff vide.
gd() { git -c core.quotepath=off diff --full-index --no-color --no-ext-diff --no-textconv --no-renames --src-prefix=a/ --dst-prefix=b/ "$@" 2>/dev/null; }

if [[ "$provider" == "git" ]]; then
  case "$mode" in
    uncommitted)
      git_index="$(git rev-parse --git-path index 2>/dev/null)" || err "git-en-echec" "git rev-parse --git-path index a échoué."
      # `cp -p` : l'horodatage d'origine garde intacte la détection des entrées
      # « racy » de git.
      if [[ -f "$git_index" ]]; then cp -p "$git_index" "$tmp_index" || err "index-illisible" "copie de l'index impossible."; fi
      export GIT_INDEX_FILE="$tmp_index"
      # Sans hooks : `git add` déclenche post-index-change, qui ne doit pas
      # s'exécuter pour un contrôle en lecture seule.
      git -c core.hooksPath=/dev/null add -A -- "${add_pathspec[@]}" >/dev/null 2>&1 \
        || err "git-add-en-echec" "git add -A sur l'index temporaire a échoué."
      set -- --cached
      ;;
    staged) set -- --cached ;;
    range)
      git rev-parse --verify -q "$base^{commit}" >/dev/null 2>&1 || err "ref-introuvable" "référence '$base' introuvable."
      git rev-parse --verify -q "$head_ref^{commit}" >/dev/null 2>&1 || err "ref-introuvable" "référence '$head_ref' introuvable."
      if git merge-base "$base" "$head_ref" >/dev/null 2>&1; then
        set -- "$base...$head_ref"
      else
        set -- "$base" "$head_ref"
      fi
      ;;
  esac
  raw_paths="$(gd --name-only "$@" -- "${diff_pathspec[@]}")" || err "diff-en-echec" "git diff --name-only a échoué."
else
  raw_paths="$(vcs_pending_paths)" || err "tf-status-en-echec" "tf status a échoué."
fi

paths=""
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  is_excluded_path "$p" && continue
  paths="${paths}${p}"$'\n'
done < <(printf '%s\n' "$raw_paths" | LC_ALL=C sort -u)

if [[ -z "$paths" ]]; then
  echo "DELTA: empty"
  exit 0
fi

if [[ "$list" -eq 1 ]]; then
  # Compte de lignes par fichier, depuis le même diff (même index temporaire,
  # mêmes options figées, mêmes exclusions) que l'empreinte. Un fichier binaire
  # ou un provider sans diff (TFVC) rend `?`, jamais 0.
  if [[ "$provider" == "git" ]]; then
    gd --numstat "$@" -- "${diff_pathspec[@]}" > "$tmp" || err "diff-en-echec" "git diff --numstat a échoué."
  else
    : > "$tmp"
  fi
  # Jointure par getline : un fichier de comptes vide (TFVC) ne doit pas être pris
  # pour le premier fichier d'une jointure FNR == NR.
  printf '%s' "$paths" | awk -v stat_file="$tmp" '
    BEGIN {
      FS = "\t"
      while ((getline line < stat_file) > 0) {
        split(line, f, "\t")
        stat[f[3]] = f[1] "\t" f[2]
      }
      close(stat_file)
    }
    $0 != "" {
      split(($0 in stat) ? stat[$0] : "?\t?", n, "\t")
      a = (n[1] ~ /^[0-9]+$/) ? n[1] : "?"
      d = (n[2] ~ /^[0-9]+$/) ? n[2] : "?"
      printf "%s\t%s\t%s\n", a, d, $0
    }
  '
  exit 0
fi

{
  echo "paths:"
  printf '%s' "$paths"
  echo "content:"
} > "$tmp"

if [[ "$provider" == "git" ]]; then
  gd --binary "$@" -- "${diff_pathspec[@]}" >> "$tmp" || err "diff-en-echec" "git diff --binary a échoué."
else
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    printf '%s %s\n' "$f" "$(_file_sha256 "$f")"
  done <<< "$paths" >> "$tmp"
fi

hash="$(_file_sha256 "$tmp")"
[[ -n "$hash" ]] || err "hash-indisponible" "aucun outil de hachage disponible."
echo "sha256:$hash"
