#!/bin/bash
# Behavioral regressions for the optional capability contract, not snapshots.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/aic-utilities-test.XXXXXX")
mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.ai/project" "$tmp/.docs/features/core" "$tmp/Common Files" "$tmp/feature"
for script in _lib.sh build-feature-index.sh features-search.sh check-features.sh check-utility-capabilities.sh; do
  cp "$repo/.ai/scripts/$script" "$tmp/.ai/scripts/"
done
cp "$repo/.ai/schema/feature.schema.json" "$tmp/.ai/schema/"
cd "$tmp"
printf 'docs_root: ".docs"\nproject_id: "test"\n' > .ai/config.yml
printf 'implementation\n' > 'Common Files/export.cs'
printf 'duplicate\n' > feature/export.cs
cat > .ai/project/utility-roots.json <<'JSON'
{"version":1,"roots":[{"environment":"dotnet","root":"Common Files"}]}
JSON
cat > .docs/features/core/export.md <<'YAML'
---
id: export
scope: core
title: Tabular output
status: done
type: contract
capabilities: [dotnet/xlsx-export]
keywords: [spreadsheet]
depends_on: []
touches: [Common Files/export.cs]
---
YAML
bash .ai/scripts/build-feature-index.sh > original.json
gate() { bash .ai/scripts/check-utility-capabilities.sh --index "$1"; }
fail_case() {
  jq "$2" original.json > bad.json
  if gate bad.json > result.txt 2>&1; then echo "FAIL: $1"; exit 1; fi
  echo "PASS: $1"
}
gate original.json
fail_case duplicate-provider '.features += .features'
fail_case wrong-root '.features[0].touches = ["feature/export.cs"]'
fail_case root-prefix-collision '.features[0].touches = ["Common FilesOther/export.cs"]'
fail_case traversal '.features[0].touches = ["Common Files/../feature/export.cs"]'
fail_case missing-file '.features[0].touches = ["Common Files/missing.cs"]'
fail_case undeclared-environment '.features[0].capabilities = ["browser/xlsx-export"]'
fail_case wrong-type '.features[0].type = "feature"'
fail_case missing-keywords '.features[0].keywords = []'
fail_case malformed-capability '.features[0].capabilities = ["dotnet"]'
fail_case wildcard-hides-ownership '.features[0].touches = ["Common Files/**"]'
jq '.features += [(.features[0] | .status="deprecated")]' original.json > retired.json
gate retired.json
grep -q '1 provider documents checked' <(gate retired.json) \
  || { echo 'FAIL: retired provider counted as active'; exit 1; }
echo 'PASS: retired provider excluded from the count'

# Exception « outillage de maintenance non distribué » : un outil sous une racine
# déclarée, porté par une fiche ordinaire sans capacité, ne fait pas échouer le
# contrôle, qui ne valide que les capacités déclarées.
printf 'tool\n' > 'Common Files/maintenance-tool.cs'
jq '.features += [{"id":"maintenance","scope":"core","title":"Maintenance","status":"active","type":"feature","keywords":["outil interne"],"depends_on":[],"touches":["Common Files/maintenance-tool.cs"]}]' original.json > exempt.json
gate exempt.json > /dev/null || { echo 'FAIL: internal maintenance tool without capability rejected'; exit 1; }
echo 'PASS: internal maintenance tool without capability accepted'
# Two environments on one document: touches are matched against every root, so
# the document can never validate. Say it explicitly instead of blaming a root.
jq '.features[0].capabilities = ["dotnet/xlsx-export","browser/csv-export"]' original.json > multi.json
if gate multi.json > result.txt 2>&1; then echo 'FAIL: multi-environment accepted'; exit 1; fi
grep -q 'one environment per document' result.txt \
  || { echo 'FAIL: multi-environment message'; cat result.txt; exit 1; }
echo 'PASS: multi-environment rejected with a dedicated message'
cp .ai/project/utility-roots.json roots.json
jq '.roots += .roots' roots.json > .ai/project/utility-roots.json
if gate original.json > result.txt 2>&1; then echo 'FAIL: duplicate environment'; exit 1; fi
cp roots.json .ai/project/utility-roots.json
mv .ai/project/utility-roots.json roots.saved.json
if gate original.json > result.txt 2>&1; then echo 'FAIL: missing roots'; exit 1; fi
# No config + only retired providers stays a compatible no-op, like no capability.
jq '.features[0].status = "archived"' original.json > archived.json
gate archived.json
echo 'PASS: retired-only providers need no roots configuration'
printf '{"features":[]}' > empty.json
gate empty.json
mv roots.saved.json .ai/project/utility-roots.json
bash .ai/scripts/check-features.sh --no-write > result.txt 2>&1
[[ ! -e .ai/.feature-index.json ]] || { echo 'FAIL: gate writes cache'; exit 1; }
bash .ai/scripts/features-search.sh --json 'xlsx-export' > search.json
jq -e '.[0].id == "export" and .[0].status == "done"' search.json >/dev/null
echo 'PASS: capability search includes done without matching title/keywords'
sed 's/capabilities: \[dotnet\/xlsx-export\]/capabilities: nope/' .docs/features/core/export.md > malformed.md
cp malformed.md .docs/features/core/export.md
if bash .ai/scripts/check-features.sh --no-write > result.txt 2>&1; then echo 'FAIL: malformed YAML field'; exit 1; fi
# Exercise fallback parser using the same wrappers, with yq unavailable.
command() {
  if [[ "${1:-} ${2:-}" == '-v yq' ]]; then return 1; fi
  builtin command "$@"
}
export -f command
sed 's/capabilities: nope/capabilities: [dotnet\/xlsx-export]/' malformed.md > .docs/features/core/export.md
bash .ai/scripts/build-feature-index.sh > fallback.json
jq -e '.features[0].capabilities == ["dotnet/xlsx-export"]' fallback.json >/dev/null
bash .ai/scripts/check-features.sh --no-write > result.txt 2>&1
for bad in 'nope' 'null' '[""]' '[dotnet/xlsx-export, ""]' '[123]' ; do
  sed "s@capabilities: nope@capabilities: $bad@" malformed.md > .docs/features/core/export.md
  if bash .ai/scripts/check-features.sh --no-write > result.txt 2>&1; then
    echo "FAIL: fallback accepted $bad"; exit 1
  fi
done
echo 'PASS: fallback parser and validator (valid list and five malformed declarations)'
echo 'PASS utility capabilities (fixtures retained in temporary directory)'
