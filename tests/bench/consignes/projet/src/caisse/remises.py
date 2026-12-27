"""Calcul des remises."""
import json
from pathlib import Path

FICHIER = Path(__file__).resolve().parents[2] / "donnees" / "remises.json"
PLAFOND = 30


def _t(c, d):
    if c is None:
        return 0
    if c not in d["codes"]:
        raise ValueError(f"code inconnu : {c}")
    return d["codes"][c]


def _a(n, d):
    r = 0
    for k in d.get("anciens", []):
        if n and k["nom"].lower() == n.strip().lower():
            r = k["taux"]
    return r


def appliquer(montant, code=None, client=None):
    """Montant après remise, arrondi au centime."""
    d = json.loads(FICHIER.read_text(encoding="utf-8"))
    x = _t(code, d)
    y = _a(client, d)
    if y > x:
        x = y
    if montant >= 100:
        x = x + d["gros_panier"]
    if x > PLAFOND:
        x = PLAFOND
    return round(montant * (100 - x) / 100, 2)
