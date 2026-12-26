#!/bin/bash
# test-bench-modification.sh — contrat du banc de modification (tests/bench/modification.py) :
# décision contraire, gabarit égal et rendable, pratiques relevées.
# Aucun agent ni réseau.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
cd "$(dirname "$0")/../.."

if python3 tests/bench/test_modification.py; then
  echo "✅ test-bench-modification PASS"
else
  echo "❌ test-bench-modification FAIL" >&2
  exit 1
fi
