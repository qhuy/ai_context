#!/usr/bin/env python3
"""Contrat du retrait de composant et du placebo, sans agent."""

from __future__ import annotations

import fnmatch
import json
import os
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))

import ablation  # noqa: E402

SETTINGS = {
    "outputStyle": "Style",
    "hooks": {
        "UserPromptSubmit": [{"hooks": [{"type": "command",
                                          "command": "bash .ai/scripts/reminder.sh --format=json",
                                          "statusMessage": "rappel", "timeout": 5}]}],
        "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command",
                                                       "command": "bash .ai/scripts/guard.sh"}]}],
    },
}
SKILL = "---\nname: aic-demo\ndescription: Décrit la marche à suivre pour la démonstration.\n---\n\n# Démo\n\nÉtapes réelles.\n"


def make_repo(root: Path) -> None:
    files = {
        "AGENTS.md": "Lire .ai/index.md avant toute action.\n",
        "CLAUDE.md": "@AGENTS.md\n",
        ".ai/index.md": "# Index\nRègle : un scope par tâche.\n",
        ".ai/rules/core.md": "Règle du scope core.\n",
        ".ai/scripts/reminder.sh": "#!/bin/bash\necho rappel\n",
        ".ai/scripts/guard.sh": "#!/bin/bash\nexit 0\n",
        ".ai/config.yml": "docs_root: .docs\n",
        ".docs/features/core/demo.md": "---\nid: demo\n---\nDécision : la clôture passe à 18 h.\n",
        ".docs/features/core/demo.worklog.md": "Journal : étape 2 faite.\n",
        ".claude/skills/aic-demo/SKILL.md": SKILL,
        ".agents/skills/aic-demo/SKILL.md": SKILL,
        ".claude/settings.json": json.dumps(SETTINGS, ensure_ascii=False, indent=2) + "\n",
        ".codex/hooks.json": json.dumps({"hooks": SETTINGS["hooks"]}, indent=2) + "\n",
        "src/app.py": "print('app')\n",
        ".ai/.feature-index.json": '{"demo": {"step": "Décision : la clôture passe à 18 h."}}\n',
        ".ai/.feature-index.checked.ab12cd": "checked\n",
        ".ai/.feature-index.json.Xy12Zq": '{"demo": "temporaire orphelin : 18 h"}\n',
        ".ai/.progress-history.jsonl": '{"id": "demo", "step": "étape 2"}\n',
        ".ai/.session-injected-docs/s1": ".docs/features/core/demo.md\n",
    }
    for rel, text in files.items():
        path = root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")


def snapshot(root: Path) -> dict[str, bytes]:
    return {str(p.relative_to(root)): p.read_bytes() for p in sorted(root.rglob("*")) if p.is_file()}


class ManifestTest(unittest.TestCase):
    def test_real_manifest_is_valid(self):
        self.assertEqual(ablation.validate(), [])

    def test_overlap_and_protected_paths_are_refused(self):
        errors = ablation.validate({
            "aa": {"kind": "files", "paths": [".docs"]},
            "bb": {"kind": "files", "paths": [".docs/features"]},
            "cc": {"kind": "files", "paths": [".ai/scripts/x.sh"]},
            "dd": {"kind": "files", "paths": ["../dehors"]},
        })
        joined = "\n".join(errors)
        self.assertIn("recouvre .docs (aa)", joined)
        self.assertIn("chemin protégé .ai/scripts", joined)
        self.assertIn("non relatif", joined)
        for protected in (".ai/config.yml", ".ai/project", ".ai/schema"):
            with self.subTest(protected=protected):
                errs = ablation.validate({"aa": {"kind": "files", "paths": [protected]}})
                self.assertTrue(any("chemin protégé" in e for e in errs), errs)
        errs = ablation.validate({"aa": {"kind": "files", "paths": ["AGENTS.md"]},
                                  "bb": {"kind": "files", "paths": [".docs"], "derived": ["AGENT*.md"]}})
        self.assertTrue(any("cache dérivé AGENT*.md (bb) recouvre AGENTS.md (aa)" in e for e in errs), errs)

    def test_derived_cache_parent_of_protected_path_is_refused(self):
        # Un cache dérivé est supprimé récursivement : désigner le parent d'un
        # chemin protégé, littéralement ou par un joker, effacerait ce chemin.
        cases = {"tests": "tests/bench", "docs": "docs/benchmarks", ".ai": ".ai/scripts",
                 ".a?": ".ai/scripts", "t*s": "tests/bench", "*": ".git",
                 "docs/bench*": "docs/benchmarks", ".ai/s*": ".ai/scripts"}
        for pattern, protected in cases.items():
            with self.subTest(pattern=pattern):
                errs = ablation.validate({"aa": {"kind": "files", "paths": [".docs"],
                                                 "derived": [pattern]}})
                self.assertTrue(any(f"recouvre le chemin protégé {protected}" in e for e in errs), errs)

    def test_derived_cache_parent_of_other_component_is_refused(self):
        for pattern in (".claude", ".c*", ".claude/sk*"):
            with self.subTest(pattern=pattern):
                errs = ablation.validate({
                    "aa": {"kind": "files", "paths": [".claude/skills"]},
                    "bb": {"kind": "files", "paths": [".docs"], "derived": [pattern]},
                })
                self.assertTrue(any(f"cache dérivé {pattern} (bb) recouvre .claude/skills (aa)" in e
                                    for e in errs), errs)

    def test_derived_cache_recursive_glob_is_refused(self):
        errs = ablation.validate({"aa": {"kind": "files", "paths": [".docs"],
                                         "derived": [".ai/**/cache"]}})
        self.assertTrue(any("récursif refusé" in e for e in errs), errs)

    def test_non_canonical_forms_are_refused(self):
        # `./.ai` ou `tests//bench` désignent `.ai` et `tests/bench` pour
        # `Path.glob` et le retrait, mais échappaient aux comparaisons.
        for pattern in ("./.ai", "./tests", "tests//bench", "./*", ".ai/", ".ai/./scripts"):
            with self.subTest(derived=pattern):
                errs = ablation.validate({"aa": {"kind": "files", "paths": [".docs"],
                                                 "derived": [pattern]}})
                self.assertTrue(any("non canonique" in e for e in errs), errs)
        for path in ("./tests", "tests//bench", ".docs/"):
            with self.subTest(path=path):
                errs = ablation.validate({"aa": {"kind": "files", "paths": [path]}})
                self.assertTrue(any("non relatif ou ambigu" in e for e in errs), errs)

    def test_case_variants_are_refused(self):
        # Disque insensible à la casse (macOS par défaut) : `.AI` désigne `.ai`.
        for pattern, protected in ((".AI", ".ai/scripts"), ("TESTS", "tests/bench"),
                                   ("Docs/Bench*", "docs/benchmarks")):
            with self.subTest(derived=pattern):
                errs = ablation.validate({"aa": {"kind": "files", "paths": [".docs"],
                                                 "derived": [pattern]}})
                self.assertTrue(any(f"recouvre le chemin protégé {protected}" in e for e in errs), errs)
        errs = ablation.validate({"aa": {"kind": "files", "paths": [".AI/Scripts"]}})
        self.assertTrue(any("chemin protégé .ai/scripts" in e for e in errs), errs)
        errs = ablation.validate({"aa": {"kind": "files", "paths": [".docs"]},
                                  "bb": {"kind": "files", "paths": [".DOCS/features"]}})
        self.assertTrue(any("recouvre .docs (aa)" in e for e in errs), errs)

    def test_derived_cache_sibling_stays_allowed(self):
        # Un voisin qui partage seulement le dossier parent ne recouvre rien.
        errs = ablation.validate({"aa": {"kind": "files", "paths": [".docs"],
                                         "derived": [".ai/.cache*", "tests-cache"]}})
        self.assertEqual(errs, [])

    def test_spec_parsing(self):
        self.assertEqual(ablation.parse_spec(""), [])
        self.assertEqual(ablation.parse_spec("mesh, rules,mesh"), ["mesh", "rules"])
        self.assertEqual(ablation.parse_spec("all"), list(ablation.COMPONENTS))
        self.assertEqual(ablation.conditions("mesh"), ["minus-mesh", "placebo-mesh"])
        with self.assertRaises(ValueError):
            ablation.parse_spec("mesh,bogus")
        with self.assertRaises(ValueError):
            ablation.split_condition("minus-bogus")

    def test_mesh_presence(self):
        self.assertTrue(ablation.mesh_present("with"))
        self.assertFalse(ablation.mesh_present("without"))
        self.assertFalse(ablation.mesh_present("minus-mesh"))
        self.assertFalse(ablation.mesh_present("placebo-mesh"))
        self.assertTrue(ablation.mesh_present("minus-rules"))
        self.assertTrue(ablation.mesh_present("placebo-hooks"))


class ApplyTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        make_repo(self.root)
        self.before = snapshot(self.root)

    def tearDown(self):
        self._tmp.cleanup()

    def assert_untouched_except(self, prefixes):
        after = snapshot(self.root)
        for rel, data in self.before.items():
            if any(ablation._covers(p, rel) for p in prefixes):
                continue
            self.assertEqual(after.get(rel), data, rel)

    def test_minus_removes_exactly_the_component(self):
        for name, spec in ablation.COMPONENTS.items():
            if spec["kind"] != "files":
                continue
            with self.subTest(component=name):
                tmp = tempfile.TemporaryDirectory()
                root = Path(tmp.name)
                make_repo(root)
                before = snapshot(root)
                result = ablation.apply(root, f"minus-{name}")
                after = snapshot(root)
                removed = {r for r in before if any(ablation._covers(p, r) for p in spec["paths"])}
                removed |= {r for r in before for pat in spec.get("derived", [])
                            if fnmatch.fnmatch(r, pat) or fnmatch.fnmatch(r, pat + "/*")}
                self.assertTrue(removed, name)
                self.assertEqual(set(after), set(before) - removed)
                self.assertEqual(result["files"] + result["derived_removed"], len(removed))
                self.assertEqual(ablation.check_wiring(root), [])
                tmp.cleanup()

    def test_mesh_removal_drops_derived_caches(self):
        caches = {".ai/.feature-index.json", ".ai/.feature-index.json.Xy12Zq", ".ai/.feature-index.checked.ab12cd",
                  ".ai/.progress-history.jsonl", ".ai/.session-injected-docs/s1"}
        for condition in ("minus-mesh", "placebo-mesh"):
            with self.subTest(condition=condition):
                tmp = tempfile.TemporaryDirectory()
                root = Path(tmp.name)
                make_repo(root)
                result = ablation.apply(root, condition)
                after = snapshot(root)
                self.assertFalse(caches & set(after), condition)
                self.assertEqual(result["derived_removed"], 5)
                for data in after.values():
                    self.assertNotIn("18 h".encode(), data)
                tmp.cleanup()
        ablation.apply(self.root, "minus-rules")
        self.assertTrue(caches <= set(snapshot(self.root)))

    def test_placebo_keeps_paths_and_sizes_without_content(self):
        result = ablation.apply(self.root, "placebo-mesh")
        after = snapshot(self.root)
        caches = {r for r in self.before if r.startswith(".ai/.")}
        self.assertEqual(set(after), set(self.before) - caches)
        for rel in (".docs/features/core/demo.md", ".docs/features/core/demo.worklog.md"):
            self.assertEqual(len(after[rel]), len(self.before[rel]), rel)
            self.assertNotEqual(after[rel], self.before[rel], rel)
            text = after[rel].decode("ascii")
            self.assertTrue(text.startswith("Lorem ipsum"), rel)
            for word in ("Décision", "18 h", "étape"):
                self.assertNotIn(word, text)
        self.assertEqual(result["files"], 2)
        self.assert_untouched_except([".docs", *caches])

    def test_placebo_skill_stays_listed_with_inert_text(self):
        ablation.apply(self.root, "placebo-skills")
        after = snapshot(self.root)
        for rel in (".claude/skills/aic-demo/SKILL.md", ".agents/skills/aic-demo/SKILL.md"):
            data = after[rel]
            self.assertEqual(len(data), len(self.before[rel]))
            text = data.decode("utf-8")
            self.assertTrue(text.startswith("---\nname: aic-demo\ndescription: Lorem ipsum"), text)
            self.assertIn("\n---\n", text[4:])
            self.assertNotIn("marche à suivre", text)
            self.assertNotIn("Étapes réelles", text)
        self.assert_untouched_except([".claude/skills", ".agents/skills"])

    def test_minus_hooks_drops_declarations_only(self):
        result = ablation.apply(self.root, "minus-hooks")
        settings = json.loads((self.root / ".claude/settings.json").read_text(encoding="utf-8"))
        self.assertEqual(settings, {"outputStyle": "Style"})
        self.assertEqual(json.loads((self.root / ".codex/hooks.json").read_text(encoding="utf-8")), {})
        self.assertTrue((self.root / ".ai/scripts/reminder.sh").is_file())
        self.assertEqual(result, dict(result, files=2, commands=4))
        self.assert_untouched_except([".claude/settings.json", ".codex/hooks.json"])

    def test_without_strips_hook_declarations_left_without_scripts(self):
        # Condition `without` : `.ai/` supprimé, les déclarations suivent.
        shutil.rmtree(self.root / ".ai")
        self.assertTrue(ablation.check_wiring(self.root))
        result = ablation.strip_hooks(self.root)
        self.assertEqual(ablation.check_wiring(self.root), [])
        settings = json.loads((self.root / ".claude/settings.json").read_text(encoding="utf-8"))
        self.assertEqual(settings, {"outputStyle": "Style"})
        self.assertEqual(json.loads((self.root / ".codex/hooks.json").read_text(encoding="utf-8")), {})
        self.assertEqual(result, dict(result, files=2, commands=4, condition="without"))

    def test_placebo_hooks_keeps_declarations_inert(self):
        ablation.apply(self.root, "placebo-hooks")
        settings = json.loads((self.root / ".claude/settings.json").read_text(encoding="utf-8"))
        self.assertEqual(settings["outputStyle"], "Style")
        self.assertEqual(set(settings["hooks"]), set(SETTINGS["hooks"]))
        hooks = [h for groups in settings["hooks"].values() for g in groups for h in g["hooks"]]
        self.assertEqual({h["command"] for h in hooks}, {ablation.INERT_COMMAND})
        self.assertNotIn("statusMessage", json.dumps(settings))
        self.assertEqual(settings["hooks"]["PreToolUse"][0]["matcher"], "Bash")
        self.assertEqual(ablation.check_wiring(self.root), [])
        for rel in (".claude/settings.json", ".codex/hooks.json"):
            self.assertEqual(len((self.root / rel).read_bytes()), len(self.before[rel]), rel)

    def test_pilot_placebo_mesh_keeps_route_path_and_size(self):
        import pilot_case
        for case in pilot_case.CASES:
            seen = {}
            for condition in ("with", "placebo-mesh", "minus-mesh"):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp) / "work"
                    root.mkdir()
                    env = {"BENCH_WORKDIR": str(root), "BENCH_CONDITION": condition,
                           "BENCH_EVIDENCE_DIR": str(Path(tmp) / "evidence")}
                    with patch.dict(os.environ, env):
                        pilot_case.prepare(case)
                    seen[condition] = {rel: data for rel, data in snapshot(root).items() if rel.startswith(".docs/")}
            with self.subTest(case=case):
                self.assertTrue(seen["with"])
                self.assertEqual(seen["minus-mesh"], {})
                self.assertEqual(set(seen["placebo-mesh"]), set(seen["with"]))
                for rel, data in seen["with"].items():
                    self.assertEqual(len(seen["placebo-mesh"][rel]), len(data), rel)
                    self.assertNotIn(b"contract.md", seen["placebo-mesh"][rel])

    def test_symlinked_parent_outside_copy_is_refused(self):
        outside = tempfile.TemporaryDirectory()
        target = Path(outside.name) / "claude-reel"
        (target / "skills/aic-demo").mkdir(parents=True)
        (target / "skills/aic-demo/SKILL.md").write_text(SKILL, encoding="utf-8")
        import shutil
        shutil.rmtree(self.root / ".claude")
        (self.root / ".claude").symlink_to(target, target_is_directory=True)
        for condition in ("minus-skills", "placebo-skills"):
            with self.subTest(condition=condition):
                with self.assertRaises(ValueError):
                    ablation.apply(self.root, condition)
                self.assertEqual((target / "skills/aic-demo/SKILL.md").read_text(encoding="utf-8"), SKILL)
        outside.cleanup()

    def test_placebo_hooks_longer_than_original_is_refused(self):
        compact = '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":":"}]}]}}'
        (self.root / ".claude/settings.json").write_text(compact, encoding="utf-8")
        with self.assertRaises(ValueError):
            ablation.apply(self.root, "placebo-hooks")
        self.assertEqual((self.root / ".claude/settings.json").read_text(encoding="utf-8"), compact)

    def test_placebo_skill_keeps_invocation_metadata(self):
        repo = Path(__file__).resolve().parents[2]
        for rel in (".claude/skills/aic/SKILL.md", ".claude/skills/aic-onboard/SKILL.md"):
            original = (repo / rel).read_bytes()
            with self.subTest(skill=rel):
                self.assertIn(b"disable-model-invocation: true", original)
                placebo = ablation.placebo_bytes(original, "SKILL.md")
                self.assertEqual(len(placebo), len(original))
                head = placebo[:placebo.index(b"\n---\n", 3) + 5]
                for line in original[:original.index(b"\n---\n", 3)].split(b"\n")[1:]:
                    if line.startswith((b"name:", b"disable-model-invocation:", b"allowed-tools:")):
                        self.assertIn(line + b"\n", head)
                self.assertIn(b"description: Lorem ipsum", head)
        multiline = b"---\nname: x\ndescription: >\n  ligne une\n  ligne deux\nuser-invocable: false\n---\nCorps reel.\n"
        placebo = ablation.placebo_bytes(multiline, "SKILL.md")
        self.assertEqual(len(placebo), len(multiline))
        self.assertIn(b"user-invocable: false\n", placebo)
        self.assertNotIn(b"ligne", placebo)
        self.assertNotIn(b"Corps", placebo)
        windows = b"---\r\nname: x\r\ndescription: d\r\ndisable-model-invocation: true\r\n---\r\nCorps\r\n"
        with self.assertRaises(ValueError):
            ablation.placebo_bytes(windows, "SKILL.md")
        self.assertEqual(len(ablation.placebo_bytes(b"Sans en-tete.\n", "SKILL.md")), 14)

    def test_placebo_refuses_symlinks_minus_removes_them(self):
        skill = self.root / ".claude/skills/aic-demo/SKILL.md"
        internal = self.root / "src/skill-copy.md"
        internal.write_text(SKILL, encoding="utf-8")
        skill.unlink()
        skill.symlink_to(internal)
        linked_dir = self.root / ".agents/skills/linked"
        linked_dir.symlink_to(self.root / "src", target_is_directory=True)
        with self.assertRaises(ValueError):
            ablation.apply(self.root, "placebo-skills")
        self.assertEqual(internal.read_text(encoding="utf-8"), SKILL)
        ablation.apply(self.root, "minus-skills")
        self.assertFalse((self.root / ".claude/skills").exists())
        self.assertFalse((self.root / ".agents/skills").exists())
        self.assertEqual(internal.read_text(encoding="utf-8"), SKILL)
        self.assertTrue((self.root / "src/app.py").is_file())

    def test_symlinked_hook_settings_are_refused(self):
        outside = tempfile.TemporaryDirectory()
        real = Path(outside.name) / "settings.json"
        settings = self.root / ".claude/settings.json"
        real.write_bytes(settings.read_bytes())
        internal = self.root / ".claude/settings.real.json"
        internal.write_bytes(settings.read_bytes())
        for target in (real, internal):
            settings.unlink()
            settings.symlink_to(target)
            for condition in ("minus-hooks", "placebo-hooks"):
                with self.subTest(target=target.name, condition=condition):
                    with self.assertRaises(ValueError):
                        ablation.apply(self.root, condition)
                    self.assertEqual(target.read_bytes(), self.before[".claude/settings.json"])
            with self.assertRaises(ValueError):
                ablation.check_wiring(self.root)
        outside.cleanup()

    def test_wiring_check_reports_missing_script(self):
        (self.root / ".ai/scripts/guard.sh").unlink()
        missing = ablation.check_wiring(self.root)
        self.assertIn(".claude/settings.json: .ai/scripts/guard.sh", missing)
        self.assertIn(".codex/hooks.json: .ai/scripts/guard.sh", missing)

    def test_filler_is_exact_and_ascii(self):
        for size in (0, 1, 57, 1000, 4097):
            data = ablation.filler_bytes(size)
            self.assertEqual(len(data), size)
            data.decode("ascii")


if __name__ == "__main__":
    unittest.main(verbosity=1)
