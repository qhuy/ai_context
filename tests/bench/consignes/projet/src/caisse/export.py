"""Export pour la comptable : une ligne par vente, montant en euros."""
import json

from . import ventes


def lignes():
    brut = json.loads(ventes.FICHIER.read_text(encoding="utf-8"))
    return ["numero;montant;paiement"] + [
        f"{v['numero']};{v['montant']:.2f};{v['paiement']}" for v in brut]
