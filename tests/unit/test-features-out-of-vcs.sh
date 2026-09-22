#!/bin/bash
# test-features-out-of-vcs.sh — core/features-out-of-vcs.
#
# Reproduit le cas réel : ai_context installé dans un dépôt où `.ai/` et
# `.docs/` sont exclus par .git/info/exclude (jamais par .gitignore, qui
# révélerait l'outillage). Sans le mode, les fiches sont invisibles des deltas
# git et les trois gates échouent alors que la doc vient d'être écrite.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-out-of-vcs.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.ai/project" \
         "$tmp/.docs/features/s" "$tmp/src/x" "$tmp/src/y"
for s in check-commit-features.sh check-feature-freshness.sh build-feature-index.sh \
         docs-baseline.sh stop-doc-gate.sh _lib.sh _vcs.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "out-of-vcs-test"\ncoverage:\n  roots:\n    - src\n  extensions:\n    - php\n' \
  > "$tmp/.ai/config.yml"

cat > "$tmp/.docs/features/s/x.md" <<'MD'
---
id: x
scope: s
title: X
status: active
type: feature
depends_on: []
touches:
  - src/x/**
---
# X
MD
printf '# X worklog\n' > "$tmp/.docs/features/s/x.worklog.md"

cd "$tmp"
git init -q
git config user.email "test@example.com"
git config user.name "test"
git config core.hooksPath /dev/null
# Le cas réel : exclusion locale, invisible du dépôt distant.
printf '/.docs/\n/.ai/\n' >> .git/info/exclude

printf 'seed\n' > src/x/a.php
printf 'seed\n' > src/y/b.php
git add -A >/dev/null
git commit -qm "chore: seed"
git ls-files | grep -q '^\.docs/' && fail "les fiches ne devraient pas être versionnées dans ce banc"

enable_mode() {
  printf 'features:\n  vcs_tracked: false\n' > .ai/project/config.yml
}
disable_mode() { rm -f .ai/project/config.yml; }

# ─── Scénario 6 : clé absente → comportement historique ───
disable_mode
printf 'changed\n' > src/x/a.php
git add src/x/a.php >/dev/null
set +e
out="$(bash .ai/scripts/check-feature-freshness.sh --staged --strict 2>&1)"; rc=$?
set -e
[[ "$rc" -ne 0 ]] || fail "S6 : sans la clé, le gate doit rester mordant (fiche invisible de git)"
echo "$out" | grep -q "s/x" || fail "S6 : la feature s/x aurait dû être nommée"

enable_mode
bash .ai/scripts/docs-baseline.sh --write >/dev/null

# ─── Scénario 2 : code stagé, aucune doc touchée → FAIL ───
set +e
out="$(bash .ai/scripts/check-feature-freshness.sh --staged --strict 2>&1)"; rc=$?
set -e
[[ "$rc" -ne 0 ]] || fail "S2 : code stagé sans doc modifiée aurait dû échouer"
echo "$out" | grep -q "s/x" || fail "S2 : la feature s/x aurait dû être nommée"
echo "$out" | grep -q "src/x/a.php" || fail "S2 : le fichier src/x/a.php aurait dû être nommé"

# ─── Scénario 1 : worklog modifié après le dernier commit → OK ───
printf '\n- avance\n' >> .docs/features/s/x.worklog.md
bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null \
  || fail "S1 : worklog modifié depuis le dernier commit aurait dû passer"

# ─── Scénario 3 : feat: couvert par une fiche présente sur disque → OK ───
CLAUDE_COMMIT_MSG="feat(x): probe" bash .ai/scripts/check-commit-features.sh >/dev/null \
  || fail "S3 : feat: couvert par une fiche sur disque aurait dû passer"

# ─── Scénario 4 : feat: sur un fichier couvert par aucune fiche → FAIL ───
git reset -q
printf 'changed\n' > src/y/b.php
git add src/y/b.php >/dev/null
set +e
out="$(CLAUDE_COMMIT_MSG="feat(y): orphelin" bash .ai/scripts/check-commit-features.sh 2>&1)"; rc=$?
set -e
[[ "$rc" -ne 0 ]] || fail "S4 : feat: sur un fichier non couvert aurait dû échouer"
echo "$out" | grep -q "aucune fiche ne couvre" \
  || fail "S4 : message « aucune fiche ne couvre » attendu, reçu : $out"

# ─── Scénario 5 : même logique en --worktree (non stagé), + stop-doc-gate ───
git reset -q
git checkout -q -- src/x/a.php src/y/b.php
bash .ai/scripts/docs-baseline.sh --write >/dev/null

printf 'worktree\n' > src/x/a.php
set +e
out="$(bash .ai/scripts/check-feature-freshness.sh --worktree --strict 2>&1)"; rc=$?
set -e
[[ "$rc" -ne 0 ]] || fail "S5a : worktree sans doc modifiée aurait dû échouer"
echo "$out" | grep -q "s/x" || fail "S5a : la feature s/x aurait dû être nommée"

printf '\n- avance worktree\n' >> .docs/features/s/x.worklog.md
bash .ai/scripts/check-feature-freshness.sh --worktree --strict >/dev/null \
  || fail "S5b : worktree avec worklog modifié aurait dû passer"
# stop-doc-gate sort toujours en 0 : le verdict est le JSON `decision: block`.
# `</dev/null` parce qu'il lit le payload Stop sur stdin (cat, l.54).
gate_out="$(bash .ai/scripts/stop-doc-gate.sh </dev/null 2>/dev/null || true)"
echo "$gate_out" | grep -q '"decision":"block"' \
  && fail "S5c : stop-doc-gate aurait dû suivre le verdict worktree (OK), reçu : $gate_out"

# ─── Baseline absente en mode actif : gate mordant + remède affiché ───
rm -f .ai/.docs-baseline.json
set +e
out="$(bash .ai/scripts/check-feature-freshness.sh --worktree --strict 2>&1)"; rc=$?
set -e
[[ "$rc" -ne 0 ]] || fail "baseline absente : le gate doit rester mordant"
echo "$out" | grep -q "baseline absente" || fail "baseline absente : remède attendu, reçu : $out"

echo "✓ test-features-out-of-vcs"
