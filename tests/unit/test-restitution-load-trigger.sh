#!/bin/bash
# test-restitution-load-trigger.sh — Le condensé de restitution dit quand charger
# le contrat complet (.ai/agent/response-style.md) : avant une question, un
# lancement de sous-agent ou de processus de fond, une décision ou une revue ;
# plafond de 2 153 octets par copie ; pas pour un résultat, une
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
  for needle in "à charger avant une question" "lancement de sous-agent ou de processus de fond" "une décision ou une revue" "pas pour un résultat, une explication ou un avancement sans question"; do
    grep -qF -- "$needle" <<< "$block" || fail "$file : déclencheur du contrat complet incomplet (« $needle »)"
  done
done

# Le condensé porte le plafond de structure, l'absence de récit de démarche et les
# balises émojis, sans dépasser 2153 octets : taille validée par l'utilisateur le
# 2026-12-02 (1860 avant leur ajout, 2129 avant le déclencheur « processus de fond »,
# accord de Huy du 2026-12-02). Toute croissance passe par ce test.
for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja \
  AGENTS.md template/AGENTS.md.jinja \
  .claude/output-styles/aic-restitution.md template/.claude/output-styles/aic-restitution.md.jinja; do
  block="$(awk '/BEGIN AIC-RESTITUTION-CONDENSE/{f=1}f{print}/END AIC-RESTITUTION-CONDENSE/{f=0}' "$file")"
  for needle in "cinq constats au plus" "Pas de récit de démarche" "Un émoji de la table du contrat ouvre une ligne, toujours suivi de son mot" "tableau pour comparer ou chiffrer" "la matière absorbée, les appels restants et le coût de coordination"; do
    grep -qF -- "$needle" <<< "$block" || fail "$file : condensé sans « $needle »"
  done
  # Balises de module du modèle (core/noyau-et-modules) : absentes du texte rendu, donc non comptées.
  size="$(printf '%s\n' "$block" | sed 's/{%[^%]*%}//g' | LC_ALL=C wc -c | tr -d ' ')"
  [[ "$size" -le 2153 ]] || fail "$file : condensé de $size octets (plafond 2153)"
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

# Tableau des processus en cours (2026-12-02) : états, vérification par commande,
# fin tranchée (dernier affichage avec ✅, puis plus de tableau).
for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja; do
  for needle in "❓ décision attendue · ⏳ en cours · ⏸️ en attente" \
      "- **Processus en cours** : tant qu'une commande de fond, un agent délégué," \
      "⏳ en cours, ⏸️ en attente, ⛔ bloqué, ✅ fait et vérifié" \
      "d'être écrit, jamais de mémoire" \
      "reste affiché" \
      "annoncé une fois, avec sa raison, puis la ligne est retirée" \
      "Quand la dernière ligne est close (terminée ou abandonnée), le tableau est" \
      "donné une dernière fois ; les réponses suivantes n'en portent plus."; do
    grep -qF -- "$needle" "$file" || fail "$file : tableau des processus sans « $needle »"
  done
done

# Le contrat complet tient en 10 500 octets par copie (2026-12-25 : 26 915 octets
# ramenés à 10 103). Une règle nouvelle en remplace une autre ou se fait plus courte.
for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja; do
  size="$(LC_ALL=C wc -c < "$file" | tr -d ' ')"
  [[ "$size" -le 10500 ]] || fail "$file : contrat de $size octets (plafond 10500)"
done

echo "✅ test-restitution-load-trigger PASS"
