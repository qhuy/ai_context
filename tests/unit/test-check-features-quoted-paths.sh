#!/bin/bash
# test-check-features-quoted-paths.sh — core/feature-mesh.
#
# Un chemin de `touches` peut porter des espaces et des apostrophes : c'est le
# cas des dossiers de techno du gabarit (`template/apps/{% if back_tech == 'go' %}api{% endif %}`).
# check-features retire seulement les guillemets qui entourent la valeur YAML,
# jamais ceux du chemin lui-même : un fichier réel est reconnu, un fichier
# absent reste refusé (core/starter-go-api, revue Codex ronde 2).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-check-features-quoted.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/test"
for s in check-features.sh build-feature-index.sh _lib.sh check-utility-capabilities.sh; do
  [[ -f "$repo_root/.ai/scripts/$s" ]] && cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "check-features-quoted-test"\n' > "$tmp/.ai/config.yml"
dir="$tmp/tpl/{% if back_tech == 'go' %}api{% endif %}"
mkdir -p "$dir/platform"
printf 'package platform\n' > "$dir/platform/page.go"

fiche() { # <id> <touch>
  cat > "$tmp/.docs/features/test/$1.md" <<MD
---
id: $1
scope: test
title: Quoted
status: active
type: feature
depends_on: []
touches:
  - "$2"
---
# Quoted
MD
}

fiche quoted "tpl/{% if back_tech == 'go' %}api{% endif %}/platform/page.go"
( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write ) >"$tmp/ok.log" 2>&1 \
  || { cat "$tmp/ok.log"; fail "un fichier réel dont le chemin porte des apostrophes et des espaces est refusé"; }
rm "$tmp/.docs/features/test/quoted.md"
fiche missing "tpl/{% if back_tech == 'go' %}api{% endif %}/platform/absent.go"
if ( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write ) >"$tmp/ko.log" 2>&1; then
  fail "un fichier absent dont le chemin porte des apostrophes est accepté"
fi
grep -q "ne résout aucun chemin réel" "$tmp/ko.log" || { cat "$tmp/ko.log"; fail "refus attendu : chemin sans fichier réel"; }
echo "✅ test-check-features-quoted-paths PASS"
