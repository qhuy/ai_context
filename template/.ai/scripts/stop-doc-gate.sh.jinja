#!/bin/bash
# stop-doc-gate.sh — Hook Stop (fin de tour Claude) : forcing function doc.
#
# Ferme la fenetre "edite -> verifie -> done annonce, mais ni commit ni doc a
# jour". A la fin du tour, si du code couvert par une feature a ete modifie dans
# le working tree SANS que la fiche/worklog de cette feature soit aussi modifiee,
# bloque la fin de tour et reinjecte le motif : l'agent doit mettre la doc a jour
# (ou commiter) avant de pouvoir clore. Signale en avertissement NON bloquant les
# chemins touches couverts par AUCUNE feature (orphelins -> fiche a creer/rattacher).
#
# Severite differenciee :
#   - fraicheur (code couvert edite sans doc) = BLOQUANT. Signal present-based
#     working-tree (check-feature-freshness.sh --worktree), jamais base sur des
#     timestamps de commit : il ne souffre pas du "treadmill staleness".
#   - couverture / orphelin = WARN. Creer/rattacher une fiche est un jugement
#     scope/id que le hook ne peut pas automatiser ; on alerte sans bloquer.
#
# Mecanisme de blocage Claude Code : JSON {"decision":"block","reason":...} sur
# stdout, exit 0. Anti-boucle : si stop_hook_active=true (Claude relance deja
# suite a un block), on relache (exit 0).
#
# GARANTIE STABLE = hooks/checks VCS (Git commit-msg ou pre-checkin/CI TFVC) + CI.
# Ce hook est une couche de forcing read-only, jamais la garantie unique. Son
# protocole (stop_hook_active en entree, decision:block en sortie) est partage
# par Claude Code (cable via stop-sequence.sh) et Codex (cable opt-in via
# .codex/hooks.json, evenement Stop — doc officielle verifiee 2026-07-06).
# Les agents sans hooks sont couverts au commit/checkin et en CI.
#
# ORDRE STOP (IMPORTANT) : ce hook DOIT etre cable AVANT auto-worklog-flush.sh.
# Sinon le flush auto-touche le worklog de la feature, et le gate passe a vide.
#
# Echappatoire tracee : AIC_DOC_GATE=off (ou 0/false/no) => exit 0 (WIP
# multi-tour, refactor pur). A utiliser sciemment : la garantie commit/CI reste.
#
# Read-only : index temporaire via mktemp, jamais d'ecriture de
# .ai/.feature-index.json (cf. quality/read-only-checks-contract).
#
# Best-effort : provider VCS/jq absents => exit 0 (on ne bloque jamais faute d'outil).

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

# ─── Echappatoire tracee ───
case "${AIC_DOC_GATE:-on}" in
  off|0|false|no) exit 0 ;;
esac

# ─── Payload Stop (stdin JSON) + anti-boucle ───
stdin_json=""
if [[ ! -t 0 ]]; then
  stdin_json="$(cat 2>/dev/null || true)"
fi
if [[ -n "$stdin_json" ]] && command -v jq >/dev/null 2>&1; then
  active="$(printf '%s' "$stdin_json" | jq -r '.stop_hook_active // false' 2>/dev/null || echo false)"
  [[ "$active" == "true" ]] && exit 0
fi

# ─── Dependances best-effort ───
command -v jq  >/dev/null 2>&1 || exit 0
[[ "$(vcs_provider)" != "none" ]] || exit 0
repo_root="$(vcs_root)"
[[ -z "$repo_root" ]] && exit 0
cd "$repo_root"

# ─── Index et matchers uniques partages par les deux phases ───
index_tmp="$(mktemp "${TMPDIR:-/tmp}/aic-stopgate-index.XXXXXX")"
matcher_plan="$(mktemp "${TMPDIR:-/tmp}/aic-stopgate-matchers.XXXXXX")"
trap 'rm -f "$index_tmp" "$matcher_plan"' EXIT
index_for_orphans=""
cached_index="$repo_root/.ai/.feature-index.json"
if feature_index_is_fresh "$repo_root/$AI_CONTEXT_FEATURES_DIR" "$cached_index" \
    "$repo_root/.ai/.feature-index.checked" "$repo_root" readonly; then
  # Cache frais : relu directement, sans reconstruction complète à chaque fin de tour.
  index_for_orphans="$cached_index"
elif bash "$script_dir/build-feature-index.sh" > "$index_tmp" 2>/dev/null; then
  index_for_orphans="$index_tmp"
elif [[ -f ".ai/.feature-index.json" ]]; then
  index_for_orphans=".ai/.feature-index.json"
fi

if [[ -n "$index_for_orphans" ]]; then
  _compile_feature_matcher_plan "$index_for_orphans" "$matcher_plan"
  _AI_CONTEXT_FEATURE_INDEX_FILE="$index_for_orphans"
  _AI_CONTEXT_FEATURE_MATCHER_PLAN="$matcher_plan"
  _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE="$index_for_orphans"
  export _AI_CONTEXT_FEATURE_INDEX_FILE _AI_CONTEXT_FEATURE_MATCHER_PLAN \
    _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE
fi

# ─── 1. Fraicheur working-tree (bloquant) ───
fresh_out="$(bash "$script_dir/check-feature-freshness.sh" --worktree --strict 2>&1)"
fresh_rc=$?

# ─── 1 bis. Déclaration des règles métier (bloquant) ───
# workflow/rangement-regles-metier-et-decisions : une fiche de fonction créée
# pendant le tour (ou copiée du gabarit et laissée sans réponse) répond sur ses
# règles métier ; ses liens, comme ceux de toute fiche du changement, existent.
# Le verdict est le code de retour de knowledge.sh, jamais un texte de sa sortie :
# 0 conforme, 10 non conforme, autre code = contrôle impossible, bloquant aussi.
# Lancé seulement quand une fiche peut figurer dans le changement (zéro coût
# sinon) ; une lecture du changement qui échoue compte comme « une fiche peut y
# figurer ».
decl_out=""
decl_rc=0
decl_blocked=0
if [[ -f "$script_dir/knowledge.sh" ]]; then
  decl_candidate=0
  if ! features_vcs_tracked; then
    decl_candidate=1
  elif [[ "$(vcs_provider)" == "git" ]]; then
    decl_pending="$(git -c core.quotepath=off status --porcelain --untracked-files=all 2>/dev/null)" || decl_candidate=1
    case "$decl_pending" in *"$AI_CONTEXT_FEATURES_DIR/"*) decl_candidate=1 ;; esac
  else
    while IFS= read -r rel; do
      [[ -z "$rel" ]] && continue
      if is_canonical_feature_doc "$rel" "$AI_CONTEXT_FEATURES_DIR"; then decl_candidate=1; break; fi
    done < <(collect_uncommitted_paths)
  fi
  if [[ "$decl_candidate" -eq 1 ]]; then
    decl_out="$(bash "$script_dir/knowledge.sh" check-links --declaration --created --changed 2>&1)" || decl_rc=$?
    [[ "$decl_rc" -eq 0 ]] || decl_blocked=1
  fi
fi

# ─── 2. Orphelins sur le change set substantiel (warn, non bloquant) ───

orphans=""
if [[ -n "$index_for_orphans" ]]; then
  while IFS= read -r rel; do
    [[ -z "$rel" ]] && continue
    path_in_coverage_scope "$rel" || continue
    if [[ -z "$(features_matching_path "$index_for_orphans" "$rel")" ]]; then
      orphans="${orphans}  - ${rel}"$'\n'
    fi
  done < <(collect_uncommitted_paths)
fi

# ─── 3. Verdict ───
if [[ "$fresh_rc" -ne 0 || "$decl_blocked" -eq 1 ]]; then
  reason=""
  if [[ "$fresh_rc" -ne 0 ]]; then
    reason="🚨 Doc gate (fin de tour) — fraicheur documentaire non satisfaite."$'\n\n'
    reason="${reason}${fresh_out}"$'\n\n'
    reason="${reason}Action : mets a jour la fiche feature impactee (ou son worklog) AVANT de terminer, ou commit le delta. Echappatoire WIP : export AIC_DOC_GATE=off."
  fi
  if [[ "$decl_blocked" -eq 1 ]]; then
    [[ -z "$reason" ]] || reason="${reason}"$'\n\n'
    if [[ "$decl_rc" -eq 10 ]]; then
      reason="${reason}🚨 Doc gate (fin de tour) — regles metier non declarees ou lien casse."$'\n\n'
    else
      reason="${reason}🚨 Doc gate (fin de tour) — controle de la declaration des regles metier impossible (code ${decl_rc}) : la cause est nommee ci-dessous."$'\n\n'
    fi
    reason="${reason}${decl_out}"$'\n\n'
    reason="${reason}Action : repondre dans external_refs de chaque fiche citee par l'une des trois formes (knowledge_applies, knowledge_proposes ou knowledge_none avec un motif d'une phrase), ou corriger le lien. Echappatoire WIP : export AIC_DOC_GATE=off."
  fi
  if [[ -n "$orphans" ]]; then
    reason="${reason}"$'\n\n'"⚠️ Chemins touches couverts par AUCUNE feature (creer/rattacher une fiche) :"$'\n'"${orphans}"
  fi
  jq -nc --arg r "$reason" '{decision:"block", reason:$r}'
  exit 0
fi

# Fraicheur OK. Orphelins eventuels => warn non bloquant (stderr + additionalContext).
if [[ -n "$orphans" ]]; then
  {
    echo "⚠️ Doc gate (fin de tour) — chemins touches couverts par AUCUNE feature :"
    printf '%s' "$orphans"
    echo "  → creer/rattacher une fiche .docs/features/<scope>/<id>.md (non bloquant)."
  } >&2
  jq -nc --arg c "$orphans" '{hookSpecificOutput:{hookEventName:"Stop", additionalContext:("⚠️ Doc gate — chemins touches couverts par aucune feature (creer/rattacher une fiche) :\n" + $c)}}'
fi

exit 0
