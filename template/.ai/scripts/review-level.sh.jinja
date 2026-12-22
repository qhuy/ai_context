#!/bin/bash
# review-level.sh — Niveau de revue exigé par un delta : trivial | standard | risky.
#
# La preuve de revue reste exigée à chaque GO (check-review-evidence.sh) ; sa
# profondeur suit le risque du delta. Le niveau est calculé, jamais choisi : un
# agent peut le relever (--min-level, review.min_level), jamais l'abaisser.
#
# Usage :
#   bash .ai/scripts/review-level.sh [--staged | --base=<ref> --head=<ref>] [--min-level=<niveau>]
#
# Périmètre : mêmes modes que delta-fingerprint.sh (non commité, --staged,
# --base/--head), et même lecture du delta (delta-fingerprint.sh --list : mêmes
# exclusions, preuves de revue et worklogs hors périmètre).
#
# Sortie : première ligne de stdout, machine-lisible.
#   REVIEW_LEVEL: trivial|standard|risky reasons=<r1,r2,…>
#   REVIEW_LEVEL: error reason=<…>
# Principe : toute lecture impossible, partielle ou ambiguë donne `error` (code 1),
# jamais un niveau par défaut : delta illisible, configuration illisible, maillage
# incomplet ou invalide, fiche couvrante ambiguë, booléen non reconnu. Un delta vide
# rend `trivial reasons=delta-vide`.
# Codes : 0 niveau rendu ; 1 erreur ; 2 erreur d'usage. Lecture seule.
#
# Règles (listes de motifs = constantes de ce script, testées par
# tests/unit/test-review-level.sh) :
#   risky    un seul signal suffit :
#              gate:<chemin>      outillage d'un GO ou d'un push : scripts check-*,
#                                 delta-fingerprint, review-level, adverse-review, gates
#                                 d'arrêt et leur câblage agent, configuration de gate,
#                                 hooks git, procédures quality-gate et dev, workflows
#                                 GitHub, consignes sensibles, skills aic-ship et aic-dev
#                                 (sources template/ comprises)
#              auth:<chemin>      authentification, droits, chiffrement, secrets
#              data:<chemin>      migration ou schéma de données
#              contract:<id>      fiche couvrante (touches) qui déclare un contrat :
#                                 doc.requires.api_contract|auth|data|rollout à true,
#                                 ou type: contract
#              critical:<id>      fiche couvrante (touches) déclarée critique au
#                                 cadrage : doc.level: full
#              config:<chemin>    glob de review.risky_paths
#            `auth:` et `data:` ne s'appliquent qu'aux fichiers qui ne sont pas de la
#            documentation ; `contract:` ignore les fiches elles-mêmes (dossier des
#            fiches) et unit les signaux de la version de base et de celle du périmètre.
#            Une source `template/…jinja` est aussi jugée sur son chemin rendu.
#   trivial  tous les fichiers sont de la documentation (`*.md` hors
#            `.ai/workflows/**`, skills et consignes d'agent, tout `<docs_root>/**`),
#            volume lisible et au plus review.trivial_max_lines lignes ajoutées ou
#            supprimées (défaut 40).
#   standard tout le reste ; les consignes d'agent (`.ai/rules/**`, `.ai/agent/**`,
#            `.ai/index.md`, `.ai/reminder.md`, `AGENTS.md`, `CLAUDE.md`, sources
#            template/ comprises) ne sont jamais de la documentation :
#            `agent-instructions:<chemin>`.
# Plancher : review.min_level (project-owned) et --min-level relèvent le niveau,
# jamais ne l'abaissent. Configuration : `.ai/project/config.yml` puis
# `.ai/config.yml`, section `review:` (risky_paths en liste bloc, trivial_max_lines :
# entier de 1 à 9999, min_level).

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

err() {
  echo "REVIEW_LEVEL: error reason=$1"
  [[ -z "${2:-}" ]] || echo "review-level.sh : $2" >&2
  exit 1
}

level_rank() {
  case "$1" in trivial) echo 0 ;; standard) echo 1 ;; risky) echo 2 ;; *) echo -1 ;; esac
}
level_name() {
  case "$1" in 0) echo trivial ;; 1) echo standard ;; *) echo risky ;; esac
}

fp_args=()
cli_min=""
scope_mode="uncommitted"
base_arg=""
head_arg=""
for arg in "$@"; do
  case "$arg" in
    --staged) fp_args+=("$arg"); scope_mode="staged" ;;
    --base=*) fp_args+=("$arg"); scope_mode="range"; base_arg="${arg#*=}" ;;
    --head=*) fp_args+=("$arg"); scope_mode="range"; head_arg="${arg#*=}" ;;
    --min-level=*) cli_min="${arg#*=}" ;;
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
    *) echo "review-level.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
if [[ -n "$cli_min" && "$(level_rank "$cli_min")" -lt 0 ]]; then
  echo "review-level.sh : --min-level doit valoir trivial, standard ou risky." >&2
  exit 2
fi

command -v jq >/dev/null 2>&1 || err "jq-absent" "jq est requis pour lire le maillage des fiches."

# --- Configuration project-owned ------------------------------------------------
# Principe : toute lecture impossible, partielle ou ambiguë donne `error`, jamais un
# niveau par défaut. Seule l'absence de clé retombe sur le défaut. Le lecteur commun
# rend 2 quand un fichier présent ne se lit pas (il le nomme sur la sortie d'erreur) :
# chaque lecture regarde ce code, sans quoi un plancher perdu abaisserait le niveau.
config_unreadable() {
  err "configuration-illisible:review.$1" "review.$1 non lu : niveau non calculé."
}
max_lines=40
has_rc=0
project_config_has review trivial_max_lines "" . || has_rc=$?
case "$has_rc" in
  0)
    max_lines="$(project_config_scalar review trivial_max_lines "" .)" || config_unreadable trivial_max_lines
    [[ "$max_lines" =~ ^[1-9][0-9]{0,3}$ ]] \
      || err "trivial-max-lines-invalide" "review.trivial_max_lines doit être un entier de 1 à 9999, sans zéro initial (reçu '$max_lines')."
    ;;
  1) ;;
  *) config_unreadable trivial_max_lines ;;
esac
cfg_min="$(project_config_scalar review min_level "" .)" || config_unreadable min_level
if [[ -n "$cfg_min" && "$(level_rank "$cfg_min")" -lt 0 ]]; then
  err "min-level-invalide" "review.min_level doit valoir trivial, standard ou risky (reçu '$cfg_min')."
fi
# risky_paths : liste en style bloc seulement ; une valeur sur la ligne de la clé
# (`[a, b]`) serait ignorée en silence, donc refusée ; un glob non supporté aussi.
risky_inline="$(project_config_scalar review risky_paths "" .)" || config_unreadable risky_paths
if [[ -n "$risky_inline" ]]; then
  err "risky-paths-invalide" "review.risky_paths doit être une liste en style bloc (un '- motif' par ligne)."
fi
risky_globs="$(project_config_list review risky_paths .)" || config_unreadable risky_paths
while IFS= read -r glob; do
  [[ -n "$glob" ]] || continue
  _glob_pattern_supported "$glob" || err "risky-paths-invalide" "review.risky_paths : motif non supporté '$glob'."
done <<< "$risky_globs"

# --- Lecture du delta (la même que l'empreinte) -------------------------------------
list_rc=0
list_out="$(bash "$script_dir/delta-fingerprint.sh" --list ${fp_args[@]+"${fp_args[@]}"} 2>/dev/null)" || list_rc=$?
if [[ "$list_rc" -eq 2 ]]; then
  echo "review-level.sh : arguments de périmètre invalides (--base et --head vont ensemble)." >&2
  exit 2
fi
if [[ "$list_rc" -ne 0 ]]; then
  err "delta-illisible" "${list_out:-delta-fingerprint.sh code $list_rc}"
fi

# --- Signaux ---------------------------------------------------------------------------
docs_root="${AI_CONTEXT_DOCS_ROOT:-.docs}"
features_dir="$AI_CONTEXT_FEATURES_DIR"

# Documentation : `*.md` hors procédures (`.ai/workflows/**`, skills) et tout le
# dossier documentaire. `$1` : chemin ; `$2` : chemin en minuscules.
is_doc_path() {
  case "$1" in "$docs_root"/*) return 0 ;; esac
  case "$2" in
    .ai/workflows/*|skills/*|*/skills/*) return 1 ;;
    *.md) return 0 ;;
  esac
  return 1
}

# Outillage qui décide d'un GO ou d'un push, et leurs sources sous template/ :
# scripts de gate (check-*, empreinte, niveau de revue, revue adverse, gates
# d'arrêt et leur câblage agent), configuration de gate, hooks git, contrat et
# procédures de quality gate, workflows GitHub, consignes sensibles, skills
# aic-ship et aic-dev (Claude et Codex).
is_gate_path() {
  case "$1" in
    .ai/scripts/check-*|template/.ai/scripts/check-*) return 0 ;;
    .ai/scripts/delta-fingerprint.sh|template/.ai/scripts/delta-fingerprint.sh.jinja) return 0 ;;
    .ai/scripts/review-level.sh|template/.ai/scripts/review-level.sh.jinja) return 0 ;;
    .ai/scripts/adverse-review.sh|template/.ai/scripts/adverse-review.sh.jinja) return 0 ;;
    .ai/scripts/stop-doc-gate.sh|template/.ai/scripts/stop-doc-gate.sh.jinja) return 0 ;;
    .ai/scripts/stop-sequence.sh|template/.ai/scripts/stop-sequence.sh.jinja) return 0 ;;
    .claude/settings.json|template/.claude/settings.json.jinja) return 0 ;;
    .codex/hooks.json|template/.codex/hooks.json.jinja) return 0 ;;
    .ai/config.yml|template/.ai/config.yml.jinja) return 0 ;;
    .ai/project/config.yml) return 0 ;;
    .githooks/*|template/.githooks/*) return 0 ;;
    .github/workflows/*.yml|.github/workflows/*.yaml) return 0 ;;
    template/.github/workflows/*.yml.jinja|template/.github/workflows/*.yaml.jinja) return 0 ;;
    .github/copilot-instructions.md|template/.github/copilot-instructions.md.jinja) return 0 ;;
    AGENTS.md|CLAUDE.md|.ai/index.md|.ai/reminder.md) return 0 ;;
    template/AGENTS.md.jinja|template/CLAUDE.md.jinja|template/.ai/index.md.jinja|template/.ai/reminder.md.jinja) return 0 ;;
    .ai/quality/QUALITY_GATE.md|template/.ai/quality/QUALITY_GATE.md.jinja) return 0 ;;
    .ai/workflows/quality-gate.md|template/.ai/workflows/quality-gate.md.jinja) return 0 ;;
    .ai/workflows/dev.md|template/.ai/workflows/dev.md.jinja) return 0 ;;
    .claude/skills/aic-ship/*|.agents/skills/aic-ship/*) return 0 ;;
    .claude/skills/aic-dev/*|.agents/skills/aic-dev/*) return 0 ;;
    template/.claude/skills/aic-ship/*|template/.agents/skills/aic-ship/*) return 0 ;;
    template/.claude/skills/aic-dev/*|template/.agents/skills/aic-dev/*) return 0 ;;
  esac
  return 1
}

# Consignes d'agent : elles changent le comportement des agents, ce n'est pas de la
# documentation (niveau standard au moins), sources template/ comprises.
is_agent_instruction_path() {
  case "$1" in
    .ai/rules/*|.ai/agent/*|.ai/index.md|.ai/reminder.md|AGENTS.md|CLAUDE.md) return 0 ;;
    template/.ai/rules/*|template/.ai/agent/*|template/.ai/index.md*|template/.ai/reminder.md*) return 0 ;;
    template/AGENTS.md*|template/CLAUDE.md*) return 0 ;;
  esac
  return 1
}

# Mots d'un chemin (en minuscules) qui désignent authentification, droits,
# chiffrement ou secrets ; un mot entier entre séparateurs (`/ . _ -`), pour ne
# pas confondre `auth` et `author`.
AUTH_WORDS='auth|authn|authz|authentication|authorization|oauth|oidc|saml|sso|login|logout|password|passwd|credential|credentials|secret|secrets|token|tokens|jwt|crypto|crypt|encrypt|encryption|decrypt|cipher|keystore|permission|permissions|acl|rbac|rights|droits|habilitation|habilitations'
AUTH_RE="(^|[/._-])($AUTH_WORDS)([/._-]|\$)|\\.(pem|key|pfx|p12|jks)\$|(^|/)\\.env"
# Migration, schéma de données : dossiers `migration(s)/`, `schema(s)/`, et
# fichiers SQL, DDL ou Prisma.
DATA_RE='(^|/)(migrations?|schemas?)(/|$)|\.(sql|ddl|prisma)$'

reasons=""
add_reason() {
  # Un motif contenant espace ou virgule briserait la ligne de sortie.
  local r
  r="$(printf '%s' "$1" | tr ' ,' '__')"
  case $'\n'"$reasons" in *$'\n'"$r"$'\n'*) return 0 ;; esac
  reasons="${reasons}${r}"$'\n'
}

total_lines=0
volume_known=1
all_docs=1
nondoc_reasons=""
paths=""
while IFS=$'\t' read -r added deleted path; do
  [[ -n "$path" ]] || continue
  paths="${paths}${path}"$'\n'
  if [[ "$added" =~ ^[0-9]+$ && "$deleted" =~ ^[0-9]+$ ]]; then
    total_lines=$((total_lines + added + deleted))
  else
    volume_known=0
  fi
  lc="$(printf '%s' "$path" | tr '[:upper:]' '[:lower:]')"
  # Source de template : les motifs s'appliquent aussi au chemin rendu (sans le
  # préfixe `template/` ni le suffixe `.jinja`), en plus du chemin brut. La
  # classification « documentation » reste sur le chemin brut.
  norm="${path#template/}"
  norm="${norm%.jinja}"
  lcn="$(printf '%s' "$norm" | tr '[:upper:]' '[:lower:]')"
  doc=0
  if is_agent_instruction_path "$path" || is_agent_instruction_path "$norm"; then
    all_docs=0
    nondoc_reasons="${nondoc_reasons}agent-instructions:${path}"$'\n'
  elif is_doc_path "$path" "$lc"; then
    doc=1
  else
    all_docs=0
    nondoc_reasons="${nondoc_reasons}non-doc:${path}"$'\n'
  fi
  if is_gate_path "$path" || is_gate_path "$norm"; then add_reason "gate:$path"; fi
  if [[ "$doc" -eq 0 ]]; then
    if [[ "$lc" =~ $AUTH_RE || "$lcn" =~ $AUTH_RE ]]; then add_reason "auth:$path"; fi
    if [[ "$lc" =~ $DATA_RE || "$lcn" =~ $DATA_RE ]]; then add_reason "data:$path"; fi
  fi
  while IFS= read -r glob; do
    [[ -n "$glob" ]] || continue
    if _FEATURES_MATCHING_POLICY=silent path_matches_touch "$path" "$glob" || _FEATURES_MATCHING_POLICY=silent path_matches_touch "$norm" "$glob"; then
      add_reason "config:$path"
      break
    fi
  done <<< "$risky_globs"
done <<< "$list_out"
[[ "$list_out" == "DELTA: empty" ]] && { paths=""; all_docs=1; }

# --- Fiches couvrantes (contrat déclaré) ------------------------------------------------
# Lues par le maillage existant (touches directs, matcher compilé) sur un index
# temporaire : rien n'est écrit dans le dépôt. Les fiches elles-mêmes (dossier des
# fiches) ne comptent pas : modifier la description d'un contrat n'en modifie pas
# la surface. Le maillage doit être complet et valide : index non JSON, fiche
# ignorée par la construction, matcher incomplet ou motif de `touches` non
# supporté ⇒ `error`, jamais un niveau par défaut. La couverture (`touches`) vient
# du maillage du répertoire de travail ; les signaux d'une fiche couvrante sont
# l'union de sa version du périmètre (index pour --staged, --head pour une plage,
# fichier pour le non commité) et de sa version de base (HEAD, merge-base ou
# --base) : retirer un indicateur contractuel dans le delta ne baisse pas le niveau.
index_tmp=""
plan_tmp=""
vers_dir=""
cleanup() {
  [[ -z "$index_tmp" ]] || rm -f "$index_tmp"
  [[ -z "$plan_tmp" ]] || rm -f "$plan_tmp"
  [[ -z "$vers_dir" ]] || rm -rf "$vers_dir"
  return 0
}
trap cleanup EXIT

# eval_fiche <fichier> <scope/id> : positionne contract_declared et
# critical_declared ; ambigu ⇒ error.
contract_declared=0
critical_declared=0
eval_fiche() {
  local f="$1" label="$2" ftype="" type_rc=0 flag val dlevel
  ftype="$(feature_frontmatter_scalar "$f" type)" || type_rc=$?
  if [[ "$type_rc" -ne 0 && "$type_rc" -ne 1 ]]; then
    err "fiche-illisible:$label" "frontmatter de la fiche couvrante $label illisible ou ambigu (code $type_rc)."
  fi
  [[ "$ftype" == "contract" ]] && contract_declared=1
  for flag in api_contract auth data rollout; do
    val="$(feature_doc_requires "$f" "$flag" 2>/dev/null)" \
      || err "fiche-illisible:$label" "doc.requires.$flag illisible dans la fiche $label."
    case "$val" in
      true) contract_declared=1 ;;
      false|'') ;;
      *) err "fiche-booleen-invalide:$label" "doc.requires.$flag de la fiche $label doit valoir true ou false (reçu '$val')." ;;
    esac
  done
  # Criticité décidée au cadrage : doc.level: full exige une revue risky.
  dlevel="$(feature_doc_level "$f" 2>/dev/null)" \
    || err "fiche-illisible:$label" "doc.level illisible dans la fiche $label."
  case "$dlevel" in
    full) critical_declared=1 ;;
    brief|standard|'') ;;
    '?') err "fiche-illisible:$label" "doc.level ambigu (clé en double) dans la fiche $label." ;;
    *) err "fiche-niveau-invalide:$label" "doc.level de la fiche $label doit valoir brief, standard ou full (reçu '$dlevel')." ;;
  esac
}

# fiche_version <rev> <chemin> <sortie> : 0 écrit, 1 absente de cette version ; git
# en échec sur une version qui existe ⇒ error.
fiche_version() {
  local rev="$1" fpath="$2" out="$3"
  if ! git cat-file -e "$rev$fpath" 2>/dev/null; then return 1; fi
  git show "$rev$fpath" > "$out" 2>/dev/null || err "fiche-illisible:$fpath" "git show $rev$fpath a échoué."
  return 0
}

if [[ -n "$paths" ]]; then
  repo_root="$(cd "$script_dir/../.." && pwd)"
  built=0
  if [[ -n "${_AI_CONTEXT_FEATURE_INDEX_FILE:-}" && -f "$_AI_CONTEXT_FEATURE_INDEX_FILE" ]]; then
    index_file="$_AI_CONTEXT_FEATURE_INDEX_FILE"
  else
    index_tmp="$(mktemp "${TMPDIR:-/tmp}/review-level-index.XXXXXX")" || err "tmp-indisponible" "mktemp a échoué."
    bash "$script_dir/build-feature-index.sh" > "$index_tmp" 2>/dev/null \
      || err "index-indisponible" "build-feature-index.sh a échoué : les fiches couvrantes ne peuvent pas être lues."
    index_file="$index_tmp"
    built=1
  fi
  jq -e '(.features | type) == "array"' "$index_file" >/dev/null 2>&1 \
    || err "index-invalide" "l'index du maillage n'est pas un JSON valide portant features[]."
  if [[ "$built" -eq 1 ]]; then
    on_disk="$(find_feature_docs "$repo_root/$features_dir" | tr -cd '\0' | wc -c | tr -d '[:space:]')"
    in_index="$(jq '.features | length' "$index_file" 2>/dev/null)" || err "index-invalide" "jq n'a pas pu compter les fiches de l'index."
    [[ "$on_disk" == "$in_index" ]] \
      || err "index-incomplet" "$on_disk fiche(s) sur disque, $in_index dans l'index : une fiche illisible a été ignorée par la construction."
  fi
  plan_tmp="$(mktemp "${TMPDIR:-/tmp}/review-level-plan.XXXXXX")" || err "tmp-indisponible" "mktemp a échoué."
  _compile_feature_matcher_plan "$index_file" "$plan_tmp" || err "matcher-incomplet" "compilation du matcher en échec."
  expected_rows="$(jq '[.features[] | ((.touches // []) | length) + ((.touches_shared // []) | length)] | add // 0' "$index_file" 2>/dev/null)" \
    || err "index-invalide" "jq n'a pas pu compter les motifs de touches."
  plan_rows="$(wc -l < "$plan_tmp" | tr -d '[:space:]')"
  [[ "$expected_rows" == "$plan_rows" ]] \
    || err "matcher-incomplet" "$plan_rows motif(s) compilé(s) sur $expected_rows : le matcher est incomplet."
  bad_touch="$(awk -F'\t' '$1 == "direct" && ($6 == "unsupported" || $6 == "never") { print $5; exit }' "$plan_tmp")"
  [[ -z "$bad_touch" ]] || err "touches-non-supporte" "motif de touches non supporté : '$bad_touch' (couverture ambiguë)."
  export _AI_CONTEXT_FEATURE_MATCHER_PLAN="$plan_tmp" _AI_CONTEXT_FEATURE_MATCHER_INDEX_FILE="$index_file"

  covering=""
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    case "$path" in "$features_dir"/*) continue ;; esac
    norm="${path#template/}"; norm="${norm%.jinja}"
    for candidate in "$path" "$norm"; do
      rows_rc=0
      rows="$(_FEATURES_MATCHING_POLICY=silent features_matching_path "$index_file" "$candidate" 2>/dev/null)" || rows_rc=$?
      [[ "$rows_rc" -eq 0 ]] || err "recherche-en-echec" "la recherche des fiches couvrant '$candidate' a échoué (code $rows_rc)."
      covering="${covering}${rows}"$'\n'
      [[ "$norm" != "$path" ]] || break
    done
  done <<< "$paths"

  vers_dir="$(mktemp -d "${TMPDIR:-/tmp}/review-level-vers.XXXXXX")" || err "tmp-indisponible" "mktemp -d a échoué."
  use_git=0
  [[ "$(vcs_provider)" == "git" ]] && use_git=1
  while IFS=$'\t' read -r scope id fiche; do
    [[ -n "$fiche" ]] || continue
    label="$scope/$id"
    contract_declared=0
    critical_declared=0
    scope_file=""
    base_file=""
    if [[ "$use_git" -eq 1 ]]; then
      case "$scope_mode" in
        staged)
          fiche_version ":" "$fiche" "$vers_dir/scope.md" && scope_file="$vers_dir/scope.md"
          fiche_version "HEAD:" "$fiche" "$vers_dir/base.md" && base_file="$vers_dir/base.md"
          ;;
        range)
          fiche_version "$head_arg:" "$fiche" "$vers_dir/scope.md" && scope_file="$vers_dir/scope.md"
          merge_base="$(git merge-base "$base_arg" "$head_arg" 2>/dev/null || printf '%s' "$base_arg")"
          fiche_version "$merge_base:" "$fiche" "$vers_dir/base.md" && base_file="$vers_dir/base.md"
          ;;
        *)
          fiche_version "HEAD:" "$fiche" "$vers_dir/base.md" && base_file="$vers_dir/base.md"
          ;;
      esac
    fi
    # Sans version de périmètre (mode non commité, fiche non indexée ou absente de
    # la tête), le fichier du répertoire de travail fait foi.
    if [[ -z "$scope_file" && -f "$fiche" ]]; then scope_file="$fiche"; fi
    [[ -n "$scope_file$base_file" ]] || err "fiche-illisible:$label" "aucune version lisible de la fiche $fiche."
    [[ -z "$scope_file" ]] || eval_fiche "$scope_file" "$label"
    [[ -z "$base_file" ]] || eval_fiche "$base_file" "$label"
    [[ "$contract_declared" -eq 0 ]] || add_reason "contract:$label"
    [[ "$critical_declared" -eq 0 ]] || add_reason "critical:$label"
  done < <(printf '%s' "$covering" | awk 'NF' | LC_ALL=C sort -u)
fi

# --- Niveau --------------------------------------------------------------------------------
level="standard"
final_reasons=""
if [[ -n "$reasons" ]]; then
  level="risky"
  final_reasons="$reasons"
elif [[ "$list_out" == "DELTA: empty" ]]; then
  level="trivial"
  final_reasons="delta-vide"$'\n'
elif [[ "$all_docs" -eq 1 && "$volume_known" -eq 0 ]]; then
  final_reasons="docs-only"$'\n'"volume-inconnu"$'\n'
elif [[ "$all_docs" -eq 1 && "$total_lines" -gt "$max_lines" ]]; then
  final_reasons="docs-only"$'\n'"volume:${total_lines}>${max_lines}"$'\n'
elif [[ "$all_docs" -eq 1 ]]; then
  level="trivial"
  final_reasons="docs-only"$'\n'"lines=${total_lines}"$'\n'
else
  final_reasons="$nondoc_reasons"
fi

# Le plancher ne fait que relever.
floor="$level"
[[ -z "$cfg_min" ]] || { [[ "$(level_rank "$cfg_min")" -le "$(level_rank "$floor")" ]] || floor="$cfg_min"; }
[[ -z "$cli_min" ]] || { [[ "$(level_rank "$cli_min")" -le "$(level_rank "$floor")" ]] || floor="$cli_min"; }
if [[ "$(level_rank "$floor")" -gt "$(level_rank "$level")" ]]; then
  level="$floor"
  final_reasons="${final_reasons}min-level:${level}"$'\n'
fi

# Sortie : au plus 6 raisons, le reste compté.
shown="$(printf '%s' "$final_reasons" | awk 'NF' | sed -n '1,6p' | paste -sd, -)"
total="$(printf '%s' "$final_reasons" | awk 'NF' | wc -l | tr -d '[:space:]')"
if [[ "$total" -gt 6 ]]; then
  shown="${shown},+$((total - 6))"
fi
echo "REVIEW_LEVEL: $level reasons=$shown"
