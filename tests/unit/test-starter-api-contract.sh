#!/bin/bash
# test-starter-api-contract.sh — core/starter-api-contract (lot 2 du cahier
# « socles techniques »).
#
# Prouve le contrat d'API de référence et la suite de conformité, exigence par
# exigence, sur un projet rendu par `copier copy` (starter_code=true) :
#   CTR-1  apps/api/openapi.yaml validé par le linter OpenAPI 3.1 de la suite
#          (schéma officiel + règles du contrat) ; témoins : chaque écart échoue ;
#   CTR-2  routes de référence et droits selon le profil (`full`, `core`) ;
#   CTR-3  pagination par curseur, tri stable, forme d'erreur unique, codes énumérés ;
#   CTR-4  la suite se lance contre une URL (`run`) ou lance elle-même le back
#          (`exec`) ; verte sur le serveur factice conforme, rouge sur chacune de
#          ses variantes défectueuses (un témoin par contrôle) ;
#   AUT-1 à AUT-4, AUT-6 à AUT-8, SEC-1, SEC-3, SEC-4, OBS-1, PRV-1 : cas de la suite,
#          chacun prouvé par son témoin ;
#   profils : factice sans notes vert en `core`, rouge en `full` ;
#   émetteur de jetons : tests unitaires Go de chaque type de jeton ;
#   fournisseur d'identité de développement : royaume vérifié hors ligne, puis
#          démarré en conteneur sur le rendu neuf avec AIC_STARTER_LIVE=1 ;
#   make check du projet rendu : le contrat est linté, le client suit le contrat.
#
# Prérequis : copier, go, make, jq, yq v4 (mikefarah), Docker avec buildx.
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) ou AIC_STARTER_LIVE=1 : un prérequis absent
# fait échouer le test au lieu de le sauter.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
# Un prérequis absent fait échouer le test au lieu de le sauter dès qu'un
# passage complet est exigé : CI (AIC_STARTER_REQUIRE_TOOLS=1) ou volet
# conteneur demandé (AIC_STARTER_LIVE=1). Vaut pour tous les prérequis,
# outils ci-dessous comme conditions Docker plus bas.
strict=0; [[ "$require" == 1 || "${AIC_STARTER_LIVE:-0}" == 1 ]] && strict=1
for bin in copier go make jq yq; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$strict" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1 ou AIC_STARTER_LIVE=1)"
    echo "⏭️  test-starter-api-contract SKIP ($bin absent)"; exit 0
  fi
done
# Le test et les Makefile du rendu (front, back) lisent le YAML avec yq v4 de
# mikefarah ; sans lui, ces Makefile le liraient dans un conteneur `docker run`
# sans nom, ni étiquette, ni dossier du passage, que le nettoyage ne retrouverait pas.
if ! yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.'; then
  [[ "$strict" == 1 ]] && fail "prérequis absent : yq v4 de mikefarah (AIC_STARTER_REQUIRE_TOOLS=1 ou AIC_STARTER_LIVE=1)"
  echo "⏭️  test-starter-api-contract SKIP (yq v4 de mikefarah absent)"; exit 0
fi

# Le serveur factice prend DATABASE_URL pour sa base : seule la suite la fixe
# (passage « base injoignable »), jamais l'environnement de l'appelant.
unset DATABASE_URL
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-api-contract.XXXXXX")"
# Ressources Docker du passage, rangées à la sortie quel que soit le chemin
# suivi, échec ou interruption compris. Le volet conteneur démarre l'IdP et
# construit la suite dans l'image Go (cache de modules en volume) ; `make check`
# démarre PostgreSQL (projet Compose), construit l'image du back (et l'image
# d'outillage avec GO_IN_DOCKER=1 ou sans Go local utilisable par le back, dont
# les conteneurs rejoignent le réseau du projet) et, sans Node local pris en
# charge, lance le front et le client dans l'image Node avec des volumes nommés
# hors Compose. Sans yq local compatible, le profil de conformité est lu par un
# conteneur du lecteur YAML.
#
# Chaque nom est propre au passage et imposé avant toute commande Docker : le
# gabarit donne priorité à COMPOSE_PROJECT_NAME, IMAGE, TOOLCHAIN,
# CONFORMANCE_GO_MOD_VOLUME et STARTER_YQ ; MAKE et MAKE_COMMAND (commande des
# appels récursifs, qui peut porter ses propres variables, `PROJECT=autre`),
# MAKEFLAGS, MFLAGS, GNUMAKEFLAGS et MAKEOVERRIDES peuvent surcharger n'importe
# quelle variable des Makefile, et
# MAKEFILES leur faire lire un Makefile de l'appelant (`override` compris) ;
# DOCKER_FLAGS ajoute ses options aux conteneurs Node ; API_IMAGE et
# API_IMAGE_NETWORK font lancer par les tests Go une image et un réseau de
# l'appelant ; BUILDX_BUILDER (constructeur `docker-container` : conteneur et
# volume `buildx_buildkit_*`) et DOCKER_BUILDKIT=0 (ancien constructeur, qui
# garde son conteneur intermédiaire après un échec) font créer par
# `docker build` des ressources hors du passage. Une valeur héritée ferait viser
# par le nettoyage les ressources d'un autre projet, ou en créerait qu'il ne suit pas.
unset MAKE MAKE_COMMAND MAKEFLAGS MFLAGS GNUMAKEFLAGS MAKEOVERRIDES MAKEFILES DOCKER_FLAGS API_IMAGE API_IMAGE_NETWORK \
  BUILDX_BUILDER DOCKER_BUILDKIT COMPOSE_PROJECT_NAME IMAGE TOOLCHAIN CONFORMANCE_GO_MOD_VOLUME STARTER_YQ
run_id="aic-api-contract-$(printf '%s' "$tmp" | cksum | cut -d' ' -f1)"
run_net="${run_id}_default"
# Étiquette des conteneurs du lecteur YAML lancés par Docker (`docker run --rm`,
# sans nom ni réseau du passage) : seule trace qui les rattache à ce passage.
run_label="aic.test-run=$run_id"
export COMPOSE_PROJECT_NAME="$run_id" IMAGE="$run_id-api:local" TOOLCHAIN="$run_id-api-toolchain" \
  CONFORMANCE_GO_MOD_VOLUME="$run_id-go-mod"
skip_or_fail() { # <prérequis absent> : saute le test, ou l'échoue si un passage complet est exigé
  rm -rf "$tmp"
  [[ "$strict" == 1 ]] && fail "prérequis absent : $1 (AIC_STARTER_REQUIRE_TOOLS=1 ou AIC_STARTER_LIVE=1)"
  echo "⏭️  test-starter-api-contract SKIP ($1)"; exit 0
}
# Docker, vérifié une fois avant toute commande qui crée une ressource :
# `make check` démarre PostgreSQL et construit l'image du back, et le nettoyage
# ne prouve rien sans réponse du moteur. Un Docker qui ne répond qu'ensuite
# trouverait le constructeur et le lecteur YAML non imposés.
{ command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; } || skip_or_fail "Docker absent ou injoignable"
# Constructeur d'images : BuildKit, par le constructeur intégré du contexte
# Docker courant (pilote `docker`, qui ne crée ni conteneur ni volume), même si
# l'appelant a choisi un autre constructeur par défaut (`docker buildx use`).
# Sans buildx, seul l'ancien constructeur reste : le test ne peut alors rien
# garantir et ne tourne pas.
{ docker buildx version >/dev/null 2>&1 && builder="$(docker context show 2>/dev/null)" && [[ -n "$builder" ]]; } \
  || skip_or_fail "docker buildx"
export BUILDX_BUILDER="$builder" DOCKER_BUILDKIT=1
# L'outillage en conteneur du back (GO_IN_DOCKER=1, ou sans Go local
# utilisable) monte /var/run/docker.sock et construit l'image par ce socket :
# il doit mener au moteur sélectionné (DOCKER_HOST, DOCKER_CONTEXT ou contexte
# courant), le seul que le nettoyage interroge. Le test compare l'identifiant
# des deux moteurs vus de ce poste ; s'ils diffèrent, ou si le socket par défaut
# ne répond pas, il ne tourne pas.
engine="$(docker info -f '{{.ID}}' 2>/dev/null)" || engine=""
sock_engine="$(env -u DOCKER_CONTEXT DOCKER_HOST=unix:///var/run/docker.sock docker info -f '{{.ID}}' 2>/dev/null)" || sock_engine=""
[[ -n "$engine" && "$engine" == "$sock_engine" ]] \
  || skip_or_fail "moteur Docker sélectionné différent de celui de /var/run/docker.sock"
# Lecteur YAML du profil de conformité (template/starter.mk) : le même choix que
# STARTER_YQ=auto (yq local s'il est compatible, sinon l'image figée, Docker
# répondant), mais le conteneur porte l'étiquette du passage.
if yq --yaml-fix-merge-anchor-to-spec=true -n 1 >/dev/null 2>&1; then
  export STARTER_YQ=yq
else
  yq_image="$(sed -n 's/^STARTER_YQ_IMAGE *:= *//p' "$repo_root/template/starter.mk")"
  [[ -n "$yq_image" ]] || { rm -rf "$tmp"; fail "image du lecteur YAML introuvable dans template/starter.mk"; }
  export STARTER_YQ="docker run --rm -i --label $run_label $yq_image"
fi
compose_project_dir=""
# Préfixe des volumes Node : même calcul que PROJECT dans les Makefile du front
# et du client, sur le chemin physique que voit make.
node_volume_prefix() {
  local d; d="$(cd "$1" && pwd -P)"
  printf '%s-%s' "$(basename "$d" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')" "$(printf '%s' "$d" | cksum | cut -d' ' -f1)"
}
# Volumes nommés hors Compose de ce passage.
run_volumes() {
  printf '%s\n' "$CONFORMANCE_GO_MOD_VOLUME"
  [[ -z "$1" ]] || printf '%s\n' "$1-web-node-modules" "$1-api-client-node-modules" "$1-npm-cache"
}
# Conteneurs de ce passage repérés par leur propre inspection, « <id> <raison> » :
# nom d'image à la création (`Config.Image`) égal à l'un des deux noms du
# passage, ou montage d'un chemin du dossier temporaire du passage (front,
# client, générateur, outillage, suite de conformité). Tous les conteneurs du
# poste sont inspectés : le filtre `ancestor` reconnaît une image par son
# contenu (un autre projet peut la lancer sous un autre nom) et ne trouve plus
# rien une fois l'image supprimée, ce qui rendrait invisible un conteneur resté.
# Code non nul si Docker ne répond pas, ou si l'inspection d'un conteneur
# échoue alors qu'il existe encore (ou que son existence ne peut être vérifiée) :
# seule une disparition confirmée entre la liste et l'inspection est ignorée.
# Le montage doit être le dossier du passage ou un chemin sous lui, chemin
# complet comparé et non son seul nom (un autre projet peut monter un dossier
# homonyme ailleurs) : sous ses deux écritures, telle que donnée (TMPDIR) et
# physique (`pwd -P`, celle de make : /private/var/… sur macOS), barres
# obliques répétées ramenées à une seule des deux côtés. L'inspection est lue
# en JSON par jq, chaque chemin monté entier : aucun découpage sur un
# caractère, car un nom de dossier peut contenir n'importe lequel (un dossier
# voisin `<dossier du passage>;archive` aurait été pris pour le dossier du
# passage : constat bloquant de la neuvième revue adverse).
run_dirs=("$(printf '%s' "$tmp" | sed 's#//*#/#g; s#/$##')" "$(cd "$tmp" && pwd -P)")
# shellcheck disable=SC2016 # programme jq, variables jq et non shell
run_containers_jq='
  def norm: gsub("/+"; "/") | sub("/$"; "");
  ($ARGS.positional | map(norm | select(. != ""))) as $dirs
  | .[]
  | (.Config.Image // "") as $img
  | if $img == $image or $img == $toolchain or $img == ($toolchain + ":latest") then
      "\(.Id) lancé de \($img)"
    elif any((.Mounts // [])[]; (.Source // "" | norm) as $m
           | any($dirs[]; . as $d | $m == $d or ($m | startswith($d + "/")))) then
      "\(.Id) monte le dossier du passage"
    else empty end'
run_containers() {
  local all info line id still
  all="$(docker ps -aq --no-trunc)" || return 1
  [[ -n "$all" ]] || return 0
  # shellcheck disable=SC2086 # une liste d'identifiants, découpée exprès
  if ! info="$(docker inspect $all 2>/dev/null)"; then
    info=""
    for id in $all; do
      if line="$(docker inspect "$id" 2>/dev/null)"; then info+="$line"$'\n'
      else
        still="$(docker ps -aq --no-trunc --filter "id=$id")" || return 1
        [[ -z "$still" ]] || return 1
      fi
    done
  fi
  [[ -n "$info" ]] || return 0
  jq -r --arg image "$IMAGE" --arg toolchain "$TOOLCHAIN" "$run_containers_jq" \
    --args "${run_dirs[@]}" <<<"$info" || return 1
}
# Ressources de ce passage encore présentes, une par ligne. Une interrogation
# de Docker qui échoue donne une ligne « vérification impossible » : jamais
# confondue avec l'absence de ressource.
run_leftovers() {
  local label out v
  dq() { label="$1"; shift
    if out="$(docker "$@" 2>/dev/null)"; then [[ -z "$out" ]] || printf '%s\n' "$out" | sed "s/^/$label /"
    else echo "vérification impossible : docker $*"; fi; }
  dq "conteneur Compose" ps -aq --filter "label=com.docker.compose.project=$run_id"
  dq "conteneur sur le réseau $run_net :" ps -aq --filter "network=$run_net"
  dq "conteneur du lecteur YAML" ps -aq --filter "label=$run_label"
  if out="$(run_containers)"; then [[ -z "$out" ]] || printf '%s\n' "$out" | sed 's/^/conteneur /'
  else echo "vérification impossible : inspection des conteneurs du poste"; fi
  if out="$(docker network ls --format '{{.Name}}' 2>/dev/null)"; then grep -Fx "$run_net" <<<"$out" | sed 's/^/réseau /'
  else echo "vérification impossible : docker network ls"; fi
  dq "volume Compose" volume ls -q --filter "label=com.docker.compose.project=$run_id"
  if out="$(docker volume ls -q 2>/dev/null)"; then
    while IFS= read -r v; do grep -Fxq "$v" <<<"$out" && echo "volume $v"; done < <(run_volumes "$1")
  else echo "vérification impossible : docker volume ls"; fi
  if out="$(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null)"; then
    grep -Fx -e "$IMAGE" -e "$TOOLCHAIN:latest" <<<"$out" | sed 's/^/image /'
  else echo "vérification impossible : docker images"; fi
  return 0
}
cleanup() {
  local rc=$? env_file prefix="" v c left
  # Un second signal ne coupe pas le rangement : sans cela, un TERM ou un INT
  # reçu pendant le nettoyage sortirait aussitôt, sans rien supprimer.
  trap '' HUP INT TERM
  set +e
  if command -v docker >/dev/null 2>&1; then
    [[ -d "$compose_project_dir" ]] && prefix="$(node_volume_prefix "$compose_project_dir" 2>/dev/null)"
    if ! docker info >/dev/null 2>&1; then
      # Sans réponse de Docker, rien n'est prouvé : le passage échoue.
      echo "✗ vérification impossible : Docker ne répond pas ; ressources du passage $run_id peut-être restées (projet Compose, réseau $run_net, volumes $(run_volumes "$prefix" | paste -sd ' ' -), images $IMAGE et $TOOLCHAIN, conteneurs étiquetés $run_label ou montant $tmp)" >&2
      [[ "$rc" -ne 0 ]] || rc=1
    else
      # Conteneurs hors Compose d'abord : lancés sous ces noms d'image ou
      # montant le dossier du passage, sur le réseau du projet, portant
      # l'étiquette du passage (lecteur YAML) ou attachés à ces volumes (un
      # `docker run --rm` dont le client a été interrompu). Un réseau ou un
      # volume occupé ne se supprime pas.
      c="$(run_containers | cut -d' ' -f1)"; [[ -z "$c" ]] || docker rm -f $c >/dev/null 2>&1
      c="$(docker ps -aq --filter "network=$run_net")"; [[ -z "$c" ]] || docker rm -f $c >/dev/null 2>&1
      c="$(docker ps -aq --filter "label=$run_label")"; [[ -z "$c" ]] || docker rm -f $c >/dev/null 2>&1
      while IFS= read -r v; do
        c="$(docker ps -aq --filter "volume=$v")"; [[ -z "$c" ]] || docker rm -f $c >/dev/null 2>&1
      done < <(run_volumes "$prefix")
      if [[ -n "$compose_project_dir" && -f "$compose_project_dir/infra/compose.yaml" ]]; then
        env_file="$compose_project_dir/.env"
        [[ -f "$env_file" ]] || env_file="$compose_project_dir/.env.example"
        docker compose -p "$run_id" --env-file "$env_file" -f "$compose_project_dir/infra/compose.yaml" \
          down -v --remove-orphans >/dev/null 2>&1
      fi
      docker network rm "$run_net" >/dev/null 2>&1
      while IFS= read -r v; do docker volume rm "$v" >/dev/null 2>&1; done < <(run_volumes "$prefix")
      docker image rm -f "$IMAGE" "$TOOLCHAIN" >/dev/null 2>&1
      left="$(run_leftovers "$prefix")"
      if [[ -n "$left" ]]; then
        echo "✗ ressources Docker de ce passage restées après le nettoyage, ou non vérifiables :" >&2
        printf '%s\n' "$left" | sed 's/^/    /' >&2
        [[ "$rc" -ne 0 ]] || rc=1
      fi
    fi
  else
    # Docker était là au départ (piège posé après cette vérification) : une
    # commande introuvable à la sortie ne prouve aucun nettoyage.
    echo "✗ vérification impossible : commande docker introuvable à la sortie ; ressources du passage $run_id peut-être restées" >&2
    [[ "$rc" -ne 0 ]] || rc=1
  fi
  rm -rf "$tmp"
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

# Rendu neuf depuis l'arbre de travail courant.
src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"
proj="$tmp/proj"
compose_project_dir="$proj"
copier copy --defaults --trust --data project_name=starter-contract --data back_tech=go \
  --data front_tech=react --data starter_code=true "$src" "$proj" >"$tmp/render.log" 2>&1 \
  || { sed -n '1,30p' "$tmp/render.log"; fail "rendu copier échoué"; }
contract="$proj/apps/api/openapi.yaml"
conf_dir="$proj/infra/conformance"
[[ -f "$contract" ]] || fail "contrat absent du rendu : apps/api/openapi.yaml"
[[ -f "$conf_dir/go.mod" ]] || fail "suite de conformité absente du rendu : infra/conformance"
cmp -s "$contract" "$repo_root/template/apps/api/openapi.yaml" || fail "le contrat rendu diffère du contrat du gabarit"

echo "═══ Construction : suite de conformité et serveur factice ═══"
( cd "$conf_dir" && go build -o "$tmp/conformance" . ) >"$tmp/build.log" 2>&1 \
  || { cat "$tmp/build.log"; fail "construction de la suite échouée"; }
( cd "$repo_root/tests/conformance/fakeserver" && go build -o "$tmp/fakeserver" . ) >"$tmp/build-fake.log" 2>&1 \
  || { cat "$tmp/build-fake.log"; fail "construction du serveur factice échouée"; }
conf="$tmp/conformance"
fake="$tmp/fakeserver"
ok "suite construite depuis le rendu, serveur factice construit depuis tests/conformance"

echo "═══ Émetteur de jetons : tests unitaires Go, analyse statique ═══"
( cd "$conf_dir" && go vet ./... && go test -count=1 ./... ) >"$tmp/gotest.log" 2>&1 \
  || { cat "$tmp/gotest.log"; fail "go vet ou go test de la suite en échec"; }
for kind in valid expired not-yet-valid bad-signature unknown-kid wrong-issuer wrong-audience alg-none hs256-public-key; do
  grep -q "TestMint/$kind" <(cd "$conf_dir" && go test -count=1 -v -run 'TestMint' ./... 2>&1) \
    || fail "émetteur : aucun test unitaire pour le jeton $kind"
done
[[ -z "$(cd "$conf_dir" && gofmt -l .)" ]] || fail "suite : fichiers Go non formatés (gofmt -l)"
[[ -z "$(cd "$repo_root/tests/conformance/fakeserver" && gofmt -l . && go vet ./... 2>&1)" ]] \
  || fail "serveur factice : gofmt ou go vet en échec"
ok "chaque type de jeton a son test unitaire ; go vet et gofmt propres"

echo "═══ CTR-1 / CTR-2 : linter OpenAPI 3.1 et inventaire de référence ═══"
"$conf" lint --openapi "$contract" >"$tmp/lint.log" 2>&1 || { cat "$tmp/lint.log"; fail "CTR-1 : le contrat de référence échoue au linter"; }
grep -q '^LINT: ok profile=full' "$tmp/lint.log" || fail "CTR-1 : verdict du linter absent ou profil déduit ≠ full"
# lint_witness <nom> <expression yq appliquée au contrat> <identifiant attendu> [arguments lint...]
lint_witness() {
  local name="$1" expr="$2" want="$3"; shift 3
  local f="$tmp/lint-$name.yaml" rc=0
  yq "$expr" "$contract" >"$f"
  "$conf" lint --openapi "$f" "$@" >"$tmp/lint-$name.log" 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] || fail "témoin $name : le linter accepte un contrat fautif"
  grep -q "^FAIL $want " "$tmp/lint-$name.log" || { cat "$tmp/lint-$name.log"; fail "témoin $name : échec attendu sous $want"; }
  lint_count=$((lint_count + 1))
}
lint_count=0
lint_witness version '.openapi = "3.0.3"' CTR-1
lint_witness schema 'del(.info.version)' CTR-1
lint_witness no-default-error 'del(.paths["/healthz"].get.responses.default)' CTR-3
lint_witness dangling-ref '.paths["/v1/me"].get.responses["200"].content["application/json"].schema["$ref"] = "#/components/schemas/Missing"' CTR-1
lint_witness no-security 'del(.paths["/v1/me"].get.security)' CTR-1
lint_witness no-401 'del(.paths["/v1/me"].get.responses["401"])' CTR-1
lint_witness plain-error '.components.responses.NotFound.content = {"text/plain": {"schema": {"type": "string"}}}' CTR-3
lint_witness open-code 'del(.components.schemas.ErrorCode.enum)' CTR-3
lint_witness open-body '.components.schemas.NoteCreate.additionalProperties = true' SEC-1
lint_witness no-cursor 'del(.paths["/v1/notes"].get.parameters)' CTR-3
lint_witness public-extra '.paths["/v1/debug"] = {"get": {"operationId": "debug", "security": [], "responses": {"200": {"description": "x"}}}}' AUT-2
lint_witness missing-route 'del(.paths["/v1/notes/{id}"].patch)' CTR-2
lint_witness wrong-right '.paths["/v1/me"].delete.security = []' CTR-2
lint_witness role-one-way '.paths["/v1/me"].get.security[1].sessionCookie = []' CTR-2
lint_witness missing-auth-route 'del(.paths["/auth/session"])' CTR-2
lint_witness location-under-400 '.paths["/auth/login"].get.responses["400"].headers = .paths["/auth/login"].get.responses["302"].headers | del(.paths["/auth/login"].get.responses["302"].headers)' CTR-1
lint_witness location-optional 'del(.paths["/auth/callback"].get.responses["302"].headers.Location.required)' CTR-1
# Contrat sans notes (variante de make remove-example) : core vert, full rouge.
yq 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"]) | del(.components.schemas.Note) | del(.components.schemas.NotePage) | del(.components.schemas.NoteCreate) | del(.components.schemas.NoteUpdate) | del(.components.parameters.NoteId) | del(.components.parameters.Cursor) | del(.components.parameters.Limit)' \
  "$contract" >"$tmp/core.yaml"
"$conf" lint --openapi "$tmp/core.yaml" >"$tmp/lint-core.log" 2>&1 || { cat "$tmp/lint-core.log"; fail "CTR-2 : contrat sans notes rouge en profil déduit"; }
grep -q '^LINT: ok profile=core' "$tmp/lint-core.log" || fail "CTR-2 : contrat sans notes : profil déduit ≠ core"
rc=0; "$conf" lint --openapi "$tmp/core.yaml" --profile full >"$tmp/lint-core-full.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL CTR-2 ' "$tmp/lint-core-full.log" || fail "CTR-2 : contrat sans notes accepté en profil full"
ok "contrat de référence vert ; $lint_count témoins rouges ; profils core et full sur le contrat sans notes"

echo "═══ CTR-4 : suite contre le serveur factice conforme (exec, deux émetteurs) ═══"
t0=$(date +%s)
"$conf" exec --openapi "$contract" --work-dir "$tmp/exec-ok" -- "$fake" --state-file="$tmp/state-ok.json" >"$tmp/exec-ok.log" 2>&1 \
  || { tail -60 "$tmp/exec-ok.log"; fail "CTR-4 : la suite est rouge sur le serveur factice conforme"; }
t_exec=$(( $(date +%s) - t0 ))
grep -q '^CONFORMANCE_EXEC: ok profile=full' "$tmp/exec-ok.log" || fail "CTR-4 : verdict final absent"
for id in CTR-1 CTR-2 CTR-3 CTR-4 AUT-1 AUT-2 AUT-3 AUT-4 AUT-6 AUT-7 AUT-8 SEC-1 SEC-3 SEC-4 OBS-1 PRV-1; do
  grep -q "^VERDICT $id pass" "$tmp/exec-ok.log" || fail "CTR-4 : aucun verdict « pass » pour $id"
done
# AUT-1 : jeton valide accepté, puis absent, mal formé, et les huit jetons fautifs
# de l'émetteur refusés, rotation des clés ; pour chacun des deux émetteurs.
for c in token-absent token-expired token-bad-signature token-wrong-issuer token-wrong-audience token-alg-none \
         token-not-yet-valid token-unknown-kid token-hs256-public-key token-no-iss token-no-aud token-no-sub \
         token-no-exp token-no-iat token-rs384 keys-cached key-rotation every-operation-checks-token; do
  [[ "$(grep -c "^PASS AUT-1 $c\$" "$tmp/exec-ok.log")" -eq 2 ]] || fail "AUT-1 : cas $c absent ou rouge pour un émetteur"
done
grep -q 'issuer=a' "$tmp/exec-ok.log" && grep -q 'issuer=b' "$tmp/exec-ok.log" || fail "AUT-8 : les deux émetteurs n'ont pas tourné"
for c in "AUT-4 identity-key-issuer-subject" "AUT-4 identity-key-after-restart" "OBS-1 metrics-disabled" "AUT-2 served-routes-declared" \
         "CTR-1 responses-match-contract" "CTR-1 responses-match-contract-last-pass" "AUT-6 refresh-rotated" "AUT-6 id-token-checked" "AUT-6 web-access-token-checked" "AUT-7 security-events-logged" "CTR-2 notes-lifecycle" \
         "AUT-3 web-session-rights" "SEC-1 auth-input-checked" "AUT-6 session-ends-with-refresh" "AUT-3 role-required-everywhere" "AUT-3 roles-claim-only" "PRV-1 personal-data-flows" "PRV-1 metrics-without-personal-data" "AUT-7 metrics-without-token" "AUT-6 answers-without-secret" "AUT-6 answers-without-secret-last-pass" "AUT-6 answers-without-secret-database-down" "SEC-4 headers-on-every-answer" "SEC-3 start-answers-checked" "SEC-3 errors-without-detail" "CTR-3 errors-single-format" "CTR-3 errors-single-format-database-down" "SEC-3 errors-without-detail-database-down" "SEC-4 headers-on-every-answer-last-pass" "SEC-4 headers-on-every-answer-database-down" "AUT-7 log-without-personal-data" "OBS-1 readiness-reports-dependency" \
         "SEC-3 internal-failure-without-detail" "CTR-1 responses-match-contract-database-down"; do
  grep -q "^PASS $c" "$tmp/exec-ok.log" || fail "CTR-4 : cas « $c » absent ou rouge sur le conforme"
done
[[ "$(grep -c '^PASS CTR-4 clean-stop' "$tmp/exec-ok.log")" -eq 4 ]] || fail "CTR-4 : arrêt propre non vérifié pour chaque démarrage"
# Un back conforme qui sert HEAD (avec les contrôles de GET) est accepté aussi.
"$conf" exec --openapi "$contract" --work-dir "$tmp/exec-head" -- "$fake" --serve-head --state-file="$tmp/state-head.json" \
  >"$tmp/exec-head.log" 2>&1 || { grep '^FAIL' "$tmp/exec-head.log" | head -5; fail "AUT-2 : un back conforme qui sert HEAD est refusé"; }
for only in CTR-1 CTR-1,CTR-2 AUT-7 PRV-1; do
  "$conf" exec --only="$only" --openapi "$contract" --work-dir "$tmp/exec-only-$only" -- "$fake" --state-file="$tmp/state-only-$only.json" \
    >"$tmp/exec-only-$only.log" 2>&1 || { tail -20 "$tmp/exec-only-$only.log"; fail "CTR-4 : sélection --only=$only rouge sur le conforme"; }
done
for bad in AUT-8 CTR-4 BOGUS-1; do # run cannot check these: refused, never an empty success
  rc=0; "$conf" run --base-url http://127.0.0.1:9 --issuer http://127.0.0.1:9/a --only="$bad" >"$tmp/run-only-bad.log" 2>&1 || rc=$?
  [[ "$rc" -eq 2 ]] || fail "CTR-4 : run --only=$bad accepté (code $rc)"
done
"$conf" exec --only=AUT-8 --openapi "$contract" --work-dir "$tmp/exec-only-aut8" -- "$fake" --state-file="$tmp/state-only-aut8.json" \
  >"$tmp/exec-only-aut8.log" 2>&1 && grep -q '^PASS AUT-8 ' "$tmp/exec-only-aut8.log" || fail "AUT-8 : exec --only=AUT-8 rouge ou vide sur le conforme"
rc=0; "$conf" exec --only=AUT-8 --openapi "$contract" --work-dir "$tmp/exec-only-aut8-w" -- "$fake" --defect=issuer-pinned \
  --state-file="$tmp/state-only-aut8-w.json" >"$tmp/exec-only-aut8-w.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL AUT-8 ' "$tmp/exec-only-aut8-w.log" || fail "AUT-8 : exec --only=AUT-8 vert sur issuer-pinned"
rc=0 # --only=CTR-3 valide aussi le schéma complet des erreurs des routes déclarées
"$conf" exec --only=CTR-3 --openapi "$contract" --work-dir "$tmp/exec-only-ctr3" -- "$fake" --defect=me-401-detail-array \
  --state-file="$tmp/state-only-ctr3.json" >"$tmp/exec-only-ctr3.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL CTR-3 errors-single-format' "$tmp/exec-only-ctr3.log" || fail "CTR-3 : exec --only=CTR-3 vert sur un 401 au détail mal typé"
for bad in response-schema readyz-third-start-bad-schema; do # --only=CTR-1 fait ses échanges et valide les sondes de chaque démarrage
  rc=0; "$conf" exec --only=CTR-1 --openapi "$contract" --work-dir "$tmp/exec-only-ctr1-$bad" -- "$fake" --defect="$bad" \
    --state-file="$tmp/state-only-ctr1-$bad.json" >"$tmp/exec-only-ctr1-$bad.log" 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] && grep -q '^FAIL CTR-1 ' "$tmp/exec-only-ctr1-$bad.log" || fail "CTR-1 : exec --only=CTR-1 vert sur $bad"
done
# --only=PRV-1 et --only=AUT-7 lisent aussi l'adresse des métriques désactivées, jusqu'au bout
for case in PRV-1:metrics-off-pii PRV-1:metrics-off-oversized-pii PRV-1:metrics-off-truncated AUT-7:metrics-off-truncated; do
  id="${case%%:*}" bad="${case#*:}" rc=0
  "$conf" exec --only="$id" --openapi "$contract" --work-dir "$tmp/exec-only-off-$id-$bad" -- "$fake" --defect="$bad" \
    --state-file="$tmp/state-only-off-$id-$bad.json" >"$tmp/exec-only-off-$id-$bad.log" 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] && grep -q "^FAIL $id metrics-without-" "$tmp/exec-only-off-$id-$bad.log" || fail "$id : --only=$id vert sur $bad (métriques désactivées)"
done
rc=0
"$conf" exec --only=PRV-1 --openapi "$contract" --work-dir "$tmp/exec-only-pii" -- "$fake" --defect=pii-logged \
  --state-file="$tmp/state-only-pii.json" >"$tmp/exec-only-pii.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL PRV-1 ' "$tmp/exec-only-pii.log" || fail "PRV-1 : --only=PRV-1 vert sur un back qui journalise des données personnelles"
rc=0
"$conf" exec --only=AUT-7 --openapi "$contract" --work-dir "$tmp/exec-only-aut7-pii" -- "$fake" --defect=pii-logged \
  --state-file="$tmp/state-only-aut7-pii.json" >"$tmp/exec-only-aut7-pii.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL AUT-7 log-without-personal-data' "$tmp/exec-only-aut7-pii.log" || fail "AUT-7 : --only=AUT-7 vert sur un back qui journalise des données personnelles"
ok "conforme : verdict « pass » pour chaque exigence, deux émetteurs (${t_exec}s)"

# run : la suite contre une URL, back démarré par l'appelant.
"$conf" issuer --addr 127.0.0.1:0 --url-file "$tmp/issuer.url" >"$tmp/issuer.log" 2>&1 &
issuer_pid=$!
for _ in $(seq 1 100); do [[ -s "$tmp/issuer.url" ]] && break; sleep 0.1; done
[[ -s "$tmp/issuer.url" ]] || { cat "$tmp/issuer.log"; fail "émetteur : URL non publiée"; }
iss="$(cat "$tmp/issuer.url")/a"
port_file="$tmp/fake.port"
OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT=0 \
  PORT_FILE="$port_file" PUBLIC_BASE_URL=auto WEB_APP_URL=http://localhost:3000 ROUTES_FILE="$tmp/run-routes.jsonl" \
  CORS_ALLOWED_ORIGINS=http://localhost:3000 METRICS_ENABLED=false \
  "$fake" >"$tmp/run-back.log" 2>"$tmp/run-back.err" &
fake_pid=$!
for _ in $(seq 1 100); do [[ -s "$port_file" ]] && break; sleep 0.1; done
[[ -s "$port_file" ]] || { cat "$tmp/run-back.err"; fail "serveur factice : port non publié"; }
base="http://127.0.0.1:$(cat "$port_file")"
rc=0
CONFORMANCE_BASE_URL="$base" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/run-back.log" \
  CONFORMANCE_OPENAPI="$contract" CONFORMANCE_ROUTES_FILE="$tmp/run-routes.jsonl" "$conf" run >"$tmp/run.log" 2>&1 || rc=$?
grep -q '^CONFORMANCE: ok profile=full' "$tmp/run.log" || { tail -40 "$tmp/run.log"; fail "CTR-4 : run contre une URL rouge sur le factice conforme"; }
[[ "$rc" -eq 0 ]] || fail "CTR-4 : run vert mais code de sortie $rc"
grep -q '^PASS AUT-2 served-routes-declared' "$tmp/run.log" || fail "AUT-2 : run ne compare pas les routes servies (CONFORMANCE_ROUTES_FILE)"
grep -q '^SKIP AUT-4 identity-key-issuer-subject' "$tmp/run.log" || fail "AUT-4 : run doit annoncer la clé émetteur + sujet comme réservée à exec"
# Journal absent : les cas de journaux échouent, jamais ignorés.
rc=0
CONFORMANCE_BASE_URL="$base" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_OPENAPI="$contract" \
  CONFORMANCE_LOG_FILE="$tmp/absent.log" "$conf" run --only=OBS-1,AUT-7,PRV-1 >"$tmp/run-nolog.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL AUT-7 ' "$tmp/run-nolog.log" && grep -q '^FAIL PRV-1 ' "$tmp/run-nolog.log" \
  || { cat "$tmp/run-nolog.log"; fail "journaux : un fichier absent n'échoue pas les cas AUT-7 et PRV-1"; }
rc=0
env -u CONFORMANCE_LOG_FILE CONFORMANCE_BASE_URL="$base" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_OPENAPI="$contract" \
  "$conf" run --only=AUT-7,PRV-1 >"$tmp/run-nolog2.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL AUT-7 .*CONFORMANCE_LOG_FILE' "$tmp/run-nolog2.log" \
  || { cat "$tmp/run-nolog2.log"; fail "journaux : variable absente sans échec nommé"; }
# run lit aussi l'adresse des métriques désactivées sous --only=PRV-1 ou AUT-7 : une réponse
# illisible jusqu'au bout échoue ; une adresse où rien n'écoute reste acceptée.
mport="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
port_file2="$tmp/fake2.port"
OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT=0 \
  PORT_FILE="$port_file2" PUBLIC_BASE_URL=auto WEB_APP_URL=http://localhost:3000 \
  CORS_ALLOWED_ORIGINS=http://localhost:3000 METRICS_ENABLED=false METRICS_ADDR="127.0.0.1:$mport" \
  "$fake" --defect=metrics-off-truncated >"$tmp/run-back2.log" 2>"$tmp/run-back2.err" &
fake2_pid=$!
for _ in $(seq 1 100); do [[ -s "$port_file2" ]] && break; sleep 0.1; done
[[ -s "$port_file2" ]] || { cat "$tmp/run-back2.err"; fail "serveur factice : port non publié (métriques désactivées)"; }
base2="http://127.0.0.1:$(cat "$port_file2")"
rc=0 # adresse où rien n'écoute : acceptée (avant --only=AUT-7, dont le cas de limitation épuise les connexions)
CONFORMANCE_BASE_URL="$base2" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/run-back2.log" CONFORMANCE_OPENAPI="$contract" \
  "$conf" run --only=PRV-1 --metrics=off --metrics-url="http://127.0.0.1:1/metrics" >"$tmp/run-off-none.log" 2>&1 || rc=$?
[[ "$rc" -eq 0 ]] || { tail -20 "$tmp/run-off-none.log"; fail "PRV-1 : run rouge alors que rien n'écoute sur l'adresse des métriques désactivées"; }
for id in PRV-1 AUT-7; do
  rc=0
  CONFORMANCE_BASE_URL="$base2" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/run-back2.log" CONFORMANCE_OPENAPI="$contract" \
    "$conf" run --only="$id" --metrics=off --metrics-url="http://127.0.0.1:$mport/metrics" >"$tmp/run-off-$id.log" 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] && grep -q "^FAIL $id metrics-without-" "$tmp/run-off-$id.log" \
    || { tail -20 "$tmp/run-off-$id.log"; fail "$id : run --only=$id vert sur une réponse tronquée des métriques désactivées"; }
done
# Ce que le back journalise pendant la lecture des métriques désactivées est cherché aussi.
for case in PRV-1:metrics-off-logs-pii AUT-7:metrics-off-logs-token; do
  id="${case%%:*}" bad="${case#*:}"
  mp="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
  pf="$tmp/fake-$bad.port"
  OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT=0 \
    PORT_FILE="$pf" PUBLIC_BASE_URL=auto WEB_APP_URL=http://localhost:3000 \
    CORS_ALLOWED_ORIGINS=http://localhost:3000 METRICS_ENABLED=false METRICS_ADDR="127.0.0.1:$mp" \
    "$fake" --defect="$bad" >"$tmp/run-$bad.log" 2>"$tmp/run-$bad.err" &
  pid=$!
  for _ in $(seq 1 100); do [[ -s "$pf" ]] && break; sleep 0.1; done
  [[ -s "$pf" ]] || { cat "$tmp/run-$bad.err"; fail "serveur factice : port non publié ($bad)"; }
  rc=0
  CONFORMANCE_BASE_URL="http://127.0.0.1:$(cat "$pf")" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/run-$bad.log" \
    CONFORMANCE_OPENAPI="$contract" "$conf" run --only="$id" --metrics=off --metrics-url="http://127.0.0.1:$mp/metrics" \
    >"$tmp/run-off-$bad.log" 2>&1 || rc=$?
  kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true
  [[ "$rc" -ne 0 ]] && grep -q "^FAIL $id log-without-" "$tmp/run-off-$bad.log" \
    || { tail -20 "$tmp/run-off-$bad.log"; fail "$id : run --only=$id vert alors que la lecture des métriques désactivées fait journaliser ($bad)"; }
done
# Un jeton remis pendant un cas n'apparaît jamais dans le rapport (texte et JSON), même dans le
# message d'un échec ; une ligne de texte écrite pendant la lecture des métriques fait échouer OBS-1.
for case in AUT-6:callback-500-refresh:off OBS-1:metrics-text-log:on; do
  id="${case%%:*}" rest="${case#*:}" bad="${rest%%:*}" mstate="${rest#*:}"
  mp="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
  pf="$tmp/fake-$bad.port" menabled=false; [[ "$mstate" == on ]] && menabled=true
  OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT=0 \
    PORT_FILE="$pf" PUBLIC_BASE_URL=auto WEB_APP_URL=http://localhost:3000 \
    CORS_ALLOWED_ORIGINS=http://localhost:3000 METRICS_ENABLED="$menabled" METRICS_ADDR="127.0.0.1:$mp" \
    "$fake" --defect="$bad" --state-file="$tmp/run-$bad.state" >"$tmp/run-$bad.log" 2>"$tmp/run-$bad.err" &
  pid=$!
  for _ in $(seq 1 100); do [[ -s "$pf" ]] && break; sleep 0.1; done
  [[ -s "$pf" ]] || { cat "$tmp/run-$bad.err"; fail "serveur factice : port non publié ($bad)"; }
  rc=0
  CONFORMANCE_BASE_URL="http://127.0.0.1:$(cat "$pf")" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/run-$bad.log" \
    CONFORMANCE_OPENAPI="$contract" "$conf" run --only="$id" --metrics="$mstate" --metrics-url="http://127.0.0.1:$mp/metrics" \
    --json "$tmp/run-$bad.json" >"$tmp/run-out-$bad.log" 2>&1 || rc=$?
  kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true
  [[ "$rc" -ne 0 ]] && grep -q "^FAIL $id " "$tmp/run-out-$bad.log" \
    || { tail -20 "$tmp/run-out-$bad.log"; fail "$id : run --only=$id vert sur $bad"; }
  if [[ "$bad" == callback-500-refresh ]]; then
    tok="$(jq -r '.last_token // empty' "$tmp/run-$bad.state")"
    [[ -n "$tok" ]] || fail "témoin $bad : jeton de rafraîchissement non conservé"
    ! grep -qF "$tok" "$tmp/run-out-$bad.log" "$tmp/run-$bad.json" || fail "AUT-7 : un jeton remis pendant un cas apparaît dans le rapport de la suite (texte ou JSON)"
  fi
done
kill "$fake_pid" "$fake2_pid" "$issuer_pid" 2>/dev/null || true
wait "$fake_pid" "$fake2_pid" "$issuer_pid" 2>/dev/null || true
ok "run contre une URL vert ; journal absent ou non désigné ⇒ AUT-7 et PRV-1 rouges ; métriques désactivées lues par run"

echo "═══ Profils ═══"
"$conf" exec --openapi "$tmp/core.yaml" --work-dir "$tmp/exec-core" -- "$fake" --no-notes --state-file="$tmp/state-core.json" >"$tmp/exec-core.log" 2>&1 \
  || { tail -40 "$tmp/exec-core.log"; fail "profils : factice sans notes rouge en core (profil déduit)"; }
grep -q '^CONFORMANCE_EXEC: ok profile=core' "$tmp/exec-core.log" || fail "profils : profil déduit du contrat sans notes ≠ core"
grep -q '^PASS SEC-1 auth-input-checked' "$tmp/exec-core.log" || fail "SEC-1 : entrées de la connexion non éprouvées en profil core"
rc=0 # l'origine interdite est aussi éprouvée sur /auth/session authentifié en profil core
"$conf" exec --openapi "$tmp/core.yaml" --work-dir "$tmp/exec-core-cors" -- "$fake" --no-notes --defect=session-cors-any \
  --state-file="$tmp/state-core-cors.json" >"$tmp/exec-core-cors.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL SEC-4 cors-allow-list' "$tmp/exec-core-cors.log" || fail "SEC-4 : /auth/session ouvert à toute origine accepté en profil core"
rc=0
"$conf" exec --openapi "$tmp/core.yaml" --profile full --work-dir "$tmp/exec-core-full" -- "$fake" --no-notes --state-file="$tmp/state-core-full.json" \
  >"$tmp/exec-core-full.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] || fail "profils : factice sans notes vert en full"
grep -q '^FAIL CTR-2 ' "$tmp/exec-core-full.log" || { tail -30 "$tmp/exec-core-full.log"; fail "profils : l'échec en full ne cite pas CTR-2"; }
ok "factice sans notes : core vert, full rouge ; factice complet : full vert"

echo "═══ Témoins : une variante défectueuse par contrôle ═══"
# défaut:identifiant attendu en échec
witnesses="expired-accepted:AUT-1 signature-ignored:AUT-1 issuer-ignored:AUT-1 audience-ignored:AUT-1
alg-none-accepted:AUT-1 hs256-accepted:AUT-1 nbf-ignored:AUT-1 jwks-cached-forever:AUT-1
notes-public:AUT-2 www-authenticate-missing:AUT-1 role-ignored:AUT-3 owner-ignored:AUT-3
not-registered:AUT-4 account-kept:AUT-4 cookie-readable:AUT-6 cookie-not-secure:AUT-6 csrf-ignored:AUT-6
state-unchecked:AUT-6 logout-not-revoking:AUT-6 rate-limit-absent:AUT-7 token-logged:AUT-7
pii-logged:PRV-1 cursor-unchecked:CTR-3 sort-unstable:CTR-3 limit-unbounded:CTR-3 errors-plain:CTR-3
error-code-unknown:CTR-3 errors-leak:SEC-3 unknown-fields-accepted:SEC-1 body-unbounded:SEC-1
headers-missing:SEC-4 cors-wildcard:SEC-4 request-id-dropped:OBS-1 logs-not-json:OBS-1
metrics-always-on:OBS-1 issuer-pinned:AUT-8
callback-token-logged:AUT-7 owner-change-lost:CTR-2 owner-delete-ignored:CTR-2 callback-rate-limit-absent:AUT-7
cors-headers-missing:SEC-4 sigterm-ignored:CTR-4 nonce-unchecked:AUT-6 refresh-reused:AUT-6 refresh-absent:AUT-6
logout-no-revoke:AUT-6 csrf-notes-partial:AUT-6 security-events-missing:AUT-7 json-trailing-accepted:SEC-1
null-accepted:SEC-1 metrics-frozen:OBS-1 metrics-pii:PRV-1 metrics-oversized-pii:PRV-1 metrics-token:AUT-7 healthz-padded:CTR-1 csrf-detail-session:AUT-6 header-session:AUT-6
stale-session-in-error:AUT-6 db-down-token-detail:AUT-6 metrics-off-session:AUT-6 stale-session-as-csrf:AUT-6
csrf-detail-session-escaped:AUT-6 token-logged-escaped:AUT-7 pii-logged-escaped:PRV-1 errors-leak-escaped:SEC-3
rs384-accepted:AUT-1 notes-headers-missing:SEC-4 notes-cors-missing:SEC-4 notes-cors-any:SEC-4
stale-session-in-readyz:AUT-6 refresh-as-csrf-escaped:AUT-6
readyz-redirect-session:AUT-6 readyz-first-bad-schema:CTR-1 readyz-third-start-bad-schema:CTR-1
extra-start-internal-detail:SEC-3 notes-cors-create:SEC-4 session-cors-any:SEC-4
old-key-refused:AUT-1 stderr-text-at-stop:OBS-1 foreign-note-cookie-detail:SEC-3
debug-plain-404:CTR-3 stderr-null-at-stop:OBS-1 log-null-line:OBS-1
debug-status-fraction:CTR-3 debug-detail-array:CTR-3 unknown-field-created:SEC-1 media-type-created:SEC-1 web-access-unverified:AUT-6
preflight-304:SEC-4 web-access-issuer-unchecked:AUT-6 web-callback-rs384-accepted:AUT-6 web-refresh-rs384-accepted:AUT-6
deleted-notes-readable:AUT-4 me-401-detail-array:CTR-3 metrics-off-pii:PRV-1 preflight-credentials-True:SEC-4
real-credentials-True:SEC-4 metrics-off-pii-escaped:PRV-1 preflight-methods-lowercase:SEC-4
metrics-off-oversized-pii:PRV-1 metrics-off-truncated:PRV-1 metrics-off-header-cut:PRV-1 metrics-off-silent:PRV-1
www-authenticate-bearerevil:AUT-1 head-bearerevil:AUT-1 metrics-off-logs-pii:PRV-1 metrics-off-logs-token:AUT-7
callback-500-refresh:AUT-6 metrics-text-log:OBS-1 back-exit-token:CTR-4 back-hang-token:CTR-4
callback-500-session:AUT-6 callback-500-session-escaped:AUT-6 readyz-first-plain-error:SEC-3 metrics-first-pii:PRV-1
metrics-first-token:AUT-7 notes-cors-success-cookie:SEC-4 undeclared-route:AUT-2 debug-endpoint:AUT-2 response-schema:CTR-1
subject-only-key:AUT-4 role-partial:AUT-3
head-unchecked:AUT-1 head-405-when-authenticated:AUT-1 head-500-on-foreign:AUT-3 head-unchecked-cookie:AUT-3
text-log-at-stop:OBS-1 text-log-when-db-down:OBS-1 login-params-accepted:SEC-1 callback-params-accepted:SEC-1
callback-code-unbounded:SEC-1 callback-session-state-unbounded:SEC-1 callback-state-prefix:SEC-1
login-state-overlong:SEC-1 callback-iss-ignored:SEC-1 callback-iss-after-exchange:SEC-1 audience-pinned:AUT-8 client-id-pinned:AUT-8 head-anonymous-existing:AUT-2 create-without-id:CTR-2 session-outlives-refresh:AUT-6
shutdown-token-logged:AUT-7 stderr-token-logged:AUT-7 role-ignored-for-cookie:AUT-3 owner-ignored-for-cookie:AUT-3
cors-methods-missing:SEC-4 callback-schema:CTR-1 csrf-blocks-valid:AUT-6 security-events-unbound:AUT-7
patch-unvalidated:SEC-1 claims-optional:AUT-1 id-token-unverified:AUT-6 jwks-no-cache:AUT-1 forbidden-but-created:AUT-3
list-unscoped-for-cookie:AUT-3 forbidden-but-created-for-cookie:AUT-3 notes-claims-only:AUT-1 csrf-is-session:AUT-6
session-exposes-token:AUT-6 state-global:AUT-6 last-pass-schema:CTR-1
client-id-ignored:AUT-6 readyz-always-ok:OBS-1 internal-error-leak:SEC-3 list-leak-later-pages-for-cookie:AUT-3
forbidden-but-changed-for-cookie:AUT-3 any-role-accepted:AUT-3 log-removed-at-stop:AUT-7 stderr-removed-at-stop:AUT-7
options-route-undeclared:AUT-2 scope-missing:AUT-6 session-copy-readable:AUT-6 cors-reflect-protected:SEC-4
stale-secrets-logged:AUT-7 realm-access-roles:AUT-3 head-anonymous:AUT-2"
count=0
run_witness() {
  local defect="${1%%:*}" want="${1#*:}" rc=0
  "$conf" exec --openapi "$contract" --work-dir "$tmp/w-$defect" -- "$fake" --defect="$defect" --state-file="$tmp/w-$defect.state" \
    >"$tmp/w-$defect.log" 2>&1 || rc=$?
  if [[ "$rc" -eq 0 ]]; then echo "vert" >"$tmp/w-$defect.res"
  elif grep -q "^FAIL $want " "$tmp/w-$defect.log"; then echo "ok" >"$tmp/w-$defect.res"
  else echo "autre" >"$tmp/w-$defect.res"; fi
}
batch=0
for w in $witnesses; do
  run_witness "$w" &
  batch=$((batch + 1)); count=$((count + 1))
  if [[ "$batch" -ge 10 ]]; then wait; batch=0; fi
done
wait
for w in $witnesses; do
  defect="${w%%:*}" want="${w#*:}"
  case "$(cat "$tmp/w-$defect.res" 2>/dev/null || echo absent)" in
    ok) ;;
    vert) fail "témoin $defect : la suite reste verte" ;;
    *) tail -30 "$tmp/w-$defect.log"; fail "témoin $defect : rouge, mais sans échec sous $want" ;;
  esac
done
# Aucun secret écrit exprès par un témoin n'atteint le rapport d'exec, ni en clair ni échappé.
for leak in callback-500-refresh:last_token back-exit-token:leaked_token back-hang-token:leaked_token \
            callback-500-session:last_session callback-500-session-escaped:last_session; do
  w="${leak%%:*}" key="${leak#*:}"
  tok="$(jq -r ".$key // empty" "$tmp/w-$w.state")"
  esc="$(python3 -c 'import sys; print("".join("\\u%04x" % ord(c) for c in sys.argv[1]))' "$tok")"
  [[ -n "$tok" ]] && ! grep -qF "$tok" "$tmp/w-$w.log" && ! grep -qF "$esc" "$tmp/w-$w.log" \
    || fail "AUT-7 : un secret apparaît dans le rapport d'exec avec $w (ou n'a pas été conservé par le témoin)"
done
ok "$count variantes défectueuses, chacune rouge sous l'exigence qu'elle viole"

echo "═══ Fournisseur d'identité de développement ═══"
realm="$proj/infra/idp/realm-app.json"
jq -e '.realm == "app" and ([.roles.realm[].name] | index("user") and index("admin"))' "$realm" >/dev/null \
  || fail "IdP : royaume app sans les rôles user et admin"
jq -e '[.users[] | select(.username == "alice") | .realmRoles | index("user")] | .[0] != null' "$realm" >/dev/null \
  || fail "IdP : alice n'a pas le rôle user"
jq -e '[.users[] | select(.username == "carol") | (.realmRoles // []) | index("user")] == [null]' "$realm" >/dev/null \
  || fail "IdP : utilisatrice carol (sans le rôle user, pour le refus 403) absente"
jq -e '[.clients[] | select(.clientId == "app") | .protocolMappers[] | select(.protocolMapper == "oidc-usermodel-realm-role-mapper" and .config["claim.name"] == "roles")] | length == 1' "$realm" >/dev/null \
  || fail "IdP : les rôles ne sont pas publiés dans la revendication roles du jeton d'accès"
jq -e '[.clients[].redirectUris[] | select(contains("*"))] | length == 0' "$realm" >/dev/null \
  || fail "IdP : URI de redirection à joker (correspondance exacte exigée par stack-auth.md)"
jq -e '.clients[] | select(.clientId == "app") | .redirectUris | index("http://localhost:8000/auth/callback")' "$realm" >/dev/null \
  || fail "IdP : l'adresse de retour de l'API (/auth/callback) n'est pas déclarée"
jq -e '.revokeRefreshToken == true and .refreshTokenMaxReuse == 0' "$realm" >/dev/null \
  || fail "IdP : rotation des jetons de rafraîchissement non imposée (revokeRefreshToken, refreshTokenMaxReuse)"
jq -e '.accessTokenLifespan == 300 and .ssoSessionIdleTimeout == 1800 and .ssoSessionMaxLifespan == 36000' "$realm" >/dev/null \
  || fail "IdP : durées de vie non fixées (jeton d'accès 300 s, session inactive 1800 s, session au plus 36000 s)"
bad="$(jq -r '.. | objects | select(has("value")) | .value | strings | select(startswith("dev-only-") | not)' "$realm")"
[[ -z "$bad" ]] || fail "IdP : valeur secrète qui ne commence pas par dev-only- : $bad"
has_docker=0
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then has_docker=1; fi
if [[ "$require" == 1 || "${AIC_STARTER_LIVE:-0}" == 1 ]]; then
  [[ "$has_docker" -eq 1 ]] || fail "prérequis absent : Docker avec Compose v2 (volet conteneur demandé)"
  idp_port=18080
  printf 'IDP_PORT=%s\nPOSTGRES_PORT=15432\n' "$idp_port" >>"$proj/.env.example"
  ( cd "$proj" && docker compose -p "$(make -s compose-project)" --env-file .env.example -f infra/compose.yaml up -d --wait idp ) \
    >"$tmp/idp-up.log" 2>&1 || { tail -30 "$tmp/idp-up.log"; fail "IdP : le conteneur ne démarre pas"; }
  disco="$(curl -fsS "http://127.0.0.1:$idp_port/realms/app/.well-known/openid-configuration")" || fail "IdP : découverte OIDC injoignable"
  [[ "$(jq -r .issuer <<<"$disco")" == "http://localhost:$idp_port/realms/app" || "$(jq -r .issuer <<<"$disco")" == "http://127.0.0.1:$idp_port/realms/app" ]] \
    || fail "IdP : émetteur inattendu $(jq -r .issuer <<<"$disco")"
  jq -e '.code_challenge_methods_supported | index("S256")' <<<"$disco" >/dev/null || fail "IdP : PKCE S256 non annoncé"
  curl -fsS "$(jq -r .jwks_uri <<<"$disco")" | jq -e '.keys | length > 0' >/dev/null || fail "IdP : JWKS vide"
  admin_token="$(curl -fsS -d grant_type=password -d client_id=admin-cli -d username=admin -d password=dev-only-idp-admin \
    "http://127.0.0.1:$idp_port/realms/master/protocol/openid-connect/token" | jq -r .access_token)" || fail "IdP : API d'administration injoignable"
  users="$(curl -fsS -H "Authorization: Bearer $admin_token" "http://127.0.0.1:$idp_port/admin/realms/app/users?max=50" | jq -r '[.[].username] | sort | join(",")')"
  [[ "$users" == "alice,bob,carol" ]] || fail "IdP : utilisateurs d'essai inattendus ($users)"
  # Échange réel Authorization Code + PKCE S256 (formulaire de connexion de
  # Keycloak) : audience app-api, rôles dans la revendication roles.
  kc="http://127.0.0.1:$idp_port/realms/app/protocol/openid-connect"
  redirect="http://localhost:8000/auth/callback"
  pkce_tokens() { # <utilisateur> <mot de passe> : affiche la réponse du point de jetons
    local jar="$tmp/kc-$1.jar" verifier challenge page action loc code tokens payload
    verifier="$(openssl rand -hex 32)"
    challenge="$(printf '%s' "$verifier" | openssl dgst -sha256 -binary | openssl base64 -A | tr '+/' '-_' | tr -d '=')"
    page="$(curl -fsS -c "$jar" -b "$jar" -G "$kc/auth" --data-urlencode response_type=code --data-urlencode client_id=app \
      --data-urlencode "redirect_uri=$redirect" --data-urlencode scope=openid --data-urlencode state=s1 --data-urlencode nonce=n1 \
      --data-urlencode "code_challenge=$challenge" --data-urlencode code_challenge_method=S256)" || return 1
    action="$(grep -o 'action="[^"]*"' <<<"$page" | head -1 | sed 's/^action="//; s/"$//; s/&amp;/\&/g')"
    loc="$(curl -sS -c "$jar" -b "$jar" -o /dev/null -w '%{redirect_url}' --data-urlencode "username=$1" \
      --data-urlencode "password=$2" "$action")" || return 1
    [[ "$loc" == "$redirect?"*"state=s1"* ]] || return 1
    code="$(sed -n 's/.*[?&]code=\([^&]*\).*/\1/p' <<<"$loc")"
    curl -fsS -d grant_type=authorization_code -d client_id=app --data-urlencode "code=$code" \
      --data-urlencode "redirect_uri=$redirect" --data-urlencode "code_verifier=$verifier" "$kc/token"
  }
  access_claims() { # <réponse du point de jetons> : charge utile du jeton d'accès
    local payload
    payload="$(jq -r .access_token <<<"$1" | cut -d. -f2 | tr '_-' '/+')"
    while (( ${#payload} % 4 )); do payload+="="; done
    printf '%s' "$payload" | openssl base64 -d -A
  }
  refresh_with() { # <jeton de rafraîchissement> : réponse du point de jetons (erreur comprise)
    curl -sS -d grant_type=refresh_token -d client_id=app --data-urlencode "refresh_token=$1" "$kc/token"
  }
  alice_tokens="$(pkce_tokens alice dev-only-alice)" || fail "IdP : échange Authorization Code + PKCE échoué pour alice"
  alice="$(access_claims "$alice_tokens")"
  jq -e '([.aud] | flatten | index("app-api")) and (.roles | index("user"))' <<<"$alice" >/dev/null \
    || fail "IdP : jeton d'alice sans audience app-api ou sans rôle user : $(jq -c '{aud, roles}' <<<"$alice")"
  carol="$(access_claims "$(pkce_tokens carol dev-only-carol)")" || fail "IdP : échange Authorization Code + PKCE échoué pour carol"
  jq -e '(.roles // []) | index("user") | not' <<<"$carol" >/dev/null || fail "IdP : carol reçoit le rôle user"
  # Jetons de rafraîchissement (stack-auth.md) : rotation à chaque usage,
  # réutilisation refusée et famille révoquée, révocation explicite (RFC 7009).
  [[ "$(jq -r .expires_in <<<"$alice_tokens")" == 300 && "$(jq -r .refresh_expires_in <<<"$alice_tokens")" == 1800 ]] \
    || fail "IdP : durées réelles inattendues (expires_in, refresh_expires_in) : $(jq -c '{expires_in, refresh_expires_in}' <<<"$alice_tokens")"
  r0="$(jq -r .refresh_token <<<"$alice_tokens")"
  t1="$(refresh_with "$r0")"; r1="$(jq -r '.refresh_token // empty' <<<"$t1")"
  [[ -n "$r1" && "$r1" != "$r0" ]] || fail "IdP : le rafraîchissement ne fait pas tourner le jeton : $(jq -c '{error}' <<<"$t1")"
  [[ "$(refresh_with "$r0" | jq -r '.error // empty')" == invalid_grant ]] || fail "IdP : un jeton de rafraîchissement déjà consommé est accepté"
  [[ "$(refresh_with "$r1" | jq -r '.error // empty')" == invalid_grant ]] || fail "IdP : la réutilisation ne révoque pas la famille (le dernier jeton reste valide)"
  bob_refresh="$(pkce_tokens bob dev-only-bob | jq -r .refresh_token)" || fail "IdP : échange PKCE échoué pour bob"
  [[ "$(curl -sS -o /dev/null -w '%{http_code}' -d client_id=app -d token_type_hint=refresh_token \
        --data-urlencode "token=$bob_refresh" "$kc/revoke")" == 200 ]] || fail "IdP : point de révocation injoignable"
  [[ "$(refresh_with "$bob_refresh" | jq -r '.error // empty')" == invalid_grant ]] || fail "IdP : jeton révoqué encore accepté"
  ok "IdP : royaume vérifié ; conteneur démarré, découverte, PKCE S256, JWKS, utilisateurs d'essai ; échange PKCE réel (alice : app-api et user ; carol : sans user) ; rotation, réutilisation révoquant la famille, révocation"
  # Sans Go local, la suite se construit dans l'image Go figée (Docker), pour ce poste.
  rm -rf "$conf_dir/bin"
  make -C "$conf_dir" build GO=no-go-toolchain-here >"$tmp/docker-build.log" 2>&1 \
    || { tail -20 "$tmp/docker-build.log"; fail "suite : construction par l'image Go figée échouée"; }
  grep -q 'building in golang:' "$tmp/docker-build.log" || fail "suite : le repli Docker n'a pas été emprunté"
  "$conf_dir/bin/conformance" lint --openapi "$contract" | grep -q '^LINT: ok profile=full' \
    || fail "suite : le binaire construit par Docker ne fonctionne pas sur ce poste"
  make -C "$conf_dir" test GO=no-go-toolchain-here >"$tmp/docker-test.log" 2>&1 \
    || { tail -20 "$tmp/docker-test.log"; fail "suite : tests de la suite dans l'image Go figée échoués"; }
  grep -q 'testing in golang:' "$tmp/docker-test.log" && grep -q '^ok' "$tmp/docker-test.log" \
    || fail "suite : make test sans Go local n'a pas emprunté le repli Docker"
  ok "suite construite et testée sans Go local, dans l'image figée, et exécutable sur ce poste"
else
  ok "IdP : royaume vérifié hors ligne (démarrage réel avec AIC_STARTER_LIVE=1)"
fi

echo "═══ make check du projet rendu : contrat linté ═══"
# Le rendu porte le vrai back Go (core/starter-go-api), dont make check démarre
# PostgreSQL : un port libre, pour ne pas heurter un autre projet du poste.
pg_port="$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')"
env_src="$proj/.env"; [[ -f "$env_src" ]] || env_src="$proj/.env.example"
sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$pg_port/" -e "s/localhost:5432/localhost:$pg_port/g" "$env_src" > "$tmp/env.isolated"
mv "$tmp/env.isolated" "$proj/.env"
make -C "$proj" check >"$tmp/check.log" 2>&1 || { tail -40 "$tmp/check.log"; fail "make check rouge sur le rendu neuf"; }
grep -q '^LINT: ok profile=full' "$tmp/check.log" || fail "make check ne lint pas le contrat"
cp "$contract" "$tmp/contract.bak"
yq -i '.openapi = "3.0.3"' "$contract"
make -C "$proj" gen-client >/dev/null 2>&1
rc=0; make -C "$proj" check >"$tmp/check-bad.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q '^FAIL CTR-1 ' "$tmp/check-bad.log" || fail "make check vert sur un contrat qui n'est pas OpenAPI 3.1"
cp "$tmp/contract.bak" "$contract"
ok "make check lint le contrat et refuse un contrat invalide"

grep '^TIMING ' "$tmp/exec-ok.log" | sed 's/^/  ⏱  /'
echo "✅ test-starter-api-contract : contrat, suite de conformité, émetteur et fournisseur d'identité prouvés (exec ${t_exec}s)"
