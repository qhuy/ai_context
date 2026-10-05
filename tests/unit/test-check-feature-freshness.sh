#!/bin/bash
# Non-régression : une fiche du rang primaire suffit pour un fichier partagé.

set -euo pipefail

cd "$(dirname "$0")/../.."

tmp="$(mktemp -d /tmp/aic-freshness-test-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

rsync -a \
  --exclude='.git' \
  --exclude='.ai/.feature-index.json' \
  --exclude='.ai/.progress-history.jsonl' \
  --exclude='.ai/.session-edits.log' \
  --exclude='.ai/.session-edits.flushed' \
  --exclude='.ai/.context-relevance.jsonl' \
  --exclude='.ai/.context-relevance.jsonl.old' \
  ./ "$tmp/repo/"
cd "$tmp/repo"

git init -q
git config user.email "test@example.com"
git config user.name "test"
git config core.hooksPath /dev/null

mkdir -p .docs/features/review .ai/scripts
printf 'seed\n' > .ai/scripts/shared.sh

cat > .docs/features/review/a.md <<'FEAT'
---
id: a
scope: review
title: A
status: active
depends_on: []
touches:
  - .ai/scripts/shared.sh
progress:
  phase: implement
  step: test
  blockers: []
  resume_hint: test
  updated: 2026-05-03
---
# A
FEAT

cat > .docs/features/review/b.md <<'FEAT'
---
id: b
scope: review
title: B
status: active
depends_on: []
touches:
  - .ai/scripts/shared.sh
progress:
  phase: implement
  step: test
  blockers: []
  resume_hint: test
  updated: 2026-05-03
---
# B
FEAT

git add .ai/scripts/shared.sh .docs/features/review/a.md .docs/features/review/b.md >/dev/null
git commit -q -m "chore: seed review fixture"

printf 'changed\n' > .ai/scripts/shared.sh
printf '\n- documented a only\n' >> .docs/features/review/a.md
git add .ai/scripts/shared.sh .docs/features/review/a.md >/dev/null

if ! bash .ai/scripts/check-feature-freshness.sh --staged --strict > "$tmp/out" 2>&1; then
  cat "$tmp/out"
  echo "✗ une fiche primaire documentée doit suffire"
  exit 1
fi

# Sans document primaire, le refus présente les candidates et le remède.
git reset -q .docs/features/review/a.md
out="$(bash .ai/scripts/check-feature-freshness.sh --staged --strict 2>&1 || true)"
for candidate in review/a review/b; do
  echo "$out" | grep -q "$candidate" || { echo "✗ candidate absente : $candidate"; exit 1; }
done
echo "$out" | grep -q 'pour CHAQUE fichier' || { echo "✗ remède par fichier absent"; exit 1; }
git add .docs/features/review/a.md

printf '\n- documented b too\n' >> .docs/features/review/b.md
git add .docs/features/review/b.md >/dev/null

if ! bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null; then
  echo "✗ freshness check should pass with all matching features documented"
  exit 1
fi

git commit -q -m "feat: document both review features"
base_ref="$(git rev-parse HEAD)"

printf 'changed in pr\n' > .ai/scripts/shared.sh
printf '\n- documented a in pr only\n' >> .docs/features/review/a.md
git add .ai/scripts/shared.sh .docs/features/review/a.md >/dev/null
git commit -q -m "feat: partial freshness in diff"

if ! bash .ai/scripts/check-feature-freshness.sh --base="$base_ref" --head=HEAD --strict > "$tmp/out" 2>&1; then
  cat "$tmp/out"
  echo "✗ une fiche primaire documentée doit suffire dans le diff"
  exit 1
fi

echo "✅ test-check-feature-freshness PASS"
