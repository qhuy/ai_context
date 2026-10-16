#!/usr/bin/env python3
"""Prepare the 48-cell pilot configuration without invoking an agent."""
import argparse
import hashlib
import json
from pathlib import Path
import shlex
import subprocess
import sys

from evidence import load_runner_config


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True, stderr=subprocess.DEVNULL).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", action="append", required=True, help="Exactly two distinct checkout roots (repeat option)")
    parser.add_argument("--model", required=True, help="Exact model identifier, never a credential")
    parser.add_argument("--runtime-version", required=True, help="Exact agent runtime/CLI version")
    parser.add_argument("--agent-label", required=True, help="Non-secret human-readable runner label")
    parser.add_argument("--runner-config", required=True, help="Non-secret JSON invocation/permissions/budgets configuration")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--timeout", type=int, default=300)
    args = parser.parse_args()
    config_path = Path(args.runner_config).resolve()
    try:
        runner_config = load_runner_config(config_path)
    except (OSError, ValueError):
        parser.error("configuration runner invalide (JSON non secret suivant pilot-runner.example.json requis)")
    if "TO_SET" in json.dumps(runner_config):
        parser.error("compléter les paramètres indicatifs du fichier runner avant de préparer le pilote")
    declared_timeout = runner_config["budgets"]["max_seconds"]
    if declared_timeout is not None and declared_timeout != args.timeout:
        parser.error("le délai du plan doit correspondre au budget déclaré dans runner-config")
    if len(args.repo) != 2 or args.timeout < 1:
        parser.error("deux dépôts distincts et un délai positif sont requis")
    paths = [Path(r).resolve() for r in args.repo]
    if len(set(paths)) != 2 or any(any(c.isspace() for c in str(p)) for p in paths):
        parser.error("les dépôts doivent être distincts et leurs chemins sans espaces (contrat BENCH_REPOS existant)")
    repos = []
    try:
        for path in paths:
            actual = Path(git(path, "rev-parse", "--show-toplevel")).resolve()
            if path != actual:
                parser.error("chaque chemin doit désigner la racine exacte du checkout")
            dirty = bool(git(path, "status", "--porcelain"))
            if dirty:
                parser.error("le pilote reproductible exige des checkouts propres ; conserver/commiter séparément les changements avant campagne")
            repos.append({"name": path.name, "path": str(path), "commit": git(path, "rev-parse", "HEAD"), "dirty": dirty})
    except (OSError, subprocess.CalledProcessError):
        parser.error("checkout Git ou commit illisible")
    root = Path(__file__).resolve().parent
    tasks = []
    for task in sorted((root / "pilot-tasks").iterdir()):
        if task.is_dir():
            tasks.append({"id": task.name, "sha256": {
                name: hashlib.sha256((task / name).read_bytes()).hexdigest()
                for name in ("task.md", "task.class", "prepare.sh", "check.sh")}})
    if len(tasks) != 4:
        parser.error("le pilote doit contenir exactement quatre scénarios figés")
    settings = {
        "BENCH_REPOS": " ".join(str(p) for p in paths), "BENCH_TASKS": str(root / "pilot-tasks"),
        "BENCH_N": "3", "BENCH_SEED": str(args.seed), "BENCH_TIMEOUT_SECONDS": str(args.timeout),
        "BENCH_MODEL": args.model, "BENCH_RUNTIME_VERSION": args.runtime_version,
        "BENCH_AGENT_LABEL": args.agent_label, "BENCH_EXPERIMENT_KIND": "equal-information",
        "BENCH_RUNNER_CONFIG": str(config_path), "BENCH_REQUIRE_REPRODUCIBLE": "1",
    }
    plan = {"schema_version": 1, "status": "planned-not-executed", "cells": 48,
            "repositories": repos, "tasks": tasks, "settings": settings,
            "runner_config": runner_config,
            "runner_config_sha256": hashlib.sha256(config_path.read_bytes()).hexdigest(),
            "shared_grader_sha256": hashlib.sha256((root / "pilot_case.py").read_bytes()).hexdigest(),
            "limitations": ["Fixtures portables : pas de preuve de validité externe sur les applications des dépôts.",
                            "L'indépendance des propriétaires des dépôts doit être vérifiée humainement.",
                            "Le modèle/version déclarés doivent correspondre à AGENT_CMD ; aucune CLI n'est lancée ici.",
                            "Aucune isolation OS, maîtrise du réseau ou réinitialisation de mémoire personnelle automatique."],
            "run_command": " ".join(k + "=" + shlex.quote(v) for k, v in settings.items()) +
                           " bash " + shlex.quote(str(root / "run-bench.sh"))}
    print(json.dumps(plan, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
