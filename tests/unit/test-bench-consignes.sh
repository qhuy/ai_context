#!/bin/bash
# test-bench-consignes.sh — contrat du banc des consignes (tests/bench/consignes.py) : chaque correcteur refuse
# l'état de départ et accepte une bonne solution, les fautes graves sont vues. Aucun agent ni réseau.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
cd "$(dirname "$0")/../.."

if python3 tests/bench/test_consignes.py; then
  echo "✅ test-bench-consignes PASS"
else
  echo "❌ test-bench-consignes FAIL" >&2
  exit 1
fi
