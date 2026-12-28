#!/bin/bash
# test-restitution-load-trigger.sh — Le condensé de restitution dit quand charger
# le contrat complet (.ai/agent/response-style.md) : avant une question, un
# lancement de sous-agent ou de processus de fond, une décision ou une revue ;
# plafond de 2 000 octets par copie ; pas pour un résultat, une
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

# Le condensé tient en six points (2026-12-27, plan 3.1 accepté par Huy) : 1 970 octets,
# contre 2 153 avant. Toute croissance passe par ce test.
for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja \
  AGENTS.md template/AGENTS.md.jinja \
  .claude/output-styles/aic-restitution.md template/.claude/output-styles/aic-restitution.md.jinja; do
  block="$(awk '/BEGIN AIC-RESTITUTION-CONDENSE/{f=1}f{print}/END AIC-RESTITUTION-CONDENSE/{f=0}' "$file")"
  for needle in "**Parler simplement**, sans exception" "**Commencer par le résultat.**" "cinq constats au plus" "jamais une preuve ou une réserve utile" "Un émoji de la table du contrat ouvre une ligne, suivi de son mot" "Chaque avis d'un profil commence par son émoji et son poste" "Titres et tableaux" "Une question à la fois" "Un accord ne couvre que ce qui était proposé" "Modèle conseillé pour la suite : <modèle> — <niveau> · <raison>" "décider s'il faut déléguer"; do
    grep -qF -- "$needle" <<< "$block" || fail "$file : condensé sans « $needle »"
  done
  # Balises de module du modèle (core/noyau-et-modules) : absentes du texte rendu, donc non comptées.
  size="$(printf '%s\n' "$block" | sed 's/{%[^%]*%}//g' | LC_ALL=C wc -c | tr -d ' ')"
  [[ "$size" -le 2000 ]] || fail "$file : condensé de $size octets (plafond 2000)"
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
      "- **Processus en cours** : tant qu'une commande de fond, un agent délégué, une" \
      "⏳ en cours, ⏸️ en attente, ⛔ bloqué, ✅ fait et vérifié" \
      "L'état est vérifié par une commande avant d'être écrit, jamais de" \
      "reste affiché une fois avec sa" \
      "quand tout est clos, le tableau est donné une dernière fois."; do
    grep -qF -- "$needle" "$file" || fail "$file : tableau des processus sans « $needle »"
  done
done

# Le contrat complet tient en 7 300 octets par copie (2026-12-27 : 10 103 octets ramenés
# à 7 190). Une règle nouvelle en remplace une autre ou se fait plus courte.
for file in .ai/agent/response-style.md template/.ai/agent/response-style.md.jinja; do
  size="$(LC_ALL=C wc -c < "$file" | tr -d ' ')"
  [[ "$size" -le 7300 ]] || fail "$file : contrat de $size octets (plafond 7300)"
done

echo "✅ test-restitution-load-trigger PASS"
