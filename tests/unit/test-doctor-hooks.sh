#!/bin/bash
# test-doctor-hooks.sh — quality/doctor.
#
# doctor vérifie le dossier de hooks que Git utilise vraiment, et chacun des
# hooks livrés dans .githooks.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-doctor-hooks.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
# Ni les réglages Git du poste ni ceux d'un hook appelant ne doivent compter.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

project="$tmp/mon projet"
mkdir -p "$project/.ai/scripts" "$project/.githooks"
project="$(cd "$project" && pwd -P)"
cd "$project"
for script in doctor.sh _vcs.sh _lib.sh; do
  cp "$repo_root/.ai/scripts/$script" ".ai/scripts/$script"
done
printf '#!/bin/bash\nexit 0\n' > .ai/scripts/check-shims.sh
printf '#!/bin/bash\nexit 0\n' > .ai/scripts/check-features.sh
printf '# index\n' > .ai/index.md
printf '# reminder\n' > .ai/reminder.md
for hook in commit-msg post-checkout post-commit pre-commit pre-push; do
  printf '#!/bin/sh\nexit 0\n' > ".githooks/$hook"
  chmod +x ".githooks/$hook"
done
printf '# doc\n' > .githooks/README.md
git init -q .

fails=0
ko() { echo "  ✗ $1"; fails=1; }

# Les lignes que doctor consacre aux hooks Git, constats et actions.
hooks_lines() {
  printf '%s\n' "$1" | grep -E 'git hooks|hooks git|chmod|core\.hooksPath' | sed -E 's/^[0-9]+\. /> /' || true
}

# expect <libellé> <code attendu en --strict> <lignes attendues>
expect() {
  local label="$1" want_rc="$2" want="$3" out got rc=0
  out="$(bash .ai/scripts/doctor.sh --strict 2>&1)" || rc=$?
  got="$(hooks_lines "$out")"
  if [[ "$rc" -eq "$want_rc" && "$got" == "$want" ]]; then
    echo "  ✓ $label"
  else
    ko "$label : code $rc (attendu $want_rc)"
    printf '    attendu :\n%s\n    obtenu :\n%s\n' "$want" "$got"
  fi
}

healthy='✓ git hooks path configured (.githooks)
✓ hooks git exécutables'
unset_lines='⚠ git hooks path not set to .githooks
> git config core.hooksPath .githooks'

git config core.hooksPath .githooks
expect "réglage relatif, tout exécutable" 0 "$healthy"

# Windows n'a pas de droit d'exécution (Git Bash le déduit du contenu) : les hooks y
# marchent sans lui, et les trois cas suivants n'y existent pas.
chmod -x .githooks/pre-push
if [[ -x .githooks/pre-push ]]; then
  on_windows || ko "chmod -x sans effet hors de Windows"
  no_exec_bit=1; echo "  cas sautés : aucun droit d'exécution à retirer sur ce système"
else no_exec_bit=0; fi
if [[ "$no_exec_bit" -eq 0 ]]; then
expect "pre-push non exécutable" 1 '✓ git hooks path configured (.githooks)
✗ hooks git non exécutables — les hooks resteront muets : .githooks/pre-push
> chmod +x ".githooks/pre-push"'
rc=0; bash .ai/scripts/doctor.sh >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 0 ]] && echo "  ✓ mode par défaut : code 0" || ko "mode par défaut : code $rc"
fi
chmod +x .githooks/pre-push

git config core.hooksPath "$project/.githooks"
expect "chemin complet, tout exécutable" 0 "$healthy"

if [[ "$no_exec_bit" -eq 0 ]]; then
chmod -x .githooks/post-commit
expect "chemin complet, post-commit non exécutable" 1 "✓ git hooks path configured (.githooks)
✗ hooks git non exécutables — les hooks resteront muets : $project/.githooks/post-commit
> chmod +x \"$project/.githooks/post-commit\""
chmod +x .githooks/post-commit

# Une autre copie, plus ancienne : sans pre-push, pre-commit sans droit.
other="$tmp/autre copie/.githooks"
mkdir -p "$other"
cp .githooks/commit-msg .githooks/post-checkout .githooks/post-commit .githooks/pre-commit "$other/"
chmod -x "$other/pre-commit"
git config core.hooksPath "$other"
expect "hook absent et hook non exécutable du dossier utilisé" 1 "✓ git hooks path configured (.githooks)
✗ hooks git absents — ils ne se déclencheront pas : $other/pre-push
✗ hooks git non exécutables — les hooks resteront muets : $other/pre-commit
> git config core.hooksPath .githooks
> chmod +x \"$other/pre-commit\""
fi

git config --unset core.hooksPath
expect "réglage absent" 0 "$unset_lines"

git config core.hooksPath "$tmp/ailleurs"
expect "réglage vers un tout autre dossier" 0 "$unset_lines"

[[ "$fails" -eq 0 ]] || { echo "✗ test-doctor-hooks FAIL" >&2; exit 1; }
echo "✅ test-doctor-hooks PASS"
