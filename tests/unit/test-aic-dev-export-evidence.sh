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
delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12
base: base
head: HEAD
reviewer: codex
verdict: go
source: session
level: trivial
---
Relecture complète.
PROOF

out="$(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12 --proof="$tmp/export/proof.md")"
grep -qF 'EVIDENCE_EXPORT: proof=.docs/features/workflow/demo/review/' <<<"$out"
proof_path="$(git -C "$project" diff --cached --name-only | grep '/review/')"
[[ -f "$project/$proof_path" ]]

printf '%s\n' '# discussion sûre' > "$tmp/export/discussion.md"
out="$(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12 --proof="$tmp/export/proof.md" --discussion="$tmp/export/discussion.md" --discussion-id=0042)"
grep -qF 'discussion=.docs/features/workflow/demo/review/discussion-0042.md' <<<"$out"
[[ -f "$project/.docs/features/workflow/demo/review/discussion-0042.md" ]]

# Une discussion existante différente doit bloquer avant copie/indexation
# d'une nouvelle preuve (aucun export partiel).
sed 's/delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12/delta: sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb/' "$tmp/export/proof.md" > "$tmp/export/new-proof.md"
printf '%s\n' '# autre discussion' > "$tmp/export/conflict-discussion.md"
before_index="$(git -C "$project" diff --cached --name-only)"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb --proof="$tmp/export/new-proof.md" --discussion="$tmp/export/conflict-discussion.md" --discussion-id=0042 >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]]
[[ ! -f "$project/.docs/features/workflow/demo/review/$(date +%F)-bbbbbbbb.md" ]] || { echo "FAIL: collision a copié une preuve partielle" >&2; exit 1; }
[[ "$(git -C "$project" diff --cached --name-only)" == "$before_index" ]] || { echo "FAIL: collision a modifié l'index" >&2; exit 1; }

# Une destination ignorée doit être refusée avant toute copie ou indexation.
sed 's/delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12/delta: sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd/' "$tmp/export/proof.md" > "$tmp/export/ignored-proof.md"
printf '%s\n' '.docs/features/workflow/demo/review/discussion-ignored.md' >> "$project/.git/info/exclude"
before_status="$(git -C "$project" status --short)"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" \
  --scope=workflow --id=demo --fingerprint=sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd --proof="$tmp/export/ignored-proof.md" \
  --discussion="$tmp/export/discussion.md" --discussion-id=ignored >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || { echo "FAIL: destination ignorée acceptée" >&2; exit 1; }
[[ ! -e "$project/.docs/features/workflow/demo/review/$(date +%F)-dddddddd.md" ]] || { echo "FAIL: preuve partielle copiée avant refus ignore" >&2; exit 1; }
[[ ! -e "$project/.docs/features/workflow/demo/review/discussion-ignored.md" ]] || { echo "FAIL: discussion ignorée copiée" >&2; exit 1; }
[[ "$(git -C "$project" status --short)" == "$before_status" ]] || { echo "FAIL: état modifié par destination ignorée" >&2; exit 1; }

# Une destination absente du worktree mais déjà ajoutée à l'index appartient à
# l'utilisateur : l'export la refuse sans la désindexer.
sed 's/delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12/delta: sha256:eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee/' "$tmp/export/proof.md" > "$tmp/export/index-only-proof.md"
index_only="$project/.docs/features/workflow/demo/review/$(date +%F)-eeeeeeee.md"
cp "$tmp/export/index-only-proof.md" "$index_only"
git -C "$project" add "${index_only#"$project/"}"
rm "$index_only"
before_status="$(git -C "$project" status --short)"
before_stage="$(git -C "$project" ls-files --stage)"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" \
  --scope=workflow --id=demo --fingerprint=sha256:eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee --proof="$tmp/export/index-only-proof.md" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || { echo "FAIL: destination déjà dans index acceptée" >&2; exit 1; }
[[ ! -e "$index_only" ]] || { echo "FAIL: destination index-only recréée" >&2; exit 1; }
[[ "$(git -C "$project" status --short)" == "$before_status" ]] || { echo "FAIL: état index-only modifié" >&2; exit 1; }
[[ "$(git -C "$project" ls-files --stage)" == "$before_stage" ]] || { echo "FAIL: index-only désindexé ou remplacé" >&2; exit 1; }

# Une copie peut créer un fichier partiel avant de rendre un code non nul. Les
# marqueurs de création doivent donc être armés avant les deux appels à cp.
sed 's/delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12/delta: sha256:ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff/' "$tmp/export/proof.md" > "$tmp/export/partial-proof.md"
mkdir -p "$tmp/fake-cp"
real_cp="$(command -v cp)"
cat > "$tmp/fake-cp/cp" <<'FAKE_CP'
#!/bin/bash
n="$(cat "$FAKE_CP_COUNT" 2>/dev/null || echo 0)"; n=$((n + 1)); printf '%s\n' "$n" > "$FAKE_CP_COUNT"
if [[ "$n" -eq 2 ]]; then printf '%s\n' 'copie partielle' > "$2"; exit 1; fi
exec "$REAL_CP" "$@"
FAKE_CP
chmod +x "$tmp/fake-cp/cp"
partial_proof="$project/.docs/features/workflow/demo/review/$(date +%F)-ffffffff.md"
partial_discussion="$project/.docs/features/workflow/demo/review/discussion-partial.md"
before_status="$(git -C "$project" status --short)"
before_stage="$(git -C "$project" ls-files --stage)"
rc=0
(cd "$project" && PATH="$tmp/fake-cp:$PATH" REAL_CP="$real_cp" FAKE_CP_COUNT="$tmp/cp-count" \
  bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" \
  --scope=workflow --id=demo --fingerprint=sha256:ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff --proof="$tmp/export/partial-proof.md" \
  --discussion="$tmp/export/discussion.md" --discussion-id=partial >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || { echo "FAIL: copie partielle acceptée" >&2; exit 1; }
[[ ! -e "$partial_proof" ]] || { echo "FAIL: preuve créée avant copie partielle conservée" >&2; exit 1; }
[[ ! -e "$partial_discussion" ]] || { echo "FAIL: fragment de discussion conservé" >&2; exit 1; }
[[ "$(git -C "$project" status --short)" == "$before_status" ]] || { echo "FAIL: statut modifié après copie partielle" >&2; exit 1; }
[[ "$(git -C "$project" ls-files --stage)" == "$before_stage" ]] || { echo "FAIL: index modifié après copie partielle" >&2; exit 1; }

# Si le second git add échoue, restaurer seulement les deux destinations : une
# modification indexée sans rapport et l'ancien index de la preuve survivent.
atomic="$tmp/atomic-project"
mkdir -p "$atomic/.ai/scripts" "$atomic/.docs/features/workflow/demo/review" "$tmp/fake-git"
cp "$source_root/.ai/scripts/_lib.sh" "$atomic/.ai/scripts/_lib.sh"
git -C "$atomic" init -q
git -C "$atomic" config user.email test@example.com
git -C "$atomic" config user.name Test
atomic_proof="$tmp/export/atomic-proof.md"
sed 's/delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12/delta: sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc/' "$tmp/export/proof.md" > "$atomic_proof"
atomic_dest="$atomic/.docs/features/workflow/demo/review/$(date +%F)-cccccccc.md"
printf '%s\n' 'ancienne preuve' > "$atomic_dest"
printf '%s\n' '# fiche' > "$atomic/.docs/features/workflow/demo.md"
printf '%s\n' 'base' > "$atomic/user.txt"
git -C "$atomic" add . && git -C "$atomic" commit -qm init
cp "$atomic_proof" "$atomic_dest"
printf '%s\n' 'ajout utilisateur' > "$atomic/user.txt"
git -C "$atomic" add user.txt
before_status="$(git -C "$atomic" status --short)"
before_stage="$(git -C "$atomic" ls-files --stage)"
before_cached="$(git -C "$atomic" diff --cached --binary)"
real_git="$(command -v git)"
cat > "$tmp/fake-git/git" <<'FAKE_GIT'
#!/bin/bash
if [[ "${1:-}" == add ]]; then
  n="$(cat "$FAKE_GIT_COUNT" 2>/dev/null || echo 0)"; n=$((n + 1)); printf '%s\n' "$n" > "$FAKE_GIT_COUNT"
  [[ "$n" -ne 2 ]] || exit 1
fi
exec "$REAL_GIT" "$@"
FAKE_GIT
chmod +x "$tmp/fake-git/git"
rc=0
(cd "$atomic" && PATH="$tmp/fake-git:$PATH" REAL_GIT="$real_git" FAKE_GIT_COUNT="$tmp/git-add-count" \
  bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" \
  --scope=workflow --id=demo --fingerprint=sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc --proof="$atomic_proof" \
  --discussion="$tmp/export/discussion.md" --discussion-id=rollback >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || { echo "FAIL: second git add en échec accepté" >&2; exit 1; }
[[ -f "$atomic_dest" ]] || { echo "FAIL: preuve existante supprimée" >&2; exit 1; }
cmp -s "$atomic_proof" "$atomic_dest" || { echo "FAIL: contenu de preuve existante altéré" >&2; exit 1; }
[[ ! -e "$atomic/.docs/features/workflow/demo/review/discussion-rollback.md" ]] || { echo "FAIL: discussion partielle conservée" >&2; exit 1; }
[[ "$(git -C "$atomic" status --short)" == "$before_status" ]] || { echo "FAIL: statut non restauré" >&2; exit 1; }
[[ "$(git -C "$atomic" ls-files --stage)" == "$before_stage" ]] || { echo "FAIL: index non restauré" >&2; exit 1; }
[[ "$(git -C "$atomic" diff --cached --binary)" == "$before_cached" ]] || { echo "FAIL: ajout utilisateur altéré" >&2; exit 1; }

printf 'password: valeur-secrete\n' >> "$tmp/export/proof.md"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12 --proof="$tmp/export/proof.md" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]]

sed -i.bak '$d' "$tmp/export/proof.md"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12 --proof="$tmp/export/proof.md" --discussion-id=0042 >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]

sed -i.bak 's/delta: sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12/delta: sha256:9999999999999999999999999999999999999999999999999999999999999999/' "$tmp/export/proof.md"
rc=0
(cd "$project" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo --fingerprint=sha256:abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12abcdef12 --proof="$tmp/export/proof.md" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 1 ]]

# Format réel : preuve écrite par adverse-review.sh (en-tête `delta: sha256:<hex>`)
# et empreinte rendue par delta-fingerprint.sh --staged, transmises telles quelles.
real="$tmp/real-project"
mkdir -p "$real/.ai/scripts" "$real/.docs/features/workflow" "$tmp/fake-agent"
cp "$source_root/.ai/scripts/_lib.sh" "$real/.ai/scripts/_lib.sh"
git -C "$real" init -q
git -C "$real" config user.email test@example.com
git -C "$real" config user.name Test
printf '# fiche\n' > "$real/.docs/features/workflow/demo.md"
printf 'v1\n' > "$real/code.txt"
git -C "$real" add . && git -C "$real" commit -qm init
printf 'v2\n' > "$real/code.txt"
git -C "$real" add code.txt
cat > "$tmp/fake-agent/codex" <<'FAKE_CODEX'
#!/bin/bash
out=""
while [[ $# -gt 0 ]]; do case "$1" in -o) out="$2"; shift 2 ;; *) shift ;; esac; done
printf 'Relecture complète.\nVERDICT: go\n' > "$out"
FAKE_CODEX
chmod +x "$tmp/fake-agent/codex"
review_out="$(cd "$real" && PATH="$tmp/fake-agent:$PATH" \
  bash "$source_root/.ai/scripts/adverse-review.sh" --adverse=codex --author=claude \
  --model=fake-model --effort=low --staged --out="$tmp/export/real-proof.md" 2>/dev/null)"
grep -qF 'ADVERSE_REVIEW: ok' <<<"$review_out" || { echo "FAIL: preuve réelle non produite : $review_out" >&2; exit 1; }
real_fp="$(cd "$real" && bash "$source_root/.ai/scripts/delta-fingerprint.sh" --staged)"
[[ "$real_fp" =~ ^sha256:[0-9a-f]{64}$ ]] || { echo "FAIL: empreinte inattendue '$real_fp'" >&2; exit 1; }
grep -qxF "delta: $real_fp" "$tmp/export/real-proof.md" || { echo "FAIL: en-tête de preuve sans l'empreinte réelle" >&2; exit 1; }
out="$(cd "$real" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo \
  --fingerprint="$real_fp" --proof="$tmp/export/real-proof.md")" || { echo "FAIL: empreinte réelle sha256:<hex> refusée" >&2; exit 1; }
real_hex="${real_fp#sha256:}"
grep -qF "EVIDENCE_EXPORT: proof=.docs/features/workflow/demo/review/$(date +%F)-${real_hex:0:8}.md" <<<"$out" \
  || { echo "FAIL: destination non nommée par les 8 premiers caractères hexadécimaux : $out" >&2; exit 1; }
# L'hexadécimal nu reste accepté : il est normalisé en sha256:<hex> avant comparaison.
out="$(cd "$real" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo \
  --fingerprint="$real_hex" --proof="$tmp/export/real-proof.md")" || { echo "FAIL: hexadécimal nu refusé" >&2; exit 1; }
# Un autre préfixe d'algorithme n'est pas une empreinte delta-fingerprint.sh.
rc=0
(cd "$real" && bash "$source_root/.ai/scripts/aic-dev-export-evidence.sh" --scope=workflow --id=demo \
  --fingerprint="md5:$real_hex" --proof="$tmp/export/real-proof.md" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]] || { echo "FAIL: préfixe inconnu accepté (rc=$rc)" >&2; exit 1; }
echo "PASS: aic-dev-export-evidence"
