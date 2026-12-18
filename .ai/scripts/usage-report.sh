#!/bin/bash
# usage-report.sh — Mesure par lot de la consommation tokens des agents Claude Code.
#
# Origine : .docs/pilots/2026-09-12-cout-execution-agents.md (item C6). Agrège
# les transcripts JSONL (session principale + ses subagents) en distinguant
# entrées hors cache | cache écrit 5m | cache écrit 1h | cache lu | sorties,
# par modèle, rôle (session/délégué) et effort.
#
# Deux pièges de comptage traités ici (vérifiés sur un lot réel) :
#  1. Le transcript écrit une ligne par bloc de contenu : une même requête API
#     apparaît 2 à 3 fois. Sommer les lignes sur-compte d'un facteur ~3.
#  2. Les lignes intermédiaires d'une même requête portent un output_tokens
#     partiel. La dédup garde donc le MAXIMUM par requestId, pas la première
#     ligne (écart mesuré : x8,4 sur les sorties déléguées).
#
# Prix : TSV "modele<TAB>in<TAB>out<TAB>cache_lu<TAB>cache_5m<TAB>cache_1h" en
# $/MTok, fourni par l'appelant. Sans --prices, seuls les compteurs sont
# produits — aucun tarif n'est codé en dur ni deviné ici.
#
# Usage :
#   bash .ai/scripts/usage-report.sh --lot <chemin-session.jsonl> [--prices FILE]
#   bash .ai/scripts/usage-report.sh --project <slug-projects-claude> [--last N] [--prices FILE]

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq

prices=""; lots=(); project=""; last=10
while [[ $# -gt 0 ]]; do
  case "$1" in
    --lot) lots+=("$2"); shift 2 ;;
    --project) project="$2"; shift 2 ;;
    --last) last="$2"; shift 2 ;;
    --prices) prices="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: bash .ai/scripts/usage-report.sh --lot <session.jsonl> [--prices FILE]"
      echo "       bash .ai/scripts/usage-report.sh --project <slug> [--last N] [--prices FILE]"
      exit 0
      ;;
    *) echo "option inconnue : $1" >&2; exit 2 ;;
  esac
done

if [[ -n "$project" ]]; then
  dir="$HOME/.claude/projects/$project"
  [[ -d "$dir" ]] || { echo "projet introuvable : $dir" >&2; exit 2; }
  while IFS= read -r f; do lots+=("$f"); done < <(ls -t "$dir"/*.jsonl 2>/dev/null | awk -v n="$last" 'NR<=n')
fi
[[ ${#lots[@]} -gt 0 ]] || { echo "aucun lot : passer --lot ou --project" >&2; exit 2; }

for lot in "${lots[@]}"; do
  base="${lot%.jsonl}"
  files=("$lot")
  [[ -d "$base/subagents" ]] && while IFS= read -r f; do files+=("$f"); done < <(ls "$base"/subagents/*.jsonl 2>/dev/null)
  echo "### Lot $(basename "$base")  —  $(( ${#files[@]} - 1 )) subagent(s)"
  jq -r 'select(.type=="assistant" and (.message.usage != null))
    | [ (.requestId // .uuid),
        (.message.model // "inconnu"),
        (if (.isSidechain // false) then "delegue" else "session" end),
        (.effort // "-"),
        (.message.usage.input_tokens // 0),
        (.message.usage.cache_creation.ephemeral_5m_input_tokens // 0),
        (.message.usage.cache_creation.ephemeral_1h_input_tokens // 0),
        (.message.usage.cache_read_input_tokens // 0),
        (.message.usage.output_tokens // 0) ] | @tsv' "${files[@]}" 2>/dev/null \
  | awk -F'\t' -v pricefile="$prices" '
    BEGIN {
      if (pricefile != "") {
        while ((getline line < pricefile) > 0) {
          if (line ~ /^#/ || line == "") continue
          split(line, p, "\t")
          pin[p[1]]=p[2]; pout[p[1]]=p[3]; pread[p[1]]=p[4]; pw5[p[1]]=p[5]; pw1[p[1]]=p[6]
        }
        havep=1
      }
      fmt="%-16s %-8s %-6s %7s %9s %11s %11s %12s %9s %9s\n"
    }
    {
      raw++
      k=$2 "\t" $3 "\t" $4
      if (!($1 in kof)) { kof[$1]=k; uniq++ }
      if ($5>mi[$1]) mi[$1]=$5
      if ($6>m5[$1]) m5[$1]=$6
      if ($7>m1[$1]) m1[$1]=$7
      if ($8>mr[$1]) mr[$1]=$8
      if ($9>mo[$1]) mo[$1]=$9
    }
    function money(m, a,b,c,d,e) {
      if (!havep || !(m in pin)) return -1
      return (a*pin[m] + b*pw5[m] + c*pw1[m] + d*pread[m] + e*pout[m]) / 1000000
    }
    END {
      for (rid in kof) {
        k=kof[rid]
        calls[k]++; inp[k]+=mi[rid]; w5[k]+=m5[rid]; w1[k]+=m1[rid]; cr[k]+=mr[rid]; out[k]+=mo[rid]
        tc++; ti+=mi[rid]; t5+=m5[rid]; t1+=m1[rid]; tr+=mr[rid]; to+=mo[rid]
      }
      printf fmt,"modele","role","effort","appels","in_direct","cache_5m","cache_1h","cache_lu","sorties","cout_$"
      for (k in calls) {
        split(k,a,"\t")
        c=money(a[1], inp[k], w5[k], w1[k], cr[k], out[k])
        printf fmt,a[1],a[2],a[3],calls[k],inp[k],w5[k],w1[k],cr[k],out[k], (c<0 ? "n/a" : sprintf("%.2f",c))
        if (c>=0) total+=c
      }
      printf fmt,"TOTAL","","",tc,ti,t5,t1,tr,to,(havep ? sprintf("%.2f",total) : "n/a")
      printf "lignes brutes %d, requetes reelles %d, facteur de sur-comptage %.2f\n", raw, uniq, (uniq?raw/uniq:0)
    }'
  echo
done
