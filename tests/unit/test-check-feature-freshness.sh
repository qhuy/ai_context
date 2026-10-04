#!/bin/bash
# Non-regression: a staged file matching multiple features must stage doc for each feature.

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

out="$(bash .ai/scripts/check-feature-freshness.sh --staged --strict 2>&1 || true)"

if ! echo "$out" | grep -q "review/b"; then
  echo "✗ freshness check should require docs for every matching feature"
  echo "$out"
  exit 1
fi

if echo "$out" | grep -q "review/a"; then
  echo "✗ freshness check should not report the feature whose doc is staged"
  echo "$out"
  exit 1
fi

if ! echo "$out" | grep -q "tracer (fiche ou worklog) CHAQUE feature listée"; then
  echo "✗ le remède doit dire que chaque feature listée est à tracer"
  echo "$out"
  exit 1
fi
if echo "$out" | grep -q "une des features"; then
  echo "✗ le remède ne doit plus suggérer qu'une seule feature suffit"
  exit 1
fi

printf '\n- documented b too\n' >> .docs/features/review/b.md
git add .docs/features/review/b.md >/dev/null

if ! bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null; then
  echo "✗ freshness check should pass once every matching feature has staged docs"
  exit 1
fi

git commit -q -m "feat: document both review features"
base_ref="$(git rev-parse HEAD)"

printf 'changed in pr\n' > .ai/scripts/shared.sh
printf '\n- documented a in pr only\n' >> .docs/features/review/a.md
git add .ai/scripts/shared.sh .docs/features/review/a.md >/dev/null
git commit -q -m "feat: partial freshness in diff"

out="$(bash .ai/scripts/check-feature-freshness.sh --base="$base_ref" --head=HEAD --strict 2>&1 || true)"
if ! echo "$out" | grep -q "review/b"; then
  echo "✗ diff freshness check should require docs for every matching feature"
  echo "$out"
  exit 1
fi
if echo "$out" | grep -q "review/a"; then
  echo "✗ diff freshness check should not report the feature whose doc is in the diff"
  echo "$out"
  exit 1
fi

echo "✅ test-check-feature-freshness PASS"
