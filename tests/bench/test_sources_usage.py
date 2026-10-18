#!/usr/bin/env python3
"""Teste sources_usage.py avec des transcripts factices (aucune session réelle)."""
import contextlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import sources_usage as su  # noqa: E402

SINCE = "2026-10-18"
AFTER = "2026-10-19T10:00:00.000Z"
BEFORE = "2026-10-10T10:00:00.000Z"
# Mots présents dans les textes factices et qui ne doivent jamais ressortir.
SECRET_WORDS = ["zorglub", "tartempion", "quokka", "bidouille", "flibustier", "marmotte"]


def claude_turn(prompt, answer, ts, cwd, tool_after=False, entrypoint=None):
    """Un tour Claude : prompt, appel d'outil, résultat, texte final (un bloc par ligne)."""
    base = {"cwd": cwd, "isSidechain": False, "timestamp": ts}
    if entrypoint:
        base["entrypoint"] = entrypoint
    rows = [
        dict(base, type="user", message={"role": "user", "content": prompt}),
        dict(base, type="assistant", message={"role": "assistant", "content": [
            {"type": "thinking", "thinking": "zorglub réfléchit"}]}),
        dict(base, type="assistant", message={"role": "assistant", "content": [
            {"type": "text", "text": "quokka commentaire intermédiaire"}]}),
        dict(base, type="assistant", message={"role": "assistant", "content": [
            {"type": "tool_use", "id": "t1", "name": "Bash", "input": {}}]}),
        dict(base, type="user", message={"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": "t1", "content": "ok"}]}),
        dict(base, type="assistant", message={"role": "assistant", "content": [
            {"type": "text", "text": answer}]}),
    ]
    if tool_after:
        rows.append(dict(base, type="assistant", message={"role": "assistant", "content": [
            {"type": "tool_use", "id": "t2", "name": "Bash", "input": {}}]}))
    return rows


def codex_session(cwd, answers, thread_source="user", originator="Codex Desktop"):
    rows = [{"timestamp": AFTER, "type": "session_meta", "payload": {
        "cwd": cwd, "thread_source": thread_source, "originator": originator}}]
    for ts, text in answers:
        rows.append({"timestamp": ts, "type": "event_msg", "payload": {"type": "task_started"}})
        rows.append({"timestamp": ts, "type": "response_item", "payload": {
            "type": "message", "role": "assistant", "phase": "commentary",
            "content": [{"type": "output_text", "text": "quokka en cours"}]}})
        rows.append({"timestamp": ts, "type": "response_item", "payload": {
            "type": "message", "role": "assistant", "phase": "final_answer",
            "content": [{"type": "output_text", "text": text}]}})
        rows.append({"timestamp": ts, "type": "event_msg", "payload": {"type": "task_complete"}})
    return rows


def write_jsonl(path, rows, extra_raw=()):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        for row in rows:
            handle.write(json.dumps(row, ensure_ascii=False) + "\n")
        for raw in extra_raw:
            handle.write(raw + "\n")


class SourcesUsageTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        tmp = Path(self._tmp.name)
        self.claude = tmp / "claude"
        self.codex = tmp / "codex"
        self.codex.mkdir()
        cwd = "/work/alpha"
        rows = []
        rows += claude_turn("question zorglub", "Réponse sans source.", AFTER, cwd)
        rows += claude_turn("q2", "Corps tartempion.\n\nSources : fiche `workflow/agent-behavior` ; "
                            "code `src/export.ts:42`, conforme.", AFTER, cwd)
        rows += claude_turn("q3", "Revue flibustier.\nSources : `tests/unit/x.sh:10` seulement.\n"
                            "VERDICT: GO", AFTER, cwd)
        rows += claude_turn("q4", "Analyse.\nSources : code `scripts/run.py`.", AFTER, cwd)
        rows += claude_turn("q5", "Analyse.\nSources : commande `git status --short`.", AFTER, cwd)
        rows += claude_turn("q6", "Analyse.\nSources : aucune fiche ne couvrait ce sujet ; "
                            "code `a/b.py:3`.", AFTER, cwd)
        rows += claude_turn("q7", "Ancienne bidouille.\nSources : fiche `core/old-one`.", BEFORE, cwd)
        rows += claude_turn("q8", "Interrompu.\nSources : fiche `core/x`.", AFTER, cwd, tool_after=True)
        rows += claude_turn("q9", "Analyse.\nSources : fiche `.docs/features/product/foo.md`.", AFTER, cwd)
        write_jsonl(self.claude / "-work-alpha" / "s1.jsonl", rows, ["{pas du json", "[1, 2]"])
        write_jsonl(self.claude / "-work-beta" / "s2.jsonl",
                    claude_turn("q", "Autre projet marmotte.\nSources : fiche `quality/a-b`.", AFTER, "/work/beta"))
        write_jsonl(self.codex / "2026" / "10" / "19" / "rollout-1.jsonl", codex_session("/work/alpha", [
            (AFTER, "Réponse Codex.\nSources : fiche `product/agent-efficacy-benchmark` ; "
                    "`rg -n foo src/` ; `.ai/index.md:12`."),
            (AFTER, "Réponse Codex sans rien."),
            (BEFORE, "Vieille.\nSources : fiche `core/x`."),
        ]))
        # Populations hors utilisateur : une réponse avec Sources chacune.
        for name, source, origin in (
            ("sub", "subagent", "Codex Desktop"),
            ("guard", "guardian_review", "Codex Desktop"),
            ("exec", "user", "codex_exec"),
        ):
            write_jsonl(self.codex / "2026" / "10" / "19" / ("rollout-%s.jsonl" % name),
                        codex_session("/work/gamma", [
                            (AFTER, "Réponse auto.\nSources : fiche `core/x` ; `a/b.py:1`.")],
                            thread_source=source, originator=origin))
        write_jsonl(self.claude / "-work-gamma" / "s3.jsonl", claude_turn(
            "q", "Non interactif.\nSources : code `a/b.py:1`.", AFTER, "/work/gamma",
            entrypoint="sdk-cli"))
        write_jsonl(self.claude / "-work-epsilon" / "sess1" / "subagents" / "agent-a1.jsonl", [
            dict(row, isSidechain=True)
            for row in claude_turn("tâche", "Rapport.\nSources : code `a/b.py:1`.", AFTER, "/work/epsilon")])
        side = claude_turn("q", "Interactif zeta.\nSources : fiche `core/x`.", AFTER, "/work/zeta")
        side += [dict(row, isSidechain=True) for row in
                 claude_turn("t", "Latéral.\nSources : code `a/b.py:1`.", AFTER, "/work/zeta")]
        write_jsonl(self.claude / "-work-zeta" / "s5.jsonl", side)
        write_jsonl(self.claude / "-work-secretplace" / "s6.jsonl", claude_turn(
            "q", "Sans cwd.\nSources : fiche `core/x`.", AFTER, None))
        bad = claude_turn("q", "Sans date.\nSources : fiche `core/x`.", AFTER, "/work/eta")
        bad[-1].pop("timestamp")
        bad += claude_turn("q", "Date folle.\nSources : fiche `core/x`.", "pas-une-date", "/work/eta")
        write_jsonl(self.claude / "-work-eta" / "s7.jsonl", bad)
        write_jsonl(self.claude / "-work-delta" / "s4.jsonl", claude_turn(
            "q", "Interactif.\nSources : code `a/b.py:1`.", AFTER, "/work/delta",
            entrypoint="claude-desktop"))

    def run_main(self, *extra):
        argv = ["--claude-root", str(self.claude), "--codex-root", str(self.codex)] + list(extra)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rc = su.main(argv)
        self.assertEqual(rc, 0)
        return out.getvalue()

    def run_json(self, *extra):
        return json.loads(self.run_main("--format", "json", *extra))

    def test_claude_counts(self):
        data = self.run_json("--since", SINCE, "--project", "alpha")
        total = data["tools"]["claude"]["user"]["total"]
        # 9 tours : 1 avant --since, 1 interrompu (outil après le texte) exclus.
        self.assertEqual(total["responses"], 7)
        self.assertEqual(total["with_sources"], 6)
        # fiche : q2 (scope/id), q9 (chemin .docs/features).
        self.assertEqual(total["fiche"], 2)
        # code : q2, q3 (avant VERDICT), q4, q6.
        self.assertEqual(total["code"], 4)
        self.assertEqual(total["code_only"], 3)
        self.assertEqual(total["command"], 1)
        self.assertEqual(total["no_fiche"], 1)

    def test_codex_counts(self):
        data = self.run_json("--since", SINCE)
        total = data["tools"]["codex"]["user"]["total"]
        self.assertEqual(total["responses"], 2)
        self.assertEqual(total["with_sources"], 1)
        self.assertEqual((total["fiche"], total["code"], total["command"]), (1, 1, 1))
        self.assertEqual(total["code_only"], 0)
        self.assertEqual(list(data["tools"]["codex"]["user"]["projects"]), ["alpha"])

    def test_invalid_json_line_is_ignored(self):
        data = self.run_json("--since", SINCE)
        self.assertGreaterEqual(data["ignored_lines"], 2)

    def test_since_excludes_old_responses(self):
        old = self.run_json("--since", "2026-10-01")["tools"]["claude"]["user"]["total"]
        new = self.run_json("--since", SINCE)["tools"]["claude"]["user"]["total"]
        self.assertEqual(old["responses"], new["responses"] + 1)
        self.assertEqual(old["fiche"], new["fiche"] + 1)

    def test_project_filter(self):
        data = self.run_json("--since", SINCE, "--project", "beta")
        self.assertEqual(list(data["tools"]["claude"]["user"]["projects"]), ["beta"])
        self.assertEqual(data["tools"]["claude"]["user"]["total"]["fiche"], 1)
        self.assertEqual(data["tools"]["codex"]["user"]["total"]["responses"], 0)

    def test_codex_populations_are_separated(self):
        data = self.run_json("--since", SINCE)
        codex = data["tools"]["codex"]
        self.assertEqual(list(codex["user"]["projects"]), ["alpha"])
        self.assertEqual(codex["user"]["total"]["responses"], 2)
        self.assertEqual(list(codex["hors_user"]["projects"]), ["gamma"])
        self.assertEqual(codex["hors_user"]["total"]["responses"], 3)
        self.assertEqual(codex["hors_user"]["total"]["fiche"], 3)
        self.assertEqual(codex["reasons"], {"exec": 1, "guardian_review": 1, "subagent": 1})
        self.assertNotIn("all", codex)

    def test_claude_non_interactive_is_separated(self):
        claude = self.run_json("--since", SINCE)["tools"]["claude"]
        self.assertEqual(sorted(claude["hors_user"]["projects"]), ["epsilon", "gamma", "zeta"])
        self.assertNotIn("epsilon", claude["user"]["projects"])
        self.assertEqual(claude["user"]["projects"]["zeta"]["responses"], 1)
        self.assertEqual(claude["hors_user"]["total"]["responses"], 3)
        self.assertEqual(claude["reasons"], {"entrypoint:sdk-cli": 1, "subagent": 2})
        self.assertIn("delta", claude["user"]["projects"])
        self.assertNotIn("gamma", claude["user"]["projects"])

    def test_all_sources_aggregates_everything(self):
        data = self.run_json("--since", SINCE, "--all-sources")
        codex = data["tools"]["codex"]
        self.assertEqual(codex["all"]["total"]["responses"], 5)
        self.assertEqual(codex["user"]["total"]["responses"], 2)
        claude = data["tools"]["claude"]
        self.assertEqual(claude["all"]["total"]["responses"],
                         claude["user"]["total"]["responses"]
                         + claude["hors_user"]["total"]["responses"])
        out = self.run_main("--since", SINCE, "--all-sources")
        self.assertIn("Ensemble", out)
        self.assertIn("Hors sessions utilisateur", self.run_main("--since", SINCE))

    def test_short_form_rejects_code_extensions(self):
        scopes = set(su.BASE_SCOPES)
        for text in ("Sources : `product/service.py`", "Sources : `quality/check.py:12`"):
            self.assertEqual(su.analyse(text, scopes)[:2], (False, True), text)
        for text in ("Sources : fiche `product/agent-efficacy-benchmark`",
                     "Sources : `.docs/features/product/agent-efficacy-benchmark.md`",
                     "Sources : fiche product/agent-efficacy-benchmark.",
                     "Sources : `product/agent-efficacy-benchmark.worklog.md`"):
            self.assertTrue(su.analyse(text, scopes)[0], text)

    def test_sources_must_end_the_response(self):
        scopes = set(su.BASE_SCOPES)
        self.assertIsNone(su.analyse("Corps.\nSources : fiche `core/x`.\nConclusion ordinaire", scopes))
        self.assertIsNone(su.analyse("Sources : fiche `core/x`.\n\nConclusion\nVERDICT: GO", scopes))
        self.assertIsNone(su.analyse("Sources : fiche `core/x`.\nVERDICT: GO\nSuite", scopes))
        self.assertIsNotNone(su.analyse("Corps.\nSources : fiche `core/x`.\n\nVERDICT: GO\n", scopes))
        model = "Modèle conseillé pour la suite : Sonnet — moyen · simple"
        for text in ("Corps.\nSources : fiche `core/x`.\n\n%s" % model,
                     "Sources : fiche `core/x`.\n**%s**" % model,
                     "Sources : fiche `core/x`.\n- %s" % model,
                     "Sources : fiche `core/x`.\nVERDICT: GO\n%s" % model,
                     "Sources : fiche `core/x`.\n%s\nVERDICT: GO" % model):
            self.assertEqual(su.analyse(text, scopes)[0], True, text)
        for text in ("Sources : fiche `core/x`.\nQuestion ordinaire ?\n%s" % model,
                     "Sources : fiche `core/x`.\n%s\n%s" % (model, model),
                     "Sources : fiche `core/x`.\n%s\nSuite ordinaire" % model):
            self.assertIsNone(su.analyse(text, scopes), text)
        self.assertIsNotNone(su.analyse("Sources : `core/x`\n  - suite `a/b.py:1`\n", scopes))

    def test_code_only_excludes_commands(self):
        scopes = set(su.BASE_SCOPES)
        self.assertEqual(su.analyse("Sources : `src/a.py:3` ; `git diff`.", scopes), (False, True, True, False))
        self.assertEqual(su.analyse("Sources : `src/a.py:3`.", scopes), (False, True, False, False))
        data = self.run_json("--since", SINCE, "--project", "alpha")
        total = data["tools"]["claude"]["user"]["total"]
        self.assertEqual(total["code_only"], 3)

    def test_feature_path_extensions(self):
        scopes = set(su.BASE_SCOPES)
        for path in (".docs/features/product/x.md", ".docs/features/product/x.worklog.md",
                     "docs/features/core/x/review/y.md", ".docs/features/product/x"):
            self.assertEqual(su.analyse("Sources : `%s`." % path, scopes)[:2], (True, False), path)
        for path in (".docs/features/product/x.py", ".docs/features/product/data.json",
                     "docs/features/core/x/run.sh:4"):
            self.assertEqual(su.analyse("Sources : `%s`." % path, scopes)[:2], (False, True), path)

    def test_missing_cwd_never_leaks_folder_name(self):
        data = self.run_json("--since", SINCE)
        self.assertIn("inconnu", data["tools"]["claude"]["user"]["projects"])
        for fmt in ("text", "json"):
            out = self.run_main("--format", fmt, "--since", "2026-10-01").lower()
            self.assertIn("inconnu", out)
            for word in ("secretplace", "-work-", "work-secret"):
                self.assertNotIn(word, out, "fuite du dossier encodé dans la sortie %s" % fmt)

    def test_since_must_be_a_real_date(self):
        for bad in ("2026-02-30", "2026-13-01", "2026-1-1", "hier"):
            err = io.StringIO()
            with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as ctx:
                su.main(["--claude-root", str(self.claude), "--codex-root", str(self.codex),
                         "--since", bad])
            self.assertEqual(ctx.exception.code, 2, bad)
            self.assertIn("--since", err.getvalue())

    def test_missing_or_invalid_timestamps_are_counted(self):
        data = self.run_json("--since", SINCE)
        self.assertEqual(data["ignored_timestamps"], 2)
        projects = data["tools"]["claude"]["user"]["projects"]
        self.assertNotIn("eta", projects)
        self.assertIn("horodatages absents ou invalides ignorés : 2", self.run_main("--since", SINCE))

    def test_scopes_extension(self):
        text = "Sources : fiche `billing/invoice-export`."
        self.assertEqual(su.analyse(text, set(su.BASE_SCOPES))[0], False)
        self.assertEqual(su.analyse(text, set(su.BASE_SCOPES) | {"billing"})[0], True)

    def test_no_content_leaks(self):
        for fmt in ("text", "json"):
            out = self.run_main("--format", fmt, "--since", "2026-10-01").lower()
            for word in SECRET_WORDS + ["agent-behavior", "src/export", "git status", "rollout", "s1.jsonl"]:
                self.assertNotIn(word, out, "fuite dans la sortie %s : %s" % (fmt, word))

    def test_empty_roots_return_zero(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rc = su.main(["--claude-root", "/nonexistent-a", "--codex-root", "/nonexistent-b"])
        self.assertEqual(rc, 0)
        self.assertIn("aucune réponse", out.getvalue())


if __name__ == "__main__":
    unittest.main()
