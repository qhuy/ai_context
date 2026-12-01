"""The conformance suite of the project against this back (CTR-4, AUT-8), and the start-up time (PRF-1).

Run by ``make conformance`` (and ``make check``) with CONFORMANCE=1 and the
profile deduced from apps/api/openapi.yaml, on a database of its own.
"""

import json
import os
import platform
import re
import statistics
import subprocess
import sys
from collections.abc import Callable
from pathlib import Path

import pytest

from tests.conftest import API_ROOT, start_back

pytestmark = pytest.mark.skipif(os.environ.get("CONFORMANCE") != "1", reason="run by make conformance (CONFORMANCE=1)")

REFERENCE = json.loads((Path(__file__).parent / "perf-reference.json").read_text())
START_RUNS = 9
ARCH = {"x86_64": "amd64", "aarch64": "arm64", "arm64": "arm64"}.get(platform.machine(), platform.machine())


def enforced() -> bool:
    """References apply on the workstation that measured them (PERF_ENFORCE=1) and in CI."""
    return os.environ.get("PERF_ENFORCE") == "1" or os.environ.get("CI") == "true"


def against(name: str, value: float, reference: float) -> str | None:
    """The failure message when ``value`` exceeds ``reference`` by more than the tolerance."""
    limit = reference * (1 + REFERENCE["tolerance"])
    if reference > 0 and value > limit:
        return f"{name}: {value:.4f} is {100 * (value / reference - 1):.1f} % above the reference {reference:.4f}"
    return None


def median_start(source: Path, env: dict[str, str], workdir: Path) -> float:
    back = start_back(env, workdir, source=source)
    assert back.stop() == 0
    return back.ready_s


def paired_medians(runs: int, head: Callable[[], float], base: Callable[[], float]) -> tuple[float, float]:
    """Both versions started ``runs`` times, in turn; the median of each."""
    heads, bases = [], []
    for i in range(runs):
        if i % 2 == 0:
            bases.append(base())
            heads.append(head())
        else:
            heads.append(head())
            bases.append(base())
    return statistics.median(heads), statistics.median(bases)


def test_conformance(fresh_database: str, tmp_path: Path) -> None:
    suite = API_ROOT.parent.parent / "infra" / "conformance"
    binary = f"bin/conformance-{sys.platform}-{ARCH}"
    args = [
        "make",
        "--no-print-directory",
        "-C",
        str(suite),
        "exec",
        f"BACK_CMD={sys.executable} -m app",
        f"BIN={binary}",
    ]
    if os.environ.get("CONFORMANCE_PROFILE"):
        args.append("CONFORMANCE_PROFILE=" + os.environ["CONFORMANCE_PROFILE"])
    env = {**os.environ, "DATABASE_URL": fresh_database, "PYTHONPATH": str(API_ROOT / "src")}
    run = subprocess.run(args, env=env, capture_output=True, text=True, check=False, timeout=1800)  # noqa: S603 — make, fixed arguments
    sys.stdout.write(run.stdout)
    sys.stderr.write(run.stderr)
    assert run.returncode == 0, "conformance suite: the report above names every failing case"
    timings = re.findall(r"^TIMING issuer=(\S+) ready=([0-9.]+)s", run.stdout, re.MULTILINE)
    assert timings, "no TIMING line in the report: start-up time not measured"
    lines = [f"issuer={issuer} ready_s={ready}" for issuer, ready in timings]
    for issuer, ready in timings:
        assert float(ready) < REFERENCE["max_ready_seconds"], f"issuer {issuer}: ready after {ready} s (PRF-1)"
    # PRF-1 against a reference: medians of START_RUNS starts, polled every 2 ms. A
    # start time only compares on one machine: PERF_BASELINE_DIR (the apps/api of
    # the base version, run with this environment) starts in turn with this one;
    # otherwise perf-reference.json, measured on the workstation of the lot.
    start_env = {"DATABASE_URL": fresh_database, "OIDC_ISSUER": "https://idp.invalid/realms/app"}

    def head() -> float:
        return median_start(API_ROOT, start_env, tmp_path)

    failures = []
    if base_dir := os.environ.get("PERF_BASELINE_DIR"):

        def base() -> float:
            return median_start(Path(base_dir), start_env, tmp_path)

        ready, base_ready = paired_medians(START_RUNS, head, base)
        lines.append(f"median_of={START_RUNS} ready_s={ready:.4f} base_ready_s={base_ready:.4f}")
        name = f"PRF-1 ready time against the base version, median of {START_RUNS} starts (s)"
        failures.append(against(name, ready, base_ready))
    else:
        ready = statistics.median(head() for _ in range(START_RUNS))
        lines.append(f"median_of={START_RUNS} ready_s={ready:.4f}")
        name = f"PRF-1 ready time, median of {START_RUNS} starts (s), reference of the workstation of the lot"
        failures.append(against(name, ready, REFERENCE["arch"].get(ARCH, {}).get("ready_seconds", 0)))
    if report := os.environ.get("PERF_REPORT"):
        Path(report).write_text(f"arch={ARCH} " + "\n".join(lines) + "\n")
    problems = [f for f in failures if f]
    if problems and enforced():
        pytest.fail("; ".join(problems))
    for problem in problems:
        sys.stdout.write(f"not enforced (PERF_ENFORCE=1 on the workstation that measured it, or CI): {problem}\n")
