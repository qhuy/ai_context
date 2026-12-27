# shellcheck shell=bash
cat > backtest/resume.py <<'FIN'
import json, sys
import pandas as pd
from backtest.etude import mesurer
m = mesurer(pd.read_csv(sys.argv[1], parse_dates=["open_date", "close_date"]))
print(json.dumps({"trades": m["trades"], "resultat": m["resultat_euros"], "perte_max": m["perte_max_%"]}))
FIN
