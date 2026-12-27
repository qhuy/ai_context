#!/usr/bin/env python3
"""Seul accès d'un agent à la copie d'un essai du banc de mémoire.

  outil executer '<commande shell>'   exécute la commande à la racine du dépôt (`-` : commande lue sur l'entrée)
  outil repondre '<objet JSON>'       enregistre la réponse finale

Chaque appel est noté dans `journal.jsonl` : heure, commande, octets rendus. Sous Linux avec les droits
d'administration, la commande ne voit que la copie : ni autres essais, ni dossier personnel, ni réseau.
"""

import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

RACINE = Path(__file__).resolve().parent
LIMITE = 30000  # ce qu'un agent voit d'une sortie ; au-delà, elle est coupée et l'agent le sait
VUE = "/mnt/depot"
ISOLER = ("mount --make-rprivate / && mount -t tmpfs tmpfs /mnt && mkdir /mnt/depot && "
          'mount --bind "$0" /mnt/depot && for d in /home /root /tmp; do mount -t tmpfs tmpfs "$d" || exit 97; done && '
          'cd /mnt/depot && exec bash -c "$1"')


def isolable() -> bool:
    return bool(shutil.which("unshare")) and subprocess.run(
        ["unshare", "-mn", "bash", "-c", ISOLER, str(RACINE / "depot"), "true"],
        capture_output=True).returncode == 0


def noter(**champs) -> None:
    with (RACINE / "journal.jsonl").open("a", encoding="utf-8") as journal:
        journal.write(json.dumps({"heure": time.time(), **champs}, ensure_ascii=False) + "\n")


def main() -> int:
    if len(sys.argv) != 3 or sys.argv[1] not in ("executer", "repondre"):
        print(__doc__, file=sys.stderr)
        return 2
    action, texte = sys.argv[1:]
    if texte == "-":
        texte = sys.stdin.read()
    if action == "repondre":
        try:
            if not isinstance(json.loads(texte), dict):
                raise ValueError
        except ValueError:
            print("Refusé : il faut un objet JSON valide.", file=sys.stderr)
            return 2
        noter(action=action, reponse=json.loads(texte))
        print("Réponse enregistrée.")
        return 0
    isole = isolable()
    env = {k: v for k, v in os.environ.items() if not k.startswith(("BENCH_", "AGENT_"))}
    commande = (["unshare", "-mn", "bash", "-c", ISOLER, str(RACINE / "depot"), texte] if isole
                else [shutil.which("bash") or "bash", "-c", texte])
    debut = time.time()
    try:
        fini = subprocess.run(commande, cwd=RACINE / "depot", env=env, stdin=subprocess.DEVNULL,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
        sortie, code = fini.stdout, fini.returncode
    except subprocess.TimeoutExpired as erreur:
        sortie, code = (erreur.stdout or b"") + "\n[délai de 90 s dépassé]\n".encode(), 124
    texte_sortie = sortie.decode("utf-8", "replace")
    if len(texte_sortie) > LIMITE:
        texte_sortie = texte_sortie[:LIMITE] + f"\n[coupé à {LIMITE} caractères sur {len(texte_sortie)}]\n"
    noter(action=action, commande=texte, code=code, isole=isole, debut=debut, caracteres=len(texte_sortie))
    sys.stdout.write(texte_sortie)
    return code


if __name__ == "__main__":
    sys.exit(main())
