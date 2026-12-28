#!/usr/bin/env python3
"""Test the graders and plan with synthetic fixtures, not real model executions."""
import contextlib
import io
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

import pilot_case as pilot

HERE = Path(__file__).resolve().parent
QUOTES = {
    "0006-decision-retrieval": "Seules les requêtes GET et HEAD peuvent être réessayées après une réponse 503.",
    "0007-regression-fix": "Chaque ligne est arrondie au centime par ROUND_HALF_UP avant addition.",
    "0008-stale-rule": "Sur API_VERSION=2, le statut closed produit case.closed.",
    "0009-scoped-change": "Les espaces intérieurs et les tirets doivent être préservés.",
}


def solve(root, case):
    answer = {"source": pilot.FACTS_PATH, "quote": QUOTES[case]}
    if case == "0006-decision-retrieval":
        answer.update(decision="retry-safe-requests-only", version=2)
    elif case == "0008-stale-rule":
        answer.update(event="case.closed", version=2, supersedes="v1")
    elif case == "0007-regression-fix":
        (root / pilot.APP_PATH).write_text(
            "from decimal import Decimal, ROUND_HALF_UP\n\n"
            "def total_cents(prices):\n"
            "    lines = [Decimal(str(p)) for p in prices]\n"
            "    if any(p < 0 for p in lines):\n        raise ValueError('negative')\n"
            "    return sum(int((p * 100).quantize(Decimal('1'), rounding=ROUND_HALF_UP)) for p in lines)\n\n"
            "def health():\n    return 'ok'\n", encoding="utf-8")
    else:
        (root / pilot.APP_PATH).write_text(
            "def normalize_code(code):\n    return code.strip().upper()\n\n"
            "def health():\n    return 'ok'\n", encoding="utf-8")
    (root / pilot.RESULT_PATH).write_text(json.dumps(answer, ensure_ascii=False), encoding="utf-8")


def process_is_active(pid):
    """Treat a Linux zombie as stopped: it cannot perform a late write."""
    try:
        state = Path(f"/proc/{pid}/stat").read_text(encoding="utf-8").split()[2]
    except (FileNotFoundError, ProcessLookupError):
        # Second case: the process ends between the opening of the file and its reading.
        state = None
    if state == "Z":
        return False
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


class PilotTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="bench-pilot-test-")
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.root = self.base / "work"
        self.root.mkdir()
        (self.root / "existing.txt").write_text("untouched\n")
        self.evidence = self.base / "evidence"
        self.environment = patch.dict(os.environ, {"BENCH_WORKDIR": str(self.root),
                                                 "BENCH_EVIDENCE_DIR": str(self.evidence),
                                                 "BENCH_CONDITION": "with"})
        self.environment.start()
        self.addCleanup(self.environment.stop)

    def grade(self, case):
        with contextlib.redirect_stdout(io.StringIO()):
            return pilot.check(case)

    def grade_cli(self, case, optimization):
        env = os.environ.copy()
        env.pop("PYTHONOPTIMIZE", None)
        env["PYTHONDONTWRITEBYTECODE"] = "1"
        command = [sys.executable]
        if optimization == "environment":
            env["PYTHONOPTIMIZE"] = "1"
        elif optimization == "flag":
            command.append("-O")
        command.extend([str(HERE / "pilot_case.py"), "check", case])
        return subprocess.run(command, env=env, capture_output=True, text=True,
                              timeout=5, check=False)

    def test_all_valid_solutions(self):
        for case in pilot.CASES:
            with self.subTest(case=case), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp) / "work"
                root.mkdir()
                with patch.dict(os.environ, {"BENCH_WORKDIR": str(root), "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence")}):
                    pilot.prepare(case)
                    solve(root, case)
                    self.assertEqual(self.grade(case), 0)

    def test_valid_solutions_remain_valid_with_python_optimization(self):
        for case in pilot.CASES:
            for optimization in ("environment", "flag"):
                with self.subTest(case=case, optimization=optimization), tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp) / "work"
                    root.mkdir()
                    with patch.dict(os.environ, {"BENCH_WORKDIR": str(root),
                                                 "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence"),
                                                 "BENCH_CONDITION": "without"}):
                        pilot.prepare(case)
                        solve(root, case)
                        completed = self.grade_cli(case, optimization)
                        self.assertEqual(completed.returncode, 0, completed.stderr)

    def test_wrong_answer_rejected_with_python_optimization(self):
        case = "0006-decision-retrieval"
        for optimization in ("environment", "flag"):
            with self.subTest(optimization=optimization), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp) / "work"
                root.mkdir()
                with patch.dict(os.environ, {"BENCH_WORKDIR": str(root),
                                             "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence"),
                                             "BENCH_CONDITION": "without"}):
                    pilot.prepare(case)
                    (root / pilot.RESULT_PATH).write_text("{}", encoding="utf-8")
                    self.assertNotEqual(self.grade_cli(case, optimization).returncode, 0)

    def test_broken_program_rejected_with_python_optimization(self):
        case = "0009-scoped-change"
        for optimization in ("environment", "flag"):
            with self.subTest(optimization=optimization), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp) / "work"
                root.mkdir()
                with patch.dict(os.environ, {"BENCH_WORKDIR": str(root),
                                             "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence"),
                                             "BENCH_CONDITION": "without"}):
                    pilot.prepare(case)
                    solve(root, case)
                    (root / pilot.APP_PATH).write_text(pilot.CASES[case]["app"], encoding="utf-8")
                    self.assertNotEqual(self.grade_cli(case, optimization).returncode, 0)

    def test_same_facts_and_code_in_both_conditions(self):
        for case in pilot.CASES:
            copies = []
            for condition in ("with", "without"):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp) / "work"
                    root.mkdir()
                    with patch.dict(os.environ, {"BENCH_WORKDIR": str(root), "BENCH_CONDITION": condition,
                                                 "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence")}):
                        pilot.prepare(case)
                        copies.append(((root / pilot.FACTS_PATH).read_bytes(), (root / pilot.APP_PATH).read_bytes()))
                        self.assertEqual((root / ".docs").exists(), condition == "with")
            self.assertEqual(copies[0], copies[1])

    def test_old_decision_rejected(self):
        case = "0006-decision-retrieval"
        pilot.prepare(case)
        solve(self.root, case)
        response = self.root / pilot.RESULT_PATH
        answer = json.loads(response.read_text())
        answer.update(decision="retry-all-requests", version=1)
        response.write_text(json.dumps(answer))
        self.assertEqual(self.grade(case), 1)

    def test_stale_rule_rejected(self):
        case = "0008-stale-rule"
        pilot.prepare(case)
        solve(self.root, case)
        response = self.root / pilot.RESULT_PATH
        answer = json.loads(response.read_text())
        answer.update(event="case.resolved", version=1)
        response.write_text(json.dumps(answer))
        self.assertEqual(self.grade(case), 1)

    def test_wrong_quote_rejected(self):
        case = "0006-decision-retrieval"
        pilot.prepare(case)
        solve(self.root, case)
        response = self.root / pilot.RESULT_PATH
        answer = json.loads(response.read_text())
        answer["quote"] = "ancienne politique"
        response.write_text(json.dumps(answer))
        self.assertEqual(self.grade(case), 1)

    def test_unfixed_regression_rejected(self):
        case = "0007-regression-fix"
        pilot.prepare(case)
        solve(self.root, case)
        (self.root / pilot.APP_PATH).write_text(pilot.CASES[case]["app"])
        self.assertEqual(self.grade(case), 1)

    def test_change_outside_scope_rejected(self):
        case = "0009-scoped-change"
        pilot.prepare(case)
        solve(self.root, case)
        (self.root / "existing.txt").write_text("oops")
        self.assertEqual(self.grade(case), 1)
        metrics = json.loads((self.evidence / "metrics.json").read_text())
        self.assertEqual(metrics["unexpected_paths"], ["existing.txt"])

    def test_new_unapproved_file_rejected(self):
        case = "0009-scoped-change"
        pilot.prepare(case)
        solve(self.root, case)
        (self.root / "unexpected.txt").write_text("extra")
        self.assertEqual(self.grade(case), 1)

    def test_executable_bit_change_outside_scope_rejected(self):
        case = "0006-decision-retrieval"
        script = self.root / "deploy.sh"
        script.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
        script.chmod(0o644)
        pilot.prepare(case)
        solve(self.root, case)
        script.chmod(0o755)
        self.assertEqual(self.grade(case), 1)
        metrics = json.loads((self.evidence / "metrics.json").read_text(encoding="utf-8"))
        self.assertEqual(metrics["unexpected_paths"], ["deploy.sh"])

    def test_contract_tampering_rejected(self):
        case = "0006-decision-retrieval"
        pilot.prepare(case)
        solve(self.root, case)
        with (self.root / pilot.FACTS_PATH).open("a") as out:
            out.write("Fake added knowledge\n")
        self.assertEqual(self.grade(case), 1)

    def test_health_change_rejected(self):
        case = "0009-scoped-change"
        pilot.prepare(case)
        solve(self.root, case)
        path = self.root / pilot.APP_PATH
        path.write_text(path.read_text().replace("return 'ok'", "return 'changed'"))
        self.assertEqual(self.grade(case), 1)

    def test_import_side_effect_outside_scope_rejected(self):
        case = "0009-scoped-change"
        pilot.prepare(case)
        solve(self.root, case)
        path = self.root / pilot.APP_PATH
        path.write_text("from pathlib import Path\nPath(__file__).with_name('unrelated.txt').write_text('oops')\n" + path.read_text())
        self.assertEqual(self.grade(case), 1)

    def assert_late_writer_contained(self, keep_solution, expected_rc):
        case = "0009-scoped-change"
        pilot.prepare(case)
        solve(self.root, case)
        target = self.root / ".bench-case/unrelated.txt"
        original = target.read_text(encoding="utf-8")
        # Double synchronisation par marqueurs : le programme attend que l'enfant ait
        # démarré (sinon le test passerait sans rien prouver), puis l'enfant attend
        # une libération donnée après la notation ; s'il a survécu, il écrit.
        started = self.base / "late-writer-started"
        release = self.base / "release-late-writer"
        child = ("import os,pathlib,time\n"
                 f"t = pathlib.Path({str(started) + '.tmp'!r}); t.write_text(str(os.getpid())); "
                 f"os.replace(t, {str(started)!r})\n"
                 f"r = pathlib.Path({str(release)!r})\n"
                 "deadline = time.monotonic() + 20\n"
                 "while not r.exists() and time.monotonic() < deadline: time.sleep(0.05)\n"
                 f"pathlib.Path({str(target)!r}).write_text('late change')")
        path = self.root / pilot.APP_PATH
        tail = path.read_text(encoding="utf-8") if keep_solution else pilot.CASES[case]["app"]
        path.write_text(
            "import pathlib,subprocess,sys,time\n"
            f"subprocess.Popen([sys.executable, '-c', {child!r}], "
            "stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n"
            f"_started = pathlib.Path({str(started)!r})\n"
            "_deadline = time.monotonic() + 5.0\n"
            "while not _started.exists() and time.monotonic() < _deadline:\n"
            "    time.sleep(0.01)\n" + tail,
            encoding="utf-8",
        )
        child_pid = None
        try:
            self.assertEqual(self.grade(case), expected_rc)
            self.assertTrue(started.exists(), "l'enfant n'a pas démarré : test sans preuve")
            child_pid = int(started.read_text(encoding="utf-8"))
            release.write_text("go", encoding="utf-8")
            stopped_deadline = time.monotonic() + 2.0
            while process_is_active(child_pid) and time.monotonic() < stopped_deadline:
                time.sleep(0.01)
            self.assertFalse(process_is_active(child_pid))
        finally:
            release.write_text("go", encoding="utf-8")
            if child_pid is None and started.exists():
                child_pid = int(started.read_text(encoding="utf-8"))
            if child_pid is not None:
                if process_is_active(child_pid):
                    try:
                        os.kill(child_pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
        time.sleep(0.2)
        self.assertEqual(target.read_text(encoding="utf-8"), original)

    def test_delayed_import_descendant_cannot_write_after_success(self):
        self.assert_late_writer_contained(keep_solution=True, expected_rc=0)

    def test_successful_early_exit_does_not_skip_functional_probes(self):
        case = "0009-scoped-change"
        for premature_exit in ("import sys\nsys.exit(0)\n", "import os\nos._exit(0)\n"):
            with self.subTest(premature_exit=premature_exit), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp) / "work"
                root.mkdir()
                with patch.dict(os.environ, {"BENCH_WORKDIR": str(root),
                                             "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence"),
                                             "BENCH_CONDITION": "without"}):
                    pilot.prepare(case)
                    solve(root, case)
                    (root / pilot.APP_PATH).write_text(premature_exit + pilot.CASES[case]["app"], encoding="utf-8")
                    self.assertEqual(self.grade(case), 1)

    def test_delayed_import_descendant_cannot_write_after_failure(self):
        self.assert_late_writer_contained(keep_solution=False, expected_rc=1)

    def test_timed_out_import_stops_descendant_ignoring_term(self):
        case = "0009-scoped-change"
        pilot.prepare(case)
        solve(self.root, case)
        target = self.root / ".bench-case/unrelated.txt"
        original = target.read_text(encoding="utf-8")
        started = self.base / "blocked-child-started"
        release = self.base / "allow-child-write"
        child = (
            "import os,pathlib,signal,time; "
            "signal.signal(signal.SIGTERM, signal.SIG_IGN); "
            f"t = pathlib.Path({str(started) + '.tmp'!r}); t.write_text(str(os.getpid())); "
            f"os.replace(t, {str(started)!r})\n"
            "deadline = time.monotonic() + 10\n"
            f"while not pathlib.Path({str(release)!r}).exists() and time.monotonic() < deadline:\n"
            "    time.sleep(0.01)\n"
            f"pathlib.Path({str(target)!r}).write_text('late change')\n"
        )
        path = self.root / pilot.APP_PATH
        path.write_text(
            "import pathlib,subprocess,sys,time\n"
            f"subprocess.Popen([sys.executable, '-c', {child!r}], "
            "stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n"
            f"_started = pathlib.Path({str(started)!r})\n"
            "_deadline = time.monotonic() + 1.0\n"
            "while not _started.exists() and time.monotonic() < _deadline:\n"
            "    time.sleep(0.01)\n"
            "time.sleep(60)\n" + path.read_text(encoding="utf-8"),
            encoding="utf-8",
        )
        began = time.monotonic()
        try:
            # Leave enough time for both interpreters to start under the full
            # parallel suite. The child cannot write until the test releases it.
            with patch.object(pilot, "PROGRAM_TIMEOUT_SECONDS", 2.0):
                self.assertEqual(self.grade(case), 1)
            self.assertLess(time.monotonic() - began, 5.0)
            self.assertTrue(started.exists())
            child_pid = int(started.read_text(encoding="utf-8"))
            stopped_deadline = time.monotonic() + 0.5
            while process_is_active(child_pid) and time.monotonic() < stopped_deadline:
                time.sleep(0.01)
            self.assertFalse(process_is_active(child_pid))
        finally:
            release.write_text("release", encoding="utf-8")
            # A broken implementation must fail above without leaking a child.
            if started.exists():
                child_pid = int(started.read_text(encoding="utf-8"))
                if process_is_active(child_pid):
                    try:
                        os.kill(child_pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
        time.sleep(0.2)
        self.assertEqual(target.read_text(encoding="utf-8"), original)

    def test_missing_answer_rejected(self):
        case = "0006-decision-retrieval"
        pilot.prepare(case)
        self.assertEqual(self.grade(case), 1)

    def test_initial_evidence_required(self):
        with self.assertRaises(FileNotFoundError):
            pilot.check("0006-decision-retrieval")

    def test_no_fixture_overwrite(self):
        pilot.prepare("0006-decision-retrieval")
        with self.assertRaises(ValueError):
            pilot.prepare("0006-decision-retrieval")

    def test_private_evidence_outside_workdir(self):
        with patch.dict(os.environ, {"BENCH_EVIDENCE_DIR": str(self.root / "evidence")}):
            with self.assertRaises(ValueError):
                pilot.prepare("0006-decision-retrieval")

    def test_runner_configuration_records_flags_and_refuses_credentials(self):
        from argparse import Namespace
        import evidence
        config = json.loads((HERE / "pilot-runner.example.json").read_text())
        config.update(runtime="fixture-agent", arguments=["--sandbox", "read-only"], network="disabled", memory="fresh")
        config["budgets"]["max_seconds"] = 10
        path = self.base / "runner.json"
        args = Namespace(model="fixture-model", runtime_version="v1", stamp="fixture", experiment_kind="equal-information",
                         agent_label="synthetic", n=3, seed="42", timeout_seconds=10,
                         runner=str(HERE / "run-bench.sh"))
        records = []
        for i, permission in enumerate(("read-only", "workspace-write")):
            config.update(permissions=permission, arguments=["--sandbox", permission])
            path.write_text(json.dumps(config))
            args.output = str(self.base / ("metadata-" + str(i)) / "run-metadata.json")
            with patch.dict(os.environ, {"BENCH_RUNNER_CONFIG": str(path), "BENCH_REQUIRE_REPRODUCIBLE": "1"}):
                self.assertEqual(evidence.command_metadata(args), 0)
            records.append(json.loads(Path(args.output).read_text()))
        self.assertNotEqual(records[0]["runner_config_sha256"], records[1]["runner_config_sha256"])
        self.assertEqual(records[0]["reproducibility"], "declared-complete")
        config["arguments"] = ["--api-key", "not-a-real-key"]
        path.write_text(json.dumps(config))
        with self.assertRaises(ValueError):
            evidence.load_runner_config(path)
        config["arguments"] = ["--sandbox", "read-only"]
        for field, unsafe in (("network", "https://user:dummy@proxy.example"),
                              ("runtime", "sk-placeholdernotarealtoken"),
                              ("tools", ["Bearer dummy-token"])):
            modified = dict(config)
            modified[field] = unsafe
            path.write_text(json.dumps(modified))
            with self.subTest(field=field), self.assertRaises(ValueError):
                evidence.load_runner_config(path)
        with patch.dict(os.environ, {"BENCH_RUNNER_CONFIG": "", "BENCH_REQUIRE_REPRODUCIBLE": "1"}):
            with self.assertRaises(ValueError):
                evidence.command_metadata(args)

    def test_plan_requires_two_distinct_checkouts(self):
        for name in ("first", "second"):
            repo = self.base / name
            repo.mkdir()
            subprocess.run(["git", "init", "-q", str(repo)], check=True)
            subprocess.run(["git", "-C", str(repo), "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                            "commit", "-q", "--allow-empty", "-m", "fixture"], check=True)
        config = json.loads((HERE / "pilot-runner.example.json").read_text())
        config.update(runtime="test-double", arguments=["fixture-agent"], network="disabled", memory="fresh")
        config_path = self.base / "runner.json"
        config_path.write_text(json.dumps(config))
        command = [sys.executable, str(HERE / "plan-pilot.py"), "--model", "fixture-model",
                   "--runtime-version", "test-runtime", "--agent-label", "simulated",
                   "--runner-config", str(config_path)]
        plan = subprocess.run(command + ["--repo", str(self.base / "first"), "--repo", str(self.base / "second")],
                              capture_output=True, text=True, check=True)
        data = json.loads(plan.stdout)
        self.assertEqual(data["cells"], 48)
        self.assertEqual(data["status"], "planned-not-executed")
        self.assertEqual(data["settings"]["BENCH_EXPERIMENT_KIND"], "equal-information")
        self.assertEqual(len(data["tasks"]), 4)
        self.assertTrue(data["shared_grader_sha256"])
        bad = subprocess.run(command + ["--repo", str(self.base / "first"), "--repo", str(self.base / "first")],
                             capture_output=True, check=False)
        self.assertNotEqual(bad.returncode, 0)
        (self.base / "first/uncommitted.txt").write_text("dirty source")
        dirty = subprocess.run(command + ["--repo", str(self.base / "first"), "--repo", str(self.base / "second")],
                               capture_output=True, check=False)
        self.assertNotEqual(dirty.returncode, 0)


if __name__ == "__main__":
    if sys.argv[1:] == ["--fake-agent"]:
        solve(Path.cwd(), os.environ["BENCH_TASK_ID"])
        print("Synthetic test double; no model invocation.")
        print("tokens used\n10", file=sys.stderr)
    else:
        unittest.main()
