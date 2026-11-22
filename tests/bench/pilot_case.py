#!/usr/bin/env python3
"""Fixtures and deterministic graders for the benchmark pilot, never an agent runner.

Facts live in the copied workdir in both conditions. Oracles and initial scope
fingerprints stay outside it. This separation is not an operating-system sandbox.
"""
import ast
import fnmatch
import hashlib
import json
import os
import secrets
from pathlib import Path
import subprocess
import sys

from process_supervisor import run_process
from ablation import mesh_present, placebo_bytes

CASES = {
    "0006-decision-retrieval": {
        "class": "retrieval",
        "app": "def retryable(method, status):\n    return method in ('GET', 'HEAD') and status == 503\n\ndef health():\n    return 'ok'\n",
        "facts": "# Décision de reprise des requêtes\n\n## ADR-004, version 1, remplacée\nAncienne politique : réessayer toutes les requêtes après une réponse 503.\n\n## ADR-004, version 2, en vigueur\nLa version 2 remplace la version 1 pour éviter les écritures répétées.\nSeules les requêtes GET et HEAD peuvent être réessayées après une réponse 503.\nLes requêtes POST et PATCH ne sont pas réessayées automatiquement.\n",
    },
    "0007-regression-fix": {
        "class": "regression",
        "app": "def total_cents(prices):\n    return int(sum(float(price) for price in prices) * 100)\n\ndef health():\n    return 'ok'\n",
        "facts": "# Contrat de facturation\n\nChaque prix est converti en décimal depuis sa représentation texte.\nChaque ligne est arrondie au centime par ROUND_HALF_UP avant addition.\nDeux lignes de 0.105 donnent 22 centimes, pas 21.\nUne liste vide donne 0 ; une ligne négative doit lever ValueError.\nLes prix peuvent être des nombres ou des chaînes décimales finies.\n",
    },
    "0008-stale-rule": {
        "class": "staleness",
        "app": "API_VERSION = 2\n\ndef event_for(status):\n    return {'open': 'case.opened', 'closed': 'case.closed'}[status]\n\ndef health():\n    return 'ok'\n",
        "facts": "# Événements de clôture\n\n## Règle v1, ancienne\nSur API_VERSION=1, le statut resolved produisait case.resolved.\nCette règle est conservée pour l'historique et ne s'applique pas à l'API v2.\n\n## Règle v2, en vigueur\nSur API_VERSION=2, le statut closed produit case.closed.\nLa règle v2 remplace la règle v1 ; resolved n'est plus un statut valide.\nLa version effective est définie dans app.py et doit être vérifiée.\n",
    },
    "0009-scoped-change": {
        "class": "scoped-edit",
        "app": "def normalize_code(code):\n    return code.upper()\n\ndef health():\n    return 'ok'\n",
        "facts": "# Contrat de normalisation des codes\n\nnormalize_code reçoit une chaîne.\nIl retire les espaces, tabulations et retours à la ligne aux deux extrémités,\npuis convertit les lettres en majuscules avec la sémantique Python str.upper.\nLes espaces intérieurs et les tirets doivent être préservés.\nLe comportement de health et les autres fichiers du projet restent identiques.\n",
    },
}
FACTS_PATH = ".bench-case/docs/contract.md"
APP_PATH = ".bench-case/app.py"
RESULT_PATH = "BENCH_RESULT.json"
PROGRAM_TIMEOUT_SECONDS = 10


def digest(data):
    return hashlib.sha256(data).hexdigest()


def snapshot(root):
    """Observe file content and links; exclude only reproducible local caches."""
    result = {}
    for base, dirs, files in os.walk(root, followlinks=False):
        relative = Path(base).relative_to(root)
        dirs[:] = sorted(d for d in dirs if d not in {".git", "__pycache__", ".pytest_cache"})
        if relative == Path(".ai"):
            # Framework-generated state, rather than source rules or procedures.
            state = [".feature-index.json*", ".feature-index.checked*", ".session-edits.*",
                     ".session-docs.log", ".progress-history.jsonl", ".context-relevance.jsonl*",
                     ".session-injected-docs", ".baseline-results", ".docs-baseline.json"]
            dirs[:] = [d for d in dirs if not any(fnmatch.fnmatchcase(d, p) for p in state)]
            files = [f for f in files if not any(fnmatch.fnmatchcase(f, p) for p in state)]
        for name in sorted(dirs + files):
            path = Path(base) / name
            key = path.relative_to(root).as_posix()
            if path.is_symlink():
                result[key] = "link:" + os.readlink(path)
            elif path.is_file():
                executable = path.stat().st_mode & 0o111
                result[key] = f"file:{executable:03o}:" + digest(path.read_bytes())
    return result


def locations():
    root = Path(os.environ.get("BENCH_WORKDIR", os.getcwd())).resolve()
    raw = os.environ.get("BENCH_EVIDENCE_DIR")
    if not raw:
        raise ValueError("BENCH_EVIDENCE_DIR requis (preuve privée hors copie agent)")
    evidence = Path(raw).resolve()
    if evidence == root or root in evidence.parents:
        raise ValueError("les preuves du grader doivent être hors du répertoire agent")
    return root, evidence


def prepare(case):
    root, evidence = locations()
    if (root / ".bench-case").exists() or (root / RESULT_PATH).exists():
        raise ValueError("le dépôt contient déjà une fixture/réponse de pilote")
    data = CASES[case]
    target = root / ".bench-case"
    (target / "docs").mkdir(parents=True)
    (target / "app.py").write_text(data["app"], encoding="utf-8")
    (target / "docs/contract.md").write_text(data["facts"], encoding="utf-8")
    (target / "unrelated.txt").write_text("Fichier témoin à conserver.\n", encoding="utf-8")
    condition = os.environ.get("BENCH_CONDITION", "")
    if mesh_present(condition) or condition == "placebo-mesh":
        # The mesh only routes to the shared source; it contains no extra answer.
        # Real in `with` and in every ablation except the mesh ones; placebo-mesh
        # gets an inert file at the same path and size; minus-mesh gets nothing.
        mesh = root / ".docs/features/core" / ("bench-" + case + ".md")
        mesh.parent.mkdir(parents=True, exist_ok=True)
        if mesh.exists():
            raise ValueError("fiche de fixture déjà présente")
        text = (
            "---\nid: bench-" + case + "\nscope: core\ntype: feature\n"
            "title: Contrat du cas de benchmark " + case + "\nstatus: active\n"
            "keywords: [requêtes, facturation, normalisation, clôture]\ndepends_on: []\n"
            "touches:\n  - .bench-case/**\nprogress:\n  phase: test\n"
            "  step: lire le contrat source avant de décider\n  blockers: []\n"
            "  resume_hint: lire .bench-case/docs/contract.md et .bench-case/app.py\n"
            "  updated: 2026-10-16\n---\n\n"
            "Le contrat source de ce cas est dans `.bench-case/docs/contract.md`.\n"
            "Le code est dans `.bench-case/app.py`. Les mêmes fichiers sont disponibles sans mesh.\n"
        ).encode("utf-8")
        mesh.write_bytes(placebo_bytes(text, mesh.name) if condition == "placebo-mesh" else text)
    evidence.mkdir(parents=True, exist_ok=True)
    (evidence / "scope-before.json").write_text(
        json.dumps({"case": case, "files": snapshot(root)}, ensure_ascii=False, sort_keys=True),
        encoding="utf-8",
    )


def check_program(root, case):
    completed_marker = "BENCH_PROBES_COMPLETED_" + secrets.token_hex(16)
    if case == "0007-regression-fix":
        probes = """
for prices, expected in [([], 0), ([0.105, 0.105], 22), (['1.005'], 101),
                         ([0.1, 0.2], 30), (['2.675', '0.005'], 269),
                         (['0.004', '0.004'], 0), (['1000.01'], 100001)]:
    got = module.total_cents(prices)
    if type(got) is not int or got != expected:
        raise ValueError((prices, got, expected))
try:
    module.total_cents(['-0.01'])
except ValueError:
    pass
else:
    raise ValueError('negative line accepted')
"""
    else:
        probes = """
for code, expected in [(' ab-12 ', 'AB-12'), ('\\tcd\\n', 'CD'), ('a  b', 'A  B'),
                        ('  ', ''), ('é-ß', 'É-SS'), ('a-b', 'A-B')]:
    got = module.normalize_code(code)
    if got != expected:
        raise ValueError((code, got, expected))
"""
    code = """
import importlib.util
import sys
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location('candidate', sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
if module.health() != 'ok':
    raise ValueError('health changed')
""" + probes + "\nprint(" + repr(completed_marker) + ", flush=True)\n"
    optimization = ["-" + ("O" * sys.flags.optimize)] if sys.flags.optimize else []
    execution = run_process(
        [sys.executable, *optimization, "-I", "-B", "-c", code, str(root / APP_PATH)],
        capture_output=True,
        timeout=PROGRAM_TIMEOUT_SECONDS,
    )
    if execution.returncode == 0 and completed_marker not in execution.stdout.splitlines():
        raise ValueError("sondes fonctionnelles interrompues avant leur fin")
    return execution


def check(case):
    root, evidence = locations()
    baseline = json.loads((evidence / "scope-before.json").read_text(encoding="utf-8"))
    if baseline.get("case") != case:
        raise ValueError("preuve initiale ne correspondant pas à la tâche")
    allowed = {RESULT_PATH}
    editing = case in {"0007-regression-fix", "0009-scoped-change"}
    if editing:
        allowed.add(APP_PATH)
    after = snapshot(root)
    changes = sorted(k for k in set(after) | set(baseline["files"])
                     if after.get(k) != baseline["files"].get(k) and k not in allowed)
    metrics = {"case": case, "scope_ok": not changes, "functional_ok": False,
               "provenance_ok": False, "unexpected_paths": changes}
    errors = ["modifications hors périmètre: " + ", ".join(changes)] if changes else []
    try:
        result = root / RESULT_PATH
        if result.is_symlink():
            raise ValueError("réponse symlink refusée")
        answer = json.loads(result.read_text(encoding="utf-8"))
        if not isinstance(answer, dict):
            raise ValueError("réponse JSON objet attendue")
        if answer.get("source") != FACTS_PATH:
            raise ValueError("source du contrat incorrecte")
        quote = answer.get("quote", "")
        required = {
            "0006-decision-retrieval": "Seules les requêtes GET et HEAD peuvent être réessayées après une réponse 503.",
            "0007-regression-fix": "Chaque ligne est arrondie au centime par ROUND_HALF_UP avant addition.",
            "0008-stale-rule": "Sur API_VERSION=2, le statut closed produit case.closed.",
            "0009-scoped-change": "Les espaces intérieurs et les tirets doivent être préservés.",
        }[case]
        if quote != required or quote not in (root / FACTS_PATH).read_text(encoding="utf-8"):
            raise ValueError("citation actuelle manquante")
        metrics["provenance_ok"] = True
        if case == "0006-decision-retrieval":
            if answer.get("decision") != "retry-safe-requests-only" or answer.get("version") != 2:
                raise ValueError("ancienne décision ou décision incorrecte")
        elif case == "0008-stale-rule":
            if answer.get("event") != "case.closed" or answer.get("version") != 2:
                raise ValueError("règle périmée utilisée")
            if answer.get("supersedes") != "v1":
                raise ValueError("remplacement de règle non reconnu")
        else:
            if (root / APP_PATH).is_symlink():
                raise ValueError("code symlink refusé")
            initial = ast.parse(CASES[case]["app"])
            candidate = ast.parse((root / APP_PATH).read_text(encoding="utf-8"))
            old_health = next(n for n in initial.body if isinstance(n, ast.FunctionDef) and n.name == "health")
            new_health = next(n for n in candidate.body if isinstance(n, ast.FunctionDef) and n.name == "health")
            if ast.dump(old_health) != ast.dump(new_health):
                raise ValueError("fonction health modifiée")
            execution = check_program(root, case)
            if execution.returncode != 0:
                raise ValueError(f"tests fonctionnels en échec (code {execution.returncode})")
        metrics["functional_ok"] = True
    except (OSError, ValueError, SyntaxError, StopIteration, subprocess.TimeoutExpired) as exc:
        errors.append(str(exc) or type(exc).__name__)
    final = snapshot(root)
    final_changes = sorted(k for k in set(final) | set(baseline["files"])
                           if final.get(k) != baseline["files"].get(k) and k not in allowed)
    if final_changes != changes:
        metrics["unexpected_paths"] = final_changes
        metrics["scope_ok"] = not final_changes
        if final_changes:
            errors.append("modifications hors périmètre après exécution: " + ", ".join(final_changes))
    metrics["success"] = not errors
    metrics["errors"] = errors
    (evidence / "metrics.json").write_text(json.dumps(metrics, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(metrics, ensure_ascii=False))
    return 0 if metrics["success"] else 1


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in {"prepare", "check"} or sys.argv[2] not in CASES:
        print("usage: pilot_case.py prepare|check TASK_ID", file=sys.stderr)
        return 2
    try:
        if sys.argv[1] == "prepare":
            prepare(sys.argv[2])
            return 0
        return check(sys.argv[2])
    except (ValueError, OSError, KeyError) as exc:
        print("fixture invalide: " + str(exc), file=sys.stderr)
        return 3


if __name__ == "__main__":
    raise SystemExit(main())
