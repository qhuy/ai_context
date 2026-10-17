#!/bin/bash
# Le vrai commit-msg conserve ses refus et avertit sans bloquer pour la revue.
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-review-warning.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
mkdir -p "$tmp/repo/.ai" "$tmp/repo/.githooks" "$tmp/repo/.docs/features/back" "$tmp/repo/src"
cp -R "$repo_root/.ai/scripts" "$tmp/repo/.ai/scripts"
cp -R "$repo_root/.ai/schema" "$tmp/repo/.ai/schema"
cp "$repo_root/.githooks/commit-msg" "$tmp/repo/.githooks/commit-msg"
chmod +x "$tmp/repo/.githooks/commit-msg"
printf 'docs_root: ".docs"\nproject_id: "review-warning-test"\n' > "$tmp/repo/.ai/config.yml"
cat > "$tmp/repo/.docs/features/back/probe.md" <<'FEATURE'
---
id: probe
scope: back
title: Probe
status: active
type: feature
depends_on: []
touches:
  - src/app.ts
---
# Probe
FEATURE
cd "$tmp/repo"
git init -q
git config user.email test@example.com
git config user.name Test
git config core.hooksPath /dev/null
printf 'seed\n' > note.txt
printf 'seed\n' > src/app.ts
git add -A
git -c commit.gpgsign=false commit -qm 'chore: état initial'
git config core.hooksPath .githooks

# Une absence de preuve devient un message, jamais un refus supplémentaire.
printf 'change\n' > note.txt
git add note.txt
git -c commit.gpgsign=false commit -m 'chore: modifier la note' > "$tmp/missing.log" 2>&1 \
  || fail "commit historiquement valide refusé"
grep -q 'AIC_REVIEW_WARNING:' "$tmp/missing.log" || fail "avertissement absent"
grep -q 'REVIEW_EVIDENCE: missing' "$tmp/missing.log" || fail "diagnostic de preuve absent"

# Une preuve valide pour le changement indexé ne produit pas de faux avertissement.
printf 'encore\n' > note.txt
git add note.txt
fp="$(bash .ai/scripts/delta-fingerprint.sh --staged)"
mkdir -p .docs/features/quality/example/review
printf -- '---\ndelta: %s\nbase:\nhead:\nreviewer: claude\nverdict: go\nsource: adverse-review\nlevel: risky\ncrossed: yes\n---\nRevue synthétique de fixture.\nVERDICT: go\n' "$fp" \
  > .docs/features/quality/example/review/2026-10-17-fixture.md
git add .docs/features/quality/example/review/2026-10-17-fixture.md
git -c commit.gpgsign=false commit -m 'chore: livrer la note relue' > "$tmp/valid.log" 2>&1 \
  || fail "preuve valide refusée"
if grep -q 'AIC_REVIEW_WARNING:' "$tmp/valid.log"; then fail "faux avertissement sur preuve valide"; fi

# Les refus historiques sont inchangés et aucun commit n'est créé.
printf 'suite\n' > note.txt
git add note.txt
before="$(git rev-parse HEAD)"
if git -c commit.gpgsign=false commit -m 'message invalide' > "$tmp/message.log" 2>&1; then fail "message invalide accepté"; fi
[[ "$(git rev-parse HEAD)" == "$before" ]] || fail "commit créé malgré le message"
if git -c commit.gpgsign=false commit -m 'feat: sans fiche' > "$tmp/feature.log" 2>&1; then fail "feat sans fiche accepté"; fi
[[ "$(git rev-parse HEAD)" == "$before" ]] || fail "commit créé malgré la fiche absente"
git reset -q
printf 'régression\n' > src/app.ts
git add src/app.ts
if git -c commit.gpgsign=false commit -m 'fix: sans trace documentaire' > "$tmp/freshness.log" 2>&1; then fail "fraîcheur stricte contournée"; fi
[[ "$(git rev-parse HEAD)" == "$before" ]] || fail "commit créé malgré la fraîcheur"
git reset -q
git checkout -- src/app.ts

# Même une erreur imprévue du vérificateur reste un avertissement.
printf '#!/bin/bash\necho erreur-de-fixture\nexit 9\n' > .ai/scripts/check-review-evidence.sh
printf 'autre\n' > note.txt
git add note.txt
env SHELLOPTS=errexit git -c commit.gpgsign=false commit -m 'chore: erreur de vérification signalée' > "$tmp/error.log" 2>&1 \
  || fail "erreur de revue devenue bloquante"
grep -q 'AIC_REVIEW_WARNING:' "$tmp/error.log" || fail "erreur non signalée"
rm .ai/scripts/check-review-evidence.sh
printf 'fin\n' > note.txt
git add note.txt
git -c commit.gpgsign=false commit -m 'chore: outil absent signalé' > "$tmp/absent.log" 2>&1 \
  || fail "outil absent devenu bloquant"
grep -q 'AIC_REVIEW_WARNING:' "$tmp/absent.log" || fail "outil absent non signalé"
echo 'PASS test-commit-review-warning : avertissements, preuve valide et refus historiques'
