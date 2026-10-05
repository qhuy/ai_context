#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-export.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
project="$tmp/project"
mkdir -p "$project/.ai/scripts" "$project/.docs/features/workflow/demo" "$tmp/export"
cp "$source_root/.ai/scripts/_lib.sh" "$project/.ai/scripts/_lib.sh"
git -C "$project" init -q
git -C "$project" config user.email test@example.com
git -C "$project" config user.name Test
printf '# fiche\n' > "$project/.docs/features/workflow/demo.md"
git -C "$project" add . && git -C "$project" commit -qm init
cat > "$tmp/export/proof.md" <<'PROOF'
---
delta: abcdef123456
base: base
head: HEAD
reviewer: codex
verdict: go
source: session
level: trivial
---
Relecture complète.
PROOF

out="$(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=abcdef123456 --proof="$tmp/export/proof.md")"
grep -qF 'EVIDENCE_EXPORT: proof=.docs/features/workflow/demo/review/' <<<"$out"
proof_path="$(git -C "$project" diff --cached --name-only | grep '/review/')"
[[ -f "$project/$proof_path" ]]

printf '%s\n' '# discussion sûre' > "$tmp/export/discussion.md"
out="$(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=abcdef123456 --proof="$tmp/export/proof.md" --discussion="$tmp/export/discussion.md" --discussion-id=0042)"
grep -qF 'discussion=.docs/features/workflow/demo/review/discussion-0042.md' <<<"$out"
[[ -f "$project/.docs/features/workflow/demo/review/discussion-0042.md" ]]

# Une discussion existante différente doit bloquer avant copie/indexation
# d'une nouvelle preuve (aucun export partiel).
sed 's/delta: abcdef123456/delta: bbbbbbbb1234/' "$tmp/export/proof.md" > "$tmp/export/new-proof.md"
printf '%s\n' '# autre discussion' > "$tmp/export/conflict-discussion.md"
before_index="$(git -C "$project" diff --cached --name-only)"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=bbbbbbbb1234 --proof="$tmp/export/new-proof.md" --discussion="$tmp/export/conflict-discussion.md" --discussion-id=0042 >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]]
[[ ! -f "$project/.docs/features/workflow/demo/review/$(date +%F)-bbbbbbbb.md" ]] || { echo "FAIL: collision a copié une preuve partielle" >&2; exit 1; }
[[ "$(git -C "$project" diff --cached --name-only)" == "$before_index" ]] || { echo "FAIL: collision a modifié l'index" >&2; exit 1; }

printf 'password: valeur-secrete\n' >> "$tmp/export/proof.md"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=abcdef123456 --proof="$tmp/export/proof.md" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]]

sed -i.bak '$d' "$tmp/export/proof.md"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=abcdef123456 --proof="$tmp/export/proof.md" --discussion-id=0042 >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]

sed -i.bak 's/delta: abcdef123456/delta: 99999999/' "$tmp/export/proof.md"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=abcdef123456 --proof="$tmp/export/proof.md" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]]
echo "PASS: aic-dev-export-evidence"
