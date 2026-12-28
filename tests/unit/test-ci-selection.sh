#!/bin/bash
# test-ci-selection.sh — tests/ci-selection.sh et les contrôles GitHub qui s'en servent : aucun test n'est perdu
# entre les deux parts, un doute garde les tests longs, et la branche principale joue tout.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
ok() { echo "  ✓ $*"; }
fail() { echo "  ✗ $*" >&2; exit 1; }

echo "[1/4] les deux parts réunies font toute la suite, sans doublon"
cd "$repo_root"
bash tests/ci-selection.sh courants > "$tmp/courants"
bash tests/ci-selection.sh longs > "$tmp/longs"
printf '%s\n' tests/unit/*.sh | sort > "$tmp/suite"
sort "$tmp/courants" "$tmp/longs" | cmp -s - "$tmp/suite" || fail "les deux parts ne font pas la suite entière"
[[ "$(wc -l < "$tmp/longs" | tr -d ' ')" == "$(grep -c '^test ' tests/test-modules.conf)" ]] || fail "un test long du registre manque"
ok "$(wc -l < "$tmp/courants" | tr -d ' ') courants et $(wc -l < "$tmp/longs" | tr -d ' ') longs"

echo "[2/4] sur une demande de fusion, les tests longs suivent le code de départ"
r="$tmp/depot"
mkdir -p "$r/tests/unit" "$r/template/apps/api" "$r/template/.ai"
cp tests/ci-selection.sh "$r/tests/"
printf 'test test-long\nmodule code-de-depart template/apps\nmodule rendu copier.yml\nreste cadre template\n' > "$r/tests/test-modules.conf"
: > "$r/tests/unit/test-long.sh"; : > "$r/tests/unit/test-court.sh"; : > "$r/copier.yml"; : > "$r/template/apps/api/main.go"
cd "$r"
git init -q -b main
g() { git -c user.email=t@t -c user.name=t -c maintenance.auto=false "$@"; }
g add -A; g commit -qm base
longs_apres() { # <fichier modifié>
  g checkout -q -B essai main; echo x >> "$1"; g add -A; g commit -qm essai
  bash tests/ci-selection.sh longs --base=main
}
for f in template/apps/api/main.go template/apps/neuf.txt copier.yml tests/unit/test-long.sh tests/test-modules.conf tests/ci-selection.sh; do
  [[ "$(longs_apres "$f")" == tests/unit/test-long.sh ]] || fail "$f : test long non joué"
done
for f in template/.ai/regle.md tests/unit/test-court.sh README.md; do
  [[ -z "$(longs_apres "$f")" ]] || fail "$f : test long joué sans raison"
done
g rm -q template/apps/api/main.go; g commit -qm retrait
[[ -n "$(bash tests/ci-selection.sh longs --base=main)" ]] || fail "fichier supprimé non vu"
# Registre relu avec des fins de ligne Windows, sans changement enregistré : même réponse.
sed 's/$/\r/' tests/test-modules.conf > "$tmp/crlf"; cp "$tmp/crlf" tests/test-modules.conf
[[ "$(bash tests/ci-selection.sh longs --base=main)" == tests/unit/test-long.sh ]] || fail "registre en fins de ligne Windows : retrait non vu"
[[ "$(bash tests/ci-selection.sh courants)" == tests/unit/test-court.sh ]] || fail "registre en fins de ligne Windows : test long pris pour un court"
ok "changement, ajout et retrait du code de départ vus ; règle, test court et page ignorés"

echo "[3/4] un doute garde les tests longs, un mauvais appel est refusé"
[[ -n "$(bash tests/ci-selection.sh longs --base=inconnue)" ]] || fail "référence inconnue : tests longs perdus"
for args in "" "autre" "courants --base=main" "longs --base=" "longs main" "longs --base=main en-trop"; do
  rc=0; # shellcheck disable=SC2086 # mots séparés voulus
  bash tests/ci-selection.sh $args >"$tmp/out" 2>/dev/null || rc=$?
  [[ "$rc" -eq 2 && ! -s "$tmp/out" ]] || fail "« $args » : code 2 et aucune liste attendus, obtenu $rc"
done
: > tests/test-modules.conf
if bash tests/ci-selection.sh courants >/dev/null 2>&1; then fail "registre vide accepté"; fi
ok "référence inconnue, arguments et registre vide"

echo "[4/4] les contrôles GitHub jouent les deux parts, et tout sur la branche principale"
cd "$repo_root/.github/workflows"
grep -qF 'tests/ci-selection.sh courants)' ai-context-check.yml || fail "ai-context-check ne joue pas les tests courants"
grep -qF 'tests/ci-selection.sh longs)' template-smoke-test.yml || fail "template-smoke-test ne joue pas tous les tests longs hors demande de fusion"
for w in ai-context-check template-smoke-test copier-floor starters-matrix; do
  # Un envoi remplacé n'arrête que sa propre demande de fusion : ailleurs le groupe est unique.
  grep -qF "github.event_name == 'pull_request' && github.ref || github.run_id }}" "$w.yml" || fail "$w : groupe d'annulation"
  [[ "$(grep -A2 '^  push:$' "$w.yml" | sed -n 2p)" == '    branches: [main]' ]] || fail "$w : un envoi de branche double la demande de fusion"
done
if command -v yq >/dev/null 2>&1 && yq --version 2>/dev/null | grep mikefarah >/dev/null; then
  yq -r '.on.pull_request.paths[]' starters-matrix.yml > "$tmp/chemins"
  while read -r kind _ path; do
    [[ "$kind" == module && "$path" != .github/workflows/starters-matrix.yml ]] || continue
    grep -qxF -e "$path" -e "$path/**" "$tmp/chemins" || fail "starters-matrix : $path ne lance pas la demande de fusion"
  done < "$repo_root/tests/test-modules.conf"
  jouees="$(yq -r '.jobs.starter.strategy.matrix.include[] | select(.demande) | .back_tech + "\n" + .front_tech' starters-matrix.yml | sort)"
  toutes="$(yq -r '.jobs.starter.strategy.matrix.include[] | .back_tech + "\n" + .front_tech' starters-matrix.yml | grep -vx none | sort -u)"
  [[ "$jouees" == "$toutes" ]] || fail "chaque techno doit passer une fois sur une demande de fusion : $jouees"
  min="$(yq -r '._min_copier_version' "$repo_root/copier.yml")"
  yq -r '.jobs.starter.steps[].run // ""' starters-matrix.yml | grep -F "copier==$min\"" >/dev/null \
    || fail "la matrice n'utilise plus la version minimale de Copier ($min) : copier-floor doit rejouer les make check réels (AIC_STARTER_LIVE_MATRIX)"
  ok "parts, annulation, chemins du registre, technos et version de Copier couverts"
else
  echo "  ⚠ yq v4 absent : chemins et technos de starters-matrix non comparés"
fi

echo "✅ test-ci-selection PASS"
