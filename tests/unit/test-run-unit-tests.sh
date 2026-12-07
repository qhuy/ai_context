#!/bin/bash
# Contrat tests/run-unit-tests.sh (suite unitaire parallèle) : un seul test rouge
# rend la suite rouge ; un test interrompu (sans code enregistré) compte comme rouge ;
# chaque test garde sa sortie complète dans son propre fichier ; les tests tournent
# réellement en même temps ; la suite configurée du dépôt passe par ce lanceur et le
# smoke ne rejoue plus les tests unitaires.

set -euo pipefail

cd "$(dirname "$0")/../.."
RUNNER="$PWD/tests/run-unit-tests.sh"

fails=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [ "$actual" = "$expected" ]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu : $expected"
    echo "      obtenu  : $actual"
    fails=$((fails + 1))
  fi
}
last() { printf '%s\n' "$1" | tail -n 1 | sed 's/ jobs=.*//'; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-run-unit-XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

echo "═══ test-run-unit-tests ═══"

mkdir -p "$tmp/t"
printf '#!/bin/bash\necho "sortie de pass1"\n' > "$tmp/t/pass1.sh"
printf '#!/bin/bash\necho "sortie de pass2" >&2\n' > "$tmp/t/pass2.sh"
printf '#!/bin/bash\necho "boom attendu"\nexit 3\n' > "$tmp/t/fail.sh"
# Tue son lanceur : aucun code de retour enregistré.
# shellcheck disable=SC2016 # $PPID est développé par le test, pas ici
printf '#!/bin/bash\nkill -KILL "$PPID"\nsleep 5\n' > "$tmp/t/killed.sh"

# 1. Un test rouge parmi des verts : suite rouge, code 1, sorties par test conservées.
rc=0; out="$(bash "$RUNNER" --jobs=4 --logs="$tmp/l1" "$tmp/t/pass1.sh" "$tmp/t/pass2.sh" "$tmp/t/fail.sh")" || rc=$?
check "un test rouge : code 1" "1" "$rc"
check "un test rouge : ligne finale" "UNIT_TESTS: fail total=3 passed=2 failed=1" "$(last "$out")"
check "le test rouge est nommé avec son code" "1" "$(printf '%s\n' "$out" | grep -c '^FAIL fail .* rc=3$')"
check "le journal du test rouge est affiché" "1" "$(printf '%s\n' "$out" | grep -c '^boom attendu$')"
check "journal du test rouge conservé" "boom attendu" "$(cat "$tmp/l1/fail.log")"
check "journal d'un test vert conservé (stdout)" "sortie de pass1" "$(cat "$tmp/l1/pass1.log")"
check "journal d'un test vert conservé (stderr)" "sortie de pass2" "$(cat "$tmp/l1/pass2.log")"

# 2. Tous verts : code 0.
rc=0; out="$(bash "$RUNNER" --jobs=2 --logs="$tmp/l2" "$tmp/t/pass1.sh" "$tmp/t/pass2.sh")" || rc=$?
check "tous verts : code 0" "0" "$rc"
check "tous verts : ligne finale" "UNIT_TESTS: ok total=2 passed=2 failed=0" "$(last "$out")"

# 3. Test interrompu : jamais compté vert.
rc=0; out="$(bash "$RUNNER" --jobs=2 --logs="$tmp/l3" "$tmp/t/pass1.sh" "$tmp/t/killed.sh")" || rc=$?
check "test interrompu : code 1" "1" "$rc"
check "test interrompu : rc=absent" "1" "$(printf '%s\n' "$out" | grep -c '^FAIL killed .* rc=absent$')"

# 3 bis. Test interrompu seul : un rouge (1), pas une suite non lancée (126).
rc=0; out="$(bash "$RUNNER" --jobs=1 --logs="$tmp/l3b" "$tmp/t/killed.sh")" || rc=$?
check "test interrompu seul : code 1" "1" "$rc"
check "test interrompu seul : rc=absent" "1" "$(printf '%s\n' "$out" | grep -c '^FAIL killed .* rc=absent$')"

# 4. Exécution réellement simultanée : deux tests qui s'attendent l'un l'autre.
mkdir -p "$tmp/b" "$tmp/p"
for n in a b; do
  cat > "$tmp/p/barrier-$n.sh" <<EOF
#!/bin/bash
touch "$tmp/b/$n"
for _ in \$(seq 1 100); do
  [ -e "$tmp/b/a" ] && [ -e "$tmp/b/b" ] && exit 0
  sleep 0.1
done
echo "l'autre test n'a jamais démarré"; exit 1
EOF
done
rc=0; out="$(bash "$RUNNER" --jobs=2 --logs="$tmp/l4" "$tmp/p/barrier-a.sh" "$tmp/p/barrier-b.sh")" || rc=$?
check "deux tests tournent en même temps" "0" "$rc"

# 4 bis. Verrou d'index propre à chaque test (jamais le verrou global du poste).
# shellcheck disable=SC2016 # développé par le test factice, pas ici
printf '#!/bin/bash\necho "lock=$AI_CONTEXT_LOCK_DIR"\n' > "$tmp/t/lockdir.sh"
rc=0; bash "$RUNNER" --jobs=1 --logs="$tmp/l4b" "$tmp/t/lockdir.sh" >/dev/null || rc=$?
check "verrou d'index propre au test" "lock=$(cd "$tmp/l4b" && pwd)/.locks/lockdir" "$(cat "$tmp/l4b/lockdir.log")"

# 4 ter. --logs relatif : rendu absolu (les tests changent de répertoire).
# Chemins relatifs au répertoire de l'appelant, pas à la racine du dépôt.
rc=0; (cd "$tmp" && bash "$RUNNER" --jobs=1 --logs=l4t t/lockdir.sh >/dev/null) || rc=$?
check "--logs et test relatifs : résolus depuis l'appelant" "0" "$rc"
check "--logs relatif : verrou en chemin absolu" "lock=$(cd "$tmp" && pwd)/l4t/.locks/lockdir" "$(cat "$tmp/l4t/lockdir.log" 2>/dev/null)"

# 5. Suite non lançable : code 126.
rc=0; bash "$RUNNER" --jobs=0 "$tmp/t/pass1.sh" >/dev/null 2>&1 || rc=$?
check "--jobs=0 refusé (suite non lancée : 126)" "126" "$rc"
rc=0; bash "$RUNNER" "$tmp/t/absent.sh" >/dev/null 2>&1 || rc=$?
check "test introuvable refusé" "126" "$rc"

rc=0; bash "$RUNNER" --jobs=9999999999999999999999999 "$tmp/t/pass1.sh" >/dev/null 2>&1 || rc=$?
check "--jobs hors plage refusé" "126" "$rc"
# xargs qui refuse de démarrer (faux xargs en tête du PATH) : 126, jamais un rouge ordinaire.
mkdir -p "$tmp/fakebin"
printf '#!/bin/bash\necho "xargs: refus simulé" >&2\nexit 1\n' > "$tmp/fakebin/xargs"
chmod +x "$tmp/fakebin/xargs"
rc=0; out="$(PATH="$tmp/fakebin:$PATH" bash "$RUNNER" --jobs=2 --logs="$tmp/l5x" "$tmp/t/pass1.sh" 2>/dev/null)" || rc=$?
check "xargs qui ne démarre pas : 126" "126" "$rc"
check "xargs qui ne démarre pas : ligne finale" "UNIT_TESTS: fail reason=non-lancee logs=$(cd "$tmp/l5x" && pwd)" "$(printf '%s\n' "$out" | tail -n 1)"

# 5 bis. Une suite non lançable n'est jamais un rouge comparable à la base : inconclusive.
out="$(AI_CONTEXT_FULL_TEST_CMD='AI_CONTEXT_TEST_JOBS=0 bash tests/run-unit-tests.sh' bash .ai/scripts/check-baseline-regression.sh 2>/dev/null | head -n 1)" || true
check "suite non lançable : BASELINE inconclusive" "BASELINE: inconclusive reason=commande-introuvable-branche" "$out"

# 5 ter. Aide lisible depuis un autre répertoire.
check "aide depuis tests/" "1" "$(cd tests && bash run-unit-tests.sh --help 2>/dev/null | grep -c '^run-unit-tests.sh')"

# 6. Deux tests homonymes : refus avant lancement (sinon le second écraserait le premier).
mkdir -p "$tmp/d1" "$tmp/d2"
printf '#!/bin/bash\nexit 1\n' > "$tmp/d1/same.sh"
printf '#!/bin/bash\nexit 0\n' > "$tmp/d2/same.sh"
rc=0; bash "$RUNNER" --jobs=1 --logs="$tmp/l6" "$tmp/d1/same.sh" "$tmp/d2/same.sh" >/dev/null 2>&1 || rc=$?
check "tests homonymes refusés" "126" "$rc"

# 7. Dossier de journaux non vide : refusé (aucun résultat antérieur relu comme actuel).
mkdir -p "$tmp/l7"; printf '0 1\n' > "$tmp/l7/fail.rc"
rc=0; bash "$RUNNER" --jobs=1 --logs="$tmp/l7" "$tmp/t/fail.sh" >/dev/null 2>&1 || rc=$?
check "dossier de journaux non vide refusé" "126" "$rc"

# Vivant : signal accepté et pas zombie (un zombie rattaché à un PID 1 qui ne récolte pas ses enfants accepte encore kill -0).
vivant() { kill -0 "$1" 2>/dev/null && [[ "$(ps -o stat= -p "$1" 2>/dev/null | tr -d " ")" != Z* ]]; }
# 8. Interruption : le lanceur arrête ses descendants et sort en 143.
mkdir -p "$tmp/s"
printf '#!/bin/bash\necho $$ > "%s/s/long.pid"\nsleep 30\n' "$tmp" > "$tmp/s/long.sh"
bash "$RUNNER" --jobs=2 --logs="$tmp/l8" "$tmp/s/long.sh" >"$tmp/l8.out" 2>&1 &
runner_pid=$!
tries=0
while [ ! -s "$tmp/s/long.pid" ] && [ "$tries" -lt 100 ]; do sleep 0.1; tries=$((tries + 1)); done
kill -TERM "$runner_pid" 2>/dev/null || true
rc=0; wait "$runner_pid" 2>/dev/null || rc=$?
long_pid="$(cat "$tmp/s/long.pid" 2>/dev/null || echo 999999999)"
sleep 0.2
check "interruption : code 143" "143" "$rc"
check "interruption : test long arrêté" "mort" "$(vivant "$long_pid" && echo vivant || echo mort)"
check "interruption : ligne finale" "1" "$(grep -c '^UNIT_TESTS: fail reason=interrompu' "$tmp/l8.out" || true)"
kill -KILL "$long_pid" 2>/dev/null || true

# 8 bis. Descendant qui ignore SIGTERM : arrêté quand même (SIGKILL après la grâce).
printf '#!/bin/bash\nbash -c '"'"'trap "" TERM; echo $$ > "%s/s/deaf.pid"; sleep 30'"'"' &\nwait\n' "$tmp" > "$tmp/s/deaf.sh"
bash "$RUNNER" --jobs=2 --logs="$tmp/l8b" "$tmp/s/deaf.sh" >/dev/null 2>&1 &
runner_pid=$!
tries=0
while [ ! -s "$tmp/s/deaf.pid" ] && [ "$tries" -lt 100 ]; do sleep 0.1; tries=$((tries + 1)); done
kill -TERM "$runner_pid" 2>/dev/null || true
rc=0; wait "$runner_pid" 2>/dev/null || rc=$?
deaf_pid="$(cat "$tmp/s/deaf.pid" 2>/dev/null || echo 999999999)"
sleep 0.2
check "descendant sourd à SIGTERM : code 143" "143" "$rc"
check "descendant sourd à SIGTERM : arrêté" "mort" "$(vivant "$deaf_pid" && echo vivant || echo mort)"
kill -KILL "$deaf_pid" 2>/dev/null || true

# 9. Câblage : la suite configurée passe par le lanceur, le smoke ne rejoue pas tests/unit.
cmd="$(bash -c '. .ai/scripts/_lib.sh; _read_yaml_scalar quality full_test_cmd .ai/project/config.yml')"
check "quality.full_test_cmd lance la suite parallèle" "bash tests/run-unit-tests.sh" "$cmd"
check "le smoke ne relance aucun test unitaire" "0" "$(grep -c 'bash tests/unit/' tests/smoke-test.sh || true)"

if [ "$fails" -gt 0 ]; then
  echo "✗ $fails échec(s)"
  exit 1
fi
echo "✓ test-run-unit-tests"
