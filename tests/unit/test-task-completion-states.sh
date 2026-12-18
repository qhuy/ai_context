#!/bin/bash
# test-task-completion-states.sh — Les consignes distinguent lecture,
# modification vérifiée (gate proportionnée sans suite complète, lots 4 et 4b) et
# livraison (validation complète, suite comprise) ; la gate sépare ce que l'agent
# fait lui-même des protections garanties ailleurs.

set -euo pipefail

cd "$(dirname "$0")/../.."

fail() {
  echo "✗ $*" >&2
  exit 1
}

assert_contains() {
  local file="$1"
  local pattern="$2"
  local message="$3"
  grep -qF "$pattern" "$file" || fail "$file : $message"
}

contract_files=(
  .ai/index.md
  template/.ai/index.md.jinja
  AGENTS.md
  template/AGENTS.md.jinja
  template/.github/copilot-instructions.md.jinja
  .ai/reminder.md
  template/.ai/reminder.md.jinja
  .ai/quality/QUALITY_GATE.md
  template/.ai/quality/QUALITY_GATE.md.jinja
  .ai/workflows/quality-gate.md
  template/.ai/workflows/quality-gate.md.jinja
  .ai/workflows/evidence-discipline.md
  template/.ai/workflows/evidence-discipline.md.jinja
)

for file in "${contract_files[@]}"; do
  [[ -f "$file" ]] || fail "$file absent"
  assert_contains "$file" "Lecture terminée" "état de lecture absent"
  assert_contains "$file" "Modification vérifiée" "état de modification absent"
  assert_contains "$file" "Prêt à livrer" "état de livraison absent"
  assert_contains "$file" "validation complète" "validation complète des modifications non conservée"
done

for file in .ai/index.md template/.ai/index.md.jinja AGENTS.md template/AGENTS.md.jinja template/.github/copilot-instructions.md.jinja .ai/reminder.md template/.ai/reminder.md.jinja; do
  assert_contains "$file" "durable" "la lecture n'est pas définie par l'absence de modification durable"
  assert_contains "$file" "doute" "le doute ne renvoie pas vers la validation d'une modification"
  assert_contains "$file" "sans commit" "les modifications sans commit ne sont pas couvertes"
  assert_contains "$file" "seul état" "l'état qui autorise une livraison n'est pas exclusif"
  assert_contains "$file" "accord humain" "l'accord humain pour commit ou PR n'est pas rappelé"
done

assert_contains template/.ai/reminder.md.jinja "no lasting change" "rappel anglais : lecture non définie"
assert_contains template/.ai/reminder.md.jinja "when in doubt" "rappel anglais : doute non traité"

for file in .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja; do
  assert_contains "$file" "check-review-evidence.sh" "preuve de revue retirée de la validation"
  assert_contains "$file" "check-baseline-regression.sh" "contrôle de non-régression retiré de la validation"
done

for file in .ai/index.md template/.ai/index.md.jinja AGENTS.md template/AGENTS.md.jinja template/.github/copilot-instructions.md.jinja .ai/reminder.md template/.ai/reminder.md.jinja .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja .ai/workflows/document-feature.md template/.ai/workflows/document-feature.md.jinja; do
  if grep -qE 'Avant DONE|Before DONE|avant de déclarer une tâche DONE|before declaring a task DONE' "$file"; then
    fail "$file : ancienne formulation générale ambiguë autour de DONE"
  fi
done

for file in .ai/rules/quality.md template/.ai/rules/quality.md.jinja .ai/rules/workflow.md template/.ai/rules/workflow.md.jinja .ai/context-ignore.md template/.ai/context-ignore.md.jinja .ai/workflows/document-feature.md template/.ai/workflows/document-feature.md.jinja; do
  if grep -qi 'près de DONE' "$file"; then
    fail "$file : le chargement de la gate reste lié au mot DONE ambigu"
  fi
done

for file in .ai/workflows/evidence-discipline.md template/.ai/workflows/evidence-discipline.md.jinja; do
  if grep -qE "gate d'un DONE|avant DONE|empêche le DONE|ou un DONE|exigée avant DONE" "$file"; then
    fail "$file : la discipline de preuve conserve un DONE général ambigu"
  fi
done

# Les DONE internes au cycle de vie d'une fiche et aux contrats de sortie restent.
assert_contains .ai/workflows/document-feature.md 'Garder les codes `DONE`' "contrat de sortie documentaire altéré"
assert_contains template/.ai/workflows/document-feature.md.jinja 'Garder les codes `DONE`' "miroir du contrat de sortie altéré"
assert_contains .ai/workflows/document-feature.md 'Pas de DONE sans evidence.' "invariant feature-done altéré"
assert_contains template/.ai/workflows/document-feature.md.jinja 'Pas de DONE sans evidence.' "miroir de l'invariant feature-done altéré"

# Lot 2 de quality/allegement-regles-fin-de-tache : la définition complète des
# trois états n'est écrite qu'une fois, dans la gate ; les autres copies longues
# la résument et y renvoient. Les surfaces toujours chargées gardent leur phrase.
state_source_marker="caches internes des commandes de lecture"
state_source_files=(.ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja)
for file in "${state_source_files[@]}"; do
  assert_contains "$file" "$state_source_marker" "définition de référence des états absente"
  assert_contains "$file" "seul état" "la source ne dit pas quel état autorise la livraison"
  assert_contains "$file" "accord humain" "la source ne rappelle pas l'accord humain"
  assert_contains "$file" "docs impactées" "la source n'exige pas les docs impactées"
done
state_copies="$(git grep -l -F "$state_source_marker" -- .ai template AGENTS.md CLAUDE.md .agents .claude 2>/dev/null | sort | tr '\n' ' ')"
[[ "$state_copies" == ".ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja " ]] \
  || fail "définition complète des états recopiée hors de la gate : $state_copies"
for file in .ai/index.md template/.ai/index.md.jinja \
  .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja \
  .ai/workflows/evidence-discipline.md template/.ai/workflows/evidence-discipline.md.jinja; do
  assert_contains "$file" ".ai/workflows/quality-gate.md" "le résumé des états ne renvoie pas à la définition de référence"
done

# Lot 1 de quality/allegement-regles-fin-de-tache : la gate et feature-done
# réutilisent un résultat déjà rendu, et un contrôle impossible n'est pas relancé.
for file in .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja \
  .ai/workflows/feature-done.md template/.ai/workflows/feature-done.md.jinja \
  .agents/skills/aic-ship/workflow.md template/.agents/skills/aic-ship/workflow.md.jinja \
  .claude/skills/aic-ship/workflow.md template/.claude/skills/aic-ship/workflow.md.jinja; do
  assert_contains "$file" "check-baseline-regression.sh --reuse" "la non-régression ne réutilise pas un résultat déjà rendu"
done

for file in .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja; do
  assert_contains "$file" "ni l'environnement ni les versions d'outils" "limite de --reuse non écrite"
  assert_contains "$file" "jamais mémorisés" "inconclusive/skipped mémorisés selon la gate"
  assert_contains "$file" "contient un fichier ignoré" "exception « fiches ignorées » de --reuse absente"
  assert_contains "$file" "base-introuvable" "skipped base-introuvable non distingué"
done

for file in .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja \
  .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja \
  .ai/workflows/feature-done.md template/.ai/workflows/feature-done.md.jinja \
  .ai/workflows/dev.md template/.ai/workflows/dev.md.jinja \
  .agents/skills/aic-ship/workflow.md template/.agents/skills/aic-ship/workflow.md.jinja \
  .claude/skills/aic-ship/workflow.md template/.claude/skills/aic-ship/workflow.md.jinja; do
  # La consigne de non-relance et son blocage tiennent sur la même ligne.
  grep -F 'base-non-creee' "$file" | grep -F 'ne pas relancer' | grep -E '❌|NO-GO|STOP' >/dev/null \
    || fail "$file : base-non-creee sans consigne de non-relance bloquante"
  if grep -F 'base-non-creee' "$file" | grep -E 'base-non-creee[^;]*→ (✅|⚠️)' >/dev/null; then
    fail "$file : base-non-creee rendu vert ou simple avertissement"
  fi
done

# Lot 4 de quality/allegement-regles-fin-de-tache (expérience, accord de Huy du
# 2026-11-23) : « Modification vérifiée » ne lance plus la suite complète, « Prêt à
# livrer » l'exige toujours, et la gate liste les protections qui restent obligatoires.
for file in "${contract_files[@]}"; do
  assert_contains "$file" "sans suite complète" "« Modification vérifiée » n'écarte pas la suite complète"
  assert_contains "$file" "suite complète comprise" "« Prêt à livrer » n'exige plus la suite complète"
done
# Sur les surfaces d'une ligne, chaque état porte sa propre exigence sur sa ligne.
for file in .ai/index.md template/.ai/index.md.jinja AGENTS.md template/AGENTS.md.jinja \
  template/.github/copilot-instructions.md.jinja .ai/reminder.md template/.ai/reminder.md.jinja; do
  line="$(grep -F 'Modification vérifiée' "$file" | grep -F 'Prêt à livrer')" \
    || fail "$file : les états de modification et de livraison ne sont plus sur la même ligne"
  modif="${line#*Modification vérifiée}"; modif="${modif%%Prêt à livrer*}"
  livr="${line#*Prêt à livrer}"
  [[ "$modif" == *"sans suite complète"* ]] || fail "$file : « Modification vérifiée » exige encore la suite complète"
  [[ "$modif" != *"validation complète"* ]] || fail "$file : « Modification vérifiée » garde la validation complète"
  [[ "$livr" == *"validation complète"* && "$livr" == *"suite complète comprise"* ]] \
    || fail "$file : « Prêt à livrer » n'exige plus la validation complète avec la suite"
done
assert_contains template/.ai/reminder.md.jinja "without the full test suite" "rappel anglais : « Modification verified » exige encore la suite"
assert_contains template/.ai/reminder.md.jinja "full suite included" "rappel anglais : « Ready to deliver » sans la suite"
# Lot 4b (décision de Huy du 2026-11-24, « on garde et on réduit la liste ») : la gate
# ne demande à l'agent que ce qu'il fait lui-même en « Modification vérifiée » ; les
# autres protections sont nommées avec ce qui les garantit, sans consigne d'exécution.
for file in .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja; do
  assert_contains "$file" "À faire par l'agent lui-même :" "liste des actions de l'agent absente"
  assert_contains "$file" "Protections garanties ailleurs, à ne pas lancer en « Modification vérifiée » :" \
    "protections garanties ailleurs non nommées"
  todo="$(awk '/À faire par l.agent lui-même :/{on=1} /Protections garanties ailleurs/{on=0} on' "$file")"
  todo="${todo#*"À faire par l'agent lui-même :"}"
  elsewhere="$(awk '/Protections garanties ailleurs/{on=1} /^Une suite complète lancée quand même/{on=0} on' "$file")"
  for item in "Tests du périmètre touché" "Décision d'impact doc"; do
    [[ "$todo" == *"**$item**"* ]] || fail "$file : « $item » absent des actions de l'agent"
  done
  for check in check-review-evidence.sh check-features.sh check-feature-docs.sh check-shims.sh \
    check-dogfood-drift.sh check-feature-freshness.sh check-text-hygiene.sh check-baseline-regression.sh; do
    [[ "$todo" != *"$check"* ]] || fail "$file : $check redemandé à l'agent en « Modification vérifiée »"
  done
  for protection in "Fraîcheur documentaire" "Preuve de relecture liée au delta exact" "contrats de fiche" \
    "gabarits et dérive" "hygiène du texte"; do
    [[ "$elsewhere" == *"**$protection**"* ]] || fail "$file : protection « $protection » non nommée"
  done
  # Chaque protection retirée de la liste nomme ce qui la garantit.
  for guarantor in "hook de fin de tour" "commit-msg" "--staged --strict" "« Prêt à livrer »" "feature-done" \
    '`aic-ship` applique ces mêmes Phases 1 à 3 et refuse le GO sans preuve de relecture'; do
    [[ "$elsewhere" == *"$guarantor"* ]] || fail "$file : garant « $guarantor » absent"
  done
  grep -F 'Phases 1 à 3 bis forment la validation complète' "$file" | grep -F '« Prêt à livrer »' >/dev/null \
    || fail "$file : les Phases 1 à 3 bis ne sont pas réservées à « Prêt à livrer »"
  grep -F 'bash .ai/scripts/check-review-evidence.sh [' "$file" | grep -F '« Prêt à livrer » seulement' >/dev/null \
    || fail "$file : la preuve de relecture n'est pas marquée « Prêt à livrer »"
  for check in check-review-evidence.sh "check-features.sh --no-write" "check-feature-docs.sh --strict" \
    check-shims.sh check-dogfood-drift.sh check-feature-freshness.sh check-text-hygiene.sh; do
    assert_contains "$file" "$check" "contrôle $check absent de la gate"
  done
  # Les contrôles propres au dépôt source sont lancés par la gate, gardés par l'existence du script :
  # la garde réussit quand le script manque (dépôt client), seul un contrôle rouge échoue.
  assert_contains "$file" "if [ -f .ai/scripts/check-dogfood-drift.sh ]; then bash .ai/scripts/check-dogfood-drift.sh; fi" "dérive non lancée par la gate"
  assert_contains "$file" "if [ -f .ai/scripts/check-text-hygiene.sh ]; then bash .ai/scripts/check-text-hygiene.sh; fi" "hygiène du texte non lancée par la gate"
  grep -F 'check-baseline-regression.sh --reuse' "$file" | grep -F '« Prêt à livrer » seulement' >/dev/null \
    || fail "$file : la non-régression n'est pas réservée à « Prêt à livrer »"
  grep -F '2. `BASELINE`' "$file" | grep -F 'jamais présentée comme verte' >/dev/null \
    || fail "$file : une non-régression non lancée peut passer pour verte"
done
# Un contrôle réservé à « Prêt à livrer » n'est jamais présenté comme faisant partie de la gate proportionnée.
for file in .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja \
  .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja; do
  ! grep -qF 'seulement (gate proportionnée)' "$file" || fail "$file : contrôle réservé présenté comme gate proportionnée"
done
# aic-ship applique la validation complète de la gate (Phases 1 à 3), lot 4b.
for file in .agents/skills/aic-ship/workflow.md .claude/skills/aic-ship/workflow.md \
  template/.agents/skills/aic-ship/workflow.md.jinja template/.claude/skills/aic-ship/workflow.md.jinja; do
  assert_contains "$file" "2. Appliquer les Phases 1 à 3 de \`.ai/workflows/quality-gate.md\` avec \`<scope/id>\`" "aic-ship n'applique pas la validation complète"
  assert_contains "$file" "Tout ❌ ⇒ \`NO-GO\` (y compris « copier introuvable »)" "aic-ship accepte un contrôle rouge"
  assert_contains "$file" "check-feature-freshness.sh --staged --strict" "aic-ship ne contrôle plus la fraîcheur stagée"
done
for file in .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja; do
  grep -F '6. **Non-régression**' "$file" | grep -F '« Prêt à livrer » seulement' >/dev/null \
    || fail "$file : la preuve de non-régression reste exigée pour « Modification vérifiée »"
  grep -F '3. **Tests**' "$file" | grep -F 'périmètre touché' >/dev/null \
    || fail "$file : les tests du périmètre touché ne sont plus exigés"
  grep -F '5. **Preuve de revue**' "$file" | grep -F '« Prêt à livrer » seulement' >/dev/null \
    || fail "$file : la preuve de revue reste exigée pour « Modification vérifiée »"
  assert_contains "$file" "les points 1 à 4 (gate proportionnée)" "points d'Evidence de « Modification vérifiée » non bornés"
done

assert_contains .ai/reminder.md 'Conventional Commits (fr)' "format et langue des commits retirés du rappel"
assert_contains template/.ai/reminder.md.jinja 'Conventional Commits (fr)' "rappel français du gabarit incomplet"
assert_contains template/.ai/reminder.md.jinja 'Conventional Commits (en)' "rappel anglais du gabarit incomplet"

# Option de chantier autonome (workflow/aic-dev-chantier-autonome, lot 6) : l'accord humain
# avant commit ou PR reste la règle ; option active, il est donné une fois, au lancement du
# chantier, pour les branches et PR du chantier seulement (I-11 de l'inventaire, contrôle doublé).
for file in .ai/workflows/dev-chantier.md template/.ai/workflows/dev-chantier.md.jinja; do
  assert_contains "$file" "Le lancement du chantier par un humain, après validation du cadrage, est le dernier accord" "option active : l'accord du lancement n'est pas défini"
  assert_contains "$file" "pour les lots de ce chantier seulement" "option active : l'accord déborde du chantier"
  assert_contains "$file" "ni pour la clôture d'une fiche" "option active : la clôture des fiches entre dans la chaîne"
  assert_contains "$file" "Il ne vaut jamais pour une fusion" "option active : la fusion n'est plus exclue"
done
for file in .ai/agent/initiative-contract.md template/.ai/agent/initiative-contract.md.jinja; do
  assert_contains "$file" "## Option de chantier autonome" "option active : le contrat d'initiative ne la mentionne pas"
  assert_contains "$file" "clôture des fiches restent hors du chantier" "option active : clôture des fiches non exclue"
done

echo "✅ test-task-completion-states PASS"
