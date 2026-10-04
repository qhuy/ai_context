#!/bin/bash
# check-review-evidence.sh — Vérifie qu'une revue du delta courant a été déposée.
#
# Une preuve de revue vit dans le dossier de support de la fiche :
#   <docs_root>/features/<scope>/<id>/review/<AAAA-MM-JJ>-<8 premiers car. de l'empreinte>.md
# Elle commence par un en-tête machine, entre deux lignes `---`, qui porte les
# six champs suivants (`base` et `head` peuvent être vides, mais présents) :
#   delta: sha256:…        empreinte du delta relu (delta-fingerprint.sh)
#   base: / head:          références relues (plage), sinon vides
#   reviewer: codex|claude|debate
#   verdict: go|go avec réserves|blocked
#   source: adverse-review | ai-debate <id> | session
# suivi du texte de la revue (non vide) ; une ligne `VERDICT:` du corps ne doit
# pas contredire l'en-tête : chaque ligne du corps qui commence par `VERDICT:` est
# analysée (`invalid reason=verdict-contradictoire|verdict-illisible`).
# adverse-review.sh --out l'écrit ainsi.
# Une preuve ne vaut que pour l'empreinte exacte qu'elle porte : tout changement
# du delta la périme. Le script vérifie l'existence, l'empreinte et le verdict,
# jamais la justesse des constats.
#
# Usage :
#   bash .ai/scripts/check-review-evidence.sh [<scope/id>] [--staged | --base=<ref> --head=<ref>] [--require-delta] [--warn]
#
# --require-delta : un delta vide n'est plus `ok` mais `missing reason=delta-vide-interdit`
# (code 1). À utiliser quand l'appelant sait qu'un changement existe (clôture,
# ship) : un index vide après une modification non indexée ne doit pas passer.
#
# Sans <scope/id> : toutes les preuves du dépôt sont examinées.
# Sans option de périmètre : delta non commité (comme delta-fingerprint.sh).
#
# Sortie : première ligne de stdout, machine-lisible.
#   REVIEW_EVIDENCE: ok file=<fichier> reviewer=<…> verdict=<…>
#   REVIEW_EVIDENCE: ok reason=delta-vide
#   REVIEW_EVIDENCE: missing reason=aucune-preuve
#   REVIEW_EVIDENCE: missing reason=delta-vide-interdit   (--require-delta, delta vide)
#   REVIEW_EVIDENCE: stale latest=<fichier>
#   REVIEW_EVIDENCE: blocked file=<fichier>
#   REVIEW_EVIDENCE: invalid file=<fichier> reason=<champ-absent:<clé>|reviewer-invalide|verdict-invalide|revue-vide|verdict-contradictoire|verdict-illisible>
#   REVIEW_EVIDENCE: error reason=empreinte-indisponible   (l'empreinte n'a pas pu être calculée)
# La preuve la plus récente portant l'empreinte courante décide : si elle est
# mal formée, c'est `invalid`, jamais un repli sur une preuve plus ancienne.
# Hors `ok`, une seconde ligne `ACTION: …` nomme la suite.
# Codes : 0 si ok ; 1 sinon, toujours 0 avec --warn ; 2 erreur d'usage.
# Lecture seule.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

scope_id=""
warn=0
require_delta=0
fp_args=()
mode="uncommitted"
for arg in "$@"; do
  case "$arg" in
    --warn)    warn=1 ;;
    --require-delta) require_delta=1 ;;
    --staged)  fp_args+=("$arg"); mode="staged" ;;
    --base=*|--head=*) fp_args+=("$arg"); mode="range" ;;
    -h|--help) sed -n '2,48p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*)        echo "check-review-evidence.sh : argument inconnu '$arg'" >&2; exit 2 ;;
    *)
      [[ -z "$scope_id" ]] || { echo "check-review-evidence.sh : un seul <scope/id> attendu." >&2; exit 2; }
      scope_id="$arg"
      ;;
  esac
done

if [[ -n "$scope_id" ]]; then
  case "$scope_id" in
    *..*|/*|*[!A-Za-z0-9._/-]*|*/*/*|*/|/*) echo "check-review-evidence.sh : <scope/id> invalide '$scope_id'." >&2; exit 2 ;;
    */*) ;;
    *) echo "check-review-evidence.sh : <scope/id> attendu, reçu '$scope_id'." >&2; exit 2 ;;
  esac
fi

finish() {
  # finish <code> <ligne> [action]
  echo "REVIEW_EVIDENCE: $2"
  [[ -z "${3:-}" ]] || echo "ACTION: $3"
  [[ "$warn" -eq 1 ]] && exit 0
  exit "$1"
}

# Champ d'en-tête d'une preuve ; vide si le fichier ne commence pas par `---`.
header_field() {
  awk -v k="$2" '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    { i = index($0, ":")
      if (i > 0 && substr($0, 1, i - 1) == k) {
        v = substr($0, i + 1); sub(/^[ \t]+/, "", v); sub(/[ \t\r]+$/, "", v); print v; exit
      } }
  ' "$1"
}

# 0 si l'en-tête déclare la clé (même vide), 1 sinon.
header_has() {
  awk -v k="$2" '
    NR == 1 { if ($0 != "---") exit 1; next }
    $0 == "---" { exit found ? 0 : 1 }
    { i = index($0, ":"); if (i > 0 && substr($0, 1, i - 1) == k) found = 1 }
    END { exit found ? 0 : 1 }
  ' "$1"
}

# Toutes les déclarations `VERDICT:` du corps (après l'en-tête), une par ligne :
# le jeton normalisé (`go`, `go avec réserves`, `blocked`) ou `?` s'il n'est pas
# reconnaissable. Une déclaration est une ligne qui commence par `VERDICT` suivi
# de `:` (casse et espaces tolérés, `*`, `_` ou `>` devant). Le jeton est lu avant
# tout séparateur (` —`, ` -`, `:`, `(`), puis normalisé : `VERDICT: blocked — raison`
# vaut `blocked`.
body_verdicts() {
  awk 'NR == 1 { if ($0 != "---") exit; next }
       !done && $0 == "---" { done = 1; next }
       done { print }' "$1" \
    | sed -nE 's/^[*>_[:space:]]*[Vv][Ee][Rr][Dd][Ii][Cc][Tt][[:space:]]*:[[:space:]]*(.*)$/X\1/p' \
    | while IFS= read -r decl; do
        tok="${decl#X}"
        tok="$(printf '%s\n' "$tok" | sed -E 's/^[*_[:space:]]*//; s/([[:space:]]+[-–]|—|:|\().*$//; s/[*_.[:space:]]+$//' | tr '[:upper:]' '[:lower:]')"
        case "$tok" in
          go|"go avec réserves"|blocked) printf '%s\n' "$tok" ;;
          *) printf '?\n' ;;
        esac
      done
}

# Nombre de lignes non blanches après l'en-tête : une revue vide n'est pas une preuve.
body_lines() {
  awk 'NR == 1 { if ($0 != "---") exit; next }
       !done && $0 == "---" { done = 1; next }
       done && $0 ~ /[^[:space:]]/ { n++ }
       END { print n + 0 }' "$1"
}

fp_out="$(bash "$script_dir/delta-fingerprint.sh" ${fp_args[@]+"${fp_args[@]}"} 2>/dev/null)"
fp_rc=$?
if [[ $fp_rc -ne 0 ]]; then
  finish 1 "error reason=empreinte-indisponible" "l'empreinte du delta n'a pas pu être calculée (${fp_out:-delta-fingerprint.sh code $fp_rc}) ; corriger la cause (référence, git, provider VCS) puis relancer"
fi
if [[ "$fp_out" == "DELTA: empty" ]]; then
  if [[ "$require_delta" -eq 1 ]]; then
    finish 1 "missing reason=delta-vide-interdit" "le périmètre contrôlé ($mode) est vide alors qu'un delta est attendu : vérifier le mode (--staged ne voit que l'index ; sans option, tout le non commité)"
  fi
  finish 0 "ok reason=delta-vide"
fi
case "$fp_out" in
  sha256:*) ;;
  *) finish 1 "error reason=empreinte-indisponible" "sortie inattendue de delta-fingerprint.sh : $fp_out" ;;
esac
current="$fp_out"

if [[ -n "$scope_id" ]]; then
  dirs="$AI_CONTEXT_FEATURES_DIR/$scope_id/review"
else
  dirs="$(find "$AI_CONTEXT_FEATURES_DIR" -mindepth 3 -maxdepth 3 -type d -name review 2>/dev/null | LC_ALL=C sort)"
fi

# Preuves par nom décroissant (date d'abord) : la plus récente décide.
files=""
while IFS= read -r d; do
  [[ -d "$d" ]] || continue
  for f in "$d"/*.md; do
    [[ -f "$f" ]] && files="${files}${f}"$'\n'
  done
done <<< "$dirs"
files="$(printf '%s' "$files" | awk -F/ '{ print $NF "\t" $0 }' | LC_ALL=C sort -r | cut -f2-)"

if [[ -z "$files" ]]; then
  finish 1 "missing reason=aucune-preuve" "lancer aic-review sur le delta courant et déposer la revue dans $AI_CONTEXT_FEATURES_DIR/${scope_id:-<scope>/<id>}/review/ (delta=$current)"
fi

latest=""
decider=""
while IFS= read -r f; do
  [[ -n "$f" ]] || continue
  delta="$(header_field "$f" delta)"
  # Sans empreinte lisible, le fichier ne se rattache à aucun delta : ignoré.
  [[ -n "$delta" ]] || continue
  [[ -n "$latest" ]] || latest="$f"
  # La preuve la plus récente portant l'empreinte courante décide.
  if [[ "$delta" == "$current" ]]; then decider="$f"; break; fi
done <<< "$files"

if [[ -n "$decider" ]]; then
  f="$decider"
  invalid=""
  for k in delta base head reviewer verdict source; do
    header_has "$f" "$k" || { invalid="champ-absent:$k"; break; }
  done
  reviewer="$(header_field "$f" reviewer)"
  verdict="$(header_field "$f" verdict)"
  source_field="$(header_field "$f" source)"
  if [[ -z "$invalid" ]]; then
    case "$reviewer" in codex|claude|debate) ;; *) invalid="reviewer-invalide" ;; esac
  fi
  if [[ -z "$invalid" ]]; then
    case "$verdict" in go|"go avec réserves"|blocked) ;; *) invalid="verdict-invalide" ;; esac
  fi
  [[ -n "$invalid" || -n "$source_field" ]] || invalid="champ-absent:source"
  [[ -n "$invalid" ]] || [[ "$(body_lines "$f")" -gt 0 ]] || invalid="revue-vide"
  if [[ -z "$invalid" ]]; then
    # Chaque déclaration du corps doit être lisible et identique à l'en-tête.
    while IFS= read -r declared; do
      [[ -n "$declared" ]] || continue
      if [[ "$declared" == "?" ]]; then invalid="verdict-illisible"; break; fi
      if [[ "$declared" != "$verdict" ]]; then invalid="verdict-contradictoire"; break; fi
    done < <(body_verdicts "$f")
  fi
  if [[ -n "$invalid" ]]; then
    finish 1 "invalid file=$f reason=$invalid" "la preuve du delta courant est hors contrat ($invalid) : la corriger ou relancer aic-review"
  fi
  if [[ "$verdict" == "blocked" ]]; then
    finish 1 "blocked file=$f" "la revue du delta courant rend blocked : corriger puis relancer aic-review"
  fi
  finish 0 "ok file=$f reviewer=$reviewer verdict=$verdict"
fi

if [[ -n "$latest" ]]; then
  latest_mode="$(header_field "$latest" mode)"
  if [[ -n "$latest_mode" && "$latest_mode" != "$mode" ]]; then
    echo "Note : la dernière revue porte sur le périmètre '$latest_mode', ce contrôle sur '$mode'." >&2
  fi
  finish 1 "stale latest=$latest" "le delta a changé depuis la dernière revue : relancer aic-review sur le delta courant (delta=$current)"
fi
finish 1 "missing reason=aucune-preuve" "aucune preuve exploitable (en-tête absent ou sans empreinte) : relancer aic-review sur le delta courant (delta=$current)"
