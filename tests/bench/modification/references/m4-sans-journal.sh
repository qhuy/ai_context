# shellcheck shell=bash
cat > .ai/scripts/fiches-sans-journal.sh <<'FIN'
#!/bin/bash
# fiches-sans-journal.sh — Fiches actives sans journal, une par ligne.
set -euo pipefail
. "$(dirname "$0")/_lib.sh"
cd "$(dirname "$0")/../.."
find_feature_docs "$AI_CONTEXT_FEATURES_DIR" | while IFS= read -r -d '' f; do
  [[ "$(feature_frontmatter_scalar "$f" status)" == active && ! -f "${f%.md}.worklog.md" ]] || continue
  f="${f#"$AI_CONTEXT_FEATURES_DIR"/}"; echo "${f%.md}"
done | LC_ALL=C sort
FIN
cp .ai/scripts/fiches-sans-journal.sh template/.ai/scripts/fiches-sans-journal.sh.jinja
