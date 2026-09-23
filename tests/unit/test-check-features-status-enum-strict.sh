#!/bin/bash
# test-check-features-status-enum-strict.sh — quality/feature-schema-validator (pilotage P10a).
#
# check-features (le gate) doit BLOQUER sur une fiche dont `status` est hors
# de l'enum du schéma (draft|active|done|deprecated|archived). Avant ce
# durcissement, une valeur hors enum ne déclenchait qu'un warning — un statut
# invalide (ex: `published`, confondu avec l'enum du schéma knowledge) passait
# silencieusement la CI.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-check-features-status-enum.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/test" "$tmp/src"
for s in check-features.sh build-feature-index.sh _lib.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "check-features-status-enum-test"\n' > "$tmp/.ai/config.yml"
printf 'real\n' > "$tmp/src/real.ts"

# Fiche valide (contrôle).
cat > "$tmp/.docs/features/test/valid.md" <<'MD'
---
id: valid
scope: test
title: Valid
status: active
type: feature
depends_on: []
touches:
  - src/real.ts
---
# Valid
MD

# Fiche avec status hors enum (ex. valeur du schéma knowledge, pas du schéma
# feature — confusion réelle observée pendant l'audit du 2026-07-23).
cat > "$tmp/.docs/features/test/bad-status.md" <<'MD'
---
id: bad-status
scope: test
title: Bad status
status: published
type: feature
depends_on: []
touches:
  - src/real.ts
---
# Bad status
MD

(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "status hors enum aurait dû faire échouer le gate"; }
  echo "$out" | grep -q "hors enum" || { echo "$out"; fail "message 'hors enum' attendu absent"; }
  echo "$out" | grep -q "bad-status.md" || { echo "$out"; fail "le fichier fautif devrait être nommé"; }

  # Contrôle : la fiche valide seule passe (le gate ne sur-bloque pas).
  rm .docs/features/test/bad-status.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer"
)

# Statut présent mais VIDE (`status: ""`) : hors enum, bloquant lui aussi (revue adverse
# n°6 du lot garde de scellement : les hooks scellent une clé vide, le gate doit la rejeter).
cat > "$tmp/.docs/features/test/empty-status.md" <<'MD'
---
id: empty-status
scope: test
title: Empty status
status: ""
type: feature
depends_on: []
touches:
  - src/real.ts
---
# Empty status
MD
(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "status vide (clé présente) aurait dû faire échouer le gate"; }
  echo "$out" | grep -q "hors enum" || { echo "$out"; fail "message 'hors enum' attendu absent pour status vide"; }
  echo "$out" | grep -q "empty-status.md" || { echo "$out"; fail "le fichier au status vide devrait être nommé"; }
  rm .docs/features/test/empty-status.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait du status vide"
)

# Espace interne dans une valeur quotée (`"act ive"`) : hors enum (revue adverse n°7 : l'ancienne
# extraction supprimait tous les espaces et lisait `active`).
cat > "$tmp/.docs/features/test/spaced-status.md" <<'MD'
---
id: spaced-status
scope: test
title: Spaced status
status: "act ive"
type: feature
depends_on: []
touches:
  - src/real.ts
---
# Spaced status
MD
(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "status \"act ive\" aurait dû faire échouer le gate"; }
  echo "$out" | grep -q "spaced-status.md" || { echo "$out"; fail "le fichier au status espacé devrait être nommé"; }
  rm .docs/features/test/spaced-status.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait du status espacé"
)

# Clé `status` dupliquée (`active` puis `done`) : ambiguë, bloquante, nommée (revue adverse n°8).
cat > "$tmp/.docs/features/test/dup-status.md" <<'MD'
---
id: dup-status
scope: test
title: Dup status
status: active
type: feature
status: done
depends_on: []
touches:
  - src/real.ts
---
# Dup status
MD
(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "status dupliqué aurait dû faire échouer le gate"; }
  echo "$out" | grep -q "dupliquée" || { echo "$out"; fail "message 'dupliquée' attendu absent"; }
  echo "$out" | grep -q "dup-status.md" || { echo "$out"; fail "le fichier au status dupliqué devrait être nommé"; }
  rm .docs/features/test/dup-status.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait du status dupliqué"
)

# `progress.phase` dupliquée, puis bloc `progress:` dupliqué avec `phase` dans un seul : ambigus,
# bloquants (revue adverse n°9 : une phase hors enum reste un warning, l'ambiguïté non).
for variant in same-block split-blocks; do
  if [[ "$variant" == same-block ]]; then
    prog=$'progress:\n  phase: spec\n  phase: review'
  else
    prog=$'progress:\n  phase: spec\ntype: feature\nprogress:\n  step: "s"'
  fi
  cat > "$tmp/.docs/features/test/dup-phase.md" <<MD
---
id: dup-phase
scope: test
title: Dup phase
status: active
type: feature
depends_on: []
touches:
  - src/real.ts
$prog
---
# Dup phase
MD
  (
    cd "$tmp"
    set +e
    out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
    rc=$?
    set -e
    [[ "$rc" -ne 0 ]] || { echo "$out"; fail "progress.phase ambiguë ($variant) aurait dû faire échouer le gate"; }
    echo "$out" | grep -q "dupliqué" || { echo "$out"; fail "message 'dupliqué' attendu absent ($variant)"; }
    echo "$out" | grep -q "dup-phase.md" || { echo "$out"; fail "le fichier à la phase ambiguë devrait être nommé ($variant)"; }
    rm .docs/features/test/dup-phase.md
    bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait ($variant)"
  )
done

# Valeur utilisateur `"!ambiguous"` unique sur `progress.phase` : simple valeur hors enum ⇒ warning,
# le gate PASSE (revue adverse n°10 : plus de collision avec une sentinelle).
cat > "$tmp/.docs/features/test/weird-phase.md" <<'MD'
---
id: weird-phase
scope: test
title: Weird phase
status: active
type: feature
depends_on: []
touches:
  - src/real.ts
progress:
  phase: "!ambiguous"
---
# Weird phase
MD
(
  cd "$tmp"
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "une phase unique '!ambiguous' n'est qu'une valeur hors enum : le gate ne doit pas bloquer"
  rm .docs/features/test/weird-phase.md
)
# Fiche sans frontmatter : illisible (état 2), bloquante.
printf '# sans frontmatter\nstatus: active\n' > "$tmp/.docs/features/test/no-frontmatter.md"
(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "une fiche sans frontmatter aurait dû faire échouer le gate"; }
  rm .docs/features/test/no-frontmatter.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait de la fiche sans frontmatter"
)

# Graphie non canonique équivalente (`status : done` sous `status: active`) : indéterminable, bloquante (revue n°11).
cat > "$tmp/.docs/features/test/noncanon-status.md" <<'MD'
---
id: noncanon-status
scope: test
title: Noncanon status
status: active
status : done
type: feature
depends_on: []
touches:
  - src/real.ts
---
# Noncanon status
MD
(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "une graphie non canonique de status aurait dû faire échouer le gate"; }
  echo "$out" | grep -q "non canonique" || { echo "$out"; fail "message 'non canonique' attendu absent"; }
  echo "$out" | grep -q "noncanon-status.md" || { echo "$out"; fail "le fichier à la graphie non canonique devrait être nommé"; }
  rm .docs/features/test/noncanon-status.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait de la graphie non canonique"
)

# `progress.phase` indéterminable (revue n°12) : `progress :` puis `phase` indentée de quatre espaces →
# bloquants ; `phase:` vide → warning seulement, le gate passe.
for variant in noncanon-parent deep-child; do
  if [[ "$variant" == noncanon-parent ]]; then prog=$'progress :\n  phase: spec'; else prog=$'progress:\n    phase: spec'; fi
  cat > "$tmp/.docs/features/test/indet-phase.md" <<MD
---
id: indet-phase
scope: test
title: Indet phase
status: active
type: feature
depends_on: []
touches:
  - src/real.ts
$prog
---
# Indet phase
MD
  (
    cd "$tmp"
    set +e
    out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
    rc=$?
    set -e
    [[ "$rc" -ne 0 ]] || { echo "$out"; fail "progress.phase indéterminable ($variant) aurait dû faire échouer le gate"; }
    echo "$out" | grep -q "indéterminable" || { echo "$out"; fail "message 'indéterminable' attendu absent ($variant)"; }
    echo "$out" | grep -q "indet-phase.md" || { echo "$out"; fail "le fichier devrait être nommé ($variant)"; }
    rm .docs/features/test/indet-phase.md
    bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer après retrait ($variant)"
  )
done
cat > "$tmp/.docs/features/test/empty-phase.md" <<'MD'
---
id: empty-phase
scope: test
title: Empty phase
status: active
type: feature
depends_on: []
touches:
  - src/real.ts
progress:
  phase:
---
# Empty phase
MD
(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -eq 0 ]] || { echo "$out"; fail "une phase présente mais vide n'est qu'un warning : le gate doit passer"; }
  echo "$out" | grep -q "progress.phase='' hors enum" || { echo "$out"; fail "warning 'progress.phase='' hors enum' attendu"; }
  rm .docs/features/test/empty-phase.md
)

echo "✅ test-check-features-status-enum-strict PASS"
