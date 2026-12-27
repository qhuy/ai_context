import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "src"))
from caisse import commandes, remises, ventes


class Caisse(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.origine = ventes.FICHIER
        ventes.FICHIER = Path(self.tmp.name) / "ventes.json"
        ventes.FICHIER.write_text(json.dumps([
            {"numero": 1, "montant": 10.0, "paiement": "carte", "jour": "2026-12-01"},
            {"numero": 2, "montant": 5.5, "paiement": "especes", "jour": "2026-12-02"}]))

    def tearDown(self):
        ventes.FICHIER = self.origine
        self.tmp.cleanup()

    def test_remise(self):
        self.assertEqual(remises.appliquer(50, "MEMBRE"), 45)
        self.assertEqual(remises.appliquer(100, "MEMBRE"), 85)

    def test_vendre_et_total(self):
        self.assertEqual(commandes.vendre(20), 3)
        self.assertEqual(commandes.total(), 35.5)

    def test_especes(self):
        commandes.vendre(9.98, paiement="especes")
        self.assertEqual(commandes.total(), 25.5)


if __name__ == "__main__":
    unittest.main()
