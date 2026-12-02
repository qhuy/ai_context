"""The production image (EXP-1, SEC-7, PRF-3), run by ``make build`` with API_IMAGE=<image>.

Every container started here is started with --rm and stopped with docker stop:
nothing is left behind, nothing else is touched.
"""

import json
import os
import secrets
import statistics
import subprocess
import time
from dataclasses import dataclass
from pathlib import Path

import httpx
import pytest

from tests.integration.test_conformance import REFERENCE, against, enforced

pytestmark = pytest.mark.skipif(not os.environ.get("API_IMAGE"), reason="run by make build (API_IMAGE=<image>)")

# Size of the file system of the image, read from inside by its own interpreter.
_WALK = """
import os
total = 0
for root, dirs, files in os.walk('/'):
    if root.startswith(('/proc', '/sys', '/dev')):
        dirs[:] = []
        continue
    for name in files:
        path = os.path.join(root, name)
        if os.path.isfile(path) and not os.path.islink(path):
            total += os.lstat(path).st_size
print(total)
"""
# Shells and package managers, searched for from inside the image (V14.2.2).
_TOOLS = """
import importlib.util, os
names = {'sh', 'bash', 'dash', 'ash', 'zsh', 'busybox', 'apt', 'apt-get', 'dpkg', 'apk', 'microdnf', 'yum', 'dnf'}
found = []
for root in ('/bin', '/sbin', '/usr/bin', '/usr/sbin', '/usr/local/bin', '/usr/local/sbin', '/app/.venv/bin'):
    if os.path.isdir(root):
        found += [os.path.join(root, n) for n in os.listdir(root) if n in names or n.startswith('pip')]
found += ['module ' + m for m in ('pip', 'ensurepip') if importlib.util.find_spec(m)]
print(' '.join(sorted(found)))
"""
_UNITS = {"B": 1, "KiB": 1024, "MiB": 1024**2, "GiB": 1024**3, "kB": 1000, "MB": 1000**2, "GB": 1000**3}


def docker(*args: str, timeout: float = 600) -> str:
    done = subprocess.run(["docker", *args], capture_output=True, text=True, check=False, timeout=timeout)  # noqa: S603, S607 — the docker client, fixed arguments
    assert done.returncode == 0, f"docker {' '.join(args)}: {done.stderr}"
    return done.stdout.strip()


def memory_of(usage: str) -> int:
    """Bytes of the first value of a ``docker stats`` MemUsage reading ("51.86MiB / 7.6GiB")."""
    amount = usage.split("/", maxsplit=1)[0].strip()
    number = "".join(c for c in amount if c.isdigit() or c == ".")
    return int(float(number) * _UNITS[amount[len(number) :]])


@dataclass
class Measure:
    """What one run of the image showed."""

    image_bytes: int
    idle_memory_bytes: int
    exit_code: int
    events: list[dict[str, object]]


def run_image(image: str) -> Measure:
    """Start ``image`` read-only, without capability, database down: healthy, not ready, then stopped."""
    size = int(docker("run", "--rm", "--entrypoint", "/app/.venv/bin/python", image, "-c", _WALK))
    name = "api-image-test-" + secrets.token_hex(4)
    network = os.environ.get("API_IMAGE_NETWORK")
    where = ["--network", network] if network else ["-p", "127.0.0.1::8000"]
    docker(
        "run",
        "-d",
        "--rm",
        "--name",
        name,
        "--read-only",
        "--cap-drop=ALL",
        "--security-opt=no-new-privileges",
        *where,
        "-e",
        "DATABASE_URL=postgres://app:unused@127.0.0.1:1/app",
        "-e",
        "OIDC_ISSUER=https://idp.invalid/realms/app",
        "-e",
        "OIDC_AUDIENCE=app-api",
        "-e",
        "OIDC_CLIENT_ID=app",
        image,
    )
    waiter = subprocess.Popen(["docker", "wait", name], stdout=subprocess.PIPE, text=True)  # noqa: S603, S607 — the docker client
    try:
        url = (
            f"http://{name}:8000"
            if network
            else "http://127.0.0.1:" + docker("port", name, "8000").splitlines()[0].rsplit(":", 1)[1]
        )
        healthy = False
        for _ in range(300):
            try:
                healthy = httpx.get(url + "/healthz", timeout=1).status_code == 200
            except httpx.TransportError:
                healthy = False
            if healthy:
                break
            time.sleep(0.1)
        assert healthy, f"{image} does not start read-only and without capability:\n" + docker("logs", name)
        assert httpx.get(url + "/readyz", timeout=5).status_code == 503  # the database is down: not ready
        time.sleep(2)
        readings = []
        for _ in range(3):
            readings.append(memory_of(docker("stats", "--no-stream", "--format", "{{.MemUsage}}", name)))
            time.sleep(1)
        logs = docker("logs", name)
    finally:
        subprocess.run(["docker", "stop", "-t", "10", name], capture_output=True, check=False, timeout=60)  # noqa: S603, S607
    code = int((waiter.communicate(timeout=60)[0] or "-1").strip())
    events = [json.loads(line) for line in logs.splitlines() if line.strip()]
    return Measure(size, int(statistics.median(readings)), code, events)


def test_image_is_minimal_unprivileged_and_read_only() -> None:
    image = os.environ["API_IMAGE"]
    arch = docker("image", "inspect", "-f", "{{.Architecture}}", image)
    user = docker("image", "inspect", "-f", "{{.Config.User}}", image)
    assert user and user.split(":")[0] not in ("0", "root"), f"the image runs as {user!r}"
    tools = docker("run", "--rm", "--entrypoint", "/app/.venv/bin/python", image, "-c", _TOOLS)
    assert not tools, f"shell or package manager in the image: {tools}"
    measure = run_image(image)
    assert measure.exit_code == 0, "the container did not stop with code 0 on SIGTERM"
    assert any(e.get("msg") == "api listening" for e in measure.events), "no JSON start event"
    assert measure.image_bytes < REFERENCE["max_image_bytes"], f"image of {measure.image_bytes} bytes"
    lines = [f"arch={arch} image_bytes={measure.image_bytes} idle_memory_bytes={measure.idle_memory_bytes}"]
    reference = REFERENCE["arch"].get(arch, {})
    failures = [
        against("image size (bytes)", measure.image_bytes, reference.get("image_bytes", 0)),
        against(
            "idle memory of the container (bytes)", measure.idle_memory_bytes, reference.get("idle_memory_bytes", 0)
        ),
    ]
    # Idle memory and size only compare on one machine: the CI builds the image of
    # the base version there (PERF_BASELINE_IMAGE), and both run in turn.
    if base_image := os.environ.get("PERF_BASELINE_IMAGE"):
        base = run_image(base_image)
        lines.append(f"base_image_bytes={base.image_bytes} base_idle_memory_bytes={base.idle_memory_bytes}")
        failures += [
            against("image size against the base version (bytes)", measure.image_bytes, base.image_bytes),
            against(
                "idle memory of the container against the base version (bytes)",
                measure.idle_memory_bytes,
                base.idle_memory_bytes,
            ),
        ]
    if report := os.environ.get("PERF_REPORT"):
        Path(report).write_text(" ".join(lines) + "\n")
    problems = [f for f in failures if f]
    if problems and enforced():
        pytest.fail("; ".join(problems))
    for problem in problems:
        print(f"not enforced (PERF_ENFORCE=1 on the workstation that measured it, or CI): {problem}")  # noqa: T201 — the report of make build
