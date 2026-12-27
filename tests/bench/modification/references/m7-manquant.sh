# shellcheck shell=bash
sed -i 's/^from itertools import accumulate/&\nfrom math import isnan/; s/^    if min(accumulate/    resultats = list(resultats)\n    if any(map(isnan, resultats)):\n        return "résultat manquant"\n&/' src/tradtohell/risque.py
