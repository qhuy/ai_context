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
# Relevé du registre « module → tests » (tests/test-modules.conf), pour les tests longs joués
# qu'il suit ; aucun test n'est sauté ni choisi, et le code de sortie ne change pas :
#   WOULD_SKIP <nom> modules=<a,b> last_green=<date> skipped_parts=<n> : test vert, déjà vert
#                                       sur le même contenu ; <n> volets y ont été sautés.
#   WOULD_MISS <nom> modules=<a,b> last_green=<date> : même cas, mais le test est rouge.
#   REGISTRY_INVALID <nom> : <raison>   : déclaration `# registre:` absente ou invalide.
#                                       AI_CONTEXT_TEST_AUDIT_MAX_HOURS (défaut 24) : âge
#                                       maximal du dernier vert d'un test à vrai audit.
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

# Tests qui ne doivent pas tourner en même temps que les autres. Les deux premiers écrivent dans le
# dépôt lui-même, que d'autres tests lisent ou recopient. Les autres travaillent dans
# leur propre dossier temporaire (mktemp) ou lisent le dépôt sans l'écrire.
#   test-context-relevance.sh : déplace, écrit puis supprime .ai/.context-relevance.jsonl
#   du dépôt et reconstruit son index (cas 9 et 10, features-for-path sur le dépôt réel).
#   test-matcher-multi-level.sh : reconstruit l'index du dépôt (features-for-path sur le
#   dépôt réel) ; le fichier temporaire .ai/.feature-index.json.XXXXXX, recopié par un test
#   qui duplique le dépôt (test-project-overlay.sh), y fait échouer check-dogfood-drift.
# Relevé pour ces deux-là : chaque test lancé seul, index du dépôt supprimé avant, `git status --ignored` et
# `find -newer` comparés avant/après ; seuls ces deux tests écrivent dans le dépôt.
# Deux autres chronomètrent un hook contre sa limite réelle de 3 s : sur une machine déjà occupée par
# d'autres tests, ils mesuraient la charge et non le hook (rouges par moments sous macOS et Windows).
#   test-hook-index-bounded-refresh.sh, test-hooks-sans-sous-processus.sh
SERIAL_TESTS=(test-context-relevance.sh test-matcher-multi-level.sh test-hook-index-bounded-refresh.sh test-hooks-sans-sous-processus.sh)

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
  test-adverse-review.sh test-starter-python-api.sh
  test-starter-flutter-app.sh
)

jobs="${AI_CONTEXT_TEST_JOBS:-}"
slow_after="${AI_CONTEXT_TEST_SLOW_SECONDS:-300}"
# Plus long test vert relevé le 2026-12-19 : 1333 s (test-starter-engine, poste saturé).
max_seconds="${AI_CONTEXT_TEST_MAX_SECONDS:-1800}"
grace="${AI_CONTEXT_TEST_GRACE_SECONDS:-30}"
audit_max_hours="${AI_CONTEXT_TEST_AUDIT_MAX_HOURS:-24}"
logs=""
quiet=0
selected=()
for arg in "$@"; do
  case "$arg" in
    --jobs=*) jobs="${arg#*=}" ;;
    --logs=*) logs="${arg#*=}" ;;
    --quiet)  quiet=1 ;;
    -h|--help) sed -n '2,54p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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
if ! [[ "$audit_max_hours" =~ ^[1-9][0-9]{0,3}$ ]]; then
  echo "run-unit-tests.sh : AI_CONTEXT_TEST_AUDIT_MAX_HOURS attend un entier positif (reçu '$audit_max_hours')" >&2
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
# verrou global à l'utilisateur (/tmp/.ai-context-<uid>-index.lock, délai de 3 s), partagé
# par tous les tests et par tout autre dépôt du poste ; en parallèle, un test pourrait
# attendre le verrou d'un autre jusqu'au délai et échouer. Un test qui pose lui-même
# AI_CONTEXT_LOCK_DIR garde le sien.
mkdir -p "$logs/.locks" || { echo "run-unit-tests.sh : impossible de créer '$logs/.locks'" >&2; exit 126; }

# Maintenance automatique de git coupée pour tous les tests : un `git commit` peut lancer
# en arrière-plan `git maintenance run --auto --detach`, qui regroupe les objets du dépôt
# et supprime les anciens pendant que copier clone ce dépôt ; le clone échoue alors au
# hasard (« hardlink different from source », « failed to copy file »). Le réglage passe
# par l'environnement : il vaut pour tout git lancé par un test et ne touche pas à la
# configuration du poste. Il s'ajoute après ceux que l'appelant a déjà posés.
git_config_n="${GIT_CONFIG_COUNT:-0}"
if ! [[ "$git_config_n" =~ ^(0|[1-9][0-9]{0,3})$ ]]; then
  echo "run-unit-tests.sh : GIT_CONFIG_COUNT attend un entier (reçu '$git_config_n')" >&2
  exit 126
fi
export "GIT_CONFIG_KEY_$git_config_n=maintenance.auto" "GIT_CONFIG_VALUE_$git_config_n=false"
export GIT_CONFIG_COUNT=$((git_config_n + 1))

# Registre des relectures jetable pour toute la suite (core/aic-shell-review-evidence-deposit) :
# un test qui lance adverse-review.sh --out sans l'isoler lui-même n'écrit pas dans le vrai
# registre du poste, et la barrière ne le lit pas. L'emplacement par défaut est détourné aussi
# (XDG_STATE_HOME). Toujours posé, même si l'appelant en a déjà choisi un.
export AI_CONTEXT_REVIEW_REGISTRY="$logs/.registre/relectures.registre" XDG_STATE_HOME="$logs/.etat"

# Sous Git Bash, `ln -s` recopie le fichier par défaut : un test de lien symbolique n'y verrait
# aucun lien. `native` crée un vrai lien si le compte en a le droit.
case "${OSTYPE:-}" in msys*|cygwin*) export MSYS="${MSYS:+$MSYS }winsymlinks:native" ;; esac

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

# ── Registre « module → tests » : relevé seul, jamais une décision ──
# Tests du registre présents dans la sélection, et dossier de leur dernier vert : une entrée
# par test, « <empreinte> <date epoch> <date lisible> », dans le dossier interne de Git de la
# copie de travail. Sans dépôt Git ou sans ce dossier, la liste est vide : aucun signal.
registry="tests/test-modules.conf"
registry_tests=()
registry_store=""
if [[ -f "$registry" ]]; then
  for t in "${selected[@]}"; do
    n="$(basename "$t" .sh)"
    [[ "$t" -ef "tests/unit/$n.sh" ]] && grep -qxF "test $n" "$registry" && registry_tests+=("$n")
  done
fi
if [[ ${#registry_tests[@]} -gt 0 ]]; then
  { prefix="$(git rev-parse --show-prefix)" && [[ -z "$prefix" ]] \
    && registry_store="$(git rev-parse --git-path aic-test-registry)" \
    && mkdir -p "$registry_store" && : > "$registry_store/.probe" && rm -f "$registry_store/.probe"; } 2>/dev/null \
    || registry_tests=()
fi

# Déclaration d'un test, lue dans son script : decl_modules, decl_plus, decl_audit, ou la
# raison de son refus dans decl_error.
registry_declaration() {
  local line word m words=() modules=()
  decl_modules="" decl_plus=() decl_audit="" decl_error=""
  line="$(sed -n 's/^# registre: *//p' "tests/unit/$1.sh")"
  [[ -n "$line" ]] || { decl_error="déclaration absente"; return; }
  [[ "$line" != *$'\n'* ]] || { decl_error="plusieurs déclarations"; return; }
  read -ra words <<<"$line"
  for word in "${words[@]}"; do
    case "$word" in
      modules=?*) decl_modules="${word#*=}" ;;
      plus=tag:?*) decl_plus+=("${word#*=}") ;;
      plus=?*)
        [[ -f "${word#*=}" ]] || { decl_error="fichier absent '${word#*=}'"; return; }
        decl_plus+=("${word#*=}") ;;
      audit=toujours|audit=live) decl_audit="${word#*=}" ;;
      *) decl_error="élément inconnu '$word'"; return ;;
    esac
  done
  [[ -n "$decl_modules" ]] || { decl_error="aucun module"; return; }
  IFS=, read -ra modules <<<"$decl_modules"
  for m in "${modules[@]}"; do
    [[ "$m" =~ ^[a-z-]+$ ]] && grep -qE "^(module|reste) $m " "$registry" || { decl_error="module inconnu '$m'"; return; }
  done
}

# Contenu d'un module sur le disque (chemin, droits et empreinte de chaque fichier), lu dans
# l'index temporaire que registry_snapshot vient de remplir.
registry_module() {
  local kind name path rest="" specs=()
  grep -q "^reste $1 " "$registry" && rest=1
  while read -r kind name path; do
    case "$kind" in module|reste) ;; *) continue ;; esac
    if [[ "$name" == "$1" ]]; then specs+=(":(glob)$path")
    elif [[ "$kind" == module && -n "$rest" ]]; then specs+=(":(exclude,glob)$path"); fi
  done < "$registry"
  GIT_INDEX_FILE="$logs/.registry-index" git ls-files -s -- "${specs[@]}"
}

# Part propre au test dont la déclaration vient d'être lue : script, modules, « plus ».
registry_own() {
  local m v modules=()
  git hash-object --no-filters -- "tests/unit/$1.sh" || return 1
  IFS=, read -ra modules <<<"$decl_modules"
  for m in "${modules[@]}"; do registry_module "$m" || return 1; done
  for v in "${decl_plus[@]+"${decl_plus[@]}"}"; do
    if [[ "$v" == tag:* ]]; then
      git for-each-ref --sort=-version:refname --count=1 --format='%(refname) %(objectname)' "refs/tags/${v#tag:}" || return 1
    else
      git hash-object --no-filters -- "$v" || return 1
    fi
  done
}

# Empreinte du moment de chaque test du registre, dans $logs/.registry-<avant|apres>. Une
# ligne absente veut dire « empreinte inconnue » : ni signal ni mémorisation pour ce test.
# Variables lues : AIC_STARTER_*, PERF_* et UV_*, plus les réglages de Go. Les autres ne le
# sont pas : un réglage inhabituel (STARTER_YQ) peut rendre un test rouge sans que l'empreinte
# change. Limite acceptée tant qu'aucun test n'est sauté (fiche, § Lot 3).
# Ces valeurs peuvent porter un secret : elles ne passent que par des commandes internes de
# bash et des tubes ; seule l'empreinte est écrite. D'où aussi `set +x`, dans ce processus à part.
registry_snapshot() {
  { set +x; } 2>/dev/null
  local out="$logs/.registry-$1" index="$logs/.registry-index" ignored common own n v kind name cmd text paths=() args=()
  : > "$out"
  # Les tests recopient template/ en entier, fichiers ignorés par Git compris.
  ignored="$(git ls-files --others --ignored --exclude-standard -- template)" && [[ -z "$ignored" ]] || return 0
  common="docker=non"
  docker info >/dev/null 2>&1 && common="docker=oui"
  for v in "${!AIC_STARTER_@}" "${!PERF_@}" "${!UV_@}"; do common+=$'\n'"$v=${!v}"; done
  while read -r kind name cmd; do
    case "$kind" in module|reste) paths+=(":(glob)$cmd") ;; esac
    [[ "$kind" == outil ]] || continue
    text=absent
    if command -v "$name" >/dev/null 2>&1; then
      read -ra args <<<"$cmd"
      # Sortie d'erreur lue seulement si l'autre est vide (xmllint) : flutter y écrit un message
      # d'attente quand une autre commande flutter tourne.
      text="$("${args[@]}" 2>/dev/null </dev/null)" || return 0
      [[ -n "$text" ]] || text="$("${args[@]}" 2>&1 </dev/null)" || return 0
      [[ -n "$text" ]] || return 0
      # Réglages de Go changés sur le poste (GOFLAGS, GOTOOLCHAIN…), par l'environnement ou `go env -w`.
      [[ "$name" != go ]] || text+=$'\n'"$(go env -changed 2>/dev/null </dev/null)" || return 0
    fi
    common+=$'\n'"$name=$text"
  done < "$registry"
  common+=$'\n'"$(git hash-object --no-filters -- tests/run-unit-tests.sh "$registry")" || return 0
  # Index temporaire vide, rempli avec les fichiers du disque, suivis ou non : celui du dépôt
  # n'est pas touché, et aucun contenu n'est cru sur la foi d'un horodatage.
  rm -f "$index"
  git ls-files -z --cached --others -- "${paths[@]}" \
    | GIT_INDEX_FILE="$index" git -c core.autocrlf=false update-index -z --add --remove --stdin || return 0
  for n in "${registry_tests[@]}"; do
    registry_declaration "$n"
    [[ -z "$decl_error" ]] || continue
    own="$(registry_own "$n")" || continue
    echo "$n $(printf '%s\n%s\n' "$common" "$own" | git hash-object --stdin)" >> "$out"
  done
}

# Relevé d'une empreinte sans jamais retenir la suite : il lance des outils du poste (Docker
# se fige parfois), donc il tourne à part, dans son groupe de processus. Au-delà de 60 s, ou
# de la limite d'un test si elle est plus courte, il est arrêté avec tout ce qu'il a lancé et
# l'empreinte reste inconnue. Une interruption l'arrête comme un test.
registry_take() {
  local i=0 max=60
  [[ "$max_seconds" -ge "$max" ]] || max="$max_seconds"
  registry_snapshot "$1" </dev/null &
  child_pid=$!
  while kill -0 "$child_pid" 2>/dev/null && [[ $i -lt $((max * 5)) ]]; do sleep 0.2; i=$((i + 1)); done
  if kill -0 "$child_pid" 2>/dev/null; then
    kill -KILL -- "-$child_pid" 2>/dev/null
    : > "$logs/.registry-$1"
  fi
  wait "$child_pid" 2>/dev/null || true
  child_pid=""
}

# Signaux du relevé, puis mémorisation des tests verts.
registry_report() {
  local n fp after rc last_fp last_epoch last_date known
  for n in "${registry_tests[@]+"${registry_tests[@]}"}"; do
    registry_declaration "$n"
    if [[ -n "$decl_error" ]]; then echo "REGISTRY_INVALID $n : $decl_error"; continue; fi
    fp="$(sed -n "s/^$n //p" "$logs/.registry-avant")"
    after="$(sed -n "s/^$n //p" "$logs/.registry-apres")"
    # Empreinte inconnue, ou contenu modifié pendant la suite.
    [[ -n "$fp" && "$fp" == "$after" ]] || continue
    last_fp="" last_epoch="" last_date="" known=0
    { read -r last_fp last_epoch last_date < "$registry_store/$n"; } 2>/dev/null
    [[ "$last_fp" == "$fp" && "$last_epoch" =~ ^[1-9][0-9]*$ ]] && known=1
    # Les listes publiques de failles changent sans que l'empreinte le voie.
    if [[ "$known" == 1 ]] && [[ "$decl_audit" == toujours || ( "$decl_audit" == live && "${AIC_STARTER_LIVE:-0}" == 1 ) ]]; then
      [[ $((start - last_epoch)) -le $((audit_max_hours * 3600)) ]] || known=0
    fi
    rc=""
    [[ -f "$logs/$n.rc" ]] && read -r rc _ < "$logs/$n.rc"
    if [[ "$rc" != 0 ]]; then
      [[ "$known" == 0 ]] || echo "WOULD_MISS $n modules=$decl_modules last_green=$last_date"
      continue
    fi
    # Test sauté en entier : il n'a rien vérifié.
    grep -q "^⏭️  $n SKIP " "$logs/$n.log" && continue
    [[ "$known" == 0 ]] || echo "WOULD_SKIP $n modules=$decl_modules last_green=$last_date skipped_parts=$(grep -c '^ *⏭️' "$logs/$n.log")"
    # Daté du début de la suite : un audit n'est jamais cru plus récent qu'il ne l'est.
    { echo "$fp $start $start_date" > "$registry_store/.$n.$$" && mv -f "$registry_store/.$n.$$" "$registry_store/$n"; } 2>/dev/null
  done
}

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
[[ ${#registry_tests[@]} -eq 0 ]] || registry_take avant
read -r start start_date <<<"$(date -u '+%s %Y-%m-%dT%H:%M:%SZ')"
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
[[ ${#registry_tests[@]} -eq 0 ]] || registry_take apres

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
registry_report

status=ok
[[ "$failed" -eq 0 ]] || status=fail
echo "UNIT_TESTS: $status total=$total passed=$passed failed=$failed jobs=$jobs duration=${duration}s logs=$logs"
[[ "$failed" -eq 0 ]]
