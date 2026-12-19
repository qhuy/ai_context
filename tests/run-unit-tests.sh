#!/bin/bash
# run-unit-tests.sh — Suite unitaire complète (tests/unit/*.sh), en parallèle.
#
# Chaque script tourne dans son propre processus `bash`, avec sa sortie complète
# (stdout + stderr) dans un fichier par test. Un seul test en échec suffit à rendre
# la suite rouge. Les tests les plus longs (liste LONG_TESTS) partent en premier : la
# durée de la suite tend vers celle du test le plus long. Les tests jugés non
# parallélisables (liste SERIAL_TESTS) tournent ensuite, un par un.
#
# Usage :
#   bash tests/run-unit-tests.sh [--jobs=N] [--logs=<dossier>] [--quiet] [<test.sh>...]
#
# --jobs=N    : nombre de tests simultanés, de 1 à 256 (défaut : AI_CONTEXT_TEST_JOBS,
#               sinon le nombre de cœurs ; 1 rejoue la suite en séquentiel).
# --logs=DIR  : dossier des sorties par test, neuf ou vide (défaut : dossier temporaire
#               neuf, conservé). Un dossier non vide est refusé (code 126).
# --quiet     : n'affiche ni la ligne par test ni les journaux en échec.
# <test.sh>   : sous-ensemble à jouer (défaut : tous les tests/unit/*.sh). La suite
#               complète, celle que `quality.full_test_cmd` configure, se lance sans argument.
#
# Sortie (stdout) : une ligne par test (`PASS|FAIL <nom> <durée>s`), le journal complet
# de chaque test en échec, les signaux éventuels, puis la ligne finale machine-lisible :
#   UNIT_TESTS: <ok|fail> total=<n> passed=<n> failed=<n> jobs=<n> duration=<s>s logs=<dossier>
# Signaux (affichés même avec --quiet, sans effet sur le code de sortie) :
#   SLOW <nom> <durée>s (seuil <s>s)  : test plus long que AI_CONTEXT_TEST_SLOW_SECONDS
#                                       (défaut 300) ; c'est lui qui borne la suite.
#   TIMEOUT <nom> <durée>s (limite <s>s) : test arrêté parce qu'il dépassait
#                                       AI_CONTEXT_TEST_MAX_SECONDS (défaut 1800). Il est
#                                       rouge, avec le code 124 ; son nettoyage est joué.
#   DOCKER_LEFTOVERS: containers=+<n> networks=+<n> volumes=+<n> : <noms>  : objets Docker
#                                       apparus pendant la suite et encore là à la fin, avec
#                                       les cinq premiers noms. Relevé sur la
#                                       suite complète (forcé ou coupé par
#                                       AI_CONTEXT_TEST_DOCKER_CHECK=1|0) ; une autre session
#                                       du poste peut en être la cause.
# Code de sortie : 0 si tous les tests passent, 1 si un test échoue, 126 quand la suite
# n'a pas pu être lancée (argument ou --jobs invalide, test introuvable, tests homonymes,
# dossier de journaux inutilisable) : check-baseline-regression.sh lit 126 comme une suite
# non exécutée (`inconclusive`), jamais comme un rouge comparable à la base. Un test sans code de retour enregistré (tué, interrompu)
# compte comme un échec. Interrompu (INT, TERM, HUP), le lanceur arrête tous ses
# descendants, écrit `UNIT_TESTS: fail reason=interrompu` et sort en 130, 143 ou 129. Un
# test arrêté (interruption ou limite de durée) a AI_CONTEXT_TEST_GRACE_SECONDS (défaut 30)
# pour nettoyer ce qu'il a créé ; au-delà, il est tué.
# Limite : lancé en arrière-plan par un shell non interactif, bash démarre avec SIGINT
# ignoré et ne peut plus le piéger ; TERM et HUP restent pris en compte (c'est TERM
# qu'envoie check-baseline-regression.sh).

set -uo pipefail

# Les chemins passés (--logs, tests) sont relatifs au répertoire de l'appelant : ils sont
# rendus absolus avant le `cd` à la racine du dépôt, d'où les tests sont lancés.
repo="$(cd "$(dirname "$0")/.." && pwd)" || exit 126

# Tests qui ne doivent pas tourner en même temps que les autres : ils écrivent dans le
# dépôt lui-même, que d'autres tests lisent ou recopient. Les autres travaillent dans
# leur propre dossier temporaire (mktemp) ou lisent le dépôt sans l'écrire.
#   test-context-relevance.sh : déplace, écrit puis supprime .ai/.context-relevance.jsonl
#   du dépôt et reconstruit son index (cas 9 et 10, features-for-path sur le dépôt réel).
#   test-matcher-multi-level.sh : reconstruit l'index du dépôt (features-for-path sur le
#   dépôt réel) ; le fichier temporaire .ai/.feature-index.json.XXXXXX, recopié par un test
#   qui duplique le dépôt (test-project-overlay.sh), y fait échouer check-dogfood-drift.
# Relevé : chaque test lancé seul, index du dépôt supprimé avant, `git status --ignored` et
# `find -newer` comparés avant/après ; seuls ces deux tests écrivent dans le dépôt.
SERIAL_TESTS=(test-context-relevance.sh test-matcher-multi-level.sh)

# Tests les plus longs, du plus long au moins long : placés en tête de la file, ils
# démarrent dès le début au lieu d'attendre leur tour dans l'ordre alphabétique (le test
# le plus long partait environ 100 s après le début). Relevé du 2026-12-10, moyenne de
# trois suites complètes à 16 tâches : de 514 s (test-starter-engine) à 102 s. Un nom
# absent de la sélection est ignoré ; test-run-unit-tests.sh vérifie que chaque nom
# désigne un test existant. À relever de nouveau quand la ligne SLOW change.
LONG_TESTS=(
  test-starter-engine.sh test-starter-api-contract.sh test-starter-dotnet-api.sh
  test-tech-stack-presets.sh test-dogfood-drift-extra.sh test-targeted-regressions.sh
  test-dev-report.sh test-project-overlay.sh test-dev-batch.sh test-starter-go-api.sh
  test-adverse-review.sh test-starter-python-api.sh test-hook-index-bounded-refresh.sh
  test-starter-flutter-app.sh
)

jobs="${AI_CONTEXT_TEST_JOBS:-}"
slow_after="${AI_CONTEXT_TEST_SLOW_SECONDS:-300}"
# Plus long test vert relevé le 2026-12-19 : 1333 s (test-starter-engine, poste saturé).
max_seconds="${AI_CONTEXT_TEST_MAX_SECONDS:-1800}"
grace="${AI_CONTEXT_TEST_GRACE_SECONDS:-30}"
logs=""
quiet=0
selected=()
for arg in "$@"; do
  case "$arg" in
    --jobs=*) jobs="${arg#*=}" ;;
    --logs=*) logs="${arg#*=}" ;;
    --quiet)  quiet=1 ;;
    -h|--help) sed -n '2,46p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "run-unit-tests.sh : argument inconnu '$arg'" >&2; exit 126 ;;
    *) selected+=("$arg") ;;
  esac
done

if [[ -z "$jobs" ]]; then
  jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo "${NUMBER_OF_PROCESSORS:-4}")"
fi
if ! [[ "$jobs" =~ ^[1-9][0-9]{0,2}$ ]] || [[ "$jobs" -gt 256 ]]; then
  echo "run-unit-tests.sh : --jobs attend un entier de 1 à 256 (reçu '$jobs')" >&2
  exit 126
fi
if ! [[ "$slow_after" =~ ^[1-9][0-9]{0,5}$ ]]; then
  echo "run-unit-tests.sh : AI_CONTEXT_TEST_SLOW_SECONDS attend un entier positif (reçu '$slow_after')" >&2
  exit 126
fi
if ! [[ "$max_seconds" =~ ^[1-9][0-9]{0,5}$ ]]; then
  echo "run-unit-tests.sh : AI_CONTEXT_TEST_MAX_SECONDS attend un entier positif (reçu '$max_seconds')" >&2
  exit 126
fi
if ! [[ "$grace" =~ ^[1-9][0-9]{0,3}$ ]]; then
  echo "run-unit-tests.sh : AI_CONTEXT_TEST_GRACE_SECONDS attend un entier positif (reçu '$grace')" >&2
  exit 126
fi
command -v xargs >/dev/null 2>&1 || { echo "run-unit-tests.sh : xargs introuvable" >&2; exit 126; }

# Relevé Docker : par défaut sur la suite complète seulement (un sous-ensemble est souvent
# joué pendant qu'une autre suite tourne).
docker_check="${AI_CONTEXT_TEST_DOCKER_CHECK:-}"
if [[ -z "$docker_check" ]]; then
  if [[ ${#selected[@]} -eq 0 ]]; then docker_check=1; else docker_check=0; fi
fi

if [[ ${#selected[@]} -eq 0 ]]; then
  for t in "$repo"/tests/unit/*.sh; do [[ -f "$t" ]] && selected+=("$t"); done
fi
if [[ ${#selected[@]} -eq 0 ]]; then
  echo "run-unit-tests.sh : aucun test à jouer" >&2
  exit 126
fi
for t in "${selected[@]}"; do
  [[ -f "$t" ]] || { echo "run-unit-tests.sh : test introuvable '$t'" >&2; exit 126; }
done
for i in "${!selected[@]}"; do
  t="${selected[$i]}"
  selected[i]="$(cd "$(dirname "$t")" && pwd)/$(basename "$t")"
done
# Journaux nommés d'après le nom de fichier : deux tests homonymes partageraient leur
# résultat (le second écraserait le premier). Refus avant tout lancement.
dup="$(for t in "${selected[@]}"; do basename "$t" .sh; done | sort | uniq -d | sed -n 1p)"
if [[ -n "$dup" ]]; then
  echo "run-unit-tests.sh : deux tests portent le même nom '$dup' (journaux en collision)" >&2
  exit 126
fi

# Dossier des journaux neuf ou vide : aucun résultat d'une exécution antérieure ne peut
# être relu comme celui de cette exécution.
if [[ -z "$logs" ]]; then
  logs="$(mktemp -d "${TMPDIR:-/tmp}/unit-tests.XXXXXX")" || { echo "run-unit-tests.sh : mktemp a échoué" >&2; exit 126; }
else
  if [[ -e "$logs" && -n "$(ls -A "$logs" 2>/dev/null)" ]]; then
    echo "run-unit-tests.sh : --logs doit désigner un dossier neuf ou vide ('$logs')" >&2
    exit 126
  fi
  mkdir -p "$logs" || { echo "run-unit-tests.sh : impossible de créer '$logs'" >&2; exit 126; }
fi
if ! : > "$logs/.probe" 2>/dev/null; then
  echo "run-unit-tests.sh : dossier des journaux non inscriptible ('$logs')" >&2
  exit 126
fi
rm -f "$logs/.probe"
# Chemin absolu : les tests changent de répertoire, un chemin relatif (verrou, journaux)
# désignerait alors un autre endroit.
logs="$(cd "$logs" && pwd)" || exit 126
cd "$repo" || exit 126

is_serial() {
  local name="$1" s
  for s in "${SERIAL_TESTS[@]+"${SERIAL_TESTS[@]}"}"; do [[ "$s" == "$name" ]] && return 0; done
  return 1
}

is_long() {
  local name="$1" s
  for s in "${LONG_TESTS[@]+"${LONG_TESTS[@]}"}"; do [[ "$s" == "$name" ]] && return 0; done
  return 1
}

# File des tests parallèles : les tests longs d'abord, dans l'ordre de LONG_TESTS, puis
# les autres dans l'ordre de la sélection.
parallel=()
serial=()
for l in "${LONG_TESTS[@]+"${LONG_TESTS[@]}"}"; do
  for t in "${selected[@]}"; do
    [[ "$(basename "$t")" == "$l" ]] && ! is_serial "$l" && parallel+=("$t")
  done
done
for t in "${selected[@]}"; do
  n="$(basename "$t")"
  if is_serial "$n"; then serial+=("$t"); elif ! is_long "$n"; then parallel+=("$t"); fi
done

# Objets Docker présents (un nom par ligne, préfixé par sa sorte), ou rien si Docker ne
# répond pas : la comparaison avant/après ne porte alors sur rien. Des noms plutôt que des
# identifiants : le signal se lit sans autre commande (un projet rendu par un test se
# reconnaît à son nom, le conteneur d'une autre session aussi).
docker_objects() {
  command -v docker >/dev/null 2>&1 || return 0
  docker ps -a --format '{{.Names}}' 2>/dev/null | sed 's/^/c /'
  docker network ls --format '{{.Name}}' 2>/dev/null | sed 's/^/n /'
  docker volume ls -q 2>/dev/null | sed 's/^/v /'
}

# Verrou d'index propre à chaque test : par défaut `with_index_lock` (_lib.sh) prend un
# verrou global à l'utilisateur (/tmp/.ai-context-<uid>-index-lock, délai de 3 s), partagé
# par tous les tests et par tout autre dépôt du poste ; en parallèle, un test pourrait
# attendre le verrou d'un autre jusqu'au délai et échouer. Un test qui pose lui-même
# AI_CONTEXT_LOCK_DIR garde le sien.
mkdir -p "$logs/.locks" || { echo "run-unit-tests.sh : impossible de créer '$logs/.locks'" >&2; exit 126; }

# Lanceur d'un test (arguments : <dossier des journaux> <limite de durée> <grâce> <test>,
# xargs ajoutant le test en dernier) : sortie complète dans <nom>.log, puis
# « <code> <durée> [limite] » dans <nom>.rc. Le .rc n'est écrit qu'à la fin : son absence
# signale un test interrompu.
# Chaque test a son propre groupe de processus (`set -m`, coupé aussitôt pour que les
# commandes suivantes ne touchent pas au terminal) : tout ce qu'il lance y reste, même
# pendant son nettoyage ou après la mort d'un parent, et s'arrête d'un seul ordre. Un test
# est arrêté quand il dépasse la limite (code 124, même s'il rend 0 : il n'est pas allé au
# bout) ou quand la suite est interrompue : SIGTERM, la grâce pour nettoyer, puis SIGKILL.
# shellcheck disable=SC2016 # développé par le bash enfant, pas ici
run_one='logs="$1"; max="$2"; grace="$3"; t="$4"; n="$(basename "$t" .sh)"; SECONDS=0
stop=""; trap "stop=interrompu" TERM INT HUP
set -m
AI_CONTEXT_LOCK_DIR="$logs/.locks/$n" bash "$t" >"$logs/$n.log" 2>&1 </dev/null & p=$!
set +m
while kill -0 "$p" 2>/dev/null; do
  [ -n "$stop" ] || [ "$SECONDS" -lt "$max" ] || stop=limite
  [ -z "$stop" ] || break
  sleep 0.2
done
if [ -n "$stop" ]; then
  kill -TERM -- "-$p" 2>/dev/null; i=0
  while [ "$i" -lt $((grace * 5)) ] && kill -0 -- "-$p" 2>/dev/null; do sleep 0.2; i=$((i + 1)); done
  kill -KILL -- "-$p" 2>/dev/null
fi
wait "$p"; rc=$?
[ "$stop" != interrompu ] || exit 0
if [ "$stop" = limite ]; then
  rc=124; printf "run-unit-tests.sh : limite de %s s dépassée, test arrêté\n" "$max" >>"$logs/$n.log"
fi
printf "%s %s %s\n" "$rc" "$SECONDS" "$stop" >"$logs/$n.rc"
exit 0'

# Interruption : arrêter tous les descendants (xargs, lanceurs, tests) avant de sortir.
# `set -m` place chaque tâche lancée en arrière-plan dans son propre groupe de processus
# (identifiant = PID de la tâche), et un Ctrl-C au terminal n'atteint que le lanceur. Il
# arrête le groupe de xargs et des lanceurs de test ; chacun de ceux-ci arrête le groupe de
# son test et l'attend, au plus la grâce. Deux secondes de grâce ne suffisaient pas à
# retirer un projet Docker : il restait sur le poste. SIGKILL ne sert qu'à un lanceur de
# test bloqué, d'où les cinq secondes de marge. Lancements en arrière-plan + `wait` : bash
# ne joue un piège qu'entre deux commandes au premier plan, le `wait` le rend immédiat.
set -m
child_pid=""
stop_children() {
  [[ -n "$child_pid" ]] || return 0
  kill -TERM -- "-$child_pid" 2>/dev/null || kill -TERM "$child_pid" 2>/dev/null || true
  local i=0
  while [[ $i -lt $(((grace + 5) * 10)) ]] && kill -0 -- "-$child_pid" 2>/dev/null; do sleep 0.1; i=$((i + 1)); done
  kill -KILL -- "-$child_pid" 2>/dev/null || true
  wait "$child_pid" 2>/dev/null || true
  child_pid=""
}

trap 'stop_children; echo "UNIT_TESTS: fail reason=interrompu logs=$logs"; exit 130' INT
trap 'stop_children; echo "UNIT_TESTS: fail reason=interrompu logs=$logs"; exit 143' TERM
trap 'stop_children; echo "UNIT_TESTS: fail reason=interrompu logs=$logs"; exit 129' HUP

[[ "$docker_check" == 1 ]] && docker_objects | sort > "$logs/.docker-before"
start=$(date +%s)
if [[ ${#parallel[@]} -gt 0 ]]; then
  # File d'attente dans un fichier plutôt qu'un tube : xargs est alors seul dans sa tâche,
  # et `$!` est bien l'identifiant du groupe.
  printf '%s\0' "${parallel[@]}" > "$logs/.queue"
  xargs -0 -n 1 -P "$jobs" bash -c "$run_one" _run_one_ "$logs" "$max_seconds" "$grace" < "$logs/.queue" >/dev/null 2>"$logs/.xargs.err" &
  child_pid=$!
  xargs_rc=0
  wait "$child_pid" || xargs_rc=$?
  child_pid=""
  rm -f "$logs/.queue"
  # xargs en échec sans qu'aucun test n'ait démarré (aucun journal : le lanceur de test le
  # crée avant d'exécuter le test) : la suite n'a pas démarré (-P refusé…). Jamais un rouge
  # ordinaire, comparable à la base : 126. Un test démarré puis interrompu reste un rouge (1).
  if [[ "$xargs_rc" -ne 0 ]] && ! ls "$logs"/*.log >/dev/null 2>&1; then
    echo "run-unit-tests.sh : la suite n'a pas démarré (xargs code $xargs_rc)" >&2
    cat "$logs/.xargs.err" >&2 2>/dev/null || true
    echo "UNIT_TESTS: fail reason=non-lancee logs=$logs"
    exit 126
  fi
fi
for t in "${serial[@]+"${serial[@]}"}"; do
  bash -c "$run_one" _run_one_ "$logs" "$max_seconds" "$grace" "$t" >/dev/null 2>&1 &
  child_pid=$!
  wait "$child_pid" || true
  child_pid=""
done
duration=$(( $(date +%s) - start ))

total=0 passed=0 failed=0
failed_names=()
for t in "${selected[@]}"; do
  n="$(basename "$t" .sh)"
  total=$((total + 1))
  rc="" dur="?"
  [[ -f "$logs/$n.rc" ]] && read -r rc dur _ < "$logs/$n.rc"
  if [[ "$rc" == "0" ]]; then
    passed=$((passed + 1))
    [[ "$quiet" -eq 1 ]] || echo "PASS $n ${dur}s"
  else
    failed=$((failed + 1))
    failed_names+=("$n")
    [[ "$quiet" -eq 1 ]] || echo "FAIL $n ${dur}s rc=${rc:-absent}"
  fi
done

if [[ "$quiet" -eq 0 ]]; then
  for n in "${failed_names[@]+"${failed_names[@]}"}"; do
    # Journal complet : en CI, les fichiers du dossier des journaux ne sont pas publiés.
    echo "--- journal de $n ($logs/$n.log) ---"
    cat "$logs/$n.log" 2>/dev/null || echo "(journal absent)"
  done
fi

# Signaux : jamais un rouge (une durée dépend du poste, et un objet Docker peut venir
# d'une autre session), toujours affichés pour ne pas passer inaperçus.
for t in "${selected[@]}"; do
  n="$(basename "$t" .sh)"
  rc="" dur="" why=""
  [[ -f "$logs/$n.rc" ]] && read -r rc dur why < "$logs/$n.rc"
  [[ "$dur" =~ ^[0-9]+$ && "$dur" -gt "$slow_after" ]] && echo "SLOW $n ${dur}s (seuil ${slow_after}s)"
  [[ "$why" == limite ]] && echo "TIMEOUT $n ${dur}s (limite ${max_seconds}s)"
done
if [[ "$docker_check" == 1 && -f "$logs/.docker-before" ]]; then
  docker_objects | sort > "$logs/.docker-after"
  new="$(comm -13 "$logs/.docker-before" "$logs/.docker-after")"
  if [[ -n "$new" ]]; then
    more=""; [[ "$(grep -c . <<<"$new")" -gt 5 ]] && more=" …"
    echo "DOCKER_LEFTOVERS: containers=+$(grep -c '^c ' <<<"$new") networks=+$(grep -c '^n ' <<<"$new") volumes=+$(grep -c '^v ' <<<"$new") : $(head -n 5 <<<"$new" | cut -d' ' -f2- | tr '\n' ' ' | sed 's/ $//')$more (listes : $logs/.docker-before et .docker-after)"
  fi
fi

status=ok
[[ "$failed" -eq 0 ]] || status=fail
echo "UNIT_TESTS: $status total=$total passed=$passed failed=$failed jobs=$jobs duration=${duration}s logs=$logs"
[[ "$failed" -eq 0 ]]
