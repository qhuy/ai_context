#!/bin/bash
# test-aic-undo-frontmatter-bound.sh — workflow/auto-progress-file-filter (aic-undo.sh).
#
# `aic-undo.sh --apply` restaure phase et status dans le FRONTMATTER seulement : un second
# bloc `---` dans le corps (exemple YAML) ne doit pas être modifié, et un temporaire
# invalide ne doit jamais remplacer la fiche.

set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-undo-bound.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/test" "$tmp/src"
for s in _lib.sh build-feature-index.sh aic-undo.sh; do cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"; done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "aic-undo-test"\n' > "$tmp/.ai/config.yml"
cat > "$tmp/.docs/features/test/feat.md" <<'MD'
---
id: feat
scope: test
title: Test
status: active
type: feature
depends_on: []
touches:
  - src/foo.sh
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test

Exemple à ne jamais modifier :

---
status: done
progress:
  phase: implement
---
MD
cd "$tmp"
export AI_CONTEXT_LOCK_DIR="$tmp/.lock"
printf '# Worklog — test/feat\n' > .docs/features/test/feat.worklog.md   # aic-undo n appende que si le worklog existe
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
printf '{"ts":"2026-05-07T00:00:00Z","feature":"test/feat","path":".docs/features/test/feat.md","from":{"phase":"spec","status":"active"},"to":{"phase":"implement","status":"active"}}\n' > .ai/.progress-history.jsonl

# 1. Restauration bornée au frontmatter.
bash .ai/scripts/aic-undo.sh --apply >/dev/null 2>&1 || fail "aic-undo --apply doit réussir"
[[ "$(grep -m1 '^  phase:' .docs/features/test/feat.md | sed 's/^  phase:[[:space:]]*//')" == "spec" ]] || fail "la phase du frontmatter doit être restaurée à spec"
[[ "$(grep -c '^  phase: implement$' .docs/features/test/feat.md)" -eq 1 ]] || fail "le bloc exemple du corps doit garder phase: implement"
[[ "$(grep -c '^status: done$' .docs/features/test/feat.md)" -eq 1 ]] || fail "le bloc exemple du corps doit garder status: done"
[[ "$(grep -m1 '^status:' .docs/features/test/feat.md)" == "status: active" ]] || fail "le status du frontmatter doit rester active"
grep -q 'aic undo' .docs/features/test/feat.worklog.md || fail "une ligne /aic undo doit être appendue au worklog"
[[ ! -s .ai/.progress-history.jsonl ]] || fail "la dernière entrée du history doit être consommée"

# 2. awk défaillant (écrit puis rend 1) : fiche intacte, sortie 1, aucun temporaire.
printf '{"ts":"2026-05-07T00:00:00Z","feature":"test/feat","path":".docs/features/test/feat.md","from":{"phase":"review","status":"active"},"to":{"phase":"done","status":"active"}}\n' > .ai/.progress-history.jsonl
real_awk="$(command -v awk)"
mkdir -p bin
cat > bin/awk <<EOF
#!/bin/bash
for a in "\$@"; do
  if [[ "\$a" == fp=* ]]; then "$real_awk" "\$@"; exit 1; fi
done
exec "$real_awk" "\$@"
EOF
chmod +x bin/awk
cp .docs/features/test/feat.md feat.before
set +e
PATH="$tmp/bin:$PATH" bash .ai/scripts/aic-undo.sh --apply >/dev/null 2>&1
rc=$?
set -e
[[ "$rc" -ne 0 ]] || fail "un awk défaillant doit faire échouer aic-undo"
cmp -s .docs/features/test/feat.md feat.before || fail "la fiche doit rester byte-identique quand la génération échoue"
[[ -z "$(ls .docs/features/test/ | grep -v -e '^feat.md$' -e '^feat.worklog.md$')" ]] || fail "aucun temporaire ne doit rester à côté de la fiche"


# 3. Restauration impossible (phase absente, status dupliqué, frontmatter non refermé) : sortie 1,
#    fiche/worklog/history intacts — pas de faux succès (revue adverse).
undo_must_refuse() { # <libellé> <contenu de fiche>
  local label="$1" body="$2"
  printf '%s' "$body" > .docs/features/test/feat.md
  printf '{"ts":"2026-05-07T00:00:00Z","feature":"test/feat","path":".docs/features/test/feat.md","from":{"phase":"review","status":"active"},"to":{"phase":"done","status":"active"}}\n' > .ai/.progress-history.jsonl
  cp .docs/features/test/feat.md feat.before; cp .docs/features/test/feat.worklog.md wl.before; cp .ai/.progress-history.jsonl hist.before
  set +e; bash .ai/scripts/aic-undo.sh --apply >/dev/null 2>&1; local rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "$label : aic-undo doit refuser (sortie non nulle)"
  cmp -s .docs/features/test/feat.md feat.before || fail "$label : la fiche doit rester intacte"
  cmp -s .docs/features/test/feat.worklog.md wl.before || fail "$label : le worklog ne doit pas être appendu"
  cmp -s .ai/.progress-history.jsonl hist.before || fail "$label : le snapshot ne doit pas être consommé"
  [[ -z "$(ls .docs/features/test/ | grep -v -e '^feat.md$' -e '^feat.worklog.md$')" ]] || fail "$label : aucun temporaire résiduel"
}
undo_must_refuse "phase absente" $'---\nid: feat\nscope: test\ntitle: Test\nstatus: active\ntype: feature\ndepends_on: []\ntouches:\n  - src/foo.sh\nprogress:\n  step: ""\n---\n# Test\n'
undo_must_refuse "status dupliqué" $'---\nid: feat\nscope: test\ntitle: Test\nstatus: active\nstatus: done\ntype: feature\ndepends_on: []\ntouches:\n  - src/foo.sh\nprogress:\n  phase: done\n---\n# Test\n'
undo_must_refuse "frontmatter non refermé" $'---\nid: feat\nscope: test\ntitle: Test\nstatus: active\ntype: feature\nprogress:\n  phase: done\n# Test sans fermeture\n'

echo "✅ test-aic-undo-frontmatter-bound PASS"
