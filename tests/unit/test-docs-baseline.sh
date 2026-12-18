#!/bin/bash
# test-docs-baseline.sh — core/features-out-of-vcs.
#
# Contrat de docs-baseline.sh : --write enregistre l'empreinte des fiches et
# worklogs lus sur disque, --changed n'émet que ce qui a bougé depuis.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-docs-baseline.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.docs/features/back"
for s in docs-baseline.sh _lib.sh _vcs.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
printf 'docs_root: ".docs"\nproject_id: "baseline-test"\n' > "$tmp/.ai/config.yml"
printf '# fiche\n' > "$tmp/.docs/features/back/a.md"
printf '# worklog\n' > "$tmp/.docs/features/back/a.worklog.md"

cd "$tmp"
git init -q
git config user.email "test@example.com"
git config user.name "test"
git config core.hooksPath /dev/null

# Baseline absente → --changed muet (gate mordant, pas muet).
out="$(bash .ai/scripts/docs-baseline.sh --changed)"
[[ -z "$out" ]] || fail "baseline absente : --changed aurait dû être vide, reçu : $out"

bash .ai/scripts/docs-baseline.sh --write >/dev/null
[[ -f .ai/.docs-baseline.json ]] || fail "--write n'a pas créé la baseline"
jq -e '."'.docs/features/back/a.md'" | length == 64' .ai/.docs-baseline.json >/dev/null \
  || fail "la baseline devrait contenir un sha256 pour la fiche"

out="$(bash .ai/scripts/docs-baseline.sh --changed)"
[[ -z "$out" ]] || fail "juste après --write, aucune doc ne devrait être modifiée, reçu : $out"

printf '\n- edit\n' >> .docs/features/back/a.worklog.md
out="$(bash .ai/scripts/docs-baseline.sh --changed)"
grep -Fxq ".docs/features/back/a.worklog.md" <<<"$out" \
  || fail "worklog édité non détecté, reçu : $out"
grep -Fxq ".docs/features/back/a.md" <<<"$out" \
  && fail "la fiche intacte ne devrait pas être signalée"

# Doc créée après la baseline → considérée modifiée.
printf '# nouvelle\n' > .docs/features/back/b.md
bash .ai/scripts/docs-baseline.sh --changed | grep -Fx ".docs/features/back/b.md" >/dev/null \
  || fail "doc absente de la baseline non signalée comme modifiée"

echo "✓ test-docs-baseline"
