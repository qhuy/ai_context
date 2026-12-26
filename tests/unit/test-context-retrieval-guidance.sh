#!/bin/bash
# Contrat éditorial : même séquence de récupération pour runtime et template.

set -euo pipefail

cd "$(dirname "$0")/../.."

fail() { echo "✗ $*" >&2; exit 1; }

assert_contains() {
  local file="$1" pattern="$2"
  grep -F -q -- "$pattern" "$file" || fail "$file : contrat absent ($pattern)"
}

# La page de règles, seule lue d'office, nomme les deux recherches et le repli.
for index in .ai/index.md template/.ai/index.md.jinja; do
  assert_contains "$index" 'features-search.sh -- <mots>'
  assert_contains "$index" 'features-for-path.sh <chemin>'
  assert_contains "$index" 'docs-search.sh --json --stage features'
  assert_contains "$index" '`--stage other-docs`'
  assert_contains "$index" 'recherche-documentaire.md'
done

for detail in .ai/workflows/recherche-documentaire.md template/.ai/workflows/recherche-documentaire.md.jinja; do
  assert_contains "$detail" 'features-search.sh'
  assert_contains "$detail" 'docs-search.sh --json --stage features'
  assert_contains "$detail" '`--stage other-docs`'
  assert_contains "$detail" 'documentation suffisante'
  assert_contains "$detail" 'notes partielles'
  assert_contains "$detail" 'rien trouvé dans le périmètre recherché'
  assert_contains "$detail" 'une erreur technique de recherche ne prouve rien'
  assert_contains "$detail" 'Consulter le code seulement pour combler un manque'
done

for workflow in \
  .ai/workflows/feature-new.md \
  template/.ai/workflows/feature-new.md.jinja \
  .ai/workflows/document-feature.md \
  template/.ai/workflows/document-feature.md.jinja; do
  assert_contains "$workflow" 'features-search.sh'
  assert_contains "$workflow" 'docs-search.sh'
  assert_contains "$workflow" 'fiche existante'
done

if grep -F -q 'Le dossier `.docs/features/<scope>/`' .ai/workflows/feature-new.md; then
  fail "feature-new runtime charge encore tout le dossier des fiches"
fi
if grep -F -q 'Le dossier `{{ docs_root }}/features/<scope>/`' template/.ai/workflows/feature-new.md.jinja; then
  fail "feature-new template charge encore tout le dossier des fiches"
fi

for frame in \
  .agents/skills/aic-frame/workflow.md \
  .claude/skills/aic-frame/workflow.md \
  template/.agents/skills/aic-frame/workflow.md.jinja \
  template/.claude/skills/aic-frame/workflow.md.jinja; do
  assert_contains "$frame" 'recherche progressive définie dans `.ai/workflows/recherche-documentaire.md`'
  assert_contains "$frame" 'Pas de proposition de nouvelle fiche avant la recherche progressive'
done

sed -e '1s/^{% raw %}//' -e '${s/{% endraw %}$//;}' \
  template/.ai/scripts/docs-search.sh.jinja > "${TMPDIR:-/tmp}/aic-docs-search-rendered.$$"
cmp -s .ai/scripts/docs-search.sh "${TMPDIR:-/tmp}/aic-docs-search-rendered.$$" \
  || { rm -f "${TMPDIR:-/tmp}/aic-docs-search-rendered.$$"; fail "docs-search runtime et template divergent"; }
rm -f "${TMPDIR:-/tmp}/aic-docs-search-rendered.$$"
cmp -s .agents/skills/aic-frame/workflow.md .claude/skills/aic-frame/workflow.md \
  || fail "aic-frame Claude/Codex divergent"

echo "✅ test-context-retrieval-guidance PASS"
