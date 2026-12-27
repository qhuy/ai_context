#!/bin/bash
# test-check-features-yaml-strict.sh — core/feature-mesh.
#
# check-features (le gate) doit BLOQUER sur une fiche dont le frontmatter ne
# parse pas en YAML strict. Sinon le builder l'exclut silencieusement de l'index
# (build-feature-index.sh : warn + skip) et ses touches: cessent d'être couverts
# par les gates freshness/commit — régression invisible (finding #3 audit hebdo).
# Conditionné à yq v4 (même condition que le drop côté builder ; le fallback awk ne
# valide pas le YAML). Un autre yq ne doit accuser aucune fiche ni vider l'index.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-check-features-yaml.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/test" "$tmp/src"
for s in check-features.sh build-feature-index.sh _lib.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "check-features-yaml-test"\n' > "$tmp/.ai/config.yml"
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

# yq écrit en Python : numéro de version en 4.x, mais `-o=json` refusé.
mkdir -p "$tmp/bin"
cat > "$tmp/bin/yq" <<'SH'
#!/bin/sh
[ "$1" = "--version" ] && { echo "yq 4.4.5"; exit 0; }
echo "yq: error: argument files: can't open '.'" >&2
exit 2
SH
chmod +x "$tmp/bin/yq"
(
  cd "$tmp"
  out="$(PATH="$tmp/bin:$PATH" bash .ai/scripts/check-features.sh --no-write 2>&1)" \
    || { echo "$out"; fail "yq en Python : fiche saine refusée"; }
  grep -qF "le yq du PATH (yq 4.4.5) n'est pas yq v4 de mikefarah" <<<"$out" \
    || { echo "$out"; fail "yq en Python : cause non annoncée"; }
  ids="$(PATH="$tmp/bin:$PATH" bash .ai/scripts/build-feature-index.sh 2>/dev/null | jq -r '.features[].id')"
  [[ "$ids" == valid ]] || fail "yq en Python : fiche absente de l'index (reçu « $ids »)"

  # Un chemin de gabarit contient des apostrophes : la lecture sans yq v4 les garde, et la fiche
  # d'une capacité technique n'est pas refusée.
  module="modele/{% if back == 'dotnet' %}api{% endif %}/src"
  mkdir -p "$module" .ai/project
  printf 'x\n' > "$module/Outil.cs"
  printf '{"version":1,"roots":[{"environment":"back","root":"%s"}]}\n' "$module" > .ai/project/utility-roots.json
  cp "$repo_root/.ai/scripts/check-utility-capabilities.sh" .ai/scripts/
  sed -e 's/^id: valid/id: outil/' -e 's/^type: feature/type: contract/' \
    -e "s#^  - src/real.ts#  - \"$module/Outil.cs\"\nkeywords: [outil]\ncapabilities: [back/outil]#" \
    .docs/features/test/valid.md > .docs/features/test/outil.md
  out="$(PATH="$tmp/bin:$PATH" bash .ai/scripts/check-features.sh --no-write 2>&1)" \
    || { echo "$out"; fail "yq en Python : chemin avec apostrophes refusé"; }
  grep -qF '1 provider documents checked' <<<"$out" || { echo "$out"; fail "yq en Python : capacité technique non contrôlée"; }
  rm -r .docs/features/test/outil.md .ai/project modele
)

if ! ( . "$repo_root/.ai/scripts/_lib.sh"; yq_v4 ); then
  echo "⏭️  test-check-features-yaml-strict : volet YAML strict SKIP (yq v4 absent)"
  exit 0
fi

# Fiche malformée : flow-seq non fermée → yq échoue, mais grep voit toutes les
# clés (id/scope/title/status/depends_on/touches). C'est le cas exact du finding
# #3 : grep-passable mais YAML illisible → droppée par le builder sans le gate.
cat > "$tmp/.docs/features/test/broken.md" <<'MD'
---
id: broken
scope: test
title: Broken
status: active
type: feature
depends_on: []
touches: [src/real.ts, src/other.ts
---
# Broken
MD

(
  cd "$tmp"
  set +e
  out="$(bash .ai/scripts/check-features.sh --no-write 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "$out"; fail "fiche YAML malformée aurait dû faire échouer le gate"; }
  grep -q "YAML invalide" <<<"$out" || { echo "$out"; fail "message 'YAML invalide' attendu absent"; }
  grep -q "broken.md" <<<"$out" || { echo "$out"; fail "le fichier malformé devrait être nommé"; }

  # Contrôle : la fiche valide seule passe (le gate ne sur-bloque pas).
  rm .docs/features/test/broken.md
  bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || fail "fiche valide seule devrait passer"
)

echo "✅ test-check-features-yaml-strict PASS"
