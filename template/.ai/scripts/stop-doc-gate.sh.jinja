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
# Tests rapides (facultatif) : si quality.fast_test_cmd est posé dans
# .ai/project/config.yml ou .ai/config.yml, la commande tourne quand un contenu
# autre que la documentation diffère de la branche par défaut, commits compris.
# Rouge => fin de tour bloquée avec la fin du journal. Le verdict est mémorisé par
# contenu, dans le dossier Git : un vert ou un dépassement de délai n'est pas rejoué
# pour le même contenu ; un rouge est rejoué (la réparation peut être hors du dépôt)
# mais ne bloque qu'une fois, puis il est affiché. À la relance qui suit un blocage,
# le résultat est affiché sans bloquer (anti-boucle).
# Trop long (quality.fast_test_timeout, 60 s par défaut, 90 au plus) => signalé, non
# bloquant. AIC_TEST_GATE=off coupe ce seul contrôle.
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
active=false
if [[ ! -t 0 ]]; then
  stdin_json="$(cat 2>/dev/null || true)"
fi
if [[ -n "$stdin_json" ]] && command -v jq >/dev/null 2>&1; then
  active="$(printf '%s' "$stdin_json" | jq -r '.stop_hook_active // false' 2>/dev/null || echo false)"
fi

# ─── Dependances best-effort ───
command -v jq  >/dev/null 2>&1 || exit 0
[[ "$(vcs_provider)" != "none" ]] || exit 0
repo_root="$(vcs_root)"
[[ -z "$repo_root" ]] && exit 0
cd "$repo_root"

# ─── Tests rapides déclarés par le projet ───
fast_block=""   # motif de blocage
fast_notice=""  # message affiché, non bloquant

# fast_tests_key <arbre> : empreinte du contenu hors documentation.
fast_tests_key() {
  local listing
  listing="$(git -c core.quotepath=off ls-tree -r "$1" 2>/dev/null)" || return 1
  awk -F '\t' -v docs="${AI_CONTEXT_DOCS_ROOT#./}/" \
    'index($2, docs) != 1 && $2 !~ /\.md$/' <<< "$listing" | git hash-object --stdin
}

# Arbre du contenu courant, fichiers non suivis compris, par une copie de l'index.
fast_tests_tree() (
  index="$(mktemp "${TMPDIR:-/tmp}/aic-stopgate-tree.XXXXXX")" || exit 1
  trap 'rm -f "$index"' EXIT
  real="$(git rev-parse --git-path index)"
  if [[ -f "$real" ]]; then cp -p "$real" "$index" || exit 1; else rm -f "$index"; fi
  export GIT_INDEX_FILE="$index"
  git add -A -- . >/dev/null 2>&1 && git write-tree 2>/dev/null
)

# Arrête les tests et leurs enfants, même si le hook est interrompu.
fast_pid=""
fast_log=""
stop_fast_tests() {
  if [[ -n "$fast_pid" ]] && kill -TERM -- "-$fast_pid" 2>/dev/null; then
    sleep 0.2
    kill -KILL -- "-$fast_pid" 2>/dev/null
  fi
  [[ -z "$fast_log" ]] || rm -f "$fast_log"
  fast_pid=""
  fast_log=""
}

run_fast_tests() {
  local cmd limit tree key base="" candidate cmd_id memory previous="" seen_red=0 rc=0 started verdict
  case "${AIC_TEST_GATE:-on}" in off|0|false|no) return 0 ;; esac
  [[ "$(vcs_provider)" == git ]] || return 0
  if ! cmd="$(project_config_scalar quality fast_test_cmd AI_CONTEXT_FAST_TEST_CMD)"; then
    fast_notice="⚠️ Tests rapides non lancés : quality.fast_test_cmd est illisible."
    return 0
  fi
  [[ -n "$cmd" ]] || return 0
  limit="$(project_config_scalar quality fast_test_timeout)" || limit=""
  [[ "$limit" =~ ^[1-9][0-9]?$ && "$limit" -le 90 ]] || limit=60

  if ! tree="$(fast_tests_tree)" || ! key="$(fast_tests_key "$tree")"; then
    fast_notice="⚠️ Tests rapides non lancés : le contenu courant n'a pas pu être lu."
    return 0
  fi
  for candidate in "$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" origin/main origin/master main master HEAD; do
    [[ -n "$candidate" ]] || continue
    base="$(git merge-base "$candidate" HEAD 2>/dev/null)" && break
  done
  [[ -z "$base" || "$(fast_tests_key "$base")" != "$key" ]] || return 0

  cmd_id="$(printf '%s' "$cmd" | git hash-object --stdin)"
  memory="$(git rev-parse --git-path aic-fast-tests.verdict)"
  [[ ! -f "$memory" ]] || IFS= read -r previous < "$memory" || true
  case "$previous" in
    "$key $cmd_id vert") return 0 ;;
    "$key $cmd_id rouge") seen_red=1 ;;
    "$key $cmd_id long")
      fast_notice="⚠️ Tests rapides sans verdict : arrêtés après ${limit} s ($cmd)."
      return 0 ;;
  esac

  fast_log="$(mktemp "${TMPDIR:-/tmp}/aic-stopgate-tests.XXXXXX")" || return 0
  trap stop_fast_tests EXIT
  trap 'exit 143' INT TERM HUP
  started=$SECONDS
  set -m
  env -u _AI_CONTEXT_FEATURE_INDEX_FILE -u _AI_CONTEXT_FEATURE_MATCHER_PLAN \
    -u _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE bash -c "$cmd" > "$fast_log" 2>&1 < /dev/null &
  fast_pid=$!
  set +m
  verdict=""
  while kill -0 "$fast_pid" 2>/dev/null; do
    if [[ $((SECONDS - started)) -ge "$limit" ]]; then
      verdict=long
      kill -TERM -- "-$fast_pid" 2>/dev/null || kill -TERM "$fast_pid" 2>/dev/null
      sleep 1
      kill -KILL -- "-$fast_pid" 2>/dev/null
      break
    fi
    sleep 0.2
  done
  wait "$fast_pid" 2>/dev/null || rc=$?
  if [[ "$verdict" == long ]]; then
    fast_notice="⚠️ Tests rapides sans verdict : arrêtés après ${limit} s ($cmd)."
  elif [[ "$rc" -eq 0 ]]; then
    verdict=vert
  elif [[ "$seen_red" -eq 1 ]]; then
    verdict=rouge
    fast_notice="❌ Tests rapides toujours rouges sur ce contenu : $cmd"
  else
    verdict=rouge
    fast_block="🚨 Tests rapides rouges (fin de tour, code $rc) : $cmd"$'\n\n'
    fast_block+="$(tail -n 40 "$fast_log" | LC_ALL=C tail -c 4000 | LC_ALL=C tr -d '\000-\010\013-\037')"$'\n\n'
    fast_block+="Action : corriger la cause, sans neutraliser le test ; si l'échec est étranger au travail en cours, le dire dans la réponse. Échappatoire : export AIC_TEST_GATE=off."
  fi
  stop_fast_tests
  trap - EXIT INT TERM HUP
  # Un rouge est mémorisé avec les fichiers que les tests viennent d'écrire.
  if [[ "$verdict" == rouge ]] && tree="$(fast_tests_tree)"; then
    key="$(fast_tests_key "$tree")" || return 0
  fi
  printf '%s\n' "$key $cmd_id $verdict" > "$memory" 2>/dev/null || true
}

# Relance après un blocage : jamais de second blocage, mais un rouge reste affiché.
if [[ "$active" == "true" ]]; then
  run_fast_tests
  [[ -z "$fast_block" ]] || fast_notice="❌ Tests rapides toujours rouges après correction : le travail n'est pas vérifié."
  [[ -z "$fast_notice" ]] || jq -nc --arg m "$fast_notice" '{systemMessage: $m}'
  exit 0
fi

run_fast_tests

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
    # Hors git, la liste des fichiers en attente avale ses erreurs : le contrôle
    # tourne toujours, il lit lui-même le changement et en propage les erreurs.
    decl_candidate=1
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
if [[ "$fresh_rc" -ne 0 || "$decl_blocked" -eq 1 || -n "$fast_block" ]]; then
  reason="$fast_block"
  if [[ "$fresh_rc" -ne 0 ]]; then
    [[ -z "$reason" ]] || reason="${reason}"$'\n\n'
    reason="${reason}🚨 Doc gate (fin de tour) — fraicheur documentaire non satisfaite."$'\n\n'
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
fi
if [[ -n "$orphans$fast_notice" ]]; then
  jq -nc --arg c "$orphans" --arg m "$fast_notice" '
    (if $c == "" then {} else {hookSpecificOutput:{hookEventName:"Stop", additionalContext:("⚠️ Doc gate — chemins touches couverts par aucune feature (creer/rattacher une fiche) :\n" + $c)}} end)
    + (if $m == "" then {} else {systemMessage: $m} end)'
fi

exit 0
