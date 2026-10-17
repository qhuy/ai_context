# Point de départ mesuré : usage réel d'AI Context sous Claude Code

Date de la mesure : 17 octobre 2026. Lecture seule : aucun fichier du dépôt
n'a été modifié en dehors de ce rapport, rien n'est indexé ni commité.

## Résultat en bref

1. Sur l'usage quotidien interactif des 30 derniers jours (215 sessions
   principales dans des projets équipés), **les contrôles de livraison sont
   surtout lancés dans les sessions qui livrent** : 1 849 des 1 959 lancements
   (94 %) ont lieu dans les 66 sessions de classe « livraison ». Les 149 autres
   sessions (lecture ou modification sans livraison) en totalisent 110 (6 %).
2. **17 % des sessions sans livraison (26 sur 149) ont tout de même lancé au
   moins un contrôle** : 11 % des sessions de lecture (13 sur 120) et 45 % des
   sessions de modification sans livraison (13 sur 29). Dans ces sessions, la
   moyenne est de 0,31 contrôle par session de lecture et de 2,52 par session
   de modification.
3. Le surcoût du pilote du 17 octobre (8 contrôles par essai sur de petites
   tâches) **n'apparaît donc pas tel quel dans l'usage réel quotidien** : la
   majorité des sessions sans livraison n'en lancent aucun (médiane : 0). Le
   gain d'un allègement réservé aux tâches qui livrent serait, sur cet usage,
   **limité à environ 6 % des lancements et à une session sans livraison sur
   six**. Cette lecture est à nuancer par les limites listées plus bas, en
   particulier le fait qu'une session longue mêle souvent plusieurs tâches.
4. Hors du dépôt `ai_context` lui-même, la part des sessions de lecture qui
   lancent un contrôle tombe à 5 % (5 sur 108). Dans `ai_context`, qui
   développe le framework, elle est de 67 % (8 sur 12), ce qui est normal :
   y lire et y vérifier les contrôles fait partie du travail.

## Périmètre et méthode

- **Source** : les transcriptions locales `~/.claude/projects/*/*.jsonl` et
  leurs sous-agents (`<session>/subagents/*.jsonl`).
- **Période** : sessions dont le premier message date du 17 septembre au
  17 octobre 2026 (30 jours, heure UTC).
- **Projets équipés** : projets dont le dossier de travail enregistré dans la
  transcription contient `.ai/index.md`. Les dossiers de travail supprimés
  (anciens worktrees) ne peuvent pas être vérifiés ; ils sont écartés, sauf
  ceux du dépôt `ai_context`, équipé par construction.
- **Sessions retenues** : 757 sessions principales, dont 215 interactives
  (entrée `claude-desktop` ou `cli`) et 542 automatisées (entrée `sdk-cli`, ce
  sont des routines planifiées, pas l'usage quotidien d'une personne). Les
  deux ensembles sont présentés séparément.
- **Exclues** : 217 sessions démarrées avant la période, 17 sessions de projets
  non équipés, 17 sessions de dossiers supprimés non vérifiables, 4 sessions
  vides, et la session qui a produit cette mesure.
- **Classe** (calculée sur la session principale seulement ; les sous-agents
  ne servent pas à classer) :
  - « livraison » : une commande Bash contient `git commit`, `gh pr create` ou
    `aic.sh ship`, ou bien les compétences `aic-ship` ou `aic-dev` sont
    invoquées ;
  - « modification » : sinon, au moins un appel d'édition de fichier
    (Edit, Write, MultiEdit, NotebookEdit) ;
  - « lecture » : sinon.
- **Contrôles comptés** (session principale et sous-agents) : un lancement par
  commande qui exécute `.ai/scripts/check-*.sh`, `measure-context-size.sh`,
  `tests/run-unit-tests.sh`, `tests/smoke-test.sh`, `adverse-review.sh` ou
  `check-baseline-regression.sh`, plus chaque chargement de
  `.ai/workflows/quality-gate.md` ou `.ai/quality/QUALITY_GATE.md` (outil
  Read ou lecture par `cat`, `sed`, `head`…). Une commande qui se contente de
  citer le script (`rg`, `git add`, message de commit) n'est pas comptée.
- **Tokens** : même logique que `.ai/scripts/usage-report.sh` : une requête
  apparaît plusieurs fois dans la transcription, on garde le maximum par
  `requestId`, sur la session et ses sous-agents réunis. « Total » additionne
  entrées hors cache, écritures de cache (5 min et 1 h), lectures de cache et
  sorties. « Hors lecture de cache » retire les lectures de cache, qui
  dominent le total.
- **Durées** : « écoulée » = dernier message moins premier message (inclut les
  pauses de l'utilisateur) ; « active » = somme des écarts entre messages
  consécutifs d'au plus 10 minutes (les pauses plus longues sont ignorées).

Commande qui produit tous les chiffres ci-dessous (script en annexe, durée
environ 10 secondes) :

```bash
python3 -I measure.py
```

## Résultats : usage interactif, tous projets équipés (215 sessions)

| Classe | Sessions | Contrôles par session, moyenne (total) | Médiane | Tokens médians (total) | Tokens médians hors lecture de cache | Durée écoulée médiane | Durée active médiane | Sessions avec au moins 1 contrôle |
|---|---|---|---|---|---|---|---|---|
| Livraison | 66 | 28,02 (1 849) | 7 | 23 100 621 | 588 584 | 334,3 min | 43,0 min | 54 sur 66 (82 %) |
| Modification sans livraison | 29 | 2,52 (73) | 0 | 9 551 706 | 235 495 | 89,9 min | 23,4 min | 13 sur 29 (45 %) |
| Lecture | 120 | 0,31 (37) | 0 | 1 105 977 | 108 914 | 2,5 min | 1,8 min | 13 sur 120 (11 %) |
| Toutes | 215 | 9,11 (1 959) | 0 | 4 048 018 | 208 591 | 28,8 min | 9,8 min | 80 sur 215 (37 %) |

Parmi les 1 959 lancements, 866 (44 %) viennent de sous-agents.
Part des sessions sans livraison (lecture + modification) ayant lancé au
moins un contrôle : **26 sur 149, soit 17 %**.

Répartition des contrôles les plus lancés (lancements ; sessions concernées) :

- Livraison : `check-feature-docs.sh` (249 ; 38), `check-features.sh` (239 ; 39),
  `check-feature-freshness.sh` (140 ; 22), `adverse-review.sh` (82 ; 15),
  `check-shims.sh` (53 ; 8), `smoke-test.sh` (48 ; 7).
- Modification : `check-feature-docs.sh` (41 ; 10), `check-features.sh` (26 ; 10).
- Lecture : `check-features.sh` (6 ; 3), `check-feature-freshness.sh` (4 ; 1),
  `check-feature-docs.sh` (3 ; 2), `check-dogfood-drift.sh` (3 ; 3).

Dispersion des contrôles par session : livraison p25 = 2, médiane 8, p75 = 22,
p90 = 66, maximum 478 ; modification p75 = 3, p90 = 7, maximum 24 ; lecture
p90 = 1, maximum 9. (La médiane de 7 du tableau et celle de 8 ici diffèrent
parce que le script calcule le quantile par rang entier ; l'écart est un
artefact d'arrondi, pas deux mesures différentes.)

## Résultats : deux sous-ensembles interactifs

| Sous-ensemble | Classe | Sessions | Contrôles par session, moyenne (total) | Médiane | Sessions avec au moins 1 contrôle |
|---|---|---|---|---|---|
| Dépôt `ai_context` (20 sessions) | Livraison | 8 | 45,12 (361) | 22,5 | 7 sur 8 (88 %) |
| | Modification | 0 | n/a | n/a | n/a |
| | Lecture | 12 | 1,58 (19) | 1 | 8 sur 12 (67 %) |
| Autres projets équipés (195 sessions) | Livraison | 58 | 25,66 (1 488) | 6 | 47 sur 58 (81 %) |
| | Modification | 29 | 2,52 (73) | 0 | 13 sur 29 (45 %) |
| | Lecture | 108 | 0,17 (18) | 0 | 5 sur 108 (5 %) |

Tokens médians des « autres projets » : livraison 27 474 954 (hors lecture de
cache 705 189), modification 9 551 706 (235 495), lecture 1 105 977 (108 914).
Durées actives médianes : 48,2 min, 23,4 min et 1,8 min.
Tokens médians de `ai_context` : livraison 12 002 000 (401 716), lecture
1 197 887 (152 741) ; durées actives médianes : 33,9 min et 1,7 min.

Les totaux de `ai_context` (361 et 19) se déduisent des moyennes affichées par
la commande ; le total tous projets est lu directement dans la sortie.

## Sensibilité : sessions avec au moins deux messages humains (137 sessions)

78 sessions interactives sur 215 ne contiennent qu'un seul message humain
(lancement d'une tâche puis exécution seule) ; elles sont surtout des sessions
de lecture. En les retirant :

| Classe | Sessions | Contrôles par session, moyenne (total) | Médiane | Tokens médians hors lecture de cache | Durée active médiane | Au moins 1 contrôle |
|---|---|---|---|---|---|---|
| Livraison | 62 | 29,35 (1 820) | 8 | 806 178 | 52,2 min | 50 sur 62 (81 %) |
| Modification | 25 | 2,72 (68) | 0 | 270 922 | 24,0 min | 12 sur 25 (48 %) |
| Lecture | 50 | 0,62 (31) | 0 | 142 745 | 10,2 min | 7 sur 50 (14 %) |

Part des sessions sans livraison ayant lancé au moins un contrôle : 19 sur 75
(25 %). La conclusion reste la même (les contrôles se concentrent dans les
sessions qui livrent), avec une part plus élevée de sessions sans livraison
touchées.

## Usage automatisé (routines `sdk-cli`), pour mémoire (542 sessions)

Ces sessions sont lancées par des routines, pas par l'usage quotidien : elles
ne servent pas de base de comparaison pour l'allègement, mais elles montrent
que les contrôles font partie de leur travail normal.

| Classe | Sessions | Contrôles par session, moyenne (total) | Médiane | Tokens médians hors lecture de cache | Durée active médiane | Au moins 1 contrôle |
|---|---|---|---|---|---|---|
| Livraison | 176 | 5,03 (886) | 5 | 230 530 | 12,1 min | 176 sur 176 (100 %) |
| Modification | 259 | 4,45 (1 152) | 4 | 239 086 | 11,2 min | 244 sur 259 (94 %) |
| Lecture | 107 | 0,16 (17) | 0 | 93 233 | 3,5 min | 3 sur 107 (3 %) |

Dans ces routines, la part de sessions « modification » qui lancent un
contrôle (94 %) est très supérieure à l'usage interactif (45 %) : si
l'allègement vise aussi les routines, c'est là qu'il changerait le plus de
comportements. Hypothèse — à vérifier : les routines éditent des fiches et
lancent systématiquement les contrôles de fiches, sans commiter.

## Limites de la classification et de la mesure

1. **Classification par session, pas par tâche.** Les sessions de livraison ont
   une médiane de 11 messages humains : une même session peut enchaîner une
   petite tâche sans livraison puis une livraison. Les contrôles lancés durant
   la petite tâche sont comptés en « livraison ». Le chiffre « 6 % des
   lancements hors livraison » est donc une **borne basse** de ce qu'un
   allègement par tâche pourrait toucher ; la mesure par tâche demanderait
   de découper chaque session par message humain.
2. **« Modification » repose sur les outils d'édition.** Un fichier modifié par
   une commande (`sed -i`, `python`, redirection) n'est pas vu : certaines
   sessions « lecture » ont pu modifier des fichiers. Inversement, une session
   « modification » n'a peut-être produit aucune livraison parce que la
   livraison s'est faite dans une autre session.
3. **Livraison détectée surtout par `git commit`** : sur les 66 sessions de
   livraison interactives, 66 ont une commande de livraison, une seule invoque
   aussi `aic-ship` ou `aic-dev`. Une livraison faite hors Claude Code (autre
   terminal) échappe à la mesure.
4. **Contrôles lancés par les hooks non comptés.** Les hooks Git ou Claude Code
   (par exemple le pré-commit) lancent des contrôles sans passer par une
   commande de l'agent ; ils n'apparaissent pas dans les transcriptions. Le
   coût réel des contrôles est donc sous-estimé, surtout en livraison.
5. **Détection par analyse de texte des commandes.** Contrôles par test sur dix
   commandes synthétiques : tous attendus obtenus. Limites connues : une
   boucle `for … do bash check-x.sh` compte un seul lancement ; `bash -n`
   (simple vérification de syntaxe) est compté comme un lancement ; une
   commande passée par `bash -c '…'` ou une variable n'est pas vue. Contrôle
   de cohérence : sur 500 sessions mentionnant un script de contrôle dans une
   commande, 5 n'en ont aucun détecté comme lancé (1 %).
6. **Durées.** La durée écoulée inclut les pauses (médiane de 334 minutes en
   livraison : sessions laissées ouvertes). La durée active ignore les écarts
   de plus de 10 minutes, ce qui retire aussi les commandes très longues. Les
   deux sont à comparer d'une période à l'autre, pas à lire comme un temps
   de travail exact.
7. **Tokens.** Les médianes « total » sont dominées par les lectures de cache
   (un contexte relu à chaque tour) ; la colonne « hors lecture de cache »
   est plus parlante. Hypothèse — à vérifier : ces valeurs ne sont pas
   comparables au compteur de la CLI du pilote (42 474 contre 13 333 tokens en
   moyenne, section « Résultats vérifiés » du rapport d'audit), dont la définition n'a pas été relue
   ici ; ne comparer que des mesures produites par le même script. Une session reprise (`--resume`) recopie l'historique dans un
   nouveau fichier : ses requêtes peuvent être comptées deux fois entre
   fichiers (déduplication par session seulement).
8. **Début de session = date de première trace.** 217 sessions commencées
   avant le 17 septembre, mais reprises ensuite, sont exclues.
9. **Composition de l'échantillon.** 145 des 215 sessions interactives
   viennent d'un seul projet (`dev-bob-cadrage`) ; seules 20 viennent de
   `ai_context` et 29 de `ai-debate`. Les chiffres reflètent surtout l'usage
   d'un projet de cadrage. Les sessions interactives à message unique (78)
   pourraient inclure des tâches planifiées lancées depuis l'application de
   bureau ; la sensibilité ci-dessus en tient compte.
10. **Petits effectifs.** Le dépôt `ai_context` n'a que 8 sessions de livraison
    et 12 de lecture : ses pourcentages sont indicatifs.

## Pour comparer après le changement

Relancer la même commande sur une période équivalente et comparer, par classe :
contrôles par session, part des sessions sans livraison ayant lancé un
contrôle, tokens médians hors lecture de cache et durée active médiane. Les
indicateurs les plus directement liés à l'allègement sont la part de 17 %
(sessions sans livraison avec au moins un contrôle) et les 110 lancements
hors livraison. Pour une mesure par tâche plutôt que par session, il faudra
faire évoluer le script (limite 1).

Le script est fourni en annexe ; il n'est pas versionné dans le dépôt (la
tâche interdisait de modifier d'autres fichiers). Une copie est aussi dans
le dossier de notes de la session. Versionner ce script (par exemple sous
`tests/bench/`) est une suite possible, à décider par le mainteneur.

## Annexe : script `measure.py`

Aucun contenu de conversation n'est conservé ni affiché : le script ne
produit que des compteurs.

```python
#!/usr/bin/env python3
"""Mesure de base de l'usage réel d'AI Context (lecture seule, compteurs uniquement).

Usage : python3 -I measure.py
Aucun contenu de conversation n'est conservé : seulement des compteurs par session.
"""
import collections
import glob
import statistics
import json
import os
import re
import sys
from datetime import datetime, timedelta, timezone

PROJECTS = os.path.expanduser("~/.claude/projects")
NOW = datetime(2026, 10, 17, 23, 59, 59, tzinfo=timezone.utc)
SINCE = NOW - timedelta(days=30)
CURRENT_SESSION = "ceea595b-cae7-406d-992a-b072e04bec5d"  # cette session de mesure
GAP_CAP = 600  # secondes : au-delà, l'écart est compté comme pause (temps actif)

CHECK_PATTERNS = [
    r"\.ai/scripts/check-[A-Za-z0-9_.-]*\.sh",
    r"(?:^|/)measure-context-size\.sh",
    r"tests/run-unit-tests\.sh",
    r"tests/smoke-test\.sh",
    r"(?:^|/)adverse-review\.sh",
    r"(?:^|/)check-baseline-regression\.sh",
]
CHECK_RE = re.compile("|".join("(?:%s)" % p for p in CHECK_PATTERNS))
GATE_DOC_RE = re.compile(r"\.ai/workflows/quality-gate\.md|\.ai/quality/QUALITY_GATE\.md")
READERS = {"cat", "sed", "head", "tail", "bat", "less", "more", "awk", "nl"}
LEADERS = {"do", "then", "if", "time", "nohup", "env", "exec", "command", "!"}
SHELLS = {"bash", "sh", "zsh", "source", "."}
SPLIT_RE = re.compile(r"&&|\|\||;|\n|\|")
ENV_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=\S*$")


def segments(cmd):
    for seg in SPLIT_RE.split(cmd):
        toks = seg.strip().split()
        while toks:
            t = toks[0]
            if t in LEADERS or ENV_RE.match(t):
                toks = toks[1:]
            elif t == "timeout" and len(toks) > 1:
                toks = toks[2:]
            else:
                break
        if toks:
            yield toks


def is_delivery_cmd(cmd):
    return bool(
        re.search(r"(?:^|[\s;&|(])git\s+(?:-C\s+\S+\s+)?commit\b", cmd)
        or re.search(r"(?:^|[\s;&|(])gh\s+pr\s+create\b", cmd)
        or re.search(r"aic\.sh\s+ship\b", cmd)
    )


def count_checks_and_gate(cmd):
    """Retourne (lancements de contrôles, chargements de la quality gate) pour une commande."""
    checks = 0
    gate = 0
    for toks in segments(cmd):
        head = toks[0]
        target = None
        if head in SHELLS:
            rest = [t for t in toks[1:] if not t.startswith("-")]
            target = rest[0] if rest else None
        elif "/" in head or head.endswith(".sh"):
            target = head
        if target and CHECK_RE.search(target.strip("'\"")):
            checks += 1
        if head in READERS and any(GATE_DOC_RE.search(t) for t in toks[1:]):
            gate += 1
    return checks, gate


def parse_ts(s):
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except Exception:
        return None


def merge_max(old, vals):
    return tuple(max(a, b) for a, b in zip(old, vals)) if old else vals


def scan_file(path):
    r = {
        "ts": [], "usage": {}, "checks": 0, "gate": 0,
        "delivery": False, "skill_ship": False, "edits": 0,
        "entry": None, "cwd": None, "assistant": 0, "bash": 0, "prompts": 0, "names": {}, "raw_hits": 0,
    }
    for line in open(path, errors="replace"):
        try:
            d = json.loads(line)
        except Exception:
            continue
        if d.get("entrypoint") and not r["entry"]:
            r["entry"] = d["entrypoint"]
        if d.get("cwd") and not r["cwd"]:
            r["cwd"] = d["cwd"]
        ts = d.get("timestamp")
        t = d.get("type")
        if ts and t in ("assistant", "user"):
            p = parse_ts(ts)
            if p:
                r["ts"].append(p)
        m = d.get("message")
        if t == "user" and isinstance(m, dict) and not d.get("isMeta") and not d.get("isSidechain"):
            c0 = m.get("content")
            if isinstance(c0, str) or (isinstance(c0, list) and any(b.get("type") == "text" for b in c0 if isinstance(b, dict)) and not any(b.get("type") == "tool_result" for b in c0 if isinstance(b, dict))):
                r["prompts"] += 1
        if t == "user" and isinstance(m, dict):
            c = m.get("content")
            text = c if isinstance(c, str) else ""
            if text and re.search(r"<command-name>/?(?:aic-ship|aic-dev)\b", text):
                r["skill_ship"] = True
        if t == "assistant" and isinstance(m, dict):
            u = m.get("usage")
            if u:
                r["assistant"] += 1
                rid = d.get("requestId") or d.get("uuid")
                cc = u.get("cache_creation") or {}
                vals = (
                    u.get("input_tokens") or 0,
                    cc.get("ephemeral_5m_input_tokens") or 0,
                    cc.get("ephemeral_1h_input_tokens") or 0,
                    u.get("cache_read_input_tokens") or 0,
                    u.get("output_tokens") or 0,
                )
                r["usage"][rid] = merge_max(r["usage"].get(rid), vals)
            c = m.get("content")
            if isinstance(c, list):
                for b in c:
                    if b.get("type") != "tool_use":
                        continue
                    name = b.get("name")
                    inp = b.get("input") or {}
                    if name == "Bash":
                        cmd = inp.get("command") or ""
                        r["bash"] += 1
                        if is_delivery_cmd(cmd):
                            r["delivery"] = True
                        if CHECK_RE.search(cmd):
                            r["raw_hits"] += 1
                        k, g = count_checks_and_gate(cmd)
                        for toks in segments(cmd):
                            for tk in toks[:3]:
                                mm = CHECK_RE.search(tk.strip("'\""))
                                if mm and (toks[0] in SHELLS or "/" in toks[0] or toks[0].endswith(".sh")):
                                    nm = tk.strip("'\"").split("/")[-1]
                                    r["names"][nm] = r["names"].get(nm, 0) + 1
                                    break
                        r["checks"] += k
                        r["gate"] += g
                    elif name == "Read":
                        if GATE_DOC_RE.search(inp.get("file_path") or ""):
                            r["gate"] += 1
                    elif name == "Skill":
                        sk = (inp.get("skill") or "").split(":")[-1]
                        if sk in ("aic-ship", "aic-dev"):
                            r["skill_ship"] = True
                    elif name in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
                        r["edits"] += 1
    return r


def equipped_status(cwd, slug):
    if cwd and os.path.exists(os.path.join(cwd, ".ai/index.md")):
        return "equipped"
    if cwd and os.path.isdir(cwd):
        return "not_equipped"
    if slug.startswith("-Users-huy-Documents-Perso-ai-context"):
        return "equipped_inferred"
    return "unverifiable"


def group_of(slug):
    if slug.startswith("-Users-huy-Documents-Perso-ai-context") or slug.startswith("-Users-huy-Documents-dev-ai-context"):
        return "ai_context"
    return "autres"


def main():
    out = []
    skipped = {"hors_periode": 0, "non_equipes": 0, "non_verifiables": 0, "vides": 0, "session_courante": 0}
    unver = {}
    for slug in sorted(os.listdir(PROJECTS)):
        files = sorted(glob.glob(os.path.join(PROJECTS, slug, "*.jsonl")))
        if not files:
            continue
        cwd = None
        for f in files:
            for line in open(f, errors="replace"):
                try:
                    c = json.loads(line).get("cwd")
                except Exception:
                    continue
                if c:
                    cwd = c
                    break
            if cwd:
                break
        st = equipped_status(cwd, slug)
        for f in files:
            sid = os.path.basename(f)[:-6]
            if sid == CURRENT_SESSION:
                skipped["session_courante"] += 1
                continue
            if st == "not_equipped":
                skipped["non_equipes"] += 1
                continue
            if st == "unverifiable":
                skipped["non_verifiables"] += 1
                unver[slug] = unver.get(slug, 0) + 1
                continue
            mr = scan_file(f)
            if not mr["ts"] or mr["assistant"] == 0:
                skipped["vides"] += 1
                continue
            if mr["ts"][0] < SINCE or mr["ts"][0] > NOW:
                skipped["hors_periode"] += 1
                continue
            subs = sorted(glob.glob(os.path.join(PROJECTS, slug, sid, "subagents", "*.jsonl")))
            srs = [scan_file(s) for s in subs]
            usage = dict(mr["usage"])
            for s in srs:
                for rid, v in s["usage"].items():
                    usage[rid] = merge_max(usage.get(rid), v)
            tot = [sum(v[i] for v in usage.values()) for i in range(5)]
            mu = [sum(v[i] for v in mr["usage"].values()) for i in range(5)]
            ss = sorted(mr["ts"])
            span = (ss[-1] - ss[0]).total_seconds()
            active = sum((b - a).total_seconds() for a, b in zip(ss, ss[1:]) if (b - a).total_seconds() <= GAP_CAP)
            if mr["delivery"] or mr["skill_ship"]:
                cls = "livraison"
            elif mr["edits"] > 0:
                cls = "modification"
            else:
                cls = "lecture"
            out.append({
                "slug": slug, "sid": sid[:8], "group": group_of(slug),
                "entry": "auto" if mr["entry"] == "sdk-cli" else "interactif",
                "entry_raw": mr["entry"], "cls": cls,
                "checks_main": mr["checks"] + mr["gate"],
                "checks_script": mr["checks"], "gate_loads": mr["gate"],
                "checks_sub": sum(s["checks"] + s["gate"] for s in srs),
                "n_sub": len(srs),
                "tok_total": sum(tot), "tok_noncache_read": tot[0] + tot[1] + tot[2] + tot[4],
                "tok_cache_read": tot[3], "tok_out": tot[4],
                "tok_main_total": sum(mu),
                "span_s": span, "active_s": active,
                "has_delivery_cmd": mr["delivery"], "has_skill": mr["skill_ship"],
                "n_bash": mr["bash"], "prompts": mr["prompts"], "names": mr["names"], "raw_hits": mr["raw_hits"], "first": ss[0].strftime("%Y-%m-%d"), "sub_names": [s["names"] for s in srs], "n_edits": mr["edits"], "status": st,
            })
    report(out, skipped, unver)


def med(x):
    return statistics.median(x) if x else 0


def ctrl(r):
    return r["checks_main"] + r["checks_sub"]


def table(rows, title):
    print("\n## %s : %d sessions" % (title, len(rows)))
    print("classe | sessions | controles/session (moy) | controles/session (med) | tokens med (total) | tokens med (hors lecture cache) | duree ecoulee med (min) | duree active med (min) | >=1 controle")
    for c in ("livraison", "modification", "lecture", "TOUTES"):
        x = [r for r in rows if c == "TOUTES" or r["cls"] == c]
        if not x:
            print("%s | 0" % c)
            continue
        ck = [ctrl(r) for r in x]
        nz = sum(1 for v in ck if v > 0)
        print("%s | %d | %.2f (total %d) | %s | %d | %d | %.1f | %.1f | %d/%d = %.0f%%" % (
            c, len(x), sum(ck) / len(x), sum(ck), med(ck), med([r["tok_total"] for r in x]),
            med([r["tok_noncache_read"] for r in x]), med([r["span_s"] for r in x]) / 60,
            med([r["active_s"] for r in x]) / 60, nz, len(x), 100 * nz / len(x)))
    print("controles lances par des sous-agents (total, inclus ci-dessus) : %d sur %d" % (sum(r["checks_sub"] for r in rows), sum(ctrl(r) for r in rows)))
    ns = [r for r in rows if r["cls"] != "livraison"]
    if ns:
        nz = sum(1 for r in ns if ctrl(r) > 0)
        print("lecture + modification sans livraison : %d/%d = %.0f%% ont lance >=1 controle" % (nz, len(ns), 100 * nz / len(ns)))


def report(rows, skipped, unver):
    print("Periode : sessions demarrees entre %s et %s (UTC)" % (SINCE.date(), NOW.date()))
    print("Exclusions :", skipped, "; projets non verifiables (dossier supprime, non ai_context) :", unver)
    print("Sessions retenues :", len(rows), dict(collections.Counter((r["group"], r["entry"]) for r in rows)))
    inter = [r for r in rows if r["entry"] == "interactif"]
    auto = [r for r in rows if r["entry"] == "auto"]
    table(inter, "INTERACTIF (claude-desktop + cli), tous projets equipes")
    table([r for r in inter if r["group"] == "ai_context"], "INTERACTIF, depot ai_context seul")
    table([r for r in inter if r["group"] == "autres"], "INTERACTIF, autres projets equipes")
    table([r for r in inter if r["prompts"] >= 2], "INTERACTIF avec au moins 2 messages humains (sensibilite)")
    table(auto, "AUTOMATISE (sdk-cli : routines), tous projets")
    print("\nSessions interactives par projet :", collections.Counter(r["slug"].replace("-Users-huy-Documents-", "")[:48] for r in inter).most_common(8))
    print("Messages humains par session, mediane (interactif) :", {c: med([r["prompts"] for r in inter if r["cls"] == c]) for c in ("livraison", "modification", "lecture")})
    print("Sessions interactives a 1 seul message humain :", sum(1 for r in inter if r["prompts"] <= 1), "/", len(inter))
    for cls in ("livraison", "modification", "lecture"):
        c = collections.Counter()
        sess = collections.Counter()
        for r in inter:
            if r["cls"] == cls:
                for k, v in r["names"].items():
                    k = k.strip("`',")
                    c[k] += v
                    sess[k] += 1
        print("Scripts lances, classe %s (lancements / sessions) :" % cls, [(k, c[k], sess[k]) for k, _ in c.most_common(8)])
    x = {cls: sorted(ctrl(r) for r in inter if r["cls"] == cls) for cls in ("livraison", "modification", "lecture")}
    for cls, v in x.items():
        print("Quartiles controles, %s : p25=%d p50=%d p75=%d p90=%d max=%d" % (cls, v[int(.25 * len(v))], v[int(.5 * len(v))], v[int(.75 * len(v))], v[min(len(v) - 1, int(.9 * len(v)))], v[-1]))
    print("Sessions avec mention d'un script de controle mais 0 lancement detecte (session principale) :", sum(1 for r in rows if r["raw_hits"] > 0 and r["checks_script"] == 0), "/", sum(1 for r in rows if r["raw_hits"] > 0))
    print("Dont commande de livraison detectee / competence aic-ship|aic-dev (interactif livraison) :", sum(1 for r in inter if r["cls"] == "livraison" and r["has_delivery_cmd"]), "/", sum(1 for r in inter if r["cls"] == "livraison" and r["has_skill"]))
    print("Dates de debut interactif : min", min(r["first"] for r in inter), "max", max(r["first"] for r in inter))


main()
```
