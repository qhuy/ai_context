#!/bin/bash
# Mesure des lignes « Sources : » : agrégats seuls, aucun contenu de transcript publié.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
export PYTHONDONTWRITEBYTECODE=1
python3 "$repo/tests/bench/test_sources_usage.py"
