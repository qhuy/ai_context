#!/usr/bin/env python3
"""Propose des liens entre fichiers et fiches à partir de l'historique Git.

Un fichier souvent modifié dans le même commit qu'une fiche (ou que son journal)
appartient probablement à cette fiche. Le script propose, un humain valide : il lit
et n'écrit rien dans le dépôt.

Score d'une fiche pour un fichier, de 0 à 100 % : moyenne de deux parts. L'historique :
somme, sur leurs commits communs, de 1 / nombre de fiches du commit (triple pour le
commit qui crée le fichier), divisée par la somme de toutes les fiches. Le nom : mots
communs entre le nom du fichier et l'identifiant de la fiche. Les commits de plus de --max-fichiers
fichiers sont ignorés : ils ne disent rien d'un lien précis.

Usage (Python 3.9+, Git, jq et bash) :
  python3 .ai/project/scripts/proposer-liens.py            # propositions, en Markdown
  python3 .ai/project/scripts/proposer-liens.py --mesure   # justesse sur les liens déjà connus
"""

import argparse
import json
import re
import subprocess
import sys
from collections import defaultdict

FICHE = re.compile(r"^\.docs/features/([^/]+)/([^/]+?)(?:\.worklog)?\.md$")
# Mêmes racines et extension que `coverage` dans .ai/project/config.yml.
CODE = re.compile(r"^(?:\.ai/scripts|tests)/.*\.sh$")


def run(*cmd):
    return subprocess.run(cmd, check=True, capture_output=True, text=True).stdout


def glob_to_regex(touch):
    """Même lecture que `path_matches_touch` : `**` traverse les dossiers, `*` non."""
    touch = touch.rstrip("/")
    out = ""
    i = 0
    while i < len(touch):
        if touch.startswith("**/", i):
            out, i = out + "(?:.*/)?", i + 3
        elif touch.startswith("**", i):
            out, i = out + ".*", i + 2
        elif touch[i] == "*":
            out, i = out + "[^/]*", i + 1
        elif touch[i] == "?":
            out, i = out + "[^/]", i + 1
        else:
            out, i = out + re.escape(touch[i]), i + 1
    return re.compile("^" + out + ("$" if re.search(r"[*?]", touch) else "(?:/.*)?$"))


def is_precise(touch):
    """Un motif de premier niveau (`.ai/**`) couvre un fichier sans dire à quelle fiche il appartient."""
    return "/" in re.split(r"[*?]", touch)[0].rstrip("/") or not re.search(r"[*?]", touch)


def read_history(max_files):
    """Commits du plus ancien au plus récent : liste d'ensembles de chemins, noms actuels."""
    commits, current, renamed = [], None, {}
    raw = run("git", "-c", "core.quotePath=false", "log", "--no-merges", "-M", "--name-status", "--format=tformat:@")
    for line in raw.splitlines():
        if line == "@":
            current = {}
            commits.append(current)
        elif line:
            status, *paths = line.split("\t")
            # Du plus récent au plus ancien : un ancien nom est ramené au nom actuel.
            path = renamed.get(paths[-1], paths[-1])
            if status[0] == "R":
                renamed[paths[0]] = path
            current[path] = status[0]
    return [c for c in commits if 0 < len(c) <= max_files]


def name_likeness(path, fiche):
    """Mots communs entre le nom du fichier et l'identifiant de la fiche, de 0 à 1."""
    a = set(re.split(r"[-_.]+", re.sub(r"^(?:test|check)-", "", path.rsplit("/", 1)[-1][: -len(".sh")]))) - {""}
    b = set(fiche.split("/")[1].split("-"))
    return len(a & b) / len(a | b)


def score_files(commits, features):
    scores = defaultdict(lambda: defaultdict(float))
    counts = defaultdict(lambda: defaultdict(int))
    for commit in commits:
        fiches = {f"{m[1]}/{m[2]}" for p in commit if (m := FICHE.match(p))} & features
        for path, status in commit.items():
            if not CODE.match(path):
                continue
            for fiche in fiches:
                scores[path][fiche] += (3 if status == "A" else 1) / len(fiches)
                counts[path][fiche] += 1
    ranked = {}
    for path, by_fiche in scores.items():
        total = sum(by_fiche.values())
        found = ((s / total + name_likeness(path, f)) / 2 for f, s in by_fiche.items())
        ranked[path] = sorted(
            ((score, counts[path][f], f) for score, f in zip(found, by_fiche)),
            key=lambda x: (-x[0], -x[1], x[2]),
        )
    return ranked


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--mesure", action="store_true", help="justesse sur les fichiers à fiche unique")
    parser.add_argument("--max-fichiers", type=int, default=60)
    parser.add_argument("--seuil-partage", type=int, default=4, help="fiches directes à partir desquelles un fichier est jugé partagé")
    args = parser.parse_args()

    if run("git", "rev-parse", "--is-shallow-repository").strip() == "true":
        sys.exit("proposer-liens : historique tronqué, lancer d'abord `git fetch --unshallow`.")
    index = json.loads(run("bash", ".ai/scripts/build-feature-index.sh"))
    direct, shared = {}, {}
    for f in index["features"]:
        key = f"{f['scope']}/{f['id']}"
        direct[key] = [(t, glob_to_regex(t)) for t in f["touches"]]
        shared[key] = [glob_to_regex(t) for t in f["touches_shared"]]
    files = [p for p in run("git", "ls-files").splitlines() if CODE.match(p)]
    owners = {p: [k for k, ts in direct.items() if any(is_precise(t) and r.match(p) for t, r in ts)] for p in files}
    ranked = score_files(read_history(args.max_fichiers), set(direct))

    if args.mesure:
        known = [(p, o[0], ranked.get(p, [])) for p, o in owners.items() if len(o) == 1]
        for low in (0.0, 0.2, 0.3, 0.5):
            kept = [(o, r) for _, o, r in known if r and r[0][0] >= low]
            first = sum(r[0][2] == o for o, r in kept)
            third = sum(o in [x[2] for x in r[:3]] for o, r in kept)
            print(f"score >= {low:.0%} : {len(kept)} fichiers sur {len(known)}, bonne fiche en premier {first}, dans les trois premières {third}")
        return

    print("## Fichiers sans fiche directe\n\n| Fichier | Fiche proposée | Score | Commits communs | Autres pistes |\n|---|---|---:|---:|---|")
    for path in files:
        if owners[path]:
            continue
        best = ranked.get(path, [])
        if not best:
            print(f"| `{path}` | aucune piste | | | |")
            continue
        part, n, fiche = best[0]
        others = ", ".join(f"`{f}` ({p:.0%})" for p, _, f in best[1:3])
        mark = " (déjà en partagé)" if any(r.match(path) for r in shared[fiche]) else ""
        print(f"| `{path}` | `{fiche}`{mark} | {part:.0%} | {n} | {others} |")

    print("\n## Fichiers revendiqués par plusieurs fiches\n\n| Fichier | À garder en direct | À passer en partagé |\n|---|---|---|")
    for path in files:
        if len(owners[path]) < args.seuil_partage:
            continue
        part = {f: p for p, _, f in ranked.get(path, [])}
        order = sorted(owners[path], key=lambda k: (-part.get(k, 0), k))
        rest = ", ".join(f"`{k}` ({part.get(k, 0):.0%})" for k in order[1:])
        print(f"| `{path}` | `{order[0]}` ({part.get(order[0], 0):.0%}) | {rest} |")


if __name__ == "__main__":
    main()
