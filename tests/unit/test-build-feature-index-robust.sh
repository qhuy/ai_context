#!/bin/bash
# test-build-feature-index-robust.sh — core/feature-index-cache.
#
# Une fiche au frontmatter YAML malformé ne doit PAS faire planter build-feature-index
# (qui casserait en cascade tous les hooks). Elle est ignorée (warn) ; l'index reste
# valide et contient les autres fiches.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-bfi-robust.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/test"
for s in _lib.sh build-feature-index.sh; do cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"; done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "bfi-robust-test"\n' > "$tmp/.ai/config.yml"

# 2 fiches valides
for id in good-a good-b; do
  printf -- '---\nid: %s\nscope: test\ntitle: %s\nstatus: active\ntype: feature\ndepends_on: []\ntouches:\n  - src/%s.ts\n---\n# %s\n' "$id" "$id" "$id" "$id" > "$tmp/.docs/features/test/$id.md"
done
# 1 fiche malformée : titre non quoté finissant par deux-points → YAML invalide
printf -- '---\nid: bad\nscope: test\ntitle: Titre casse finissant par deux points:\nstatus: active\n---\n# bad\n' > "$tmp/.docs/features/test/bad.md"
# 1 fiche lisible mais dangereuse pour les clés/path worklog → ignorée.
printf -- '---\nid: "../escape"\nscope: test\ntitle: Invalid id\nstatus: active\ntype: feature\ndepends_on: []\ntouches:\n  - src/escape.ts\n---\n# invalid\n' > "$tmp/.docs/features/test/invalid-id.md"

cd "$tmp"
set +e
out="$(bash .ai/scripts/build-feature-index.sh 2>/tmp/bfi-robust.err)"; rc=$?
set -e

[[ "$rc" -eq 0 ]] || fail "build-feature-index doit exit 0 malgré une fiche malformée (a planté, rc=$rc)"
echo "$out" | jq -e . >/dev/null 2>&1 || fail "l'index produit doit être un JSON valide"
echo "$out" | jq -e '.features[] | select(.id == "good-a")' >/dev/null || fail "good-a doit être présent"
echo "$out" | jq -e '.features[] | select(.id == "good-b")' >/dev/null || fail "good-b doit être présent"
echo "$out" | jq -e '.features[] | select(.id == "../escape")' >/dev/null 2>&1 && fail "la fiche à id invalide ne doit pas être indexée"
grep -q "id='../escape' invalide" /tmp/bfi-robust.err || fail "un avertissement doit signaler l'id invalide ignoré"

# Comportement spécifique au parseur yq v4 (sinon le fallback awk tolère et inclut).
if command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -E 'v?4\.' >/dev/null; then
  echo "$out" | jq -e '.features[] | select(.id == "bad")' >/dev/null 2>&1 && fail "la fiche malformée 'bad' ne doit PAS être dans l'index (yq)"
  grep -q 'illisible' /tmp/bfi-robust.err || fail "un avertissement doit signaler la fiche ignorée (yq)"
  echo "  (yq v4 : fiche malformée ignorée + warning ✓)"
else
  echo "  (yq absent : fallback awk tolérant, pas de crash — OK)"
fi

# Liste des fiches écrite dans un tube plein : avec Bash 3.2, une boucle du shell qui écrit
# dans un tube pendant que son propre processus enfant se termine perd son écriture
# (« printf: write error: Interrupted system call »). Un tri retardé remplit le tube ; plus
# de 64 Ko de chemins y bloquent l'écrivain pendant que le parcours des fiches finit.
long_scope="$(printf 's%.0s' {1..200})"
long_name="$(printf 'f%.0s' {1..100})"
mkdir -p "$tmp/long/.ai/scripts" "$tmp/long/.ai/schema" "$tmp/long/.docs/features/$long_scope" "$tmp/bin"
cp "$tmp/.ai/scripts/"*.sh "$tmp/long/.ai/scripts/"
cp "$tmp/.ai/schema/feature.schema.json" "$tmp/long/.ai/schema/"
cp "$tmp/.ai/config.yml" "$tmp/long/.ai/config.yml"
for i in {101..350}; do
  printf -- '---\nid: f%s\nscope: test\ntitle: f%s\nstatus: active\ntype: feature\ndepends_on: []\ntouches: []\n---\n' "$i" "$i" \
    > "$tmp/long/.docs/features/$long_scope/$long_name$i.md"
done
printf '#!/bin/sh\nsleep 1\nexec "%s" "$@"\n' "$(command -v sort)" > "$tmp/bin/sort"
chmod +x "$tmp/bin/sort"
rc=0
out="$(PATH="$tmp/bin:$PATH" bash "$tmp/long/.ai/scripts/build-feature-index.sh" 2>"$tmp/long.err")" || rc=$?
[[ "$rc" -eq 0 && ! -s "$tmp/long.err" ]] \
  || fail "liste longue, tri lent : code $rc, sortie d'erreur attendue vide : $(cut -c1-300 "$tmp/long.err" | head -n 3)"
[[ "$(jq '.features | length' <<<"$out")" == 250 ]] || fail "liste longue, tri lent : $(jq '.features | length' <<<"$out") fiches indexées, 250 attendues"
echo "  (liste longue, tri lent : 250 fiches, aucune erreur d'écriture ✓)"

# Même défaut dans find_feature_docs (_lib.sh), sous arrêt à la première erreur, comme les
# scripts qui l'appellent : un lecteur lent bloque l'écrivain, et un find qui attend une
# demi-seconde avant de finir se termine pendant ce blocage.
mkdir -p "$tmp/bin-find"
printf '#!/bin/sh\n"%s" "$@"\nrc=$?\nsleep 0.5\nexit $rc\n' "$(type -P find)" > "$tmp/bin-find/find"
chmod +x "$tmp/bin-find/find"
rc=0
n="$(cd "$tmp/long" && PATH="$tmp/bin-find:$PATH" bash -c 'set -euo pipefail; . .ai/scripts/_lib.sh; find_feature_docs .docs/features | { sleep 1; tr -cd "\\0" | wc -c | tr -d " "; }' 2>"$tmp/find.err")" || rc=$?
[[ "$rc" -eq 0 && "$n" == 250 && ! -s "$tmp/find.err" ]] \
  || fail "find_feature_docs, lecteur lent : code $rc, $n fiches listées sur 250 : $(cut -c1-300 "$tmp/find.err" | head -n 3)"
echo "  (find_feature_docs, lecteur lent : 250 fiches ✓)"

echo "✅ test-build-feature-index-robust PASS"
