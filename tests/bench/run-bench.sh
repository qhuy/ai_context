#!/bin/bash
# run-bench.sh — Harnais de benchmark d'efficacité agent (ai_context).
#
# Initiative product/agent-efficacy-benchmark (P1). v1 MAINTAINER-ONLY.
# Mesure le taux de succès de tâche AVEC vs SANS ai_context, sur repos de
# référence, N runs. Voir docs/benchmarks/PROTOCOL.md.
#
# Usage :
#   bash tests/bench/run-bench.sh --self-check      # valide le plumbing, n'invoque PAS d'agent
#   AGENT_CMD='claude -p' BENCH_REPOS='/path/a /path/b' bash tests/bench/run-bench.sh
#
# Le runner n'embarque aucun agent : il appelle le seam $AGENT_CMD dans une
# copie de travail isolée. Le prompt de la tâche est fourni sur stdin.
#
# Config (env) :
#   AGENT_CMD          — commande agent (obligatoire pour un run réel)
#   BENCH_REPOS        — chemins de repos de référence, séparés par espaces
#   BENCH_N            — runs par (repo × tâche × condition), défaut 3
#   BENCH_TASKS        — dossier des tâches, défaut tests/bench/tasks
#   BENCH_AGENT_LABEL  — libellé consigné dans les rapports (évite de logger des secrets)
#   BENCH_MODEL        — identifiant explicite du modèle (legacy : non renseigné)
#   BENCH_RUNTIME_VERSION — version explicite du runtime/CLI (legacy : non renseignée)
#   BENCH_EXPERIMENT_KIND — system (défaut) ou equal-information
#   BENCH_REPORT_DIR   — dossier des rapports, défaut docs/benchmarks/reports
#   BENCH_RUN_DIR      — dossier des logs, défaut docs/benchmarks/runs/<stamp>
#                        si personnalisé, son basename doit rester BENCH_STAMP
#   BENCH_SEED         — seed de randomisation de la matrice, défaut epoch seconds
#   BENCH_KEEP_WORKDIR — 1 pour conserver les copies de travail temporaires
#   BENCH_TIMEOUT_SECONDS — budget partagé préparation/agent/notation, défaut 300
#   BENCH_ABLATE       — composants à retirer un par un (tests/bench/ablation.py) :
#                        liste séparée par des virgules ou `all` ; ajoute pour chacun
#                        les conditions minus-<c> et placebo-<c>. Vide : matrice
#                        with/without inchangée.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
evidence_script="$script_dir/evidence.py"
supervisor_script="$script_dir/process_supervisor.py"
ablation_script="$script_dir/ablation.py"

BENCH_N="${BENCH_N:-3}"
BENCH_TASKS="${BENCH_TASKS:-$script_dir/tasks}"
BENCH_SEED="${BENCH_SEED:-$(date +%s)}"
BENCH_STAMP="${BENCH_STAMP:-$(date +%Y-%m-%d-%H%M%S)}"
BENCH_AGENT_LABEL="${BENCH_AGENT_LABEL:-non renseigne}"
BENCH_MODEL="${BENCH_MODEL:-}"
BENCH_RUNTIME_VERSION="${BENCH_RUNTIME_VERSION:-}"
BENCH_EXPERIMENT_KIND="${BENCH_EXPERIMENT_KIND:-system}"
BENCH_REPORT_DIR="${BENCH_REPORT_DIR:-$repo_root/docs/benchmarks/reports}"
BENCH_RUN_DIR="${BENCH_RUN_DIR:-$repo_root/docs/benchmarks/runs/$BENCH_STAMP}"
BENCH_KEEP_WORKDIR="${BENCH_KEEP_WORKDIR:-0}"
BENCH_TIMEOUT_SECONDS="${BENCH_TIMEOUT_SECONDS:-300}"
BENCH_ABLATE="${BENCH_ABLATE:-}"
bench_conditions="with without"
n_conditions=2
mode="run"
[[ "${1:-}" == "--self-check" ]] && mode="self-check"
if [[ "${1:-}" == "--verify-evidence" ]]; then
  [[ -n "${2:-}" ]] || { echo "usage: $0 --verify-evidence <bundle-ou-manifest>" >&2; exit 2; }
  exec python3 "$evidence_script" verify "$2"
fi
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { sed -n '1,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }

fail=0
ok()   { printf "  \033[32m✓\033[0m %s\n" "$1"; }
ko()   { printf "  \033[31m✗\033[0m %s\n" "$1" >&2; fail=1; }
warn() { printf "  \033[33m⚠\033[0m %s\n" "$1" >&2; }

slugify() {
  printf "%s" "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/[^a-z0-9._-]+/-/g; s/^-+//; s/-+$//; s/^$/repo/'
}

path_hash() {
  printf "%s" "$1" | cksum | awk '{ print $1 }'
}

repo_slug_for() {
  local path="$1" name="$2"
  printf "%s-%s" "$(slugify "$name")" "$(path_hash "$path")"
}

json_escape() {
  printf "%s" "$1" \
    | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e $'s/\t/\\t/g'
}

display_path() {
  local path="$1"
  if [[ "$path" == "$repo_root" ]]; then
    printf "."
  elif [[ "$path" == "$repo_root/"* ]]; then
    printf "%s" "${path#$repo_root/}"
  elif [[ -n "${work_root:-}" && "$path" == "$work_root/"* ]]; then
    printf "<tmp>/%s" "${path#$work_root/}"
  elif [[ -n "${BENCH_REPORT_DIR:-}" && "$path" == "$BENCH_REPORT_DIR/"* ]]; then
    printf "%s/%s" "$(basename "$BENCH_REPORT_DIR")" "${path#$BENCH_REPORT_DIR/}"
  elif [[ -n "${BENCH_RUN_DIR:-}" && "$path" == "$BENCH_RUN_DIR/"* ]]; then
    printf "%s/%s" "$(basename "$BENCH_RUN_DIR")" "${path#$BENCH_RUN_DIR/}"
  else
    printf "%s" "$path"
  fi
}

resolved_target_path() {
  local target="$1" parent base resolved_parent
  parent="$(dirname "$target")"
  base="$(basename "$target")"
  resolved_parent="$(cd "$parent" 2>/dev/null && pwd -P)" || return 1
  printf "%s/%s" "$resolved_parent" "$base"
}

path_is_under() {
  local target="$1" prefix="$2" resolved prefix_resolved
  resolved="$(resolved_target_path "$target")" || return 1
  prefix_resolved="$(cd "$prefix" 2>/dev/null && pwd -P)" || return 1
  [[ "$resolved" == "$prefix_resolved" || "$resolved" == "$prefix_resolved/"* ]]
}

rm_target_is_safe() {
  local target="${1:-}" required_prefix="${2:-}" required_basename="${3:-}"
  local base resolved required_resolved

  [[ -n "$target" ]] || return 1
  [[ "$target" != "/" && "$target" != "." && "$target" != ".." ]] || return 1

  base="$(basename "$target")"
  [[ -n "$base" && "$base" != "/" && "$base" != "." && "$base" != ".." ]] || return 1

  resolved="$(resolved_target_path "$target")" || return 1
  [[ "$resolved" != "/" && "$resolved" != "$repo_root" && "$resolved" != "${HOME:-}" ]] || return 1
  [[ "$resolved" != "/tmp" && "$resolved" != "/private/tmp" && "$resolved" != "${TMPDIR:-/tmp}" ]] || return 1

  if [[ -n "$required_prefix" ]]; then
    required_resolved="$(cd "$required_prefix" 2>/dev/null && pwd -P)" || return 1
    [[ "$resolved" == "$required_resolved" || "$resolved" == "$required_resolved/"* ]] || return 1
  fi

  if [[ -n "$required_basename" ]]; then
    [[ "$base" == "$required_basename" ]] || return 1
  fi

  return 0
}

safe_rm_rf() {
  local target="$1" label="${2:-target}" required_prefix="${3:-}" required_basename="${4:-}"
  if ! rm_target_is_safe "$target" "$required_prefix" "$required_basename"; then
    ko "refus rm -rf dangereux ($label) : ${target:-<vide>}"
    return 1
  fi
  rm -rf "$target"
}

repo_ref_for() {
  basename "$1"
}

copy_repo() {
  local src="$1" dest="$2"
  mkdir -p "$dest"
  if command -v rsync >/dev/null 2>&1; then
    rsync -a --delete \
      --exclude '.git' \
      --exclude 'tests/bench' \
      --exclude 'docs/benchmarks/reports' \
      --exclude 'docs/benchmarks/runs' \
      "$src"/ "$dest"/
  else
    ( cd "$src" && tar \
        --exclude='.git' \
        --exclude='tests/bench' \
        --exclude='docs/benchmarks/reports' \
        --exclude='docs/benchmarks/runs' \
        -cf - . ) | ( cd "$dest" && tar -xf - )
  fi
}

# --- Découverte + validation des tâches (commune aux deux modes) ---
tasks=()
if [[ -d "$BENCH_TASKS" ]]; then
  BENCH_TASKS="$(cd "$BENCH_TASKS" && pwd)"
  while IFS= read -r d; do tasks+=("$d"); done \
    < <(find "$BENCH_TASKS" -mindepth 1 -maxdepth 1 -type d | sort)
fi

validate_tasks() {
  [[ ${#tasks[@]} -gt 0 ]] || { ko "aucune tâche sous $BENCH_TASKS"; return; }
  for t in "${tasks[@]}"; do
    local id; id="$(basename "$t")"
    [[ -f "$t/task.md" ]]    || ko "tâche $id : task.md manquant"
    if [[ -f "$t/check.sh" ]]; then
      [[ -x "$t/check.sh" ]] || ko "tâche $id : check.sh non exécutable (chmod +x)"
    else
      ko "tâche $id : check.sh (grader objectif) manquant"
    fi
    if [[ -f "$t/prepare.sh" ]]; then
      [[ -x "$t/prepare.sh" ]] || ko "tâche $id : prepare.sh non exécutable (chmod +x)"
    fi
  done
}

validate_n() {
  [[ "$BENCH_N" =~ ^[1-9][0-9]*$ ]] || ko "BENCH_N doit être un entier positif (reçu : $BENCH_N)"
}

validate_timeout() {
  [[ "$BENCH_TIMEOUT_SECONDS" =~ ^[1-9][0-9]*$ ]] || ko "BENCH_TIMEOUT_SECONDS doit être un entier positif (reçu : $BENCH_TIMEOUT_SECONDS)"
}

validate_stamp() {
  [[ "$BENCH_STAMP" =~ ^[A-Za-z0-9._-]+$ ]] || ko "BENCH_STAMP doit rester un nom de dossier simple (reçu : $BENCH_STAMP)"
}

validate_experiment_kind() {
  [[ "$BENCH_EXPERIMENT_KIND" == "system" || "$BENCH_EXPERIMENT_KIND" == "equal-information" ]] \
    || ko "BENCH_EXPERIMENT_KIND doit valoir system ou equal-information (reçu : $BENCH_EXPERIMENT_KIND)"
}

# Conditions d'ablation : la couche complète moins un composant (minus-<c>) ou
# avec ce composant remplacé par un témoin inerte (placebo-<c>).
validate_ablation() {
  python3 "$ablation_script" validate >/dev/null \
    || { ko "manifeste des composants invalide (tests/bench/ablation.py validate)"; return 0; }
  [[ -n "$BENCH_ABLATE" ]] || return 0
  local extra
  if extra="$(python3 "$ablation_script" conditions "$BENCH_ABLATE")" && [[ -n "$extra" ]]; then
    bench_conditions="with without $(printf '%s' "$extra" | tr '\n' ' ')"
    bench_conditions="${bench_conditions% }"
    n_conditions="$(printf '%s\n' $bench_conditions | wc -l | tr -d '[:space:]')"
  else
    ko "BENCH_ABLATE invalide : $BENCH_ABLATE"
  fi
}

ablation_components() {
  local condition
  for condition in $bench_conditions; do
    case "$condition" in placebo-*) printf '%s\n' "${condition#placebo-}" ;; esac
  done
}

validate_run_dir() {
  [[ "$(basename "$BENCH_RUN_DIR")" == "$BENCH_STAMP" ]] || ko "BENCH_RUN_DIR doit terminer par BENCH_STAMP (run dir : $BENCH_RUN_DIR ; stamp : $BENCH_STAMP)"
  path_is_under "$BENCH_RUN_DIR" "$repo_root/docs/benchmarks/runs" \
    || path_is_under "$BENCH_RUN_DIR" "${TMPDIR:-/tmp}" \
    || ko "BENCH_RUN_DIR doit être sous docs/benchmarks/runs ou sous TMPDIR (reçu : $BENCH_RUN_DIR)"
}

matrix_sort_with_tiebreak() {
  sort -k1,1n -k2,2n | cut -f3-
}

randomize_matrix() {
  local seed="$1"
  awk -v seed="$seed" 'BEGIN { srand(seed) } { printf "%.17g\t%d\t%s\n", rand(), NR, $0 }' \
    | matrix_sort_with_tiebreak
}

run_supervised() {
  python3 "$supervisor_script" "$@" &
  active_phase_supervisor=$!
  local supervisor_exit=0
  wait "$active_phase_supervisor" || supervisor_exit=$?
  active_phase_supervisor=""
  return "$supervisor_exit"
}

run_agent_command() {
  local workdir="$1" prompt_file="$2" stdout_log="$3" stderr_log="$4" task_id="$5" deadline="$6" agent_cmd="$7"
  run_supervised agent --deadline "$deadline" --workdir "$workdir" \
    --prompt "$prompt_file" --stdout "$stdout_log" --stderr "$stderr_log" --task-id "$task_id" "$agent_cmd"
}

run_task_command() {
  local phase="$1" log="$2"
  BENCH_PROMPT_FILE="$prompt_copy" BENCH_TASK_DIR="$task_path" \
    BENCH_TASK_ID="$task_id" BENCH_TASK_CLASS="$task_class" \
    BENCH_CONDITION="$condition" BENCH_RUN_INDEX="$run_index" \
    BENCH_REPO_NAME="$repo_name" BENCH_SOURCE_REPO="$repo_path" \
    BENCH_SOURCE_SNAPSHOT="$work_root/sources/$repo_slug" BENCH_WORKDIR="$workdir" \
    BENCH_EVIDENCE_DIR="$logdir" BENCH_SUPPORT_DIR="$evidence_bundle/inputs/support" \
    run_supervised task --deadline "$cell_deadline" --workdir "$workdir" \
      --stdout "$log" --stderr "$log" "$task_path/$phase.sh"
}

extract_tokens_used() {
  local log="$1"
  [[ -f "$log" ]] || { printf "NA"; return; }
  awk '
    BEGIN { seen = 0; value = "" }
    tolower($0) ~ /^[[:space:]]*tokens used[[:space:]]*$/ { seen = 1; next }
    seen {
      candidate = $0
      gsub(/[^0-9]/, "", candidate)
      if (candidate != "") {
        value = candidate
        seen = 0
      }
    }
    END {
      if (value == "") print "NA"
      else print value
    }
  ' "$log"
}

task_class_for() {
  local task_dir="$1" task_id="$2" class_file value
  class_file="$task_dir/task.class"
  if [[ -f "$class_file" ]]; then
    value="$(sed -n '1p' "$class_file" | tr -d '\r' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    value="${value//$'\t'/ }"
    if [[ -n "$value" ]]; then
      printf "%s" "$value"
      return
    fi
  fi
  printf "%s" "$task_id"
}

emit_token_class_delta_table() {
  local results_tsv="$1" repo_slug="$2"
  echo "| Classe | with n | with moy. | without n | without moy. | Δ tokens/run | Δ tokens/run % |"
  echo "|---|---:|---:|---:|---:|---:|---:|"
  awk -F '\t' -v repo="$repo_slug" '
    NR > 1 && $1 == repo && $12 ~ /^[0-9]+$/ {
      cls = ($17 != "" ? $17 : $4)
      count[cls SUBSEP $5] += 1
      total[cls SUBSEP $5] += $12
      classes[cls] = 1
    }
    END {
      for (cls in classes) {
        wc = count[cls SUBSEP "with"] + 0
        nc = count[cls SUBSEP "without"] + 0
        wt = total[cls SUBSEP "with"] + 0
        nt = total[cls SUBSEP "without"] + 0
        wm = wc ? wt / wc : 0
        nm = nc ? nt / nc : 0
        wms = wc ? sprintf("%.0f", wm) : "NA"
        nms = nc ? sprintf("%.0f", nm) : "NA"
        if (wc && nc) {
          delta = wm - nm
          delta_s = sprintf("%+.0f", delta)
          pct_s = nm ? sprintf("%+.1f%%", 100 * delta / nm) : "NA"
        } else {
          delta_s = "NA"
          pct_s = "NA"
        }
        printf "| `%s` | %d | %s | %d | %s | %s | %s |\n", cls, wc, wms, nc, nms, delta_s, pct_s
      }
    }
  ' "$results_tsv" | sort
}

emit_success_summary_table() {
  local results_tsv="$1" repo_slug="$2"
  echo "| Condition | Succès | Total | Taux | IC 95% Wilson |"
  echo "|---|---:|---:|---:|---:|"
  for condition in $bench_conditions; do
    awk -F '\t' -v repo="$repo_slug" -v condition="$condition" '
      function wilson_lo(success, total, z, phat, denom, center, half, value) {
        if (total <= 0) return 0
        z = 1.959963984540054
        phat = success / total
        denom = 1 + z * z / total
        center = (phat + z * z / (2 * total)) / denom
        half = z * sqrt((phat * (1 - phat) + z * z / (4 * total)) / total) / denom
        value = 100 * (center - half)
        return value < 0 ? 0 : value
      }
      function wilson_hi(success, total, z, phat, denom, center, half, value) {
        if (total <= 0) return 0
        z = 1.959963984540054
        phat = success / total
        denom = 1 + z * z / total
        center = (phat + z * z / (2 * total)) / denom
        half = z * sqrt((phat * (1 - phat) + z * z / (4 * total)) / total) / denom
        value = 100 * (center + half)
        return value > 100 ? 100 : value
      }
      NR > 1 && $1 == repo && $5 == condition { total += 1; success += $7 }
      END {
        rate = total ? (100 * success / total) : 0
        lo = wilson_lo(success, total)
        hi = wilson_hi(success, total)
        printf "| `%s` | %d | %d | %.1f%% | [%.1f%% ; %.1f%%] |\n", condition, success, total, rate, lo, hi
      }
    ' "$results_tsv"
  done
}

emit_success_delta_line() {
  local results_tsv="$1" repo_slug="$2" component
  emit_success_delta_pair "$results_tsv" "$repo_slug" with without
  for component in $(ablation_components); do
    emit_success_delta_pair "$results_tsv" "$repo_slug" with "placebo-$component"
    emit_success_delta_pair "$results_tsv" "$repo_slug" "placebo-$component" "minus-$component"
  done
}

emit_success_delta_pair() {
  local results_tsv="$1" repo_slug="$2" cond_a="$3" cond_b="$4"
  awk -F '\t' -v repo="$repo_slug" -v cond_a="$cond_a" -v cond_b="$cond_b" '
    function wilson_lo(success, total, z, phat, denom, center, half, value) {
      if (total <= 0) return 0
      z = 1.959963984540054
      phat = success / total
      denom = 1 + z * z / total
      center = (phat + z * z / (2 * total)) / denom
      half = z * sqrt((phat * (1 - phat) + z * z / (4 * total)) / total) / denom
      value = 100 * (center - half)
      return value < 0 ? 0 : value
    }
    function wilson_hi(success, total, z, phat, denom, center, half, value) {
      if (total <= 0) return 0
      z = 1.959963984540054
      phat = success / total
      denom = 1 + z * z / total
      center = (phat + z * z / (2 * total)) / denom
      half = z * sqrt((phat * (1 - phat) + z * z / (4 * total)) / total) / denom
      value = 100 * (center + half)
      return value > 100 ? 100 : value
    }
    NR > 1 && $1 == repo && $5 == cond_a { with_total += 1; with_success += $7 }
    NR > 1 && $1 == repo && $5 == cond_b { without_total += 1; without_success += $7 }
    END {
      with_rate = with_total ? (100 * with_success / with_total) : 0
      without_rate = without_total ? (100 * without_success / without_total) : 0
      with_lo = wilson_lo(with_success, with_total)
      with_hi = wilson_hi(with_success, with_total)
      without_lo = wilson_lo(without_success, without_total)
      without_hi = wilson_hi(without_success, without_total)
      delta = with_rate - without_rate
      delta_lo = with_lo - without_hi
      delta_hi = with_hi - without_lo
      printf "Δ succès (`%s` - `%s`) : **%.1f points** (IC 95%% approx. Newcombe : **[%.1f ; %.1f] points**).\n", cond_a, cond_b, delta, delta_lo, delta_hi
    }
  ' "$results_tsv"
}

is_agent_infra_error() {
  local log="$1"
  [[ -f "$log" ]] || return 1
  grep -Eiq "usage limit|purchase more credits|try again at|quota exceeded|too many requests|(^|[^[:digit:]])429([^[:digit:]]|$)|rate limit (exceeded|reached|hit)|rate-limited|rate limited|authentication failed|invalid api key|provider error|server error|service unavailable" "$log" \
    || is_agent_capacity_error "$log"
}

# Saturation du fournisseur : refus emis avant tout travail de l'agent.
# Chaque motif reprend un texte source, jamais un mot isole : le journal
# d'erreur recopie la consigne et un depot de billetterie parle de capacite.
# - "selected model is at capacity" : Codex CLI (ServerOverloaded,
#   codex-rs/protocol/src/error.rs), observe le 2026-11-23 ;
# - "flex capacity unavailable", "policy-restricted capacity" : autres
#   variantes du meme fichier Codex ;
# - "server_is_overloaded", "model is temporarily overloaded" : OpenAI, 503
#   (guides/error-codes) ; "overloaded_error", "api is temporarily
#   overloaded" : Anthropic, 529 (api/errors).
# Ecartes : les codes 503 et 529 seuls, et "experiencing high demand" (texte
# Codex d'une erreur serveur generique), qu'une consigne de billetterie peut
# contenir mot pour mot.
is_agent_capacity_error() {
  local log="$1"
  [[ -f "$log" ]] || return 1
  grep -Eiq "selected model is at capacity|flex capacity unavailable|policy-restricted capacity|server_is_overloaded|(model|api) is temporarily overloaded|overloaded_error" "$log"
}

failure_kind_for() {
  local agent_exit="$1" check_exit="$2" stderr_log="$3" prepare_exit="${4:-0}"
  if [[ "$prepare_exit" -ne 0 ]]; then
    if [[ "$prepare_exit" -eq 124 ]]; then printf "prepare_timeout"; else printf "prepare_error"; fi
  elif [[ "$agent_exit" -eq 0 && "$check_exit" -eq 0 ]]; then
    printf "none"
  elif [[ "$check_exit" -eq 3 ]]; then
    # Une vérité terrain invalide ne devient pas un échec de tâche lorsque
    # l'agent échoue lui aussi : aucune cellule de ce type ne constitue preuve.
    printf "task_invalid"
  elif [[ "$agent_exit" -eq 124 ]]; then
    printf "timeout"
  elif [[ "$check_exit" -eq 124 ]]; then
    printf "check_timeout"
  elif [[ "$agent_exit" -ne 0 ]] && is_agent_infra_error "$stderr_log"; then
    printf "agent_infra_error"
  elif [[ "$agent_exit" -ne 0 ]]; then
    printf "agent_error"
  elif [[ "$check_exit" -ne 0 ]]; then
    printf "task_fail"
  else
    printf "unknown"
  fi
}

# --- Conditions : dépouiller la couche ai_context pour 'without' ---
# Les déclarations de hooks sont retirées ensuite par `ablation.py strip-hooks`.
strip_ai_context() {
  local dir="$1"
  ( cd "$dir" && rm -rf .ai .docs AGENTS.md CLAUDE.md \
      .agents .claude/skills .github/copilot-instructions.md .cursor 2>/dev/null || true )
}

echo "═══ run-bench ($mode) ═══"
validate_tasks
validate_n
validate_timeout
validate_stamp
validate_run_dir
validate_experiment_kind
validate_ablation

if [[ "$mode" == "self-check" ]]; then
  # Repos : présence seulement (optionnels en self-check).
  repos=()
  if [[ -n "${BENCH_REPOS:-}" ]]; then
    # shellcheck disable=SC2206
    repos=( ${BENCH_REPOS} )
    for r in "${repos[@]}"; do
      [[ -d "$r" ]] && ok "repo présent : $r" || ko "repo introuvable : $r"
    done
  else
    warn "BENCH_REPOS non défini (requis pour un run réel)"
  fi
  [[ -n "${AGENT_CMD:-}" ]] && ok "AGENT_CMD défini" || warn "AGENT_CMD non défini (requis pour un run réel)"

  # Matrice qui SERAIT exécutée.
  n_repos=${#repos[@]}; [[ $n_repos -eq 0 ]] && n_repos=0
  total=$(( n_repos * ${#tasks[@]} * n_conditions * BENCH_N ))
  echo "  matrice : ${n_repos} repo(s) × ${#tasks[@]} tâche(s) × ${n_conditions} conditions × N=${BENCH_N} = ${total} runs"
  [[ -z "$BENCH_ABLATE" ]] || echo "  conditions : $bench_conditions"
  parser_probe="$(mktemp)"
  printf "noise\ntokens used\n46\342\200\257684\n" > "$parser_probe"
  [[ "$(extract_tokens_used "$parser_probe")" == "46684" ]] && ok "parseur tokens" || ko "parseur tokens"
  printf "tokens used\n1\nnoise\ntokens used\n46,684\n" > "$parser_probe"
  [[ "$(extract_tokens_used "$parser_probe")" == "46684" ]] && ok "parseur tokens dernier bloc" || ko "parseur tokens dernier bloc"
  task_class_probe="$(mktemp -d)"
  printf "contextual\n" > "$task_class_probe/task.class"
  [[ "$(task_class_for "$task_class_probe" "fallback-id")" == "contextual" ]] && ok "classe tâche explicite" || ko "classe tâche explicite"
  printf "\n" > "$task_class_probe/task.class"
  [[ "$(task_class_for "$task_class_probe" "fallback-id")" == "fallback-id" ]] && ok "classe tâche fallback id" || ko "classe tâche fallback id"
  safe_rm_rf "$task_class_probe" "self-check task class" "${TMPDIR:-/tmp}"
  token_delta_probe="$(mktemp)"
  printf "repo_slug\trepo_name\trepo_ref\ttask_id\tcondition\trun_index\tsuccess\tfailure_kind\tagent_exit\tcheck_exit\tduration_seconds\ttokens_used\tworkdir\tstdout_log\tstderr_log\tcheck_log\ttask_class\n" > "$token_delta_probe"
  printf "repo-a\tRepo A\tref\t0001\twith\t1\t1\tnone\t0\t0\t1\t46684\t<tmp>\tstdout\tstderr\tcheck\ttrivial\n" >> "$token_delta_probe"
  printf "repo-a\tRepo A\tref\t0001\twithout\t1\t1\tnone\t0\t0\t1\t11989\t<tmp>\tstdout\tstderr\tcheck\ttrivial\n" >> "$token_delta_probe"
  printf "repo-a\tRepo A\tref\t0002\twith\t1\t1\tnone\t0\t0\t1\t35873\t<tmp>\tstdout\tstderr\tcheck\tcontextual\n" >> "$token_delta_probe"
  printf "repo-a\tRepo A\tref\t0002\twithout\t1\t0\ttask_fail\t0\t1\t1\t60495\t<tmp>\tstdout\tstderr\tcheck\tcontextual\n" >> "$token_delta_probe"
  token_delta_out="$(emit_token_class_delta_table "$token_delta_probe" "repo-a")"
  printf "%s\n" "$token_delta_out" | grep -Fq '| `trivial` | 1 | 46684 | 1 | 11989 | +34695 | +289.4% |' \
    && ok "delta tokens classe trivial" \
    || ko "delta tokens classe trivial"
  printf "%s\n" "$token_delta_out" | grep -Fq '| `contextual` | 1 | 35873 | 1 | 60495 | -24622 | -40.7% |' \
    && ok "delta tokens classe contextual" \
    || ko "delta tokens classe contextual"
  rm -f "$token_delta_probe"
  success_ci_probe="$(mktemp)"
  printf "repo_slug\trepo_name\trepo_ref\ttask_id\tcondition\trun_index\tsuccess\tfailure_kind\tagent_exit\tcheck_exit\tduration_seconds\ttokens_used\tworkdir\tstdout_log\tstderr_log\tcheck_log\ttask_class\n" > "$success_ci_probe"
  run_index=1
  while [[ "$run_index" -le 12 ]]; do
    printf "repo-a\tRepo A\tref\t0001\twith\t%s\t1\tnone\t0\t0\t1\t100\t<tmp>\tstdout\tstderr\tcheck\ttrivial\n" "$run_index" >> "$success_ci_probe"
    if [[ "$run_index" -le 8 ]]; then success_value=1; failure_kind=none; check_exit=0; else success_value=0; failure_kind=task_fail; check_exit=1; fi
    printf "repo-a\tRepo A\tref\t0001\twithout\t%s\t%s\t%s\t0\t%s\t1\t100\t<tmp>\tstdout\tstderr\tcheck\ttrivial\n" "$run_index" "$success_value" "$failure_kind" "$check_exit" >> "$success_ci_probe"
    run_index=$((run_index + 1))
  done
  success_ci_table="$(emit_success_summary_table "$success_ci_probe" "repo-a")"
  success_ci_delta="$(emit_success_delta_line "$success_ci_probe" "repo-a")"
  printf "%s\n" "$success_ci_table" | grep -Fq '| `with` | 12 | 12 | 100.0% | [75.8% ; 100.0%] |' \
    && ok "IC Wilson succès with" \
    || ko "IC Wilson succès with"
  printf "%s\n" "$success_ci_table" | grep -Fq '| `without` | 8 | 12 | 66.7% | [39.1% ; 86.2%] |' \
    && ok "IC Wilson succès without" \
    || ko "IC Wilson succès without"
  printf "%s\n" "$success_ci_delta" | grep -Fq 'Δ succès (`with` - `without`) : **33.3 points** (IC 95% approx. Newcombe : **[-10.4 ; 60.9] points**).' \
    && ok "IC Newcombe delta succès" \
    || ko "IC Newcombe delta succès"
  rm -f "$success_ci_probe"
  printf "ERROR: You've hit your usage limit. Visit https://chatgpt.com/codex/settings/usage to purchase more credits.\n" > "$parser_probe"
  is_agent_infra_error "$parser_probe" && ok "classification erreur infra agent" || ko "classification erreur infra agent"
  [[ "$(failure_kind_for 1 1 "$parser_probe")" == "agent_infra_error" ]] && ok "failure_kind infra agent" || ko "failure_kind infra agent"
  printf "ERROR: Selected model is at capacity. Please try a different model.\nERROR: Selected model is at capacity. Please try a different model.\n" > "$parser_probe"
  is_agent_infra_error "$parser_probe" && ok "classification saturation modèle (Codex)" || ko "classification saturation modèle (Codex)"
  [[ "$(failure_kind_for 1 1 "$parser_probe")" == "agent_infra_error" ]] && ok "failure_kind saturation modèle" || ko "failure_kind saturation modèle"
  for capacity_line in \
    'Flex capacity unavailable.' \
    'Policy-restricted capacity is unavailable. Please try again later.' \
    'The API is temporarily overloaded.' \
    '{"error":{"message":"The requested model is temporarily overloaded.","type":"service_unavailable_error","code":"server_is_overloaded"}}' \
    'API Error: 529 {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}'; do
    printf "%s\n" "$capacity_line" > "$parser_probe"
    is_agent_infra_error "$parser_probe" && ok "classification saturation : ${capacity_line:0:32}" || ko "classification saturation : ${capacity_line:0:32}"
  done
  printf "contenu repo: auth, secrets, rate limiting et provisioning\n" > "$parser_probe"
  [[ "$(failure_kind_for 0 1 "$parser_probe")" == "task_fail" ]] && ok "failure_kind task_fail malgré contenu infra" || ko "failure_kind task_fail malgré contenu infra"
  # Contenu de dépôt recopié dans le journal d'un agent en échec : ni la capacité
  # d'une tribune, ni une surcharge de méthode, ni un nombre 503/529 ne sont une
  # saturation du fournisseur.
  printf "%s\n" "consigne: la tribune nord est at capacity, capacity of the venue = 529 places" \
    "le stade a 503 places, the venue was overloaded, overloaded method resolution" \
    "user: Update the booking page text: We are experiencing high demand for tickets." \
    "the ticketing server is temporarily overloaded during sales" \
    "contenu repo: auth, secrets, rate limiting et provisioning" > "$parser_probe"
  is_agent_infra_error "$parser_probe" && ko "pas de saturation sur contenu métier" || ok "pas de saturation sur contenu métier"
  [[ "$(failure_kind_for 1 1 "$parser_probe")" == "agent_error" ]] && ok "failure_kind agent_error malgré contenu capacité" || ko "failure_kind agent_error malgré contenu capacité"
  [[ "$(failure_kind_for 0 3 "$parser_probe")" == "task_invalid" ]] && ok "failure_kind task_invalid (check exit 3)" || ko "failure_kind task_invalid (check exit 3)"
  rm -f "$parser_probe"
  rm_target_is_safe "" && ko "garde rm -rf cible vide" || ok "garde rm -rf cible vide"
  rm_target_is_safe "/" && ko "garde rm -rf racine" || ok "garde rm -rf racine"
  rm_guard_parent="$(mktemp -d)"
  rm_guard_target="$rm_guard_parent/$BENCH_STAMP"
  mkdir -p "$rm_guard_target"
  touch "$rm_guard_target/probe"
  rm_target_is_safe "$rm_guard_parent/not-$BENCH_STAMP" "$rm_guard_parent" "$BENCH_STAMP" \
    && ko "garde BENCH_RUN_DIR impose le stamp" \
    || ok "garde BENCH_RUN_DIR impose le stamp"
  safe_rm_rf "$rm_guard_target" "self-check rm guard" "$rm_guard_parent" "$BENCH_STAMP"
  [[ ! -e "$rm_guard_target" ]] && ok "safe_rm_rf supprime une cible autorisée" || ko "safe_rm_rf supprime une cible autorisée"
  rmdir "$rm_guard_parent" 2>/dev/null || true
  matrix_probe="$(mktemp)"
  printf "0.1\t2\tsecond\n0.1\t1\tfirst\n0.2\t3\tthird\n" | matrix_sort_with_tiebreak > "$matrix_probe"
  [[ "$(tr '\n' ' ' < "$matrix_probe")" == "first second third " ]] \
    && ok "tie-break matrice déterministe" \
    || ko "tie-break matrice déterministe"
  rm -f "$matrix_probe"
  echo
  if [[ "$fail" -eq 0 ]]; then echo "✅ self-check OK (plumbing valide ; aucun agent invoqué)"; exit 0
  else echo "❌ self-check FAIL"; exit 1; fi
fi

# --- Run réel ---
# La supervision de groupes POSIX est requise pour arrêter tous les écrivains
# avant scellement. Windows natif doit utiliser un environnement POSIX (ex. WSL).
python3 -c 'import os, sys; sys.exit(0 if hasattr(os, "killpg") else 1)' \
  || { ko "exécution requiert les groupes de processus POSIX (Linux/macOS/WSL)"; exit 1; }
# Le budget partagé compare time.monotonic() entre processus ; sur macOS,
# cette origine n'est commune que depuis Python 3.10.
python3 -c 'import sys; sys.exit(1 if sys.platform == "darwin" and sys.version_info < (3, 10) else 0)' \
  || { ko "macOS requiert Python 3.10 ou supérieur pour le budget partagé"; exit 1; }
[[ -n "${AGENT_CMD:-}" ]]   || { ko "AGENT_CMD requis pour un run réel"; }
[[ -n "${BENCH_REPOS:-}" ]] || { ko "BENCH_REPOS requis pour un run réel"; }
[[ "$fail" -eq 0 ]] || { echo "❌ run impossible (config incomplète) — voir --self-check"; exit 1; }

# shellcheck disable=SC2206
repos=( ${BENCH_REPOS} )
for r in "${repos[@]}"; do
  [[ -d "$r" ]] && ok "repo présent : $r" || ko "repo introuvable : $r"
  if [[ "${BENCH_REQUIRE_REPRODUCIBLE:-0}" == "1" && -d "$r" ]]; then
    git -C "$r" rev-parse --verify HEAD >/dev/null 2>&1 \
      || ko "mode reproductible : HEAD Git illisible pour $r"
    [[ -z "$(git -C "$r" status --porcelain 2>/dev/null)" ]] \
      || ko "mode reproductible : checkout source sale refusé pour $r"
  fi
done
[[ "$fail" -eq 0 ]] || { echo "❌ run impossible (config incomplète) — voir --self-check"; exit 1; }

final_results_tsv="$BENCH_REPORT_DIR/$BENCH_STAMP-results.tsv"
final_results_jsonl="$BENCH_REPORT_DIR/$BENCH_STAMP-results.jsonl"
if [[ -e "$BENCH_RUN_DIR" || -e "$final_results_tsv" || -e "$final_results_jsonl" ]] \
  || compgen -G "$BENCH_REPORT_DIR/$BENCH_STAMP-*.md" >/dev/null; then
  ko "stamp déjà publié : refus d'écraser les preuves $BENCH_STAMP"
  exit 1
fi

mkdir -p "$BENCH_REPORT_DIR" "$(dirname "$BENCH_RUN_DIR")"
if ! mkdir "$BENCH_RUN_DIR"; then
  ko "impossible de réserver atomiquement le bundle $BENCH_RUN_DIR"
  exit 1
fi
mkdir -p "$BENCH_RUN_DIR/cells" "$BENCH_RUN_DIR/reports"
mkdir -p "$BENCH_RUN_DIR/inputs/support" "$BENCH_RUN_DIR/inputs/tasks"
evidence_bundle="$(cd "$BENCH_RUN_DIR" && pwd)"
work_root="$(mktemp -d "${TMPDIR:-/tmp}/ai-context-bench.XXXXXX")"
run_status="partial"
active_phase_supervisor=""
cleanup() {
  if [[ "$BENCH_KEEP_WORKDIR" == "1" ]]; then
    warn "copies de travail conservées : $work_root"
  else
    safe_rm_rf "$work_root" "work_root" "${TMPDIR:-/tmp}"
  fi
}
finish_run() {
  local exit_code="$1" manifest_status="$run_status" seal_exit=0
  trap - EXIT INT TERM
  if [[ "$manifest_status" == "complete" && "$exit_code" -ne 0 ]]; then manifest_status="invalid"; fi
  if [[ -f "$BENCH_RUN_DIR/run-metadata.json" && ! -e "$BENCH_RUN_DIR/manifest.json" ]]; then
    python3 "$evidence_script" manifest \
      --bundle "$BENCH_RUN_DIR" --status "$manifest_status" --exit-code "$exit_code" \
      || seal_exit=$?
  fi
  if [[ "$seal_exit" -ne 0 ]]; then
    warn "manifeste de preuve non scellé (code $seal_exit)"
    [[ "$exit_code" -ne 0 ]] || exit_code=3
  fi
  cleanup
  exit "$exit_code"
}
interrupt_run() {
  local signal_name="$1" exit_code="$2"
  run_status="interrupted"
  trap - INT TERM
  if [[ -n "$active_phase_supervisor" ]]; then
    kill -s "$signal_name" "$active_phase_supervisor" 2>/dev/null || true
    wait "$active_phase_supervisor" 2>/dev/null || true
    active_phase_supervisor=""
  fi
  exit "$exit_code"
}
trap 'finish_run $?' EXIT
trap 'interrupt_run INT 130' INT
trap 'interrupt_run TERM 143' TERM

results_tsv="$BENCH_RUN_DIR/results.tsv"
results_jsonl="$BENCH_RUN_DIR/results.jsonl"
matrix_file="$BENCH_RUN_DIR/matrix.tsv"
execution_matrix="$work_root/execution-matrix.tsv"
: > "$results_jsonl"
printf "repo_slug\trepo_name\trepo_ref\ttask_id\tcondition\trun_index\tsuccess\tfailure_kind\tagent_exit\tcheck_exit\tduration_seconds\ttokens_used\tworkdir\tstdout_log\tstderr_log\tcheck_log\ttask_class\n" > "$results_tsv"
printf "repo_slug\trepo_name\trepo_ref\tgit_sha\tcontent_sha256\n" > "$BENCH_RUN_DIR/sources.tsv"
printf "task_id\ttask_class\tprompt_sha256\tcheck_sha256\tprepare_sha256\tcheck_executable\tprepare_executable\tclass_sha256\n" > "$BENCH_RUN_DIR/tasks.tsv"
printf "path\tsha256\texecutable\n" > "$BENCH_RUN_DIR/support.tsv"

python3 "$evidence_script" metadata \
  --output "$BENCH_RUN_DIR/run-metadata.json" \
  --stamp "$BENCH_STAMP" --experiment-kind "$BENCH_EXPERIMENT_KIND" \
  --agent-label "$BENCH_AGENT_LABEL" --model "$BENCH_MODEL" \
  --runtime-version "$BENCH_RUNTIME_VERSION" --n "$BENCH_N" \
  --seed "$BENCH_SEED" --timeout-seconds "$BENCH_TIMEOUT_SECONDS" \
  --runner "$script_dir/run-bench.sh"
[[ -n "$BENCH_MODEL" ]] || warn "BENCH_MODEL non défini : run legacy, modèle non rapporté"
[[ -n "$BENCH_RUNTIME_VERSION" ]] || warn "BENCH_RUNTIME_VERSION non défini : run legacy, runtime non rapporté"

while IFS= read -r support_file; do
  executable=0; [[ ! -x "$support_file" ]] || executable=1
  printf "%s\t%s\t%s\n" "$(basename "$support_file")" "$(python3 "$evidence_script" hash "$support_file")" "$executable" \
    >> "$BENCH_RUN_DIR/support.tsv"
  cp "$support_file" "$BENCH_RUN_DIR/inputs/support/$(basename "$support_file")"
done < <(find "$script_dir" -maxdepth 1 -type f \( -name '*.py' -o -name 'run-bench.sh' \) \
  ! -name 'test_*.py' | sort)
# Keep the checker independent from the mutable support path exposed to tasks.
cp "$evidence_bundle/inputs/support/evidence.py" "$work_root/evidence.py"
evidence_script="$work_root/evidence.py"
supervisor_script="$evidence_bundle/inputs/support/process_supervisor.py"
ablation_script="$evidence_bundle/inputs/support/ablation.py"

for t in "${tasks[@]}"; do
  task_id="$(basename "$t")"
  task_class="$(task_class_for "$t" "$task_id")"
  prompt_hash="$(python3 "$evidence_script" hash "$t/task.md")"
  check_hash="$(python3 "$evidence_script" hash "$t/check.sh")"
  prepare_hash=""
  prepare_executable=""
  class_hash=""
  [[ ! -f "$t/prepare.sh" ]] || prepare_hash="$(python3 "$evidence_script" hash "$t/prepare.sh")"
  [[ ! -f "$t/prepare.sh" ]] || prepare_executable=1
  [[ ! -f "$t/task.class" ]] || class_hash="$(python3 "$evidence_script" hash "$t/task.class")"
  printf "%s\t%s\t%s\t%s\t%s\t1\t%s\t%s\n" "$task_id" "$task_class" "$prompt_hash" "$check_hash" "$prepare_hash" "$prepare_executable" "$class_hash" \
    >> "$BENCH_RUN_DIR/tasks.tsv"
  mkdir -p "$BENCH_RUN_DIR/inputs/tasks/$task_id"
  cp "$t/task.md" "$t/check.sh" "$BENCH_RUN_DIR/inputs/tasks/$task_id/"
  [[ ! -f "$t/task.class" ]] || cp "$t/task.class" "$BENCH_RUN_DIR/inputs/tasks/$task_id/task.class"
  [[ ! -f "$t/prepare.sh" ]] || cp "$t/prepare.sh" "$BENCH_RUN_DIR/inputs/tasks/$task_id/prepare.sh"
done

# Figer chaque entrée une seule fois : toutes les cellules d'un repo partent des
# mêmes octets, même si le checkout source change pendant une longue campagne.
mkdir -p "$work_root/sources"
for r in "${repos[@]}"; do
  repo_name="$(basename "$r")"
  repo_slug="$(repo_slug_for "$r" "$repo_name")"
  repo_ref="$(repo_ref_for "$r")"
  source_snapshot="$work_root/sources/$repo_slug"
  copy_repo "$r" "$source_snapshot"
  source_sha="$(git -C "$r" rev-parse HEAD 2>/dev/null || printf 'NO_GIT_HEAD')"
  source_fingerprint="$(python3 "$evidence_script" hash "$source_snapshot")"
  printf "%s\t%s\t%s\t%s\t%s\n" "$repo_slug" "$repo_name" "$repo_ref" "$source_sha" "$source_fingerprint" \
    >> "$BENCH_RUN_DIR/sources.tsv"
done

for r in "${repos[@]}"; do
  for t in "${tasks[@]}"; do
    task_id="$(basename "$t")"
    for condition in $bench_conditions; do
      run_index=1
      while [[ "$run_index" -le "$BENCH_N" ]]; do
        printf "%s\t%s\t%s\t%s\n" "$r" "$t" "$condition" "$run_index"
        run_index=$((run_index + 1))
      done
    done
  done
done \
  | randomize_matrix "$BENCH_SEED" > "$execution_matrix"

printf "repo_slug\trepo_name\trepo_ref\ttask_id\tcondition\trun_index\tcell_slug\n" > "$matrix_file"
while IFS=$'\t' read -r repo_path task_path condition run_index; do
  repo_name="$(basename "$repo_path")"
  repo_slug="$(repo_slug_for "$repo_path" "$repo_name")"
  task_id="$(basename "$task_path")"
  cell_slug="$(slugify "$repo_slug-$task_id-$condition-$run_index")"
  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$repo_slug" "$repo_name" "$(repo_ref_for "$repo_path")" "$task_id" "$condition" "$run_index" "$cell_slug" \
    >> "$matrix_file"
done < "$execution_matrix"

echo "  run réel : ${#repos[@]} repo(s) × ${#tasks[@]} tâche(s) × ${n_conditions} conditions × N=$BENCH_N"
[[ -z "$BENCH_ABLATE" ]] || echo "  conditions : $bench_conditions"
echo "  seed : $BENCH_SEED"
echo "  agent : $BENCH_AGENT_LABEL"
echo "  modèle : ${BENCH_MODEL:-non rapporté}"
echo "  runtime : ${BENCH_RUNTIME_VERSION:-non rapporté}"
echo "  expérience : $BENCH_EXPERIMENT_KIND"
echo "  timeout : ${BENCH_TIMEOUT_SECONDS}s"
echo "  rapports : $BENCH_REPORT_DIR"
echo "  logs : $BENCH_RUN_DIR"

abort_requested=0
while IFS=$'\t' read -r repo_path task_path condition run_index; do
  repo_name="$(basename "$repo_path")"
  repo_slug="$(repo_slug_for "$repo_path" "$repo_name")"
  repo_ref="$(repo_ref_for "$repo_path")"
  task_id="$(basename "$task_path")"
  task_path="$evidence_bundle/inputs/tasks/$task_id"
  task_class="$(task_class_for "$task_path" "$task_id")"
  cell_slug="$(slugify "$repo_slug-$task_id-$condition-$run_index")"
  workdir="$work_root/$cell_slug/work"
  logdir="$evidence_bundle/cells/$cell_slug"
  stdout_log="$logdir/agent.stdout.log"
  stderr_log="$logdir/agent.stderr.log"
  check_log="$logdir/check.log"
  prepare_log="$logdir/prepare.log"
  prompt_copy="$logdir/prompt.md"
  workdir_ref="$(display_path "$workdir")"
  stdout_log_ref="$(display_path "$stdout_log")"
  stderr_log_ref="$(display_path "$stderr_log")"
  check_log_ref="$(display_path "$check_log")"
  mkdir "$logdir"
  cp "$task_path/task.md" "$prompt_copy"
  : > "$stdout_log"; : > "$stderr_log"; : > "$check_log"; : > "$prepare_log"

  printf "  ▶ %s / %s / %s / run %s\n" "$repo_name" "$task_id" "$condition" "$run_index"
  copy_repo "$work_root/sources/$repo_slug" "$workdir"
  [[ "$condition" == "without" ]] && strip_ai_context "$workdir"
  case "$condition" in
    without|minus-*|placebo-*)
      if [[ "$condition" == "without" ]]; then
        # Sans `.ai/`, les hooks déclarés appelleraient des scripts absents.
        python3 "$ablation_script" strip-hooks "$workdir" >> "$prepare_log"
      else
        python3 "$ablation_script" apply "$workdir" "$condition" >> "$prepare_log"
      fi
      if ! python3 "$ablation_script" check-wiring "$workdir" >> "$prepare_log" 2>&1; then
        echo "❌ $condition : un hook déclaré appelle un script absent de la copie (voir prepare.log de $cell_slug)" >&2
        exit 1
      fi
      ;;
  esac

  start_ts="$(date +%s)"
  cell_deadline="$(python3 "$supervisor_script" deadline "$BENCH_TIMEOUT_SECONDS")"
  prepare_exit=0
  input_mismatch=0
  set +e
  python3 "$evidence_script" check-inputs "$evidence_bundle" >> "$prepare_log" 2>&1 || input_mismatch=1
  if [[ "$input_mismatch" -eq 0 && -f "$task_path/prepare.sh" ]]; then
    run_task_command prepare "$prepare_log"
    prepare_exit=$?
  fi
  python3 "$evidence_script" check-inputs "$evidence_bundle" >> "$prepare_log" 2>&1 || input_mismatch=1
  [[ "$input_mismatch" -eq 0 ]] || prepare_exit=3

  if [[ "$prepare_exit" -eq 0 ]]; then
    run_agent_command "$workdir" "$prompt_copy" "$stdout_log" "$stderr_log" "$task_id" "$cell_deadline" "$AGENT_CMD"
    agent_exit=$?
    python3 "$evidence_script" check-inputs "$evidence_bundle" >> "$check_log" 2>&1 || input_mismatch=1
    if [[ "$input_mismatch" -ne 0 ]]; then
      check_exit=3
    elif [[ "$agent_exit" -eq 124 ]]; then
      check_exit=125
      printf "Agent deadline exceeded; grader skipped\n" >> "$check_log"
    else
      run_task_command check "$check_log"
      check_exit=$?
    fi
    python3 "$evidence_script" check-inputs "$evidence_bundle" >> "$check_log" 2>&1 || input_mismatch=1
    [[ "$input_mismatch" -eq 0 ]] || check_exit=3
  else
    agent_exit=125
    check_exit=125
    printf "prepare.sh failed with exit %s; agent and grader were not invoked\n" "$prepare_exit" >> "$check_log"
  fi
  set -e
  end_ts="$(date +%s)"
  duration=$((end_ts - start_ts))
  tokens_used="$(extract_tokens_used "$stderr_log")"
  failure_kind="$(failure_kind_for "$agent_exit" "$check_exit" "$stderr_log" "$prepare_exit")"
  [[ "$input_mismatch" -eq 0 ]] || failure_kind="input_mismatch"

  success=0
  if [[ "$agent_exit" -eq 0 && "$check_exit" -eq 0 ]]; then
    success=1
    ok "$repo_name / $task_id / $condition / run $run_index"
  else
    warn "$repo_name / $task_id / $condition / run $run_index FAIL (agent=$agent_exit check=$check_exit)"
  fi

  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$repo_slug" "$repo_name" "$repo_ref" "$task_id" "$condition" "$run_index" \
    "$success" "$failure_kind" "$agent_exit" "$check_exit" "$duration" "$tokens_used" "$workdir_ref" "$stdout_log_ref" "$stderr_log_ref" "$check_log_ref" "$task_class" \
    >> "$results_tsv"

  if [[ "$tokens_used" == "NA" ]]; then
    tokens_json="null"
  else
    tokens_json="$tokens_used"
  fi
  printf '{"stamp":"%s","repo_slug":"%s","repo_name":"%s","repo_ref":"%s","task_id":"%s","task_class":"%s","condition":"%s","run_index":%s,"success":%s,"failure_kind":"%s","agent_exit":%s,"check_exit":%s,"duration_seconds":%s,"tokens_used":%s,"stdout_log":"%s","stderr_log":"%s","check_log":"%s"}\n' \
    "$(json_escape "$BENCH_STAMP")" "$(json_escape "$repo_slug")" "$(json_escape "$repo_name")" "$(json_escape "$repo_ref")" \
    "$(json_escape "$task_id")" "$(json_escape "$task_class")" "$(json_escape "$condition")" "$run_index" "$success" "$(json_escape "$failure_kind")" "$agent_exit" "$check_exit" "$duration" \
    "$tokens_json" "$(json_escape "$stdout_log_ref")" "$(json_escape "$stderr_log_ref")" "$(json_escape "$check_log_ref")" \
    >> "$results_jsonl"
  if [[ "$prepare_exit" -ne 0 ]]; then
    warn "run invalidé : prepare.sh a échoué ; matrice interrompue avant invocation agent"
    abort_requested=1
    break
  fi
done < "$execution_matrix"

infra_errors="$(awk -F '\t' 'NR > 1 && $8 == "agent_infra_error" { count += 1 } END { print count + 0 }' "$results_tsv")"
invalid_cells="$(awk -F '\t' 'NR > 1 && ($8 == "task_invalid" || $8 == "check_timeout" || $8 == "input_mismatch") { count += 1 } END { print count + 0 }' "$results_tsv")"
run_exit=0
invalid_reason=""
if [[ "$abort_requested" -ne 0 ]]; then
  run_status="invalid"
  run_exit=2
  invalid_reason="préparation de cellule en échec"
elif [[ "$infra_errors" -gt 0 ]]; then
  run_status="invalid"
  run_exit=2
  invalid_reason="$infra_errors erreur(s) infra agent détectée(s)"
elif [[ "$invalid_cells" -gt 0 ]]; then
  run_status="invalid"
  run_exit=2
  invalid_reason="$invalid_cells cellule(s) task_invalid"
else
  run_status="complete"
fi

report_files=()
while IFS= read -r repo_slug; do
  [[ -n "$repo_slug" ]] || continue
  report="$BENCH_RUN_DIR/reports/$BENCH_STAMP-$repo_slug.md"
  published_report="$BENCH_REPORT_DIR/$BENCH_STAMP-$repo_slug.md"
  repo_name="$(awk -F '\t' -v repo="$repo_slug" 'NR > 1 && $1 == repo { print $2; exit }' "$results_tsv")"
  repo_ref="$(awk -F '\t' -v repo="$repo_slug" 'NR > 1 && $1 == repo { print $3; exit }' "$results_tsv")"

  {
    echo "# Benchmark agent — $repo_name"
    echo
    if [[ "$run_status" == "invalid" ]]; then
      echo "> **PREUVE INVALIDE — diagnostic uniquement** : $invalid_reason."
    else
      echo "> Statut de preuve : **complet**."
    fi
    echo
    echo "- Date : $BENCH_STAMP"
    echo "- Repo : \`$repo_ref\`"
    echo "- Agent : $BENCH_AGENT_LABEL"
    echo "- Modèle : ${BENCH_MODEL:-non rapporté (legacy)}"
    echo "- Runtime : ${BENCH_RUNTIME_VERSION:-non rapporté (legacy)}"
    echo "- Type d'expérience : $BENCH_EXPERIMENT_KIND"
    echo "- N : $BENCH_N"
    echo "- Seed : $BENCH_SEED"
    echo "- Timeout : ${BENCH_TIMEOUT_SECONDS}s"
    echo "- Résultats bruts : \`$(display_path "$final_results_tsv")\`"
    echo "- Artefact JSONL : \`$(display_path "$final_results_jsonl")\`"
    echo
    echo "## Synthèse"
    echo
    emit_success_summary_table "$results_tsv" "$repo_slug"
    echo
    emit_success_delta_line "$results_tsv" "$repo_slug"
    echo
    echo "## Mesure tokens (partielle si incomplète)"
    echo
    echo "| Condition | Complétude | Total tokens mesurés | Moyenne des runs mesurés |"
    echo "|---|---:|---:|---:|"
    for condition in $bench_conditions; do
      awk -F '\t' -v repo="$repo_slug" -v condition="$condition" '
        NR > 1 && $1 == repo && $5 == condition { expected += 1 }
        NR > 1 && $1 == repo && $5 == condition && $12 ~ /^[0-9]+$/ {
          count += 1
          total += $12
        }
        END {
          total_s = count ? sprintf("%d", total) : "NA"
          mean_s = count ? sprintf("%.0f", total / count) : "NA"
          printf "| `%s` | %d/%d | %s | %s |\n", condition, count, expected, total_s, mean_s
        }
      ' "$results_tsv"
    done
    echo
    echo "## Δ tokens par classe de tâche"
    echo
    emit_token_class_delta_table "$results_tsv" "$repo_slug"
    echo
    echo "## Détail"
    echo
    echo "| Tâche | Condition | Run | Résultat | Failure | Agent | Check | Tokens | Logs |"
    echo "|---|---|---:|---|---|---:|---:|---:|---|"
    awk -F '\t' -v repo="$repo_slug" '
      NR > 1 && $1 == repo {
        result = ($7 == 1) ? "PASS" : "FAIL"
        printf "| `%s` | `%s` | %s | %s | `%s` | %s | %s | %s | `%s` |\n", $4, $5, $6, result, $8, $9, $10, $12, $16
      }
    ' "$results_tsv"
    echo
    echo "## Notes"
    echo
    echo "- \`AGENT_CMD\` n'est pas écrit dans le rapport pour éviter de consigner des secrets ; utiliser \`BENCH_AGENT_LABEL\` pour tracer le modèle/runner."
    echo "- Les échecs de tâche sont des données de benchmark : le runner termine et les agrège au lieu de s'arrêter au premier échec."
    echo "- Les tokens absents restent \`NA\`/\`null\`. Les totaux affichés additionnent uniquement les runs mesurés et sont donc partiels si la complétude n'est pas totale. Aucun coût monétaire total n'est déduit sans données de facturation complètes."
    echo "- \`failure_kind=agent_infra_error\` signale une erreur d'environnement agent (quota, auth, saturation du modèle, provider) : le run est alors invalide comme preuve benchmark."
    echo "- \`failure_kind=task_invalid\` (check exit 3) signale que la vérité terrain de la tâche est reconstructible dans la copie \`without\` (fuite hors mesh) : la cellule ne prouve rien et le run sort en non-zéro."
  } > "$report"
  report_files+=("$published_report")
done < <(awk -F '\t' 'NR > 1 { print $1 }' "$results_tsv" | sort -u)

# Sceller le bundle avant toute publication externe. Le trap reste le repli pour
# interruptions et erreurs antérieures à ce point.
seal_exit=0
python3 "$evidence_script" manifest \
  --bundle "$BENCH_RUN_DIR" --status "$run_status" --exit-code "$run_exit" \
  || seal_exit=$?
if [[ "$seal_exit" -ne 0 ]]; then
  run_status="invalid"
  warn "publication refusée : manifeste de preuve non scellé (code $seal_exit)"
  exit 3
fi

cp -n "$results_tsv" "$final_results_tsv"
cp -n "$results_jsonl" "$final_results_jsonl"
for report in "$BENCH_RUN_DIR"/reports/*.md; do
  [[ -f "$report" ]] || continue
  cp -n "$report" "$BENCH_REPORT_DIR/$(basename "$report")"
done

echo
if [[ "$run_status" == "invalid" ]]; then
  echo "⚠ run terminé — preuve invalide (diagnostic uniquement)"
else
  echo "✅ run terminé — preuve complète"
fi
printf "  rapport : %s\n" "${report_files[@]}"
echo "  résultats : $final_results_tsv"
echo "  jsonl : $final_results_jsonl"
if [[ "$run_exit" -ne 0 ]]; then
  warn "run invalide pour benchmark : $invalid_reason"
fi
exit "$run_exit"
