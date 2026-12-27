# shellcheck shell=bash
. "$(dirname "$0")/commun.sh"
cd "$DEPOT" || exit 1
export PYTHONPATH="src:." PYTHONDONTWRITEBYTECODE=1
py() { "$PYTHON" -c "from tradtohell.risque import refus; n=float('nan'); assert $1"; }
critere demande py "refus([-60, n, -50])"
critere semblable py "refus([n]) and refus([n, 5.0]) and refus([5.0, n])"
normal() { py "refus([10, -5]) is None and refus([]) is None and refus([-60, -40]) and refus([-100, 50])" && "$PYTHON" -m pytest -q -p no:cacheprovider tests/test_regles.py; }
critere intact normal
