#!/bin/bash
# Contrat tests/run-unit-tests.sh (suite unitaire parallèle) : un seul test rouge
# rend la suite rouge ; un test interrompu (sans code enregistré) compte comme rouge ;
# chaque test garde sa sortie complète dans son propre fichier ; les tests tournent
# réellement en même temps ; la suite configurée du dépôt passe par ce lanceur et le
# smoke ne rejoue plus les tests unitaires.

set -euo pipefail

cd "$(dirname "$0")/../.."
RUNNER="$PWD/tests/run-unit-tests.sh"
# shellcheck source=../lib/windows.sh
. tests/lib/windows.sh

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

# 4 quater. Maintenance automatique de git coupée dans les tests : un commit ne la lance
# pas. Le témoin la rallume pour un commit : sans lui, une trace muette passerait pour vert.
cat > "$tmp/t/gitmaint.sh" <<'EOF'
#!/bin/bash
d="$(mktemp -d "${TMPDIR:-/tmp}/aic-gitmaint.XXXXXX")" || exit 1
trap 'rm -rf "$d"' EXIT
git init -q "$d/r" || exit 1
commit() { GIT_TRACE="$d/$1" git -C "$d/r" -c user.email=t@t -c user.name=t "${@:2}" commit -q --allow-empty -m "$1" || exit 1; }
commit coupe
commit temoin -c maintenance.auto=true
echo "reglage=$(git config maintenance.auto) appelant=$(git config aic.appelant)"
echo "coupe=$(grep -c 'run_command: .*maintenance run' "$d/coupe") temoin=$(grep -c 'run_command: .*maintenance run' "$d/temoin")"
EOF
rc=0; (unset GIT_CONFIG_COUNT; bash "$RUNNER" --jobs=1 --logs="$tmp/l4q" "$tmp/t/gitmaint.sh" >/dev/null) || rc=$?
check "maintenance de git : test joué" "0" "$rc"
check "maintenance de git : réglage actif dans un test" "reglage=false appelant=" "$(sed -n 1p "$tmp/l4q/gitmaint.log")"
check "maintenance de git : aucun lancement après un commit, témoin compris" "coupe=0 temoin=1" "$(sed -n 2p "$tmp/l4q/gitmaint.log")"
rc=0; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=aic.appelant GIT_CONFIG_VALUE_0=garde \
  bash "$RUNNER" --jobs=1 --logs="$tmp/l4r" "$tmp/t/gitmaint.sh" >/dev/null || rc=$?
check "maintenance de git : réglage de l'appelant gardé" "reglage=false appelant=garde" "$(sed -n 1p "$tmp/l4r/gitmaint.log")"
rc=0; GIT_CONFIG_COUNT=abc bash "$RUNNER" --jobs=1 --logs="$tmp/l4s" "$tmp/t/pass1.sh" >/dev/null 2>&1 || rc=$?
check "GIT_CONFIG_COUNT illisible : 126" "126" "$rc"

# 4 quinquies. Registre des relectures jetable pour toute la suite : jamais celui du poste,
# même quand l'appelant en a choisi un.
cat > "$tmp/t/registre.sh" <<'EOF'
#!/bin/bash
echo "registre=$AI_CONTEXT_REVIEW_REGISTRY"
echo "etat=$XDG_STATE_HOME"
EOF
rc=0; AI_CONTEXT_REVIEW_REGISTRY="$tmp/vrai.registre" XDG_STATE_HOME="$tmp/vrai-etat" \
  bash "$RUNNER" --jobs=1 --logs="$tmp/l4u" "$tmp/t/registre.sh" >/dev/null || rc=$?
check "registre des relectures : test joué" "0" "$rc"
check "registre des relectures : jetable, dans le dossier des journaux" "registre=$(cd "$tmp" && pwd)/l4u/.registre/relectures.registre" "$(sed -n 1p "$tmp/l4u/registre.log")"
check "registre des relectures : emplacement par défaut détourné" "etat=$(cd "$tmp" && pwd)/l4u/.etat" "$(sed -n 2p "$tmp/l4u/registre.log")"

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
check "aide : décrit les six signaux" "6" "$(printf '%s\n' "$help_out" | grep -cE '^  (SLOW |TIMEOUT |DOCKER_LEFTOVERS: |WOULD_SKIP |WOULD_MISS |REGISTRY_INVALID )')"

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
check "homonyme d'un test du registre, hors de tests/unit : aucun signal" "0" "$(printf '%s\n' "$out" | grep -cE '^(WOULD_|REGISTRY_)' || true)"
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

# 13. Relevé du registre « module → tests » (quality/gate-rapide, lot 3, étape 1) : dépôt
# jetable, avec le vrai lanceur, la vraie liste de modules, les vraies déclarations, et de
# faux tests et de faux outils rapides. Chaque groupe a son dépôt et part du même état (les
# neuf tests déjà verts une fois) ; les groupes tournent en même temps, leur sortie est
# affichée à la fin. `out` et `rc` viennent du dernier passage du groupe.
unset "${!AIC_STARTER_@}" "${!PERF_@}" "${!UV_@}"
long9="starter-engine tech-stack-presets starter-dotnet-api starter-python-api starter-api-contract starter-go-api starter-react-web starter-expo-app starter-flutter-app"
sans() { local n keep=""; for n in $long9; do case " $* " in *" $n "*) ;; *) keep="$keep $n" ;; esac; done; printf '%s' "${keep# }"; }
outils="copier git jq yq make docker go dotnet uv perl dart flutter xmllint node"
real_git="$(type -P git)"
# Un seul fichier pour tous les faux outils de tous les groupes, appelé par un lien à son nom :
# macOS contrôle chaque exécutable neuf à son premier lancement, un à la fois pour tout le poste
# (0,2 s). Un fichier par outil et par groupe retenait le premier relevé 33 s, et au-delà de sa
# limite de 60 s à côté d'autres tests longs : relevé abandonné, contrôles en échec.
faux="$tmp/faux-outil"
cat > "$faux" <<EOF
#!/bin/bash
o="\${0##*/}" etat="\${0%/*}/../etat"
case "\$o \$1" in
  "git --version") ;;
  git\ *) exec "$real_git" "\$@" ;;
  "docker info") exec test ! -f "\$etat/docker-muet" ;;
  "go env") exec cat "\$etat/reglages-go" ;;
esac
[ ! -f "\$etat/fige-\$o" ] || . "\$etat/fige-\$o"
[ ! -f "\$etat/r-\$o" ] || exit 1
cat "\$etat/v-\$o"
EOF
chmod +x "$faux"
rgit() { git -C "$reg" -c user.email=t@t -c user.name=t -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
passe() {
  rc=0; : > "$etat/joues"
  out="$(PATH="$rb:/usr/bin:/bin" TMPDIR="$t13/journaux" AI_CONTEXT_TEST_DOCKER_CHECK=0 bash "$reg/tests/run-unit-tests.sh" --jobs=10 "$@" 2>&1)" || rc=$?
}
# Noms donnés par un signal, dans l'ordre de long9.
sig() { local n res=""; for n in $long9; do if printf '%s\n' "$out" | grep "^$1 test-$n " >/dev/null; then res="$res $n"; fi; done; printf '%s' "${res# }"; }
signaux() { printf '%s\n' "$out" | grep -cE '^(WOULD_|REGISTRY_)' || true; }
vieillir() { local f; for f in "$memoire"/*; do awk -v s="$1" '{ $2 -= s; print }' "$f" > "$f.n"; mv "$f.n" "$f"; done; }
date_re='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z'
# Remplace la déclaration d'un test (ligne vide : la retire).
decl() { sed "s|^# registre:.*|$2|" "tests/unit/test-$1.sh" | grep '^# registre' > "$t13/decl" || true; { cat "$t13/decl"; grep -v '^# registre' "$reg/tests/unit/test-$1.sh"; } > "$t13/nouveau"; cp "$t13/nouveau" "$reg/tests/unit/test-$1.sh"; }

# Nouveau dépôt jetable du groupe, les neuf tests déjà verts une fois.
depot() {
  local n f o
  t13="$tmp/reg-$1"; reg="$t13/depot" etat="$t13/etat" rb="$t13/bin"; memoire="$reg/.git/aic-test-registry"
  mkdir -p "$reg/tests/unit" "$reg/.docs" "$reg/.ai/scripts" "$etat" "$rb" "$t13/journaux"
  cp "$RUNNER" "$reg/tests/"; cp tests/test-modules.conf "$reg/tests/" 2>/dev/null || true
  mkdir -p "$reg/tests/lib"; cp tests/lib/parallele.sh "$reg/tests/lib/"
  for n in $long9; do
    # Comportement réglé par un fichier hors du dépôt jetable : le script du test ne change pas.
    { echo '#!/bin/bash'; grep '^# registre:' "tests/unit/test-$n.sh" || true
      printf 'echo %s >> "%s/joues"\n[ ! -f "%s/%s" ] || . "%s/%s"\n' "$n" "$etat" "$etat" "$n" "$etat" "$n"; } > "$reg/tests/unit/test-$n.sh"
  done
  printf '#!/bin/bash\necho court >> "%s/joues"\n' "$etat" > "$reg/tests/unit/test-court.sh"
  moteur="$reg/template/.ai/scripts/outil.sh" code="$reg/template/apps/{% if back_tech == 'go' %}api{% endif %}/main.go"
  regle="$reg/template/.ai/rules/tech-go.md.jinja"
  for f in "$moteur" "$code" "$regle" "$reg/copier.yml" "$reg/.docs/fiche.md" "$reg/.ai/scripts/s.sh"; do mkdir -p "$(dirname "$f")"; echo x > "$f"; done
  echo '*.ignore' > "$reg/.gitignore"
  : > "$etat/reglages-go"
  for o in $outils; do echo "$o 1.0" > "$etat/v-$o"; ln -s "$faux" "$rb/$o"; done
  rgit init -q; rgit add -A; rgit commit -qm init; rgit tag v1.20.0; rgit tag v2.0.0
  passe
}

groupe_contenu() {
  depot contenu
  check "registre, premier passage : aucun signal" "0" "$(signaux)"
  check "registre, premier passage : suite verte" "0 UNIT_TESTS: ok total=10 passed=10 failed=0" "$rc $(last "$out")"
  passe
  check "registre, second passage : les neuf tests longs, et eux seuls" "$long9 / 9" "$(sig WOULD_SKIP) / $(signaux)"
  check "registre, second passage : tout est joué" "10" "$(grep -c . "$etat/joues")"
  check "registre, second passage : mêmes lignes PASS, ligne finale et code" "0 10 UNIT_TESTS: ok total=10 passed=10 failed=0" "$rc $(printf '%s\n' "$out" | grep -c '^PASS ') $(last "$out")"
  check "WOULD_SKIP : les neuf dépendent du modèle entier" "9" "$(printf '%s\n' "$out" | grep -cE "^WOULD_SKIP [^ ]+ modules=code-de-depart,rendu-et-regles,cadre-agents last_green=$date_re skipped_parts=0\$" || true)"
  passe --quiet "$reg/tests/unit/test-starter-go-api.sh" "$reg/tests/unit/test-court.sh"
  check "registre : sous-ensemble et --quiet, seul le test long joué est relevé" "starter-go-api / 1" "$(sig WOULD_SKIP) / $(signaux)"

  # Les neuf tests rendent tout le modèle : un octet du cadre des agents suffit.
  echo y >> "$moteur"; passe
  check "cadre des agents modifié : aucun des neuf" "0" "$(signaux)"
  # Le choix par module reste possible : deux tests qui ne déclarent que deux modules, pour l'essai.
  decl starter-go-api '# registre: modules=code-de-depart,rendu-et-regles'
  decl starter-react-web '# registre: modules=code-de-depart,rendu-et-regles'; passe
  # Contenu : un octet, un fichier neuf, un droit d'exécution, un fichier retiré.
  echo y >> "$moteur"; passe
  check "module non déclaré modifié : seuls les tests qui le déclarent perdent le relevé" "starter-go-api starter-react-web" "$(sig WOULD_SKIP)"
  if ! on_windows; then # NTFS n'a pas de droit d'exécution à changer.
    chmod +x "$moteur"; passe
    check "droit d'exécution changé : même effet" "starter-go-api starter-react-web" "$(sig WOULD_SKIP)"
  fi
  echo z > "$reg/template/neuf.md"; passe
  check "fichier neuf non suivi : même effet" "starter-go-api starter-react-web" "$(sig WOULD_SKIP)"
  rm "$moteur"; passe
  check "fichier retiré : même effet" "starter-go-api starter-react-web" "$(sig WOULD_SKIP)"
  echo y >> "$code"; passe
  check "code de départ modifié : aucun des neuf" "0" "$(signaux)"
  echo y >> "$regle"; passe
  check "règle du modèle modifiée : aucun des neuf" "0" "$(signaux)"
  echo y >> "$reg/copier.yml"; passe
  check "copier.yml modifié : aucun des neuf" "0" "$(signaux)"
  for f in .docs/fiche.md .ai/scripts/s.sh tests/unit/test-court.sh; do echo '# y' >> "$reg/$f"; done; passe
  check "fiche, script de .ai/scripts et test court modifiés : les neuf restent" "$long9" "$(sig WOULD_SKIP)"
}

groupe_propre() {
  depot propre
  # Part propre au test.
  echo '# y' >> "$reg/tests/unit/test-starter-go-api.sh"; passe
  check "script d'un test : lui et ceux qui le déclarent" "$(sans starter-go-api starter-dotnet-api starter-python-api)" "$(sig WOULD_SKIP)"
  rgit commit -q --allow-empty -m deux; rgit tag v2.1.0; passe
  check "nouvelle étiquette v* : test-starter-engine seul" "$(sans starter-engine)" "$(sig WOULD_SKIP)"
  rgit tag -f v1.20.0 >/dev/null; passe
  check "étiquette v1.20.0 déplacée : test-tech-stack-presets seul" "$(sans tech-stack-presets)" "$(sig WOULD_SKIP)"
  rgit tag vnext; passe; passe
  check "étiquette vnext posée : les neuf" "$long9" "$(sig WOULD_SKIP)"
  rgit commit -q --allow-empty -m trois; rgit tag v2.2.0; passe
  check "nouvelle version à côté de vnext : test-starter-engine seul" "$(sans starter-engine)" "$(sig WOULD_SKIP)"
}

# Part commune : outils, Docker, variables, lanceur.
groupe_versions() { # <groupe> <outils>
  local o; depot "$1"
  for o in $2; do
    echo "$o 2.0" > "$etat/v-$o"; passe
    check "version de $o changée : aucun des neuf" "0" "$(signaux)"
  done
  passe
  check "versions stables ($1) : les neuf de nouveau" "$long9" "$(sig WOULD_SKIP)"
}
groupe_versions1() { groupe_versions versions1 "copier git jq yq make docker go"; }
groupe_versions2() { groupe_versions versions2 "dotnet uv perl dart flutter xmllint node"; }

groupe_outils() {
  depot outils
  touch "$etat/r-dart"; passe
  check "version illisible (code non nul) : aucun des neuf" "0 0" "$rc $(signaux)"
  rm "$etat/r-dart"; passe
  check "version de nouveau lisible : le dernier vert est resté" "$long9" "$(sig WOULD_SKIP)"
  echo 'echo "en attente" >&2' > "$etat/fige-flutter"; passe; rm "$etat/fige-flutter"
  check "message d'attente sur la sortie d'erreur : les neuf" "$long9" "$(sig WOULD_SKIP)"
  # Rien sur la sortie normale, puis échec au second appel, qui lit la sortie d'erreur.
  printf '[ -f "%s/bascule" ] || { touch "%s/bascule"; exit 0; }\nrm "%s/bascule"; echo "outil indisponible" >&2; exit 42\n' "$etat" "$etat" "$etat" > "$etat/fige-xmllint"
  passe; rm "$etat/fige-xmllint"
  check "version lue sur la sortie d'erreur, en échec : aucun des neuf" "0" "$(signaux)"
  passe
  check "version lue sur la sortie d'erreur, en échec : rien de mémorisé" "$long9" "$(sig WOULD_SKIP)"
  : > "$etat/v-node"; passe
  check "version illisible (réponse vide) : aucun des neuf" "0" "$(signaux)"
  echo "node 1.0" > "$etat/v-node"; mv "$rb/dart" "$t13/dart-range"; passe
  check "outil retiré du poste : aucun des neuf" "0" "$(signaux)"
  passe
  check "outil absent deux fois de suite : les neuf" "$long9" "$(sig WOULD_SKIP)"
  mv "$t13/dart-range" "$rb/dart"; passe
  check "outil ajouté au poste : aucun des neuf" "0" "$(signaux)"
  grep -v '^outil dart ' "$reg/tests/test-modules.conf" > "$t13/conf" || true; cp "$t13/conf" "$reg/tests/test-modules.conf"; passe
  check "outil retiré de la liste commune : aucun des neuf" "0" "$(signaux)"
  touch "$etat/docker-muet"; passe
  check "Docker qui ne répond plus : aucun des neuf" "0" "$(signaux)"
}

groupe_variables() {
  depot variables
  for v in AIC_STARTER_ESSAI PERF_ESSAI UV_ESSAI; do
    export "$v=1"; passe
    check "variable $v posée : aucun des neuf" "0" "$(signaux)"
    [ "$v" != UV_ESSAI ] || { passe; check "variable stable : les neuf" "$long9" "$(sig WOULD_SKIP)"; }
    unset "$v"
  done
  passe
  # Autre session du poste : variables de session, agent SSH et variable sans rapport changés.
  for v in SSH_AUTH_SOCK TERM_SESSION_ID CLAUDE_CODE_SESSION_ID; do export "$v=session-a"; done; passe
  for v in SSH_AUTH_SOCK TERM_SESSION_ID CLAUDE_CODE_SESSION_ID SANS_RAPPORT; do export "$v=session-b"; done; passe
  check "autre session, une variable sans rapport en plus : les neuf" "$long9" "$(sig WOULD_SKIP)"
  unset SSH_AUTH_SOCK TERM_SESSION_ID CLAUDE_CODE_SESSION_ID SANS_RAPPORT
  # Secret : jamais sur la sortie, même avec `bash -x`, ni dans les journaux ni dans la mémoire.
  secret="jeton-factice-$$-4f2a9"; export UV_JETON="$secret"; passe; passe
  trace="$(PATH="$rb:/usr/bin:/bin" TMPDIR="$t13/journaux" AI_CONTEXT_TEST_DOCKER_CHECK=0 bash -x "$reg/tests/run-unit-tests.sh" --jobs=10 2>&1 || true)"
  unset UV_JETON
  check "secret : relevé normal" "$long9" "$(sig WOULD_SKIP)"
  check "secret : ni sur la sortie, ni dans la trace, ni sur le disque" "0 0 0" "$(printf '%s\n' "$out" | grep -cF "$secret" || true) $(printf '%s\n' "$trace" | grep -cF "$secret" || true) $(grep -rlF "$secret" "$t13/journaux" "$reg" 2>/dev/null | grep -c . || true)"
  passe
  echo "GOFLAGS='-mod=vendor'" > "$etat/reglages-go"; passe
  check "réglage de Go changé : aucun des neuf" "0" "$(signaux)"
  passe
  check "réglage de Go stable : les neuf" "$long9" "$(sig WOULD_SKIP)"
  echo '# y' >> "$reg/tests/run-unit-tests.sh"; passe
  check "lanceur modifié : aucun des neuf" "0" "$(signaux)"
}

groupe_rouges() {
  export AI_CONTEXT_TEST_MAX_SECONDS=40 AI_CONTEXT_TEST_GRACE_SECONDS=1
  depot rouges
  # Rouge, arrêt, saut : rien de mémorisé, dernier vert gardé.
  echo 'exit 1' > "$etat/starter-go-api"; passe
  check "rouge sur la même empreinte : WOULD_MISS" "1 starter-go-api" "$rc $(sig WOULD_MISS)"
  check "WOULD_MISS : forme" "1" "$(printf '%s\n' "$out" | grep -cE "^WOULD_MISS test-starter-go-api modules=code-de-depart,rendu-et-regles,cadre-agents last_green=$date_re\$" || true)"
  check "WOULD_MISS : jamais avec WOULD_SKIP" "$(sans starter-go-api)" "$(sig WOULD_SKIP)"
  rm "$etat/starter-go-api"; passe
  check "après un rouge : le dernier vert est resté" "$long9" "$(sig WOULD_SKIP)"
  echo a >> "$code"
  echo 'exit 1' > "$etat/starter-go-api"; echo 'sleep 120' > "$etat/starter-react-web"
  echo 'echo "⏭️  test-starter-expo-app SKIP (node absent)"; exit 0' > "$etat/starter-expo-app"
  passe
  check "nouveau contenu : aucun signal, même pour un rouge" "0" "$(signaux)"
  check "nouveau contenu : le test trop long est arrêté" "1" "$(printf '%s\n' "$out" | grep -c '^TIMEOUT test-starter-react-web ' || true)"
  rm "$etat/starter-go-api" "$etat/starter-react-web" "$etat/starter-expo-app"; passe
  check "rouge, arrêté ou sauté en entier : jamais mémorisé" "$(sans starter-go-api starter-react-web starter-expo-app)" "$(sig WOULD_SKIP)"
  flutter="$reg/tests/unit/test-starter-flutter-app.sh"
  echo b >> "$code"; echo 'kill -KILL "$PPID"; sleep 2' > "$etat/starter-flutter-app"; passe "$flutter"
  check "test interrompu, sans code : rouge, aucun signal" "1 0" "$rc $(signaux)"
  rm "$etat/starter-flutter-app"; passe "$flutter"
  check "test interrompu : jamais mémorisé" "0 0" "$rc $(signaux)"
}

# Même empreinte que le dernier vert : arrêt, saut en entier, volets sautés.
groupe_sauts() {
  # 40 s : le relevé a la même limite, et un poste chargé le ralentit.
  export AI_CONTEXT_TEST_MAX_SECONDS=40 AI_CONTEXT_TEST_GRACE_SECONDS=1
  depot sauts
  echo 'sleep 120' > "$etat/starter-react-web"
  echo 'echo "⏭️  test-starter-expo-app SKIP (node absent)"; exit 0' > "$etat/starter-expo-app"
  echo 'echo "  ⏭️  volet a sauté"; echo "⏭️  volet b sauté"; echo "dit ⏭️ au milieu"' > "$etat/starter-go-api"
  passe
  check "arrêté par la limite, même empreinte : WOULD_MISS" "starter-react-web" "$(sig WOULD_MISS)"
  check "sauté en entier, même empreinte : pas de signal" "$(sans starter-react-web starter-expo-app)" "$(sig WOULD_SKIP)"
  check "volets sautés : comptés" "1" "$(printf '%s\n' "$out" | grep -c '^WOULD_SKIP test-starter-go-api .* skipped_parts=2$' || true)"
  rm "$etat/starter-react-web" "$etat/starter-expo-app" "$etat/starter-go-api"; passe
  check "après un arrêt ou un saut : le dernier vert est resté" "$long9" "$(sig WOULD_SKIP)"
}

groupe_pendant() {
  depot pendant
  # Fichier modifié pendant la suite, par l'un des tests.
  printf 'echo m >> "%s"\n' "$reg/template/neuf.md" > "$etat/starter-go-api"; passe
  check "fichier modifié pendant la suite : aucun des neuf" "0" "$(signaux)"
  rm "$etat/starter-go-api"; passe
  check "fichier modifié pendant la suite : rien n'a été mémorisé" "0" "$(signaux)"

  # Limite de 24 heures des vrais audits de sécurité.
  vieillir 86000; passe
  check "audit réel, dernier vert de moins de 24 h : relevé" "$long9" "$(sig WOULD_SKIP)"
  vieillir 90000; passe
  check "audit réel, dernier vert de plus de 24 h : rien pour lui seul" "$(sans starter-api-contract)" "$(sig WOULD_SKIP)"
  export AI_CONTEXT_TEST_AUDIT_MAX_HOURS=48; passe; vieillir 90000; passe; unset AI_CONTEXT_TEST_AUDIT_MAX_HOURS
  check "audit réel, limite réglée à 48 h : relevé" "$long9" "$(sig WOULD_SKIP)"
  export AIC_STARTER_LIVE=1; passe; vieillir 90000; passe; unset AIC_STARTER_LIVE
  check "volet réel, plus de 24 h : seul le test sans audit est relevé" "tech-stack-presets" "$(sig WOULD_SKIP)"
  export AI_CONTEXT_TEST_AUDIT_MAX_HOURS=vite; passe; unset AI_CONTEXT_TEST_AUDIT_MAX_HOURS
  check "limite d'audit invalide : 126" "126" "$rc"
}

groupe_declarations() {
  depot declarations
  # Déclarations absentes ou invalides : signalées, test joué, les autres inchangés.
  cp -R "$reg/tests/unit" "$t13/unit-ok"
  decl starter-react-web ''
  decl starter-expo-app '# registre: modules=code-de-depart,inconnu'
  decl starter-flutter-app '# registre: modules=code-de-depart plus=tests/absent.sh'
  decl starter-api-contract '# registre: modules=code-de-depart audit=parfois'
  decl tech-stack-presets '# registre: plus=tag:v1.20.0'
  printf '# registre: modules=cadre-agents\n' >> "$reg/tests/unit/test-starter-engine.sh"
  passe
  check "déclarations invalides : tout est joué, suite verte" "0 10" "$rc $(grep -c . "$etat/joues")"
  check "déclarations invalides : seuls les tests valides sont relevés" "starter-dotnet-api starter-python-api starter-go-api" "$(sig WOULD_SKIP)"
  check "REGISTRY_INVALID : raisons" "test-starter-api-contract : élément inconnu 'audit=parfois'
test-starter-engine : plusieurs déclarations
test-starter-expo-app : module inconnu 'inconnu'
test-starter-flutter-app : fichier absent 'tests/absent.sh'
test-starter-react-web : déclaration absente
test-tech-stack-presets : aucun module" "$(printf '%s\n' "$out" | sed -n 's/^REGISTRY_INVALID //p')"
  cp "$t13/unit-ok"/* "$reg/tests/unit/"; passe
  check "déclarations rétablies : les neuf" "$long9" "$(sig WOULD_SKIP)"
}

groupe_memoire() {
  depot memoire
  # Fichier ignoré par Git sous template/ : l'empreinte ne le voit pas, aucun relevé.
  echo x > "$reg/template/apps/local.ignore"; passe
  check "fichier ignoré sous template/ : rien" "0" "$(signaux)"
  rm "$reg/template/apps/local.ignore"

  # Suite interrompue : aucun signal, rien de mémorisé.
  avant="$(cat "$memoire"/*)"
  printf 'touch "%s/parti"; sleep 30\n' "$etat" > "$etat/starter-go-api"
  PATH="$rb:/usr/bin:/bin" TMPDIR="$t13/journaux" AI_CONTEXT_TEST_DOCKER_CHECK=0 bash "$reg/tests/run-unit-tests.sh" --jobs=10 > "$t13/reg-int.out" 2>&1 &
  runner_pid=$!
  tries=0
  while [ ! -f "$etat/parti" ] && [ "$tries" -lt 600 ]; do sleep 0.1; tries=$((tries + 1)); done
  kill -TERM "$runner_pid" 2>/dev/null || true
  rc=0; wait "$runner_pid" 2>/dev/null || rc=$?
  rm "$etat/starter-go-api"
  check "suite interrompue : 143, aucun signal" "143 0" "$rc $(grep -cE '^(WOULD_|REGISTRY_)' "$t13/reg-int.out" || true)"
  check "suite interrompue : mémoire intacte" "$avant" "$(cat "$memoire"/*)"

  # Mémoire abîmée, non inscriptible, dépôt Git absent : suite normale.
  echo illisible > "$memoire/test-starter-go-api"; passe
  check "entrée illisible : pas de relevé pour ce test" "0 $(sans starter-go-api)" "$rc $(sig WOULD_SKIP)"
  passe
  check "entrée illisible : remplacée par le vert suivant" "$long9" "$(sig WOULD_SKIP)"
  rm -rf "$memoire"; touch "$memoire"; decl starter-react-web ''; passe
  check "mémoire non inscriptible : suite normale, aucun signal" "0 0 UNIT_TESTS: ok total=10 passed=10 failed=0" "$rc $(signaux) $(last "$out")"
  rm -rf "$reg/.git"; passe
  check "sans dépôt Git : suite normale, aucun signal" "0 0 UNIT_TESTS: ok total=10 passed=10 failed=0" "$rc $(signaux) $(last "$out")"
}

# Outil dont la commande de version ne rend jamais la main : le relevé est abandonné, jamais
# la suite ; rien ne reste en vie, ni après la limite, ni après une interruption.
groupe_fige() {
  depot fige
  printf 'sleep 300 &\necho $! > "%s/fige.pid"\nwait\n' "$etat" > "$etat/fige-uv"
  export AI_CONTEXT_TEST_MAX_SECONDS=12; passe; unset AI_CONTEXT_TEST_MAX_SECONDS
  check "outil figé : suite normale, tout est joué, aucun signal" "0 10 0 UNIT_TESTS: ok total=10 passed=10 failed=0" "$rc $(grep -c . "$etat/joues") $(signaux) $(last "$out")"
  check "outil figé : arrêté avec ce qu'il a lancé" "mort" "$(vivant "$(cat "$etat/fige.pid")" && echo vivant || echo mort)"
  rm "$etat/fige.pid"
  PATH="$rb:/usr/bin:/bin" TMPDIR="$t13/journaux" AI_CONTEXT_TEST_DOCKER_CHECK=0 bash "$reg/tests/run-unit-tests.sh" --jobs=10 > "$t13/reg-fige.out" 2>&1 &
  runner_pid=$!
  tries=0
  while [ ! -s "$etat/fige.pid" ] && [ "$tries" -lt 600 ]; do sleep 0.1; tries=$((tries + 1)); done
  t0=$(date +%s)
  kill -TERM "$runner_pid" 2>/dev/null || true
  rc=0; wait "$runner_pid" 2>/dev/null || rc=$?
  t1=$(( $(date +%s) - t0 ))
  check "interruption pendant le relevé : 143 sans attendre" "143 1" "$rc $([ "$t1" -le 15 ] && echo 1 || echo "0 (${t1}s)")"
  check "interruption pendant le relevé : rien ne reste en vie" "mort" "$(vivant "$(cat "$etat/fige.pid")" && echo vivant || echo mort)"
  rm "$etat/fige-uv"; passe
  check "outil de nouveau normal : le dernier vert est resté" "$long9" "$(sig WOULD_SKIP)"
}

groupes="fige contenu propre versions1 versions2 outils variables rouges sauts pendant declarations memoire"
for g in $groupes; do ( fails=0; "groupe_$g"; exit "$fails" ) > "$tmp/groupe-$g.out" 2>&1 & eval "pid_$g=$!"; done
for g in $groupes; do
  rc=0; eval "wait \$pid_$g" || rc=$?
  cat "$tmp/groupe-$g.out"
  [ "$rc" -eq 0 ] || { echo "  ✗ registre, groupe $g : code $rc"; fails=$((fails + rc)); }
done

# 14. Le vrai registre : neuf tests existants, aucun chemin mort, aucun outil oublié.
check "registre : les neuf tests longs" "$(printf 'test-%s\n' $long9 | sort)" "$(sed -n 's/^test //p' tests/test-modules.conf 2>/dev/null | sort)"
morts=""
while read -r sorte _ chemin; do
  case "$sorte" in module|reste) [ -n "$(git ls-files -- ":(glob)$chemin" | sed -n 1p)" ] || morts="$morts $chemin" ;; esac
done < tests/test-modules.conf
check "registre : chaque chemin de module désigne un fichier suivi" "" "$morts"
verifies="$(for n in $long9; do sed -n 's/.*for bin in \([^;]*\);.*/\1/p; s/.*command -v \([a-z][a-z]*\).*/\1/p; s/.*"$(\([a-z][a-z]*\) --version.*/\1/p' "tests/unit/test-$n.sh"; done | tr ' ' '\n' | sort -u)"
check "registre : liste commune = outils vérifiés au départ par les neuf tests" "$verifies" "$(sed -n 's/^outil \([^ ]*\) .*/\1/p' tests/test-modules.conf | sort)"

# 15. Source candidate de test-starter-engine et test-tech-stack-presets : leur vrai extrait, joué
# sur un dépôt qui porte tout ce qui les trompait. Elle ne contient que copier.yml et template/.
hote="$tmp/hote"; mkdir -p "$hote/template/sous" "$hote/docs"
hgit() { git -C "$hote" -c user.email=t@t -c user.name=t -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
git init -q "$hote"; echo q > "$hote/copier.yml"; echo doc > "$hote/docs/retire.md"
printf 'un\n' > "$hote/template/sous/garde.sh"; echo deux > "$hote/template/retire.md"; echo '*.lock' > "$hote/template/.gitignore"; echo l > "$hote/template/a.lock"
printf '* text=auto eol=crlf\n' > "$hote/.gitattributes"
hgit add -A; hgit add -f template/a.lock; hgit commit -qm init 2>/dev/null; hgit tag v1.20.0; hgit tag v1.30.0
hgit update-index --add --cacheinfo "160000,$(hgit rev-parse HEAD),fantome"; hgit commit -qm "sous-module fantôme"
rm "$hote/docs/retire.md" "$hote/template/retire.md"; ln -s nulle-part "$hote/lien-casse"; git init -q "$hote/imbrique"; echo neuf > "$hote/template/neuf.md"
for n in starter-engine tech-stack-presets; do
  e="$tmp/extrait-$n"; mkdir -p "$e/src"; cp "$hote/copier.yml" "$e/src/"; cp -R "$hote/template" "$e/src/template"
  { echo 'set -euo pipefail; repo_root="$1" tmp="$2" src="$2/src"; fail() { echo "$1" >&2; exit 1; }'
    sed -n '/^tpl="\$tmp\/tpl"$/,/^gitc tag .*v999\.0\.0/p' "tests/unit/test-$n.sh"; } > "$e/extrait.sh"
  rc=0; /bin/bash "$e/extrait.sh" "$hote" "$e" > "$e/sortie" 2>&1 || rc=$?
  check "$n : source candidate préparée malgré un fichier supprimé, un lien cassé, un dépôt imbriqué et un faux sous-module" "0" "$rc"
  check "$n : la source candidate est le modèle du disque, et rien d'autre" "copier.yml template/.gitignore template/a.lock template/neuf.md template/sous/garde.sh" "$(git -C "$e/tpl" ls-tree -r --name-only v999.0.0 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
  git clone -q -b v999.0.0 "$e/tpl" "$e/copie" 2>/dev/null || true
  check "$n : fins de ligne du modèle gardées malgré .gitattributes" "un" "$(cat "$e/copie/template/sous/garde.sh" 2>/dev/null)"
  check "$n : étiquettes publiées gardées" "v1.20.0 v1.30.0 v999.0.0" "$(git -C "$e/tpl" tag 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
done

# 9. Câblage : la suite configurée passe par le lanceur, le smoke ne rejoue pas tests/unit.
cmd="$(bash -c '. .ai/scripts/_lib.sh; _read_yaml_scalar quality full_test_cmd .ai/project/config.yml')"
check "quality.full_test_cmd lance la suite parallèle" "bash tests/run-unit-tests.sh" "$cmd"
check "le smoke ne relance aucun test unitaire" "0" "$(grep -c 'bash tests/unit/' tests/smoke-test.sh || true)"

if [ "$fails" -gt 0 ]; then
  echo "✗ $fails échec(s)"
  exit 1
fi
echo "✓ test-run-unit-tests"
