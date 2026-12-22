#!/bin/bash
# test-check-commit-features-relevance.sh — workflow/git-hooks + quality/doc-freshness.
#
# Un commit feat: ne doit pas passer seulement parce qu'une fiche quelconque est
# staged. La fiche/worklog staged doit couvrir au moins un fichier non-doc du
# commit via touches:.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-commit-relevance.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/back" "$tmp/src"
for s in check-commit-features.sh check-feature-freshness.sh build-feature-index.sh _lib.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "commit-relevance-test"\n' > "$tmp/.ai/config.yml"

cat > "$tmp/.docs/features/back/real.md" <<'MD'
---
id: real
scope: back
title: Real
status: active
type: feature
depends_on: []
touches:
  - src/app.ts
---
# Real
MD

cat > "$tmp/.docs/features/back/unrelated.md" <<'MD'
---
id: unrelated
scope: back
title: Unrelated
status: active
type: feature
depends_on: []
touches:
  - src/other.ts
---
# Unrelated
MD

printf '# Real worklog\n' > "$tmp/.docs/features/back/real.worklog.md"

(
  cd "$tmp"
  git init -q
  git config user.email "test@example.com"
  git config user.name "test"
  git config core.hooksPath /dev/null
  printf 'seed\n' > src/app.ts
  printf 'seed\n' > src/other.ts
  git add -A >/dev/null
  git commit -qm "chore: seed"

  printf 'changed\n' > src/app.ts
  printf '\n- unrelated doc\n' >> .docs/features/back/unrelated.md
  git add src/app.ts .docs/features/back/unrelated.md >/dev/null
  set +e
  out="$(CLAUDE_COMMIT_MSG="feat: wrong feature doc" bash .ai/scripts/check-commit-features.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || fail "feat: avec fiche sans rapport aurait dû être refusé"
  grep -q "aucune ne couvre" <<<"$out" \
    || fail "message attendu absent pour fiche sans rapport"

  git reset -q
  git checkout -q -- src/app.ts .docs/features/back/unrelated.md

  printf 'changed\n' > src/app.ts
  printf '\n- real doc\n' >> .docs/features/back/real.md
  git add src/app.ts .docs/features/back/real.md >/dev/null
  CLAUDE_COMMIT_MSG="feat: real feature doc" bash .ai/scripts/check-commit-features.sh >/dev/null

  git reset -q
  git checkout -q -- src/app.ts .docs/features/back/real.md

  printf 'changed via worklog\n' > src/app.ts
  printf '\n- real worklog\n' >> .docs/features/back/real.worklog.md
  git add src/app.ts .docs/features/back/real.worklog.md >/dev/null
  CLAUDE_COMMIT_MSG="feat: real feature worklog" bash .ai/scripts/check-commit-features.sh >/dev/null

  printf 'message invalide via fichier\n' > msg.txt
  payload='{"tool_name":"Bash","tool_input":{"command":"git commit -F msg.txt"}}'
  set +e
  out="$(printf '%s\n' "$payload" | bash .ai/scripts/check-commit-features.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || fail "PreToolUse git commit -F aurait dû extraire et refuser le message invalide"

  payload='{"tool_name":"Bash","tool_input":{"command":"git commit --message=\"message invalide via option\""}}'
  set +e
  out="$(printf '%s\n' "$payload" | bash .ai/scripts/check-commit-features.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || fail "PreToolUse git commit --message= aurait dû extraire et refuser le message invalide"

  # AGT-7 : couverture élargie des formes non exercées ci-dessus, + régression
  # P1 (ordre des elif -m avant --message=). Index propre pour ne pas dépendre
  # du staging laissé par les blocs précédents.
  git reset -q
  run_check() {
    jq -nc --arg cmd "$1" '{tool_name: "Bash", tool_input: {command: $cmd}}' \
      | bash .ai/scripts/check-commit-features.sh >/dev/null 2>&1
  }

  set +e; run_check 'git commit -F "msg.txt"'; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "-F \"msg.txt\" (quoté double) aurait dû être extrait et refusé"

  set +e; run_check "git commit -F 'msg.txt'"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "-F 'msg.txt' (quoté simple) aurait dû être extrait et refusé"

  set +e; run_check "git commit -F $tmp/msg.txt"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "-F <chemin absolu> aurait dû être extrait et refusé"

  printf 'fix: valide via -F collé\n' > glued.txt
  set +e; run_check "git commit -Fglued.txt"; rc=$?; set -e
  [[ "$rc" -eq 0 ]] || fail "-Fglued.txt (forme collée sans espace) aurait dû être extrait et accepté"

  set +e; run_check "git commit --file=msg.txt"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file=msg.txt aurait dû être extrait et refusé"

  set +e; run_check "git commit --file='msg.txt'"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file='msg.txt' aurait dû être extrait et refusé"

  set +e; run_check 'git commit --file="msg.txt"'; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file=\"msg.txt\" aurait dû être extrait et refusé"

  set +e; run_check "git commit --file msg.txt"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file msg.txt (espace) aurait dû être extrait et refusé"

  set +e; run_check "git commit --message='message invalide via option simple'"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--message='...' (quoté simple) aurait dû être extrait et refusé"

  set +e; run_check "git commit --message=invalidemessage"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--message=... (bare, sans espace) aurait dû être extrait et refusé"

  # Régression P1 : un -m "..." valide contenant littéralement --message= ne
  # doit pas être mal-extrait par la branche --message= (ordre des elif).
  set +e; run_check 'git commit -m "fix: gérer --message=... et -F dans check-commit-features"'; rc=$?; set -e
  [[ "$rc" -eq 0 ]] || fail "-m \"...--message=...\" valide aurait dû être accepté (régression P1)"
)

# ─── Clé secrète de forme connue dans une ligne ajoutée (mode hook Git) ───
# Les fausses clés sont assemblées à l'exécution : ce fichier n'en contient aucune.
(
  cd "$tmp"
  git reset -q --hard
  printf 'fix: corriger\n' > msg.txt
  body='aB3dE6gH9jK2mN5pQ8rS7tU4vW6xY9zA3bC6'
  hook() { bash .ai/scripts/check-commit-features.sh msg.txt 2>&1; }
  staged_line() { printf '%s\n' "$1" > 'src/a b.txt'; git add -A src; }
  refused() { # <libellé> <ligne>
    staged_line "$2"
    if out="$(hook)"; then fail "clé $1 acceptée"; fi
    grep -qF 'src/a b.txt' <<<"$out" || fail "clé $1 : fichier non nommé"
    grep -qF 'EXAMPLE, FAKE ou xxxx' <<<"$out" || fail "clé $1 : remède absent"
    if grep -qF "$body" <<<"$out"; then fail "clé $1 : valeur réaffichée"; fi
  }
  accepted() { staged_line "$2"; out="$(hook)" || { echo "$out"; fail "$1 refusé à tort"; }; }
  refused AWS "id = AKIA""Q7RZ3MNB5VXC2LKJ"
  refused GitHub "x=\"ghp_$body\""
  refused 'GitHub fin' "x=github_""pat_${body:0:22}_$body${body:0:23}"
  refused GitLab "glpat-${body:0:20}"
  refused Anthropic "sk-ant-api03-$body$body$body"
  refused OpenAI "sk-proj-$body$body"
  refused Stripe "sk_""live_$body"
  refused Slack "xox""b-9876543210-9876543210-$body"
  # Une suite banale dans la valeur n'en fait pas un exemple.
  for run in abcd ABCD 0000 1234; do refused "contenant $run" "ghp_${body:0:16}$run${body:20}"; done
  refused 'vraie à côté d un exemple' "AKIAIOSFODNN7EXAMPLE ghp_$body"
  accepted 'texte ordinaire' 'Le token, le secret et la clé API sont lus dans ghp_ ou AKIA ; sk-learn, task-proj-x.'
  accepted 'exemple AWS' 'aws_access_key_id = AKIAIOSFODNN7EXAMPLE'
  accepted 'marqueur xxxx' "ghp_xxxx${body:4}"
  accepted 'mot plus long' "PRE_AKIA""Q7RZ3MNB5VXC2LKJ et AKIA""Q7RZ3MNB5VXC2LKJ9"
  accepted 'clé Google publique' "AIza${body:0:35}"
  accepted 'en-tête de clé privée' '-----BEGIN RSA PRIVATE KEY-----'
  grep -qF 'En-tête de clé privée' <<<"$out" || fail "en-tête de clé privée non signalé"

  # Seules les lignes ajoutées comptent : clé déjà présente, déplacée ou retirée.
  staged_line "ghp_$body"
  git commit -qm 'chore: clé déjà là'
  printf 'autre ligne\n' >> 'src/a b.txt'; git add -A src
  hook >/dev/null || fail "clé déjà présente : modification voisine refusée"
  git mv 'src/a b.txt' src/c.txt
  hook >/dev/null || fail "clé déjà présente : déplacement refusé"
  printf 'x\n' > src/c.txt; git add -A src
  hook >/dev/null || fail "retrait d'une clé refusé"
  git reset -q --hard
  # Une fusion rejoue un contenu déjà enregistré : signalé, pas refusé.
  git checkout -qb avec HEAD; staged_line "glpat-${body:0:20}"; git commit -qm 'chore: avec'
  git checkout -q -; printf 'y\n' > src/y.txt; git add -A src; git commit -qm 'chore: sans'
  git merge -q --no-ff --no-commit avec >/dev/null
  out="$(hook)" || { echo "$out"; fail "fusion d'une clé déjà enregistrée refusée"; }
  grep -qF 'commit rejoué contient déjà' <<<"$out" || fail "clé d'une fusion non signalée"
  # Une clé ajoutée pendant la résolution est refusée, même à côté des clés déjà là.
  printf 'sk_live_%s\n' "$body" >> src/y.txt; git add -A src
  if out="$(hook)"; then fail "clé ajoutée pendant une fusion acceptée"; fi
  grep -qF 'src/y.txt' <<<"$out" || fail "fusion : fichier fautif non nommé"
  grep -qF 'src/a b.txt' <<<"$out" && fail "fusion : fichier déjà enregistré nommé à tort"
  git merge --abort
  # Cherry-pick : même règle.
  git cherry-pick -n avec >/dev/null; git rev-parse avec > .git/CHERRY_PICK_HEAD
  hook >/dev/null || fail "cherry-pick d'une clé déjà enregistrée refusé"
  printf 'sk_live_%s\n' "$body" >> src/y.txt; git add -A src
  if hook >/dev/null; then fail "clé ajoutée pendant un cherry-pick acceptée"; fi
)
echo "  ✓ clé secrète : 13 refus, 7 lignes voisines acceptées, lignes ajoutées seulement, reprises Git comprises"

echo "✅ test-check-commit-features-relevance PASS"
