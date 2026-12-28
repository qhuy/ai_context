#!/bin/bash
# test-windows-arguments.sh — jq et git, programmes natifs de Windows, reçoivent leurs
# textes intacts (core/aic-shell-windows-arguments).
#
# Git Bash réécrit tout argument qui ressemble à un chemin POSIX : `--arg p /c/depot/`
# devient `C:/depot/`, `git show origin/main:.docs/x.md` devient `origin\main;.docs\x.md`.
#   1. partout : OSTYPE simulé, de faux jq et git notent ce qu'ils reçoivent ;
#   2. sous Windows seulement : les vrais programmes, sur les deux formes ci-dessus ;
#   3. garde : aucun script ne donne `<(…)` en fichier à jq, qui n'ouvre pas /dev/fd/N.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-windows-args.XXXXXX")"
trap 'cd /; rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

# ─── 1. Simulation ───
mkdir -p "$tmp/bin"
for p in jq git; do
  printf '#!/bin/bash\nprintf "%%s" "[${MSYS2_ARG_CONV_EXCL:-}]"\nprintf " <%%s>" "$@"\necho\n' > "$tmp/bin/$p"
done
printf '#!/bin/bash\necho "WIN:$2"\n' > "$tmp/bin/cygpath"
chmod +x "$tmp/bin/"*
# expect <libellé> <attendu> <commande…>
expect() {
  local label="$1" want="$2" got; shift 2
  got="$(unset MSYS2_ARG_CONV_EXCL
    OSTYPE=msys; AI_CONTEXT_SCHEMA_FILE=/absent; PATH="$tmp/bin:$PATH"
    . "$repo_root/.ai/scripts/_lib.sh"
    "$@")"
  [[ "$got" == "$want" ]] || fail "$label"$'\n'"  attendu : $want"$'\n'"  obtenu  : $got"
}
expect "jq sans texte à protéger" '[] <-b> <-r> <.a> </tmp/f>' jq -r .a /tmp/f
expect "jq : valeur protégée, fichier converti par le shell" \
  '[/c/hub/] <-b> <--arg> <p> </c/hub/> <.a> </tmp/f>' jq --arg p /c/hub/ .a /tmp/f
expect "jq : fichier sous la valeur protégée, converti avant l'appel" \
  '[/c/hub/] <-b> <--arg> <p> </c/hub/> <--slurpfile> <s> <WIN:/c/hub/s> <.a> <WIN:/c/hub/f>' \
  jq --arg p /c/hub/ --slurpfile s /c/hub/s .a /c/hub/f
expect "jq : filtre avec //" '[.a // "x"] <-b> <.a // "x"> <rel/f>' jq '.a // "x"' rel/f
expect "jq : --args" '[a/b;/c] <-b> <-n> <$x> <--args> <a/b> </c>' jq -n '$x' --args a/b /c
expect "git : révision et chemin" '[origin/main:.docs/x.md] <show> <origin/main:.docs/x.md>' git show origin/main:.docs/x.md
expect "git : motif de chemin, dossier converti" '[:(glob).docs/**] <-C> </c/d> <log> <--> <:(glob).docs/**>' \
  git -C /c/d log -- ':(glob).docs/**'
expect "git : chemin Windows et option laissés" '[] <-C> <C:/d> <status> <--short>' git -C C:/d status --short
mkdir -p "$tmp/l'appli"
expect "git : dossier avec apostrophe, que le shell ne convertit pas" "[] <-C> <WIN:$tmp/l'appli> <status>" git -C "$tmp/l'appli" status
echo "  ✓ textes protégés, fichiers convertis (simulation)"

# La source de Copier est écrite dans un fichier, que le shell ne convertit pas.
mkdir -p "$tmp/bin2"; cp "$tmp/bin/cygpath" "$tmp/bin2/"
[[ "$(cd "$repo_root" && PATH="$tmp/bin2:$PATH" OSTYPE=msys bash .ai/scripts/aic.sh repair-copier-metadata --src-path /c/modele)" == *"_src_path: WIN:/c/modele"* ]] \
  || fail "source de Copier laissée en /c/…"

# Un hook lancé par git reçoit des chemins et un PWD en `C:/…`. Pris pour des chemins relatifs, ils
# faisaient croire `_vcs.sh` absent : ni TFVC, ni modules dans les hooks.
(
  mkdir -p "$tmp/C:/depot/.ai" 2>/dev/null || exit 0   # nom interdit sous Windows, où le vrai cas suit
  . "$repo_root/.ai/scripts/_lib.sh"
  cd "$tmp"
  _aic_abs_dir_to got "C:/depot/.ai" && fail "chemin C:/… traduit sans cd : $got"
  # shellcheck disable=SC2030
  cd "$tmp/C:/depot"; PWD=C:/depot
  _aic_abs_dir_to got .ai && fail "PWD C:/… traduit sans cd : $got"
  exit 0
) || exit 1
if on_windows; then
  mkdir -p "$tmp/h/.ai"; cp -R "$repo_root/.ai/scripts" "$tmp/h/.ai/scripts"
  h="$(cygpath -m "$tmp/h")"
  PWD="$h" bash -c '. "$1/.ai/scripts/_lib.sh"; declare -F module_installed >/dev/null' _ "$h" || fail "_vcs.sh non chargé depuis $h"
fi
echo "  ✓ chemins C:/… laissés à cd"

# ─── 2. Vrais programmes ───
if on_windows; then
  mkdir -p "$tmp/r/.docs"; cd "$tmp/r"
  git init -q -b main .
  echo contenu > .docs/x.md
  git add -A
  git -c user.email=t@example.test -c user.name=t -c commit.gpgsign=false commit -qm depart
  git update-ref refs/remotes/origin/main HEAD
  (
    . "$repo_root/.ai/scripts/_lib.sh"
    [[ "$(git show origin/main:.docs/x.md)" == contenu ]] || fail "git show origin/main:.docs/x.md"
    [[ "$(git ls-files -- ':(glob).docs/*.md')" == .docs/x.md ]] || fail "motif :(glob)"
    [[ "$(jq -nr --arg p /c/hub/ '$p')" == /c/hub/ ]] || fail "--arg /c/hub/ : $(jq -nr --arg p /c/hub/ '$p')"
    git init -q "$tmp/l'appli"; [[ -d "$tmp/l'appli/.git" ]] || fail "git init dans un dossier avec apostrophe"
    [[ -n "$(git -C "$tmp/l'appli" rev-parse --git-dir)" ]] || fail "git -C dans un dossier avec apostrophe"
    echo '{"a":"/b"}' > "$tmp/f.json"
    [[ "$(jq -r --arg p "$tmp/" '.a + $p' "$tmp/f.json" | od -An -c | tr -d ' \n')" == *'/\n' ]] || fail "fin de ligne ou fichier sous la valeur"
  ) || exit 1
  echo "  ✓ vrais jq et git de ce poste"
else
  echo "  (hors Windows : vrais programmes non concernés)"
fi

# ─── 3. Garde ───
found="$(grep -nE -- '(--(slurpfile|rawfile) [A-Za-z_]+|-f|--from-file) <\(' "$repo_root"/.ai/scripts/*.sh "$repo_root"/template/.ai/scripts/*.jinja || true)"
[[ -z "$found" ]] || fail "« <(…) » donné en fichier à jq : le passer sur l'entrée standard"$'\n'"$found"
echo "  ✓ aucun « <(…) » donné en fichier à jq"
echo "✅ test-windows-arguments PASS"
