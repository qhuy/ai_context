#!/bin/bash
# test-restitution-load-trigger.sh — Le condensé de restitution dit quand charger
# le contrat complet (.ai/agent/response-style.md) : avant une question, un
# lancement de sous-agent, une décision ou une revue ; pas pour un résultat, une
# explication ou un avancement sans question. L'ancien déclencheur flou
# (« clôture significative ») ne revient sur aucune copie.
# Origine : lot 3 de quality/allegement-regles-fin-de-tache, fiche workflow/agent-behavior.
# L'égalité des copies du condensé reste vérifiée par check-shims.sh.

set -euo pipefail

cd "$(dirname "$0")/../.."

fail() {
  echo "✗ $*" >&2
  exit 1
}

condensed() {
  awk '/BEGIN AIC-RESTITUTION-CONDENSE/{f=1;next}/END AIC-RESTITUTION-CONDENSE/{f=0}f' "$1"
}

for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja \
  AGENTS.md template/AGENTS.md.jinja \
  .claude/output-styles/aic-restitution.md template/.claude/output-styles/aic-restitution.md.jinja; do
  [[ -f "$file" ]] || fail "$file absent"
  block="$(condensed "$file")"
  [[ -n "$block" ]] || fail "$file : condensé absent"
  for needle in "à charger avant une question" "lancement de sous-agent" "une décision ou une revue" "pas pour un résultat, une explication ou un avancement sans question"; do
    grep -qF -- "$needle" <<< "$block" || fail "$file : déclencheur du contrat complet incomplet (« $needle »)"
  done
done

# Le condensé porte le plafond de structure, l'absence de récit de démarche et les
# balises émojis, sans dépasser 2129 octets : taille validée par l'utilisateur le
# 2026-12-02 (1860 avant leur ajout). Toute croissance passe par ce test.
for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja \
  AGENTS.md template/AGENTS.md.jinja \
  .claude/output-styles/aic-restitution.md template/.claude/output-styles/aic-restitution.md.jinja; do
  block="$(awk '/BEGIN AIC-RESTITUTION-CONDENSE/{f=1}f{print}/END AIC-RESTITUTION-CONDENSE/{f=0}' "$file")"
  for needle in "cinq constats au plus" "Pas de récit de démarche" "Un émoji de la table du contrat ouvre une ligne, toujours suivi de son mot" "tableau pour comparer ou chiffrer" "la matière absorbée, les appels restants et le coût de coordination"; do
    grep -qF -- "$needle" <<< "$block" || fail "$file : condensé sans « $needle »"
  done
  size="$(printf '%s\n' "$block" | LC_ALL=C wc -c | tr -d ' ')"
  [[ "$size" -le 2129 ]] || fail "$file : condensé de $size octets (plafond 2129)"
done

for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja \
  AGENTS.md template/AGENTS.md.jinja \
  .claude/output-styles/aic-restitution.md template/.claude/output-styles/aic-restitution.md.jinja \
  .agents/skills/aic-diagnose/workflow.md .claude/skills/aic-diagnose/workflow.md \
  template/.agents/skills/aic-diagnose/workflow.md.jinja template/.claude/skills/aic-diagnose/workflow.md.jinja; do
  if grep -qF "clôture significative" "$file"; then
    fail "$file : déclencheur flou « clôture significative » réintroduit"
  fi
done

echo "✅ test-restitution-load-trigger PASS"
