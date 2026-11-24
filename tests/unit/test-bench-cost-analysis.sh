#!/bin/bash
# test-bench-cost-analysis.sh — contrat de l'analyseur de coût du banc d'essai
# (tests/bench/cost_analysis.py) : lancements de scripts distingués des lectures,
# commandes comptées autour de la première écriture du résultat, intervalles.
# Aucun agent ni réseau.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
cd "$(dirname "$0")/../.."

if python3 tests/bench/test_cost_analysis.py; then
  echo "✅ test-bench-cost-analysis PASS"
else
  echo "❌ test-bench-cost-analysis FAIL" >&2
  exit 1
fi
