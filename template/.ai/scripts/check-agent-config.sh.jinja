#!/bin/bash
# check-agent-config.sh — Valide les configs agents sans modifier le repo.
#
# Vérifie :
#   - .claude/settings.json si présent : JSON valide, hooks attendus, commandes
#     avec timeout et scripts référencés existants.
#   - .codex/*.json avec objet hooks (ex .codex/hooks.json) : même rigueur que
#     le bloc Claude — command non vide, timeout entier positif obligatoire
#     (défaut Codex 600s jugé trop laxiste), scripts référencés existants.
#   - autres fichiers .codex/* : références vers .ai/scripts/*.sh existantes et
#     signaux de risque documentés en warning.
#
# Usage : bash .ai/scripts/check-agent-config.sh

set -euo pipefail

cd "$(dirname "$0")/../.."

# Un jq natif Windows (Git Bash) termine ses lignes par CRLF : `-b` les rend telles quelles.
if command -v jq >/dev/null 2>&1; then
  case "${OSTYPE:-}" in msys*|cygwin*) jq() { command jq -b "$@"; } ;; esac
fi

fail=0
warn_count=0

ok() { printf "  \033[32m✓\033[0m %s\n" "$1"; }
warn() { printf "  \033[33m⚠\033[0m %s\n" "$1" >&2; warn_count=$((warn_count + 1)); }
ko() { printf "  \033[31m✗\033[0m %s\n" "$1" >&2; fail=1; }

extract_script_refs() {
  printf '%s\n' "$1" \
    | grep -oE '(\./)?\.ai/scripts/[A-Za-z0-9._/-]+\.sh' \
    | sed 's#^\./##' \
    | sort -u || true
}

check_command_refs() {
  local label="$1"
  local command_text="$2"
  local refs ref found=0
  refs="$(extract_script_refs "$command_text")"
  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    found=1
    if [[ -f "$ref" ]]; then
      ok "$label référence $ref"
    else
      ko "$label référence un script absent : $ref"
    fi
  done <<< "$refs"
  if [[ "$found" -eq 0 ]]; then
    warn "$label ne référence aucun script .ai/scripts/*.sh versionné"
  fi
}

# Sur Stop, seul le JSON decision:block bloque : le code retour du primitive brut
# check-feature-freshness.sh y est ignoré (codex-hooks-parity), même dans une commande
# composée : stop-doc-gate.sh et stop-sequence.sh portent ce contrôle sans citer ce nom.
check_stop_hooks() {
  local file="$1" cmd
  local -a cmds=()
  # Lire d'abord, écrire ensuite : avec le Bash 3.2 de macOS, une boucle nourrie par `< <(…)` qui
  # écrit (ok, warn, ko) pendant que la commande tourne encore peut voir son écriture interrompue
  # (« Interrupted system call ») et le script s'arrêter en perdant des lignes. Chaque boucle de
  # ce script range donc toute son entrée dans un tableau, puis parcourt ce tableau.
  while IFS= read -r cmd; do cmds+=("$cmd"); done < <(jq -r '.hooks.Stop[]?.hooks[]?.command // empty' "$file" 2>/dev/null || true)
  for cmd in ${cmds[@]+"${cmds[@]}"}; do
    [[ -z "$cmd" ]] && continue
    if [[ "$cmd" == *check-feature-freshness.sh* ]]; then
      ko "$file : hook Stop qui lance check-feature-freshness.sh directement (code retour ignoré sur Stop) — utiliser stop-doc-gate.sh"
    fi
  done
}

echo "═══ check-agent-config ═══"

if [[ -f ".claude/settings.json" ]]; then
  if ! command -v jq >/dev/null 2>&1; then
    ko "jq requis pour valider .claude/settings.json"
  elif ! jq empty .claude/settings.json >/dev/null 2>&1; then
    ko ".claude/settings.json n'est pas un JSON valide"
  else
    ok ".claude/settings.json JSON valide"

    if jq -e '.hooks? | type == "object"' .claude/settings.json >/dev/null 2>&1; then
      ok ".claude/settings.json contient hooks"
    else
      ko ".claude/settings.json ne contient pas hooks objet"
    fi

    expected_hooks="UserPromptSubmit PreToolUse PostToolUse Stop"
    for hook_name in $expected_hooks; do
      if jq -e --arg h "$hook_name" '.hooks[$h]? | type == "array" and length > 0' .claude/settings.json >/dev/null 2>&1; then
        ok "hook Claude présent : $hook_name"
      else
        ko "hook Claude manquant ou vide : $hook_name"
      fi
    done

    lines=()
    while IFS= read -r line; do lines+=("$line"); done < <(jq -r '.. | objects | select(.type? == "command") | [.command // "", (.timeout // "")] | @tsv' .claude/settings.json)
    for line in ${lines[@]+"${lines[@]}"}; do
      IFS=$'\t' read -r command_text timeout_value <<< "$line"
      [[ -z "$command_text" ]] && { ko "hook Claude command vide"; continue; }
      if [[ -z "$timeout_value" || ! "$timeout_value" =~ ^[0-9]+$ || "$timeout_value" -le 0 ]]; then
        ko "hook Claude sans timeout positif : $command_text"
      else
        ok "timeout hook Claude OK (${timeout_value}s)"
      fi
      check_command_refs "hook Claude" "$command_text"
    done
    check_stop_hooks .claude/settings.json
  fi
else
  ok "aucune config Claude à valider"
fi

codex_files=""
if [[ -d ".codex" ]]; then
  while IFS= read -r f; do
    codex_files+="$f"$'\n'
  done < <(find .codex -maxdepth 2 -type f \( -name '*.json' -o -name '*.toml' -o -name '*.yaml' -o -name '*.yml' \) | sort)
fi

if [[ -z "$codex_files" ]]; then
  ok "aucune config Codex à valider"
else
  while IFS= read -r file; do
    [[ -z "$file" ]] && continue
    ok "config Codex détectée : $file"

    if [[ "$file" == *.json ]]; then
      if ! command -v jq >/dev/null 2>&1; then
        ko "jq requis pour valider $file"
        continue
      fi
      if ! jq empty "$file" >/dev/null 2>&1; then
        ko "$file n'est pas un JSON valide"
        continue
      fi
      if jq -e '.hooks? | type == "object"' "$file" >/dev/null 2>&1; then
        # Config hooks Codex (contrat codex-hooks-parity) : validation stricte.
        if jq -e '.hooks | length > 0' "$file" >/dev/null 2>&1; then
          ok "$file contient un objet hooks non vide"
        else
          ko "$file : objet hooks vide"
        fi
        # Un événement vide ou une entrée sans type "command" = hook
        # silencieusement mort côté Codex : fail plutôt que garantie fantôme.
        lines=()
        while IFS= read -r line; do lines+=("$line"); done < <(jq -r '.hooks | to_entries[] | select((.value | type == "array") and (.value | length == 0)) | .key' "$file")
        for ev in ${lines[@]+"${lines[@]}"}; do
          [[ -z "$ev" ]] && continue
          ko "$file : événement $ev mappé sur un tableau vide"
        done
        dead_groups="$(jq -r '[.hooks[]?[]? | select(((.hooks // []) | length) == 0 and ((.type? // "") != "command"))] | length' "$file")"
        if [[ "$dead_groups" =~ ^[0-9]+$ && "$dead_groups" -gt 0 ]]; then
          ko "$file : $dead_groups groupe(s) de hooks sans entrée exécutable"
        fi
        bad_entries="$(jq -r '[.hooks[]?[]? | (.hooks // [])[] | select((.type? // "") != "command")] | length' "$file")"
        if [[ "$bad_entries" =~ ^[0-9]+$ && "$bad_entries" -gt 0 ]]; then
          ko "$file : $bad_entries entrée(s) de hook sans type \"command\""
        fi
        known_events="SessionStart SubagentStart PreToolUse PermissionRequest PostToolUse PreCompact PostCompact UserPromptSubmit SubagentStop Stop"
        lines=()
        while IFS= read -r line; do lines+=("$line"); done < <(jq -r '.hooks | keys[]' "$file")
        for ev in ${lines[@]+"${lines[@]}"}; do
          [[ -z "$ev" ]] && continue
          case " $known_events " in
            *" $ev "*) : ;;
            *) ko "$file : événement hors surface Codex documentée (2026-07) : $ev" ;;
          esac
        done
        lines=()
        while IFS= read -r line; do lines+=("$line"); done < <(jq -r '.. | objects | select(.type? == "command") | [.command // "", (.timeout // "")] | @tsv' "$file")
        for line in ${lines[@]+"${lines[@]}"}; do
          IFS=$'\t' read -r command_text timeout_value <<< "$line"
          [[ -z "$command_text" ]] && { ko "hook Codex command vide ($file)"; continue; }
          if [[ -z "$timeout_value" || ! "$timeout_value" =~ ^[0-9]+$ || "$timeout_value" -le 0 ]]; then
            ko "hook Codex sans timeout positif : $command_text"
          else
            ok "timeout hook Codex OK (${timeout_value}s)"
          fi
          check_command_refs "hook Codex" "$command_text"
        done
        check_stop_hooks "$file"
      else
        lines=()
        while IFS= read -r line; do lines+=("$line"); done < <(jq -r '.. | objects | (.command? // .cmd? // empty)' "$file")
        for command_text in ${lines[@]+"${lines[@]}"}; do
          [[ -n "$command_text" ]] && check_command_refs "$file" "$command_text"
        done
      fi
    else
      lines=()
      while IFS= read -r line; do lines+=("$line"); done < <(awk '
        /^[[:space:]]*(command|cmd)[[:space:]]*=/ {
          line=$0
          sub(/^[^=]*=[[:space:]]*/, "", line)
          gsub(/^["'\''"]|["'\''"][[:space:]]*$/, "", line)
          print line
        }
      ' "$file")
      for command_text in ${lines[@]+"${lines[@]}"}; do
        [[ -n "$command_text" ]] && check_command_refs "$file" "$command_text"
      done
    fi
  done <<< "$codex_files"

  if grep -RiqE 'auto[-_]?review|additionalContext|prompt_hook|agent_hook|llm' .codex 2>/dev/null; then
    warn ".codex contient des signaux non déterministes ou injection contexte ; ne pas les traiter comme garanties"
  fi
fi

echo
if [[ "$fail" -eq 0 ]]; then
  if [[ "$warn_count" -gt 0 ]]; then
    echo "⚠️  PASS avec $warn_count warning(s)"
  else
    echo "✅ PASS"
  fi
  exit 0
else
  echo "❌ FAIL"
  exit 1
fi
