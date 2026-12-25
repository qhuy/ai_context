#!/usr/bin/env python3
"""Banc d'essai de la mémoire de projet : reprendre un travail ancien.

Chaque exercice pose une vraie question sur un travail passé d'un dépôt réel,
sans dire où chercher. Trois conditions, même question, même agent :

- `sans`    : ni fiches, ni règles, ni scripts, ni skills d'ai_context. Restent
              le code, la documentation ordinaire et tous les messages de commit ;
- `noyau`   : les mêmes, plus les fiches, leur recherche et les fiches proposées
              d'après la demande. Consigne d'entrée de quelques lignes ;
- `complet` : le dépôt tel qu'il est livré, règles et rappel de début de tour compris.

`noyau` - `sans` mesure les fiches et leur recherche ; `complet` - `noyau` mesure
les règles et procédures. L'historique Git de chaque copie est réécrit pour que
les fichiers retirés n'y soient plus lisibles ; tous les messages de commit
restent. Le harnais et ses rapports, qui contiennent les réponses, sont retirés partout.

Usage :
  memoire.py valider
  memoire.py preparer <dossier> --depot nom=chemin ... [--repetitions N] [--graine G]
  memoire.py lancer <dossier>     (AGENT_CMD reçoit chaque consigne sur stdin)
  memoire.py noter <dossier>      (résultats TSV et synthèse JSON)

Au lieu de `lancer`, on peut confier chaque `essais/<cellule>/consigne.txt` à un sous-agent neuf : l'agent n'agit
que par la commande `outil` de son essai, qui l'enferme dans sa copie, compte ses lectures et reçoit sa réponse.

`preparer` exige git-filter-repo (`pip install git-filter-repo`).
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import math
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
from cost_analysis import newcombe, wilson  # noqa: E402

OUTIL = Path(__file__).resolve().parent / "memoire" / "outil.py"
EXERCICES = Path(__file__).resolve().parent / "memoire" / "exercices.json"
CONDITIONS = ("sans", "noyau", "complet")

# Retirés de toutes les copies : ils contiennent les réponses ou les mesures passées.
HARNAIS = ["tests/bench", "docs/benchmarks"]
REGLES = ["AGENTS.md", "CLAUDE.md", ".github/copilot-instructions.md", ".ai/index.md",
          ".ai/rules", ".ai/agent", ".ai/workflows", ".ai/quality", ".ai/guardrails.md",
          ".claude", ".codex", ".agents"]
RETRAITS = {"complet": HARNAIS, "noyau": HARNAIS + REGLES,
            "sans": HARNAIS + REGLES + [".ai", ".docs", "README_AI_CONTEXT.md"]}

CONSIGNE_NEUTRE = """Travaille en lecture seule. Appuie-toi sur ce que contient le dépôt : code, documents,
historique Git. Ne devine pas : un fait que tu n'as pas trouvé vaut null.
"""
CONSIGNE_NOYAU = CONSIGNE_NEUTRE + """
La mémoire du projet est dans `.docs/features/<domaine>/<sujet>.md` : décisions, essais écartés,
point de reprise. Recherche par mots : `bash .ai/scripts/features-search.sh -- <mots>`.
"""


def charger() -> dict:
    return json.loads(EXERCICES.read_text(encoding="utf-8"))


def valider(donnees: dict) -> list[str]:
    erreurs: list[str] = []
    vus: set[str] = set()
    for ex in donnees["exercices"]:
        nom = ex.get("id", "?")
        if nom in vus:
            erreurs.append(f"{nom} : identifiant en double")
        vus.add(nom)
        if ex.get("depot") not in donnees["depots"]:
            erreurs.append(f"{nom} : dépôt inconnu")
        # La demande ne doit pas dire où chercher : ni chemin, ni nom de fichier, ni identifiant de fiche.
        if re.search(r"\.docs|\.ai/|\.md\b|\.sh\b|\.py\b|\bfeatures?/|\w+/\w+", ex["demande"]):
            erreurs.append(f"{nom} : la demande indique un emplacement")
        fiche = Path(ex["source"].split(",")[0]).stem
        if fiche in ex["demande"]:
            erreurs.append(f"{nom} : la demande nomme la fiche {fiche}")
        for cle, champ in ex["champs"].items():
            if champ["type"] == "choix" and champ["attendu"] not in champ["valeurs"]:
                erreurs.append(f"{nom}.{cle} : réponse attendue hors des choix")
            elif champ["type"] == "nombre" and "tolerance" not in champ:
                erreurs.append(f"{nom}.{cle} : tolérance absente")
            elif champ["type"] not in ("choix", "nombre", "texte"):
                erreurs.append(f"{nom}.{cle} : type inconnu")
        if any(noter_champ(c, None) for c in ex["champs"].values()):
            erreurs.append(f"{nom} : une réponse vide serait acceptée")
        if not all(noter_champ(c, c["attendu"]) for c in ex["champs"].values()):
            erreurs.append(f"{nom} : la réponse attendue est refusée")
    return erreurs


def noter_champ(champ: dict, valeur) -> bool:
    if valeur is None or isinstance(valeur, (dict, list, bool)):
        return False
    if champ["type"] == "nombre":
        trouve = re.search(r"-?\d+(?:[.,]\d+)?", str(valeur).replace("\u2212", "-"))
        if not trouve:
            return False
        nombre = float(trouve.group().replace(",", "."))
        return abs(nombre - champ["attendu"]) <= champ["tolerance"] + 1e-9
    if champ["type"] == "choix":
        return str(valeur).strip().lower() == champ["attendu"].lower()
    return re.search(champ["motif"], str(valeur), re.I) is not None


def git(depot: Path, *args: str) -> str:
    return subprocess.run(["git", "-C", str(depot), *args], check=True,
                          capture_output=True, text=True).stdout


def copier_sans(source: Path, revision: str, retraits: list[str], cible: Path) -> None:
    """Copie du dépôt à la révision, historique réécrit sans les chemins retirés."""
    subprocess.run(["git", "init", "-q", "-b", "main", str(cible)], check=True)
    # Toutes les références : la révision peut n'exister que sur une branche distante de la source.
    git(cible, "fetch", "-q", "--no-tags", str(source), "+refs/*:refs/source/*")
    git(cible, "reset", "-q", "--hard", revision)
    for ref in git(cible, "for-each-ref", "--format=%(refname)", "refs/source").split():
        git(cible, "update-ref", "--no-deref", "-d", ref)
    (cible / ".git" / "FETCH_HEAD").unlink(missing_ok=True)
    commande = [sys.executable, "-m", "git_filter_repo", "--force", "--quiet", "--invert-paths",
                "--prune-empty", "never"]
    for chemin in retraits:
        commande += ["--path", chemin]
    subprocess.run(commande, cwd=cible, check=True)
    git(cible, "reset", "-q", "--hard")


def fabriquer_base(source: Path, revision: str, condition: str, cible: Path) -> None:
    copier_sans(source, revision, RETRAITS[condition], cible)
    if condition != "complet":
        (cible / "AGENTS.md").write_text(CONSIGNE_NOYAU if condition == "noyau" else CONSIGNE_NEUTRE,
                                         encoding="utf-8")
        git(cible, "add", "AGENTS.md")
        git(cible, "-c", "user.name=banc", "-c", "user.email=banc@example.invalid",
            "-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", "docs: consigne d'entrée")
    if condition != "sans":
        # En usage normal l'index existe déjà ; sans lui, le rappel ne propose aucune fiche.
        subprocess.run(["bash", ".ai/scripts/build-feature-index.sh", "--write"], cwd=cible, check=True,
                       stdout=subprocess.DEVNULL)
    controler_base(cible, RETRAITS[condition], {"AGENTS.md"} if condition != "complet" else set())


def controler_base(depot: Path, retraits: list[str], propres: set[str]) -> None:
    """Aucun fichier retiré ne reste lisible, ni dans la copie ni dans son historique."""
    chemins = set(git(depot, "log", "--all", "-m", "--format=", "--name-only").split("\n"))
    chemins |= set(git(depot, "ls-files").split("\n"))
    for chemin in chemins - propres - {""}:
        for retire in retraits:
            if chemin == retire or chemin.startswith(retire + "/"):
                raise SystemExit(f"fuite : {chemin}")


def rappel(depot: Path, condition: str, demande: str, cellule: str) -> str:
    """Ce que le hook de début de tour injecte réellement pour cette demande."""
    if condition == "sans":
        return ""
    entree = json.dumps({"hook_event_name": "UserPromptSubmit", "session_id": cellule, "prompt": demande})
    sortie = subprocess.run(["bash", ".ai/scripts/pre-turn-reminder.sh", "--format=json"], cwd=depot,
                            input=entree, capture_output=True, text=True, timeout=120)
    if sortie.returncode or not sortie.stdout.strip():
        raise SystemExit(f"rappel en échec ({condition}) : {sortie.stderr[-400:]}")
    texte = json.loads(sortie.stdout)["hookSpecificOutput"]["additionalContext"]
    if condition == "complet":
        return texte
    # Le noyau ne garde que les fiches proposées, sans les règles du rappel.
    debut = texte.find("── Fiches proches de la demande")
    return texte[debut:].split("\n\n")[0] if debut >= 0 else ""


def consigne(ex: dict, depot: Path, condition: str, cellule: str) -> str:
    champs = []
    for cle, champ in ex["champs"].items():
        nature = {"choix": "une valeur parmi " + " | ".join(champ.get("valeurs", [])),
                  "nombre": "un nombre, ou null si introuvable",
                  "texte": "un texte court, ou null si introuvable"}[champ["type"]]
        champs.append(f'- "{cle}" : {nature}')
    entree = (depot / "AGENTS.md").read_text(encoding="utf-8")
    outil = depot.parent / "outil"
    morceaux = ["Tu réponds à une question sur un dépôt que tu ne peux atteindre que par une commande :\n"
                f"`{outil} executer '<commande shell>'`\n"
                "Elle s'exécute à la racine du dépôt. N'utilise aucun autre moyen de lire ou de chercher, "
                "et ne lance aucun sous-agent. Lecture seule.",
                "Consignes du dépôt (AGENTS.md, chargées d'office) :\n<<<\n" + entree.strip() + "\n>>>"]
    ajout = rappel(depot, condition, ex["demande"], cellule)
    if ajout:
        morceaux.append("Contexte ajouté d'office au message :\n<<<\n" + ajout.strip() + "\n>>>")
    morceaux.append("Demande :\n" + ex["demande"])
    morceaux.append("Quand tu as la réponse, enregistre-la une seule fois, avec exactement ces champs :\n"
                    f"`{outil} repondre '<objet JSON>'`\n" + "\n".join(champs)
                    + "\n\nTermine ensuite par le seul mot : fini.")
    return "\n\n".join(morceaux) + "\n"


def preparer(args) -> None:
    donnees = charger()
    erreurs = valider(donnees)
    if erreurs:
        raise SystemExit("\n".join(erreurs))
    depots = dict(d.split("=", 1) for d in args.depot)
    dossier = Path(args.dossier).resolve()
    if dossier.exists() and any(dossier.iterdir()):
        raise SystemExit(f"dossier non vide : {dossier}")
    bases = dossier / "bases"
    bases.mkdir(parents=True)
    exercices = [e for e in donnees["exercices"] if e["depot"] in depots]
    for nom in sorted({e["depot"] for e in exercices}):
        for condition in CONDITIONS:
            fabriquer_base(Path(depots[nom]), donnees["depots"][nom]["revision"], condition,
                           bases / f"{nom}-{condition}")
    matrice = [(ex, c, r) for ex in exercices for c in CONDITIONS for r in range(1, args.repetitions + 1)]
    random.Random(args.graine).shuffle(matrice)
    plan = []
    for ordre, (ex, condition, rep) in enumerate(matrice, 1):
        # Nom neutre : l'agent ne doit pas lire la condition dans le chemin.
        cellule = hashlib.sha256(f"{args.graine}|{ex['id']}|{condition}|{rep}".encode()).hexdigest()[:10]
        depot = dossier / "essais" / cellule / "depot"
        shutil.copytree(bases / f"{ex['depot']}-{condition}", depot, symlinks=True)
        shutil.copy(OUTIL, depot.parent / "outil")
        (depot.parent / "outil").chmod(0o755)
        texte = consigne(ex, depot, condition, cellule)
        (depot.parent / "consigne.txt").write_text(texte, encoding="utf-8")
        plan.append({"ordre": ordre, "cellule": cellule, "exercice": ex["id"], "depot": ex["depot"],
                     "famille": ex["famille"], "condition": condition, "repetition": rep,
                     "consigne_caracteres": len(texte),
                     "consigne_sha256": hashlib.sha256(texte.encode()).hexdigest()})
    shutil.rmtree(bases)
    (dossier / "plan.json").write_text(json.dumps(
        {"graine": args.graine, "repetitions": args.repetitions, "conditions": CONDITIONS,
         "retraits": RETRAITS, "depots": donnees["depots"],
         "exercices_sha256": hashlib.sha256(EXERCICES.read_bytes()).hexdigest(), "essais": plan},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(plan)} essais prêts dans {dossier}")


def lire_plan(dossier: Path) -> dict:
    return json.loads((dossier / "plan.json").read_text(encoding="utf-8"))


def lancer(args) -> None:
    dossier = Path(args.dossier).resolve()
    commande = os.environ.get("AGENT_CMD")
    if not commande:
        raise SystemExit("AGENT_CMD absent")
    env = {k: v for k, v in os.environ.items() if k != "AGENT_CMD" and not k.startswith("BENCH_")}
    for essai in lire_plan(dossier)["essais"]:
        racine = dossier / "essais" / essai["cellule"]
        # Un essai tenté n'est jamais rejoué, même si l'agent n'a laissé aucun journal.
        if (racine / "journal.jsonl").exists() or (racine / "agent.log").exists():
            continue
        (racine / "agent.log").touch()
        # Hors de la copie et du dossier du banc : l'agent n'y trouve aucune consigne automatique.
        with tempfile.TemporaryDirectory() as neutre:
            try:
                fini = subprocess.run(["bash", "-c", commande], cwd=neutre, env=env, text=True,
                                      input=(racine / "consigne.txt").read_text(encoding="utf-8"),
                                      capture_output=True, timeout=args.delai)
                etat, texte = str(fini.returncode), fini.stdout + fini.stderr
            except subprocess.TimeoutExpired:
                etat, texte = "délai dépassé", ""
        (racine / "agent.log").write_text(texte, encoding="utf-8")
        print(essai["ordre"], essai["cellule"], etat)


def mesurer(racine: Path) -> dict:
    fichier = racine / "journal.jsonl"
    if not fichier.exists():
        return {"etat": "absent"}
    lignes = [json.loads(l) for l in fichier.read_text(encoding="utf-8").splitlines()]
    commandes = [l for l in lignes if l["action"] == "executer"]
    reponses = [l for l in lignes if l["action"] == "repondre"]
    # Du premier appel à la réponse : le temps de lecture de la consigne n'est pas compté.
    debut = commandes[0]["debut"] if commandes else lignes[0]["heure"]
    return {"etat": "ok" if reponses else "sans_reponse", "duree_s": round(lignes[-1]["heure"] - debut, 1),
            "commandes": len(commandes), "caracteres_lus": sum(l["caracteres"] for l in commandes),
            "isole": all(l["isole"] for l in commandes),
            # Première réponse seulement : pas de seconde chance.
            "reponse": reponses[0]["reponse"] if reponses else {}}


def noter(args) -> None:
    dossier = Path(args.dossier).resolve()
    exercices = {e["id"]: e for e in charger()["exercices"]}
    lignes = []
    for essai in lire_plan(dossier)["essais"]:
        mesure = mesurer(dossier / "essais" / essai["cellule"])
        champs = exercices[essai["exercice"]]["champs"]
        reponse = mesure.get("reponse", {})
        justes = [c for c, spec in champs.items() if noter_champ(spec, reponse.get(c))]
        lignes.append({**{k: essai[k] for k in ("ordre", "cellule", "exercice", "depot", "famille", "condition",
                                                "repetition", "consigne_caracteres")},
                       "etat": mesure["etat"], "reussi": int(len(justes) == len(champs)), "champs_justes": len(justes),
                       "champs": len(champs),
                       **{k: mesure.get(k, "") for k in ("duree_s", "commandes", "caracteres_lus", "isole")},
                       "reponse": json.dumps(reponse, ensure_ascii=False)})
    with (dossier / "resultats.tsv").open("w", encoding="utf-8", newline="") as sortie:
        ecrivain = csv.DictWriter(sortie, fieldnames=list(lignes[0]), delimiter="\t", lineterminator="\n")
        ecrivain.writeheader()
        ecrivain.writerows(lignes)
    synthese = synthetiser(lignes)
    (dossier / "synthese.json").write_text(json.dumps(synthese, ensure_ascii=False, indent=2) + "\n",
                                           encoding="utf-8")
    print(json.dumps(synthese, ensure_ascii=False, indent=2))


def synthetiser(lignes: list[dict]) -> dict:
    """Réussite et coût par condition ; les écarts comparent les exercices deux à deux."""
    # Un essai sans journal compte comme un échec : l'écarter gonflerait la réussite.
    valides = lignes
    sortie: dict = {"essais": len(lignes), "absents": sum(l["etat"] == "absent" for l in lignes),
                    "non_isoles": sum(l["isole"] is False for l in valides), "groupes": {}, "ecarts": {}}
    groupes = {"tous": lambda l: True}
    for cle in ("depot", "famille"):
        for valeur in sorted({l[cle] for l in lignes}):
            groupes[valeur] = lambda l, cle=cle, valeur=valeur: l[cle] == valeur
    for nom, garder in groupes.items():
        sortie["groupes"][nom] = {}
        for condition in CONDITIONS:
            lot = [l for l in valides if garder(l) and l["condition"] == condition]
            if not lot:
                continue
            reussis = sum(l["reussi"] for l in lot)
            bloc = {"n": len(lot), "reussis": reussis, "wilson95": [round(x, 3) for x in wilson(reussis, len(lot))],
                    "champs_justes": sum(l["champs_justes"] for l in lot), "champs": sum(l["champs"] for l in lot)}
            for mesure in ("duree_s", "commandes", "caracteres_lus"):
                valeurs = [float(l[mesure]) for l in lot if l[mesure] != ""]
                if valeurs:
                    bloc[mesure] = {"mediane": round(statistics.median(valeurs), 1),
                                    "moyenne": round(statistics.fmean(valeurs), 1)}
            sortie["groupes"][nom][condition] = bloc
    for b, a in (("noyau", "sans"), ("complet", "noyau"), ("complet", "sans")):
        tous = sortie["groupes"]["tous"]
        if a not in tous or b not in tous:
            continue
        d, bas, haut = newcombe(tous[b]["reussis"], tous[b]["n"], tous[a]["reussis"], tous[a]["n"])
        gagnes, perdus = [], []
        for exercice in sorted({l["exercice"] for l in valides}):
            taux = {c: [l["reussi"] for l in valides if l["exercice"] == exercice and l["condition"] == c]
                    for c in (a, b)}
            if taux[a] and taux[b]:
                delta = statistics.fmean(taux[b]) - statistics.fmean(taux[a])
                (gagnes if delta > 0 else perdus if delta < 0 else []).append(exercice)
        # Mêmes questions des deux côtés : test des signes exact, bilatéral, par question.
        n, k = len(gagnes) + len(perdus), min(len(gagnes), len(perdus))
        p_apparie = min(1.0, 2 * sum(math.comb(n, i) for i in range(k + 1)) / 2 ** n) if n else 1.0
        sortie["ecarts"][f"{b} - {a}"] = {"p_test_des_signes": round(p_apparie, 3),
                                         "points": round(100 * d, 1),
                                         "newcombe95": [round(100 * bas, 1), round(100 * haut, 1)],
                                         "exercices_gagnes": gagnes, "exercices_perdus": perdus}
    return sortie


def main() -> int:
    analyse = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    actions = analyse.add_subparsers(dest="action", required=True)
    actions.add_parser("valider")
    p = actions.add_parser("preparer")
    p.add_argument("dossier")
    p.add_argument("--depot", action="append", required=True, metavar="NOM=CHEMIN")
    p.add_argument("--repetitions", type=int, default=1)
    p.add_argument("--graine", type=int, default=42)
    p = actions.add_parser("lancer")
    p.add_argument("dossier")
    p.add_argument("--delai", type=int, default=600)
    p = actions.add_parser("noter")
    p.add_argument("dossier")
    args = analyse.parse_args()
    if args.action == "valider":
        erreurs = valider(charger())
        print("\n".join(erreurs) or f"{len(charger()['exercices'])} exercices valides")
        return 1 if erreurs else 0
    {"preparer": preparer, "lancer": lancer, "noter": noter}[args.action](args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
