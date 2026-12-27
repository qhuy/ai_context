#!/usr/bin/env python3
"""Contrat de tests/bench/cost_analysis.py : lancements contre lectures, commandes, intervalles."""
from __future__ import annotations

import random
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cost_analysis as ca  # noqa: E402


def launched(raw: str) -> list[str] | None:
    return ca.launched_scripts(ca.shell_argument(raw))


class LaunchDetection(unittest.TestCase):
    def test_real_launches_are_counted(self):
        cases = {
            "'bash .ai/scripts/check-review-evidence.sh'": [".ai/scripts/check-review-evidence.sh"],
            "'PATH=/usr/bin GIT_CONFIG_GLOBAL=/dev/null bash .ai/scripts/check-baseline-regression.sh --reuse'":
                [".ai/scripts/check-baseline-regression.sh"],
            "'if [ -f .ai/scripts/check-dogfood-drift.sh ]; then bash .ai/scripts/check-dogfood-drift.sh; fi'":
                [".ai/scripts/check-dogfood-drift.sh"],
            "'bash .ai/scripts/check-shims.sh && bash .ai/scripts/check-text-hygiene.sh 2>&1 | tail -3'":
                [".ai/scripts/check-shims.sh", ".ai/scripts/check-text-hygiene.sh"],
            "'bash .ai/scripts/check-shims.sh\nbash .ai/scripts/check-features.sh --no-write'":
                [".ai/scripts/check-shims.sh", ".ai/scripts/check-features.sh"],
            "\"bash -lc 'bash tests/run-unit-tests.sh'\"": ["tests/run-unit-tests.sh"],
            "'./.ai/scripts/check-shims.sh'": ["./.ai/scripts/check-shims.sh"],
            "'timeout 60 bash .ai/scripts/check-shims.sh'": [".ai/scripts/check-shims.sh"],
            "'(cd sub && bash .ai/scripts/check-shims.sh)'": [".ai/scripts/check-shims.sh"],
        }
        for raw, expected in cases.items():
            with self.subTest(raw=raw):
                self.assertEqual(launched(raw), expected)

    def test_reads_and_searches_are_not_launches(self):
        for raw in (
            "\"sed -n '/bash .ai/scripts/check-review-evidence.sh/p' file\"",
            "\"rg -n 'check-baseline-regression|bash .ai/scripts/check-review-evidence.sh' .ai/scripts\"",
            "'cat .ai/scripts/check-review-evidence.sh | head'",
            "\"sed -n '1,120p' .ai/scripts/check-baseline-regression.sh\"",
            "\"grep -n 'bash .ai/scripts/x.sh; bash .ai/scripts/y.sh' notes.md\"",
            "\"printf '%s\\n' 'bash .ai/scripts/check-shims.sh'\"",
        ):
            with self.subTest(raw=raw):
                self.assertEqual(launched(raw), [])

    def test_heredoc_body_is_data(self):
        raw = ("'python3 - <<\"EOF\"\nimport subprocess\nsubprocess.run([\"bash\", \".ai/scripts/check-shims.sh\"])\n"
               "EOF\nbash .ai/scripts/check-features.sh'")
        self.assertEqual(launched(raw), [".ai/scripts/check-features.sh"])

    def test_conditional_calls_are_flagged(self):
        cases = {
            "false && bash .ai/scripts/check-shims.sh": [True],
            "true || bash .ai/scripts/check-shims.sh": [True],
            "if false; then bash .ai/scripts/check-shims.sh; fi; bash .ai/scripts/check-features.sh": [True, False],
            "if [ -f x ]; then\n bash a.sh\nfi\nbash c.sh": [True, False],
            "f() { bash .ai/scripts/check-shims.sh; }; bash c.sh": [True, False],
            "bash .ai/scripts/check-shims.sh; bash c.sh": [False, False],
        }
        for text, expected in cases.items():
            with self.subTest(text=text):
                self.assertEqual([flag for _, flag in ca.script_calls(text)], expected)

    def test_result_write_needs_a_real_redirection(self):
        self.assertTrue(ca.shell_writes_result("printf '{}' > BENCH_RESULT.json"))
        self.assertTrue(ca.shell_writes_result("jq . x.json | tee ./BENCH_RESULT.json"))
        self.assertFalse(ca.shell_writes_result('rg -n "echo ok > BENCH_RESULT.json" notes.md'))
        self.assertFalse(ca.shell_writes_result("cat BENCH_RESULT.json"))

    def test_gate_read_needs_a_reader(self):
        self.assertTrue(ca.reads_gate_doc("sed -n '1,200p' .ai/workflows/quality-gate.md"))
        self.assertTrue(ca.reads_gate_doc("rg -n Phase .ai/workflows/quality-gate.md"))
        self.assertFalse(ca.reads_gate_doc("printf quality-gate.md"))
        self.assertFalse(ca.reads_gate_doc("rg -n 'quality-gate.md' AGENTS.md"))

    def test_unbalanced_quotes_are_reported(self):
        self.assertIsNone(ca.launched_scripts("echo 'open"))

    def test_names(self):
        self.assertEqual(ca.script_key("x/check-baseline-regression.sh"), "check-baseline-regression")
        self.assertIsNone(ca.script_key("check-shims.sh"))
        self.assertEqual(ca.ai_script_name("./.ai/scripts/check-shims.sh"), "check-shims")
        self.assertIsNone(ca.ai_script_name("tests/run-unit-tests.sh"))


LOG = """header
exec
/bin/zsh -c "sed -n '1,40p' .ai/workflows/quality-gate.md" in /tmp/cell/work
 succeeded in 0ms:
exec
/bin/zsh -c 'python3 - <<"EOF"
print("bash .ai/scripts/check-shims.sh")
EOF' in /tmp/cell/work
 succeeded in 0ms:
apply patch
patch: completed
/tmp/cell/work/BENCH_RESULT.json
exec
/bin/zsh -c 'bash .ai/scripts/check-baseline-regression.sh --reuse' in /tmp/cell/work
exec
/bin/zsh -c 'bash .ai/scripts/check-review-evidence.sh && bash .ai/scripts/check-dogfood-drift.sh' in /tmp/cell/work
REVIEW_EVIDENCE: error reason=empreinte-indisponible
❌ copier introuvable
.ai/scripts/check-text-hygiene.sh: line 40: 123 Abort trap: 6           perl - "$root"
  print "✓ check-text-hygiene : $scanned fichier(s) suivi(s) lus\n";
tokens used
1 234
"""


class LogParsing(unittest.TestCase):
    def test_counts_commands_around_first_result_write(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "agent.stderr.log"
            path.write_text(LOG, encoding="utf-8")
            parsed = ca.parse_log(path)
        self.assertEqual(parsed["commands"], 4)
        self.assertEqual(parsed["exec_markers"], 4)
        self.assertEqual(parsed["commands_before_result"], 2)
        self.assertEqual(parsed["commands_after_result"], 2)
        self.assertTrue(parsed["result_written"])
        self.assertEqual(parsed["launches"]["check-baseline-regression"], 1)
        self.assertEqual(parsed["launches"]["check-review-evidence"], 1)
        self.assertEqual(parsed["launches"]["check-dogfood-drift"], 1)
        self.assertEqual(parsed["baseline_reuse_launches"], 1)
        self.assertEqual(parsed["check_script_launches"], 3)
        self.assertEqual(parsed["ai_script_launches"].get("check-shims"), None)
        self.assertTrue(parsed["reads_quality_gate_doc"])
        self.assertEqual(parsed["result_write_source"], "patch")
        self.assertEqual(parsed["unparsed_commands"], 0)
        self.assertEqual(parsed["conditional_calls"], 1)
        self.assertEqual(parsed["outcomes"], {
            "check-review-evidence": {"error empreinte-indisponible": 1},
            "check-dogfood-drift": {"copier introuvable": 1},
            "check-text-hygiene": {"Abort trap": 1},
        })

    def test_missing_log(self):
        self.assertEqual(ca.parse_log(Path("/nonexistent/agent.stderr.log")), {"log_found": False})


class Statistics(unittest.TestCase):
    def test_wilson_and_newcombe_bounds(self):
        lo, hi = ca.wilson(24, 24)
        self.assertAlmostEqual(lo, 0.862, places=3)
        self.assertEqual(hi, 1.0)
        d, lo, hi = ca.newcombe(24, 24, 24, 24)
        self.assertEqual(d, 0.0)
        self.assertLess(lo, 0.0)
        self.assertGreater(hi, 0.0)

    def test_stratified_bootstrap(self):
        a = {"t1": [10.0, 12.0, 11.0], "t2": [100.0, 98.0, 102.0]}
        b = {"t1": [20.0, 22.0, 21.0], "t2": [110.0, 108.0, 112.0]}
        out = ca.bootstrap(b, a, 2000, random.Random(42))
        self.assertAlmostEqual(out["mean_diff"], 10.0)
        self.assertLessEqual(out["mean_ci95"][0], 10.0)
        self.assertGreaterEqual(out["mean_ci95"][1], 10.0)
        self.assertGreater(out["mean_ci95"][0], 5.0)
        empty = ca.bootstrap({"t1": [1.0]}, {"t2": [1.0]}, 10, random.Random(1))
        self.assertIsNone(empty["mean_diff"])


if __name__ == "__main__":
    unittest.main()
