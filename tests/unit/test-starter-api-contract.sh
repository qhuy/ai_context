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
# Prérequis : copier, go, make, jq, yq. AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un
# prérequis absent fait échouer le test au lieu de le sauter, Docker compris pour
# le volet conteneur.
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents audit=toujours

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
for bin in copier go make jq yq; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "⏭️  test-starter-api-contract SKIP ($bin absent)"; exit 0
  fi
done

# Le serveur factice prend DATABASE_URL pour sa base : seule la suite la fixe
# (passage « base injoignable »), jamais l'environnement de l'appelant.
unset DATABASE_URL
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-api-contract.XXXXXX")"
# Projet rendu qui a démarré Docker (fournisseur d'identité du volet réel, PostgreSQL de
# make check) : le test retire ce qu'il a créé, et rien d'autre. Les volumes de cache Node
# sont créés par « docker run » hors Compose (Makefile de apps/web et de
# packages/api-client), sous un nom tiré du chemin réel du projet : « down -v » ne les
# retire pas, ils le sont par leur nom exact.
docker_project=""
docker_names() {
  local real
  real="$(cd "$docker_project" && pwd -P)"
  docker_compose_name="$(make -s -C "$docker_project" compose-project 2>/dev/null)"
  docker_volume_prefix="$(basename "$real" | tr 'A-Z' 'a-z')-$(printf '%s' "$real" | cksum | cut -d' ' -f1)"
}
docker_teardown() {
  [[ -n "$docker_project" && -d "$docker_project" ]] || return 0
  local v
  docker_names
  if [[ -n "$docker_compose_name" ]]; then
    docker compose -p "$docker_compose_name" -f "$docker_project/infra/compose.yaml" down -v >/dev/null 2>&1 || true
  fi
  for v in web-node-modules api-client-node-modules npm-cache; do
    docker volume rm "$docker_volume_prefix-$v" >/dev/null 2>&1 || true
  done
}
# Ce qui reste dans Docker pour ce projet après le retrait : rien n'est attendu.
docker_leftovers() {
  docker_names
  {
    docker ps -aq --filter "label=com.docker.compose.project=$docker_compose_name"
    docker network ls -q --filter "label=com.docker.compose.project=$docker_compose_name"
    docker volume ls -q --filter "label=com.docker.compose.project=$docker_compose_name"
    docker volume ls -q --filter "name=^${docker_volume_prefix}-"
  } 2>/dev/null
}
cleanup() {
  # Une suite interrompue envoie parfois deux fois l'ordre d'arrêt : sans cette ligne, le
  # second coupe le nettoyage et laisse le projet Docker sur le poste.
  trap '' INT TERM HUP
  docker_teardown
  rm -rf "$tmp"
}
trap cleanup EXIT

# Rendu neuf depuis l'arbre de travail courant.
src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"
proj="$tmp/proj"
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
# Go ne lance un programme sous Windows que si son nom porte une extension connue.
fake="$tmp/fakeserver$(go env GOEXE)"
( cd "$repo_root/tests/conformance/fakeserver" && go build -o "$fake" . ) >"$tmp/build-fake.log" 2>&1 \
  || { cat "$tmp/build-fake.log"; fail "construction du serveur factice échouée"; }
conf="$tmp/conformance"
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
# Les exécutions d'exec de cette section et de la section « Profils » sont indépendantes
# (dossier de travail, fichier d'état et ports propres) : elles partent ensemble, puis
# chaque sortie reçoit les mêmes vérifications qu'en file. bg_exec <nom> <arguments> :
# sortie dans $tmp/<nom>.log, code de sortie dans $tmp/<nom>.rc, durée dans $tmp/<nom>.dur.
bg_exec() {
  local name="$1"; shift
  ( s=$(date +%s); rc=0
    "$conf" "$@" >"$tmp/$name.log" 2>&1 || rc=$?
    echo "$rc" >"$tmp/$name.rc"; echo "$(( $(date +%s) - s ))" >"$tmp/$name.dur" ) &
}
rc_of() { cat "$tmp/$1.rc" 2>/dev/null || echo absent; }
# Échec attendu : seul un vrai code de sortie non nul compte ; un code absent (exécution
# qui n'a pas rendu la main) n'est jamais pris pour l'échec attendu.
rc_failed() { [[ "$(rc_of "$1")" =~ ^[1-9][0-9]*$ ]]; }
bg_exec exec-ok exec --openapi "$contract" --work-dir "$tmp/exec-ok" -- "$fake" --state-file="$tmp/state-ok.json"
bg_exec exec-head exec --openapi "$contract" --work-dir "$tmp/exec-head" -- "$fake" --serve-head --state-file="$tmp/state-head.json"
for only in CTR-1 CTR-1,CTR-2 AUT-7 PRV-1; do
  bg_exec "exec-only-$only" exec --only="$only" --openapi "$contract" --work-dir "$tmp/exec-only-$only" -- "$fake" --state-file="$tmp/state-only-$only.json"
done
bg_exec exec-only-aut8 exec --only=AUT-8 --openapi "$contract" --work-dir "$tmp/exec-only-aut8" -- "$fake" --state-file="$tmp/state-only-aut8.json"
bg_exec exec-only-aut8-w exec --only=AUT-8 --openapi "$contract" --work-dir "$tmp/exec-only-aut8-w" -- "$fake" --defect=issuer-pinned \
  --state-file="$tmp/state-only-aut8-w.json"
bg_exec exec-only-ctr3 exec --only=CTR-3 --openapi "$contract" --work-dir "$tmp/exec-only-ctr3" -- "$fake" --defect=me-401-detail-array \
  --state-file="$tmp/state-only-ctr3.json"
for bad in response-schema readyz-third-start-bad-schema; do
  bg_exec "exec-only-ctr1-$bad" exec --only=CTR-1 --openapi "$contract" --work-dir "$tmp/exec-only-ctr1-$bad" -- "$fake" --defect="$bad" \
    --state-file="$tmp/state-only-ctr1-$bad.json"
done
for case in PRV-1:metrics-off-pii PRV-1:metrics-off-oversized-pii PRV-1:metrics-off-truncated AUT-7:metrics-off-truncated; do
  id="${case%%:*}" bad="${case#*:}"
  bg_exec "exec-only-off-$id-$bad" exec --only="$id" --openapi "$contract" --work-dir "$tmp/exec-only-off-$id-$bad" -- "$fake" --defect="$bad" \
    --state-file="$tmp/state-only-off-$id-$bad.json"
done
bg_exec exec-only-pii exec --only=PRV-1 --openapi "$contract" --work-dir "$tmp/exec-only-pii" -- "$fake" --defect=pii-logged \
  --state-file="$tmp/state-only-pii.json"
bg_exec exec-only-aut7-pii exec --only=AUT-7 --openapi "$contract" --work-dir "$tmp/exec-only-aut7-pii" -- "$fake" --defect=pii-logged \
  --state-file="$tmp/state-only-aut7-pii.json"
# Profils (vérifiés dans leur section) : contrat sans notes en core, en core sur /auth/session ouvert, en full.
bg_exec exec-core exec --openapi "$tmp/core.yaml" --work-dir "$tmp/exec-core" -- "$fake" --no-notes --state-file="$tmp/state-core.json"
bg_exec exec-core-cors exec --openapi "$tmp/core.yaml" --work-dir "$tmp/exec-core-cors" -- "$fake" --no-notes --defect=session-cors-any \
  --state-file="$tmp/state-core-cors.json"
bg_exec exec-core-full exec --openapi "$tmp/core.yaml" --profile full --work-dir "$tmp/exec-core-full" -- "$fake" --no-notes \
  --state-file="$tmp/state-core-full.json"
wait
[[ "$(rc_of exec-ok)" == 0 ]] || { tail -60 "$tmp/exec-ok.log"; fail "CTR-4 : la suite est rouge sur le serveur factice conforme"; }
t_exec="$(cat "$tmp/exec-ok.dur")"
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
[[ "$(rc_of exec-head)" == 0 ]] || { grep '^FAIL' "$tmp/exec-head.log" | sed -n '1,5p'; fail "AUT-2 : un back conforme qui sert HEAD est refusé"; }
for only in CTR-1 CTR-1,CTR-2 AUT-7 PRV-1; do
  [[ "$(rc_of "exec-only-$only")" == 0 ]] || { tail -20 "$tmp/exec-only-$only.log"; fail "CTR-4 : sélection --only=$only rouge sur le conforme"; }
done
for bad in AUT-8 CTR-4 BOGUS-1; do # run cannot check these: refused, never an empty success
  rc=0; "$conf" run --base-url http://127.0.0.1:9 --issuer http://127.0.0.1:9/a --only="$bad" >"$tmp/run-only-bad.log" 2>&1 || rc=$?
  [[ "$rc" -eq 2 ]] || fail "CTR-4 : run --only=$bad accepté (code $rc)"
done
[[ "$(rc_of exec-only-aut8)" == 0 ]] && grep -q '^PASS AUT-8 ' "$tmp/exec-only-aut8.log" || fail "AUT-8 : exec --only=AUT-8 rouge ou vide sur le conforme"
rc_failed exec-only-aut8-w && grep -q '^FAIL AUT-8 ' "$tmp/exec-only-aut8-w.log" || fail "AUT-8 : exec --only=AUT-8 vert sur issuer-pinned"
# --only=CTR-3 valide aussi le schéma complet des erreurs des routes déclarées
rc_failed exec-only-ctr3 && grep -q '^FAIL CTR-3 errors-single-format' "$tmp/exec-only-ctr3.log" || fail "CTR-3 : exec --only=CTR-3 vert sur un 401 au détail mal typé"
for bad in response-schema readyz-third-start-bad-schema; do # --only=CTR-1 fait ses échanges et valide les sondes de chaque démarrage
  rc_failed "exec-only-ctr1-$bad" && grep -q '^FAIL CTR-1 ' "$tmp/exec-only-ctr1-$bad.log" || fail "CTR-1 : exec --only=CTR-1 vert sur $bad"
done
# --only=PRV-1 et --only=AUT-7 lisent aussi l'adresse des métriques désactivées, jusqu'au bout
for case in PRV-1:metrics-off-pii PRV-1:metrics-off-oversized-pii PRV-1:metrics-off-truncated AUT-7:metrics-off-truncated; do
  id="${case%%:*}" bad="${case#*:}"
  rc_failed "exec-only-off-$id-$bad" && grep -q "^FAIL $id metrics-without-" "$tmp/exec-only-off-$id-$bad.log" || fail "$id : --only=$id vert sur $bad (métriques désactivées)"
done
rc_failed exec-only-pii && grep -q '^FAIL PRV-1 ' "$tmp/exec-only-pii.log" || fail "PRV-1 : --only=PRV-1 vert sur un back qui journalise des données personnelles"
rc_failed exec-only-aut7-pii && grep -q '^FAIL AUT-7 log-without-personal-data' "$tmp/exec-only-aut7-pii.log" || fail "AUT-7 : --only=AUT-7 vert sur un back qui journalise des données personnelles"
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
# Exécutions lancées avec celles de la section CTR-4 (bg_exec).
[[ "$(rc_of exec-core)" == 0 ]] || { tail -40 "$tmp/exec-core.log"; fail "profils : factice sans notes rouge en core (profil déduit)"; }
grep -q '^CONFORMANCE_EXEC: ok profile=core' "$tmp/exec-core.log" || fail "profils : profil déduit du contrat sans notes ≠ core"
grep -q '^PASS SEC-1 auth-input-checked' "$tmp/exec-core.log" || fail "SEC-1 : entrées de la connexion non éprouvées en profil core"
# l'origine interdite est aussi éprouvée sur /auth/session authentifié en profil core
rc_failed exec-core-cors && grep -q '^FAIL SEC-4 cors-allow-list' "$tmp/exec-core-cors.log" || fail "SEC-4 : /auth/session ouvert à toute origine accepté en profil core"
rc_failed exec-core-full || fail "profils : factice sans notes vert en full"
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
run_witness() {
  local defect="${1%%:*}" want="${1#*:}" rc=0
  "$conf" exec --openapi "$contract" --work-dir "$tmp/w-$defect" -- "$fake" --defect="$defect" --state-file="$tmp/w-$defect.state" \
    >"$tmp/w-$defect.log" 2>&1 || rc=$?
  if [[ "$rc" -eq 0 ]]; then echo "vert" >"$tmp/w-$defect.res"
  elif grep -q "^FAIL $want " "$tmp/w-$defect.log"; then echo "ok" >"$tmp/w-$defect.res"
  else echo "autre" >"$tmp/w-$defect.res"; fi
}
# File glissante (xargs -P, compatible bash 3.2) : une variante part dès qu'une autre finit.
# AIC_STARTER_WITNESS_JOBS : nombre de variantes simultanées (défaut mesuré, voir la fiche).
witness_jobs="${AIC_STARTER_WITNESS_JOBS:-32}"
case "$witness_jobs" in ''|*[!0-9]*) fail "AIC_STARTER_WITNESS_JOBS=$witness_jobs : entier de 1 à 256 attendu" ;; esac
[[ "$witness_jobs" -ge 1 && "$witness_jobs" -le 256 ]] || fail "AIC_STARTER_WITNESS_JOBS=$witness_jobs : entier de 1 à 256 attendu"
declared=0
for w in $witnesses; do declared=$((declared + 1)); done
[[ "$declared" -ge 176 ]] || fail "témoins : $declared variantes déclarées, au moins 176 attendues (une variante a disparu de la liste)"
# Windows refuse d'effacer un journal que la suite tient ouvert : ces deux défauts n'y existent pas.
if on_windows; then
  for w in log-removed-at-stop:AUT-7 stderr-removed-at-stop:AUT-7; do
    [[ "$witnesses" == *" $w"* ]] || fail "témoins : $w absent de la liste"
    witnesses="${witnesses/ $w/}"; declared=$((declared - 1))
  done
fi
( export -f run_witness; export conf contract fake tmp
  printf '%s\n' $witnesses | xargs -n 1 -P "$witness_jobs" bash -c 'run_witness "$1"' _ ) \
  || fail "témoins : la file des variantes s'est arrêtée en erreur"
count=0
for f in "$tmp"/w-*.res; do [[ -f "$f" ]] && count=$((count + 1)); done
[[ "$count" -eq "$declared" ]] || fail "témoins : $count variantes jouées pour $declared déclarées (doublon dans la liste ou variante non jouée)"
bad=""
for w in $witnesses; do
  defect="${w%%:*}" want="${w#*:}"
  case "$(cat "$tmp/w-$defect.res" 2>/dev/null || echo absent)" in
    ok) ;;
    vert) bad="$bad ; $defect : la suite reste verte" ;;
    *) tail -30 "$tmp/w-$defect.log"; bad="$bad ; $defect : rouge, mais sans échec sous $want" ;;
  esac
done
[[ -z "$bad" ]] || fail "témoins${bad# ;}"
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
if command -v docker >/dev/null 2>&1 && [[ "$(docker info --format '{{.OSType}}' 2>/dev/null)" == linux ]] && docker compose version >/dev/null 2>&1; then has_docker=1; fi
if [[ "$require" == 1 || "${AIC_STARTER_LIVE:-0}" == 1 ]]; then
  [[ "$has_docker" -eq 1 ]] || fail "prérequis absent : Docker avec Compose v2 (volet conteneur demandé)"
  docker_project="$proj"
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
  # Par localhost, comme le navigateur : le fournisseur d'identité publie ses adresses
  # sous http://localhost:<port> (--hostname de infra/compose.yaml), formulaire de
  # connexion compris, et ses cookies de session ne suivent pas vers un autre hôte.
  kc="http://localhost:$idp_port/realms/app/protocol/openid-connect"
  redirect="http://localhost:8000/auth/callback"
  pkce_tokens() { # <utilisateur> <mot de passe> : affiche la réponse du point de jetons
    local jar="$tmp/kc-$1.jar" verifier challenge page action loc code tokens payload
    verifier="$(openssl rand -hex 32)"
    challenge="$(printf '%s' "$verifier" | openssl dgst -sha256 -binary | openssl base64 -A | tr '+/' '-_' | tr -d '=')"
    page="$(curl -fsS -c "$jar" -b "$jar" -G "$kc/auth" --data-urlencode response_type=code --data-urlencode client_id=app \
      --data-urlencode "redirect_uri=$redirect" --data-urlencode scope=openid --data-urlencode state=s1 --data-urlencode nonce=n1 \
      --data-urlencode "code_challenge=$challenge" --data-urlencode code_challenge_method=S256)" || return 1
    action="$(grep -o 'action="[^"]*"' <<<"$page" | sed -n 1p | sed 's/^action="//; s/"$//; s/&amp;/\&/g')"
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
  "$conf_dir/bin/conformance" lint --openapi "$contract" | grep '^LINT: ok profile=full' >/dev/null \
    || fail "suite : le binaire construit par Docker ne fonctionne pas sur ce poste"
  make -C "$conf_dir" test GO=no-go-toolchain-here >"$tmp/docker-test.log" 2>&1 \
    || { tail -20 "$tmp/docker-test.log"; fail "suite : tests de la suite dans l'image Go figée échoués"; }
  grep -q 'testing in golang:' "$tmp/docker-test.log" && grep -q '^ok' "$tmp/docker-test.log" \
    || fail "suite : make test sans Go local n'a pas emprunté le repli Docker"
  ok "suite construite et testée sans Go local, dans l'image figée, et exécutable sur ce poste"
else
  ok "IdP : royaume vérifié hors ligne (démarrage réel avec AIC_STARTER_LIVE=1)"
fi

if [[ "$has_docker" -eq 1 ]]; then
  echo "═══ make check du projet rendu : contrat linté ═══"
  # Le rendu porte le vrai back Go (core/starter-go-api), dont make check démarre
  # PostgreSQL : un port libre, pour ne pas heurter un autre projet du poste.
  pg_port="$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')"
  docker_project="$proj"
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
else
  echo "⏭️  make check du rendu sauté : il démarre PostgreSQL par Docker (cible infra-db de starter.mk), absent ici"
fi

if [[ -n "$docker_project" ]]; then
  docker_teardown
  left="$(docker_leftovers)"
  [[ -z "$left" ]] || fail "Docker : le test laisse derrière lui $(printf '%s\n' "$left" | wc -l | tr -d ' ') conteneur(s), réseau(x) ou volume(s) du projet rendu : $(printf '%s' "$left" | tr '\n' ' ')"
  ok "Docker : conteneurs, réseau et volumes du projet rendu retirés"
fi
grep '^TIMING ' "$tmp/exec-ok.log" | sed 's/^/  ⏱  /'
echo "✅ test-starter-api-contract : contrat, suite de conformité, émetteur et fournisseur d'identité prouvés (exec ${t_exec}s)"
