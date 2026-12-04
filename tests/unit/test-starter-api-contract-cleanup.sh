#!/bin/bash
# test-starter-api-contract-cleanup.sh — core/starter-api-contract.
#
# Rejoue les scénarios du nettoyage Docker de tests/unit/test-starter-api-contract.sh
# sans moteur Docker : `docker` et `go` sont remplacés par des scripts témoins.
# Le Docker témoin garde l'état des conteneurs, du projet Compose, des réseaux,
# des volumes et des images, et journalise chaque appel. À son premier appel,
# le Go témoin crée les ressources qu'un passage aurait laissées, sous les noms
# que donnent les Makefile du projet rendu (préfixe des volumes Node, images du
# back, cache de modules Go de la suite), lus avec make dans l'environnement du
# test : un nom calculé autrement par le nettoyage laisse la ressource, et le
# test échoue. S'y ajoutent des ressources étrangères, qui doivent rester.
#
# Deux entrées dans le nettoyage :
#   - passage en échec : le test du contrat tourne jusqu'au rendu copier, puis le
#     Go témoin échoue à la première construction (code 1) ;
#   - passage réussi : les lignes du test du contrat qui précèdent la première
#     construction (conditions de départ, noms, nettoyage, pièges, rendu) sont
#     reprises telles quelles, puis le passage sort avec le code 0 ; un
#     nettoyage incomplet ou invérifiable doit alors le rendre rouge.
# Scénarios :
#   heritage    variables de l'appelant imposées : aucune n'atteint Docker ni les
#               commandes ; ressources du passage supprimées, étrangères conservées
#               (dossier voisin `<passage>;archive`, `<passage>-copie`, dossier
#               homonyme ailleurs, chemin contenant `|`, projet Compose, réseau,
#               volumes et images d'un autre projet, cache Go partagé par défaut) ;
#   succes      passage réussi, nettoyage complet : code 0 ;
#   rmfail      conteneur du passage impossible à supprimer : signalé, code 1 ;
#   volfail     volume du passage impossible à supprimer : signalé, code 1 ;
#   inspectfail inspection en échec d'un conteneur présent : « vérification impossible » ;
#   vanish      conteneur disparu entre la liste et l'inspection : ignoré ;
#   deadexit    Docker qui ne répond plus à la sortie : « vérification impossible » ;
#   nodocker    commande docker disparue pendant le passage : « vérification impossible » ;
#   term        TERM pendant le passage : sortie 143, nettoyage complet ;
#   termclean   TERM puis HUP pendant le nettoyage : nettoyage et contrôle complets
#               (INT n'est pas essayé : un processus lancé en arrière-plan par un
#               shell sans contrôle des tâches l'ignore dès son démarrage).
# Les scénarios d'échec du nettoyage tournent sur les deux entrées.
#
# Limite : les ressources sont créées par le Go témoin, pas par les commandes
# du projet (make check, volet conteneur) ; ce test prouve ce que le nettoyage
# retrouve et supprime, pas ce que ces commandes créent.
#
# Prérequis : copier, make, jq, yq v4 (mikefarah). AIC_STARTER_REQUIRE_TOOLS=1
# (CI) : un prérequis absent fait échouer le test au lieu de le sauter.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
target="$repo_root/tests/unit/test-starter-api-contract.sh"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
for bin in copier make jq yq; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "⏭️  test-starter-api-contract-cleanup SKIP ($bin absent)"; exit 0
  fi
done
if ! yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.'; then
  [[ "$require" == 1 ]] && fail "prérequis absent : yq v4 de mikefarah (AIC_STARTER_REQUIRE_TOOLS=1)"
  echo "⏭️  test-starter-api-contract-cleanup SKIP (yq v4 de mikefarah absent)"; exit 0
fi

work="$(mktemp -d "${TMPDIR:-/tmp}/aic-api-cleanup.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/dbin"

# Docker témoin. Conteneurs (fichier ctrs) : « id image montage étiquettes réseau
# volume », séparés par des tabulations, une ligne par conteneur ; autres
# ressources (fichier res) : « genre nom projet-Compose ».
cat >"$work/dbin/docker" <<'EOF'
#!/bin/bash
d="$SIM_DIR"; printf 'docker %s\n' "$*" >>"$d/docker.log"; touch "$d/removed" "$d/ctrs" "$d/res"
[[ "$SIM_MODE" == deadexit && -f "$d/dead" ]] && exit 1
alive() { awk -F'\t' 'FILENAME == ARGV[1] { gone[$0] = 1; next } !($1 in gone)' "$d/removed" "$d/ctrs"; }
ids() { alive | cut -f1 | awk '!seen[$0]++'; }
res() { awk -F'\t' -v k="$1" -v p="${2-}" '$1 == k && (p == "" || $3 == p) { print $2 }' "$d/res"; }
res_rm() { # <genre> <nom> : code 1 si absente ou occupée
  awk -F'\t' -v k="$1" -v n="$2" '$1 == k && $2 == n { f = 1 } END { exit !f }' "$d/res" || return 1
  [[ "$1" == network && -n "$(alive | awk -F'\t' -v n="$2" '$5 == n')" ]] && return 1
  [[ "$1" == volume && -n "$(alive | awk -F'\t' -v n="$2" '$6 == n')" ]] && return 1
  [[ "$SIM_MODE" == volfail && "$1" == volume && "$2" == *-npm-cache ]] && return 1
  awk -F'\t' -v k="$1" -v n="$2" '!($1 == k && $2 == n)' "$d/res" >"$d/res.new" && mv "$d/res.new" "$d/res"
}
filter() { # <clé=valeur>
  local k="${1%%=*}" v="${1#*=}"
  case "$k" in
    id) ids | grep -Fx "$v" ;;
    label) alive | awk -F'\t' -v l="$v" '{ n = split($4, a, ","); for (i = 1; i <= n; i++) if (a[i] == l) print $1 }' ;;
    network) alive | awk -F'\t' -v n="$v" '$5 == n { print $1 }' ;;
    volume) alive | awk -F'\t' -v n="$v" '$6 == n { print $1 }' ;;
  esac | awk '!seen[$0]++'
}
args="$*"
case "$1" in
  info) [[ "$args" == *"{{.ID}}"* ]] && echo moteur-sim; exit 0 ;;
  context) echo sim-ctx; exit 0 ;;
  buildx) exit 0 ;;
  ps)
    if [[ "$args" == *"--filter "* ]]; then filter "${args##*--filter }"; exit 0; fi
    ids; [[ "$SIM_MODE" == vanish ]] && echo v-gone; exit 0 ;;
  inspect)
    shift; rc=0; sel=()
    for id in "$@"; do
      if [[ "$SIM_MODE" == inspectfail && "$id" == r-mount ]] || ! ids | grep -Fxq "$id"; then rc=1; else sel+=("$id"); fi
    done
    alive | jq -R -s --args '[split("\n")[] | select(. != "") | split("\t")
      | select(.[0] | IN($ARGS.positional[]))
      | {Id: .[0], Config: {Image: .[1]},
         Mounts: ([.[2] | select(. != "") | {Type: "bind", Source: .}]
                + [.[5] | select(. != "") | {Type: "volume", Name: ., Source: ("/var/lib/docker/volumes/" + . + "/_data")}])}]' "${sel[@]}"
    exit "$rc" ;;
  rm)
    shift; [[ "$1" == -f ]] && shift
    [[ "$SIM_MODE" == termclean && ! -f "$d/signaled" ]] && { touch "$d/signaled"; kill -TERM "$(cat "$d/pid")"; kill -HUP "$(cat "$d/pid")"; }
    rc=0
    for id in "$@"; do
      if [[ "$SIM_MODE" == rmfail && "$id" == r-img ]]; then rc=1; else echo "$id" >>"$d/removed"; fi
    done
    exit "$rc" ;;
  compose)
    [[ " $args " == *" down "* ]] || exit 0
    p="${args#compose -p }"; p="${p%% *}"
    filter "label=com.docker.compose.project=$p" >>"$d/removed"
    for v in $(res volume "$p"); do res_rm volume "$v"; done
    for n in $(res network "$p"); do res_rm network "$n"; done
    exit 0 ;;
  network)
    case "$2" in
      ls) res network ;;
      rm) res_rm network "$3" || exit 1 ;;
    esac; exit 0 ;;
  volume)
    case "$2" in
      ls) if [[ "$args" == *"--filter label=com.docker.compose.project="* ]]; then res volume "${args##*project=}"; else res volume; fi ;;
      rm) res_rm volume "$3" || exit 1 ;;
    esac; exit 0 ;;
  images) res image; exit 0 ;;
  image)
    [[ "$2" == rm ]] || exit 0
    shift 2; [[ "$1" == -f ]] && shift
    for i in "$@"; do [[ "$i" == *:* ]] || i="$i:latest"; res_rm image "$i"; done
    exit 0 ;;
esac
exit 0
EOF

# Go témoin : au premier appel, crée les ressources d'un passage sous les noms
# des Makefile rendus (lus par make, dans l'environnement reçu du test) et des
# ressources étrangères ; note l'environnement reçu ; puis échoue.
cat >"$work/bin/go" <<'EOF'
#!/bin/bash
d="$SIM_DIR"
{ echo "go $*"; env | grep -E '^(COMPOSE_PROJECT_NAME|IMAGE|TOOLCHAIN|CONFORMANCE_GO_MOD_VOLUME|STARTER_YQ|BUILDX_BUILDER|DOCKER_BUILDKIT|MAKE|MAKE_COMMAND|MAKEFLAGS|MFLAGS|GNUMAKEFLAGS|MAKEOVERRIDES|MAKEFILES|DOCKER_FLAGS|API_IMAGE|API_IMAGE_NETWORK)=' | sed 's/^/env /'; } >>"$d/go.log"
if [[ ! -f "$d/seeded" ]]; then
  touch "$d/seeded"
  proj="$PWD/../.."   # appelé depuis infra/conformance du projet rendu
  mkvar() { make -s -C "$1" -f Makefile -f "$SIM_PRINT_MK" "print-$2" 2>/dev/null; }
  web="$(mkvar "$proj/apps/web" PROJECT)"; cli="$(mkvar "$proj/packages/api-client" PROJECT)"
  img="$(mkvar "$proj/apps/api" IMAGE)"; tc="$(mkvar "$proj/apps/api" TOOLCHAIN)"
  gomod="$(mkvar "$proj/infra/conformance" CONFORMANCE_GO_MOD_VOLUME)"; cp="${COMPOSE_PROJECT_NAME:-}"
  for v in web cli img tc gomod cp; do [[ -n "${!v}" ]] || { echo "nom introuvable : $v" >>"$d/seed-error"; exit 3; }; done
  run="$(cd "$proj/.." && pwd)"; phys="$(cd "$run" && pwd -P)"; tag="${run##*/}"
  t=$'\t'
  # « id image montage étiquettes réseau volume »
  printf '%s\n' \
    "f-autre${t}golang:1.27${t}/srv/autre/projet${t}${t}${t}" \
    "f-pv${t}node:22${t}$run;archive/proj${t}${t}${t}" \
    "f-homo${t}node:22${t}/srv/archive/$tag/proj${t}${t}${t}" \
    "f-copie${t}node:22${t}$run-copie/proj${t}${t}${t}" \
    "f-pipe${t}node:22${t}$run|x/proj${t}${t}${t}" \
    "f-herite${t}autre/api:local${t}${t}${t}${t}" \
    "f-compose${t}postgres:18${t}${t}com.docker.compose.project=autre-projet${t}autre-projet_default${t}autre-projet_postgres-data" \
    "f-gomod${t}golang:1.27${t}${t}${t}${t}conformance-go-mod" \
    "r-mount${t}node:22${t}$run/proj${t}${t}${t}" \
    "r-phys${t}node:22${t}${phys%/*}//$tag/proj/${t}${t}${t}" \
    "r-img${t}$img${t}${t}${t}${t}" \
    "r-tc${t}$tc:latest${t}${t}${t}${t}" \
    "r-pg${t}postgres:18${t}${t}com.docker.compose.project=$cp,com.docker.compose.service=postgres${t}${cp}_default${t}${cp}_postgres-data" \
    "r-net${t}golang:1.27${t}${t}${t}${cp}_default${t}" \
    "r-yq${t}mikefarah/yq:4${t}${t}aic.test-run=$cp${t}${t}" \
    "r-web${t}node:22${t}${t}${t}${t}$web-web-node-modules" \
    "r-cli${t}node:22${t}${t}${t}${t}$cli-api-client-node-modules" \
    "r-gomod${t}golang:1.27${t}${t}${t}${t}$gomod" \
    >>"$d/ctrs"
  printf '%s\n' \
    "network${t}autre-projet_default${t}autre-projet" "volume${t}autre-projet_postgres-data${t}autre-projet" \
    "volume${t}conformance-go-mod${t}" "volume${t}autre-vol${t}" "image${t}autre/api:local${t}" "image${t}golang:1.27${t}" \
    >"$d/res.foreign"
  cat "$d/res.foreign" >>"$d/res"
  printf '%s\n' \
    "network${t}${cp}_default${t}$cp" "volume${t}${cp}_postgres-data${t}$cp" \
    "volume${t}$web-web-node-modules${t}" "volume${t}$cli-api-client-node-modules${t}" \
    "volume${t}$web-npm-cache${t}" "volume${t}$cli-npm-cache${t}" "volume${t}$gomod${t}" \
    "image${t}$img${t}" "image${t}$tc:latest${t}" | awk '!seen[$0]++' >>"$d/res"
fi
case "$SIM_MODE" in
  deadexit) touch "$d/dead" ;;
  nodocker) rm -f "$SIM_DOCKER" ;;
  term) touch "$d/go-started"; sleep 3 ;;
esac
echo "go témoin en échec" >&2; exit 1
EOF
chmod +x "$work/dbin/docker" "$work/bin/go"
printf 'print-%%: ; @printf %%s\\\\n "$($*)"\n' >"$work/print.mk"
printf 'override COMPOSE_PROJECT_NAME := autre-projet\n' >"$work/evil.mk"

# Entrée « passage réussi » : les lignes du test du contrat de
# `unset DATABASE_URL` jusqu'à la première construction (exclue), puis le Go
# témoin (création des ressources) et une sortie en code 0.
first="$(grep -n '^unset DATABASE_URL$' "$target" | cut -d: -f1)"
last="$(grep -n '^echo "═══ Construction' "$target" | cut -d: -f1)"
[[ -n "$first" && -n "$last" && "$first" -lt "$last" ]] || fail "repères du test du contrat introuvables (unset DATABASE_URL, Construction)"
{
  printf '#!/bin/bash\nset -euo pipefail\nrepo_root=%q\n' "$repo_root"
  # shellcheck disable=SC2016 # code du passage, développé à son exécution
  printf 'fail() { echo "✗ $1" >&2; exit 1; }\nok() { echo "  ✓ $1"; }\nstrict=0\n'
  sed -n "${first},$((last - 1))p" "$target"
  # shellcheck disable=SC2016 # idem
  printf '( cd "$conf_dir" && go build ) >/dev/null 2>&1 || true\nexit 0\n'
} >"$work/success-run.sh"
grep -q '^cleanup() {' "$work/success-run.sh" && grep -q '^trap cleanup EXIT' "$work/success-run.sh" \
  || fail "le nettoyage du test du contrat n'est pas dans les lignes reprises"

# PATH des passages : le Docker témoin, le Go témoin, puis le PATH de
# l'appelant dont chaque dossier qui contient une commande `docker` est
# remplacé par une copie en liens symboliques sans elle. Le vrai moteur n'est
# ainsi jamais joignable, même une fois le Docker témoin supprimé (nodocker).
safe_path=""; i=0
IFS=: read -ra path_dirs <<<"$PATH"
for p in "${path_dirs[@]}"; do
  [[ -n "$p" && -d "$p" ]] || continue
  if [[ -e "$p/docker" ]]; then
    i=$((i + 1)); mkdir -p "$work/path$i"
    for f in "$p"/*; do [[ "${f##*/}" == docker* ]] || ln -s "$f" "$work/path$i/${f##*/}"; done
    p="$work/path$i"
  fi
  safe_path+="${safe_path:+:}$p"
done
[[ -z "$(PATH="$safe_path" command -v docker)" ]] || fail "une commande docker reste joignable hors du Docker témoin"

# sim <nom> <mode> <entrée : echec|succes> [VAR=valeur…] : sortie dans out, code dans rc.
sim() {
  local name="$1" mode="$2" entry="$3"; shift 3
  local script="$target"; [[ "$entry" == succes ]] && script="$work/success-run.sh"
  d="$work/$name"; mkdir -p "$d/real"; ln -s real "$d/lnk"
  if [[ "$mode" == nodocker ]]; then mkdir -p "$d/dbin"; cp "$work/dbin/docker" "$d/dbin/docker"; dbin="$d/dbin"; else dbin="$work/dbin"; fi
  env -u AIC_STARTER_LIVE -u AIC_STARTER_REQUIRE_TOOLS "$@" SIM_DIR="$d" SIM_MODE="$mode" SIM_DOCKER="$dbin/docker" \
    SIM_PRINT_MK="$work/print.mk" TMPDIR="$d/lnk" PATH="$dbin:$work/bin:$safe_path" bash "$script" >"$d/out" 2>&1 &
  echo $! >"$d/pid"
  if [[ "$mode" == term ]]; then
    for _ in $(seq 1 300); do [[ -f "$d/go-started" ]] && break; sleep 0.1; done
    [[ -f "$d/go-started" ]] || fail "$name : le Go témoin n'a jamais démarré"
    kill -TERM "$(cat "$d/pid")"
  fi
  rc=0; wait "$(cat "$d/pid")" || rc=$?
  out="$(cat "$d/out")"
  ! grep -q 'SKIP' <<<"$out" || { echo "$out"; fail "$name : le test du contrat a été sauté"; }
  [[ ! -f "$d/seed-error" ]] || fail "$name : $(cat "$d/seed-error") dans les Makefile rendus"
  [[ -f "$d/seeded" ]] || { echo "$out"; fail "$name : le test du contrat n'a pas atteint la construction Go"; }
  [[ -z "$(ls -A "$d/real")" ]] || fail "$name : dossier temporaire du passage resté ($(ls "$d/real"))"
}
run_set="r-cli r-gomod r-img r-mount r-net r-pg r-phys r-tc r-web r-yq"
removed() { sort -u "$d/removed" | grep -v '^$' | paste -sd ' ' -; }
# Valeurs imposées par l'appelant du scénario heritage (les identifiants des
# conteneurs témoins, tel f-autre, n'en font pas partie).
inherited='autre-projet|autre/api|autre-tc|autre-vol|autre-net|autre:/x|PROJECT=autre|evil'
clean() { # <nom> : nettoyage complet, rien signalé, seules les ressources étrangères restent
  ! grep -qE 'restées après le nettoyage|vérification impossible' <<<"$out" || { echo "$out"; fail "$1 : nettoyage signalé incomplet"; }
  [[ "$(removed)" == "$run_set" ]] || fail "$1 : conteneurs supprimés « $(removed) », attendus « $run_set »"
  [[ "$(sort "$d/res")" == "$(sort "$d/res.foreign")" ]] || fail "$1 : ressources restantes « $(sort "$d/res" | tr '\t' ' ' | paste -sd ';' -) », attendues : les seules étrangères « $(sort "$d/res.foreign" | tr '\t' ' ' | paste -sd ';' -) »"
}
reported() { # <nom> <code attendu> <motif> : nettoyage signalé, passage rouge
  [[ "$rc" -eq "$2" ]] && grep -q "$3" <<<"$out" || { echo "$out"; fail "$1 : « $3 » attendu avec le code $2 (code $rc)"; }
}

echo "═══ Nettoyage Docker du test du contrat (Docker et Go témoins) ═══"

sim heritage ok echec COMPOSE_PROJECT_NAME=autre-projet IMAGE=autre/api:local TOOLCHAIN=autre-tc \
  CONFORMANCE_GO_MOD_VOLUME=autre-vol STARTER_YQ=evil-yq MAKE="make PROJECT=autre" \
  MAKE_COMMAND="make PROJECT=autre" MAKEFLAGS=COMPOSE_PROJECT_NAME=autre-projet MFLAGS=-k \
  GNUMAKEFLAGS=COMPOSE_PROJECT_NAME=autre-projet MAKEOVERRIDES=COMPOSE_PROJECT_NAME=autre-projet \
  MAKEFILES="$work/evil.mk" DOCKER_FLAGS="-v autre:/x" API_IMAGE=autre/api:local \
  API_IMAGE_NETWORK=autre-net BUILDX_BUILDER=evil DOCKER_BUILDKIT=0
[[ "$rc" -eq 1 ]] || { echo "$out"; fail "heritage : code $rc, attendu 1 (échec du Go témoin)"; }
clean heritage
! grep -qE "$inherited" "$d/docker.log" || fail "heritage : une valeur héritée atteint Docker : $(grep -E "$inherited" "$d/docker.log" | head -1)"
! grep -qE '^env (MAKE|MAKE_COMMAND|MAKEFLAGS|MFLAGS|GNUMAKEFLAGS|MAKEOVERRIDES|MAKEFILES|DOCKER_FLAGS|API_IMAGE|API_IMAGE_NETWORK)=' "$d/go.log" \
  || fail "heritage : variable de l'appelant transmise : $(grep -E '^env (MAKE|DOCKER_FLAGS|API_)' "$d/go.log" | head -1)"
! grep -qE "$inherited" "$d/go.log" || fail "heritage : une valeur héritée atteint les commandes : $(grep -E "$inherited" "$d/go.log" | head -1)"
grep -qx 'env COMPOSE_PROJECT_NAME=aic-api-contract-[0-9]*' "$d/go.log" || fail "heritage : COMPOSE_PROJECT_NAME du passage non imposé"
grep -qx 'env BUILDX_BUILDER=sim-ctx' "$d/go.log" && grep -qx 'env DOCKER_BUILDKIT=1' "$d/go.log" \
  || fail "heritage : constructeur d'images non imposé"
ok "ressources du passage (noms des Makefile rendus) supprimées, étrangères conservées ; aucune valeur héritée n'atteint Docker ni les commandes"

sim succes ok succes
[[ "$rc" -eq 0 ]] || { echo "$out"; fail "succes : code $rc, attendu 0"; }
clean succes
ok "passage réussi, nettoyage complet : code 0"

for entry in echec succes; do
  sim "rmfail-$entry" rmfail "$entry"
  reported "rmfail-$entry" 1 'conteneur r-img lancé de'
  grep -q 'restées après le nettoyage' <<<"$out" || fail "rmfail-$entry : liste des restes absente"
  sim "volfail-$entry" volfail "$entry"
  reported "volfail-$entry" 1 'volume .*-npm-cache'
  sim "inspectfail-$entry" inspectfail "$entry"
  reported "inspectfail-$entry" 1 'vérification impossible : inspection des conteneurs du poste'
  sim "deadexit-$entry" deadexit "$entry"
  reported "deadexit-$entry" 1 'vérification impossible : Docker ne répond pas'
  sim "nodocker-$entry" nodocker "$entry"
  reported "nodocker-$entry" 1 'vérification impossible'
  ok "passage $entry : conteneur ou volume impossible à supprimer, inspection en échec, Docker muet ou disparu à la sortie : signalés, code 1"
done

sim vanish vanish echec
[[ "$rc" -eq 1 ]] || { echo "$out"; fail "vanish : code $rc, attendu 1 (échec du Go témoin)"; }
clean vanish
ok "conteneur disparu entre la liste et l'inspection : ignoré"

sim term term echec
[[ "$rc" -eq 143 ]] || { echo "$out"; fail "term : code $rc, attendu 143"; }
clean term
ok "TERM pendant le passage : sortie 143, nettoyage complet"

sim termclean termclean echec
[[ -f "$d/signaled" ]] || fail "termclean : aucun signal envoyé pendant le nettoyage"
[[ "$rc" -eq 1 ]] || { echo "$out"; fail "termclean : code $rc, attendu 1 (échec du Go témoin)"; }
clean termclean
tail -1 "$d/docker.log" | grep -q '^docker images' || fail "termclean : contrôle final absent après le signal"
ok "TERM puis HUP pendant le nettoyage : suppressions et contrôle final complets"

echo "✅ test-starter-api-contract-cleanup : 15 passages conformes"
