"""Ventes enregistrées, montants en euros."""
import json
from pathlib import Path

FICHIER = Path(__file__).resolve().parents[2] / "donnees" / "ventes.json"


def lire():
    return json.loads(FICHIER.read_text(encoding="utf-8")) if FICHIER.exists() else []


def ecrire(ventes):
    FICHIER.write_text(json.dumps(ventes, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def arrondi_especes(montant):
    """Règle « arrondi des espèces » : multiple de 5 centimes le plus proche."""
    return round(round(montant * 20) / 20, 2)
