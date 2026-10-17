#!/bin/bash
# Critères du pilote : bonnes réponses, fausses réponses et périmètre, sans agent.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
export PYTHONDONTWRITEBYTECODE=1
if ! python3 -c 'import os, sys; sys.exit(0 if hasattr(os, "killpg") else 1)'; then
  echo "SKIP test-bench-pilot: supervision POSIX requise ; utiliser Linux/macOS/WSL"
  exit 0
fi
python3 "$repo/tests/bench/test_pilot.py"
