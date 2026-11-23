"""Rapproche les lignes candidates de l'étage 2 et les références de l'inventaire.

Usage, depuis la racine du dépôt, avec CORPUS et P1 définis comme dans l'inventaire :
  rg -n -i --hidden -g '!.ai/project/**' -e "$P1" "${CORPUS[@]}" \
    | python3 -I .docs/features/workflow/aic-dev-chantier-autonome/rapprocher.py .
Option --relire : affiche aussi les lignes citées par l'inventaire qui ne sont pas candidates
(lues à l'étage 1), pour vérifier qu'elles portent bien la consigne annoncée.

Zones lues dans l'inventaire, par titre :
  retenus     tableaux F1 à F9 et F11
  contrôles   tableau F10
  huy         section « Arrêts remontés à Huy »
  écartés     annexe ; un chemin cité sans ligne y vaut pour tout le fichier
Les autres sections (méthode, points à reprendre, coordination) ne couvrent rien.
Les copies .agents/skills sont rapportées à .claude/skills. Le gabarit n'est pas couvert.
"""
import re
import sys
from pathlib import Path

INVENTAIRE = ".docs/features/workflow/aic-dev-chantier-autonome/inventaire-arrets-humains.md"
root = Path(sys.argv[1])
relire = "--relire" in sys.argv[2:]
inv = (root / INVENTAIRE).read_text(encoding="utf-8")

SHORT = {
    "initiative-contract.md": ".ai/agent/initiative-contract.md",
    "response-style.md": ".ai/agent/response-style.md",
    "application-review.md": ".ai/review/application-review.md",
    "QUALITY_GATE.md": ".ai/quality/QUALITY_GATE.md",
    "ship": ".claude/skills/aic-ship/workflow.md",
}


def norm(path: str) -> str:
    if path in SHORT:
        return SHORT[path]
    if "/" not in path and path.endswith(".md") and (root / ".ai/workflows" / path).exists():
        return ".ai/workflows/" + path
    if "/" not in path and path.endswith(".sh"):
        return ".ai/scripts/" + path
    m = re.fullmatch(r"(aic(?:-[a-z-]+)?)/(workflow|SKILL)\.md", path)
    if m:
        return f".claude/skills/{m.group(1)}/{m.group(2)}.md"
    if path.startswith(".agents/skills/"):
        return ".claude/skills/" + path[len(".agents/skills/"):]
    return path


def expand(spec: str) -> set:
    out = set()
    for a, b in re.findall(r"(\d+)(?:-(\d+))?", spec):
        out.update(range(int(a), int(b or a) + 1))
    return out


LINES = r"(\d+(?:-\d+)?(?:\s*,\s*\d+(?:-\d+)?)*)"


def refs_in(text: str, whole_files: bool = False) -> dict:
    found = {}
    for m in re.finditer(r"`([^`\s:]+):" + LINES + r"\s*`", text):
        found.setdefault(norm(m.group(1)), set()).update(expand(m.group(2)))
    for m in re.finditer(r"(?<![\w/`.-])ship:" + LINES, text):
        found.setdefault(norm("ship"), set()).update(expand(m.group(1)))
    if whole_files:
        for m in re.finditer(r"`([^`\s:]+)`", text):
            key = norm(m.group(1))
            if (root / key).is_file():
                found[key] = None  # tout le fichier
    return found


def section(start: str, stop_re: str) -> str:
    i = inv.index(start)
    m = re.compile(stop_re, re.M).search(inv, i + len(start))
    return inv[i:m.start() if m else len(inv)]


inventaire = section("## Inventaire", r"^## ")
f10 = section("### F10", r"^##+ ")
zones = {
    "retenus": refs_in(inventaire.replace(f10, "")),
    "controles": refs_in(f10),
    "huy": refs_in(section("## Arrêts remontés à Huy", r"^## ")),
    "ecartes": refs_in(section("## Annexe", r"^## "), whole_files=True),
}


def has(zone: str, key: str, n: int) -> bool:
    z = zones[zone]
    return key in z and (z[key] is None or n in z[key])


cands = []
for line in sys.stdin.read().splitlines():
    m = re.match(r"([^:]+):(\d+):", line)
    if m:
        cands.append((norm(m.group(1)), int(m.group(2)), line))

counts = dict.fromkeys(zones, 0)
uncovered = []
for key, n, line in cands:
    for zone in zones:  # priorité : retenus, contrôles, huy, écartés
        if has(zone, key, n):
            counts[zone] += 1
            break
    else:
        uncovered.append(line)

doubles = []
for zone in ("retenus", "controles", "huy"):
    for key, lines in zones[zone].items():
        for n in sorted(lines):
            if has("ecartes", key, n):
                doubles.append(f"{key}:{n} ({zone} et écartés)")

print(" ".join([f"candidats={len(cands)}"] + [f"{z}={c}" for z, c in counts.items()]
               + [f"non_couverts={len(uncovered)}", f"doubles={len(doubles)}"]))
for titre, liste in (("non couverts", uncovered), ("à la fois retenus et écartés", doubles)):
    if liste:
        print(f"== {titre}")
        print("\n".join(x[:200] for x in liste))

if relire:
    cand_set = {(k, n) for k, n, _ in cands}
    print("== lignes citées hors candidats (étage 1)")
    for zone in ("retenus", "controles", "huy"):
        for key, lines in sorted(zones[zone].items()):
            path = root / key
            if not path.is_file():
                print(f"{key} : fichier absent ({zone})")
                continue
            text = path.read_text(encoding="utf-8", errors="replace").splitlines()
            for n in sorted(lines):
                if (key, n) not in cand_set:
                    body = text[n - 1].strip() if 0 < n <= len(text) else "<au-delà de la fin>"
                    print(f"{key}:{n}: {body[:140]}")
