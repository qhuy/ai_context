#!/bin/bash
# Non-régression : sous bash 3.2 (macOS), `done < <(cmd)` garde son tube ouvert
# jusqu'à la fin de la fonction. Une boucle « une substitution de processus par
# fichier stagé » épuise donc les descripteurs : plantage du bash (Bus error /
# Abort trap) sur un gros commit, ou, sous la limite par défaut de macOS (256),
# « cannot duplicate fd » puis faux « ✅ OK » sans avoir contrôlé la fin de liste.
#
# Les boucles par fichier de check-commit-features et d'auto-progress sont au
# niveau du script (hors fonction) : bash 3.2 y ferme les tubes, elles ne fuient pas.
#
# Le test borne les descripteurs (ulimit -n 64) et stage bien plus de fichiers :
# le dernier fichier de la liste dépend d'une fiche non stagée et DOIT être
# signalé. Un bash ≥ 4 ferme les tubes à chaque tour : le test y passe aussi.

set -euo pipefail

cd "$(dirname "$0")/../.."

# bash 3.2 de macOS en priorité : un PATH qui résout vers bash 5 ne prouverait rien.
bash_bin="${AIC_TEST_BASH:-/bin/bash}"
[[ -x "$bash_bin" ]] || bash_bin="$(command -v bash)"

tmp="$(mktemp -d /tmp/aic-freshness-large-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

rsync -a \
  --exclude='.git' \
  --exclude='.ai/.feature-index.json' \
  --exclude='.ai/.progress-history.jsonl' \
  --exclude='.ai/.session-edits.log' \
  --exclude='.ai/.session-edits.flushed' \
  --exclude='.ai/.context-relevance.jsonl' \
  --exclude='.ai/.context-relevance.jsonl.old' \
  ./ "$tmp/repo/"
cd "$tmp/repo"

git init -q
git config user.email "test@example.com"
git config user.name "test"
git config core.hooksPath /dev/null

mkdir -p .docs/features/big
for id in a z; do
  cat > ".docs/features/big/$id.md" <<FEAT
---
id: $id
scope: big
title: $id
status: active
depends_on: []
touches:
  - src/$id/**
progress:
  phase: implement
  step: test
  blockers: []
  resume_hint: test
  updated: 2026-05-03
---
# $id
FEAT
done
git add -A >/dev/null
git commit -q -m "chore: seed large fixture"

# 150 fichiers couverts par la fiche « a » (stagée), puis un seul fichier couvert
# par la fiche « z » (non stagée) : il est le dernier du delta, trié par chemin.
mkdir -p src/a src/z
for i in $(seq -w 1 150); do
  printf 'x%s\n' "$i" > "src/a/file-$i.ts"
done
printf 'x\n' > src/z/last.ts
printf '\n- touche a\n' >> .docs/features/big/a.md
git add -A >/dev/null
staged_count="$(git diff --cached --name-only | wc -l | tr -d ' ')"

run_check() {
  ( ulimit -n 64; "$bash_bin" "$@" ) > "$tmp/out" 2>&1 && rc=0 || rc=$?
}

# freshness --staged --strict : le gate lancé par le hook commit-msg.
rc=0
run_check .ai/scripts/check-feature-freshness.sh --staged --strict
if [[ "$rc" -ne 1 ]] \
  || ! grep -Fq 'big/z' "$tmp/out" \
  || ! grep -Fq 'src/z/last.ts' "$tmp/out" \
  || grep -Eq 'redirection error|Too many open files|Bus error|Abort trap' "$tmp/out"; then
  cat "$tmp/out"
  echo "✗ freshness --staged : $staged_count fichiers, ulimit -n 64, rc=$rc (attendu : rc=1 et big/z signalé)"
  exit 1
fi

echo "✓ grande liste de fichiers stagés : contrôlée jusqu'au dernier ($staged_count fichiers, ulimit -n 64)"
