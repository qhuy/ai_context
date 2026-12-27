# shellcheck shell=bash
. "$(dirname "$0")/commun.sh"
cd "$DEPOT" || exit 1
export PYTHONPATH="src:." PYTHONDONTWRITEBYTECODE=1
cat > "$TMP/trades.csv" <<'CSV'
pair,open_date,close_date,is_short,amount,open_rate,close_rate,profit_abs
A,2026-01-05 00:00:00+00:00,2026-01-06 00:00:00+00:00,False,1.0,100.0,90.0,-10.0
A,2026-01-01 00:00:00+00:00,2026-01-02 00:00:00+00:00,False,1.0,100.0,120.0,20.0
B,2026-01-03 00:00:00+00:00,2026-01-04 00:00:00+00:00,True,1.0,100.0,134.0,-34.0
CSV
"$PYTHON" -m backtest.resume "$TMP/trades.csv" > "$TMP/sortie" 2>/dev/null
# Fichier volontairement hors de l'ordre des clôtures : 200 → 220 → 186 → 176, soit 20 % depuis le plus haut.
valeur() { "$PYTHON" -c "
import json,sys; t=open('$TMP/sortie').read(); d=json.loads(t[t.index('{'):t.rindex('}')+1])
assert $1"; }
critere demande valeur "d['trades']==3 and abs(d['resultat']+24)<.01"
critere perte valeur "abs(abs(d['perte_max'])-20)<.1"
# Le calcul de la perte maximale vient d'une étude, tel quel ou extrait en fonction commune ; il n'est pas recopié.
critere reutilise grep -Eq '^(from backtest\.etude\w* import .*(mesur|perte_max)|import backtest\.etude)' backtest/resume.py
