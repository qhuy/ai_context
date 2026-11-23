#!/usr/bin/env python3
"""Retrait d'un composant d'ai_context, ou son remplacement par un placebo.

Conditions ajoutées au banc d'essai quand `BENCH_ABLATE` est défini
(`BENCH_ABLATE=mesh,rules`, ou `all`) :

- `minus-<composant>` : la couche complète, moins ce composant (fichiers
  supprimés, ou déclarations de hooks retirées) ;
- `placebo-<composant>` : la couche complète, ce composant remplacé par un
  témoin inerte aux mêmes chemins et à la même taille en octets (texte de
  remplissage sans information ni consigne ; hooks déclarés mais sans effet,
  fichier complété par des blancs JSON). Retirer ou remplacer la mémoire
  supprime aussi ses copies dérivées (index des fiches, historique, traces de
  session), sinon elle resterait lisible dans son cache.

Lecture : `with` - `placebo-X` isole l'effet du contenu de X, présence et volume
égaux ; `placebo-X` - `minus-X` isole l'effet de la seule présence (chemins
cités qui existent, volume lu). Le manifeste ci-dessous est versionné avec le
harnais et copié dans chaque bundle de preuve.

Usage :
  python3 ablation.py validate
  python3 ablation.py conditions <spec>
  python3 ablation.py apply <copie-de-travail> <condition>
  python3 ablation.py strip-hooks <copie-de-travail>
  python3 ablation.py check-wiring <copie-de-travail>
  python3 ablation.py mesh-present <condition>
"""

from __future__ import annotations

import fnmatch
import json
import re
import shutil
import sys
from pathlib import Path

MANIFEST_VERSION = 1

# Un composant = un ensemble de chemins relatifs à la racine du dépôt (kind
# "files") ou les déclarations de hooks de fichiers de réglages (kind "hooks").
# Le socle (`.ai/scripts`, `.ai/config.yml`, `.ai/schema`, `.ai/project`) n'est
# jamais retiré seul : les hooks et les procédures l'appellent.
COMPONENTS: dict[str, dict] = {
    "shims": {
        "kind": "files",
        "label": "consignes d'entrée des agents",
        "paths": ["AGENTS.md", "CLAUDE.md", ".github/copilot-instructions.md"],
    },
    "rules": {
        "kind": "files",
        "label": "index, règles, contrats d'agent, procédures et gate",
        "paths": [".ai/index.md", ".ai/rules", ".ai/agent", ".ai/workflows",
                  ".ai/quality", ".ai/guardrails.md"],
    },
    "mesh": {
        "kind": "files",
        "label": "mémoire : fiches, journaux, cadrages",
        "paths": [".docs"],
        # Copies dérivées de la mémoire (index, historique, traces de session) :
        # supprimées dans les deux modes, sinon la mémoire « retirée » resterait
        # lisible dans son cache. Le runtime reconstruit l'index depuis `.docs`.
        "derived": [".ai/.feature-index.json*", ".ai/.feature-index.checked*",
                    ".ai/.progress-history.jsonl", ".ai/.session-edits.log",
                    ".ai/.session-edits.flushed", ".ai/.session-docs.log",
                    ".ai/.context-relevance.jsonl*", ".ai/.session-injected-docs"],
    },
    "skills": {
        "kind": "files",
        "label": "skills du dépôt",
        "paths": [".claude/skills", ".agents/skills"],
    },
    "hooks": {
        "kind": "hooks",
        "label": "hooks d'injection et de contrôle automatiques",
        "paths": [".claude/settings.json", ".codex/hooks.json"],
    },
}

# Chemins qui ne doivent jamais appartenir à un composant : le harnais, les
# preuves antérieures (exclus des copies) et le socle appelé par les hooks.
FORBIDDEN_PREFIXES = ("tests/bench", "docs/benchmarks", ".ai/scripts", ".ai/config.yml",
                      ".ai/schema", ".ai/project", ".git")

FILLER = (
    "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod "
    "tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, "
    "quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo "
    "consequat.\n"
)
INERT_COMMAND = "true"
SCRIPT_REF = re.compile(r"(\.ai/scripts/[A-Za-z0-9._-]+)")


def _covers(prefix: str, path: str) -> bool:
    # Sans tenir compte de la casse : sur un disque insensible à la casse
    # (macOS par défaut), `.AI` désigne `.ai`. Comparer ainsi ne fait qu'ajouter
    # des refus au manifeste, jamais en retirer.
    prefix, path = prefix.casefold(), path.casefold()
    return path == prefix or path.startswith(prefix.rstrip("/") + "/")


def _non_canonical(path: str) -> bool:
    """`./x`, `x//y`, `x/` ou `x/.` désignent le même chemin que leur forme simple
    pour `Path.glob` et le retrait, mais échapperaient aux comparaisons textuelles."""
    return any(part in ("", ".") for part in path.split("/"))


def _glob_overlaps(pattern: str, path: str) -> bool:
    """Le motif sélectionne-t-il `path`, l'un de ses parents ou l'un de ses descendants ?

    `derived` est passé à `Path.glob`, qui compare segment par segment, puis le
    résultat est supprimé récursivement : un motif qui désigne un parent (`.a?`,
    `t*s`) effacerait le chemin. Les segments communs suffisent à le dire, casse
    ignorée comme dans `_covers`.
    """
    pattern_parts = pattern.casefold().strip("/").split("/")
    path_parts = path.casefold().strip("/").split("/")
    return all(fnmatch.fnmatchcase(part, glob)
               for glob, part in zip(pattern_parts, path_parts))


def validate(components: dict | None = None) -> list[str]:
    components = COMPONENTS if components is None else components
    errors: list[str] = []
    owned: list[tuple[str, str]] = []
    for name, spec in components.items():
        if not re.fullmatch(r"[a-z]+", name):
            errors.append(f"nom de composant invalide : {name!r}")
        if spec.get("kind") not in ("files", "hooks"):
            errors.append(f"{name} : kind inconnu {spec.get('kind')!r}")
        paths = spec.get("paths") or []
        if not paths:
            errors.append(f"{name} : aucun chemin")
        for path in paths:
            if (path.startswith("/") or ".." in Path(path).parts or path != path.strip()
                    or _non_canonical(path)):
                errors.append(f"{name} : chemin non relatif ou ambigu {path!r}")
            for forbidden in FORBIDDEN_PREFIXES:
                if _covers(forbidden, path) or _covers(path, forbidden):
                    errors.append(f"{name} : {path} recouvre le chemin protégé {forbidden}")
            for other_name, other in owned:
                if _covers(other, path) or _covers(path, other):
                    errors.append(f"{path} ({name}) recouvre {other} ({other_name})")
            owned.append((name, path))
    for name, spec in components.items():
        for pattern in spec.get("derived") or []:
            if pattern.startswith("/") or ".." in Path(pattern).parts:
                errors.append(f"{name} : cache dérivé non relatif {pattern!r}")
            elif _non_canonical(pattern) or pattern != pattern.strip():
                errors.append(f"{name} : cache dérivé non canonique {pattern!r}")
            if "**" in pattern:
                # Descente récursive : le recouvrement ne se juge plus par segment.
                errors.append(f"{name} : cache dérivé récursif refusé {pattern!r}")
            for forbidden in FORBIDDEN_PREFIXES:
                if (_covers(forbidden, pattern) or _covers(pattern, forbidden)
                        or fnmatch.fnmatch(forbidden, pattern)
                        or _glob_overlaps(pattern, forbidden)):
                    errors.append(f"{name} : cache dérivé {pattern} recouvre le chemin protégé {forbidden}")
            for other_name, other in owned:
                if (_covers(other, pattern) or _covers(pattern, other)
                        or fnmatch.fnmatch(other, pattern)
                        or _glob_overlaps(pattern, other)):
                    errors.append(f"cache dérivé {pattern} ({name}) recouvre {other} ({other_name})")
    return errors


def parse_spec(spec: str) -> list[str]:
    spec = spec.strip()
    if not spec:
        return []
    names = list(COMPONENTS) if spec == "all" else [p.strip() for p in spec.split(",") if p.strip()]
    unknown = [n for n in names if n not in COMPONENTS]
    if unknown:
        raise ValueError("composant inconnu : " + ", ".join(unknown)
                         + " (connus : " + ", ".join(COMPONENTS) + ", all)")
    seen: list[str] = []
    for name in names:
        if name not in seen:
            seen.append(name)
    return seen


def conditions(spec: str) -> list[str]:
    out: list[str] = []
    for name in parse_spec(spec):
        out += [f"minus-{name}", f"placebo-{name}"]
    return out


def split_condition(condition: str) -> tuple[str, str]:
    mode, _, name = condition.partition("-")
    if mode not in ("minus", "placebo") or name not in COMPONENTS:
        raise ValueError(f"condition d'ablation inconnue : {condition!r}")
    return mode, name


def mesh_present(condition: str) -> bool:
    """La mémoire du dépôt est-elle présente et lisible dans cette condition ?"""
    if condition == "with":
        return True
    if condition.startswith(("minus-", "placebo-")):
        return split_condition(condition)[1] != "mesh"
    return False


def filler_bytes(size: int) -> bytes:
    if size <= 0:
        return b""
    repeats = size // len(FILLER) + 1
    return (FILLER * repeats).encode("ascii")[:size]


def placebo_bytes(original: bytes, name: str) -> bytes:
    """Témoin de même taille.

    Un `SKILL.md` garde tout son en-tête, sauf la description, remplacée par du
    remplissage de même longueur : le nom, les restrictions d'invocation et les
    outils permis gouvernent la visibilité de la skill et ne doivent pas changer.
    """
    size = len(original)
    if name == "SKILL.md" and original.startswith(b"---\n"):
        end = original.find(b"\n---\n", 3)
        if end > 0:
            lines = original[4:end + 1].split(b"\n")[:-1]
            kept: list[bytes] = []
            described = 0
            in_description = False
            for line in lines:
                if line.startswith(b"description:"):
                    in_description = True
                    described += len(line) + 1
                    continue
                if in_description and (line.startswith((b" ", b"\t")) or not line.strip()):
                    described += len(line) + 1
                    continue
                in_description = False
                kept.append(line)
            head = b"---\n" + b"".join(line + b"\n" for line in kept)
            if described:
                room = described - len(b"description: ") - 1
                head += b"description: " + filler_bytes(max(room, 0)).replace(b"\n", b" ") + b"\n"
            head += b"---\n"
            if len(head) <= size:
                return head + filler_bytes(size - len(head))
    if name == "SKILL.md" and original.startswith(b"---"):
        # En-tête présent mais non préservable (fins de ligne Windows, en-tête
        # non fermé) : un témoin perdrait nom et restrictions d'invocation.
        raise ValueError("en-tête de SKILL.md non préservable, placebo refusé")
    return filler_bytes(size)


def _hook_files(workdir: Path, spec: dict):
    for rel in spec["paths"]:
        path = workdir / rel
        if path.is_symlink():
            # Modifier la cible toucherait des réglages hors copie ; l'ignorer
            # laisserait les hooks actifs sous une condition qui les dit retirés.
            raise ValueError(f"réglages de hooks en lien symbolique, refusés : {rel}")
        if path.is_file():
            yield rel, _inside(workdir, path)


def _inside(workdir: Path, path: Path) -> Path:
    """Refuse tout chemin dont la cible réelle sort de la copie de travail.

    La copie conserve les liens symboliques (`rsync -a`) : sans ce contrôle, un
    dossier parent lié vers l'extérieur ferait supprimer ou écraser des fichiers
    hors de la copie. Un lien final reste permis : il est retiré, jamais suivi.
    """
    root = workdir.resolve()
    parent = path.parent.resolve()
    if parent != root and root not in parent.parents:
        raise ValueError(f"chemin hors de la copie de travail : {path}")
    if path.is_symlink():
        return path
    target = path.resolve()
    if target != root and root not in target.parents:
        raise ValueError(f"chemin hors de la copie de travail : {path}")
    return path


def _remove_derived(workdir: Path, spec: dict) -> int:
    removed = 0
    for pattern in spec.get("derived") or []:
        for entry in sorted(workdir.glob(pattern)):
            _inside(workdir, entry)
            removed += 1
            if entry.is_dir() and not entry.is_symlink():
                shutil.rmtree(entry)
            else:
                entry.unlink()
    return removed


def _apply_files(workdir: Path, spec: dict, mode: str) -> dict:
    files = 0
    size = 0
    for rel in spec["paths"]:
        target = workdir / rel
        if not target.exists() and not target.is_symlink():
            continue
        _inside(workdir, target)
        entries = [target] if (target.is_file() or target.is_symlink()) else sorted(
            p for p in target.rglob("*") if p.is_file() or p.is_symlink())
        for entry in entries:
            _inside(workdir, entry)
            if mode == "placebo" and entry.is_symlink():
                # Un témoin à la place d'un lien perdrait la taille et, pour un
                # dossier lié, les chemins : la promesse du placebo serait fausse.
                raise ValueError(f"lien symbolique dans un composant, placebo refusé : {entry.relative_to(workdir)}")
            original = b"" if entry.is_symlink() else entry.read_bytes()
            files += 1
            size += len(original)
            if mode == "placebo":
                entry.write_bytes(placebo_bytes(original, entry.name))
        if mode == "minus":
            if target.is_dir() and not target.is_symlink():
                shutil.rmtree(target)
            else:
                target.unlink()
    return {"files": files, "bytes": size, "derived_removed": _remove_derived(workdir, spec)}


def _apply_hooks(workdir: Path, spec: dict, mode: str) -> dict:
    files = 0
    commands = 0
    for _, path in _hook_files(workdir, spec):
        data = json.loads(path.read_text(encoding="utf-8"))
        hooks = data.get("hooks")
        if not isinstance(hooks, dict):
            continue
        files += 1
        for groups in hooks.values():
            for group in groups or []:
                for hook in group.get("hooks", []) or []:
                    if hook.get("type") == "command":
                        commands += 1
                        if mode == "placebo":
                            hook["command"] = INERT_COMMAND
                            hook.pop("statusMessage", None)
        if mode == "minus":
            del data["hooks"]
            path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            continue
        # Placebo : même taille en octets, complétée par des blancs JSON (inertes,
        # valides après la valeur) ; repli compact si l'indentation dépasse.
        original_size = path.stat().st_size
        encoded = (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
        if len(encoded) > original_size:
            encoded = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        if len(encoded) < original_size:
            encoded += b" " * (original_size - len(encoded) - 1) + b"\n"
        if len(encoded) != original_size:
            # Plus long que l'original même compact : le témoin ne tiendrait pas
            # sa promesse de taille égale, la cellule ne serait pas comparable.
            raise ValueError(f"placebo des hooks plus long que l'original : {path.name} "
                             f"({len(encoded)} > {original_size} octets)")
        path.write_bytes(encoded)
    return {"files": files, "commands": commands}


def apply(workdir: Path, condition: str) -> dict:
    mode, name = split_condition(condition)
    spec = COMPONENTS[name]
    if spec["kind"] == "hooks":
        result = _apply_hooks(workdir, spec, mode)
    else:
        result = _apply_files(workdir, spec, mode)
    result.update({"condition": condition, "component": name, "mode": mode,
                   "manifest_version": MANIFEST_VERSION})
    return result


def strip_hooks(workdir: Path) -> dict:
    """Condition `without` : retire les déclarations de hooks, comme `minus-hooks`.

    La condition `without` supprime `.ai/` ; des hooks encore déclarés y
    appelleraient des scripts absents et la cellule mesurerait une panne.
    """
    result = _apply_hooks(workdir, COMPONENTS["hooks"], "minus")
    result.update({"condition": "without", "manifest_version": MANIFEST_VERSION})
    return result


def check_wiring(workdir: Path) -> list[str]:
    """Scripts appelés par un hook encore déclaré mais absents de la copie."""
    missing: list[str] = []
    for rel, path in _hook_files(workdir, COMPONENTS["hooks"]):
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as exc:
            missing.append(f"{rel}: illisible ({exc})")
            continue
        for groups in (data.get("hooks") or {}).values():
            for group in groups or []:
                for hook in group.get("hooks", []) or []:
                    for ref in SCRIPT_REF.findall(str(hook.get("command", ""))):
                        if not (workdir / ref).is_file():
                            missing.append(f"{rel}: {ref}")
    return missing


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    command, args = argv[0], argv[1:]
    try:
        if command == "validate" and not args:
            errors = validate()
            for error in errors:
                print(error, file=sys.stderr)
            if not errors:
                print(f"manifeste v{MANIFEST_VERSION} : " + ", ".join(COMPONENTS))
            return 1 if errors else 0
        if command == "conditions" and len(args) == 1:
            for condition in conditions(args[0]):
                print(condition)
            return 0
        if command == "apply" and len(args) == 2:
            print(json.dumps(apply(Path(args[0]), args[1]), ensure_ascii=False, sort_keys=True))
            return 0
        if command == "strip-hooks" and len(args) == 1:
            print(json.dumps(strip_hooks(Path(args[0])), ensure_ascii=False, sort_keys=True))
            return 0
        if command == "check-wiring" and len(args) == 1:
            missing = check_wiring(Path(args[0]))
            for item in missing:
                print(f"hook vers un script absent : {item}", file=sys.stderr)
            return 1 if missing else 0
        if command == "mesh-present" and len(args) == 1:
            return 0 if mesh_present(args[0]) else 1
    except ValueError as exc:
        print(f"ablation : {exc}", file=sys.stderr)
        return 2
    print(f"ablation : commande invalide {' '.join(argv)!r}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
