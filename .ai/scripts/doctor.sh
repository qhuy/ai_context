#!/bin/bash
# doctor.sh — Diagnostic non destructif de l'installation ai-context.
#
# Usage :
#   bash .ai/scripts/doctor.sh
#   bash .ai/scripts/doctor.sh --strict
#
# Exit code :
#   0 = mode défaut (diagnostic informatif) ou aucun problème bloquant en --strict
#   1 = mode --strict + au moins un problème bloquant

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_vcs.sh
. "$script_dir/_vcs.sh"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"
repo_root="$(cd "$script_dir/../.." && pwd)"
cd "$repo_root"

fails=0
actions=()
strict=0

for arg in "$@"; do
  [[ "$arg" == "--strict" ]] && strict=1
done

ok() { echo "✓ $1"; }
warn() { echo "⚠ $1"; }
ko() {
  if [[ "$strict" -eq 1 ]]; then
    echo "✗ $1"
    fails=1
  else
    warn "$1"
  fi
}
add_action() { actions+=("$1"); }

echo "AI Context Doctor"
echo

if command -v jq >/dev/null 2>&1; then
  ok "jq found"
else
  ko "jq missing"
  add_action "installer jq (ex: brew install jq)"
fi

if command -v yq >/dev/null 2>&1; then
  yq_v="$(yq --version 2>/dev/null | sed -n 1p || true)"
  if yq_v4; then
    ok "yq v4 found"
  else
    warn "yq trouvé, mais pas yq v4 de mikefarah ($yq_v)"
    add_action "installer yq v4 (https://github.com/mikefarah/yq)"
  fi
else
  warn "yq missing (recommandé)"
  add_action "installer yq v4 (optionnel mais recommandé)"
fi

if command -v copier >/dev/null 2>&1; then
  ok "copier found"
else
  warn "copier missing (utile pour copier copy/update)"
  add_action "installer copier (pipx/pip/brew)"
fi

vcs="$(vcs_provider)"
ok "vcs provider: $vcs"

inside_git=0
case "$vcs" in
  git)
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      inside_git=1
      ok "git repo detected"
    else
      ko "vcs.provider=git mais aucun repo git detecte"
      add_action "corriger .ai/config.yml ou initialiser git"
    fi
    ;;
  tfvc)
    if [[ -n "$(_vcs_tf_cmd)" ]]; then
      ok "tfvc command found"
    else
      ko "vcs.provider=tfvc mais commande tf/tf.exe introuvable dans le PATH"
      add_action 'ajouter le wrapper au PATH du hook/CI (ex. export PATH="$HOME/.local/bin:$PATH"), ou installer Team Explorer Everywhere / tf.exe'
    fi
    ;;
  none)
    warn "aucun provider VCS detecte"
    add_action "configurer .ai/config.yml : vcs.provider: git|tfvc"
    ;;
esac

if [[ -f ".ai/index.md" ]]; then
  ok ".ai/index.md found"
else
  ko ".ai/index.md missing"
fi

if [[ -f ".ai/reminder.md" ]]; then
  ok ".ai/reminder.md found"
else
  ko ".ai/reminder.md missing"
fi

if [[ -f ".ai/.feature-index.json" ]]; then
  ok "feature index present"
else
  warn "feature index missing (.ai/.feature-index.json)"
  add_action "lancer bash .ai/scripts/build-feature-index.sh --write"
fi

# Mode « fiches hors VCS » (core/features-out-of-vcs) : visible d'un coup d'œil,
# parce qu'il change le critère des gates de fraîcheur.
if features_vcs_tracked; then
  ok "fiches hors VCS : inactif (features.vcs_tracked: true)"
else
  ok "fiches hors VCS : actif (features.vcs_tracked: false)"
  if [[ -f "$AI_CONTEXT_DOCS_BASELINE_FILE" ]]; then
    ok "baseline docs présente ($AI_CONTEXT_DOCS_BASELINE_FILE)"
  else
    ko "baseline docs absente ($AI_CONTEXT_DOCS_BASELINE_FILE) — les gates de fraîcheur ne verront aucune doc modifiée"
    add_action "lancer bash .ai/scripts/docs-baseline.sh --write"
  fi
fi

if [[ "$vcs" == "git" && "$inside_git" -eq 1 ]]; then
  # Le dossier que Git utilise vraiment : core.hooksPath relatif, complet ou en ~.
  hooks_dir="$(git rev-parse --git-path hooks 2>/dev/null || true)"
  hooks_dir="${hooks_dir%/}"
  if [[ "${hooks_dir##*/}" == ".githooks" ]]; then
    ok "git hooks path configured (.githooks)"
  else
    warn "git hooks path not set to .githooks"
    add_action "git config core.hooksPath .githooks"
  fi
else
  warn "git hooks check skipped (provider VCS: $vcs)"
fi

if [[ -f ".ai/scripts/check-shims.sh" ]]; then
  if bash .ai/scripts/check-shims.sh >/dev/null 2>&1; then
    ok "check-shims OK"
  else
    ko "check-shims failed"
    add_action "corriger les shims puis relancer bash .ai/scripts/check-shims.sh"
  fi
else
  ko ".ai/scripts/check-shims.sh missing"
fi

if [[ -f ".ai/scripts/check-features.sh" ]]; then
  if bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1; then
    ok "check-features OK (--no-write)"
  else
    ko "check-features failed"
    add_action "corriger le mesh puis relancer bash .ai/scripts/check-features.sh"
  fi
else
  ko ".ai/scripts/check-features.sh missing"
fi

if [[ -f ".ai/scripts/check-agent-config.sh" ]]; then
  if bash .ai/scripts/check-agent-config.sh >/dev/null 2>&1; then
    ok "check-agent-config OK"
  else
    ko "check-agent-config failed"
    add_action "corriger les configs agents puis relancer bash .ai/scripts/check-agent-config.sh"
  fi
else
  warn ".ai/scripts/check-agent-config.sh missing"
fi

if [[ -f ".ai/scripts/measure-context-size.sh" ]]; then
  if bash .ai/scripts/measure-context-size.sh >/dev/null 2>&1; then
    ok "measure-context-size readable"
  else
    warn "measure-context-size failed"
    add_action "inspecter bash .ai/scripts/measure-context-size.sh"
  fi
else
  warn ".ai/scripts/measure-context-size.sh missing"
fi

# python3 (optionnel — requis pour le comptage tiktoken exact dans measure-context-size)
if command -v python3 >/dev/null 2>&1; then
  ok "python3 found (measure-context-size peut utiliser tiktoken)"
else
  warn "python3 missing (mesure tokens limitée à l'estimation chars/4)"
  add_action "(optionnel) installer python3 + 'pip install tiktoken' pour le comptage exact"
fi

# .claude/settings.json — vérifier la présence des hooks attendus si Claude est utilisé
if [[ -f ".claude/settings.json" ]] && command -v jq >/dev/null 2>&1; then
  expected_hooks=("UserPromptSubmit" "PreToolUse" "PostToolUse" "Stop")
  missing_hooks=()
  for h in "${expected_hooks[@]}"; do
    if ! jq -e --arg h "$h" '.hooks[$h]? // empty | length > 0' .claude/settings.json >/dev/null 2>&1; then
      missing_hooks+=("$h")
    fi
  done
  if [[ ${#missing_hooks[@]} -eq 0 ]]; then
    ok ".claude/settings.json — hooks Claude présents (4/4)"
  else
    warn ".claude/settings.json — hooks manquants : ${missing_hooks[*]}"
    add_action "ouvrir Claude Code et activer les hooks via /hooks (ou re-scaffolder)"
  fi
fi

# Chaque hook livré dans .githooks, tel que Git le trouvera dans le dossier utilisé.
if [[ "$vcs" == "git" && "$inside_git" -eq 1 && "${hooks_dir##*/}" == ".githooks" && -d ".githooks" ]]; then
  missing=()
  not_exec=()
  chmod_args=""
  for h in .githooks/*; do
    [[ -f "$h" && "${h##*/}" != "README.md" ]] || continue
    used="$hooks_dir/${h##*/}"
    if [[ ! -f "$used" ]]; then
      missing+=("$used")
    elif [[ ! -x "$used" ]]; then
      not_exec+=("$used")
      chmod_args="$chmod_args \"$used\""
    fi
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    ko "hooks git absents — ils ne se déclencheront pas : ${missing[*]}"
    add_action "git config core.hooksPath .githooks"
  fi
  if [[ ${#not_exec[@]} -gt 0 ]]; then
    ko "hooks git non exécutables — les hooks resteront muets : ${not_exec[*]}"
    add_action "chmod +x$chmod_args"
  fi
  if [[ ${#missing[@]} -eq 0 && ${#not_exec[@]} -eq 0 ]]; then
    ok "hooks git exécutables"
  fi
fi

echo
if [[ ${#actions[@]} -gt 0 ]]; then
  echo "Next actions:"
  i=1
  for a in "${actions[@]}"; do
    echo "$i. $a"
    i=$((i + 1))
  done
fi

exit "$fails"
