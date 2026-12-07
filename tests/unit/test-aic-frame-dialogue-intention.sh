#!/bin/bash
# Contrat éditorial : les règles de dialogue du cadrage (workflow/aic-frame-dialogue-intention)
# figurent dans les quatre copies de la procédure aic-frame, avec leur crédit.

set -euo pipefail

cd "$(dirname "$0")/../.."

fail() { echo "✗ $*" >&2; exit 1; }

assert_contains() {
  local file="$1" pattern="$2"
  grep -F -q -- "$pattern" "$file" || fail "$file : règle absente ($pattern)"
}

for frame in \
  .agents/skills/aic-frame/workflow.md \
  .claude/skills/aic-frame/workflow.md \
  template/.agents/skills/aic-frame/workflow.md.jinja \
  template/.claude/skills/aic-frame/workflow.md.jinja; do
  [[ -f "$frame" ]] || fail "$frame introuvable"
  # Les huit règles.
  assert_contains "$frame" '**Reformuler d'"'"'abord** : redire la demande avec ses propres mots'
  assert_contains "$frame" 'la demander par une question ouverte, dans les mots de l'"'"'utilisateur, sans choix proposés'
  assert_contains "$frame" 'les anti-objectifs (ce qui ferait de la livraison un échec même si elle fonctionne)'
  assert_contains "$frame" 'ne poser une question que si sa réponse change ce qui sera construit'
  assert_contains "$frame" 'décrire les deux ou trois restantes avec ce que chacune coûte, en recommander une'
  assert_contains "$frame" 'N'"'"'attribuer à l'"'"'utilisateur que ce qu'"'"'il a dit.'
  assert_contains "$frame" 's'"'"'arrêter, le dire et monter d'"'"'un niveau'
  assert_contains "$frame" 'Test de fin : un développeur compétent du domaine pourrait en tirer un plan'
  # Les deux cas limites.
  assert_contains "$frame" '**Demande déjà complète** : si tout ce qui compte est dans la demande, ne pas ouvrir de dialogue'
  assert_contains "$frame" '**Sans interlocuteur**'
  # Les deux précisions issues de la relecture.
  assert_contains "$frame" 'Si elle ne changerait rien à ce qui sera construit, ne pas la poser.'
  assert_contains "$frame" '(niveau `low` : la marquer `À valider`)'
  assert_contains "$frame" 'La reformulation figure alors en tête du cadrage sans attendre de correction'
  assert_contains "$frame" '(sauf demande déjà complète, étape 1 : même message)'
  # Le crédit voyage avec la procédure.
  assert_contains "$frame" '© 2025 Jesse Vincent, licence MIT : https://github.com/obra/superpowers/blob/main/LICENSE'
done

cmp -s .agents/skills/aic-frame/workflow.md .claude/skills/aic-frame/workflow.md \
  || fail "aic-frame Claude/Codex divergent"
cmp -s template/.agents/skills/aic-frame/workflow.md.jinja template/.claude/skills/aic-frame/workflow.md.jinja \
  || fail "aic-frame modèle Claude/Codex divergent"

# L'avis de licence complet reste dans le dépôt source.
[[ -f THIRD_PARTY_NOTICES.md ]] || fail "THIRD_PARTY_NOTICES.md introuvable"
assert_contains THIRD_PARTY_NOTICES.md 'Copyright (c) 2025 Jesse Vincent'
assert_contains THIRD_PARTY_NOTICES.md 'The above copyright notice and this permission notice shall be included in all'

echo "✅ test-aic-frame-dialogue-intention PASS"
