"""The back as a process: start, stop on signal, restart (PRF-1, PRF-5, OBS-1, DAT-1, ASVS V14.3.3)."""

import json
import socket
import subprocess
import sys
from pathlib import Path

import httpx

from tests.conftest import API_ROOT, KeyServer, bearer, free_port, new_subject, start_back

MAX_READY_S = 3.0


def _lines_are_json(path: Path) -> list[dict[str, object]]:
    events = []
    for line in path.read_text().splitlines():
        events.append(json.loads(line))  # a line that is not JSON fails here
    return events


def test_start_stop_and_restart(fresh_database: str, key_server: KeyServer, tmp_path: Path) -> None:
    """Ready in less than 3 s, exit code 0 on SIGTERM, JSON only, no version exposed, data kept across a restart."""
    env = {"DATABASE_URL": fresh_database, "OIDC_ISSUER": key_server.issuer}
    token = key_server.provider.token(subject=new_subject(), issuer=key_server.issuer)
    first = start_back(env, tmp_path)
    try:
        assert first.ready_s < MAX_READY_S, f"ready after {first.ready_s:.2f} s"
        me = httpx.get(first.url + "/v1/me", headers=bearer(token))
        assert me.status_code == 200, me.text
        assert "server" not in me.headers and "x-powered-by" not in me.headers
    finally:
        assert first.stop() == 0
    events = _lines_are_json(first.stdout)
    assert [e["msg"] for e in events if e["msg"] in ("api listening", "api stopped")] == [
        "api listening",
        "api stopped",
    ]
    assert all(json.loads(line) for line in first.stderr.read_text().splitlines())
    assert token not in first.stdout.read_text()
    second = start_back(env, tmp_path)  # PRF-5: nothing indispensable lived in the first process
    try:
        again = httpx.get(second.url + "/v1/me", headers=bearer(token))
        assert again.json()["id"] == me.json()["id"]
    finally:
        assert second.stop() == 0


def test_a_failed_start_is_one_json_event(tmp_path: Path, database_url: str) -> None:
    """A configuration or a port that cannot be used: exit code 1, JSON lines only, never the password."""
    bad = start_back(
        {"DATABASE_URL": "postgres://app:s3cret-pw@db/app?pool_max_conns=2", "OIDC_ISSUER": "nope"},
        tmp_path,
        wait=False,
    )
    assert bad.process.wait(10) == 1
    (event,) = _lines_are_json(bad.stdout)
    assert (
        event["msg"] == "api stopped" and "OIDC_ISSUER" in str(event["error"]) and "DATABASE_URL" in str(event["error"])
    )
    assert "s3cret-pw" not in bad.stdout.read_text() + bad.stderr.read_text()
    with socket.socket() as taken:
        taken.bind(("127.0.0.1", 0))
        taken.listen()
        port = str(taken.getsockname()[1])
        busy = start_back(
            {"DATABASE_URL": database_url, "OIDC_ISSUER": "https://idp.test", "PORT": port}, tmp_path, wait=False
        )
        assert busy.process.wait(10) == 1
    assert [e["msg"] for e in _lines_are_json(busy.stdout)] == ["api stopped"]
    assert busy.stderr.read_text() == ""


def test_migrate_is_a_separate_step(fresh_database: str, tmp_path: Path) -> None:
    """DAT-1: ``migrate`` needs DATABASE_URL only, does nothing on a migrated base, and fails in JSON."""
    env = {"PATH": "", "PYTHONPATH": str(API_ROOT / "src"), "PYTHONDONTWRITEBYTECODE": "1"}
    done = subprocess.run(
        [sys.executable, "-m", "app", "migrate"],
        cwd=API_ROOT,
        env={**env, "DATABASE_URL": fresh_database},
        capture_output=True,
        check=False,
        timeout=60,
    )
    assert done.returncode == 0, done.stdout + done.stderr
    (event,) = [json.loads(line) for line in done.stdout.decode().splitlines()]
    assert event["msg"] == "migrations applied" and event["count"] == 0
    port = free_port()
    down = subprocess.run(
        [sys.executable, "-m", "app", "migrate"],
        cwd=API_ROOT,
        env={**env, "DATABASE_URL": f"postgres://app:s3cret-pw@127.0.0.1:{port}/app"},
        capture_output=True,
        check=False,
        timeout=60,
    )
    assert down.returncode == 1
    assert [json.loads(line)["msg"] for line in down.stdout.decode().splitlines()] == ["migrations failed"]
    assert down.stderr == b"" and b"s3cret-pw" not in down.stdout
    unknown = subprocess.run(
        [sys.executable, "-m", "app", "seed"], cwd=API_ROOT, env=env, capture_output=True, check=False, timeout=60
    )
    assert unknown.returncode == 2 and json.loads(unknown.stdout)["msg"] == "api stopped"
