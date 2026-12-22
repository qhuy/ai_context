#!/bin/bash
# quality/doc-freshness : signal des co-propriétaires et politique configurable.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-freshness-policy.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.ai/project" "$tmp/.docs/features/back" "$tmp/src"
for script in check-feature-freshness.sh build-feature-index.sh docs-baseline.sh _lib.sh _vcs.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
cd "$tmp"
printf 'docs_root: ".docs"\n' > .ai/config.yml
git init -q
git config user.email t@t
git config user.name t
git config core.hooksPath /dev/null
printf '/.ai/project/config.yml\n/out\n/expected\n/actual\n/.ai/.docs-baseline.json\n' >> .git/info/exclude
fails=0
fail() { echo "✗ $*"; fails=$((fails + 1)); }
mkfeat() {
  cat > ".docs/features/back/$1.md" <<EOF
---
id: $1
scope: back
title: $1
status: active
type: feature
depends_on: []
touches: [$2]
---
EOF
  printf '# %s\n' "$1" > ".docs/features/back/$1.worklog.md"
}
docedit() { printf '\n- Trace\n' >> ".docs/features/back/$1.worklog.md"; }
policy() { printf 'freshness:\n  shared_exact_policy: %s\n' "$1" > .ai/project/config.yml; }
run() {
  local expected="$1" rc=0; shift
  bash .ai/scripts/check-feature-freshness.sh "$@" > out 2>&1 || rc=$?
  [[ "$rc" == "$expected" ]] || fail "$* : code attendu $expected, obtenu $rc"
}
warnings() {
  printf '%s' "$1" > expected
  sed -n '/^CO-OWNER-UNTRACED: /p' out > actual
  cmp -s expected actual || fail "lignes stables inattendues ($scenario)"
  if [[ -n "$1" ]]; then
    grep -qF 'vérifie que ton changement ne touche pas le comportement de ces fiches' out \
      || fail "consigne humaine absente ($scenario)"
  else
    if grep -qF 'fiches co-propriétaires non tracées' out; then fail "avertissement humain inattendu ($scenario)"; fi
  fi
}

# Deux chemins (dont un avec espace), trois propriétaires exacts ; une trace.
scenario='exacts, un sur trois'
mkfeat owner 'src/shared.ts, src/shared two.ts'
mkfeat peer-a 'src/shared.ts, src/shared two.ts'
mkfeat peer-b 'src/shared.ts, src/shared two.ts'
printf 'seed\n' > src/shared.ts
printf 'seed\n' > 'src/shared two.ts'
git add -A; git commit -qm seed
printf 'edit\n' >> src/shared.ts
printf 'edit\n' >> 'src/shared two.ts'
docedit owner
git add src .docs
expected=$'CO-OWNER-UNTRACED: src/shared two.ts back/peer-a\nCO-OWNER-UNTRACED: src/shared two.ts back/peer-b\nCO-OWNER-UNTRACED: src/shared.ts back/peer-a\nCO-OWNER-UNTRACED: src/shared.ts back/peer-b\n'
for mode in --staged --worktree; do
  for severity in --strict --warn; do
    run 0 "$mode" "$severity"; warnings "$expected"
  done
done
git commit -qm 'fix: trace primaire'
run 0 --base=HEAD~1 --head=HEAD --strict; warnings "$expected"
policy all
for severity in --strict --warn; do
  rc=1; [[ "$severity" == --warn ]] && rc=0
  run "$rc" --base=HEAD~1 --head=HEAD "$severity"; warnings ''
done

# Même évaluation par empreinte lorsque les fiches sont hors VCS.
scenario='hors VCS'
rm .ai/project/config.yml
git rm -qr --cached .docs
printf '/.docs/\n' >> .git/info/exclude
git commit -qm 'chore: fiches hors VCS'
export AI_CONTEXT_FEATURES_VCS_TRACKED=false
bash .ai/scripts/docs-baseline.sh --write >/dev/null
printf 'hors VCS\n' >> src/shared.ts
printf 'hors VCS\n' >> 'src/shared two.ts'
docedit owner
git add src
for mode in --staged --worktree; do
  run 0 "$mode" --strict; warnings "$expected"
  policy all
  run 1 "$mode" --strict; warnings ''
  rm .ai/project/config.yml
done
git commit -qm 'fix: trace hors VCS'
run 0 --base=HEAD~1 --head=HEAD --strict; warnings "$expected"
docedit peer-a; docedit peer-b
for p in primary all; do
  policy "$p"
  run 0 --base=HEAD~1 --head=HEAD --strict; warnings ''
done
unset AI_CONTEXT_FEATURES_VCS_TRACKED

# Dossiers ex æquo, puis tous tracés dans un delta contenant toujours du code.
scenario='dossiers'
mkfeat owner 'src/'; mkfeat peer-a 'src/'; mkfeat peer-b 'src/'
git add -f .docs; git commit -qm 'chore: dossiers'
policy primary
printf 'dossier\n' >> src/shared.ts
docedit owner
git add src; git add -fu .docs
expected=$'CO-OWNER-UNTRACED: src/shared.ts back/peer-a\nCO-OWNER-UNTRACED: src/shared.ts back/peer-b\n'
for mode in --staged --worktree; do
  run 0 "$mode" --strict; warnings "$expected"
  policy all
  run 1 "$mode" --strict; warnings ''
  policy primary
done
docedit peer-a; docedit peer-b
git add -fu .docs
for p in primary all; do
  policy "$p"
  for mode in --staged --worktree; do run 0 "$mode" --strict; warnings ''; done
done
git commit -qm 'fix: toutes les fiches'
run 0 --base=HEAD~1 --head=HEAD --strict; warnings ''

# Politique absente, config de base, priorité projet, et valeurs illisibles.
scenario='configuration'
printf 'config\n' >> src/shared.ts; docedit owner
git add src; git add -fu .docs
rm .ai/project/config.yml
printf 'freshness:\n  shared_exact_policy: all\n' >> .ai/config.yml
run 1 --staged --strict; warnings ''
policy '"primary" # priorité projet'
run 0 --staged --strict; warnings "$expected"
for invalid in invalid '' '""' null '[]' '[primary]' true; do
  policy "$invalid"
  for mode in --staged --worktree '--base=HEAD~1'; do
    run 1 "$mode" --warn
    grep -qF 'freshness.shared_exact_policy illisible' out || fail "erreur explicite absente : $invalid ($mode)"
    if grep -qF '✅ OK' out; then fail "succès malgré une politique illisible : $invalid"; fi
  done
done

# Fichier de configuration présent mais illisible (un dossier à sa place) : code 1 et
# erreur qui nomme le réglage, jamais le repli sur primary. Un cas par fichier.
common_cfg="$(cat .ai/config.yml)"
for unreadable in .ai/project/config.yml .ai/config.yml; do
  rm -rf .ai/project/config.yml .ai/config.yml
  printf '%s\n' "$common_cfg" > .ai/config.yml
  rm -f "$unreadable"; mkdir "$unreadable"
  for mode in --staged --worktree '--base=HEAD~1'; do
    run 1 "$mode" --warn
    grep -qF 'freshness.shared_exact_policy illisible : fichier de configuration illisible' out \
      || fail "erreur explicite absente : $unreadable illisible ($mode)"
    grep -qF "$unreadable" out || fail "fichier illisible non nommé : $unreadable ($mode)"
  done
done
rm -rf .ai/project/config.yml .ai/config.yml
printf '%s\n' "$common_cfg" > .ai/config.yml

# Le propriétaire unique reste obligatoire, exact comme glob, dans les deux politiques.
scenario='propriétaire unique'
for touch in src/shared.ts 'src/**'; do
  git reset -q; git checkout -q -- .
  rm -f .docs/features/back/peer-*
  mkfeat owner "$touch"
  git add -fu .docs; git commit -qm 'chore: propriétaire unique'
  printf 'unique\n' >> src/shared.ts; git add src
  for p in primary all; do
    policy "$p"
    for mode in --staged --worktree; do run 1 "$mode" --strict; warnings ''; done
  done
  git commit -qm 'fix: code sans trace'
  for p in primary all; do policy "$p"; run 1 --base=HEAD~1 --head=HEAD --strict; warnings ''; done
done

[[ "$fails" == 0 ]] || { echo "FAIL: $fails assertions"; exit 1; }
echo '✅ test-freshness-shared-policy PASS'
