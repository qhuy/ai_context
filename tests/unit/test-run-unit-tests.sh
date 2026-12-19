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
out="$(AI_CONTEXT_FULL_TEST_CMD='AI_CONTEXT_TEST_JOBS=0 bash tests/run-unit-tests.sh' bash .ai/scripts/check-baseline-regression.sh 2>/dev/null | sed -n 1p)" || true
check "suite non lançable : BASELINE inconclusive" "BASELINE: inconclusive reason=commande-introuvable-branche" "$out"

# 5 ter. Aide lisible depuis un autre répertoire.
check "aide depuis tests/" "1" "$(cd tests && bash run-unit-tests.sh --help 2>/dev/null | grep -c '^run-unit-tests.sh')"
# L'aide recopie l'en-tête du lanceur en entier, signaux compris, et rien au-delà.
help_out="$(bash "$RUNNER" --help 2>/dev/null)"
check "aide : va jusqu'à la dernière ligne de l'en-tête" "qu'envoie check-baseline-regression.sh)." "$(printf '%s\n' "$help_out" | tail -n 1)"
check "aide : décrit les trois signaux" "3" "$(printf '%s\n' "$help_out" | grep -c '^  SLOW \|^  TIMEOUT \|^  DOCKER_LEFTOVERS: ')"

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
AI_CONTEXT_TEST_GRACE_SECONDS=2 bash "$RUNNER" --jobs=2 --logs="$tmp/l8b" "$tmp/s/deaf.sh" >/dev/null 2>&1 &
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

# 8 ter. Nettoyage d'un test interrompu : il a le temps de finir (retirer un projet Docker
# prend plusieurs secondes), et le lanceur rend la main dès que c'est fait.
printf '#!/bin/bash\ntrap '"'"'sleep 4; touch "%s/s/range.ok"'"'"' EXIT\ntouch "%s/s/range.parti"\nsleep 60\n' "$tmp" "$tmp" > "$tmp/s/range.sh"
bash "$RUNNER" --jobs=2 --logs="$tmp/l8t" "$tmp/s/range.sh" >/dev/null 2>&1 &
runner_pid=$!
tries=0
while [ ! -f "$tmp/s/range.parti" ] && [ "$tries" -lt 100 ]; do sleep 0.1; tries=$((tries + 1)); done
t0=$(date +%s)
kill -TERM "$runner_pid" 2>/dev/null || true
rc=0; wait "$runner_pid" 2>/dev/null || rc=$?
t1=$(( $(date +%s) - t0 ))
check "interruption : code 143 après le nettoyage" "143" "$rc"
check "interruption : le nettoyage du test va au bout" "1" "$([ -f "$tmp/s/range.ok" ] && echo 1 || echo 0)"
check "interruption : pas d'attente une fois le nettoyage fini" "1" "$([ "$t1" -le 15 ] && echo 1 || echo "0 (${t1}s)")"

# 10. Tests longs en tête de file : avec une seule tâche, l'ordre de départ est l'ordre de
# la file. Les noms viennent de LONG_TESTS ; un test hors liste passe après.
mkdir -p "$tmp/o"
for n in aaa test-dev-report test-starter-engine; do
  printf '#!/bin/bash\necho "%s" >> "%s"\n' "$n" "$tmp/o/order.txt" > "$tmp/o/$n.sh"
done
rc=0; out="$(bash "$RUNNER" --jobs=1 --logs="$tmp/l10" "$tmp/o/aaa.sh" "$tmp/o/test-dev-report.sh" "$tmp/o/test-starter-engine.sh")" || rc=$?
check "tests longs d'abord : code 0" "0" "$rc"
check "tests longs d'abord : ordre de départ (liste LONG_TESTS, puis les autres)" "test-starter-engine test-dev-report aaa" "$(tr '\n' ' ' < "$tmp/o/order.txt" | sed 's/ $//')"
check "tests longs d'abord : lignes par test dans l'ordre de la sélection" "aaa test-dev-report test-starter-engine" "$(printf '%s\n' "$out" | sed -n 's/^PASS \([^ ]*\) .*/\1/p' | tr '\n' ' ' | sed 's/ $//')"
# Chaque nom de LONG_TESTS désigne un test existant et n'est pas aussi dans SERIAL_TESTS.
long_names="$(sed -n '/^LONG_TESTS=(/,/^)/p' "$RUNNER" | grep -o 'test-[a-z0-9-]*\.sh' || true)"
check "LONG_TESTS : liste lue" "1" "$([ "$(printf '%s\n' "$long_names" | grep -c .)" -ge 5 ] && echo 1 || echo 0)"
missing=""
for n in $long_names; do [ -f "tests/unit/$n" ] || missing="$missing $n"; done
check "LONG_TESTS : chaque nom désigne un test de tests/unit" "" "$missing"
serial_line="$(grep '^SERIAL_TESTS=(' "$RUNNER")"
both=""
for n in $long_names; do case "$serial_line" in *"$n"*) both="$both $n" ;; esac; done
check "LONG_TESTS : aucun test aussi dans SERIAL_TESTS" "" "$both"
check "LONG_TESTS : aucun nom en double" "" "$(printf '%s\n' "$long_names" | sort | uniq -d | tr '\n' ' ')"

# 11. Signal SLOW : un test plus long que le seuil est nommé avant la ligne finale, même
# avec --quiet, sans changer le code de sortie ; un test rapide ne l'est pas.
printf '#!/bin/bash\nsleep 3\n' > "$tmp/t/lent.sh"
rc=0; out="$(AI_CONTEXT_TEST_SLOW_SECONDS=1 bash "$RUNNER" --jobs=2 --logs="$tmp/l11" "$tmp/t/pass1.sh" "$tmp/t/lent.sh")" || rc=$?
check "test lent : code 0 (simple signal)" "0" "$rc"
check "test lent : nommé avec sa durée et le seuil" "1" "$(printf '%s\n' "$out" | grep -c '^SLOW lent [0-9][0-9]*s (seuil 1s)$')"
check "test rapide : pas de signal" "0" "$(printf '%s\n' "$out" | grep -c '^SLOW pass1 ' || true)"
check "test lent : la ligne finale reste la dernière" "UNIT_TESTS: ok total=2 passed=2 failed=0" "$(last "$out")"
rc=0; out="$(AI_CONTEXT_TEST_SLOW_SECONDS=1 bash "$RUNNER" --quiet --jobs=2 --logs="$tmp/l11q" "$tmp/t/pass1.sh" "$tmp/t/lent.sh")" || rc=$?
check "test lent : signal affiché avec --quiet" "1" "$(printf '%s\n' "$out" | grep -c '^SLOW lent ')"
check "--quiet : aucune ligne par test" "0" "$(printf '%s\n' "$out" | grep -c '^PASS ' || true)"
rc=0; out="$(bash "$RUNNER" --jobs=2 --logs="$tmp/l11d" "$tmp/t/pass1.sh" "$tmp/t/lent.sh")" || rc=$?
check "seuil par défaut (300 s) : un test de 3 s n'est pas signalé" "0" "$(printf '%s\n' "$out" | grep -c '^SLOW ' || true)"
rc=0; AI_CONTEXT_TEST_SLOW_SECONDS=vite bash "$RUNNER" --logs="$tmp/l11x" "$tmp/t/pass1.sh" >/dev/null 2>&1 || rc=$?
check "seuil invalide : 126" "126" "$rc"

# 11 bis. Limite de durée : un test figé est arrêté, rouge (124) et nommé ; son nettoyage
# va au bout, ses descendants sont arrêtés, et les autres tests ne sont pas touchés.
printf '#!/bin/bash\ntrap '"'"'sleep 1; touch "%s/s/fige.ok"'"'"' EXIT\necho "avant le blocage"\nbash -c '"'"'echo $$ > "%s/s/fige.pid"; sleep 60; :'"'"'\n' "$tmp" "$tmp" > "$tmp/s/fige.sh"
t0=$(date +%s)
rc=0; out="$(AI_CONTEXT_TEST_MAX_SECONDS=2 AI_CONTEXT_TEST_GRACE_SECONDS=10 bash "$RUNNER" --jobs=2 --logs="$tmp/l11t" "$tmp/s/fige.sh" "$tmp/t/pass1.sh")" || rc=$?
t1=$(( $(date +%s) - t0 ))
fige_pid="$(cat "$tmp/s/fige.pid" 2>/dev/null || echo 999999999)"
check "test figé : suite rouge" "1" "$rc"
check "test figé : arrêté bien avant sa fin" "1" "$([ "$t1" -le 20 ] && echo 1 || echo "0 (${t1}s)")"
check "test figé : code 124" "1" "$(printf '%s\n' "$out" | grep -c '^FAIL fige [0-9][0-9]*s rc=124$' || true)"
check "test figé : signal avec sa durée et la limite" "1" "$(printf '%s\n' "$out" | grep -c '^TIMEOUT fige [0-9][0-9]*s (limite 2s)$' || true)"
check "test figé : sa sortie est conservée" "avant le blocage" "$(sed -n 1p "$tmp/l11t/fige.log")"
check "test figé : raison en fin de journal" "run-unit-tests.sh : limite de 2 s dépassée, test arrêté" "$(tail -n 1 "$tmp/l11t/fige.log")"
check "test figé : nettoyage fait" "1" "$([ -f "$tmp/s/fige.ok" ] && echo 1 || echo 0)"
check "test figé : descendant arrêté" "mort" "$(vivant "$fige_pid" && echo vivant || echo mort)"
check "test figé : l'autre test reste vert" "1" "$(printf '%s\n' "$out" | grep -c '^PASS pass1 ' || true)"
check "test figé : ligne finale" "UNIT_TESTS: fail total=2 passed=1 failed=1" "$(last "$out")"
# Un descendant sourd à SIGTERM ne retient pas le test au-delà de la grâce.
printf '#!/bin/bash\nbash -c '"'"'trap "" TERM; echo $$ > "%s/s/sourd.pid"; while :; do sleep 1; done'"'"'\n' "$tmp" > "$tmp/s/sourd.sh"
t0=$(date +%s)
rc=0; out="$(AI_CONTEXT_TEST_MAX_SECONDS=1 AI_CONTEXT_TEST_GRACE_SECONDS=2 bash "$RUNNER" --quiet --jobs=1 --logs="$tmp/l11s" "$tmp/s/sourd.sh")" || rc=$?
t1=$(( $(date +%s) - t0 ))
sourd_pid="$(cat "$tmp/s/sourd.pid" 2>/dev/null || echo 999999999)"
check "test figé et sourd : arrêté après la grâce" "1" "$([ "$rc" -eq 1 ] && [ "$t1" -le 15 ] && echo 1 || echo "0 (rc=$rc ${t1}s)")"
check "test figé et sourd : descendant arrêté" "mort" "$(vivant "$sourd_pid" && echo vivant || echo mort)"
check "test figé : signal affiché avec --quiet" "1" "$(printf '%s\n' "$out" | grep -c '^TIMEOUT sourd ' || true)"
kill -KILL "$fige_pid" "$sourd_pid" 2>/dev/null || true
# Un test arrêté qui rend 0 reste rouge : il n'est pas allé au bout.
printf '#!/bin/bash\ntrap "exit 0" TERM\nsleep 60 &\nwait\n' > "$tmp/s/poli.sh"
rc=0; out="$(AI_CONTEXT_TEST_MAX_SECONDS=1 AI_CONTEXT_TEST_GRACE_SECONDS=5 bash "$RUNNER" --jobs=1 --logs="$tmp/l11p" "$tmp/s/poli.sh")" || rc=$?
check "test arrêté qui rend 0 : suite rouge" "1" "$rc"
check "test arrêté qui rend 0 : FAIL 124 et TIMEOUT" "2" "$(printf '%s\n' "$out" | grep -cE '^(FAIL poli [0-9]+s rc=124|TIMEOUT poli [0-9]+s \(limite 1s\))$' || true)"
# Un descendant qui nettoie encore quand son parent a déjà rendu la main garde la grâce, et
# le lanceur attend qu'il ait fini.
printf '#!/bin/bash\nbash -c '"'"'trap "sleep 4; touch \\"%s/s/enfant.ok\\"; exit 0" TERM; while :; do sleep 0.2; done'"'"' &\nsleep 60\n' "$tmp" > "$tmp/s/enfant.sh"
t0=$(date +%s)
rc=0; out="$(AI_CONTEXT_TEST_MAX_SECONDS=1 AI_CONTEXT_TEST_GRACE_SECONDS=20 bash "$RUNNER" --jobs=1 --logs="$tmp/l11e" "$tmp/s/enfant.sh")" || rc=$?
t1=$(( $(date +%s) - t0 ))
check "test arrêté : le nettoyage d'un enfant va au bout avant le retour du lanceur" "1" "$([ -f "$tmp/s/enfant.ok" ] && echo 1 || echo 0)"
check "test arrêté : pas d'attente une fois l'enfant fini" "1" "$([ "$t1" -le 14 ] && echo 1 || echo "0 (${t1}s)")"
# Un processus lancé pendant le nettoyage, par un descendant dont le parent est déjà mort,
# est arrêté lui aussi après la grâce.
cat > "$tmp/s/tard.sh" <<'TEST'
#!/bin/bash
d="$(cd "$(dirname "$0")" && pwd)"
bash "$d/tard-enfant" "$d" &
sleep 60
TEST
cat > "$tmp/s/tard-enfant" <<'TEST'
range() { bash -c 'echo $$ > "$1/tard.pid"; sleep 60; :' _ "$1"; }
d="$1"; trap 'range "$d"' TERM
while :; do sleep 0.2; done
TEST
rc=0; out="$(AI_CONTEXT_TEST_MAX_SECONDS=1 AI_CONTEXT_TEST_GRACE_SECONDS=3 bash "$RUNNER" --jobs=1 --logs="$tmp/l11n" "$tmp/s/tard.sh")" || rc=$?
tard_pid="$(cat "$tmp/s/tard.pid" 2>/dev/null || echo absent)"
check "test arrêté : processus lancé pendant le nettoyage relevé" "1" "$([[ "$tard_pid" =~ ^[0-9]+$ ]] && echo 1 || echo "0 ($tard_pid)")"
check "test arrêté : processus lancé pendant le nettoyage arrêté" "mort" "$(vivant "${tard_pid/absent/999999999}" && echo vivant || echo mort)"
kill -KILL "${tard_pid/absent/999999999}" 2>/dev/null || true
# Un test qui rend lui-même 124 n'est pas annoncé comme arrêté par le lanceur.
printf '#!/bin/bash\nexit 124\n' > "$tmp/t/rend124.sh"
rc=0; out="$(bash "$RUNNER" --jobs=1 --logs="$tmp/l11r" "$tmp/t/rend124.sh")" || rc=$?
check "test qui rend 124 : pas de signal TIMEOUT" "0" "$(printf '%s\n' "$out" | grep -c '^TIMEOUT ' || true)"
for v in AI_CONTEXT_TEST_MAX_SECONDS AI_CONTEXT_TEST_GRACE_SECONDS; do
  rc=0; env "$v=vite" bash "$RUNNER" --logs="$tmp/l11v-$v" "$tmp/t/pass1.sh" >/dev/null 2>&1 || rc=$?
  check "$v invalide : 126" "126" "$rc"
done

# 12. Signal DOCKER_LEFTOVERS : faux docker en tête du PATH, dont l'état est un dossier ;
# un test y laisse un conteneur et un volume. Simple signal : code de sortie inchangé.
mkdir -p "$tmp/dockerbin" "$tmp/dstate"
printf 'c-existant\n' > "$tmp/dstate/c"; printf 'n-existant\n' > "$tmp/dstate/n"; printf 'v-existant\n' > "$tmp/dstate/v"
cat > "$tmp/dockerbin/docker" <<FAKE
#!/bin/bash
case "\$1 \$2" in
  "ps -a") cat "$tmp/dstate/c" ;;
  "network ls") cat "$tmp/dstate/n" ;;
  "volume ls") cat "$tmp/dstate/v" ;;
  *) exit 1 ;;
esac
FAKE
chmod +x "$tmp/dockerbin/docker"
printf '#!/bin/bash\necho c-laisse >> "%s"\necho v-laisse >> "%s"\n' "$tmp/dstate/c" "$tmp/dstate/v" > "$tmp/t/fuit.sh"
rc=0; out="$(PATH="$tmp/dockerbin:$PATH" AI_CONTEXT_TEST_DOCKER_CHECK=1 bash "$RUNNER" --quiet --jobs=2 --logs="$tmp/l12" "$tmp/t/pass1.sh" "$tmp/t/fuit.sh")" || rc=$?
check "restes Docker : code 0 (simple signal)" "0" "$rc"
check "restes Docker : comptés par sorte et nommés" "1" "$(printf '%s\n' "$out" | grep -c '^DOCKER_LEFTOVERS: containers=+1 networks=+0 volumes=+1 : c-laisse v-laisse (listes : ')"
check "restes Docker : la ligne finale reste la dernière" "UNIT_TESTS: ok total=2 passed=2 failed=0" "$(last "$out")"
rc=0; out="$(PATH="$tmp/dockerbin:$PATH" AI_CONTEXT_TEST_DOCKER_CHECK=1 bash "$RUNNER" --quiet --jobs=2 --logs="$tmp/l12b" "$tmp/t/pass1.sh" "$tmp/t/pass2.sh")" || rc=$?
check "aucun reste Docker : pas de signal" "0" "$(printf '%s\n' "$out" | grep -c '^DOCKER_LEFTOVERS' || true)"
rc=0; out="$(PATH="$tmp/dockerbin:$PATH" bash "$RUNNER" --quiet --jobs=2 --logs="$tmp/l12c" "$tmp/t/pass1.sh" "$tmp/t/fuit.sh")" || rc=$?
check "sous-ensemble sans réglage : relevé Docker non fait" "0" "$(printf '%s\n' "$out" | grep -c '^DOCKER_LEFTOVERS' || true)"
rc=0; out="$(PATH="$tmp/dockerbin:$PATH" AI_CONTEXT_TEST_DOCKER_CHECK=0 bash "$RUNNER" --quiet --jobs=2 --logs="$tmp/l12d" "$tmp/t/pass1.sh" "$tmp/t/fuit.sh")" || rc=$?
check "relevé Docker coupé par AI_CONTEXT_TEST_DOCKER_CHECK=0" "0" "$(printf '%s\n' "$out" | grep -c '^DOCKER_LEFTOVERS' || true)"

# 9. Câblage : la suite configurée passe par le lanceur, le smoke ne rejoue pas tests/unit.
cmd="$(bash -c '. .ai/scripts/_lib.sh; _read_yaml_scalar quality full_test_cmd .ai/project/config.yml')"
check "quality.full_test_cmd lance la suite parallèle" "bash tests/run-unit-tests.sh" "$cmd"
check "le smoke ne relance aucun test unitaire" "0" "$(grep -c 'bash tests/unit/' tests/smoke-test.sh || true)"

if [ "$fails" -gt 0 ]; then
  echo "✗ $fails échec(s)"
  exit 1
fi
echo "✓ test-run-unit-tests"
