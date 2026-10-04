#!/bin/bash
# test-aic-dev-workflow-contract.sh — contrat écrit de la procédure aic-dev
# (workflow/aic-dev-skill, révision du 2026-10-04) :
#   - précondition 8 : sur un dépôt qui contient du code, suite complète absente
#     => « en session (raison : commande de suite complète absente) » ;
#   - étape 4 : `BASELINE: skipped` toléré seulement avec `code=absent` ;
#   - liste D : dépendance nouvelle, ronde de correction épuisée / échecs répétés,
#     non-régression non vérifiable sur un dépôt de code ;
#   - référentiel de conventions (étape 2) nommé au débat (étape 5), par pointeurs ;
#   - tests dérivés de la fiche avant le code (étape 3), déclaration de couverture
#     jointe au débat ;
#   - miroir template identique à la copie dogfood (hors `{{ docs_root }}`).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
dev="$source_root/.ai/workflows/dev.md"
jinja="$source_root/template/.ai/workflows/dev.md.jinja"

fails=0
contains() {
  local label="$1" needle="$2" haystack="$3"
  if printf '%s' "$haystack" | grep -qF -- "$needle"; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label (absent : $needle)"
    fails=$((fails + 1))
  fi
}
lacks() {
  local label="$1" needle="$2" haystack="$3"
  if printf '%s' "$haystack" | grep -qF -- "$needle"; then
    echo "  ✗ $label (présent : $needle)"
    fails=$((fails + 1))
  else
    echo "  ✓ $label"
  fi
}
# section <titre exact de niveau 2 ou 3> : corps jusqu'au prochain titre de même niveau ou supérieur.
section() {
  awk -v title="$1" '
    $0 == title { inside = 1; level = index($0, " "); next }
    inside && /^#+ / { n = index($0, " "); if (n <= level) exit }
    inside { print }
  ' "$dev"
}

[[ -f "$dev" && -f "$jinja" ]] || { echo "  ✗ dev.md ou son miroir template introuvable"; exit 1; }

echo "[1/6] précondition 8 : non-régression configurée sur un dépôt de code"
pre="$(section "## PRÉCONDITIONS")"
contains "précondition par check-baseline-regression --plan sur la base annoncée" "bash .ai/scripts/check-baseline-regression.sh --plan --base=origin/<base>" "$pre"
contains "raison nommée de la session" "en session (raison : commande de suite complète absente)" "$pre"
contains "dépôt documentaire : comportement antérieur" "code=absent" "$pre"
contains "définition du dépôt de code par repo_code_presence" "repo_code_presence" "$pre"
contains "unknown ne vaut jamais documentaire" "\`code=unknown\` (provider non git, liste illisible) vaut \`present\`" "$pre"

echo "[2/6] étape 4 : skipped toléré seulement sur un dépôt documentaire"
gate="$(section "### 4. Gate et non-régression")"
contains "skipped + code=absent : note dans la PR" "\`code=absent\` (dépôt documentaire) : continuer" "$gate"
contains "skipped + code=present : cas D" "cas D « non-régression non vérifiable sur un dépôt qui contient du code »" "$gate"
contains "gate rouge après correction : échecs répétés" "cas D « échecs répétés »" "$gate"

echo "[3/6] liste D"
d_list="$(section "### 8. Cas D : dossier de décision")"
contains "cas D : dépendance nouvelle" "dépendance ou paquet nouveau que la fiche ne prévoit pas" "$d_list"
contains "cas D : ronde de correction épuisée ou échecs répétés" "ronde de correction épuisée ou échecs répétés" "$d_list"
contains "cas D : une seule ronde de correction par run, nommée" "(une seule par run)" "$d_list"
contains "cas D : non-régression non vérifiable sur un dépôt de code" "non-régression non vérifiable sur un dépôt qui contient du code" "$d_list"
contains "ronde de correction : la seconde demande est nommée" "cas D « ronde de correction épuisée »" "$(section "#### Ronde de correction")"
contains "étape 3 : la dépendance nouvelle arrête le run" "dépendance ou paquet nouveau que la fiche ne prévoit pas) : arrêt, étape 8" "$(section "### 3. Implémentation")"

echo "[4/6] référentiel de conventions : pointeurs, même liste pour producteur et juge"
plan="$(section "### 2. Plan")"
for rule in .ai/rules/back.md .ai/rules/front.md .ai/rules/architecture.md .ai/rules/security.md ".ai/rules/tech-*.md" ".ai/rules/stack-*.md"; do
  contains "règle chargée au plan : $rule" "$rule" "$plan"
done
contains "liste notée dans le fichier d'état" "(\`conventions=\`)" "$plan"
debate="$(section "#### Débat (niveau \`risky\`)")"
contains "liste nommée au débat (question.md)" "la liste \`conventions=\` du fichier d'état" "$debate"
contains "producteur et juge lisent la même liste" "producteur, reviewer et juge lisent ces mêmes fichiers" "$debate"
contains "pas de recopie des règles" "aucun n'est recopié dans la discussion" "$debate"

echo "[5/6] tests dérivés de la fiche avant le code"
impl="$(section "### 3. Implémentation")"
contains "tests dérivés avant le code" "**Tests dérivés de la fiche, avant le code**" "$impl"
contains "sources : Comportement attendu et Validation" "chaque comportement de la section \`Comportement attendu\` et chaque contrôle de la section \`Validation\`" "$impl"
contains "rouges avant implémentation" "les lancer **avant** d'implémenter et constater qu'ils échouent" "$impl"
contains "non couvert déclaré avec sa raison" "« non couvert » avec sa raison" "$impl"
first_tests="$(printf '%s\n' "$impl" | grep -n 'Tests dérivés de la fiche' | head -1 | cut -d: -f1 || true)"
first_code="$(printf '%s\n' "$impl" | grep -n 'Suivre la fiche' | head -1 | cut -d: -f1 || true)"
if [[ -n "$first_tests" && -n "$first_code" && "$first_tests" -lt "$first_code" ]]; then
  echo "  ✓ les tests dérivés précèdent l'implémentation"
else
  echo "  ✗ les tests dérivés ne précèdent pas l'implémentation"; fails=$((fails + 1))
fi
contains "déclaration de couverture jointe au débat" "la **déclaration de couverture du producteur**" "$debate"

echo "[6/6] grille par défaut et miroir template"
contains "grille v3 par défaut" "(défaut v3)" "$(head -12 "$dev")"
lacks "plus de défaut v2" "(défaut v2)" "$(cat "$dev")"
if diff <(sed 's/{{ docs_root }}/.docs/g' "$jinja") "$dev" >/dev/null; then
  echo "  ✓ miroir template identique (hors {{ docs_root }})"
else
  echo "  ✗ miroir template divergent : diff <(sed 's/{{ docs_root }}/.docs/g' $jinja) $dev"
  fails=$((fails + 1))
fi

echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-aic-dev-workflow-contract : PASS"
else
  echo "❌ test-aic-dev-workflow-contract : $fails assertion(s) en échec"
  exit 1
fi
