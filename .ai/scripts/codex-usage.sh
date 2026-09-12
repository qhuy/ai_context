#!/bin/bash
# codex-usage.sh — Mesure par lot des rollouts Codex.
#
# Origine : .docs/pilots/2026-09-12-cout-execution-agents.md (item C6).
# Convention OpenAI : usage.input_tokens INCLUT cached_input_tokens (contraire
# de la convention Claude, cache_read_input_tokens séparé — ne pas additionner
# les deux familles sans normaliser). Non-cache facturable = input - cache.
#
# Réconciliation vérifiée sur un lot réel : la somme des usage par appel
# (après dédup par response_id) égale le thread_token_usage cumulé, écart
# +0,00 % — pas de sur-comptage de lignes côté Codex, contrairement à Claude.
#
# --group-by-source répartit les rollouts par payload.thread_source de leur
# première ligne (session_meta) : distingue les threads ouverts par
# l'utilisateur, les sous-agents délégués et les évaluateurs automatiques
# (ex. guardian_review) — ces derniers peuvent tourner à cache froid et
# dominer les entrées hors cache sans qu'aucun appel n'ait été demandé.
#
# Prix : TSV "modele<TAB>in<TAB>out<TAB>cache_lu<TAB>cache_5m<TAB>cache_1h" en
# $/MTok, fourni par l'appelant. Sans --prices, seuls les compteurs sont
# produits — aucun tarif Codex n'est codé en dur ni deviné ici.
#
# Usage :
#   bash .ai/scripts/codex-usage.sh --rollout <fichier.jsonl>... [--prices FILE]
#   bash .ai/scripts/codex-usage.sh --rollout <f1> ... --group-by-source [--prices FILE]

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq

files=(); prices=""; group=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --rollout) files+=("$2"); shift 2 ;;
    --prices) prices="$2"; shift 2 ;;
    --group-by-source) group=1; shift ;;
    -h|--help)
      echo "Usage: bash .ai/scripts/codex-usage.sh --rollout <f.jsonl>... [--group-by-source] [--prices FILE]"
      exit 0
      ;;
    *) files+=("$1"); shift ;;
  esac
done
[[ ${#files[@]} -gt 0 ]] || { echo "aucun rollout : passer --rollout <fichier>..." >&2; exit 2; }

money() {
  local model="$1" a="$2" b="$3" c="$4" pricefile="$5"
  [[ -n "$pricefile" ]] || { echo "n/a"; return; }
  awk -F'\t' -v m="$model" -v a="$a" -v b="$b" -v c="$c" -v pf="$pricefile" '
    BEGIN {
      while ((getline line < pf) > 0) {
        if (line ~ /^#/ || line == "") continue
        split(line, p, "\t"); pin[p[1]]=p[2]; pout[p[1]]=p[3]
      }
      if (!(m in pin)) { print "n/a"; exit }
      printf "%.2f\n", (a*pin[m] + c*pout[m]) / 1000000
    }'
}

one_bucket() {
  # $@ = fichiers du bucket
  jq -r '
    if .type=="token_usage_record" then
      ["U", (.payload.usage.input_tokens//0), (.payload.usage.cached_input_tokens//0),
           (.payload.usage.cache_write_input_tokens//0), (.payload.usage.output_tokens//0),
           (.payload.usage.reasoning_output_tokens//0),
           (.payload.thread_token_usage.input_tokens//0), (.payload.thread_token_usage.cached_input_tokens//0),
           (.payload.thread_token_usage.output_tokens//0), (.payload.response_id//"")] | @tsv
    elif .type=="turn_context" then
      ["C", (.payload.model//"?"), (.payload.effort//"?")] | @tsv
    elif .type=="inter_agent_communication_metadata" then ["A"] | @tsv
    elif .type=="compacted" then ["K"] | @tsv
    else empty end' "$@" 2>/dev/null \
  | awk -F'\t' -v pricefile="$prices" '
    $1=="C" { m[$2"/"$3]++; next }
    $1=="A" { agents++; next }
    $1=="K" { compacts++; next }
    $1=="U" {
      if ($10!="" && seen[$10]++) { dup++; next }
      n++; i+=$2; c+=$3; w+=$4; o+=$5; r+=$6
      if ($7>ti) { ti=$7; tc=$8; to=$9 }
    }
    END {
      printf "appels=%d  doublons_response_id=%d  input=%d  dont_cache=%d (%.1f%%)  hors_cache=%d  cache_ecrit=%d  sorties=%d  dont_raisonnement=%d\n", \
        n, dup, i, c, (i?100*c/i:0), i-c, w, o, r
      printf "cumul thread (max) : input=%d  dont_cache=%d  sorties=%d\n", ti, tc, to
      if (ti>0) printf "ecart somme/cumul : input %+.2f%%  sorties %+.2f%%\n", 100*(i-ti)/ti, 100*(o-to)/to
      for (k in m) printf "modele/effort %-24s %d tours\n", k, m[k]
      printf "evenements inter-agents=%d  compactions=%d\n", agents, compacts
    }'
}

if [[ "$group" -eq 0 ]]; then
  one_bucket "${files[@]}"
  exit 0
fi

# Regroupement sans tableau associatif : bash 3.2 (macOS par défaut) n'a pas
# `declare -A`. Paires "source<TAB>fichier", puis un passage par source triée.
pairs=""
for f in "${files[@]}"; do
  src=$(head -1 "$f" 2>/dev/null | jq -r '.payload.thread_source // "inconnu"' 2>/dev/null)
  pairs+="${src:-inconnu}"$'\t'"$f"$'\n'
done
while IFS= read -r src; do
  [[ -z "$src" ]] && continue
  echo "=== thread_source=$src"
  bfiles=()
  while IFS=$'\t' read -r s f; do
    [[ "$s" == "$src" ]] && bfiles+=("$f")
  done <<< "$pairs"
  one_bucket "${bfiles[@]}"
  echo
done <<< "$(printf '%s' "$pairs" | cut -f1 | sort -u)"
