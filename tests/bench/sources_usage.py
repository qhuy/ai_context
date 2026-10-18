#!/usr/bin/env python3
"""Mesure, sur les sessions réelles, sur quoi s'appuient les réponses des agents.

Outil source-only, en lecture seule, bibliothèque standard uniquement.

Depuis le 2026-10-18, la consigne AI Context demande qu'une réponse fondée sur le
projet porte une ligne « Sources : » (fin de réponse, ou juste avant une ligne
finale imposée comme `VERDICT:`) qui distingue fiches, code/fichiers lus et
commandes exécutées. Cet outil compte, sans jamais restituer de contenu, combien
de réponses portent cette ligne et ce qu'elle cite.

Entrées
  - Claude Code : <claude-root>/*/*.jsonl (défaut ~/.claude/projects).
  - Codex       : <codex-root>/**/*.jsonl (défaut ~/.codex/sessions).

Définition d'une « réponse »
  - Claude : un transcript écrit un bloc par ligne (texte, appel d'outil, ...).
    Un tour commence à un vrai message utilisateur (texte, pas un résultat
    d'outil) et finit au suivant ou à la fin du fichier. La réponse du tour est
    le dernier bloc texte d'un message assistant du tour, à condition qu'aucun
    appel d'outil ne le suive (sinon le tour a été interrompu : ce n'est pas une
    réponse finale). Les sous-agents sont comptés à part (voir Populations).
  - Codex : un tour va de `task_started` au suivant. La réponse est le dernier
    message assistant du tour dont la phase n'est pas `commentary` (repli :
    `last_agent_message` de `task_complete`).
  - La ligne « Sources : » doit terminer la réponse : seules ses lignes de
    continuation, des lignes vides et les fins imposées (une ligne `VERDICT:`,
    une ligne « Modèle conseillé pour la suite ») peuvent la suivre ; sinon la réponse est comptée sans Sources.
  - « Que du code » = code cité, ni fiche ni commande. Sous `docs/features/`,
    seul un identifiant sans extension ou un fichier `.md` est une fiche.
  - Date : horodatage de la ligne de la réponse (UTC), comparé à --since.

Populations (séparées, jamais mélangées par défaut)
  - « sessions utilisateur » : sessions interactives ouvertes par un développeur.
  - « hors sessions utilisateur » : sous-agents, évaluateurs automatiques
    (ex. guardian_review) et exécutions non interactives, avec le détail par motif.
  - Codex : première ligne `session_meta` ; hors utilisateur si
    `payload.thread_source` n'est pas `user` (motif = cette valeur), ou si
    `payload.originator` vaut `codex_exec` (motif `exec`, `codex exec`). L'origine
    `Codex Desktop` avec `source: exec` reste une session utilisateur.
  - Claude : les transcripts de sous-agents (`<projet>/<session>/subagents/**/*.jsonl`)
    et les lignes `isSidechain` forment des tours à part, de motif `subagent` ;
    champ `entrypoint` des lignes ; `sdk-*` (ex. `sdk-cli`, mode
    non interactif `claude -p` ou SDK) est hors utilisateur ; `cli` et
    `claude-desktop` sont des sessions utilisateur. Limite : `sdk-cli` couvre
    aussi des routines/scripts, sans distinction possible dans le transcript ;
    un transcript sans `entrypoint` est compté comme session utilisateur.
  - `--all-sources` ajoute un agrégat « ensemble » des deux populations.

Sortie : uniquement des compteurs agrégés par outil, population et projet (dernier
segment du dossier de travail). Aucun texte de transcript n'est affiché.
Aucun fichier n'est écrit ; le code retour est 0 même sans donnée.
"""
import argparse
import datetime
import json
import re
import sys
from pathlib import Path

DEFAULT_SINCE = "2026-10-18"
COUNT_KEYS = ("responses", "with_sources", "fiche", "code", "command", "code_only", "no_fiche")

# Scopes de fiches du dépôt ; extensibles via --scope pour les projets consommateurs.
BASE_SCOPES = ("core", "quality", "workflow", "product")

SOURCES_RE = re.compile(r"^\s*(?:[-*>]\s*)*(?:\*\*|__)?\s*Sources?\s*(?:\*\*|__)?\s*:", re.I)
CONT_RE = re.compile(r"^(?:\s{2,}|\s*[-*]\s)\S")
VERDICT_RE = re.compile(r"^\s*(?:\*\*)?VERDICT\s*:", re.I)
MODEL_RE = re.compile(r"^\s*(?:[-*>]\s*)*(?:\*\*|__)?\s*Modèle conseillé pour la suite", re.I)
CODE_EXTS = (
    "sh|bash|zsh|py|md|json|jsonl|yml|yaml|toml|ts|tsx|js|jsx|mjs|cjs|php|java|kt|swift|go|rs|"
    "rb|c|h|cpp|cs|css|scss|html|sql|txt|xml|ini|cfg|jinja|lock|tsv|csv|twig|vue|gradle|env|"
    "tf|properties|razor|cshtml|vb|ps1|bat|dockerfile"
)
FILE_RE = re.compile(r"(?<![\w/.-])(?:[\w.@+-]+/)*[\w.@+-]*\w\.(?:%s)(?![\w-])" % CODE_EXTS, re.I)
PATHLINE_RE = re.compile(r"(?<![\w/.-])(?:[\w.@+-]+/)+[\w.@+-]+:\d+")
FEATURE_PATH_RE = re.compile(r"(?<![\w-])\.?docs/features/[\w./-]+")
BACKTICK_RE = re.compile(r"`([^`\n]+)`")
COMMANDS = {
    "git", "rg", "grep", "egrep", "bash", "sh", "zsh", "python", "python3", "pytest", "unittest",
    "npm", "npx", "pnpm", "yarn", "node", "make", "php", "composer", "ls", "cat", "sed", "awk",
    "find", "jq", "curl", "docker", "cargo", "go", "dotnet", "gh", "copier", "codex", "claude",
    "wc", "head", "tail", "diff", "tf", "tfvc", "mvn", "gradle", "swift", "xcodebuild", "shellcheck",
    "ruby", "bundle", "pip", "pip3", "uv", "time", "env", "sort", "xargs", "test", "stat", "cd",
}
COMMAND_WORD_RE = re.compile(r"(?<!aucune )(?<!sans )(?<!aucun )\bcommandes?\b", re.I)
NO_FICHE_RE = re.compile(r"aucune\s+fiche", re.I)


def project_label(cwd):
    """Dernier segment du cwd ; sans cwd, « inconnu » (le nom du dossier Claude
    encode le chemin complet et ne doit jamais être publié)."""
    if cwd:
        name = Path(str(cwd).rstrip("/")).name
        if name:
            return name
    return "inconnu"


def response_date(ts):
    """Date UTC d'un horodatage ISO 8601, ou None s'il est absent ou invalide."""
    if not isinstance(ts, str) or not ts:
        return None
    try:
        moment = datetime.datetime.fromisoformat(ts.replace("Z", "+00:00"))
    except ValueError:
        return None
    if moment.tzinfo is not None:
        moment = moment.astimezone(datetime.timezone.utc)
    return moment.date()


def sources_text(text):
    """Texte de la dernière ligne « Sources : » (et ses lignes de continuation).

    Le bloc doit terminer la réponse : après lui, seulement des lignes vides et les
    fins imposées, chacune au plus une fois, dans n'importe quel ordre : ligne
    `VERDICT:` et ligne « Modèle conseillé pour la suite ». Sinon la réponse est comptée sans Sources.
    """
    lines = text.splitlines()
    start = None
    for i, line in enumerate(lines):
        if SOURCES_RE.match(line):
            start = i
    if start is None:
        return None
    parts = [SOURCES_RE.sub("", lines[start], count=1)]
    end = start + 1
    while end < len(lines) and lines[end].strip() and not VERDICT_RE.match(lines[end]) \
            and not MODEL_RE.match(lines[end]) and CONT_RE.match(lines[end]):
        parts.append(lines[end])
        end += 1
    tail = [line for line in lines[end:] if line.strip()]
    kinds = []
    for line in tail:
        if VERDICT_RE.match(line):
            kinds.append("verdict")
        elif MODEL_RE.match(line):
            kinds.append("model")
        else:
            return None
    if len(set(kinds)) != len(kinds):
        return None
    return "\n".join(parts)


def classify(src, scopes):
    """Retourne (fiche, code, commande, aucune_fiche) pour le texte d'une ligne Sources."""
    no_fiche = bool(NO_FICHE_RE.search(src))
    command = False

    def take_command(match):
        # Segment entre accents graves dont le premier mot est un exécutable.
        nonlocal command
        words = match.group(1).strip().lstrip("$ ").split()
        if words and (words[0] in COMMANDS or words[0].startswith("./")):
            command = True
            return " "
        return match.group(0)

    work = BACKTICK_RE.sub(take_command, src)
    if not command and COMMAND_WORD_RE.search(work):
        command = True
    fiche = False
    def take_feature_path(match):
        nonlocal fiche
        base = match.group(0).rstrip(".-/").rsplit("/", 1)[-1]
        if "." in base and not base.endswith(".md"):
            return match.group(0)  # .py, .json... : du code, pas une fiche
        fiche = True
        return " "

    work = FEATURE_PATH_RE.sub(take_feature_path, work)
    scope_re = re.compile(
        r"(?<![\w/.-])(?:%s)/[a-z0-9][\w-]*(?:\.worklog)?(?:\.md)?(?![\w/])(?!\.[A-Za-z0-9])(?!:\d)"
        % "|".join(re.escape(s) for s in sorted(scopes)),
    )
    if scope_re.search(work):
        fiche = True
        work = scope_re.sub(" ", work)
    code = bool(PATHLINE_RE.search(work) or FILE_RE.search(work))
    return fiche, code, command, no_fiche


def analyse(text, scopes):
    src = sources_text(text)
    if src is None:
        return None
    return classify(src, scopes)


# --- Lecture des transcripts -------------------------------------------------

def read_lines(path, stats):
    try:
        handle = open(path, "r", encoding="utf-8", errors="replace")
    except OSError:
        stats["ignored_files"] += 1
        return
    with handle:
        for raw in handle:
            raw = raw.strip()
            if not raw:
                continue
            try:
                obj = json.loads(raw)
            except ValueError:
                stats["ignored_lines"] += 1
                continue
            if not isinstance(obj, dict):
                stats["ignored_lines"] += 1
                continue
            yield obj


def claude_responses(path, stats, subagent_file=False):
    """Génère (horodatage, cwd, texte, motif) pour chaque réponse finale d'un transcript Claude.

    Les lignes `isSidechain` et les fichiers des dossiers `subagents` forment des
    tours à part, de motif `subagent`.
    """
    cwd = None
    entry = None
    # état par flux : [ts, cwd, text, tool_after, reason] du dernier texte du tour
    last = {False: None, True: None}

    def flush(side):
        item = last[side]
        if item and not item[3]:
            return (item[0], item[1], item[2], item[4])
        return None

    for obj in read_lines(path, stats):
        if isinstance(obj.get("cwd"), str):
            cwd = obj["cwd"]
        if isinstance(obj.get("entrypoint"), str):
            entry = obj["entrypoint"]
        kind = obj.get("type")
        if kind not in ("user", "assistant"):
            continue
        side = subagent_file or obj.get("isSidechain") is True
        msg = obj.get("message")
        if not isinstance(msg, dict):
            stats["ignored_lines"] += 1
            continue
        content = msg.get("content")
        if kind == "user":
            if obj.get("isMeta"):
                continue
            real = isinstance(content, str) or (
                isinstance(content, list)
                and not any(isinstance(b, dict) and b.get("type") == "tool_result" for b in content)
            )
            if real:
                done = flush(side)
                last[side] = None
                if done:
                    yield done
            continue
        if msg.get("model") == "<synthetic>":
            continue
        if isinstance(content, str):
            content = [{"type": "text", "text": content}]
        if not isinstance(content, list):
            stats["ignored_lines"] += 1
            continue
        for block in content:
            if not isinstance(block, dict):
                continue
            if block.get("type") == "text" and isinstance(block.get("text"), str):
                if block["text"].strip():
                    if side:
                        reason = "subagent"
                    elif entry and entry.startswith("sdk"):
                        reason = "entrypoint:%s" % entry
                    else:
                        reason = None
                    last[side] = [str(obj.get("timestamp") or ""), cwd, block["text"], False, reason]
            elif block.get("type") == "tool_use" and last[side]:
                last[side][3] = True
    for side in (False, True):
        done = flush(side)
        if done:
            yield done


def codex_reason(meta):
    """None pour une session utilisateur interactive, sinon le motif d'exclusion."""
    origin = meta.get("thread_source")
    if isinstance(origin, str) and origin != "user":
        return origin
    if meta.get("originator") == "codex_exec":
        return "exec"
    return None


def codex_responses(path, stats):
    """Génère (horodatage, cwd, texte) pour chaque réponse finale d'un rollout Codex."""
    cwd = None
    reason = None
    last = None  # (ts, text)
    fallback = None

    def flush():
        pick = last or fallback
        return (pick[0], cwd, pick[1], reason) if pick else None

    for obj in read_lines(path, stats):
        payload = obj.get("payload")
        if not isinstance(payload, dict):
            if obj.get("type") not in ("token_usage_record", "world_state"):
                stats["ignored_lines"] += 1
            continue
        kind, sub = obj.get("type"), payload.get("type")
        ts = str(obj.get("timestamp") or "")
        if kind == "session_meta":
            if isinstance(payload.get("cwd"), str):
                cwd = payload["cwd"]
            reason = codex_reason(payload)
        elif kind == "turn_context" and cwd is None and isinstance(payload.get("cwd"), str):
            cwd = payload["cwd"]
        elif kind == "event_msg" and sub == "task_started":
            done = flush()
            last = fallback = None
            if done:
                yield done
        elif kind == "event_msg" and sub == "task_complete":
            text = payload.get("last_agent_message")
            if isinstance(text, str) and text.strip():
                fallback = (ts, text)
        elif kind == "response_item" and sub == "message" and payload.get("role") == "assistant":
            if payload.get("phase") == "commentary":
                continue
            content = payload.get("content")
            if not isinstance(content, list):
                stats["ignored_lines"] += 1
                continue
            text = "".join(
                b.get("text", "") for b in content
                if isinstance(b, dict) and isinstance(b.get("text"), str)
            )
            if text.strip():
                last = (ts, text)
    done = flush()
    if done:
        yield done


def iter_files(tool, root):
    """Génère (chemin, dossier projet, transcript de sous-agent ?)."""
    root = Path(root).expanduser()
    if not root.is_dir():
        return
    try:
        if tool == "claude":
            found = {p: False for p in root.glob("*/*.jsonl")}
            for p in root.glob("*/*/subagents/**/*.jsonl"):
                found[p] = True
            for path in sorted(found):
                if path.is_file():
                    yield path, path.relative_to(root).parts[0], found[path]
        else:
            for path in sorted(root.glob("**/*.jsonl")):
                if path.is_file():
                    yield path, "", False
    except OSError:
        return


def new_tool():
    return {"user": {}, "hors_user": {}, "all": {}, "reasons": {}}


def empty_counts():
    return {k: 0 for k in COUNT_KEYS}


def collect(args):
    scopes = set(BASE_SCOPES) | {s for s in (args.scope or "").split(",") if s}
    stats = {"ignored_lines": 0, "ignored_files": 0, "ignored_timestamps": 0, "files": 0}
    since = datetime.date.fromisoformat(args.since)
    result = {"claude": new_tool(), "codex": new_tool()}
    needle = (args.project or "").lower()
    for tool, root, reader in (
        ("claude", args.claude_root, claude_responses),
        ("codex", args.codex_root, codex_responses),
    ):
        for path, folder, sub in iter_files(tool, root):
            stats["files"] += 1
            readed = reader(path, stats, sub) if tool == "claude" else reader(path, stats)
            for ts, cwd, text, reason in readed:
                day = response_date(ts)
                if day is None:
                    stats["ignored_timestamps"] += 1
                    continue
                if day < since:
                    continue
                if needle and needle not in ((cwd or "") + "\n" + folder).lower():
                    continue
                label = project_label(cwd)
                found = analyse(text, scopes)
                groups = ["hors_user" if reason else "user"]
                if args.all_sources:
                    groups.append("all")
                for group in groups:
                    counts = result[tool][group].setdefault(label, empty_counts())
                    counts["responses"] += 1
                    if found is not None:
                        fiche, code, command, no_fiche = found
                        counts["with_sources"] += 1
                        counts["fiche"] += fiche
                        counts["code"] += code
                        counts["command"] += command
                        counts["code_only"] += bool(code and not fiche and not command)
                        counts["no_fiche"] += no_fiche
                if reason:
                    reasons = result[tool]["reasons"]
                    reasons[reason] = reasons.get(reason, 0) + 1
    return result, stats


def total(projects):
    out = empty_counts()
    for counts in projects.values():
        for k in COUNT_KEYS:
            out[k] += counts[k]
    return out


LABELS = (
    ("responses", "réponses"),
    ("with_sources", "avec ligne Sources"),
    ("fiche", "citent au moins une fiche"),
    ("code", "citent du code ou des fichiers"),
    ("command", "citent une commande"),
    ("code_only", "ne citent que du code (pas de fiche)"),
    ("no_fiche", "déclarent « aucune fiche »"),
)


def render_counts(counts, indent):
    return "\n".join("%s%s : %d" % (indent, label, counts[key]) for key, label in LABELS)


SECTIONS = (
    ("user", "Sessions utilisateur"),
    ("hors_user", "Hors sessions utilisateur (sous-agents, évaluateurs, exécutions non interactives)"),
    ("all", "Ensemble (--all-sources)"),
)


def render_text(result, stats, args):
    lines = ["Mesure des sources citées — réponses depuis le %s" % args.since]
    if args.project:
        lines.append("Filtre projet : %s" % args.project)
    for tool in ("claude", "codex"):
        lines.append("")
        lines.append("== %s ==" % tool)
        for key, title in SECTIONS:
            if key == "all" and not args.all_sources:
                continue
            projects = result[tool][key]
            lines.append("")
            lines.append("  %s" % title)
            if not projects:
                lines.append("    aucune réponse")
                continue
            if key == "hors_user":
                reasons = result[tool]["reasons"]
                lines.append("    Motifs : " + ", ".join(
                    "%s=%d" % (r, reasons[r]) for r in sorted(reasons)))
            lines.append("    Total")
            lines.append(render_counts(total(projects), "      "))
            for name in sorted(projects):
                lines.append("    Projet %s" % name)
                lines.append(render_counts(projects[name], "      "))
    lines.append("")
    lines.append(
        "Fichiers lus : %d ; lignes ignorées : %d ; horodatages absents ou invalides ignorés : %d ;"
        " fichiers illisibles : %d"
        % (stats["files"], stats["ignored_lines"], stats["ignored_timestamps"], stats["ignored_files"])
    )
    return "\n".join(lines)


def render_json(result, stats, args):
    tools = {}
    for tool in ("claude", "codex"):
        entry = {"reasons": result[tool]["reasons"]}
        for key in ("user", "hors_user") + (("all",) if args.all_sources else ()):
            entry[key] = {"total": total(result[tool][key]), "projects": result[tool][key]}
        tools[tool] = entry
    data = {
        "since": args.since,
        "project_filter": args.project or None,
        "all_sources": bool(args.all_sources),
        "files": stats["files"],
        "ignored_lines": stats["ignored_lines"],
        "ignored_files": stats["ignored_files"],
        "ignored_timestamps": stats["ignored_timestamps"],
        "tools": tools,
    }
    return json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True)


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--claude-root", default="~/.claude/projects")
    parser.add_argument("--codex-root", default="~/.codex/sessions")
    parser.add_argument("--since", default=DEFAULT_SINCE, help="AAAA-MM-JJ (défaut %s)" % DEFAULT_SINCE)
    parser.add_argument("--project", help="motif cherché dans le chemin du projet / cwd")
    parser.add_argument("--format", choices=("text", "json"), default="text")
    parser.add_argument("--all-sources", action="store_true",
                        help="ajoute un agrégat « ensemble » (sessions utilisateur + hors utilisateur)")
    parser.add_argument("--scope", help="scopes de fiches supplémentaires, séparés par des virgules")
    args = parser.parse_args(argv)
    try:
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.since):
            raise ValueError(args.since)
        datetime.date.fromisoformat(args.since)
    except ValueError:
        parser.error("--since attend une date valide AAAA-MM-JJ")
    return args


def main(argv=None):
    args = parse_args(sys.argv[1:] if argv is None else argv)
    result, stats = collect(args)
    render = render_json if args.format == "json" else render_text
    print(render(result, stats, args))
    return 0


if __name__ == "__main__":
    sys.exit(main())
