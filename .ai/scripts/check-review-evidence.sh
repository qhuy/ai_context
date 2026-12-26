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
#   verdict: go|go avec réserves|blocked|non abouti
#   source: adverse-review | ai-debate <id> | session
# et, en option, `level: trivial|standard|risky` (niveau de revue que la preuve
# déclare ; absent = `trivial`, donc une preuve de la v1.8.0 ne vaut que pour un
# delta trivial), `crossed: yes|no|unknown` pour une preuve adverse récente et
# `review_note: revue non croisée …` quand un seul fournisseur a pu relire dans
# un contexte neuf. L'en-tête est suivi du texte de la revue (non vide) ; une ligne
# `VERDICT:` du corps ne doit pas contredire l'en-tête : chaque ligne du corps qui
# commence par `VERDICT:` est analysée
# (`invalid reason=verdict-contradictoire|verdict-illisible`).
# adverse-review.sh --out l'écrit ainsi.
# Niveau exigé : review-level.sh calcule le niveau du delta (trivial, standard,
# risky ; `--min-level` et `review.min_level` ne font que le relever). La preuve qui
# décide doit déclarer un `level:` au moins égal ET une `source` admise pour ce
# niveau :
#   trivial   session | adverse-review | ai-debate
#   standard  adverse-review | ai-debate
#   risky     ai-debate, ou adverse-review explicitement croisée/non croisée
# Sinon `insufficient`. Le niveau est calculé seulement quand une preuve valide
# porte l'empreinte courante.
# Verdict `non abouti` (workflow/aic-dev-chantier-autonome, lot 5) : déposé quand la boucle de
# correction d'un chantier autonome ne progresse plus. Accepté seulement si l'option est allumée
# (AI_CONTEXT_DEV_UNATTENDED=1, lue par _dev_unattended_label) ET pour une PR en brouillon
# (AIC_PR_DRAFT=1) ; sinon refusé comme toute preuve non favorable. Niveau et source restent
# exigés comme pour les autres verdicts.
# Une preuve ne vaut que pour l'empreinte exacte qu'elle porte : tout changement
# du delta la périme. Le script vérifie l'existence, l'empreinte et le verdict,
# jamais la justesse des constats.
#
# Usage :
#   bash .ai/scripts/check-review-evidence.sh [<scope/id>] [--staged | --base=<ref> --head=<ref>] [--require-delta] [--min-level=<niveau>] [--warn]
#
# --require-delta : un delta vide n'est plus `ok` mais `missing reason=delta-vide-interdit`
# (code 1). À utiliser quand l'appelant sait qu'un changement existe (clôture,
# ship) : un index vide après une modification non indexée ne doit pas passer.
#
# --min-level=<niveau> : relève le niveau exigé (trivial, standard ou risky) ; jamais
# ne l'abaisse.
#
# --evidence-root=<dossier> : cherche les preuves `<scope>/<id>/review/*.md` sous ce dossier au
# lieu du dossier des fiches. Sert à check-delivery-barrier.sh pour lire celles d'une branche
# envoyée sans être extraite ; les règles de validité ne changent pas.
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
#   REVIEW_EVIDENCE: sans-module reason=module-relectures-non-installe   (aucune preuve attendue)
#   REVIEW_EVIDENCE: blocked file=<fichier>
#   REVIEW_EVIDENCE: not-converged file=<fichier> reason=option-eteinte|pr-non-brouillon
#   REVIEW_EVIDENCE: insufficient level=<niveau exigé> source=<source de la preuve> proof_level=<niveau déclaré> file=<fichier>
#   REVIEW_EVIDENCE: invalid file=<fichier> reason=<champ-absent:<clé>|reviewer-invalide|verdict-invalide|level-invalide|revue-vide|verdict-contradictoire|verdict-illisible>
#   REVIEW_EVIDENCE: error reason=empreinte-indisponible   (l'empreinte n'a pas pu être calculée)
#   REVIEW_EVIDENCE: error reason=niveau-indisponible      (review-level.sh n'a pas rendu de niveau)
# La preuve la plus récente portant l'empreinte courante décide : si elle est
# mal formée, c'est `invalid`, jamais un repli sur une preuve plus ancienne.
# Hors `ok`, une seconde ligne `ACTION: …` nomme la suite.
# Codes : 0 si ok ou sans-module ; 1 sinon, toujours 0 avec --warn ; 2 erreur d'usage.
# Lecture seule.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

scope_id=""
warn=0
require_delta=0
min_level=""
evidence_root="$AI_CONTEXT_FEATURES_DIR"
fp_args=()
mode="uncommitted"
for arg in "$@"; do
  case "$arg" in
    --warn)    warn=1 ;;
    --require-delta) require_delta=1 ;;
    --evidence-root=?*) evidence_root="${arg#*=}" ;;
    --min-level=*) min_level="${arg#*=}" ;;
    --staged)  fp_args+=("$arg"); mode="staged" ;;
    --base=*|--head=*) fp_args+=("$arg"); mode="range" ;;
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
    -*)        echo "check-review-evidence.sh : argument inconnu '$arg'" >&2; exit 2 ;;
    *)
      [[ -z "$scope_id" ]] || { echo "check-review-evidence.sh : un seul <scope/id> attendu." >&2; exit 2; }
      scope_id="$arg"
      ;;
  esac
done

case "$min_level" in
  ''|trivial|standard|risky) ;;
  *) echo "check-review-evidence.sh : --min-level doit valoir trivial, standard ou risky." >&2; exit 2 ;;
esac

if [[ -n "$scope_id" ]]; then
  case "$scope_id" in
    *..*|/*|*[!A-Za-z0-9._/-]*|*/*/*|*/|/*) echo "check-review-evidence.sh : <scope/id> invalide '$scope_id'." >&2; exit 2 ;;
    */*) ;;
    *) echo "check-review-evidence.sh : <scope/id> attendu, reçu '$scope_id'." >&2; exit 2 ;;
  esac
fi

finish() {
  # finish <code> <ligne> [action]
  # Aucune preuve alors que le module qui en dépose n'est pas installé : dit tel quel, jamais
  # comme une relecture valide. La barrière en mode « refuse » continue de l'exiger.
  case "$2" in
    "missing reason=aucune-preuve"|stale\ *)
      module_installed relectures || set -- 0 "sans-module reason=module-relectures-non-installe" ;;
  esac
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
# vaut `blocked`. Une déclaration mise en gras ou en italique (`**Verdict : go.**
# suite`) s'arrête au marqueur qui ferme celui collé devant `VERDICT` : la phrase
# qui suit n'est pas lue, le jeton entier reste dans la partie emphatisée.
body_verdicts() {
  awk 'NR == 1 { if ($0 != "---") exit; next }
       !done && $0 == "---" { done = 1; next }
       done { print }' "$1" \
    | sed -nE 's/^([*>_[:space:]]*)[Vv][Ee][Rr][Dd][Ii][Cc][Tt][[:space:]]*:[[:space:]]*(.*)$/\1|X\2/p' \
    | while IFS= read -r decl; do
        prefix="${decl%%|X*}"
        tok="${decl#*|X}"
        # Marqueur d'emphase collé devant `VERDICT` (`**`, `__`, `*`, `_`) ; une puce
        # suivie d'une espace n'en est pas un. S'il n'est pas déjà fermé avant le
        # jeton (`**VERDICT:** go`), sa fermeture ne termine la déclaration que
        # dans une liste fermée de formes ; l'emphase seule ne termine jamais un
        # verdict, c'est le point qui le fait :
        #   `**Verdict : go.** suite`   point juste avant la fermeture, puis espace
        #   `**Verdict : go**. suite`   point juste après la fermeture, puis espace
        #   `**Verdict : go**`          fin de ligne
        # La partie lue ne contient ni `*` ni `_` et ne finit pas par une espace.
        # Tout le reste (`go** avec réserves`, `go**blocked`, `go**-ish`, `go **`)
        # laisse la ligne entière au découpage ordinaire, qui la rend illisible ou
        # la lit comme avant (`go** — raison`). Caractères listés un à un : aucune
        # classe dépendante de la langue du poste.
        mark="${prefix##*[!*_]}"
        if [[ -n "$mark" && "$tok" != "$mark"* && "$tok" == *"$mark"* ]]; then
          before="${tok%%"$mark"*}"
          after="${tok#"$before$mark"}"
          eol_re=$'^[ \t\r]*$'
          space_re=$'^[ \t\r]'
          dot_re=$'^[.]([ \t\r]|$)'
          if [[ "$before" != *[$' \t\r'] && "$before" != *[*_]* ]]; then
            if [[ "$after" =~ $eol_re ]] \
               || [[ "$before" == *[!.]. && "$after" =~ $space_re ]] \
               || [[ "$before" != *. && "$after" =~ $dot_re ]]; then
              tok="$before"
            fi
          fi
        fi
        tok="$(printf '%s\n' "$tok" | sed -E 's/^[*_[:space:]]*//; s/([[:space:]]+[-–]|—|:|\().*$//; s/[*_.[:space:]]+$//' | tr '[:upper:]' '[:lower:]')"
        case "$tok" in
          go|"go avec réserves"|blocked|"non abouti") printf '%s\n' "$tok" ;;
          *) printf '?\n' ;;
        esac
      done
}

level_rank() {
  case "$1" in trivial) echo 0 ;; standard) echo 1 ;; risky) echo 2 ;; *) echo -1 ;; esac
}

# Sources de preuve admises par niveau (premier mot du champ `source`).
sources_for_level() {
  case "$1" in
    trivial)  echo "session adverse-review ai-debate" ;;
    standard) echo "adverse-review ai-debate" ;;
    risky)    echo "ai-debate adverse-review(croisée-ou-non-croisée)" ;;
  esac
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
  dirs="$evidence_root/$scope_id/review"
else
  dirs="$(find "$evidence_root" -mindepth 3 -maxdepth 3 -type d -name review 2>/dev/null | LC_ALL=C sort)"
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
  review_note="$(header_field "$f" review_note)"
  crossed="$(header_field "$f" crossed)"
  if [[ -z "$invalid" ]]; then
    case "$reviewer" in codex|claude|debate) ;; *) invalid="reviewer-invalide" ;; esac
  fi
  if [[ -z "$invalid" ]]; then
    case "$verdict" in go|"go avec réserves"|blocked|"non abouti") ;; *) invalid="verdict-invalide" ;; esac
  fi
  [[ -n "$invalid" || -n "$source_field" ]] || invalid="champ-absent:source"
  # `level:` absent vaut `trivial` (preuve de la v1.8.0) ; présent, il doit être lisible.
  proof_level="trivial"
  if header_has "$f" level; then
    proof_level="$(header_field "$f" level)"
    [[ -n "$invalid" ]] || [[ "$(level_rank "$proof_level")" -ge 0 ]] || invalid="level-invalide"
  fi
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
  if [[ "$verdict" == "non abouti" ]]; then
    if ! dev_unattended_on; then
      finish 1 "not-converged file=$f reason=option-eteinte" "preuve « non abouti » refusée : l'option de chantier autonome est éteinte (AI_CONTEXT_DEV_UNATTENDED=1 requis) ; corriger puis relancer aic-review"
    fi
    if [[ "${AIC_PR_DRAFT:-}" != "1" ]]; then
      finish 1 "not-converged file=$f reason=pr-non-brouillon" "preuve « non abouti » : seule une PR en brouillon marquée « non abouti » est permise (AIC_PR_DRAFT=1) ; une PR ordinaire est refusée"
    fi
  fi
  # Niveau exigé par le delta : la preuve doit le couvrir (niveau déclaré et source).
  level_args=()
  [[ -z "$min_level" ]] || level_args=("--min-level=$min_level")
  level_rc=0
  level_out="$(bash "$script_dir/review-level.sh" ${fp_args[@]+"${fp_args[@]}"} ${level_args[@]+"${level_args[@]}"} 2>/dev/null)" || level_rc=$?
  required="$(printf '%s\n' "$level_out" | sed -nE '1s/^REVIEW_LEVEL: (trivial|standard|risky)( .*)?$/\1/p')"
  if [[ "$level_rc" -ne 0 || -z "$required" ]]; then
    finish 1 "error reason=niveau-indisponible" "le niveau de revue du delta n'a pas pu être calculé (${level_out:-review-level.sh code $level_rc}) ; corriger la cause puis relancer"
  fi
  source_word="${source_field%% *}"
  source_ok=0
  for allowed in $(sources_for_level "$required"); do
    [[ "$source_word" == "${allowed%%(*}" ]] && source_ok=1
  done
  if [[ "$required" == risky && "$source_word" == adverse-review ]]; then
    case "$crossed:$review_note" in
      yes:*) source_ok=1 ;;
      *:"revue non croisée"*) source_ok=1 ;;
      *) source_ok=0 ;;
    esac
  fi
  if [[ "$source_ok" -eq 0 || "$(level_rank "$proof_level")" -lt "$(level_rank "$required")" ]]; then
    finish 1 "insufficient level=$required source=$source_word proof_level=$proof_level file=$f" "le delta exige une revue de niveau $required (preuve déclarée $proof_level) ; sources admises : $(sources_for_level "$required") ; relancer la revue au bon niveau (risky : débat ai-debate avec cockpit et deux fournisseurs, sinon adverse-review.sh avec crossed: yes ou la mention revue non croisée ; standard : adverse-review.sh ; une relecture en session ne vaut que pour trivial)"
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
