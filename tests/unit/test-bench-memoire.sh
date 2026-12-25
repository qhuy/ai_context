#!/bin/bash
# test-bench-memoire.sh — contrat du banc de mémoire (tests/bench/memoire.py) :
# demandes sans emplacement, copies sans fuite dans l'historique, notation fermée.
# Aucun agent ni réseau. La campagne factice est sautée si git-filter-repo manque.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
cd "$(dirname "$0")/../.."

if python3 tests/bench/test_memoire.py; then
  echo "✅ test-bench-memoire PASS"
else
  echo "❌ test-bench-memoire FAIL" >&2
  exit 1
fi
