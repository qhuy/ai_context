#!/bin/bash
# check-baseline-regression.sh — Distingue un rouge introduit d'un rouge préexistant.
#
# Rejoue la suite complète du projet sur la branche (worktree courant) puis, si
# elle est rouge, sur la base (git worktree temporaire, supprimé en fin, y compris
# sur SIGINT/SIGTERM/SIGHUP). La comparaison porte sur le résultat global de la
# suite, pas test par test.
#
# La commande de suite complète est project-owned, jamais devinée :
#   quality.full_test_cmd dans .ai/project/config.yml (prioritaire) ou .ai/config.yml,
#   surchargée par AI_CONTEXT_FULL_TEST_CMD. La mettre entre guillemets dans le
#   YAML : `full_test_cmd: 'dotnet test --no-restore'`. Elle doit se suffire à
#   elle-même et restaurer ses dépendances : la base est un checkout neuf, sans
#   fichiers ignorés ni dépendances installées. Une base qui n'a pas pu exécuter
#   la suite (commande introuvable, worktree non créé, interruption) ne prouve
#   rien : le verdict est `inconclusive`, jamais `preexisting`.
#
# Usage :
#   bash .ai/scripts/check-baseline-regression.sh [--base=<ref>] [--plan] [--reuse]
#   bash .ai/scripts/check-baseline-regression.sh --lookup[=<commit>]
#
# --base=<ref> : base de comparaison (défaut : origin/HEAD, origin/main, main,
#                origin/master, master). La suite tourne sur le merge-base.
# --plan       : n'exécute rien ; dit seulement si le contrôle est configuré.
# --reuse      : rend le résultat mémorisé (ok, preexisting ou regression) si le
#                contenu suivi ou non ignoré par Git, la commande de suite, HEAD et
#                la base sont identiques à ceux de la dernière exécution ; sinon la
#                suite tourne. La clé ne couvre ni l'environnement, ni les versions
#                d'outils, ni l'instabilité éventuelle de la suite.
#                La suite complète coûte cher : la rejouer sur un delta identique ne
#                prouve rien de plus. Sortie : la ligne d'origine suivie de
#                `reused=<horodatage UTC de l'exécution mémorisée>`.
#                Exception « fiches ignorées » : quand le dossier des fiches
#                (`AI_CONTEXT_FEATURES_DIR`) est ignoré par Git, ou qu'il contient au
#                moins un fichier ignoré, aucune clé n'est construite. Une suite peut
#                lire ce contenu invisible à l'empreinte ; elle tourne donc à chaque
#                appel et la ligne ne porte jamais `reused=`.
#
# --lookup     : lit un verdict mémorisé sans jamais lancer la suite. Avec un commit, pour le
#                contenu de ce commit ; sans, pour le contenu courant (fichiers non suivis
#                compris). La clé est l'arbre Git du contenu testé et la commande, ni HEAD ni la
#                base : un verdict obtenu avant le commit est retrouvé après. Un fichier changé
#                d'un octet, journal ou preuve compris, donne un autre arbre. Rien de mémorisé :
#                `unmeasured`, code 3 ; sinon le code d'origine. Un `preexisting` reste un rouge.
#
# Mémoire par arbre : `aic-suite.verdicts`, dans le dossier Git commun à toutes les copies de
# travail, jamais versionnée, une ligne par suite aboutie. Rien n'y est écrit si les fiches sont
# ignorées par Git, ou si un fichier testé a changé pendant la suite.
#
# Mémoire de --reuse : `.ai/.baseline-results` (ignoré par git ; non écrit s'il ne l'est pas, car
# il entrerait dans le delta). Chaque exécution aboutie y inscrit son résultat ;
# `inconclusive` et `skipped` ne sont jamais mémorisés.
#
# Sortie : première ligne de stdout, machine-lisible.
#   BASELINE: ok reason=suite-verte [reused=<horodatage>]
#   BASELINE: preexisting reason=rouge-sur-base-et-branche base=<sha>
#   BASELINE: regression reason=vert-sur-base-rouge-sur-branche base=<sha>
#   BASELINE: inconclusive reason=<…>   (bloquant : rien n'est prouvé)
#   BASELINE: skipped reason=<quality.full_test_cmd-absent|provider-non-git|base-introuvable> code=<present|absent|unknown>
#   BASELINE: planned base=<sha>        (--plan, contrôle configuré)
#   BASELINE: unmeasured reason=<aucun-verdict-memorise|arbre-indisponible|motif du cache désactivé>   (--lookup)
# `inconclusive` : commande-introuvable-branche, base-non-creee, tmp-indisponible,
# commande-introuvable-base, suite-interrompue-branche, suite-interrompue-base.
# Les chemins des journaux de suite suivent (`branch_log=`, `base_log=`).
# Suite verte réellement jouée : les lignes de signal de la suite (`SLOW …`,
# `DOCKER_LEFTOVERS: …`) sont recopiées après `branch_log=`. Un résultat rendu par
# `--reuse` ne les rejoue pas : la suite n'a pas tourné.
# Code 1 pour `regression` et `inconclusive` ; 2 pour une erreur d'usage.
# Sans commande configurée : `skipped`, jamais présenté comme vert.
# `code=` (repo_code_presence de _lib.sh) dit si le dépôt contient du code : aic-dev
# tolère un `skipped` sur un dépôt documentaire (`code=absent`), jamais ailleurs
# (`present`, ou `unknown` qui vaut `present`).

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

base_ref=""
plan=0
reuse=0
lookup=0
lookup_ref=""
for arg in "$@"; do
  case "$arg" in
    --base=*)  base_ref="${arg#*=}" ;;
    --plan)    plan=1 ;;
    --reuse)   reuse=1 ;;
    --lookup)  lookup=1 ;;
    --lookup=?*) lookup=1; lookup_ref="${arg#*=}" ;;
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
    *) echo "check-baseline-regression.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done

skip() { echo "BASELINE: skipped reason=$1 code=$(repo_code_presence .)"; [[ -z "${2:-}" ]] || echo "$2" >&2; exit 0; }
inconclusive() { echo "BASELINE: inconclusive reason=$1"; [[ -z "${2:-}" ]] || echo "$2" >&2; exit 1; }

cmd="${AI_CONTEXT_FULL_TEST_CMD:-}"
if [[ -z "$cmd" && -f ".ai/project/config.yml" ]]; then
  cmd="$(_read_yaml_scalar quality full_test_cmd ".ai/project/config.yml")"
fi
if [[ -z "$cmd" ]]; then
  cmd="$(_read_yaml_scalar quality full_test_cmd ".ai/config.yml")"
fi
[[ -n "$cmd" ]] || skip "quality.full_test_cmd-absent" \
  "Poser quality.full_test_cmd dans .ai/project/config.yml pour activer le contrôle de non-régression."

[[ "$(vcs_provider)" == "git" ]] || skip "provider-non-git" \
  "Le contrôle compare deux états git ; provider '$(vcs_provider)'."

# Un fichier ignoré n'entre pas dans l'index temporaire de l'empreinte. La
# présence d'un seul de ces fichiers sous les fiches, ou l'impossibilité de
# l'inspecter, interdit donc le cache. `--no-index` conserve aussi la garde du
# dossier entièrement ignoré, même s'il contient des fiches ajoutées de force.
cache_disabled_reason=""
ignored_feature_paths=""
inspect_ignored_features() {
  local ignored_feature_scan_rc=0 features_dir_ignore_rc=0
  ignored_feature_paths="$(git ls-files -o -i --exclude-standard -- "$AI_CONTEXT_FEATURES_DIR" 2>/dev/null)" \
    || ignored_feature_scan_rc=$?
  git check-ignore --no-index -q -- "$AI_CONTEXT_FEATURES_DIR/" 2>/dev/null \
    || features_dir_ignore_rc=$?
  if [[ "$features_dir_ignore_rc" -eq 0 ]]; then
    cache_disabled_reason="dossier-fiches-ignore"
  elif [[ "$ignored_feature_scan_rc" -ne 0 || "$features_dir_ignore_rc" -gt 1 ]]; then
    cache_disabled_reason="inspection-fichiers-ignores-en-echec"
  elif [[ -n "$ignored_feature_paths" ]]; then
    cache_disabled_reason="fichier-ignore-sous-fiches"
  fi
}

# --- Mémoire par arbre du contenu testé (--lookup) ------------------------------------------
tree_memory="$(git rev-parse --git-common-dir 2>/dev/null)/aic-suite.verdicts"
cmd_id="$(printf '%s' "$cmd" | git hash-object --stdin 2>/dev/null)"

# Arbre Git du contenu courant, fichiers non suivis compris, par une copie de l'index.
content_tree() (
  index="$(mktemp "${TMPDIR:-/tmp}/baseline-tree.XXXXXX")" || exit 1
  trap 'rm -f "$index"' EXIT
  real="$(git rev-parse --git-path index)"
  if [[ -f "$real" ]]; then cp -p "$real" "$index" || exit 1; else rm -f "$index"; fi
  export GIT_INDEX_FILE="$index"
  git -c core.hooksPath=/dev/null add -A -- . >/dev/null 2>&1 && git write-tree 2>/dev/null
)

unmeasured() { echo "BASELINE: unmeasured reason=$1"; exit 3; }

# lookup_tree <arbre> : rend le dernier verdict de cet arbre et sort ; revient si rien n'est connu.
lookup_tree() {
  local entry stored_at stored_rc stored_line
  [[ -f "$tree_memory" ]] || return 0
  entry="$(LC_ALL=C awk -F '\t' -v tree="$1" -v cmd="$cmd_id" \
    '$1 == "v1" && $3 == tree && $4 == cmd && NF == 6 { found = $2 "\t" $5 "\t" $6 } END { print found }' "$tree_memory" 2>/dev/null)"
  [[ -n "$entry" ]] || return 0
  IFS=$'\t' read -r stored_at stored_rc stored_line <<< "$entry"
  echo "$stored_line reused=$stored_at"
  exit "$stored_rc"
}

if [[ "$lookup" -eq 1 ]]; then
  if [[ -n "$lookup_ref" ]]; then
    wanted_tree="$(git rev-parse --verify -q "$lookup_ref^{tree}" 2>/dev/null)" \
      || { echo "check-baseline-regression.sh : commit introuvable '$lookup_ref'." >&2; exit 2; }
  fi
  inspect_ignored_features
  [[ -z "$cache_disabled_reason" ]] || unmeasured "$cache_disabled_reason"
  [[ -n "$lookup_ref" ]] || wanted_tree="$(content_tree)" || wanted_tree=""
  [[ -n "$wanted_tree" ]] || unmeasured "arbre-indisponible"
  lookup_tree "$wanted_tree"
  unmeasured "aucun-verdict-memorise"
fi

if [[ -z "$base_ref" ]]; then
  for candidate in "$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" origin/main main origin/master master; do
    [[ -n "$candidate" ]] || continue
    if git rev-parse --verify -q "$candidate^{commit}" >/dev/null 2>&1; then base_ref="$candidate"; break; fi
  done
fi
[[ -n "$base_ref" ]] && git rev-parse --verify -q "$base_ref^{commit}" >/dev/null 2>&1 \
  || skip "base-introuvable" "Aucune base de comparaison : passer --base=<ref>."

base_sha="$(git merge-base "$base_ref" HEAD 2>/dev/null || git rev-parse "$base_ref^{commit}")"

if [[ "$plan" -eq 1 ]]; then
  echo "BASELINE: planned base=$base_sha"
  exit 0
fi

# --- Mémoire des résultats (par empreinte du delta, commande, HEAD et base) -------------
cache_file=".ai/.baseline-results"
cache_schema="baseline-cache-v2-review-artifacts"
tab=$'\t'
cache_key=""
key_tmp="$(mktemp "${TMPDIR:-/tmp}/baseline-key.XXXXXX" 2>/dev/null || true)"
if [[ -n "$key_tmp" ]]; then
  fp_line="$(bash "$script_dir/delta-fingerprint.sh" --include-review-artifacts 2>/dev/null || true)"
  inspect_ignored_features
  if [[ -n "$cache_disabled_reason" ]]; then
    fp_line=""
    if [[ "$cache_disabled_reason" == "fichier-ignore-sous-fiches" ]]; then
      first_ignored_feature_path="${ignored_feature_paths%%$'\n'*}"
      printf 'check-baseline-regression.sh : cache désactivé reason=%s premier_chemin=%s\n' \
        "$cache_disabled_reason" "$first_ignored_feature_path" >&2
    else
      echo "check-baseline-regression.sh : cache désactivé reason=$cache_disabled_reason" >&2
    fi
  fi
  case "$fp_line" in
    sha256:*|"DELTA: empty")
      printf '%s\n%s\n%s\n%s\n%s\n' "$cache_schema" "$fp_line" "$cmd" \
        "$(git rev-parse HEAD 2>/dev/null)" "$base_sha" > "$key_tmp"
      cache_key="$(_file_sha256 "$key_tmp")"
      ;;
  esac
  rm -f "$key_tmp"
fi

# Verdict rangé sous l'arbre testé. Un fichier testé modifié ou supprimé pendant la suite rend ce
# verdict sans objet précis : il n'est pas gardé. Un fichier ajouté par la suite ne compte pas.
remember_tree() {
  local now changed
  [[ -n "$tested_tree" ]] || return 0
  now="$(content_tree)" || now=""
  changed=inconnu
  [[ -z "$now" ]] || changed="$(git diff-tree -r --no-renames --diff-filter=a --name-only "$tested_tree" "$now" 2>/dev/null)" || changed=inconnu
  if [[ -n "$changed" ]]; then
    echo "check-baseline-regression.sh : contenu modifié pendant la suite, verdict non mémorisé pour cet arbre." >&2
    return 0
  fi
  printf 'v1\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$tested_tree" "$cmd_id" "$1" "$2" 2>/dev/null >> "$tree_memory" \
    || echo "check-baseline-regression.sh : $tree_memory non écrit, verdict non mémorisé pour cet arbre." >&2
  return 0
}

# remember <code> <ligne BASELINE> : une entrée par clé, les dix dernières gardées.
remember() {
  remember_tree "$1" "$2"
  [[ -n "$cache_key" ]] || return 0
  if ! git check-ignore -q "$cache_file" 2>/dev/null; then
    echo "check-baseline-regression.sh : $cache_file n'est pas ignoré par git, résultat non mémorisé." >&2
    return 0
  fi
  local out="$cache_file.tmp.$$"
  {
    { grep -v "^$cache_key$tab" "$cache_file" 2>/dev/null || true; } | tail -n 9
    printf '%s\t%s\t%s\t%s\n' "$cache_key" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2"
  } > "$out" 2>/dev/null && mv "$out" "$cache_file" 2>/dev/null || rm -f "$out"
  return 0
}

if [[ "$reuse" -eq 1 && -n "$cache_key" && -f "$cache_file" ]]; then
  entry="$(grep "^$cache_key$tab" "$cache_file" 2>/dev/null | tail -n 1 || true)"
  if [[ -n "$entry" ]]; then
    IFS=$'\t' read -r _ stored_at stored_rc stored_line <<< "$entry"
    echo "$stored_line reused=$stored_at"
    exit "$stored_rc"
  fi
fi

# Contenu que la suite va lire ; aucun si le cache est interdit ou sa clé impossible.
tested_tree=""
[[ -z "$cache_key" ]] || tested_tree="$(content_tree)" || tested_tree=""

# Suite en arrière-plan + `wait` : bash 3.2 ne joue un piège de signal qu'après la
# fin d'une commande au premier plan, ce qui laisserait le worktree en place.
suite_pid=""
tmp=""
wt=""

collect_tree() {
  local child
  for child in $(pgrep -P "$1" 2>/dev/null); do collect_tree "$child"; done
  printf '%s\n' "$1"
}
kill_suite() {
  [[ -n "$suite_pid" ]] || return 0
  local p
  for p in $(collect_tree "$suite_pid"); do kill -TERM "$p" 2>/dev/null || true; done
  wait "$suite_pid" 2>/dev/null || true
  suite_pid=""
}

# Seul le worktree de base est supprimé ; les journaux survivent au script.
cleanup() {
  kill_suite
  [[ -n "$wt" && -e "$wt" ]] || return 0
  git worktree remove --force "$wt" >/dev/null 2>&1 || true
  rm -rf "$wt"
  git worktree prune >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'cleanup; trap - EXIT; exit 130' INT
trap 'cleanup; trap - EXIT; exit 143' TERM
trap 'cleanup; trap - EXIT; exit 129' HUP

# run_suite <dossier> <journal> : code de sortie de la suite.
run_suite() {
  bash -c 'cd "$1" && exec bash -c "$2"' _ "$1" "$cmd" >"$2" 2>&1 </dev/null &
  suite_pid=$!
  local rc=0
  wait "$suite_pid" || rc=$?
  suite_pid=""
  return "$rc"
}
# 126 (non exécutable), 127 (introuvable) et > 128 (tuée par un signal) : la
# suite n'a pas réellement tourné jusqu'à un verdict.
not_executed() { [[ "$1" -eq 126 || "$1" -eq 127 || "$1" -gt 128 ]]; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/baseline-regression.XXXXXX")" \
  || inconclusive "tmp-indisponible" "mktemp a échoué."
wt="$tmp/base"

branch_log="$tmp/branch.log"
run_suite "$PWD" "$branch_log"
branch_rc=$?
if [[ $branch_rc -eq 0 ]]; then
  remember 0 "BASELINE: ok reason=suite-verte"
  echo "BASELINE: ok reason=suite-verte"
  echo "branch_log=$branch_log"
  # Signaux d'une suite verte : sans ce relais, ils resteraient dans un journal que
  # personne n'ouvre quand tout passe.
  grep -E '^(SLOW |DOCKER_LEFTOVERS:)' "$branch_log" || true
  exit 0
fi
if not_executed "$branch_rc"; then
  if [[ $branch_rc -eq 126 || $branch_rc -eq 127 ]]; then reason="commande-introuvable-branche"; else reason="suite-interrompue-branche"; fi
  echo "BASELINE: inconclusive reason=$reason"
  echo "branch_log=$branch_log"
  tail -n 15 "$branch_log" >&2
  exit 1
fi

# Sans hooks : le checkout temporaire ne doit pas déclencher post-checkout.
if ! git -c core.hooksPath=/dev/null worktree add --detach "$wt" "$base_sha" >/dev/null 2>&1; then
  echo "BASELINE: inconclusive reason=base-non-creee"
  echo "branch_log=$branch_log"
  echo "git worktree add a échoué pour $base_sha : la base n'a pas pu être rejouée." >&2
  exit 1
fi

base_log="$tmp/base.log"
run_suite "$wt" "$base_log"
base_rc=$?

echo "--- fin du journal branche (code $branch_rc) ---" >&2
tail -n 15 "$branch_log" >&2
# L'appelant cite les journaux dans la PR.
if not_executed "$base_rc"; then
  if [[ $base_rc -eq 126 || $base_rc -eq 127 ]]; then reason="commande-introuvable-base"; else reason="suite-interrompue-base"; fi
  echo "BASELINE: inconclusive reason=$reason base=$base_sha"
  echo "branch_log=$branch_log"
  echo "base_log=$base_log"
  exit 1
fi
if [[ $base_rc -eq 0 ]]; then
  remember 1 "BASELINE: regression reason=vert-sur-base-rouge-sur-branche base=$base_sha"
  echo "BASELINE: regression reason=vert-sur-base-rouge-sur-branche base=$base_sha"
  echo "branch_log=$branch_log"
  echo "base_log=$base_log"
  exit 1
fi
remember 0 "BASELINE: preexisting reason=rouge-sur-base-et-branche base=$base_sha"
echo "BASELINE: preexisting reason=rouge-sur-base-et-branche base=$base_sha"
echo "branch_log=$branch_log"
echo "base_log=$base_log"
exit 0
