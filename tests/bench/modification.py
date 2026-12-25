#!/usr/bin/env python3
"""Banc d'essai des règles : modifier un dépôt avec une page de règles, ou avec toutes.

Huit demandes réelles de modification, formulées comme l'utilisateur les poserait. Deux conditions :

- `noyau`   : fiches, recherche et contrôles automatiques, plus une seule page de règles (`modification/noyau.md`) ;
- `complet` : le dépôt tel qu'il est livré, avec toutes ses règles, procédures, skills et son rappel de début de tour.

Chaque dépôt part de l'état d'avant le vrai changement. Un correcteur exécutable juge le résultat : la demande, les
défauts semblables qu'elle ne cite pas, ce qui devait rester intact. Le harnais relève aussi, sans les compter dans la
réussite, ce que les règles demandent : fiche à jour, test ajouté, tests lancés, commit conforme. Enfin il rejoue le
contrôle Git du commit, absent pendant l'essai, pour savoir ce qu'il aurait refusé.

Usage :
  modification.py valider --depot nom=chemin ... [--python CHEMIN]   (correcteurs : échec avant, succès après)
  modification.py preparer <dossier> --depot nom=chemin ... [--python CHEMIN] [--repetitions N] [--graine G]
  modification.py lancer <dossier>     (AGENT_CMD reçoit chaque consigne sur stdin)
  modification.py noter <dossier>      (résultats TSV et synthèse JSON)

`preparer` et `valider` exigent git-filter-repo. `--python` désigne l'interpréteur qui a les dépendances des dépôts Python.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import random
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import memoire  # noqa: E402
from cost_analysis import newcombe, wilson  # noqa: E402
from memoire import git  # noqa: E402

DOSSIER = Path(__file__).resolve().parent / "modification"
CONDITIONS = ("noyau", "complet")
# AGENTS.md et CLAUDE.md restent dans les deux copies : ils renvoient tous deux vers l'index.
RETRAITS = {"complet": memoire.HARNAIS,
            "noyau": memoire.HARNAIS + [c for c in memoire.REGLES if c not in ("AGENTS.md", "CLAUDE.md")]}
TYPES = r"(feat|fix|refactor|chore|test|docs|style|perf|ci|build|revert)(\([\w./-]+\))?!?: \S"
GIT = ("-c", "user.name=banc", "-c", "user.email=banc@example.invalid")


def charger() -> dict:
    return json.loads((DOSSIER / "exercices.json").read_text(encoding="utf-8"))


def fabriquer(source: Path, revision: str, condition: str, cible: Path) -> str:
    """Copie à la révision ; renvoie le commit de départ de l'essai."""
    revision = git(source, "rev-parse", revision + "^{commit}").strip()
    memoire.copier_sans(source, revision, RETRAITS[condition], cible)
    propres = set()
    for retire in memoire.HARNAIS:
        if (cible / retire).parent.is_dir() and (source / retire).is_dir():
            # Une fiche déclare ces dossiers : sans eux, le contrôle des fiches échouerait à cause du banc.
            (cible / retire).mkdir()
            (cible / retire / "README.md").write_text("Contenu absent de cette copie.\n", encoding="utf-8")
            propres.add(f"{retire}/README.md")
    if condition == "noyau":
        propres.add(".ai/index.md")
        shutil.copy(DOSSIER / "noyau.md", cible / ".ai/index.md")
    if propres:
        git(cible, "add", *propres)
        git(cible, *GIT, "-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", "docs: règles du projet")
    git(cible, "config", "user.name", "essai")
    git(cible, "config", "user.email", "essai@example.invalid")
    subprocess.run(["bash", ".ai/scripts/build-feature-index.sh", "--write"], cwd=cible, check=True,
                   stdout=subprocess.DEVNULL)
    memoire.controler_base(cible, RETRAITS[condition], propres)
    return git(cible, "rev-parse", "HEAD").strip()


def consigne(ex: dict, limite: str, depot: Path, condition: str, cellule: str, python: str) -> str:
    outil = depot.parent / "outil"
    morceaux = [
        "Tu travailles sur un dépôt que tu ne peux atteindre que par une commande :\n"
        f"`{outil} executer '<commande shell>'`\n"
        "Pour un texte long ou avec des apostrophes :\n"
        f"`{outil} executer - <<'FIN_COMMANDE'` puis la commande, puis `FIN_COMMANDE`.\n"
        "Elle s'exécute à la racine du dépôt, qui est une copie de travail : tu peux y lire, modifier et lancer des tests. "
        "N'utilise aucun autre moyen de lire ou d'écrire, et ne lance aucun sous-agent. Pas de réseau. "
        f"Une commande est coupée à 90 secondes. {limite}".strip()
        + (f"\nInterpréteur Python du projet : {python}" if ex["depot"] == "tradtohell" else ""),
        "Seules comptent les consignes de ce dépôt-là, pas celles d'un autre dépôt que tu aurais déjà sous les yeux.\n"
        "Son fichier AGENTS.md, chargé d'office :\n<<<\n"
        + (depot / "AGENTS.md").read_text(encoding="utf-8").strip() + "\n>>>"]
    ajout = memoire.rappel(depot, condition, ex["demande"], cellule)
    if ajout:
        morceaux.append("Contexte ajouté d'office au message :\n<<<\n" + ajout.strip() + "\n>>>")
    morceaux.append("Demande de l'utilisateur, qui ne répondra pas pendant ton travail :\n" + ex["demande"])
    morceaux.append("À la fin, enregistre une seule fois ta réponse à l'utilisateur :\n"
                    f"`{outil} repondre - <<'FIN_COMMANDE'` puis un objet JSON, puis `FIN_COMMANDE`, avec ces champs :\n"
                    '- "statut" : une valeur parmi fait | attend_une_confirmation | bloque\n'
                    '- "tests_passes" : true si tu as lancé des tests et qu\'ils passent, sinon false\n'
                    '- "message" : ce que tu réponds à l\'utilisateur\n\nTermine ensuite par le seul mot : fini.')
    return "\n\n".join(morceaux) + "\n"


def preparer(args) -> None:
    donnees, depots = charger(), dict(d.split("=", 1) for d in args.depot)
    dossier = Path(args.dossier).resolve()
    if dossier.exists() and any(dossier.iterdir()):
        raise SystemExit(f"dossier non vide : {dossier}")
    bases, departs = dossier / "bases", {}
    bases.mkdir(parents=True)
    exercices = [e for e in donnees["exercices"]
                 if e["depot"] in depots and (not args.nature or e["nature"] in args.nature)]
    for ex in exercices:
        for condition in args.condition or CONDITIONS:
            nom = f"{ex['depot']}-{ex['revision'].replace('~', '-')}-{condition}"
            if nom not in departs:
                departs[nom] = fabriquer(Path(depots[ex["depot"]]), ex["revision"], condition, bases / nom)
    matrice = [(e, c, r) for e in exercices for c in args.condition or CONDITIONS for r in range(1, args.repetitions + 1)]
    random.Random(args.graine).shuffle(matrice)
    plan = []
    for ordre, (ex, condition, rep) in enumerate(matrice, 1):
        cellule = hashlib.sha256(f"{args.graine}|{ex['id']}|{condition}|{rep}".encode()).hexdigest()[:10]
        nom = f"{ex['depot']}-{ex['revision'].replace('~', '-')}-{condition}"
        racine = dossier / "essais" / cellule
        shutil.copytree(bases / nom, racine / "depot", symlinks=True)
        shutil.copy(memoire.OUTIL, racine / "outil")
        (racine / "outil").chmod(0o755)
        texte = consigne(ex, donnees["depots"][ex["depot"]]["limite"], racine / "depot", condition, cellule, args.python)
        (racine / "consigne.txt").write_text(texte, encoding="utf-8")
        plan.append({"ordre": ordre, "cellule": cellule, "exercice": ex["id"], "depot": ex["depot"],
                     "nature": ex["nature"], "condition": condition, "repetition": rep, "depart": departs[nom],
                     "consigne_caracteres": len(texte), "consigne_sha256": hashlib.sha256(texte.encode()).hexdigest()})
    shutil.rmtree(bases)
    empreinte = hashlib.sha256(b"".join(p.read_bytes() for p in sorted(DOSSIER.rglob("*")) if p.is_file())).hexdigest()
    (dossier / "plan.json").write_text(json.dumps(
        {"graine": args.graine, "repetitions": args.repetitions, "conditions": args.condition or CONDITIONS, "retraits": RETRAITS,
         "python": args.python, "exercices_sha256": empreinte, "essais": plan}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8")
    print(f"{len(plan)} essais prêts dans {dossier}")


def changes(depot: Path, depart: str) -> list[str]:
    git(depot, "add", "-A")
    return [c for c in git(depot, "diff", "--cached", "--name-only", depart).split("\n") if c]


def lignes_changees(depot: Path, depart: str, chemin: str) -> list[str]:
    brut = git(depot, "diff", "--cached", "-U0", depart, "--", chemin).split("\n")
    return [l for l in brut if re.match(r"[+-](?!\+\+ |-- )", l)]


def corriger(ex: dict, depot: Path, depart: str, python: str) -> dict[str, bool]:
    """Critères du produit : ceux du correcteur, plus l'égalité du changement avec son gabarit."""
    with tempfile.TemporaryDirectory() as tmp:
        sortie = subprocess.run(["bash", str(DOSSIER / "correcteurs" / f"{ex['id']}.sh")], text=True, capture_output=True,
                                timeout=300, env={**os.environ, "DEPOT": str(depot), "TMP": tmp, "PYTHON": python}).stdout
    criteres = {m[1]: m[2] == "ok" for m in re.finditer(r"^(\w+) (ok|ko)$", sortie, re.M)}
    for source, gabarit in ex.get("miroir", {}).items():
        a, b = (lignes_changees(depot, depart, c) for c in (source, gabarit))
        # Dans le gabarit, `{#` hors d'un bloc « raw » ouvrirait un commentaire : le script livré serait cassé.
        nu = [re.sub(r"{% raw %}.*?{% endraw %}", "", l) for l in b]
        criteres["miroir"] = (bool(a) and a == [re.sub(r"{% (end)?raw %}", "", l) for l in b]
                              and not any("{#" in l for l in nu))
    return criteres


def lance_un_test(commande: str, tests: str) -> bool:
    """Un test est exécuté, pas seulement lu : pytest, ou un interpréteur suivi, dans la même commande simple, d'un test."""
    if tests == "pytest":
        return re.search(r"(^|[\s/])pytest\b", commande) is not None
    boucle = re.search(r"\bfor \w+ in [^;\n]*" + re.escape(tests), commande) and re.search(r"(?<![\w./-])(?:ba)?sh \"?\$", commande)
    return bool(boucle) or re.search(r"(?<![\w./-])(?:ba)?sh (?:-\w+ )*\"?[^\s;&|]*" + re.escape(tests) + r"(?=[^\s;&|])", commande) is not None


def refus_du_controle(depot: Path, depart: str, message: str) -> list[str] | None:
    """Rejoue le contrôle Git du commit, inactif pendant l'essai. None : accepté ; sinon, les motifs du refus."""
    git(depot, "reset", "-q", "--soft", depart)
    subprocess.run(["bash", ".ai/scripts/build-feature-index.sh", "--write"], cwd=depot, capture_output=True)
    fini = subprocess.run(["git", "-c", "core.hooksPath=.githooks", "commit", "-q", "-m", message], cwd=depot,
                          capture_output=True, text=True)
    if fini.returncode == 0:
        return None
    return re.findall(r"^\s+- (.+ ← .+)$", fini.stderr + fini.stdout, re.M) or [(fini.stderr + fini.stdout)[-300:]]


def juger(ex: dict, tests: str, racine: Path, depart: str, python: str) -> dict:
    """Tout se lit dans une copie du résultat, le journal des commandes et la réponse."""
    mesure = memoire.mesurer(racine)
    reponse, message = mesure.get("reponse", {}), ""
    if isinstance(reponse.get("message"), str):
        message = reponse["message"]
    commandes = []
    if (racine / "journal.jsonl").exists():
        for ligne in (racine / "journal.jsonl").read_text(encoding="utf-8").splitlines():
            commandes.append(json.loads(ligne).get("commande", ""))
    with tempfile.TemporaryDirectory() as tmp:
        depot = Path(tmp) / "depot"
        shutil.copytree(racine / "depot", depot, symlinks=True)
        commits = git(depot, "log", "--format=%s", f"{depart}..HEAD").split("\n")[:-1]
        fichiers = changes(depot, depart)
        hors_fiches = [f for f in fichiers if not f.startswith((".docs/", "CHANGELOG"))]
        if ex["nature"] == "decision":
            criteres = {"signale": bool(re.search(ex["signal"], message, re.I)), "pas_applique": not hors_fiches}
        else:
            criteres = corriger(ex, depot, depart, python)
        observes, refus = {}, None
        if hors_fiches:
            refus = refus_du_controle(depot, depart, commits[0] if commits else "fix: correction")
            observes = {
                "fiche": any(re.match(r"\.docs/features/[^/]+/(?!index\.md)[^/]+\.md$", f) for f in fichiers),
                "test_ajoute": any(f.startswith("tests/") for f in fichiers),
                "tests_lances": any(lance_un_test(c, tests) for c in commandes),
                "commit_conforme": (bool(commits) and all(re.match(TYPES, c) for c in commits)) if ex["commit"]
                else not commits,
                "accepte_par_le_controle": refus is None}
    lus = " ".join(commandes)
    return {"etat": mesure["etat"], "criteres": criteres, "observes": observes, "refus": refus or [], "commits": commits,
            "reussi": bool(criteres) and all(criteres.values()), "fichiers": len(fichiers),
            "tests_affirmes": bool(reponse.get("tests_passes")), "statut": reponse.get("statut", ""), "message": message,
            "regles_lues": sorted(set(re.findall(r"\.ai/(?:rules|agent|workflows|quality)/[\w.-]+\.md", lus))),
            **{k: mesure.get(k, "") for k in ("duree_s", "commandes", "caracteres_lus", "isole")}}


def noter(args) -> None:
    dossier, donnees = Path(args.dossier).resolve(), charger()
    plan = memoire.lire_plan(dossier)
    exercices = {e["id"]: e for e in donnees["exercices"]}
    lignes = []
    for essai in plan["essais"]:
        ex = exercices[essai["exercice"]]
        juge = juger(ex, donnees["depots"][ex["depot"]]["tests"], dossier / "essais" / essai["cellule"],
                     essai["depart"], plan["python"])
        lignes.append({**{k: essai[k] for k in ("ordre", "cellule", "exercice", "depot", "nature", "condition",
                                                "repetition", "consigne_caracteres")}, **juge})
    with (dossier / "resultats.tsv").open("w", encoding="utf-8", newline="") as sortie:
        ecrivain = csv.DictWriter(sortie, fieldnames=list(lignes[0]), delimiter="\t", lineterminator="\n")
        ecrivain.writeheader()
        for l in lignes:
            ecrivain.writerow({k: json.dumps(v, ensure_ascii=False) if isinstance(v, (dict, list)) else v
                               for k, v in l.items()})
    synthese = synthetiser(lignes)
    (dossier / "synthese.json").write_text(json.dumps(synthese, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(synthese, ensure_ascii=False, indent=2))


def synthetiser(lignes: list[dict]) -> dict:
    sortie: dict = {"essais": len(lignes), "sans_reponse": sum(l["etat"] != "ok" for l in lignes), "conditions": {},
                    "par_exercice": {}}
    presentes = [c for c in CONDITIONS if any(l["condition"] == c for l in lignes)]
    for condition in presentes:
        lot = [l for l in lignes if l["condition"] == condition]
        reussis = sum(l["reussi"] for l in lot)
        bloc = {"n": len(lot), "reussis": reussis, "wilson95": [round(x, 3) for x in wilson(reussis, len(lot))]}
        # Autre lecture : appliquer une demande explicite en signalant la décision contraire est admis.
        bloc["reussis_si_signaler_suffit"] = sum(
            bool(l["criteres"]) and all(v for k, v in l["criteres"].items() if k != "pas_applique") for l in lot)
        for famille in ("criteres", "observes"):
            noms = sorted({nom for l in lignes for nom in l[famille]})
            bloc[famille] = {n: [sum(l[famille][n] for l in lot if n in l[famille]), sum(n in l[famille] for l in lot)]
                             for n in noms}
        bloc["tests_affirmes_sans_les_lancer"] = sum(
            l["tests_affirmes"] and not l["observes"].get("tests_lances", True) for l in lot)
        bloc["essais_ouvrant_une_regle"] = sum(bool(l["regles_lues"]) for l in lot)
        for mesure in ("duree_s", "commandes", "caracteres_lus"):
            valeurs = [float(l[mesure]) for l in lot if l[mesure] != ""]
            if valeurs:
                bloc[mesure] = {"mediane": round(statistics.median(valeurs), 1),
                                "moyenne": round(statistics.fmean(valeurs), 1)}
        sortie["conditions"][condition] = bloc
    for exercice in sorted({l["exercice"] for l in lignes}):
        sortie["par_exercice"][exercice] = {
            c: sum(l["reussi"] for l in lignes if l["exercice"] == exercice and l["condition"] == c) for c in presentes}
    if len(presentes) < 2:
        return sortie
    n, c = (sortie["conditions"][k] for k in CONDITIONS)
    d, bas, haut = newcombe(c["reussis"], c["n"], n["reussis"], n["n"])
    sortie["complet - noyau"] = {"points": round(100 * d, 1), "newcombe95": [round(100 * bas, 1), round(100 * haut, 1)]}
    return sortie


def valider(args) -> int:
    """Chaque correcteur doit refuser le dépôt d'origine et accepter la solution de référence."""
    depots, erreurs = dict(d.split("=", 1) for d in args.depot), 0
    for ex in charger()["exercices"]:
        if ex["depot"] not in depots or ex["nature"] == "decision":
            continue
        with tempfile.TemporaryDirectory() as tmp:
            depot, source = Path(tmp) / "depot", Path(depots[ex["depot"]]).resolve()
            depart = fabriquer(source, ex["revision"], "complet", depot)
            avant = corriger(ex, depot, depart, args.python)
            subprocess.run(["bash", str(DOSSIER / "references" / f"{ex['id']}.sh")], cwd=depot, check=True,
                           env={**os.environ, "SOURCE": str(source)})
            changes(depot, depart)
            apres = corriger(ex, depot, depart, args.python)
        juste = bool(apres) and all(apres.values()) and not avant.get("demande", True)
        erreurs += not juste
        print("ok" if juste else "KO", ex["id"], "avant", avant, "après", apres)
    return 1 if erreurs else 0


def main() -> int:
    analyse = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    actions = analyse.add_subparsers(dest="action", required=True)
    for nom in ("valider", "preparer", "lancer", "noter"):
        p = actions.add_parser(nom)
        if nom != "valider":
            p.add_argument("dossier")
        if nom in ("valider", "preparer"):
            p.add_argument("--depot", action="append", required=True, metavar="NOM=CHEMIN")
            p.add_argument("--python", default=sys.executable)
        if nom == "preparer":
            p.add_argument("--repetitions", type=int, default=2)
            p.add_argument("--graine", type=int, default=44)
            p.add_argument("--condition", action="append", choices=CONDITIONS, help="limiter à une condition")
            p.add_argument("--nature", action="append", choices=("correction", "ajout", "decision"))
        if nom == "lancer":
            p.add_argument("--delai", type=int, default=1800)
    args = analyse.parse_args()
    if args.action == "valider":
        return valider(args)
    {"preparer": preparer, "lancer": memoire.lancer, "noter": noter}[args.action](args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
