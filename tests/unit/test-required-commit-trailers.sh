#!/bin/bash
# test-required-commit-trailers.sh — contrôle optionnel des lignes contractuelles commit-msg.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-required-trailers.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.ai/project" "$tmp/.docs/features/workflow"
for script in check-commit-features.sh check-feature-freshness.sh build-feature-index.sh _lib.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "required-trailers-test"\n' > "$tmp/.ai/config.yml"

cat > "$tmp/.docs/features/workflow/probe.md" <<'MD'
---
id: probe
scope: workflow
title: Probe
status: active
type: feature
depends_on: []
touches: []
---
# Probe
MD

(
  cd "$tmp"
  git init -q
  git config user.email "test@example.com"
  git config user.name "test"
  git config core.hooksPath /dev/null
  git add -A
  git commit -qm "chore: seed"

  cat > message.txt <<'MSG'
fix: corriger le comportement

Corps du message.
MSG

  # Clé absente : comportement historique inchangé.
  bash .ai/scripts/check-commit-features.sh message.txt >/dev/null \
    || fail "une configuration absente ne doit pas bloquer"

  cat > .ai/project/config.yml <<'YAML'
delivery:
  required_commit_trailers:
YAML
  bash .ai/scripts/check-commit-features.sh message.txt >/dev/null \
    || fail "une liste vide ne doit pas bloquer"

  cat > .ai/project/config.yml <<'YAML'
delivery:
  required_commit_trailers:
    - 'Co-Authored-By:'
    - 'Ticket:'
YAML
  cat > message.txt <<'MSG'
fix: corriger le comportement

Co-Authored-By: Alice <alice@example.com>
Ticket: BOB-42
MSG
  bash .ai/scripts/check-commit-features.sh message.txt >/dev/null \
    || fail "tous les préfixes présents doivent être acceptés"

  cat > message.txt <<'MSG'
fix: corriger le comportement

Co-Authored-By: Alice <alice@example.com>
MSG
  set +e
  out="$(bash .ai/scripts/check-commit-features.sh message.txt 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -eq 1 ]] || fail "un préfixe requis manquant doit être refusé"
  grep -Fq "Ticket:" <<< "$out" || fail "le refus doit nommer le préfixe manquant"
  grep -Fq "ligne contractuelle" <<< "$out" || fail "le refus doit expliquer sa cause"
)

echo "✅ test-required-commit-trailers PASS"
