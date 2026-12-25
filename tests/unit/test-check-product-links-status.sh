#!/bin/bash
# test-check-product-links-status.sh — product/product-portfolio-loop.
#
# check-product-links.sh ne doit alerter que sur ce que dit la règle produit :
#   - la limite de trois porte sur les initiatives `active`, pas les brouillons ;
#   - un lien vers une initiative close n'est un écart que si la fiche liée est
#     encore ouverte (draft, planned, active).
# Les protections voisines (initiative introuvable, valeur hors liste) restent.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-product-links-status.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failures=0
fail() { echo "✗ $*" >&2; failures=$((failures + 1)); }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/product" "$tmp/.docs/features/core"
for script in _lib.sh build-feature-index.sh check-product-links.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
cat > "$tmp/.ai/config.yml" <<'YAML'
docs_root: ".docs"
project_id: "product-links-status-test"
YAML

# write_initiative <id> <status> [appetite]
write_initiative() {
  cat > "$tmp/.docs/features/product/$1.md" <<MD
---
id: $1
scope: product
title: $1
status: $2
type: feature
depends_on: []
touches: []
product:
  type: initiative
  bet: "pari"
  success_metric: "métrique"
  decision_state: explore
  next_decision_date: "2026-12-31"
  portfolio:
    appetite: ${3:-small}
---

# $1
MD
}

# write_slice <id> <status> <initiative>
write_slice() {
  cat > "$tmp/.docs/features/core/$1.md" <<MD
---
id: $1
scope: core
title: $1
status: $2
type: feature
depends_on: []
touches: []
product:
  initiative: product/$3
---

# $1
MD
}

run_check() { (cd "$tmp" && bash .ai/scripts/check-product-links.sh 2>&1); }

# --- 1. Trois actives et un brouillon : pas d'alerte de dispersion ---
write_initiative a1 active
write_initiative a2 active
write_initiative a3 active
write_initiative d1 draft
out="$(run_check)"
if grep -q "plus de 3 initiatives" <<< "$out"; then
  echo "$out"
  fail "3 actives + 1 brouillon : aucune alerte attendue"
fi

# --- 2. Quatre actives : alerte, avec le compte des seules actives ---
write_initiative a4 active
out="$(run_check)"
grep -qF "plus de 3 initiatives product active (4)" <<< "$out" \
  || { echo "$out"; fail "4 actives + 1 brouillon : alerte attendue avec le compte 4"; }

# --- 3. Initiative close : seule une fiche liée encore ouverte est signalée ---
rm -f "$tmp/.docs/features/product/"*.md
for closed in done deprecated archived; do
  write_initiative "i-$closed" "$closed"
  for feature_status in draft planned active done deprecated archived; do
    write_slice "f-$feature_status-on-$closed" "$feature_status" "i-$closed"
  done
done
out="$(run_check)"
for closed in done deprecated archived; do
  for feature_status in draft planned active; do
    grep -qF "core/f-$feature_status-on-$closed : lié à une initiative 'product/i-$closed' status=$closed" <<< "$out" \
      || { echo "$out"; fail "fiche $feature_status sur initiative $closed : alerte attendue"; }
  done
  for feature_status in done deprecated archived; do
    if grep -qF "core/f-$feature_status-on-$closed :" <<< "$out"; then
      fail "fiche $feature_status sur initiative $closed : aucune alerte attendue"
    fi
  done
done

# --- 4. Protections conservées, fiche close comprise ---
write_slice orphan done nulle-part
write_initiative hors-liste done enorme
out="$(run_check)"
grep -qF "core/orphan : product.initiative 'product/nulle-part' introuvable" <<< "$out" \
  || { echo "$out"; fail "initiative introuvable : alerte attendue même sur une fiche close"; }
grep -qF "product/hors-liste : product.portfolio.appetite='enorme' hors enum" <<< "$out" \
  || { echo "$out"; fail "valeur hors liste : alerte attendue"; }

[[ "$failures" -eq 0 ]] || { echo "✗ test-check-product-links-status : $failures échec(s)" >&2; exit 1; }
echo "✅ test-check-product-links-status PASS"
