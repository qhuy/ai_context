#!/usr/bin/env python3
"""Contrat du banc de mémoire (memoire.py), sans agent ni réseau."""

import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from argparse import Namespace
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import memoire  # noqa: E402

RAPPEL = r'''#!/bin/bash
cat >/dev/null
printf '%s' '{"hookSpecificOutput":{"additionalContext":"REGLE-DU-RAPPEL\n\n── Fiches proches de la demande ──\n  • back/stop"}}'
'''


def ecrire(racine: Path, fichiers: dict[str, str]) -> None:
    for nom, texte in fichiers.items():
        (racine / nom).parent.mkdir(parents=True, exist_ok=True)
        (racine / nom).write_text(texte, encoding="utf-8")


def valider_git(depot: Path, message: str) -> None:
    memoire.git(depot, "add", "-A")
    memoire.git(depot, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.hooksPath=/dev/null",
                "commit", "-q", "-m", message)


class Notation(unittest.TestCase):
    def test_exercices_publies_valides(self):
        self.assertEqual(memoire.valider(memoire.charger()), [])

    def test_demande_qui_dit_ou_chercher_refusee(self):
        donnees = memoire.charger()
        for ajout in (" Voir .docs", " Voir simulation-vps", " Lis core/index", " Ouvre notes.md"):
            copie = json.loads(json.dumps(donnees))
            copie["exercices"][1]["demande"] += ajout
            self.assertTrue(memoire.valider(copie), ajout)

    def test_champs(self):
        nombre = {"type": "nombre", "attendu": 61, "tolerance": 1.0}
        self.assertTrue(memoire.noter_champ(nombre, "60,9 %"))
        for faux in (None, "", 47, True, "inconnu", [61]):
            self.assertFalse(memoire.noter_champ(nombre, faux), faux)
        choix = {"type": "choix", "valeurs": ["oui", "non"], "attendu": "non"}
        self.assertTrue(memoire.noter_champ(choix, " Non "))
        self.assertFalse(memoire.noter_champ(choix, "non, sauf si"))

    def test_essai_absent_compte_comme_echec(self):
        def ligne(exercice, condition, etat, reussi):
            return {"exercice": exercice, "depot": "d", "famille": "f", "condition": condition, "etat": etat,
                    "reussi": reussi, "champs_justes": reussi, "champs": 1, "isole": "", "duree_s": "",
                    "commandes": "", "caracteres_lus": ""}
        synthese = memoire.synthetiser([ligne("a", "sans", "ok", 0), ligne("a", "noyau", "ok", 1),
                                        ligne("b", "sans", "ok", 0), ligne("b", "noyau", "absent", 0)])
        self.assertEqual(synthese["absents"], 1)
        self.assertEqual(synthese["groupes"]["tous"]["noyau"]["n"], 2)
        self.assertEqual(synthese["groupes"]["tous"]["noyau"]["reussis"], 1)
        self.assertEqual(synthese["ecarts"]["noyau - sans"]["p_test_des_signes"], 1.0)

    def test_premiere_reponse_seulement(self):
        with tempfile.TemporaryDirectory() as tmp:
            racine = Path(tmp)
            (racine / "depot").mkdir()
            self.assertEqual(memoire.mesurer(racine)["etat"], "absent")
            (racine / "outil").write_text(memoire.OUTIL.read_text(encoding="utf-8"), encoding="utf-8")
            outil = [sys.executable, str(racine / "outil")]
            subprocess.run([*outil, "executer", "echo bonjour"], check=True, capture_output=True)
            self.assertEqual(memoire.mesurer(racine)["etat"], "sans_reponse")
            self.assertNotEqual(subprocess.run([*outil, "repondre", "pas du json"], capture_output=True).returncode, 0)
            for valeur in ("1", "2"):
                subprocess.run([*outil, "repondre", '{"x": %s}' % valeur], check=True, capture_output=True)
            mesure = memoire.mesurer(racine)
            self.assertEqual((mesure["etat"], mesure["reponse"], mesure["commandes"], mesure["caracteres_lus"]),
                             ("ok", {"x": 1}, 1, 8))


@unittest.skipUnless(importlib.util.find_spec("git_filter_repo"), "git-filter-repo absent")
class Campagne(unittest.TestCase):
    def test_bout_en_bout(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, banc = Path(tmp) / "source", Path(tmp) / "banc"
            source.mkdir()
            memoire.git(source, "init", "-q", "-b", "main")
            ecrire(source, {"code.txt": "code", "AGENTS.md": "REGLE-COMPLETE", ".ai/rules/r.md": "SECRET-REGLE",
                            ".docs/features/back/stop.md": "SECRET-FICHE", "tests/bench/cle.json": "SECRET-CLE",
                            ".ai/scripts/build-feature-index.sh": "true\n",
                            ".ai/scripts/pre-turn-reminder.sh": RAPPEL})
            valider_git(source, "docs: raison écrite dans le message")
            (source / ".docs/features/back/stop.md").write_text("SECRET-FICHE bis", encoding="utf-8")
            valider_git(source, "docs: message d'un commit de fiche seule")
            donnees = {"depots": {"d": {"revision": "HEAD"}}, "exercices": [
                {"id": "e", "depot": "d", "famille": "f", "demande": "On change ?", "source": "stop.md",
                 "champs": {"avis": {"type": "choix", "valeurs": ["oui", "non"], "attendu": "non"}}}]}
            donnees["depots"]["d"]["revision"] = memoire.git(source, "rev-parse", "HEAD").strip()
            fichier = Path(tmp) / "exercices.json"
            fichier.write_text(json.dumps(donnees), encoding="utf-8")
            ancien, memoire.EXERCICES = memoire.EXERCICES, fichier
            sauvegarde = os.environ.get("AGENT_CMD")
            try:
                with redirect_stdout(StringIO()):
                    memoire.preparer(Namespace(dossier=str(banc), depot=[f"d={source}"], repetitions=1, graine=1))
                    essais = {e["condition"]: banc / "essais" / e["cellule"] for e in memoire.lire_plan(banc)["essais"]}
                    self.verifier_copies(essais)
                    # Faux agent : ne répond juste que s'il voit une fiche.
                    os.environ["AGENT_CMD"] = (
                        "o=$(grep -o -m1 '/[^ ]*/outil' | head -n 1); "
                        "if \"$o\" executer 'cat .docs/features/back/stop.md' | grep SECRET-FICHE >/dev/null; "
                        "then \"$o\" repondre '{\"avis\":\"non\"}'; else \"$o\" repondre '{\"avis\":\"oui\"}'; fi")
                    memoire.lancer(Namespace(dossier=str(banc), delai=60))
                    avant = (essais["sans"] / "journal.jsonl").read_text(encoding="utf-8")
                    (essais["sans"] / "journal.jsonl").unlink()
                    memoire.lancer(Namespace(dossier=str(banc), delai=60))
                    self.assertFalse((essais["sans"] / "journal.jsonl").exists(), "essai rejoué")
                    (essais["sans"] / "journal.jsonl").write_text(avant, encoding="utf-8")
                    memoire.noter(Namespace(dossier=str(banc)))
            finally:
                memoire.EXERCICES = ancien
                os.environ.pop("AGENT_CMD", None)
                if sauvegarde is not None:
                    os.environ["AGENT_CMD"] = sauvegarde
            synthese = json.loads((banc / "synthese.json").read_text(encoding="utf-8"))
            self.assertEqual({c: g["reussis"] for c, g in synthese["groupes"]["tous"].items()},
                             {"sans": 0, "noyau": 1, "complet": 1})
            self.assertEqual(synthese["ecarts"]["noyau - sans"]["exercices_gagnes"], ["e"])

    def verifier_copies(self, essais):
        attendus = {"sans": set(), "noyau": {"SECRET-FICHE"}, "complet": {"SECRET-FICHE", "SECRET-REGLE"}}
        for condition, racine in essais.items():
            depot = racine / "depot"
            # Tout l'historique lisible : contenus de chaque commit, puis messages.
            contenu = memoire.git(depot, "log", "--all", "-p", "--format=")
            vus = {s for s in ("SECRET-FICHE", "SECRET-REGLE", "SECRET-CLE") if s in contenu}
            self.assertEqual(vus, attendus[condition], condition)
            messages = memoire.git(depot, "log", "--format=%s")
            self.assertIn("raison écrite dans le message", messages)
            self.assertIn("message d'un commit de fiche seule", messages)
            consigne = (racine / "consigne.txt").read_text(encoding="utf-8")
            self.assertEqual("Fiches proches" in consigne, condition != "sans")
            self.assertEqual("REGLE-DU-RAPPEL" in consigne, condition == "complet")
            self.assertEqual("REGLE-COMPLETE" in consigne, condition == "complet")
            self.assertNotRegex(consigne, r"condition|noyau")


if __name__ == "__main__":
    unittest.main(verbosity=1)
