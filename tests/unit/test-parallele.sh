#!/bin/bash
# test-parallele.sh — tests/lib/parallele.sh : un volet en échec, même au milieu
# d'une fonction, fait échouer par_wait ; toutes les sorties sont rendues, dans l'ordre.

set -euo pipefail

lib="$(cd "$(dirname "$0")/../.." && pwd)/tests/lib/parallele.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
die() { echo "✗ $*" >&2; exit 1; }

cat > "$tmp/essai.sh" <<'EOF'
set -euo pipefail
tmp="$1"; . "$2"
ok() { sleep "$1"; echo "ok $1"; return 0; }
milieu() { false; echo "suite atteinte"; return 0; }
tue() { true; kill -TERM "$(exec sh -c 'echo "$PPID"')"; sleep 5; }
quitte() { echo "raison"; exit 1; }
# Code rendu par wait quand Bash a oublié le volet (numéro de processus redonné).
[ -z "${WAIT_RC:-}" ] || wait() { builtin wait "$@" || true; return "$WAIT_RC"; }
shift 2
for part in "$@"; do par_run "${part/ /-}" $part; done
par_wait
echo "tout vert"
EOF

for jobs in 1 4; do
  export AI_CONTEXT_TEST_INNER_JOBS="$jobs"
  out="$(bash "$tmp/essai.sh" "$tmp" "$lib" "ok 0.3" "ok 0.1")" || die "volets verts refusés ($jobs)"
  [ "$out" = "$(printf 'ok 0.3\nok 0.1\ntout vert')" ] || die "sorties inattendues : $out"
  bash "$tmp/essai.sh" "$tmp" "$lib" >/dev/null || die "liste vide refusée ($jobs)"
  for bad in milieu quitte tue; do
    if out="$(bash "$tmp/essai.sh" "$tmp" "$lib" "ok 0" "$bad" "ok 0.1" 2>&1)"; then
      die "volet $bad en échec, test vert ($jobs)"
    fi
    grep -qF "volet $bad en échec" <<< "$out" || die "volet $bad non nommé : $out"
    grep -qF "ok 0.1" <<< "$out" || die "sortie du volet suivant perdue : $out"
    ! grep -qE "suite atteinte|tout vert" <<< "$out" || die "échec avalé : $out"
  done
done
if WAIT_RC=0 bash "$tmp/essai.sh" "$tmp" "$lib" milieu >/dev/null 2>&1; then die "échec avalé quand wait rend 0"; fi
WAIT_RC=127 bash "$tmp/essai.sh" "$tmp" "$lib" "ok 0" >/dev/null 2>&1 || die "volet vert refusé quand wait rend 127"
if AI_CONTEXT_TEST_INNER_JOBS=x bash "$tmp/essai.sh" "$tmp" "$lib" >/dev/null 2>&1; then die "réglage invalide accepté"; fi

echo "✅ test-parallele PASS"
