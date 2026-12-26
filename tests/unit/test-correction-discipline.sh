#!/bin/bash
# test-correction-discipline.sh — La règle « Corriger un défaut » a une source
# unique (.ai/agent/posture.md), une phrase ajoutée à la règle dure « Aucune
# supposition » d'AGENTS.md (30 lignes au plus, limite de check-shims.sh) et
# deux renvois là où une correction se décide : la ronde de correction d'aic-dev
# et la lecture d'une revue adverse. Le rappel de tour ne la porte pas : AGENTS.md
# est présent à chaque appel, le rappel s'ajoute à l'historique à chaque envoi
# (décision de Huy du 2026-12-09).
# La règle porte deux volets : quatre points à établir avant de corriger (cause,
# semblables, dépendants, reste) et un seuil de recul qui ramène au problème de
# départ. Les renvois ne recopient pas la règle : ils la nomment et la situent.
# La posture porte aussi, depuis le même retour, « partir de la solution la plus
# simple » : une solution plus lourde exige une raison prouvée et un coût chiffré.
# Origine : retour de Huy du 2026-12-09 (corrections non abouties et empilées),
# fiche workflow/agent-behavior.

set -euo pipefail

cd "$(dirname "$0")/../.."

fail() {
  echo "✗ $*" >&2
  exit 1
}

contains() {
  local file="$1" needle="$2" label="$3"
  [[ -f "$file" ]] || fail "$file absent"
  grep -qF -- "$needle" "$file" || fail "$file : $label (« $needle »)"
}

# 1. Source unique : les deux volets, dans le dépôt et dans le modèle distribué.
for file in .ai/agent/posture.md template/.ai/agent/posture.md.jinja; do
  contains "$file" "## Corriger un défaut" "section absente"
  for point in "**Cause**" "**Semblables**" "**Dépendants**" "**Reste**"; do
    contains "$file" "$point" "point à établir avant de corriger absent"
  done
  contains "$file" "elle ne se recopie pas" "le remède suggéré n'est plus traité comme une piste"
  contains "$file" "### Seuil de recul" "seuil de recul absent"
  contains "$file" "une deuxième correction vise le même problème de départ" "signal de la deuxième correction absent"
  contains "$file" "une correction révèle ou introduit un nouveau défaut" "signal du défaut révélé absent"
  contains "$file" "« famille récurrente »" "signal de la revue absent"
  contains "$file" "défaire les corrections puis reconcevoir" "comparaison des deux voies absente"
  # Le seuil est une étape d'analyse : un arrêt devant l'utilisateur ajouté ici ne
  # serait pas classé par l'option de chantier autonome (dev-chantier.md).
  contains "$file" "il ne crée aucun arrêt nouveau" "le seuil de recul redevient un arrêt devant l'utilisateur"
  contains "$file" 'selon le régime de confirmation existant (`.ai/agent/initiative-contract.md`)' "le renvoi au régime de confirmation existant a disparu"
done

# Hors première ligne (nom du projet), la copie du modèle reste identique.
diff <(tail -n +2 .ai/agent/posture.md) <(tail -n +2 template/.ai/agent/posture.md.jinja) >/dev/null \
  || fail "posture.md et sa copie du modèle divergent au-delà du titre"

# 2. La section ne se dédouble pas : un seul titre par fichier.
for file in .ai/agent/posture.md template/.ai/agent/posture.md.jinja; do
  count="$(grep -cF -- "## Corriger un défaut" "$file")"
  [[ "$count" -eq 1 ]] || fail "$file : section « Corriger un défaut » présente $count fois"
done

# 3. Phrase ajoutée à la règle dure « Aucune supposition » d'AGENTS.md, identique
#    dans la copie du modèle,
#    et absente du rappel de tour.
rule='Avant de corriger : prouver la cause, chercher les défauts semblables et ce qui dépend du code changé ; à la deuxième correction du même problème, repartir du problème de départ (`.ai/agent/posture.md`).'
for file in AGENTS.md template/AGENTS.md.jinja; do
  # Dans le modèle, le renvoi n'est rendu qu'avec le module « contrats » (core/noyau-et-modules).
  [[ "$file" == AGENTS.md ]] || rule="${rule% (*}{% if 'contrats' in modules %} (\`.ai/agent/posture.md\`){% endif %}."
  contains "$file" "$rule" "phrase sur les corrections absente ou modifiée"
  grep -F -- "$rule" "$file" | grep -F -- "- Aucune supposition :" >/dev/null \
    || fail "$file : la phrase n'est plus portée par la règle dure « Aucune supposition »"
done
for file in .ai/reminder.md template/.ai/reminder.md.jinja; do
  [[ -f "$file" ]] || fail "$file absent"
  if grep -qF -- "Corriger un défaut" "$file"; then
    fail "$file : la règle est revenue dans le rappel de tour (elle vit dans AGENTS.md)"
  fi
done

# 4. Ancrage de la ronde de correction.
for file in .ai/workflows/dev-annexe.md template/.ai/workflows/dev-annexe.md.jinja; do
  contains "$file" 'Toute correction suit « Corriger un défaut » de `.ai/agent/posture.md`' "la ronde de correction ne renvoie plus à la règle"
  contains "$file" "jamais un correctif à recopier" "la correction attendue du relecteur redevient un correctif"
  contains "$file" "déclenchent le seuil de recul de la même règle" "la ronde de correction ne déclenche plus le seuil de recul"
  contains "$file" "qui ne crée aucun arrêt nouveau" "la ronde de correction crée un arrêt que le chantier autonome ne classe pas"
done

# 5. Ancrage de la revue, dans les quatre copies du skill.
for file in .claude/skills/aic-review/workflow.md .agents/skills/aic-review/workflow.md \
  template/.claude/skills/aic-review/workflow.md.jinja template/.agents/skills/aic-review/workflow.md.jinja; do
  contains "$file" "appliquer « Corriger un défaut » de" "la revue ne renvoie plus à la règle"
  contains "$file" "une « famille récurrente » déclenche le seuil de recul" "la famille récurrente n'a plus de suite côté auteur"
done

# 6. Posture générale issue du même retour : partir de la solution la plus simple.
for file in .ai/agent/posture.md template/.ai/agent/posture.md.jinja; do
  contains "$file" "**Part de la solution la plus simple**" "posture « solution la plus simple » absente"
  contains "$file" "n'en retenir une plus lourde que pour une raison prouvée, son coût récurrent chiffré" "une solution plus lourde n'exige plus de raison prouvée ni de coût chiffré"
done

# 7. Le signal consommé existe toujours côté relecteur.
contains .ai/scripts/adverse-review.sh "famille récurrente" "le relecteur n'émet plus le signal de famille récurrente"

echo "✓ test-correction-discipline"
