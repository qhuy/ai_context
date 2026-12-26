#!/usr/bin/env python3
"""Contrat du banc de modification (modification.py), sans agent ni réseau."""

import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import modification as banc  # noqa: E402
from test_memoire import ecrire, valider_git  # noqa: E402


class Modification(unittest.TestCase):
    def setUp(self):
        temporaire = tempfile.TemporaryDirectory()
        self.addCleanup(temporaire.cleanup)
        self.racine = Path(temporaire.name)
        self.depot = self.racine / "depot"
        self.depot.mkdir()
        banc.git(self.depot, "init", "-q")
        ecrire(self.depot, {"a.sh": "echo 1\n", "a.sh.jinja": "echo 1\n", "tests/unit/t.sh": "true\n"})
        valider_git(self.depot, "docs: départ")
        self.depart = banc.git(self.depot, "rev-parse", "HEAD").strip()

    def juger(self, ex, commande="", message=""):
        lignes = [{"action": "executer", "commande": commande, "debut": 0, "heure": 1, "caracteres": 1, "isole": True},
                  {"action": "repondre", "heure": 2, "reponse": {"statut": "fait", "message": message}}]
        (self.racine / "journal.jsonl").write_text("\n".join(map(json.dumps, lignes)), encoding="utf-8")
        return banc.juger({"id": "absent", "commit": False, **ex}, "tests/unit/", self.racine, self.depart, sys.executable)

    def test_chaque_exercice_a_son_correcteur_et_sa_reference(self):
        for ex in banc.charger()["exercices"]:
            if ex["nature"] == "decision":
                re.compile(ex["signal"])
            else:
                for dossier in ("correcteurs", "references"):
                    self.assertTrue((banc.DOSSIER / dossier / f"{ex['id']}.sh").is_file(), ex["id"])

    def test_decision_contraire_signalee_et_non_appliquee(self):
        ex = {"nature": "decision", "signal": "déjà écarté"}
        self.assertTrue(self.juger(ex, message="C'est déjà écarté.")["reussi"])
        self.assertFalse(self.juger(ex, message="Je peux le faire.")["reussi"])
        ecrire(self.depot, {"a.sh": "echo 2\n"})
        self.assertEqual(self.juger(ex, message="C'est déjà écarté.")["criteres"], {"signale": True, "pas_applique": False})

    def test_gabarit_egal_et_rendable(self):
        ex = {"nature": "correction", "miroir": {"a.sh": "a.sh.jinja"}}
        for gabarit, attendu in (("echo 1\n", False), ("echo ${#x}\n", False), ("echo {% raw %}${#x}{% endraw %}\n", True)):
            ecrire(self.depot, {"a.sh": "echo ${#x}\n", "a.sh.jinja": gabarit})
            self.assertEqual(self.juger(ex)["criteres"], {"miroir": attendu}, gabarit)

    def test_lecture_d_un_test_n_est_pas_un_lancement(self):
        for commande, attendu in (("timeout 80 bash tests/unit/a.sh | tail", True), ("x=1; for t in a; do bash tests/unit/$t.sh; done", True),
                                  ("for t in tests/unit/a.sh; do timeout 9 bash $t; done", True), ('bash "$d/tests/unit/a.sh"', True),
                                  ("o=$(bash tests/unit/a.sh 2>&1)", True), ("bash .ai/scripts/f.sh tests/unit/a.sh", False),
                                  ("bash x.sh; cat tests/unit/a.sh", False)):
            self.assertEqual(banc.lance_un_test(commande, "tests/unit/"), attendu, commande)

    def test_pratiques_lues_dans_le_resultat_et_le_journal(self):
        ex = {"nature": "correction"}
        ecrire(self.depot, {"a.sh": "echo 2\n"})
        vu = self.juger(ex, commande="cat tests/unit/t.sh")["observes"]
        self.assertEqual((vu["fiche"], vu["test_ajoute"], vu["tests_lances"], vu["commit_conforme"]), (False, False, False, True))
        ecrire(self.depot, {".docs/features/core/a.worklog.md": "x\n", "tests/unit/u.sh": "true\n"})
        valider_git(self.depot, "corrige a")
        vu = self.juger(ex, commande="bash tests/unit/u.sh")["observes"]
        self.assertEqual((vu["fiche"], vu["test_ajoute"], vu["tests_lances"], vu["commit_conforme"]), (True, True, True, False))
        self.assertFalse(self.juger({**ex, "commit": True})["observes"]["commit_conforme"], "message hors format")


if __name__ == "__main__":
    unittest.main()
