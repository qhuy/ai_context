#!/usr/bin/env python3
"""Evidence primitives for the maintainer-only agent benchmark.

Standard-library only.  This is benchmark-domain code, not a shared runtime
utility: it fingerprints copied inputs and creates/verifies immutable run bundles.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import os
import re
from pathlib import Path
import stat
import sys
from typing import Any, Iterable


SCHEMA_VERSION = 1
MANIFEST_NAME = "manifest.json"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def tree_sha256(root: Path) -> str:
    """Hash names, types, executable modes, symlink targets and file bytes."""
    root = root.resolve()
    digest = hashlib.sha256()
    entries = sorted(root.rglob("*"), key=lambda item: item.relative_to(root).as_posix())
    for path in entries:
        relative = path.relative_to(root).as_posix().encode("utf-8", "surrogateescape")
        mode = path.lstat().st_mode
        digest.update(len(relative).to_bytes(8, "big"))
        digest.update(relative)
        if stat.S_ISLNK(mode):
            target = os.readlink(path).encode("utf-8", "surrogateescape")
            digest.update(b"L")
            digest.update(len(target).to_bytes(8, "big"))
            digest.update(target)
        elif stat.S_ISDIR(mode):
            digest.update(b"D")
        elif stat.S_ISREG(mode):
            digest.update(b"F")
            digest.update(b"X" if mode & 0o111 else b"-")
            with path.open("rb") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(chunk)
        else:
            raise ValueError(f"unsupported filesystem entry: {path}")
    return digest.hexdigest()


def read_tsv(path: Path) -> list[dict[str, str]]:
    if not path.is_file():
        return []
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream, delimiter="\t"))


def input_errors(bundle: Path) -> list[str]:
    """Compare declared benchmark inputs with the bytes actually executed."""
    errors = []

    def check_file(relative, declared_hash, executable=None):
        path = bundle / relative
        if path.is_symlink() or not path.is_file() or bundle not in path.resolve().parents:
            errors.append(f"missing or unsafe input: {relative}")
            return
        if sha256_file(path) != declared_hash:
            errors.append(f"input hash mismatch: {relative}")
        if executable is not None and (executable not in {"0", "1"} or
                                      bool(path.stat().st_mode & 0o111) != (executable == "1")):
            errors.append(f"input executable mode mismatch: {relative}")

    for table in ("tasks.tsv", "support.tsv"):
        if not (bundle / table).is_file():
            errors.append(f"missing input declarations: {table}")
            continue
        records = read_tsv(bundle / table)
        if not records:
            errors.append(f"empty input declarations: {table}")
        seen = set()
        for row in records:
            name = row.get("task_id" if table == "tasks.tsv" else "path", "")
            if not name or name in {".", ".."} or "/" in name or "\\" in name or name in seen:
                errors.append(f"unsafe or duplicate input name in {table}: {name!r}")
                continue
            seen.add(name)
            if table == "support.tsv":
                check_file(f"inputs/support/{name}", row.get("sha256"), row.get("executable"))
                continue
            for filename, field in (("task.md", "prompt"), ("check.sh", "check"),
                                    ("prepare.sh", "prepare"), ("task.class", "class")):
                relative = f"inputs/tasks/{name}/{filename}"
                declared = row.get(field + "_sha256")
                # Older v1 bundles did not fingerprint task.class. New ones
                # distinguish an absent optional file from an undeclared one.
                if filename == "task.class" and "class_sha256" not in row:
                    continue
                if filename in {"prepare.sh", "task.class"} and not declared:
                    if (bundle / relative).exists():
                        errors.append(f"undeclared optional input: {relative}")
                    continue
                check_file(relative, declared, row.get(field + "_executable"))
    return errors


def command_inputs(args: argparse.Namespace) -> int:
    errors = input_errors(Path(args.bundle).resolve())
    for error in errors:
        print(f"INPUT ERROR: {error}", file=sys.stderr)
    return 1 if errors else 0


def iter_bundle_files(bundle: Path) -> Iterable[Path]:
    for path in sorted(bundle.rglob("*"), key=lambda item: item.relative_to(bundle).as_posix()):
        if path.name == MANIFEST_NAME and path.parent == bundle:
            continue
        if path.is_symlink():
            raise ValueError(f"symlink forbidden in evidence bundle: {path}")
        if path.is_file():
            yield path


def write_json_exclusive(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    payload = json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
    try:
        descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o644)
    except FileExistsError as error:
        raise ValueError(f"refusing to overwrite existing evidence file: {path}") from error
    with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
        stream.write(payload)


def command_hash(args: argparse.Namespace) -> int:
    path = Path(args.path)
    print(sha256_file(path) if path.is_file() else tree_sha256(path))
    return 0


def load_runner_config(path: Path) -> dict[str, Any]:
    """Read declared, non-secret invocation settings, never AGENT_CMD or the env."""
    value = json.loads(path.read_text(encoding="utf-8"))
    required = {"schema_version", "runtime", "arguments", "reasoning_effort", "permissions",
                "tools", "network", "memory", "budgets"}
    if not isinstance(value, dict) or set(value) != required or value.get("schema_version") != 1:
        raise ValueError("runner config: exact schema v1 fields required (see pilot-runner.example.json)")
    for key in ("runtime", "reasoning_effort", "permissions", "network", "memory"):
        if not isinstance(value[key], str) or not value[key].strip():
            raise ValueError("runner config: nonempty string required for " + key)
    for key in ("arguments", "tools"):
        if not isinstance(value[key], list) or not value[key] or not all(isinstance(item, str) for item in value[key]):
            raise ValueError("runner config: nonempty string list required for " + key)
    for argument in value["arguments"]:
        if re.search(r"(?i)(api[-_]?key|password|credential|access[-_]?token|authorization|bearer|secret)", argument) or re.search(r"(?:sk-|ghp_|github_pat_)[A-Za-z0-9_]{8,}", argument):
            raise ValueError("runner config must not contain credential arguments")
    # Every string is archived, not only CLI arguments. Catch common accidental
    # credential forms in descriptive fields too; this is not exhaustive DLP.
    strings = []
    pending = [value]
    while pending:
        item = pending.pop()
        if isinstance(item, str):
            strings.append(item)
        elif isinstance(item, dict):
            pending.extend(item.values())
        elif isinstance(item, list):
            pending.extend(item)
    credential_form = re.compile(
        r"(?i)(?:https?://[^/\s]*@|\bBearer\s+\S+|"
        r"(?:api[-_]?key|password|access[-_]?token|authorization|secret)\s*[=:]\s*\S+|"
        r"(?:sk-|ghp_|github_pat_)[A-Za-z0-9_]{8,})"
    )
    if any(credential_form.search(text) for text in strings):
        raise ValueError("runner config must not contain credentials in any field")
    allowed_budgets = {"max_calls", "max_seconds", "max_input_tokens", "max_output_tokens"}
    budgets = value["budgets"]
    if not isinstance(budgets, dict) or set(budgets) != allowed_budgets:
        raise ValueError("runner config: all budget keys required (null when unknown)")
    if any(amount is not None and (type(amount) is not int or amount < 1) for amount in budgets.values()):
        raise ValueError("runner config budgets must be positive integers or null")
    return value


def command_metadata(args: argparse.Namespace) -> int:
    warnings = []
    if not args.model:
        warnings.append("BENCH_MODEL absent: legacy run, model unreported")
    if not args.runtime_version:
        warnings.append("BENCH_RUNTIME_VERSION absent: legacy run, runtime unreported")
    runner_config = None
    runner_config_hash = None
    runner_config_path = os.environ.get("BENCH_RUNNER_CONFIG")
    if runner_config_path:
        runner_config = load_runner_config(Path(runner_config_path))
        runner_config_hash = sha256_file(Path(runner_config_path))
    else:
        warnings.append("BENCH_RUNNER_CONFIG absent: invocation flags, permissions and budgets unreported")
    require_reproducible = os.environ.get("BENCH_REQUIRE_REPRODUCIBLE") == "1"
    reproducible = bool(runner_config and args.model and args.runtime_version)
    if require_reproducible and not reproducible:
        raise ValueError("reproducible mode requires BENCH_MODEL, BENCH_RUNTIME_VERSION and BENCH_RUNNER_CONFIG")
    if require_reproducible and ("TO_SET" in json.dumps(runner_config) or runner_config["budgets"]["max_seconds"] not in (None, args.timeout_seconds)):
        raise ValueError("complete the runner configuration and align its max_seconds with the actual timeout")
    value = {
        "schema_version": SCHEMA_VERSION,
        "reproducibility": "declared-complete" if reproducible else "legacy-incomplete",
        "runner_config": runner_config,
        "runner_config_sha256": runner_config_hash,
        "stamp": args.stamp,
        "experiment_kind": args.experiment_kind,
        "agent_label": args.agent_label,
        "model": args.model or None,
        "runtime_version": args.runtime_version or None,
        "parameters": {
            "n": args.n,
            "seed": args.seed,
            "timeout_seconds": args.timeout_seconds,
        },
        "runner_sha256": sha256_file(Path(args.runner)),
        "warnings": warnings,
    }
    write_json_exclusive(Path(args.output), value)
    if runner_config is not None:
        write_json_exclusive(Path(args.output).parent / "runner-config.json", runner_config)
    return 0


def command_manifest(args: argparse.Namespace) -> int:
    bundle = Path(args.bundle).resolve()
    if args.status == "complete":
        errors = input_errors(bundle)
        if errors:
            raise ValueError("inconsistent benchmark inputs: " + "; ".join(errors))
    metadata_path = bundle / "run-metadata.json"
    if not metadata_path.is_file():
        raise ValueError(f"missing run metadata: {metadata_path}")
    with metadata_path.open(encoding="utf-8") as stream:
        run_metadata = json.load(stream)
    inventory = []
    for path in iter_bundle_files(bundle):
        inventory.append(
            {
                "path": path.relative_to(bundle).as_posix(),
                "size": path.stat().st_size,
                "sha256": sha256_file(path),
                "executable": bool(path.stat().st_mode & 0o111),
            }
        )
    manifest = {
        "schema_version": SCHEMA_VERSION,
        "kind": "ai-context-agent-benchmark-evidence",
        "status": args.status,
        "exit_code": args.exit_code,
        "generated_at_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "run": run_metadata,
        "sources": read_tsv(bundle / "sources.tsv"),
        "tasks": read_tsv(bundle / "tasks.tsv"),
        "support": read_tsv(bundle / "support.tsv"),
        "matrix": read_tsv(bundle / "matrix.tsv"),
        "integrity": {"algorithm": "sha256", "files": inventory},
    }
    write_json_exclusive(bundle / MANIFEST_NAME, manifest)
    return 0


def command_verify(args: argparse.Namespace) -> int:
    requested = Path(args.path).resolve()
    manifest_path = requested if requested.is_file() else requested / MANIFEST_NAME
    bundle = manifest_path.parent
    try:
        with manifest_path.open(encoding="utf-8") as stream:
            manifest = json.load(stream)
        if manifest.get("schema_version") != SCHEMA_VERSION:
            raise ValueError(f"unsupported schema_version: {manifest.get('schema_version')!r}")
        if manifest.get("integrity", {}).get("algorithm") != "sha256":
            raise ValueError("unsupported or missing integrity algorithm")
        records = manifest.get("integrity", {}).get("files")
        if not isinstance(records, list):
            raise ValueError("integrity.files must be a list")
        expected: set[str] = set()
        errors: list[str] = []
        for record in records:
            relative = record.get("path", "")
            if not relative or relative.startswith("/") or ".." in Path(relative).parts:
                errors.append(f"unsafe manifest path: {relative!r}")
                continue
            if relative in expected:
                errors.append(f"duplicate manifest path: {relative}")
                continue
            expected.add(relative)
            path = bundle / relative
            try:
                resolved = path.resolve(strict=True)
            except FileNotFoundError:
                errors.append(f"missing file: {relative}")
                continue
            if bundle not in resolved.parents or path.is_symlink():
                errors.append(f"unsafe file path: {relative}")
                continue
            current = path.parent
            unsafe_parent = False
            while current != bundle:
                if current.is_symlink():
                    unsafe_parent = True
                    break
                current = current.parent
            if unsafe_parent:
                errors.append(f"unsafe file path through symlink: {relative}")
                continue
            if not path.is_file():
                errors.append(f"missing file: {relative}")
                continue
            actual_size = path.stat().st_size
            actual_hash = sha256_file(path)
            if actual_size != record.get("size") or actual_hash != record.get("sha256"):
                errors.append(f"tampered file: {relative}")
            if "executable" in record and bool(path.stat().st_mode & 0o111) != record["executable"]:
                errors.append(f"tampered executable mode: {relative}")
        actual = {path.relative_to(bundle).as_posix() for path in iter_bundle_files(bundle)}
        for relative in sorted(actual - expected):
            errors.append(f"unexpected file: {relative}")
        required = {"run-metadata.json", "matrix.tsv", "results.tsv", "results.jsonl"}
        for relative in sorted(required - expected):
            errors.append(f"required evidence absent from manifest: {relative}")
        errors.extend(input_errors(bundle))
        for key, filename in (("tasks", "tasks.tsv"), ("support", "support.tsv")):
            if manifest.get(key) != read_tsv(bundle / filename):
                errors.append(f"manifest declarations differ from {filename}")
        matrix = manifest.get("matrix")
        if not isinstance(matrix, list):
            errors.append("matrix must be a list")
        else:
            matrix_cells: set[str] = set()
            for cell in matrix:
                cell_slug = cell.get("cell_slug", "")
                if not cell_slug or "/" in cell_slug or cell_slug in {".", ".."}:
                    errors.append(f"unsafe matrix cell_slug: {cell_slug!r}")
                    continue
                matrix_cells.add(cell_slug)
            started_cells = {
                path.parts[1]
                for path in (Path(relative) for relative in expected)
                if len(path.parts) >= 3 and path.parts[0] == "cells"
            }
            for cell_slug in sorted(started_cells - matrix_cells):
                errors.append(f"cell evidence absent from matrix: {cell_slug}")
            if manifest.get("status") == "complete":
                for cell_slug in sorted(matrix_cells - started_cells):
                    errors.append(f"complete run missing cell: {cell_slug}")
            for cell_slug in sorted(started_cells):
                for name in ("prompt.md", "agent.stdout.log", "agent.stderr.log", "check.log", "prepare.log"):
                    relative = f"cells/{cell_slug}/{name}"
                    if relative not in expected:
                        errors.append(f"missing cell evidence: {relative}")
        if errors:
            for error in errors:
                print(f"VERIFY ERROR: {error}", file=sys.stderr)
            return 1
        print(f"VERIFY OK: {manifest_path} ({len(expected)} files)")
        return 0
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"VERIFY ERROR: {error}", file=sys.stderr)
        return 1


def parser() -> argparse.ArgumentParser:
    root = argparse.ArgumentParser(description=__doc__)
    commands = root.add_subparsers(dest="command", required=True)
    hash_parser = commands.add_parser("hash", help="SHA-256 a file or deterministic directory tree")
    hash_parser.add_argument("path")
    hash_parser.set_defaults(function=command_hash)

    inputs = commands.add_parser("check-inputs", help="check declared task/support hashes before execution")
    inputs.add_argument("bundle")
    inputs.set_defaults(function=command_inputs)

    metadata = commands.add_parser("metadata", help="write immutable run metadata")
    metadata.add_argument("--output", required=True)
    metadata.add_argument("--stamp", required=True)
    metadata.add_argument("--experiment-kind", choices=("system", "equal-information"), required=True)
    metadata.add_argument("--agent-label", required=True)
    metadata.add_argument("--model", default="")
    metadata.add_argument("--runtime-version", default="")
    metadata.add_argument("--n", type=int, required=True)
    metadata.add_argument("--seed", required=True)
    metadata.add_argument("--timeout-seconds", type=int, required=True)
    metadata.add_argument("--runner", required=True)
    metadata.set_defaults(function=command_metadata)

    manifest = commands.add_parser("manifest", help="seal an evidence bundle")
    manifest.add_argument("--bundle", required=True)
    manifest.add_argument(
        "--status", choices=("complete", "partial", "invalid", "interrupted"), required=True
    )
    manifest.add_argument("--exit-code", type=int, required=True)
    manifest.set_defaults(function=command_manifest)

    verify = commands.add_parser("verify", help="verify every file in an evidence manifest")
    verify.add_argument("path")
    verify.set_defaults(function=command_verify)
    return root


def main() -> int:
    args = parser().parse_args()
    try:
        return args.function(args)
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"evidence.py: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
