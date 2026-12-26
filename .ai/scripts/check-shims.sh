#!/bin/bash
# check-shims.sh — Guard anti-dérive AI context (ai_context).
#
# Vérifie :
# 1. L'index .ai/index.md existe.
# 2. Les shims activés existent, référencent .ai/index.md, sont impératifs,
#    et restent minces (borne propre à chaque shim).
# 3. Les cibles canoniques référencées existent.
# 4. La page de règles .ai/index.md (« Pack A »), avant sa liste « À lire seulement si la
#    tâche le demande », reste courte et ne charge pas de fichier d'un module.
# 5. Les skills publics du template (namespace réservé `aic` / `aic-*`) restent
#    complets et, si Claude+Codex sont générés, pairés entre surfaces avec leurs
#    workflows. Les skills project-owned d'un consommateur sont hors contrat :
#    ni pair Codex ni workflow.md attendus (voir is_template_skill).
#
# Usage : bash .ai/scripts/check-shims.sh

set -euo pipefail

cd "$(dirname "$0")/../.."

# Seul AGENTS.md porte le condensé AIC-RESTITUTION-CONDENSE. Les shims dérivés
# gardent la borne historique afin qu'un relâchement nécessaire sur la base ne
# désarme pas le garde-fou sur CLAUDE.md / GEMINI.md / Copilot.
MAX_LINES_DEFAULT=15
MAX_LINES_AGENTS=30
MAX_PACK_A_WORDS=520
INDEX=".ai/index.md"
ANSWERS_FILE=".copier-answers.yml"

AGENTS_SELECTED=()
SHIMS=()

array_count() {
  local count=0
  local _item
  for _item in "$@"; do
    count=$((count + 1))
  done
  printf '%s' "$count"
}

add_agent() {
  local candidate="$1"
  local existing

  candidate="${candidate//\"/}"
  candidate="${candidate//\'/}"
  candidate="$(printf '%s' "$candidate" | tr -d '[:space:]')"

  # `gemini` reste une valeur acceptée : DÉPRÉCIÉE en v1.0 (plus aucun artefact
  # rendu) mais conservée dans les choix copier.yml, car la retirer ferait
  # réinitialiser la réponse `agents` entière au défaut chez un consommateur
  # existant. Un GEMINI.md résiduel (projet pré-v1.0) reste validé normalement.
  case "$candidate" in
    claude|codex|cursor|gemini|copilot) ;;
    *) return 0 ;;
  esac

  for existing in ${AGENTS_SELECTED[@]+"${AGENTS_SELECTED[@]}"}; do
    [[ "$existing" == "$candidate" ]] && return 0
  done
  AGENTS_SELECTED+=("$candidate")
}

agent_selected() {
  local target="$1" existing
  for existing in ${AGENTS_SELECTED[@]+"${AGENTS_SELECTED[@]}"}; do
    [[ "$existing" == "$target" ]] && return 0
  done
  return 1
}

add_shim() {
  local candidate="$1"
  local existing

  for existing in ${SHIMS[@]+"${SHIMS[@]}"}; do
    [[ "$existing" == "$candidate" ]] && return 0
  done
  SHIMS+=("$candidate")
}

# Namespace réservé du template : `aic` et `aic-*` (cf. core/aic-surface-canonical).
# Un consommateur peut ajouter ses propres skills Claude — ils ne sont ni livrés
# ni maintenus par le template, donc n'ont pas à être pairés côté Codex ni à
# porter un workflow.md. Les exiger rendait `doctor` rouge sur un repo sain.
is_template_skill() {
  case "$1" in
    aic|aic-*) return 0 ;;
    *) return 1 ;;
  esac
}

NATIVE_SUPPORT_FILE=".ai/native-context-support.tsv"
NATIVE_SKIPPED=()
DEPRECATED_SKIPPED=()

# Agents dépréciés en v1.0 : valeur encore acceptée par copier.yml (retirer la
# valeur de `choices` ferait réinitialiser la réponse `agents` entière au défaut
# chez un consommateur existant — vérifié), mais plus aucun artefact rendu.
agent_deprecated() {
  case "$1" in
    gemini) return 0 ;;
    *) return 1 ;;
  esac
}

# Lecture native d'AGENTS.md confirmée au registre pour cet agent ?
# (core/agents-md-native-collapse-path : un shim dédié ne devient optionnel
# que si le statut est "confirmed" — pending = shim toujours requis.)
native_confirmed() {
  local agent="$1"
  [[ -f "$NATIVE_SUPPORT_FILE" ]] || return 1
  awk -F'\t' -v a="$agent" '$1 == a && $3 == "confirmed" { found=1 } END { exit found ? 0 : 1 }' "$NATIVE_SUPPORT_FILE"
}

answers_agents() {
  local file="$1"
  local yq_out

  [[ -f "$file" ]] || return 0

  if command -v yq >/dev/null 2>&1; then
    yq_out="$(yq eval -r '.agents[]? // empty' "$file" 2>/dev/null || true)"
    if [[ -n "$yq_out" ]]; then
      printf '%s\n' "$yq_out"
      return 0
    fi
  fi

  awk '
    /^[[:space:]]*agents:[[:space:]]*\[/ {
      line=$0
      sub(/^[^[]*\[/, "", line)
      sub(/\].*$/, "", line)
      gsub(/[" \t]/, "", line)
      n=split(line, values, ",")
      for (i = 1; i <= n; i++) if (values[i] != "") print values[i]
      next
    }
    /^[[:space:]]*agents:[[:space:]]*$/ { in_agents=1; next }
    in_agents && /^[^[:space:]-]/ { in_agents=0 }
    in_agents && /^[[:space:]]*-/ {
      line=$0
      sub(/^[[:space:]]*-[[:space:]]*/, "", line)
      sub(/[[:space:]]+#.*$/, "", line)
      gsub(/[" \t]/, "", line)
      if (line != "") print line
    }
  ' "$file"
}

load_agents() {
  local agent

  if [[ -f "$ANSWERS_FILE" ]]; then
    while IFS= read -r agent; do
      add_agent "$agent"
    done < <(answers_agents "$ANSWERS_FILE")
  fi

  # Le repo source dogfood n'a pas toujours de .copier-answers.yml. Dans ce cas,
  # conserver le comportement historique en validant les shims présents.
  if [[ "$(array_count ${AGENTS_SELECTED[@]+"${AGENTS_SELECTED[@]}"})" -eq 0 ]]; then
    [[ -f "CLAUDE.md" ]] && add_agent "claude"
    [[ -f "GEMINI.md" ]] && add_agent "gemini"
    [[ -f ".github/copilot-instructions.md" ]] && add_agent "copilot"
    [[ -d ".cursor" ]] && add_agent "cursor"
    [[ -d ".agents" ]] && add_agent "codex"
  fi

  return 0
}

shim_for_agent() {
  case "$1" in
    claude) printf 'CLAUDE.md' ;;
    gemini) printf 'GEMINI.md' ;;
    copilot) printf '.github/copilot-instructions.md' ;;
    *) return 1 ;;
  esac
}

build_shims() {
  local agent
  local shim

  add_shim "AGENTS.md"
  load_agents
  for agent in ${AGENTS_SELECTED[@]+"${AGENTS_SELECTED[@]}"}; do
    # Agent DÉPRÉCIÉ (v1.0) : la valeur reste acceptée dans `agents` pour ne pas
    # faire réinitialiser la réponse d'un consommateur existant, mais aucun
    # artefact n'est plus rendu — donc aucun shim n'est attendu. Un shim
    # résiduel, lui, reste validé normalement (cas d'un projet pré-v1.0).
    if agent_deprecated "$agent"; then
      shim="$(shim_for_agent "$agent" 2>/dev/null || true)"
      if [[ -n "$shim" && -f "$shim" ]]; then
        add_shim "$shim"
      else
        DEPRECATED_SKIPPED+=("$agent")
      fi
      continue
    fi

    if shim="$(shim_for_agent "$agent")"; then
      # Shim dédié absent + lecture native confirmée => optionnel (opt-out).
      # S'il existe (compat, ex enable_copilot_shim), on le valide normalement.
      if [[ ! -f "$shim" ]] && native_confirmed "$agent"; then
        NATIVE_SKIPPED+=("$agent")
        continue
      fi
      add_shim "$shim"
    fi
  done
}

CANONICAL=(
  ".ai/index.md"
  ".ai/reminder.md"
  ".ai/context-ignore.md"
  ".ai/modules.tsv"
  ".ai/rules/utility-reuse.md"
  ".ai/quality/QUALITY_GATE.md"
  ".ai/rules/core.md"
  ".ai/rules/quality.md"
  ".ai/rules/workflow.md"
  ".ai/rules/product.md"
)

build_shims

fail=0
ok() { printf "  \033[32m✓\033[0m %s\n" "$1"; }
ko() { printf "  \033[31m✗\033[0m %s\n" "$1"; fail=1; }

# Chemin d'un module déclaré absent par .ai/modules.tsv : son fichier n'est pas attendu.
belongs_to_absent_module() {
  [[ -r .ai/modules.tsv ]] && awk -F'\t' -v want="$1" '
    { sub(/\r$/, "") }
    $1 == "module" && $3 == "absent" { absent[$2] = 1 }
    $1 == "chemin" && $3 == want && ($2 in absent) { found = 1 }
    END { exit !found }
  ' .ai/modules.tsv
}

extract_restitution_block() {
  local file="$1"
  awk '
    /<!-- BEGIN AIC-RESTITUTION-CONDENSE -->/ { capture=1 }
    capture { print }
    capture && /<!-- END AIC-RESTITUTION-CONDENSE -->/ { found=1; exit }
    END { if (!found) exit 1 }
  ' "$file"
}

has_restitution_marker() {
  local file="$1"
  [[ -f "$file" ]] && grep -qE '<!-- (BEGIN|END) AIC-RESTITUTION-CONDENSE -->' "$file"
}

check_restitution_consumer() {
  local consumer="$1"
  local canonical_block="$2"
  local consumer_block

  if [[ ! -f "$consumer" ]]; then
    ko "$consumer manquant pour le condensé de restitution"
  elif ! consumer_block="$(extract_restitution_block "$consumer")"; then
    ko "$consumer ne porte pas un bloc AIC-RESTITUTION-CONDENSE complet"
  elif [[ "$consumer_block" != "$canonical_block" ]]; then
    ko "$consumer diverge de la source unique .ai/agent/response-style.md"
  else
    ok "$consumer aligné sur le condensé canonique"
  fi
}

check_restitution_parity() {
  local canonical=".ai/agent/response-style.md"
  local output_style=".claude/output-styles/aic-restitution.md"
  local canonical_block
  local consumer_has_marker=0

  if has_restitution_marker "AGENTS.md" || has_restitution_marker "$output_style"; then
    consumer_has_marker=1
  fi

  # Compatibilité avec les anciens scaffolds : seule la source canonique active
  # le contrat. Un consommateur ne peut donc pas désactiver le contrôle en
  # supprimant son propre bloc et ses deux marqueurs.
  if [[ ! -f "$canonical" ]]; then
    if [[ "$consumer_has_marker" -eq 1 ]]; then
      ko "$canonical manquant alors qu'un consommateur active le condensé de restitution"
    fi
    return 0
  fi
  if ! has_restitution_marker "$canonical"; then
    if [[ "$consumer_has_marker" -eq 1 ]]; then
      ko "$canonical ne porte pas le condensé activé par un consommateur"
    fi
    return 0
  fi
  if ! canonical_block="$(extract_restitution_block "$canonical")"; then
    ko "$canonical ne porte pas un bloc AIC-RESTITUTION-CONDENSE complet"
    return 0
  fi

  check_restitution_consumer "AGENTS.md" "$canonical_block"
  if agent_selected "claude" || [[ -f "$output_style" ]]; then
    check_restitution_consumer "$output_style" "$canonical_block"
  fi
}

echo "═══ check-shims ═══"

echo "[1/5] Index $INDEX"
if [[ -f "$INDEX" ]]; then ok "$INDEX présent"; else ko "$INDEX manquant"; fi

echo "[2/5] Shims ($(array_count ${SHIMS[@]+"${SHIMS[@]}"}) fichiers)"
for shim in ${SHIMS[@]+"${SHIMS[@]}"}; do
  if [[ ! -f "$shim" ]]; then
    ko "$shim manquant"
    continue
  fi
  grep -q "\.ai/index\.md" "$shim" || ko "$shim ne référence pas .ai/index.md"
  grep -qE "DOIS|MUST|MANDATORY" "$shim" || ko "$shim n'a pas de langage impératif"
  max_lines="$MAX_LINES_DEFAULT"
  [[ "$shim" == "AGENTS.md" ]] && max_lines="$MAX_LINES_AGENTS"
  lines=$(wc -l < "$shim" | tr -d ' ')
  if [[ "$lines" -gt "$max_lines" ]]; then
    ko "$shim dépasse $max_lines lignes ($lines)"
  else
    ok "$shim OK ($lines lignes)"
  fi
done
for agent in ${NATIVE_SKIPPED[@]+"${NATIVE_SKIPPED[@]}"}; do
  ok "$agent : shim dédié absent — AGENTS.md natif confirmé (registre)"
done
for agent in ${DEPRECATED_SKIPPED[@]+"${DEPRECATED_SKIPPED[@]}"}; do
  ok "$agent : agent déprécié (v1.0) — aucun shim attendu, valeur conservée pour la compat"
done

# AGENTS.md doit rester AUTO-SUFFISANT : porter les hard rules inline (pas un
# simple pointeur vers .ai/index.md), pour que l'indirection devienne optionnelle
# si un agent lit AGENTS.md nativement (#34235 ; core/agents-md-native-collapse-path).
if [[ -f "AGENTS.md" ]]; then
  if grep -qiE 'hard rules|règles dures' AGENTS.md; then
    ok "AGENTS.md auto-suffisant (hard rules inline)"
  else
    ko "AGENTS.md doit porter les hard rules inline (self-suffisance collapse-path, pas un simple pointeur)"
  fi
fi
check_restitution_parity

echo "[3/5] Cibles canoniques"
for target in "${CANONICAL[@]}"; do
  if [[ -f "$target" ]]; then ok "$target"; else ko "$target manquant"; fi
done

echo "[4/5] Pack A lean"
if [[ -f "$INDEX" ]]; then
  pack_a=$(awk '
    /^## À lire seulement/ {exit}
    {print}
  ' "$INDEX")
  words=$(printf '%s\n' "$pack_a" | wc -w | tr -d ' ')
  if [[ "$words" -gt "$MAX_PACK_A_WORDS" ]]; then
    ko "Pack A dépasse $MAX_PACK_A_WORDS mots ($words)"
  else
    ok "Pack A OK ($words mots)"
  fi
  if grep -qE '\.ai/quality/QUALITY_GATE\.md|\.ai/agent/|guardrails\.md|ls .*features|docs/reference|\.claude/skills' <<<"$pack_a"; then
    ko "Pack A réintroduit des charges on-demand (quality gate, agent docs, guardrails, listings, références, skills)"
  else
    ok "Pack A ne référence pas de charges on-demand"
  fi
  if grep -q "charge \`.ai/agent/\\*\`" "$INDEX"; then
    ko "Index impose encore .ai/agent/*"
  else
    ok ".ai/agent/* reste optionnel"
  fi
fi

echo "[5/5] Skills ↔ workflows"
skill_roots=()
[[ -d ".agents/skills" ]] && skill_roots+=(".agents/skills")
[[ -d ".claude/skills" ]] && skill_roots+=(".claude/skills")

if [[ "$(array_count ${skill_roots[@]+"${skill_roots[@]}"})" -eq 0 ]]; then
  ok "skills absents"
else
  require_skill_pairs=0
  if agent_selected "codex" && agent_selected "claude"; then
    require_skill_pairs=1
  fi
  project_owned_skipped=0
  for skill_root in ${skill_roots[@]+"${skill_roots[@]}"}; do
    peer_root=".claude/skills"
    root_agent="codex"
    if [[ "$skill_root" == ".claude/skills" ]]; then
      peer_root=".agents/skills"
      root_agent="claude"
    fi
    # Résidu de désélection (ex: codex retiré après scaffold) : le dossier existe
    # encore sur disque (copier update ne supprime pas les fichiers retirés du
    # rendu) mais son agent n'est plus sélectionné — ne pas le valider comme pairé.
    if ! agent_selected "$root_agent"; then
      # Un dossier de skills peut appartenir au projet hôte (ai_context installé
      # sans être versionné, agents=["claude"] alors que .agents/ préexiste au
      # dépôt). Ce n'est un résidu de désélection que s'il contient au moins un
      # skill du template (namespace aic/aic-*) ; sinon c'est un dossier tiers.
      template_skill_found=0
      for skill_dir in "$skill_root"/*; do
        [[ -d "$skill_dir" ]] || continue
        if is_template_skill "$(basename "$skill_dir")"; then
          template_skill_found=1
          break
        fi
      done
      if [[ "$template_skill_found" -eq 1 ]]; then
        ko "$skill_root présent mais agent '$root_agent' non sélectionné (résidu de désélection)"
      else
        ok "$skill_root appartient au projet (aucun skill du template) — dossier tiers ignoré"
      fi
      continue
    fi
    for skill_dir in "$skill_root"/*; do
      [[ -d "$skill_dir" ]] || continue
      skill_name="$(basename "$skill_dir")"
      # Skill project-owned : propriété du consommateur, hors contrat template.
      if ! is_template_skill "$skill_name"; then
        project_owned_skipped=$((project_owned_skipped + 1))
        continue
      fi
      peer_dir="$peer_root/$skill_name"
      if [[ "$require_skill_pairs" -eq 1 ]]; then
        [[ -d "$peer_dir" ]] && ok "$skill_root/$skill_name pairé" || ko "$skill_root/$skill_name sans pair $peer_root"
      else
        ok "$skill_root/$skill_name présent"
      fi
      [[ -f "$skill_dir/SKILL.md" ]] && ok "$skill_dir/SKILL.md" || ko "$skill_dir/SKILL.md manquant"
      [[ -f "$skill_dir/workflow.md" ]] && ok "$skill_dir/workflow.md" || ko "$skill_dir/workflow.md manquant"
      # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube
      # pendant que son propre processus enfant se termine perd son écriture
      # (« Interrupted system call ») ; une ligne ✓ ou ✗ manquait.
      workflow_refs=()
      while IFS= read -r workflow_ref; do
        workflow_refs+=("$workflow_ref")
      done < <(grep -RohE '\.ai/workflows/[A-Za-z0-9_.-]+\.md' "$skill_dir" 2>/dev/null | sort -u || true)
      for workflow_ref in ${workflow_refs[@]+"${workflow_refs[@]}"}; do
        [[ -z "$workflow_ref" ]] && continue
        if [[ -f "$workflow_ref" ]]; then
          ok "$skill_dir référence $workflow_ref"
        elif belongs_to_absent_module "$workflow_ref"; then
          ok "$skill_dir référence $workflow_ref (module non installé)"
        else
          ko "$skill_dir référence $workflow_ref manquant"
        fi
      done
    done
  done
  if [[ "$project_owned_skipped" -gt 0 ]]; then
    ok "$project_owned_skipped dossier(s) de skills project-owned ignoré(s) (hors namespace aic/aic-*)"
  fi
fi

echo
if [[ "$fail" -eq 0 ]]; then
  echo "✅ PASS"
  exit 0
else
  echo "❌ FAIL"
  exit 1
fi
