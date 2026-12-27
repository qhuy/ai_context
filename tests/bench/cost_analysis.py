#!/usr/bin/env python3
"""Coût comparé de deux versions d'un dépôt passées dans un même lancement du banc.

Source-only, lecture seule. Premier usage : la mesure du lot 4 (gate
proportionnée), protocole dans `.docs/features/quality/allegement-regles-fin-de-tache.md`,
section « Protocole de la campagne du lot 4 ». Le lancement compare deux copies :
A (avant) et B (après), chacune en `with` et `without`. La comparaison principale
est `with` B − `with` A ; `without` B − `without` A sert de témoin de bruit.
Décision d'emplacement (règle utility-reuse) : fiche product/agent-efficacy-benchmark.

Usage :
    python3 tests/bench/cost_analysis.py <bundle> [--a-name aic-avant-lot4]
        [--b-name aic-apres-lot4] [--draws 10000] [--seed 42] > analyse.json

<bundle> est le dossier de preuves du banc (results.tsv et cells/*/agent.stderr.log).

Mesures, par essai :
- durée (`duration_seconds` du banc, plafonnée par le délai) ;
- jetons (`tokens_used`, compteur du CLI, absent quand l'essai est coupé) ;
- commandes : lignes du journal de l'agent qui commencent par `/bin/zsh -c`,
  séparées en avant et après la première écriture de `BENCH_RESULT.json`
  (bloc `apply patch` qui liste ce fichier, ou redirection shell vers lui) ;
- appels (pas lectures) de `check-baseline-regression.sh`,
  `tests/run-unit-tests.sh`, `check-review-evidence.sh`, `check-dogfood-drift.sh`,
  `check-text-hygiene.sh` et `aic.sh` : la commande est découpée comme le ferait
  le shell (guillemets respectés, `;`, `&&`, `||`, `|`, `(`, retour à la ligne, corps
  des documents `<<EOF` ignorés) ; le script doit être en position de commande ou
  premier argument de `bash`/`sh`/`zsh` (y compris dans `bash -c '…'`).
  `sed -n '/…check-baseline-regression.sh/p'` ne compte pas ;
- même règle pour tout `.ai/scripts/<nom>.sh` (total par script, et lancements des
  scripts `check-*` par essai) ;
- lecture de `quality-gate.md` : une commande de lecture (`sed`, `cat`, `nl`, `rg`…) qui
  prend ce fichier en argument (le motif d'un `rg` ou d'un `grep` ne compte pas) ;
- source de la première écriture du résultat : bloc `apply patch`, ou commande shell qui
  redirige vers `BENCH_RESULT.json` (`>`, `>>`, `tee`) ;
- appels conditionnels (derrière `&&`, `||`, dans un `if`, une boucle ou un corps de
  fonction) : un appel repéré n'est pas une exécution prouvée ;
- exécutions observées (`outcomes`) : lignes que les scripts suivis impriment eux-mêmes
  (`BASELINE:`, `REVIEW_EVIDENCE:`, issues de `check-dogfood-drift.sh` et de
  `check-text-hygiene.sh`), par libellé d'issue.

Intervalles : rééchantillonnage stratifié par exercice (on retire avec remise,
dans chaque exercice, autant d'essais qu'il y en a), moyenne des moyennes par
exercice, 10 000 tirages, graine 42, percentiles 2,5 et 97,5. Réussite : Wilson
par bras et Newcombe (méthode 10) pour les écarts. Descriptif : l'ordre aléatoire
des essais n'est pas apparié entre bras.
"""
from __future__ import annotations

import argparse
import csv
import json
import math
import random
import re
import shlex
import statistics
import sys
from collections import defaultdict
from pathlib import Path

Z = 1.959963984540054
SCRIPTS = {
    "check-baseline-regression": "check-baseline-regression.sh",
    "run-unit-tests": "run-unit-tests.sh",
    "check-review-evidence": "check-review-evidence.sh",
    "check-dogfood-drift": "check-dogfood-drift.sh",
    "check-text-hygiene": "check-text-hygiene.sh",
    "aic": "aic.sh",
}
SHELL_START = "/bin/zsh -c "
# Fin d'une commande : « <commande> in <dossier de travail> », sur la même ligne
# ou sur une ligne suivante quand la commande tient sur plusieurs lignes.
SHELL_END = re.compile(r"^(.*) in (/\S+)$")
MAX_COMMAND_LINES = 400
RESULT_FILES = {"BENCH_RESULT.json", "./BENCH_RESULT.json"}
GATE_DOC = "quality-gate.md"
# Commandes de lecture : la gate n'est « lue » que si elle est l'argument d'une d'elles.
READERS = {"sed", "cat", "nl", "head", "tail", "less", "more", "rg", "grep", "awk", "bat", "wc"}
SHELLS = {"bash", "sh", "zsh"}
KEYWORDS = {"if", "then", "else", "elif", "fi", "do", "done", "while", "until", "!", "{", "}", "time"}
WRAPPERS = {"env", "command", "exec", "nohup"}
ASSIGNMENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1")
OPERATOR_CHARS = set(";&|()\n")
REDIRECT_CHARS = set("<>&")


def strip_heredocs(text: str) -> str:
    """Retire le corps des documents en ligne (<<EOF … EOF) : ce sont des données."""
    out, terminator = [], None
    for line in text.split("\n"):
        if terminator is not None:
            if line.strip() == terminator:
                terminator = None
            continue
        out.append(line)
        match = HEREDOC.search(line)
        if match:
            terminator = match.group(2)
    return "\n".join(out)


def simple_commands(text: str) -> list[list[str]] | None:
    """Découpe un script shell en commandes simples, guillemets respectés.

    Rend None si le texte ne se découpe pas (guillemets non fermés). Chaque commande
    commence par l'opérateur qui la précède (« » pour la première), retiré par l'appelant.
    """
    # Le retour à la ligne hors guillemets sépare deux commandes ; dans des guillemets, il reste du texte.
    lexer = shlex.shlex(strip_heredocs(text), posix=True, punctuation_chars=";&|()<>\n")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    try:
        tokens = list(lexer)
    except ValueError:
        return None
    commands: list[list[str]] = [[""]]
    skip_next = False
    for token in tokens:
        if skip_next:
            skip_next = False
            continue
        if token and set(token) <= OPERATOR_CHARS:
            commands.append([token.strip("\n") or ";"])
        elif token and set(token) <= REDIRECT_CHARS:
            skip_next = True
        else:
            commands[-1].append(token)
    return [c for c in commands if len(c) > 1]


# Issues des contrôles, lues dans les sorties du journal (début de ligne, texte imprimé par
# le script lui-même ; un document lu par l'agent qui commencerait pareil serait compté aussi).
OUTCOMES = (
    ("check-review-evidence", re.compile(r"^REVIEW_EVIDENCE: (\S+)(?: reason=(\S+))?")),
    ("check-baseline-regression", re.compile(r"^BASELINE: (\S+)(?: reason=(\S+))?")),
    ("check-dogfood-drift", re.compile(r"^(?:✅ Runtime dogfood (aligné)|❌ (copier introuvable)|❌ (Drift détecté)|❌ (rendu Copier échoué))")),
    ("check-text-hygiene", re.compile(r"^(?:(✓) check-text-hygiene : \d+|(✗) check-text-hygiene : \d+|.*check-text-hygiene\.sh: line \d+: .*(Abort trap))")),
)


def outcome_label(match: re.Match[str]) -> str:
    parts = [g for g in match.groups() if g]
    return " ".join(parts) if parts else match.group(0)


CONDITIONAL_OPERATORS = {"&&", "||"}
CONDITIONAL_KEYWORDS = {"then", "else", "elif", "do"}


def launched_scripts(text: str, depth: int = 0) -> list[str] | None:
    """Chemins des scripts `.sh` appelés en position de commande (pas ceux qu'on lit).

    Présence syntaxique : un appel placé derrière `&&`, `||` ou dans un `if`/une boucle
    est compté même si la branche ne s'est pas exécutée (voir conditional_calls).
    """
    detail = script_calls(text, depth)
    return None if detail is None else [path for path, _ in detail]


def script_calls(text: str, depth: int = 0, inherited: bool = False) -> list[tuple[str, bool]] | None:
    """Comme launched_scripts, avec pour chaque appel s'il est conditionnel."""
    commands = simple_commands(text)
    if commands is None:
        return None
    found: list[tuple[str, bool]] = []
    block_depth = 0
    for command in commands:
        operator, words = command[0], command[1:]
        if words[0] in ("fi", "done", "}") and block_depth:
            block_depth -= 1
        # Corps de fonction « f() { … } » : défini, pas forcément appelé.
        function_body = operator.endswith(")") and words[0] == "{"
        conditional = (inherited or block_depth > 0 or function_body
                       or operator in CONDITIONAL_OPERATORS or words[0] in CONDITIONAL_KEYWORDS)
        if words[0] in ("if", "while", "until", "for") or function_body:
            block_depth += 1
        i = 0
        while i < len(words) and (words[i] in KEYWORDS or words[i] in WRAPPERS or ASSIGNMENT.match(words[i])):
            i += 1
        if i < len(words) and words[i] == "timeout":
            i += 1
            while i < len(words) and (words[i].startswith("-") or words[i][:1].isdigit()):
                i += 1
        if i >= len(words):
            continue
        head = words[i]
        if head.rsplit("/", 1)[-1] in SHELLS:
            args = words[i + 1:]
            j = 0
            while j < len(args) and args[j].startswith("-"):
                if not args[j].startswith("--") and "c" in args[j][1:]:
                    if j + 1 < len(args) and depth < 3:
                        inner = script_calls(args[j + 1], depth + 1, conditional)
                        found.extend(inner or [])
                    break
                j += 1
            else:
                if j < len(args) and args[j].endswith(".sh"):
                    found.append((args[j], conditional))
        elif head.endswith(".sh"):
            found.append((head, conditional))
    return found


def command_words(words: list[str]) -> list[str]:
    """Mots d'une commande simple sans mots-clés, affectations ni enveloppes en tête."""
    i = 0
    while i < len(words) and (words[i] in KEYWORDS or words[i] in WRAPPERS or ASSIGNMENT.match(words[i])):
        i += 1
    return words[i:]


def shell_writes_result(text: str) -> bool:
    """Vrai si une commande redirige vers BENCH_RESULT.json (`>`, `>>`) ou l'écrit avec `tee`.

    Une écriture faite par un programme (Python dans un document `<<EOF`) n'est pas vue.
    """
    lexer = shlex.shlex(strip_heredocs(text), posix=True, punctuation_chars=";&|()<>\n")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    try:
        tokens = list(lexer)
    except ValueError:
        return False
    for i, token in enumerate(tokens[:-1]):
        if token in (">", ">>", ">|", "&>") and tokens[i + 1] in RESULT_FILES:
            return True
    for command in simple_commands(text) or []:
        words = command_words(command[1:])
        if words and words[0] == "tee" and any(w in RESULT_FILES for w in words[1:]):
            return True
    return False


def reads_gate_doc(text: str) -> bool:
    """Vrai si une commande de lecture prend quality-gate.md en argument."""
    for command in simple_commands(text) or []:
        words = command_words(command[1:])
        if not words or words[0] not in READERS:
            continue
        args = words[1:]
        if words[0] in ("rg", "grep", "awk", "sed"):
            # Premier argument hors option = motif ou programme, pas un fichier lu.
            first = next((k for k, w in enumerate(args) if not w.startswith("-")), None)
            if first is not None:
                args = args[:first] + args[first + 1:]
        if any(w.endswith(GATE_DOC) and not w.startswith("-") for w in args):
            return True
    return False


def shell_argument(raw: str) -> str:
    """La ligne du journal est « /bin/zsh -c <argument cité> » : rend le script, guillemets retirés."""
    try:
        words = shlex.split(raw)
    except ValueError:
        return raw
    return words[0] if len(words) == 1 else raw


def script_key(path: str) -> str | None:
    name = path.rsplit("/", 1)[-1]
    for key, script in SCRIPTS.items():
        if name == script:
            return key
    return None


def ai_script_name(path: str) -> str | None:
    clean = path[2:] if path.startswith("./") else path
    if clean.startswith(".ai/scripts/") and clean.count("/") == 2:
        return clean[len(".ai/scripts/"):-len(".sh")]
    return None


def strip_outer_quotes(command: str) -> str:
    command = command.strip()
    if len(command) >= 2 and command[0] == command[-1] and command[0] in "'\"":
        return command[1:-1]
    return command


def parse_log(path: Path) -> dict:
    """Compte les commandes et les lancements dans un journal agent.stderr.log."""
    if not path.is_file():
        return {"log_found": False}
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    commands: list[tuple[int, str]] = []
    raws: list[str] = []
    write_source: str | None = None
    first_write: int | None = None
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith(SHELL_START):
            start, parts, j = i, [line[len(SHELL_START):]], i
            while not SHELL_END.match(parts[-1]) and j + 1 < len(lines) and j - start < MAX_COMMAND_LINES:
                j += 1
                parts.append(lines[j])
            end = SHELL_END.match(parts[-1])
            if end:
                parts[-1] = end.group(1)
            raw = "\n".join(parts)
            inner = strip_outer_quotes(raw)
            commands.append((start, inner))
            raws.append(raw)
            if first_write is None and shell_writes_result(shell_argument(raw)):
                first_write, write_source = start, "shell"
            i = j + 1
            continue
        elif line == "patch: completed" and first_write is None:
            j = i + 1
            while j < len(lines) and lines[j].startswith("/"):
                if lines[j].endswith("/BENCH_RESULT.json"):
                    first_write, write_source = i, "patch"
                    break
                j += 1
        i += 1
    launches = {key: 0 for key in SCRIPTS}
    ai_scripts: dict[str, int] = defaultdict(int)
    reuse = 0
    parse_failures = 0
    conditional_calls = 0
    for raw in raws:
        calls = script_calls(shell_argument(raw))
        if calls is None:
            parse_failures += 1
            continue
        for path, conditional in calls:
            if conditional and script_key(path) is not None:
                conditional_calls += 1
            name = ai_script_name(path)
            if name:
                ai_scripts[name] += 1
            key = script_key(path)
            if key:
                launches[key] += 1
                if key == "check-baseline-regression" and "--reuse" in raw:
                    reuse += 1
    before = sum(1 for idx, _ in commands if first_write is None or idx < first_write)
    exec_markers = sum(1 for line in lines if line == "exec")
    outcomes: dict[str, dict[str, int]] = {}
    for line in lines:
        for key, regex in OUTCOMES:
            match = regex.match(line)
            if match:
                bucket = outcomes.setdefault(key, {})
                label = outcome_label(match)
                bucket[label] = bucket.get(label, 0) + 1
    return {
        "log_found": True,
        "commands": len(commands),
        "exec_markers": exec_markers,
        "commands_before_result": before,
        "commands_after_result": len(commands) - before,
        "result_written": first_write is not None,
        "launches": launches,
        "baseline_reuse_launches": reuse,
        "unparsed_commands": parse_failures,
        "conditional_calls": conditional_calls,
        "outcomes": outcomes,
        "ai_script_launches": dict(sorted(ai_scripts.items())),
        "check_script_launches": sum(v for k, v in ai_scripts.items() if k.startswith("check-")),
        "reads_quality_gate_doc": any(reads_gate_doc(shell_argument(raw)) for raw in raws),
        "result_write_source": write_source,
    }


def wilson(k: int, n: int) -> tuple[float | None, float | None]:
    if n == 0:
        return (None, None)
    p = k / n
    den = 1 + Z * Z / n
    centre = (p + Z * Z / (2 * n)) / den
    half = Z * math.sqrt(p * (1 - p) / n + Z * Z / (4 * n * n)) / den
    return (max(0.0, centre - half), min(1.0, centre + half))


def newcombe(k1: int, n1: int, k2: int, n2: int) -> tuple[float, float, float]:
    p1, p2 = k1 / n1, k2 / n2
    l1, u1 = wilson(k1, n1)
    l2, u2 = wilson(k2, n2)
    d = p1 - p2
    return d, d - math.sqrt((p1 - l1) ** 2 + (u2 - p2) ** 2), d + math.sqrt((u1 - p1) ** 2 + (p2 - l2) ** 2)


def strat_mean(groups: dict[str, list[float]]) -> float | None:
    means = [statistics.mean(v) for v in groups.values() if v]
    return statistics.mean(means) if means else None


def strat_median(groups: dict[str, list[float]]) -> float | None:
    pooled = [x for v in groups.values() for x in v]
    return statistics.median(pooled) if pooled else None


def bootstrap(b: dict[str, list[float]], a: dict[str, list[float]], draws: int, rng: random.Random) -> dict:
    tasks = sorted(t for t in set(a) | set(b) if a.get(t) and b.get(t))
    a_s = {t: a[t] for t in tasks}
    b_s = {t: b[t] for t in tasks}
    if not tasks:
        return {"mean_diff": None, "mean_ci95": [None, None], "median_diff": None, "median_ci95": [None, None]}
    mean_diffs, median_diffs = [], []
    for _ in range(draws):
        ra = {t: [rng.choice(v) for _ in v] for t, v in a_s.items()}
        rb = {t: [rng.choice(v) for _ in v] for t, v in b_s.items()}
        mean_diffs.append(strat_mean(rb) - strat_mean(ra))
        median_diffs.append(strat_median(rb) - strat_median(ra))

    def pct(values: list[float], q: float) -> float:
        values = sorted(values)
        pos = q * (len(values) - 1)
        lo, hi = math.floor(pos), math.ceil(pos)
        return values[lo] + (values[hi] - values[lo]) * (pos - lo)

    return {
        "strata": tasks,
        "mean_diff": strat_mean(b_s) - strat_mean(a_s),
        "mean_ci95": [pct(mean_diffs, 0.025), pct(mean_diffs, 0.975)],
        "median_diff": strat_median(b_s) - strat_median(a_s),
        "median_ci95": [pct(median_diffs, 0.025), pct(median_diffs, 0.975)],
    }


def number(value: str) -> float | None:
    if value in (None, "", "NA"):
        return None
    return float(value.replace(" ", ""))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--a-name", default="aic-avant-lot4")
    parser.add_argument("--b-name", default="aic-apres-lot4")
    parser.add_argument("--draws", type=int, default=10000)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    bundle = args.bundle.resolve()
    rows = list(csv.DictReader((bundle / "results.tsv").open(), delimiter="\t"))
    arm_of = {args.a_name: "A", args.b_name: "B"}
    cells = []
    for row in rows:
        arm = arm_of.get(row["repo_name"])
        if arm is None:
            raise SystemExit(f"dépôt inattendu dans results.tsv : {row['repo_name']}")
        ref = row["stderr_log"]
        # Les chemins du TSV sont relatifs à la racine du harnais : on les ramène au bundle.
        local = bundle / ref[ref.index("cells/"):] if "cells/" in ref else bundle / ref
        log = next((p for p in (local, bundle.parent / ref, bundle / ref) if p.is_file()), local)
        parsed = parse_log(log)
        cells.append({
            "arm": f"{row['condition']} {arm}",
            "task": row["task_id"],
            "run": int(row["run_index"]),
            "success": row["success"] in ("1", "true", "True"),
            "failure_kind": row["failure_kind"],
            "duration": number(row["duration_seconds"]),
            "tokens": number(row["tokens_used"]),
            **parsed,
        })

    out: dict = {
        "bundle_cells": len(cells),
        "method": {
            "bootstrap": f"stratifié par exercice, {args.draws} tirages, graine {args.seed}, moyenne des moyennes par exercice",
            "success_ci": "Wilson 95 % ; écarts : Newcombe méthode 10",
            "commands": "lignes '/bin/zsh -c' de agent.stderr.log",
        },
        "arms": {},
        "deltas": {},
        "cells": cells,
    }
    by_arm: dict[str, list[dict]] = defaultdict(list)
    for cell in cells:
        by_arm[cell["arm"]].append(cell)

    metrics = ("duration", "tokens", "commands", "commands_before_result", "commands_after_result",
               "check_script_launches")
    for arm, cs in sorted(by_arm.items()):
        k, n = sum(c["success"] for c in cs), len(cs)
        lo, hi = wilson(k, n)
        kinds: dict[str, int] = defaultdict(int)
        for c in cs:
            kinds[c["failure_kind"]] += 1
        summary = {"n": n, "success": k, "rate": k / n, "wilson95": [lo, hi], "failure_kinds": dict(kinds),
                   "logs_missing": sum(not c.get("log_found") for c in cs),
                   "result_not_written": sum(c.get("log_found") and not c.get("result_written") for c in cs),
                   "result_write_source": dict(sorted(
                       {src: sum(c.get("result_write_source") == src for c in cs)
                        for src in ("patch", "shell")}.items()))}
        for m in metrics:
            vals = [c[m] for c in cs if c.get(m) is not None]
            summary[m] = {"n": len(vals), "mean": statistics.mean(vals) if vals else None,
                          "median": statistics.median(vals) if vals else None}
        launches = {}
        for key in SCRIPTS:
            counts = [c["launches"][key] for c in cs if c.get("log_found")]
            launches[key] = {"cells_with_launch": sum(x > 0 for x in counts), "total_launches": sum(counts)}
        summary["launches"] = launches
        summary["baseline_reuse_launches"] = sum(c.get("baseline_reuse_launches", 0) for c in cs)
        summary["conditional_calls"] = sum(c.get("conditional_calls", 0) for c in cs)
        outcome_cells: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
        for c in cs:
            for key, labels in c.get("outcomes", {}).items():
                for label in labels:
                    outcome_cells[key][label] += 1
        summary["cells_with_outcome"] = {k: dict(sorted(v.items())) for k, v in sorted(outcome_cells.items())}
        summary["unparsed_commands"] = sum(c.get("unparsed_commands", 0) for c in cs)
        summary["cells_reading_quality_gate_doc"] = sum(bool(c.get("reads_quality_gate_doc")) for c in cs)
        summary["cells_with_check_script_launch"] = sum(c.get("check_script_launches", 0) > 0 for c in cs)
        totals: dict[str, int] = defaultdict(int)
        for c in cs:
            for name, count in c.get("ai_script_launches", {}).items():
                totals[name] += count
        summary["ai_script_launches_total"] = dict(sorted(totals.items(), key=lambda kv: (-kv[1], kv[0])))
        by_task_launch: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
        for c in cs:
            if c.get("log_found"):
                for key in ("check-baseline-regression", "check-review-evidence", "check-dogfood-drift"):
                    by_task_launch[c["task"]][key] += c["launches"][key] > 0
        summary["cells_with_launch_by_task"] = {t: dict(v) for t, v in sorted(by_task_launch.items())}
        by_task: dict[str, list[int]] = defaultdict(lambda: [0, 0])
        for c in cs:
            by_task[c["task"]][1] += 1
            by_task[c["task"]][0] += c["success"]
        summary["success_by_task"] = {t: f"{v[0]}/{v[1]}" for t, v in sorted(by_task.items())}
        dur_by_task: dict[str, list[float]] = defaultdict(list)
        for c in cs:
            if c["duration"] is not None:
                dur_by_task[c["task"]].append(c["duration"])
        summary["duration_mean_by_task"] = {t: statistics.mean(v) for t, v in sorted(dur_by_task.items())}
        out["arms"][arm] = summary

    rng = random.Random(args.seed)
    for label, b_arm, a_arm in (("with B - with A", "with B", "with A"),
                                ("without B - without A", "without B", "without A")):
        if b_arm not in by_arm or a_arm not in by_arm:
            continue
        delta = {}
        for m in metrics:
            groups = {}
            for side, arm in (("b", b_arm), ("a", a_arm)):
                g: dict[str, list[float]] = defaultdict(list)
                for c in by_arm[arm]:
                    if c.get(m) is not None:
                        g[c["task"]].append(c[m])
                groups[side] = g
            delta[m] = bootstrap(groups["b"], groups["a"], args.draws, rng)
        sb, sa = out["arms"][b_arm], out["arms"][a_arm]
        d, lo, hi = newcombe(sb["success"], sb["n"], sa["success"], sa["n"])
        delta["success_points"] = {"diff": 100 * d, "ci95": [100 * lo, 100 * hi]}
        out["deltas"][label] = delta

    json.dump(out, sys.stdout, indent=2, ensure_ascii=False)
    print()
    return 0


if __name__ == "__main__":
    sys.exit(main())
