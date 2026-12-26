#!/bin/bash
# check-feature-freshness.sh — Verifie que la doc feature suit les edits code.
#
# Trois controles complementaires :
#   - --staged : compare les fichiers stages (Git) ou pending (TFVC) avec les
#     features dont `touches:` les couvre. Si du code couvert change, la fiche
#     feature ou son worklog doit etre present dans le meme delta.
#   - --worktree : meme logique de presence que --staged, mais sur tout le
#     working tree (staged + non-stage + untracked), restreinte aux chemins
#     "substantiels" (perimetre coverage). Sert au gate Stop de fin de tour :
#     du code couvert modifie sans fiche/worklog modifie => echec en --strict.
#     Presence-based, jamais base sur des timestamps de commit (cf. --worktree
#     vs historique : l'historique ne voit pas les edits non commites).
#   - historique : compare le dernier commit des fichiers couverts par `touches:`
#     avec le dernier commit de la fiche/worklog. Git-only ; ignore sous TFVC.
#
# Usage :
#   bash .ai/scripts/check-feature-freshness.sh --staged --strict
#   bash .ai/scripts/check-feature-freshness.sh --worktree --strict
#   bash .ai/scripts/check-feature-freshness.sh --base=origin/main --head=HEAD --strict
#   bash .ai/scripts/check-feature-freshness.sh --warn
#   bash .ai/scripts/check-feature-freshness.sh --strict
#
# Codes : 0 conforme ; 1 fiche à compléter, réglage invalide ou dépendance absente ; 2 usage ;
# 3 panne en cours de contrôle (fichier temporaire impossible, par exemple) : aucun verdict.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq
enable_globstar

repo_root="$(vcs_root)"
cd "$repo_root"

index_file=".ai/.feature-index.json"
mode="--warn"
staged_mode=0
worktree_mode=0
diff_mode=0
base_ref="HEAD~1"
head_ref="HEAD"
index_tmp=""
matcher_plan=""

# 1 quand le code 1 est un verdict ; sinon, une sortie en 1 est une panne, rendue en 3.
verdict=0

cleanup_index_tmp() {
  local rc=$?
  [[ -z "$index_tmp" ]] || rm -f "$index_tmp"
  [[ -z "$matcher_plan" ]] || rm -f "$matcher_plan"
  [[ "$rc" -ne 1 || "$verdict" -eq 1 ]] || exit 3
  return 0
}
trap cleanup_index_tmp EXIT

for arg in "$@"; do
  case "$arg" in
    --warn|--strict) mode="$arg" ;;
    --staged) staged_mode=1 ;;
    --worktree) worktree_mode=1 ;;
    --base=*) diff_mode=1; base_ref="${arg#--base=}" ;;
    --head=*) diff_mode=1; head_ref="${arg#--head=}" ;;
    *)
      echo "Usage: bash .ai/scripts/check-feature-freshness.sh [--staged|--worktree|--base=<ref> --head=<ref>] [--warn|--strict]" >&2
      exit 2
      ;;
  esac
done

strict=0
[[ "$mode" == "--strict" ]] && strict=1
# Valider même sans delta ni index : une clé invalide ne doit jamais passer.
shared_exact_policy="$(freshness_shared_exact_policy "$repo_root")" || { verdict=1; exit 1; }

if [[ -n "${_AI_CONTEXT_FEATURE_INDEX_FILE:-}" \
  && -f "$_AI_CONTEXT_FEATURE_INDEX_FILE" ]]; then
  index_file="$_AI_CONTEXT_FEATURE_INDEX_FILE"
elif feature_index_is_fresh "$repo_root/$AI_CONTEXT_FEATURES_DIR" "$repo_root/$index_file" \
  "$repo_root/.ai/.feature-index.checked" "$repo_root" readonly; then
  # Cache frais (même fiches, même mtimes que le disque) : inutile de payer une
  # reconstruction complète (plusieurs secondes sur un grand mesh) à chaque appel.
  index_file="$repo_root/$index_file"
else
  index_tmp=$(mktemp "${TMPDIR:-/tmp}/ai-context-feature-index.XXXXXX")
  if bash "$script_dir/build-feature-index.sh" > "$index_tmp" 2>/dev/null; then
    index_file="$index_tmp"
  elif [[ -f "$index_file" ]]; then
    echo "  ⚠️  index temporaire impossible à générer, fallback lecture du cache existant" >&2
  elif [[ "$strict" -eq 1 && -d "$AI_CONTEXT_FEATURES_DIR" ]]; then
    echo "  ❌ index des fiches impossible à générer : contrôle non fait." >&2
    echo "     Pour lire l'erreur : bash .ai/scripts/build-feature-index.sh" >&2
    exit 3
  else
    echo "  ⚠️  pas d'index feature, rien a verifier" >&2
    exit 0
  fi
fi

if [[ -n "${_AI_CONTEXT_FEATURE_MATCHER_PLAN:-}"  \
  && -f "$_AI_CONTEXT_FEATURE_MATCHER_PLAN" \
  && "${_AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE:-}" == "$index_file" ]]; then
  :
else
  matcher_plan=$(mktemp "${TMPDIR:-/tmp}/ai-context-feature-matchers.XXXXXX")
  _compile_feature_matcher_plan "$index_file" "$matcher_plan"
  _AI_CONTEXT_FEATURE_MATCHER_PLAN="$matcher_plan"
  _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE="$index_file"
  export _AI_CONTEXT_FEATURE_MATCHER_PLAN _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE
fi

feature_doc_paths() {
  local feature_path="$1"
  local scope="$2"
  local id="$3"
  local dir
  dir="$(dirname "$feature_path")"
  printf '%s\n' "$feature_path"
  printf '%s\n' "$dir/$id.worklog.md"
}

is_feature_doc_path() {
  local path="$1"
  [[ "$path" == "$AI_CONTEXT_FEATURES_DIR"/*".md" ]]
}

# _docs_modified_set — en mode « fiches hors VCS », la liste des docs qui
# comptent comme « touchées » ne peut plus venir de git (une fiche exclue n'est
# ni staged ni pending). Elle vient alors de la baseline de hachage : une doc
# dont l'empreinte diffère de `.ai/.docs-baseline.json` (ou qui en est absente)
# a été écrite depuis le dernier commit. Union avec le delta git : une
# installation partiellement versionnée reste correctement vue.
# Calculé une seule fois par run (le hachage coûte un fork par doc).
_AI_CONTEXT_OUT_OF_VCS_DOCS=""
_AI_CONTEXT_OUT_OF_VCS_DOCS_READY=0
_docs_modified_set() {
  if [[ "$_AI_CONTEXT_OUT_OF_VCS_DOCS_READY" -eq 1 ]]; then
    printf '%s\n' "$_AI_CONTEXT_OUT_OF_VCS_DOCS"
    return 0
  fi
  if [[ ! -f "$AI_CONTEXT_DOCS_BASELINE_FILE" ]]; then
    docs_baseline_missing_hint
  fi
  _AI_CONTEXT_OUT_OF_VCS_DOCS="$(docs_changed_since_baseline)"
  _AI_CONTEXT_OUT_OF_VCS_DOCS_READY=1
  printf '%s\n' "$_AI_CONTEXT_OUT_OF_VCS_DOCS"
}

staged_has_doc_for_feature() {
  local staged_docs="$1"
  local feature_path="$2"
  local scope="$3"
  local id="$4"
  local dir worklog_path
  dir="$(dirname "$feature_path")"
  worklog_path="$dir/$id.worklog.md"

  grep -Fxq "$feature_path" <<<"$staged_docs" && return 0
  grep -Fxq "$worklog_path" <<<"$staged_docs" && return 0

  if ! features_vcs_tracked; then
    local modified
    modified="$(_docs_modified_set)"
    grep -Fxq "$feature_path" <<<"$modified" && return 0
    grep -Fxq "$worklog_path" <<<"$modified" && return 0
  fi
  return 1
}

# blocking_coverers <rel> [docs] — seul le rang direct le plus précis compte.
# Un propriétaire unique exige sa doc, même via glob. Plusieurs globs ex-aequo
# restent advisory. Pour des ex-aequo exacts ou dossiers, une fiche/worklog du
# rang primaire suffit : les métadonnées ne disent pas quelle portion du fichier
# partagé a changé. Une doc secondaire ou touches_shared ne satisfait pas ce rang.
# Sans argument docs, émet tous les candidats primaires (scope, id, chemin).
# Avec docs et primary, émet les candidats seulement si aucun primaire n'est
# documenté ; sinon avertit sur stderr pour chacun des autres propriétaires.
# Avec all, chaque candidat reste obligatoire, sans cet avertissement.
blocking_coverers() {
  local rel="$1"
  local stderr_tmp
  stderr_tmp=$(mktemp 2>/dev/null || echo "")
  local candidates
  candidates=$(
    if [[ -n "$stderr_tmp" ]]; then
      features_matching_path_ranked "$index_file" "$rel" 2>"$stderr_tmp" \
      | while IFS=$'\t' read -r scope id fpath touch; do
          [[ -z "$scope" ]] && continue
          local tier plen wc scored
          scored="$(_score_touch_pattern "$touch")"
          IFS=$'\t' read -r tier plen wc <<< "$scored"
          printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$tier" "$plen" "$wc" "$scope" "$id" "$fpath"
        done \
      | awk -F'\t' '
          { rows[NR]=$0; t=$1+0; p=$2+0; w=$3+0
            if (NR==1 || t>bt || (t==bt && p>bp) || (t==bt && p==bp && w<bw)) { bt=t; bp=p; bw=w } }
          END { cnt=0
                for (i=1;i<=NR;i++){ split(rows[i],f,"\t")
                  if (f[1]+0==bt && f[2]+0==bp && f[3]+0==bw) cnt++ }
                if (bt+0 == 1 && cnt > 1) { exit }
                for (i=1;i<=NR;i++){ split(rows[i],f,"\t")
                  if (f[1]+0==bt && f[2]+0==bp && f[3]+0==bw) print f[4]"\t"f[5]"\t"f[6] } }
        '
      # Re-print stderr (ex: "pattern non supporté") pour ne pas l'avaler
      # silencieusement — ce gate tourne inconditionnellement au hook commit-msg.
      cat "$stderr_tmp" >&2 2>/dev/null || true
      rm -f "$stderr_tmp"
    else
      features_matching_path_ranked "$index_file" "$rel" 2>/dev/null \
      | while IFS=$'\t' read -r scope id fpath touch; do
          [[ -z "$scope" ]] && continue
          local tier plen wc scored
          scored="$(_score_touch_pattern "$touch")"
          IFS=$'\t' read -r tier plen wc <<< "$scored"
          printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$tier" "$plen" "$wc" "$scope" "$id" "$fpath"
        done \
      | awk -F'\t' '
          { rows[NR]=$0; t=$1+0; p=$2+0; w=$3+0
            if (NR==1 || t>bt || (t==bt && p>bp) || (t==bt && p==bp && w<bw)) { bt=t; bp=p; bw=w } }
          END { cnt=0
                for (i=1;i<=NR;i++){ split(rows[i],f,"\t")
                  if (f[1]+0==bt && f[2]+0==bp && f[3]+0==bw) cnt++ }
                if (bt+0 == 1 && cnt > 1) { exit }
                for (i=1;i<=NR;i++){ split(rows[i],f,"\t")
                  if (f[1]+0==bt && f[2]+0==bp && f[3]+0==bw) print f[4]"\t"f[5]"\t"f[6] } }
        '
    fi
  )
  if [[ $# -ge 2 && "$shared_exact_policy" == primary ]]; then
    local scope id feature_path feature documented=0 untraced=""
    while IFS=$'\t' read -r scope id feature_path; do
      [[ -n "$scope" && -n "$id" && -n "$feature_path" ]] || continue
      if staged_has_doc_for_feature "$2" "$feature_path" "$scope" "$id"; then
        documented=1
      else
        untraced+="$scope/$id"$'\n'
      fi
    done <<< "$candidates"
    if [[ "$documented" -eq 1 ]]; then
      if [[ -n "$untraced" ]]; then
        printf '  ⚠️  %s : fiches co-propriétaires non tracées ; vérifie que ton changement ne touche pas le comportement de ces fiches.\n' "$rel" >&2
        while IFS= read -r feature; do
          [[ -n "$feature" ]] || continue
          printf 'CO-OWNER-UNTRACED: %s %s\n' "$rel" "$feature" >&2
        done <<< "$untraced"
      fi
      return 0
    fi
  fi
  printf '%s\n' "$candidates"
}

# Bash 3.2 (macOS) : `done < <(cmd)` garde son tube ouvert jusqu'à la fin de la
# fonction. Une boucle « une substitution de processus par fichier » épuise donc
# les descripteurs sur un gros delta : plantage du bash (Bus error / Abort trap)
# ou, sous la limite macOS par défaut (256), « cannot duplicate fd » puis faux
# « OK ». Dans les boucles par fichier, capturer la sortie (`x="$(cmd)"`) puis la
# lire par here-string : `done <<< "$x"`. Cf. tests/unit/test-freshness-large-staged-list.sh.
run_staged_check() {
  local staged
  staged=$(vcs_staged_paths)
  echo "═══ check-feature-freshness (staged) ═══"
  if [[ -z "$staged" ]]; then
    echo "  aucun fichier $(vcs_staged_label)"
    echo
    echo "✅ OK"
    return 0
  fi

  local failures
  failures=$(mktemp "${TMPDIR:-/tmp}/ai-context-freshness.XXXXXX")
  trap 'rm -f "$failures"' RETURN

  local staged_docs
  staged_docs=$(printf '%s\n' "$staged" | while IFS= read -r rel; do
    if is_feature_doc_path "$rel"; then
      printf '%s\n' "$rel"
    fi
  done)

  local rel scope id feature_path coverers
  while IFS= read -r rel; do
    [[ -z "$rel" ]] && continue
    is_feature_doc_path "$rel" && continue

    coverers="$(blocking_coverers "$rel" "$staged_docs")" || true
    while IFS=$'\t' read -r scope id feature_path; do
      [[ -z "$scope" || -z "$id" || -z "$feature_path" ]] && continue
      if ! staged_has_doc_for_feature "$staged_docs" "$feature_path" "$scope" "$id"; then
        printf '%s\t%s/%s\t%s\n' "$rel" "$scope" "$id" "$feature_path" >> "$failures"
      fi

    done <<< "$coverers"
  done <<< "$staged"

  if [[ ! -s "$failures" ]]; then
    echo "  fichiers $(vcs_staged_label) couverts : OK"
    echo
    echo "✅ OK"
    return 0
  fi

  echo "  Features couvertes par du code $(vcs_staged_label) sans fiche/worklog $(vcs_staged_label) :"
  sort -u "$failures" | while IFS=$'\t' read -r file feature feature_path; do
    echo "    - $feature ($feature_path) ← $file"
  done
  echo
  if [[ "$shared_exact_policy" == all ]]; then
    echo "  Remède : pour CHAQUE fichier, tracer CHAQUE fiche/worklog du rang primaire"
    echo "  listée (freshness.shared_exact_policy=all) ; OU reclasser une revendication"
  else
    echo "  Remède : pour CHAQUE fichier, tracer une fiche/worklog parmi les"
    echo "  candidates du rang primaire listées ; OU reclasser une revendication"
  fi
  echo "  non propriétaire en touches_shared:. Une doc secondaire ne suffit pas."

  if [[ "$strict" -eq 1 ]]; then
    echo
    echo "❌ FAIL (--strict)"
    verdict=1
    return 1
  fi

  echo
  echo "✅ OK (--warn)"
  return 0
}

run_worktree_check() {
  local changed
  changed=$(collect_uncommitted_paths)

  echo "═══ check-feature-freshness (worktree) ═══"

  if [[ -z "$changed" ]]; then
    echo "  aucun fichier modifie dans $(vcs_changes_label)"
    echo
    echo "✅ OK"
    return 0
  fi

  local failures
  failures=$(mktemp "${TMPDIR:-/tmp}/ai-context-freshness-wt.XXXXXX")
  trap 'rm -f "$failures"' RETURN

  # Fiches/worklogs feature presents dans le change set (staged ou non).
  local changed_docs
  changed_docs=$(printf '%s\n' "$changed" | while IFS= read -r rel; do
    if is_feature_doc_path "$rel"; then
      printf '%s\n' "$rel"
    fi
  done)

  local rel scope id feature_path coverers
  while IFS= read -r rel; do
    [[ -z "$rel" ]] && continue
    is_feature_doc_path "$rel" && continue
    # Anti-bruit : seuls les chemins "substantiels" (perimetre coverage)
    # declenchent l'obligation. Evite de bloquer sur config/doc/non-code.
    path_in_coverage_scope "$rel" || continue

    coverers="$(blocking_coverers "$rel" "$changed_docs")" || true
    while IFS=$'\t' read -r scope id feature_path; do
      [[ -z "$scope" || -z "$id" || -z "$feature_path" ]] && continue
      if ! staged_has_doc_for_feature "$changed_docs" "$feature_path" "$scope" "$id"; then
        printf '%s\t%s/%s\t%s\n' "$rel" "$scope" "$id" "$feature_path" >> "$failures"
      fi
    done <<< "$coverers"
  done <<< "$changed"

  if [[ ! -s "$failures" ]]; then
    echo "  fichiers working-tree couverts : OK"
    echo
    echo "✅ OK"
    return 0
  fi

  echo "  Features couvertes par du code modifie ($(vcs_changes_label)) sans fiche/worklog modifie :"
  sort -u "$failures" | while IFS=$'\t' read -r file feature feature_path; do
    echo "    - $feature ($feature_path) ← $file"
  done

  if [[ "$strict" -eq 1 ]]; then
    echo
    echo "❌ FAIL (--strict)"
    verdict=1
    return 1
  fi

  echo
  echo "✅ OK (--warn)"
  return 0
}

run_diff_check() {
  local changed
  changed=$(vcs_diff_paths "$base_ref" "$head_ref")

  echo "═══ check-feature-freshness (diff $base_ref...$head_ref) ═══"

  if [[ -z "$changed" ]]; then
    echo "  aucun fichier modifie dans le diff"
    echo
    echo "✅ OK"
    return 0
  fi

  local failures
  failures=$(mktemp "${TMPDIR:-/tmp}/ai-context-freshness-diff.XXXXXX")
  trap 'rm -f "$failures"' RETURN

  local changed_docs
  changed_docs=$(printf '%s\n' "$changed" | while IFS= read -r rel; do
    if is_feature_doc_path "$rel"; then
      printf '%s\n' "$rel"
    fi
  done)

  local rel scope id feature_path coverers
  while IFS= read -r rel; do
    [[ -z "$rel" ]] && continue
    is_feature_doc_path "$rel" && continue
    path_in_coverage_scope "$rel" || continue

    coverers="$(blocking_coverers "$rel" "$changed_docs")" || true
    while IFS=$'\t' read -r scope id feature_path; do
      [[ -z "$scope" || -z "$id" || -z "$feature_path" ]] && continue
      if ! staged_has_doc_for_feature "$changed_docs" "$feature_path" "$scope" "$id"; then
        printf '%s\t%s/%s\t%s\n' "$rel" "$scope" "$id" "$feature_path" >> "$failures"
      fi
    done <<< "$coverers"
  done <<< "$changed"

  if [[ ! -s "$failures" ]]; then
    echo "  fichiers du diff couverts : OK"
    echo
    echo "✅ OK"
    return 0
  fi

  echo "  Features couvertes par du code modifie dans le diff sans fiche/worklog dans le meme diff :"
  sort -u "$failures" | while IFS=$'\t' read -r file feature feature_path; do
    echo "    - $feature ($feature_path) ← $file"
  done

  if [[ "$strict" -eq 1 ]]; then
    echo
    echo "❌ FAIL (--strict)"
    verdict=1
    return 1
  fi

  echo
  echo "✅ OK (--warn)"
  return 0
}

git_path_ts() {
  local path="$1"
  vcs_path_ts "$path"
}

git_path_ts_cached() {
  local path="$1"
  local cached ts
  if [[ -n "${ts_cache_file:-}" && -f "$ts_cache_file" ]]; then
    cached=$(awk -F '\t' -v p="$path" '$1 == p { print $2; found=1; exit } END { exit found ? 0 : 1 }' "$ts_cache_file" 2>/dev/null) && {
      echo "$cached"
      return 0
    }
  fi
  ts=$(git_path_ts "$path")
  [[ -z "$ts" ]] && ts=0
  if [[ -n "${ts_cache_file:-}" ]]; then
    printf '%s\t%s\n' "$path" "$ts" >> "$ts_cache_file"
  fi
  echo "$ts"
}

latest_doc_ts() {
  local feature_path="$1"
  local scope="$2"
  local id="$3"
  local max_ts=0
  local doc_path ts
  while IFS= read -r doc_path; do
    [[ -z "$doc_path" ]] && continue
    ts=$(git_path_ts_cached "$doc_path")
    [[ -z "$ts" ]] && ts=0
    if [[ "$ts" -gt "$max_ts" ]]; then
      max_ts="$ts"
    fi
  done < <(feature_doc_paths "$feature_path" "$scope" "$id")
  echo "$max_ts"
}

latest_code_ts_for_feature() {
  local scope="$1"
  local id="$2"
  local touch ts
  local touches=()

  while IFS= read -r touch; do
    [[ -z "$touch" ]] && continue
    touches+=("$touch")
  done < <(jq -r --arg scope "$scope" --arg id "$id" '
    .features[]
    | select(.scope == $scope and .id == $id)
    | .touches[]?
  ' "$index_file")

  if [[ -z "${touches[*]-}" ]]; then
    echo 0
    return 0
  fi

  ts=$(vcs_paths_latest_ts "${touches[@]}")
  [[ -z "$ts" ]] && ts=0
  echo "$ts"
}

run_history_check() {
  if [[ "$(vcs_provider)" != "git" ]]; then
    echo "═══ check-feature-freshness ═══"
    echo "  mode historique indisponible pour provider VCS '$(vcs_provider)'"
    echo "  utiliser : bash .ai/scripts/check-feature-freshness.sh --worktree --strict"
    echo
    echo "✅ OK (--warn)"
    return 0
  fi

  local stale
  stale=$(mktemp "${TMPDIR:-/tmp}/ai-context-stale.XXXXXX")
  ts_cache_file=$(mktemp "${TMPDIR:-/tmp}/ai-context-ts-cache.XXXXXX")
  trap 'rm -f "$stale" "$ts_cache_file"' RETURN

  local scope id feature_path doc_ts code_ts
  while IFS=$'\t' read -r scope id feature_path; do
    [[ -z "$scope" || -z "$id" || -z "$feature_path" ]] && continue
    doc_ts=$(latest_doc_ts "$feature_path" "$scope" "$id")
    code_ts=$(latest_code_ts_for_feature "$scope" "$id")
    [[ -z "$doc_ts" ]] && doc_ts=0
    [[ -z "$code_ts" ]] && code_ts=0

    if [[ "$code_ts" -gt "$doc_ts" ]]; then
      printf '%s/%s\t%s\t%s\t%s\n' "$scope" "$id" "$feature_path" "$code_ts" "$doc_ts" >> "$stale"
    fi
  done < <(jq -r '.features[] | [.scope, .id, .path] | @tsv' "$index_file")

  echo "═══ check-feature-freshness ═══"
  echo "  mode historique : compare uniquement l'historique Git committe"
  echo "  pour le prochain commit : bash .ai/scripts/check-feature-freshness.sh --staged --strict"

  if [[ ! -s "$stale" ]]; then
    echo "  aucune feature stale detectee"
    echo
    echo "✅ OK"
    return 0
  fi

  echo "  Features potentiellement stale (code plus recent que fiche/worklog) :"
  sort -u "$stale" | while IFS=$'\t' read -r feature feature_path code_ts doc_ts; do
    echo "    - $feature ($feature_path) code=$code_ts doc=$doc_ts"
  done

  if [[ "$strict" -eq 1 ]]; then
    echo
    echo "❌ FAIL (--strict)"
    verdict=1
    return 1
  fi

  echo
  echo "✅ OK (--warn)"
  return 0
}

if [[ "$diff_mode" -eq 1 ]]; then
  run_diff_check
elif [[ "$worktree_mode" -eq 1 ]]; then
  run_worktree_check
elif [[ "$staged_mode" -eq 1 ]]; then
  run_staged_check
else
  run_history_check
fi
