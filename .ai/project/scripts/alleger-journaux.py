#!/usr/bin/env python3
"""Retire du dépôt les traces que Git garde déjà.

- Preuves de relecture (`.docs/features/<scope>/<id>/review/*.md`) : une preuve ne vaut
  que pour le contenu exact relu. Une fois ce contenu fusionné, plus aucun contrôle ne la
  lit. Elle est retirée après --jours jours, sauf si un fichier autre qu'un journal ou une
  preuve la cite, ou si elle valide une règle métier (`kind:` dans l'en-tête).
- Entrées « — auto » des journaux : listes de fichiers modifiés, que `git log` donne déjà.
  Une entrée complétée à la main est gardée.

Sans option, le script annonce seulement ; --appliquer modifie les fichiers, sans commit.
Retrouver une trace retirée : `git log --diff-filter=D -- <chemin>`, puis
`git show <commit>^:<chemin>`.

Usage (Python 3.9+ et Git) :
  python3 .ai/project/scripts/alleger-journaux.py [--jours=14] [--appliquer]
"""

import argparse
import datetime
import os
import re
import subprocess

PROOF = re.compile(r"^\.docs/features/[^/]+/[^/]+/review/(\d{4}-\d{2}-\d{2})-([^/]+)\.md$")
# Seulement ce que le hook écrit : une entrée où quelqu'un a ajouté du texte est gardée entière.
AUTO_ENTRY = re.compile(
    r"^## [^\n]* — auto[ \t]*\n"
    r"(?:[ \t]*\n|- Bascule phase : [^\n]*\n|- Fichiers modifiés :[ \t]*\n|  - \S+[ \t]*(?:\n|\Z))*"
    r"(?=## |\Z)",
    re.M,
)


def read(path):
    with open(path, encoding="utf-8", errors="surrogateescape", newline="") as f:
        return f.read()


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--jours", type=int, default=14)
    parser.add_argument("--appliquer", action="store_true")
    args = parser.parse_args()

    os.chdir(subprocess.run(["git", "rev-parse", "--show-toplevel"], check=True, capture_output=True, text=True).stdout.strip())
    listed = subprocess.run(["git", "ls-files", "-z"], check=True, capture_output=True, text=True).stdout
    tracked = [p for p in listed.split("\0") if p and os.path.isfile(p) and not os.path.islink(p)]
    journals = [p for p in tracked if p.startswith(".docs/features/") and p.endswith(".worklog.md")]
    proofs = [p for p in tracked if PROOF.match(p)]
    skipped = set(journals) | set(proofs)
    citing = "\n".join(read(p) for p in tracked if p not in skipped)

    limit = (datetime.date.today() - datetime.timedelta(days=args.jours)).isoformat()
    old = []
    for path in proofs:
        date, name = PROOF.match(path).groups()
        # Une preuve est aussi citée par sa seule empreinte (« -0271da7a.md », « 0271da7a »).
        fingerprint = re.match(r"[0-9a-f]{8}(?![0-9a-z])", name)
        header = read(path).split("\n---", 1)[0]
        if date > limit or re.search(r"^kind:", header, re.M):
            continue
        if f"{date}-{name}" in citing or (fingerprint and fingerprint[0] in citing):
            continue
        old.append(path)
    freed = sum(os.path.getsize(p) for p in old)
    print(f"Preuves de relecture retirées : {len(old)} sur {len(proofs)} ({freed // 1000} Ko)")

    entries = touched = cut = 0
    for path in journals:
        before = read(path)
        after, n = AUTO_ENTRY.subn("", before)
        if not n:
            continue
        entries += n
        touched += 1
        cut += len(before) - len(after)
        if args.appliquer:
            with open(path, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
                f.write(after.rstrip("\n") + "\n")
    print(f"Entrées automatiques retirées : {entries} dans {touched} journaux ({cut // 1000} Ko)")

    if args.appliquer:
        for path in old:
            os.remove(path)
            if not os.listdir(os.path.dirname(path)):
                os.rmdir(os.path.dirname(path))
    else:
        print("Rien n'est modifié : ajouter --appliquer.")


if __name__ == "__main__":
    main()
