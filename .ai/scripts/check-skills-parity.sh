#!/bin/bash
# check-skills-parity.sh — Vérifie que .claude/skills/ et .agents/skills/
# restent en parité de contenu (pilotage P8, 2026-07-24).
#
# Contrat (workflow/intentional-skills) : les mêmes skills publics existent,
# identiques, côté Claude et Codex. Une divergence silencieuse entre les deux
# arbres est un bug — ce check la bloque au lieu de compter sur la discipline
# du mainteneur.
#
# Exception intentionnelle connue et documentée : `disable-model-invocation:
# true` dans le frontmatter de `aic/SKILL.md` et de `aic-onboard/SKILL.md`
# (skills réservés à l'invocation explicite par l'utilisateur : `aic-onboard`
# scaffolde des fichiers sous `.ai/project/**`), uniquement pertinent côté
# Claude (contrôle l'auto-invocation par le modèle) — absent côté Codex,
# retiré des deux copies avant comparaison. Les autres skills `aic-*` restent
# invocables par intention : c'est le contrat de `workflow/intentional-skills`.
#
# Si un seul des deux arbres est présent (agent non sélectionné), le check
# passe silencieusement : rien à comparer.
#
# PÉRIMÈTRE — namespace réservé `aic` / `aic-*` uniquement. Le contrat de parité
# porte sur les skills *publics livrés par le template*, pas sur ceux qu'un
# consommateur ajoute dans son propre repo : un skill project-owned n'a aucune
# raison d'avoir un pair Codex, et l'exiger transformait le gate en générateur de
# faux échecs (mesuré : 311 divergences sur un repo sain de 50 skills projet).
# Les dossiers hors namespace sont comptés et affichés, jamais bloquants.
#
# Usage : bash .ai/scripts/check-skills-parity.sh

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
cd "$repo_root"

fail=0
ok() { printf "  \033[32m✓\033[0m %s\n" "$1"; }
ko() { printf "  \033[31m✗\033[0m %s\n" "$1" >&2; fail=1; }

echo "═══ check-skills-parity ═══"

CLAUDE_DIR=".claude/skills"
AGENTS_DIR=".agents/skills"

if [[ ! -d "$CLAUDE_DIR" || ! -d "$AGENTS_DIR" ]]; then
  ok "un seul agent (ou aucun) sélectionné — rien à comparer"
  echo "✅ PASS"
  exit 0
fi

# Retire la seule exception intentionnelle connue avant comparaison, et uniquement
# pour les deux skills autorisés à la porter (`aic`, `aic-onboard`) : partout
# ailleurs le marqueur est une divergence réelle — une désactivation accidentelle
# d'`aic-frame` ou d'`aic-ship` ne doit pas passer silencieusement.
normalize() {
  local file="$1" rel="$2"
  case "$rel" in
    aic/SKILL.md|aic-onboard/SKILL.md) grep -v '^disable-model-invocation:[[:space:]]*true[[:space:]]*$' "$file" 2>/dev/null || true ;;
    *) cat "$file" 2>/dev/null ;;
  esac
}

# Le chemin appartient-il au namespace réservé du template ? Le premier segment
# ($1 est relatif à la racine d'un arbre de skills) doit être `aic` ou `aic-*`.
is_template_skill() {
  case "${1%%/*}" in
    aic|aic-*) return 0 ;;
    *) return 1 ;;
  esac
}

# Dossiers project-owned : hors contrat, comptés pour rester visibles.
project_owned() {
  local root="$1" name
  for name in "$root"/*; do
    [[ -d "$name" ]] || continue
    is_template_skill "$(basename "$name")" || printf '%s\n' "$(basename "$name")"
  done
}
project_count=$(
  { project_owned "$CLAUDE_DIR"; project_owned "$AGENTS_DIR"; } | sort -u | grep -c . || true
)

diff_count=0
while IFS= read -r rel; do
  is_template_skill "$rel" || continue
  claude_file="$CLAUDE_DIR/$rel"
  agents_file="$AGENTS_DIR/$rel"
  if [[ ! -f "$agents_file" ]]; then
    ko "$rel présent côté Claude, absent côté Codex ($agents_file)"
    diff_count=$((diff_count + 1))
    continue
  fi
  if ! diff -q <(normalize "$claude_file" "$rel") <(normalize "$agents_file" "$rel") >/dev/null 2>&1; then
    ko "$rel diverge entre .claude/skills et .agents/skills"
    diff_count=$((diff_count + 1))
  fi
done < <(cd "$CLAUDE_DIR" && find . -type f | sed 's#^\./##' | sort)

while IFS= read -r rel; do
  is_template_skill "$rel" || continue
  [[ -f "$CLAUDE_DIR/$rel" ]] || { ko "$rel présent côté Codex, absent côté Claude ($CLAUDE_DIR/$rel)"; diff_count=$((diff_count + 1)); }
done < <(cd "$AGENTS_DIR" && find . -type f | sed 's#^\./##' | sort)

if [[ "$project_count" -gt 0 ]]; then
  ok "$project_count skill(s) project-owned hors namespace aic/aic-* : hors contrat de parité"
fi

if [[ "$diff_count" -eq 0 ]]; then
  ok "les skills aic/aic-* sont en parité (hors exception documentée)"
  echo "✅ PASS"
  exit 0
else
  echo "❌ FAIL — $diff_count divergence(s)"
  exit 1
fi
