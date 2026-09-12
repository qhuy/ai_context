#!/bin/bash
# test-check-commit-perimeter.sh — workflow/git-hooks.
#
# Le contrôle compare une liste de chemins prévue au périmètre réellement stagé
# ou commité : un fichier entré hors liste (ex. ajouté par un hook ou hérité d'un
# checkout partagé) doit sortir en ❌ / exit 1 ; un glob de la liste couvre ses
# fichiers ; un chemin exact attendu mais absent reste un ⚠️ non bloquant.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-commit-perimeter.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/src" "$tmp/docs/features/back"
cp "$repo_root/.ai/scripts/_lib.sh" "$tmp/.ai/scripts/_lib.sh"
cp "$repo_root/.ai/scripts/check-commit-perimeter.sh" "$tmp/.ai/scripts/check-commit-perimeter.sh"
check="bash .ai/scripts/check-commit-perimeter.sh"

(
  cd "$tmp"
  git init -q
  git config user.email "test@example.com"
  git config user.name "test"
  git config core.hooksPath /dev/null
  printf 'seed\n' > src/app.ts
  git add -A >/dev/null
  git commit -qm "chore: seed"

  # Périmètre prévu : le code stagé par l'agent, capturé avant le commit.
  printf 'change\n' > src/app.ts
  git add src/app.ts
  git diff --cached --name-only > expected.txt

  # Un "hook" ajoute une fiche étrangère avant le commit.
  printf -- '---\nid: foreign\n---\n' > docs/features/back/foreign.md
  git add docs/features/back/foreign.md
  git commit -qm "feat: change"

  set +e
  out=$($check --expected expected.txt --commit HEAD 2>&1); rc=$?
  set -e
  [[ $rc -eq 1 ]] || fail "un fichier hors liste doit sortir en exit 1 (rc=$rc)"
  grep -q 'docs/features/back/foreign.md' <<< "$out" || fail "le fichier hors périmètre doit être listé : $out"
  grep -q '❌' <<< "$out" || fail "le hors périmètre doit être marqué ❌"

  # Même commit, liste étendue par un glob : plus rien hors périmètre.
  printf 'docs/features/**\n' >> expected.txt
  $check --expected expected.txt --commit HEAD >/dev/null || fail "un glob couvrant doit rendre exit 0"

  # Chemin exact attendu mais absent du commit : ⚠️ sans échec.
  printf 'src/missing.ts\n' > expected2.txt
  printf 'src/app.ts\ndocs/features/**\n' >> expected2.txt
  set +e
  out=$($check --expected expected2.txt --commit HEAD 2>&1); rc=$?
  set -e
  [[ $rc -eq 0 ]] || fail "un attendu absent ne doit pas bloquer (rc=$rc)"
  grep -q 'src/missing.ts' <<< "$out" || fail "l'attendu absent doit être signalé : $out"

  # Mode --staged : contrôle avant commit, liste lue sur stdin.
  printf 'x\n' > src/other.ts
  git add src/other.ts
  set +e
  printf 'src/app.ts\n' | $check --expected - --staged >/dev/null 2>&1; rc=$?
  set -e
  [[ $rc -eq 1 ]] || fail "--staged doit voir src/other.ts hors périmètre (rc=$rc)"
  printf 'src/*.ts\n' | $check --expected - --staged >/dev/null || fail "--staged avec glob couvrant doit rendre exit 0"
)

echo "✅ test-check-commit-perimeter PASS"
