# shellcheck shell=bash
# parallele.sh — Joue en parallèle les volets indépendants d'un même test.
#
# À charger par un test long (`. "$repo_root/tests/lib/parallele.sh"`), avec `$tmp` posé.
#   par_run <nom> <commande...>   lance la commande dans un sous-processus ; sortie gardée
#   par_wait                      attend tout, imprime les sorties dans l'ordre de lancement,
#                                 puis rend 1 si un volet a échoué
# Un volet ne change aucune variable du test et n'écrit que dans ses propres fichiers.
# AI_CONTEXT_TEST_INNER_JOBS : volets simultanés, 4 par défaut (1 : l'un après l'autre).
# Compatible Bash 3.2 : pas de `wait -n`.

par_max="${AI_CONTEXT_TEST_INNER_JOBS:-4}"
[[ "$par_max" =~ ^[1-9][0-9]?$ ]] || { echo "AI_CONTEXT_TEST_INNER_JOBS=$par_max : entier de 1 à 99 attendu" >&2; exit 1; }
par_names=()
par_pids=()

par_run() {
  local name="$1"; shift
  mkdir -p "$tmp/.par"
  while [[ "$(jobs -rp | wc -l)" -ge "$par_max" ]]; do sleep 0.1; done
  rm -f "$tmp/.par/$name.rc"
  # Le volet note lui-même son code : Bash oublie celui d'un processus terminé dès que le système
  # donne son numéro à un autre, ce qui arrive sur une machine chargée.
  ( set +e; ( set -e; "$@" ); echo "$?" >"$tmp/.par/$name.rc" ) >"$tmp/.par/$name.out" 2>&1 </dev/null &
  par_pids+=("$!")
  par_names+=("$name")
}

par_wait() {
  local i code rc=0
  for i in ${par_pids[@]+"${!par_pids[@]}"}; do
    wait "${par_pids[$i]}" 2>/dev/null || true
    code="$(cat "$tmp/.par/${par_names[$i]}.rc" 2>/dev/null || true)"
    [[ "$code" == 0 ]] || { rc=1; echo "✗ volet ${par_names[$i]} en échec (code ${code:-absent})" >&2; }
    cat "$tmp/.par/${par_names[$i]}.out"
  done
  par_names=()
  par_pids=()
  return "$rc"
}
