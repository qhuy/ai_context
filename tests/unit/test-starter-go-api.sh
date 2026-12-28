#!/bin/bash
# test-starter-go-api.sh — core/starter-go-api (lot 3 du cahier « socles
# techniques ») : le socle back Go rendu par `copier copy` (back_tech=go,
# starter_code=true), exigence par exigence.
#
# Volet hors ligne (Go, copier, make, jq, yq ; modules Go téléchargés au besoin) :
#   Pile (§ 7), contenu minimal, ARC-1 (structure du preset), ARC-2 et ARC-3
#   (contrôles statiques et leurs témoins), SEC-2 (SQL concaténé, témoin), REU-1
#   (briques uniques), MNT-1 (make lint sans avertissement), MNT-2 (versions
#   figées, verrouillage, Dependabot), MNT-3 et MOD-1 (README), SEC-8 (chaque
#   preuve de docs/security-baseline.md existe), EXP-1 (Dockerfile, guide,
#   variables), compatibilité Copier du nouveau fichier docs/security-baseline.md.
# Volet réel (AIC_STARTER_LIVE=1, Docker) : make check vert sur un rendu neuf
#   (QLT-1 : formatage, analyse, frontières, tests unitaires et d'intégration sur
#   PostgreSQL, couverture, construction, image, vulnérabilités, conformité CTR-4),
#   make dev (connexion réelle par Keycloak, note créée par la session web), CTR-4
#   (suite en mode run contre le back de make dev), DAT-1 (make migrate deux fois), témoins QLT-2 (seuil de couverture), SEC-6
#   (dépendance vulnérable), SEC-5 (secret planté), remove-example (back seul puis
#   paire, profil core, témoin CONFORMANCE_PROFILE=full rouge), MOD-1 (procédure
#   d'ajout de domaine du README exécutée).
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un prérequis absent fait échouer le test.
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents audit=live

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
gq() { grep "$@" >/dev/null; }

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
for bin in copier go make jq yq git; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "⏭️  test-starter-go-api SKIP ($bin absent)"; exit 0
  fi
done
live="${AIC_STARTER_LIVE:-0}"
has_docker=0
if command -v docker >/dev/null 2>&1 && [[ "$(docker info --format '{{.OSType}}' 2>/dev/null)" == linux ]] && docker compose version >/dev/null 2>&1; then has_docker=1; fi
[[ "$live" != 1 || "$has_docker" -eq 1 ]] || fail "AIC_STARTER_LIVE=1 demande Docker avec Compose v2"
[[ "$require" != 1 || "$has_docker" -eq 1 ]] || fail "prérequis absent : Docker (AIC_STARTER_REQUIRE_TOOLS=1)"

unset DATABASE_URL TEST_DATABASE_URL COMPOSE_PROJECT_NAME POSTGRES_PORT
# Les commits de ce test ne lancent pas la maintenance automatique de git : elle
# recompacte les objets pendant que copier clone le dépôt (échec « failed to copy file »).
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-go.XXXXXX")"
live_projects=()
cleanup() {
  local p
  for p in ${live_projects[@]+"${live_projects[@]}"}; do
    docker compose -p "$(make -s -C "$p" compose-project 2>/dev/null)" --env-file "$p/.env" -f "$p/infra/compose.yaml" down -v >/dev/null 2>&1 || true
    docker image rm -f "$(basename "$p")-api:local" "$(basename "$p")-api-toolchain" >/dev/null 2>&1 || true
    docker rm -f "$(basename "$p")-api-toolchain-dev" >/dev/null 2>&1 || true
  done
  chmod -R u+w "$tmp" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"
tpl_go="$repo_root/template/apps/{% if back_tech == 'go' %}api{% endif %}"
render() { # <nom> [clé=valeur...]
  local name="$1"; shift
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="$name" --data back_tech=go --data starter_code=true \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.render.log" 2>&1 \
    || { sed -n '1,30p' "$tmp/$name.render.log"; fail "$name : rendu copier échoué"; }
}
render go-alone front_tech=none
p="$tmp/go-alone"
api="$p/apps/api"

echo "═══ Contenu minimal et ARC-1 : structure du preset tech-go.md ═══"
# Fichiers rendus = fichiers du dossier de la techno (README.md.jinja rendu en README.md).
want="$( (cd "$tpl_go" && find . -type f) | sed -e 's#^\./##' -e 's#\.jinja$##' | sort | tr '\n' ' ')"
got="$( (cd "$api" && find . -type f -not -name openapi.yaml) | sed 's#^\./##' | sort | tr '\n' ' ')"
[[ "$got" == "$want" ]] || fail "apps/api ne contient pas exactement le socle :
  obtenu  : $got
  attendu : $want"
cmp -s "$api/openapi.yaml" "$repo_root/template/apps/api/openapi.yaml" || fail "le contrat rendu diverge du contrat commun du lot 2"
rules="$p/.ai/rules/tech-go.md"
[[ -f "$rules" ]] || fail "preset tech-go.md absent du rendu"
# Section « Structure des dossiers » du preset : chaque entrée existe, rien d'autre au premier niveau.
sed -n '/^## Structure des dossiers/,/^## /p' "$rules" > "$tmp/structure.md"
for entry in 'cmd/<binaire>/main.go' 'internal/<domaine>/' 'service.go' 'store.go' 'postgres.go' 'http.go' 'internal/auth/' 'internal/platform/' 'migrations/' 'pkg/'; do
  gq -F "\`$entry\`" "$tmp/structure.md" || fail "ARC-1 : le preset ne nomme plus $entry (structure à revoir)"
done
top="$( (cd "$api" && find . -mindepth 1 -maxdepth 1 -type d) | sed 's#^\./##' | sort | tr '\n' ' ')"
[[ "$top" == "cmd internal migrations " ]] || fail "ARC-1 : dossiers de premier niveau « $top », attendu « cmd internal migrations »"
[[ "$( (cd "$api/cmd" && ls) | tr '\n' ' ')" == "api " && -f "$api/cmd/api/main.go" ]] || fail "ARC-1 : cmd/<binaire>/main.go unique attendu"
[[ ! -e "$api/pkg" ]] || fail "ARC-1 : pkg/ interdit"
domains=""
for d in "$api"/internal/*/; do
  name="$(basename "$d")"
  case "$name" in auth|platform) continue ;; esac
  domains="$domains $name"
  for f in service.go store.go postgres.go http.go; do
    [[ -f "$d/$f" ]] || fail "ARC-1 : domaine $name sans $f"
  done
  ls "$d"/*_test.go >/dev/null 2>&1 || fail "ARC-4 : domaine $name sans test"
done
[[ "$domains" == " notes users" ]] || fail "ARC-1 : domaines « $domains », attendu notes et users"
ls "$api"/migrations/*.sql >/dev/null 2>&1 || fail "ARC-1 : migrations/ sans script SQL"
# Briques du contenu minimal (§ 7), chacune à son endroit.
brick() { gq -E "$2" "$api/$1" || fail "contenu minimal : $3 absent de $1"; }
brick internal/platform/config/config.go 'func Load\(' "configuration validée au démarrage"
brick internal/platform/web/server.go 'ReadHeaderTimeout' "serveur avec délais"
brick internal/platform/web/server.go 'Shutdown\(' "arrêt propre"
brick internal/platform/web/middleware.go 'func requestID\(' "middleware identifiant de requête"
brick internal/platform/web/middleware.go 'func accessLog\(' "middleware journal"
brick internal/platform/web/middleware.go 'func recoverPanic\(' "middleware reprise sur erreur"
brick internal/platform/web/middleware.go 'func securityHeaders\(' "middleware en-têtes de sécurité"
brick internal/platform/web/middleware.go 'func cors\(' "middleware CORS"
brick internal/platform/web/middleware.go 'func bodyLimit\(' "middleware taille de corps"
brick internal/platform/web/ratelimit.go 'func \(l \*Limiter\) Limit\(' "limitation de débit"
brick internal/platform/problem/problem.go 'application/problem\+json' "réponses d'erreur unifiées"
brick internal/auth/guard.go 'func \(g \*Guard\) Protect\(' "authentification et droits"
brick cmd/api/main.go '"/healthz"' "santé"
brick cmd/api/main.go '"/readyz"' "disponibilité"
brick migrations/migrations.go 'goose' "migrations"
brick Dockerfile 'distroless' "Dockerfile"
ok "apps/api = exactement le socle ; dossiers du preset (cmd/api, internal/<domaine> à quatre fichiers, auth, platform, migrations, sans pkg/) ; seize briques du contenu minimal"

echo "═══ Pile (§ 7) et MNT-2 : outils imposés, versions figées ═══"
for mod in github.com/jackc/pgx/v5 github.com/golang-jwt/jwt/v5 github.com/pressly/goose/v3; do
  gq -E "^	$mod v[0-9]" "$api/go.mod" || fail "pile : $mod absent de go.mod"
done
for tool in github.com/sqlc-dev/sqlc/cmd/sqlc github.com/golangci/golangci-lint/v2/cmd/golangci-lint golang.org/x/vuln/cmd/govulncheck; do
  sed -n '/^tool (/,/^)/p' "$api/go.mod" | gq -F "$tool" || fail "pile : outil $tool non figé par la directive tool de go.mod"
done
for heavy in github.com/gin-gonic github.com/labstack/echo github.com/gofiber gorm.io github.com/go-chi; do
  ( cd "$api" && go list -deps ./cmd/api 2>/dev/null ) | gq -F "$heavy" && fail "pile : dépendance $heavy (cadre ou ORM) dans le binaire"
done
gq -E '^toolchain go1\.[0-9]+\.[0-9]+$' "$api/go.mod" || fail "MNT-2 : toolchain Go non figée"
[[ -s "$api/go.sum" ]] || fail "MNT-2 : go.sum absent"
gq 'log/slog' "$api/internal/platform/logging/logging.go" || fail "pile : journaux sans log/slog"
gq 'CGO_ENABLED=0' "$api/Dockerfile" || fail "pile : binaire non statique"
grep -hE '^FROM |^COPY --from=[^ ]+:' "$api/Dockerfile" "$api/Dockerfile.toolchain" | gq -vE '@sha256:[0-9a-f]{64}' && fail "MNT-2 : image non figée par empreinte"
gq -F 'package-ecosystem: gomod' "$p/.github/dependabot.yml" || fail "MNT-2 : Dependabot ne suit pas go.mod"
gq -F 'package-ecosystem: docker' "$p/.github/dependabot.yml" || fail "MNT-2 : Dependabot ne suit pas le Dockerfile"
( cd "$api" && go mod verify >/dev/null ) || fail "MNT-2 : go mod verify en échec"
ok "net/http + pgx + sqlc + goose + slog + golang-jwt, outils figés (tool), toolchain, go.sum vérifié, images par empreinte, Dependabot gomod et docker"

echo "═══ REU-1 : briques transverses uniques ═══"
unique() { # <motif> <fichier attendu> <brique>
  local files; files="$(cd "$api" && grep -rlE "$1" --include='*.go' cmd internal migrations | grep -v '_test\.go$' | sort | tr '\n' ' ')"
  [[ "$files" == "$2 " ]] || fail "REU-1 : $3 écrite ailleurs que dans $2 : $files"
}
unique 'application/problem\+json' internal/platform/problem/problem.go "réponse d'erreur"
unique 'func Encode\(c Cursor\)|RawURLEncoding\.EncodeToString\(raw\)' internal/platform/page/page.go "pagination"
unique 'DisallowUnknownFields|func Decode\(w http' internal/platform/input/input.go "validation d'entrée"
unique '\.Begin\(ctx\)' internal/platform/db/db.go "transaction"
ok "erreurs, pagination, validation et transaction : une implémentation chacune dans internal/platform"

echo "═══ MNT-1, ARC-2, ARC-3, SEC-2 : make lint et ses témoins ═══"
make -s -C "$api" lint >"$tmp/lint.log" 2>&1 || { tail -30 "$tmp/lint.log"; fail "MNT-1 : make lint rouge sur un rendu neuf"; }
gq -E '^0 issues\.$' "$tmp/lint.log" || fail "MNT-1 : golangci-lint n'a pas rendu « 0 issues »"
# Deux projets Go vérifiés en même temps sur un poste : le second attend, il n'échoue pas.
( cd "$api" && make -s lint ) >"$tmp/lint-a.log" 2>&1 & lint_a=$!
make -s -C "$api" lint >"$tmp/lint-b.log" 2>&1 || { tail -5 "$tmp/lint-b.log"; fail "MNT-1 : make lint échoue quand un autre tourne"; }
wait "$lint_a" || { tail -5 "$tmp/lint-a.log"; fail "MNT-1 : make lint échoue quand un autre tourne"; }
# witness <nom> <fichier> <import ajouté ou -> <ligne ajoutée> <motif attendu dans l'échec>
witness() {
  local f="$api/$2"
  cp "$f" "$tmp/witness.bak"
  if [[ "$3" != - ]]; then
    IMPORT="$3" perl -0pi -e 's/^import \(\n/import (\n\t"$ENV{IMPORT}"\n/m' "$f"
  fi
  printf '%s\n' "$4" >> "$f"
  gofmt -w "$f" # the witness must reach its own check, not gofmt
  ( cd "$api" && go build ./... ) >"$tmp/witness-build-$1.log" 2>&1 || { cp "$tmp/witness.bak" "$f"; cat "$tmp/witness-build-$1.log"; fail "témoin $1 : le code planté doit compiler"; }
  if make -s -C "$api" lint >"$tmp/witness-$1.log" 2>&1; then cp "$tmp/witness.bak" "$f"; fail "témoin $1 : make lint reste vert"; fi
  gq -E "$5" "$tmp/witness-$1.log" || { cp "$tmp/witness.bak" "$f"; tail -20 "$tmp/witness-$1.log"; fail "témoin $1 : échec attendu sur « $5 »"; }
  cp "$tmp/witness.bak" "$f"
}
witness domain-import internal/users/service.go api/internal/notes 'var _ = notes.NewService' 'imports another domain'
witness mutable-global internal/notes/service.go - $'// DefaultLimit is a mutable global (witness).\nvar DefaultLimit = 20' 'gochecknoglobals'
witness sql-concat internal/notes/postgres.go - $'// Purge builds its SQL by concatenation (witness).\n''func (p *Postgres) Purge(ctx context.Context, id string) error { _, err := p.q.db.Exec(ctx, "DELETE FROM notes WHERE id = '"'"'"+id+"'"'"'"); return err }' 'SQL text that is not a constant'
witness service-http internal/notes/service.go net/http 'var _ = http.StatusOK' 'service.go imports net/http'
witness handler-pgx internal/notes/http.go github.com/jackc/pgx/v5 'var _ = pgx.ErrNoRows' 'http.go imports github.com/jackc/pgx'
make -s -C "$api" lint >/dev/null 2>&1 || fail "les témoins n'ont pas été retirés proprement"
ok "make lint : 0 avertissement ; témoins qui compilent, tous détectés : import entre domaines (ARC-2), variable globale (ARC-3), SQL concaténé (SEC-2), service qui touche net/http, handler qui touche pgx"

echo "═══ Tests sans base : unitaires, intégration annoncée sautée ═══"
( cd "$api" && go test -count=1 ./... ) >"$tmp/unit.log" 2>&1 || { tail -30 "$tmp/unit.log"; fail "tests unitaires rouges"; }
( cd "$api" && REQUIRE_DB=1 go test -count=1 ./internal/users/... ) >"$tmp/require-db.log" 2>&1 \
  && fail "DAT-2 : REQUIRE_DB=1 sans base doit échouer, pas sauter"
gq 'TEST_DATABASE_URL is required' "$tmp/require-db.log" || fail "DAT-2 : message d'absence de base attendu"
ok "go test vert hors base ; REQUIRE_DB=1 (posé par make test) refuse de sauter les tests d'intégration"

echo "═══ SEC-8 : docs/security-baseline.md, chaque preuve existe ═══"
# Les exigences de niveau 2 de l'OWASP ASVS 4.0.3 (colonne L2 non vide des
# chapitres V1 à V14, https://github.com/OWASP/ASVS/tree/v4.0.3/4.0/en ; les
# numéros supprimés en 4.0.3, comme V1.4.2 ou V14.3.1, n'y figurent pas) : le
# document doit les porter toutes, chacune une fois.
asvs_l2="
  V1.1.1 V1.1.2 V1.1.3 V1.1.4 V1.1.5 V1.1.6 V1.1.7 V1.2.1 V1.2.2 V1.2.3 V1.2.4 V1.4.1 V1.4.4 V1.4.5 V1.5.1 V1.5.2 V1.5.3 V1.5.4 V1.6.1 V1.6.2 V1.6.3 V1.6.4 V1.7.1 V1.7.2 V1.8.1 V1.8.2 V1.9.1 V1.9.2 V1.10.1 V1.11.1 V1.11.2 V1.12.2 V1.14.1 V1.14.2 V1.14.3 V1.14.4 V1.14.5 V1.14.6
  V2.1.1 V2.1.2 V2.1.3 V2.1.4 V2.1.5 V2.1.6 V2.1.7 V2.1.8 V2.1.9 V2.1.10 V2.1.11 V2.1.12 V2.2.1 V2.2.2 V2.2.3 V2.3.1 V2.3.2 V2.3.3 V2.4.1 V2.4.2 V2.4.3 V2.4.4 V2.4.5 V2.5.1 V2.5.2 V2.5.3 V2.5.4 V2.5.5 V2.5.6 V2.5.7 V2.6.1 V2.6.2 V2.6.3 V2.7.1 V2.7.2 V2.7.3 V2.7.4 V2.7.5 V2.7.6 V2.8.1 V2.8.2 V2.8.3 V2.8.4 V2.8.5 V2.8.6 V2.8.7 V2.9.1 V2.9.2 V2.9.3 V2.10.1 V2.10.2 V2.10.3 V2.10.4
  V3.1.1 V3.2.1 V3.2.2 V3.2.3 V3.2.4 V3.3.1 V3.3.2 V3.3.3 V3.3.4 V3.4.1 V3.4.2 V3.4.3 V3.4.4 V3.4.5 V3.5.1 V3.5.2 V3.5.3 V3.7.1
  V4.1.1 V4.1.2 V4.1.3 V4.1.5 V4.2.1 V4.2.2 V4.3.1 V4.3.2 V4.3.3
  V5.1.1 V5.1.2 V5.1.3 V5.1.4 V5.1.5 V5.2.1 V5.2.2 V5.2.3 V5.2.4 V5.2.5 V5.2.6 V5.2.7 V5.2.8 V5.3.1 V5.3.2 V5.3.3 V5.3.4 V5.3.5 V5.3.6 V5.3.7 V5.3.8 V5.3.9 V5.3.10 V5.4.1 V5.4.2 V5.4.3 V5.5.1 V5.5.2 V5.5.3 V5.5.4
  V6.1.1 V6.1.2 V6.1.3 V6.2.1 V6.2.2 V6.2.3 V6.2.4 V6.2.5 V6.2.6 V6.3.1 V6.3.2 V6.4.1 V6.4.2
  V7.1.1 V7.1.2 V7.1.3 V7.1.4 V7.2.1 V7.2.2 V7.3.1 V7.3.3 V7.3.4 V7.4.1 V7.4.2 V7.4.3
  V8.1.1 V8.1.2 V8.1.3 V8.1.4 V8.2.1 V8.2.2 V8.2.3 V8.3.1 V8.3.2 V8.3.3 V8.3.4 V8.3.5 V8.3.6 V8.3.7 V8.3.8
  V9.1.1 V9.1.2 V9.1.3 V9.2.1 V9.2.2 V9.2.3 V9.2.4
  V10.2.1 V10.2.2 V10.3.1 V10.3.2 V10.3.3
  V11.1.1 V11.1.2 V11.1.3 V11.1.4 V11.1.5 V11.1.6 V11.1.7 V11.1.8
  V12.1.1 V12.1.2 V12.1.3 V12.2.1 V12.3.1 V12.3.2 V12.3.3 V12.3.4 V12.3.5 V12.3.6 V12.4.1 V12.4.2 V12.5.1 V12.5.2 V12.6.1
  V13.1.1 V13.1.3 V13.1.4 V13.1.5 V13.2.1 V13.2.2 V13.2.3 V13.2.5 V13.2.6 V13.3.1 V13.3.2 V13.4.1 V13.4.2
  V14.1.1 V14.1.2 V14.1.3 V14.1.4 V14.2.1 V14.2.2 V14.2.3 V14.2.4 V14.2.5 V14.2.6 V14.3.2 V14.3.3 V14.4.1 V14.4.2 V14.4.3 V14.4.4 V14.4.5 V14.4.6 V14.4.7 V14.5.1 V14.5.2 V14.5.3 V14.5.4
"
check_baseline() { # <projet> <mention>
  local doc="$1/docs/security-baseline.md" rows=0 line proofs proof file fn cid cname
  [[ -f "$doc" ]] || fail "SEC-8 : docs/security-baseline.md absent"
  while IFS= read -r line; do
    rows=$((rows + 1))
    proofs="$(cut -d'|' -f4 <<<"$line")"
    if gq -F "$2" <<<"$proofs"; then continue; fi
    gq '`' <<<"$proofs" || fail "SEC-8 : ligne sans preuve ni mention « $2 » : $line"
    while IFS= read -r proof; do
      case "$proof" in
        apps/api/*::*)
          file="${proof%%::*}"; fn="${proof##*::}"
          gq -E "^func $fn\(" "$1/$file" || fail "SEC-8 : test introuvable : $proof" ;;
        conformance\ *)
          read -r _ cid cname <<<"$proof"
          gq -E "\"$cname\"|\"${cname#token-}\"" "$1"/infra/conformance/*.go || fail "SEC-8 : cas de conformité introuvable : $proof"
          gq -F "\"$cid\"" "$1"/infra/conformance/*.go || fail "SEC-8 : exigence de conformité introuvable : $proof" ;;
        make\ *)
          gq -E "^${proof#make }:" "$1/apps/api/Makefile" || fail "SEC-8 : cible introuvable : $proof" ;;
        *) fail "SEC-8 : preuve illisible : $proof" ;;
      esac
    done < <(grep -oE '`[^`]+`' <<<"$proofs" | tr -d '`')
  done < <(grep -E '^\| V[0-9]+\.' "$doc")
  local want got
  want="$(tr -s ' \n' '\n\n' <<<"$asvs_l2" | grep . | sort)"
  got="$(grep -E '^\| V[0-9]+\.' "$doc" | cut -d'|' -f2 | grep -oE 'V[0-9]+\.[0-9]+\.[0-9]+' | sort)"
  [[ "$(uniq -d <<<"$got")" == "" ]] || fail "SEC-8 : exigences présentes deux fois : $(uniq -d <<<"$got" | tr '\n' ' ')"
  [[ "$got" == "$want" ]] || fail "SEC-8 : exigences de niveau 2 manquantes ($(comm -23 <(echo "$want") <(echo "$got") | tr '\n' ' ')) ou en trop ($(comm -13 <(echo "$want") <(echo "$got") | tr '\n' ' '))"
  wc -l <<<"$got" | tr -d ' '
}
# Après make remove-example : aucune preuve tirée de l'exemple (ses tests, ou un
# cas de conformité du seul profil complet) ne reste dans le référentiel.
check_baseline_core() { # <projet> <mention>
  local doc="$1/docs/security-baseline.md" full
  check_baseline "$1" "$2" >/dev/null
  gq -F 'internal/notes' "$doc" && fail "SEC-8 : après remove-example, le référentiel cite encore les tests de l'exemple"
  full="$(sed -n 's/.*name: "\([^"]*\)", fullOnly: true.*/\1/p' "$1"/infra/conformance/*.go | paste -sd'|' -)"
  [[ -n "$full" ]] || fail "SEC-8 : cas du profil complet introuvables dans la suite"
  gq -E "\`conformance [A-Z0-9-]+ ($full)\`" "$doc" && fail "SEC-8 : après remove-example, le référentiel cite un cas du seul profil complet"
  return 0
}
n_fr="$(check_baseline "$p" 'à la charge du projet')"
render go-en front_tech=none commit_language=en
n_en="$(check_baseline "$tmp/go-en" "project's responsibility")"
[[ "$n_fr" == "$n_en" ]] || fail "SEC-8 : versions française ($n_fr) et anglaise ($n_en) différentes"
gq 'Ajouter une feature' "$api/README.md" && gq 'Adding a feature' "$tmp/go-en/apps/api/README.md" || fail "D12 : README du socle non rendu dans la langue du projet"
[[ "$n_fr" == 259 ]] || fail "SEC-8 : $n_fr exigences au lieu de 259"
ok "SEC-8 : les $n_fr exigences ASVS 4.0.3 de niveau 2, chacune une fois, avec un test, un cas de conformité ou une cible existants, ou « à la charge du projet » et sa raison (FR et EN)"

echo "═══ MNT-3, MOD-1, EXP-1 : README, procédure d'ajout, déploiement, variables ═══"
for section in '## Démarrer' '## Structure' '## Ajouter une feature' '## Variables' '## Déployer' "## Retirer l'exemple"; do
  gq -F "$section" "$api/README.md" || fail "MNT-3 : section « $section » absente du README du socle"
done
steps="$(sed -n '/^## Ajouter une feature/,/^## /p' "$api/README.md" | grep -cE '^[0-9]+\. ')"
lines="$(sed -n '/^## Ajouter une feature/,/^## /p' "$api/README.md" | wc -l | tr -d ' ')"
[[ "$steps" -ge 5 && "$lines" -le 60 ]] || fail "MOD-1 : procédure d'ajout de domaine ($steps étapes, $lines lignes ; une page au plus)"
for var in DATABASE_URL OIDC_ISSUER OIDC_AUDIENCE OIDC_CLIENT_ID PORT PUBLIC_BASE_URL WEB_APP_URL CORS_ALLOWED_ORIGINS METRICS_ENABLED METRICS_ADDR; do
  gq -E "^#? ?$var=" "$p/.env.example" || fail "EXP-1 : $var non documentée dans .env.example"
  gq -F "\`$var\`" "$api/README.md" || fail "EXP-1 : $var absente du tableau des variables du README"
done
gq -iE 'Cloud Run|Fly\.io' "$api/README.md" || fail "EXP-1 : guide de déploiement à l'usage absent"
grep -E '=' "$p/.env.example" | grep -viE 'dev-only-|^#|=$|localhost|127\.0\.0\.1|=app$|=app-api$|=true$|=info$|=[0-9]+$|admin$' \
  && fail "SEC-5 : valeur qui n'est pas de développement dans .env.example"
ok "README : six sections ; ajout de domaine en $steps étapes ($lines lignes) ; dix variables documentées ; guide de déploiement ; .env.example sans valeur réelle"

echo "═══ Compatibilité : docs/security-baseline.md généré une fois ═══"
tplrepo="$tmp/tplrepo"
mkdir -p "$tplrepo" && cp -R "$src/copier.yml" "$src/template" "$tplrepo/"
gitc() { git -C "$tplrepo" -c user.email=t@t -c user.name=t "$@"; }
gitc init -q && gitc add -A && gitc commit -qm v1 && gitc tag v998.0.0
copier copy --defaults --trust --vcs-ref=v998.0.0 --data project_name=upd --data back_tech=go --data front_tech=none \
  --data starter_code=true "$tplrepo" "$tmp/upd" >"$tmp/upd.log" 2>&1 || { tail -20 "$tmp/upd.log"; fail "compatibilité : rendu v998 échoué"; }
( cd "$tmp/upd" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
printf '\nLigne ajoutée par le projet.\n' >> "$tmp/upd/docs/security-baseline.md"
rm "$tmp/upd/apps/api/README.md"
( cd "$tmp/upd" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "projet" )
printf '\n<!-- v999 -->\n' >> "$tplrepo/template/docs/security-baseline.md.jinja"
gitc commit -qam v2 && gitc tag v999.0.0
( cd "$tmp/upd" && copier update --defaults --trust --vcs-ref=v999.0.0 ) >"$tmp/upd2.log" 2>&1 || { tail -20 "$tmp/upd2.log"; fail "compatibilité : copier update échoué"; }
gq 'Ligne ajoutée par le projet' "$tmp/upd/docs/security-baseline.md" || fail "compatibilité : docs/security-baseline.md réécrit par copier update"
gq 'v999' "$tmp/upd/docs/security-baseline.md" && fail "compatibilité : docs/security-baseline.md mis à jour par le gabarit (génération unique, D2)"
[[ ! -e "$tmp/upd/apps/api/README.md" ]] || fail "compatibilité : README du socle supprimé puis recréé"
[[ -z "$(cd "$tmp/upd" && find . -name '*.rej')" ]] || fail "compatibilité : .rej produit"
ok "copier update : référentiel modifié intact, fichier supprimé non recréé, aucun .rej"

if [[ "$live" != 1 ]]; then
  echo "  ⏭️  volet réel sauté (AIC_STARTER_LIVE=1 et Docker : make check, migrations, remove-example, témoins SEC-5, SEC-6, QLT-2, MOD-1)"
  echo "✅ test-starter-go-api PASS (hors ligne)"
  exit 0
fi

# ─── Volet réel ───
# nogo_path : un PATH sans go ni gofmt (les autres outils de leurs dossiers restent).
nogo_path() {
  local bin="$tmp/nogo-bin" dir out="" f
  mkdir -p "$bin"
  IFS=: read -r -a dirs <<<"$PATH"
  for dir in "${dirs[@]}"; do
    if [[ -x "$dir/go" || -x "$dir/gofmt" ]]; then
      for f in "$dir"/*; do
        case "$(basename "$f")" in go|gofmt) ;; *) [[ -e "$bin/$(basename "$f")" ]] || ln -s "$f" "$bin/" ;; esac
      done
    else
      out="$out:$dir"
    fi
  done
  printf '%s%s' "$bin" "$out"
}
free_port() { python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])'; }
isolate() { # <projet> : ports et projet Compose propres à ce test
  local proj="$1" port; port="$(free_port)"
  sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$port/" -e "s/localhost:5432/localhost:$port/g" "$proj/.env.example" > "$proj/.env"
  printf 'COMPOSE_PROJECT_NAME=%s\n' "aic-go-$(basename "$proj")-$$" >> "$proj/.env"
  ( cd "$proj" && git init -q && printf '%s\n' '.env' >> .gitignore && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
  live_projects+=("$proj")
}

echo "═══ QLT-1 / CTR-4 : make check sur un rendu neuf ═══"
isolate "$p"
# PRF-1 : le démarrage se compare à la version de base, tour à tour sur cette
# machine. La CI de la matrice fournit PERF_BASELINE_BIN (back de la version de
# base) ; sinon le binaire de ce même rendu sert de base, pour éprouver le chemin.
if [[ -z "${PERF_BASELINE_BIN:-}" ]]; then
  ( cd "$api" && CGO_ENABLED=0 go build -o "$tmp/api-base" ./cmd/api ) >"$tmp/base-build.log" 2>&1 || { cat "$tmp/base-build.log"; fail "PRF-1 : binaire de base non construit"; }
  export PERF_BASELINE_BIN="$tmp/api-base"
fi
began=$(date +%s)
make -C "$p" check >"$tmp/check.log" 2>&1 || { tail -60 "$tmp/check.log"; fail "QLT-1 : make check rouge sur un rendu neuf"; }
gq 'base_ready_s=' "$api/bin/perf-start.txt" || fail "PRF-1 : démarrage non comparé à la version de base"
t_check=$(( $(date +%s) - began ))
for want in 'gofmt -l|gofmt: files' 'golangci-lint run' 'TestArchitecture' 'go test -race' 'coverage of internal/auth and the domains' \
  'build: static binary bin/api, identical on two builds' 'PRF-3: arch=' 'govulncheck' 'VERDICT CTR-4 pass' 'CONFORMANCE_EXEC: ok profile=full' 'PRF-1: '; do
  gq -E "$want" "$tmp/check.log" || fail "QLT-1 : make check n'a pas couvert « $want »"
done
cover="$(grep -oE 'coverage of internal/auth and the domains: [0-9.]+' "$tmp/check.log" | grep -oE '[0-9.]+$')"
perf_image="$(cat "$api/bin/perf-image.txt")"; perf_start="$(tr '\n' ' ' < "$api/bin/perf-start.txt")"
ok "make check vert en ${t_check}s : lint, tests -race sur PostgreSQL (couverture $cover %), build reproductible, image, govulncheck, conformité full"
echo "  PRF-1 : $perf_start ; PRF-3 : $perf_image"

echo "═══ Principe 5 : make check sans Go sur le poste ═══"
nogo="$(nogo_path)"
PATH="$nogo" command -v go >/dev/null && fail "principe 5 : le PATH de l'essai contient encore go"
render go-nogo front_tech=none
isolate "$tmp/go-nogo"
# PRF-1 dans le conteneur : un back de base Linux, de la plateforme du conteneur,
# monté par le Makefile ; la comparaison doit avoir lieu là aussi.
docker_arch="$(docker version -f '{{.Server.Arch}}')"
( cd "$tmp/go-nogo/apps/api" && GOOS=linux GOARCH="$docker_arch" CGO_ENABLED=0 go build -o "$tmp/api-base-linux" ./cmd/api ) >"$tmp/base-linux.log" 2>&1 \
  || { cat "$tmp/base-linux.log"; fail "PRF-1 : back de base Linux non construit"; }
PATH="$nogo" PERF_BASELINE_BIN="$tmp/api-base-linux" make -C "$tmp/go-nogo" check >"$tmp/check-nogo.log" 2>&1 || { tail -40 "$tmp/check-nogo.log"; fail "principe 5 : make check rouge sans Go sur le poste"; }
gq 'base_ready_s=' "$tmp/go-nogo/apps/api/bin/perf-start.txt" || fail "PRF-1 : sans Go, le démarrage n'est pas comparé à la version de base dans le conteneur"
for want in 'no local Go, make lint in the toolchain container' 'no local Go, make test in the toolchain container' \
  'coverage of internal/auth and the domains' 'PRF-3: arch=' 'CONFORMANCE_EXEC: ok profile=full'; do
  gq -F "$want" "$tmp/check-nogo.log" || fail "principe 5 : make check sans Go n'a pas couvert « $want »"
done
# Témoin PRF-1 : la version courante démarre 100 ms plus tard que la base ; avec
# PERF_ENFORCE=1 (comme CI=true), make conformance échoue, dans le conteneur.
main_go="$tmp/go-nogo/apps/api/cmd/api/main.go"
cp "$main_go" "$tmp/main.go.keep"
perl -0pi -e 's#(func serve\(ctx context\.Context[^\n]*\{\n)#$1\ttime.Sleep(100 * time.Millisecond) // witness: a slower start\n#' "$main_go"
gq -F 'witness: a slower start' "$main_go" || fail "témoin PRF-1 : ralentissement non posé"
PATH="$nogo" PERF_ENFORCE=1 PERF_BASELINE_BIN="$tmp/api-base-linux" make -C "$tmp/go-nogo/apps/api" conformance >"$tmp/perf-witness.log" 2>&1 \
  && fail "témoin PRF-1 : un démarrage 100 ms plus lent que la base reste vert"
gq -F 'against the base version' "$tmp/perf-witness.log" && gq -F 'above the reference' "$tmp/perf-witness.log" \
  || { tail -30 "$tmp/perf-witness.log"; fail "témoin PRF-1 : échec sans la comparaison à la version de base"; }
cp "$tmp/main.go.keep" "$main_go"
ok "PRF-1 dans le conteneur : démarrage comparé au back de base ; témoin 100 ms plus lent rouge avec PERF_ENFORCE=1"
ok "make check vert sans Go ni compilateur C sur le poste : chaque cible du back dans l'image d'outils, base et image par le réseau Compose"

echo "═══ make dev : connexion réelle par Keycloak, de bout en bout (sans Go sur le poste) ═══"
# Le royaume de développement n'accepte que http://localhost:8000/auth/callback :
# le back de make dev écoute donc sur 8000 ; le fournisseur sur un port libre.
if (exec 3<>/dev/tcp/127.0.0.1/8000) 2>/dev/null; then fail "make dev : le port 8000 est occupé sur ce poste"; fi
idp_port="$(free_port)"
sed -i.bak -e "s/^IDP_PORT=.*/IDP_PORT=$idp_port/" -e "s#localhost:8080#localhost:$idp_port#g" "$p/.env" && rm -f "$p/.env.bak"
# SESSION_IDLE_TTL=1m : max_age de 60 s, éprouvé ci-dessous contre Keycloak (V3.3.2).
( cd "$p" && PATH="$nogo" SESSION_IDLE_TTL=1m exec make dev ) >"$tmp/make-dev.log" 2>&1 &
dev_pid=$!
ready=0
for _ in $(seq 1 240); do
  if curl -fsS -o /dev/null http://localhost:8000/readyz 2>/dev/null; then ready=1; break; fi
  kill -0 "$dev_pid" 2>/dev/null || break
  sleep 1
done
[[ "$ready" -eq 1 ]] || { tail -40 "$tmp/make-dev.log"; fail "make dev : le back n'est pas prêt (PostgreSQL, Keycloak, migrations, API)"; }
api_url=http://localhost:8000
kc_jar="$tmp/kc.jar"
cookie_of() { sed -n "s/^[Ss]et-[Cc]ookie: $1=\([^;]*\).*/\1/p" "$2" | tail -1 | tr -d '\r'; }
curl -sS -D "$tmp/login.h" -o /dev/null "$api_url/auth/login"
authz="$(sed -n 's/^[Ll]ocation: //p' "$tmp/login.h" | tr -d '\r')"
login_cookie="$(cookie_of __Host-login "$tmp/login.h")"
[[ "$authz" == "http://localhost:$idp_port/realms/app/protocol/openid-connect/auth?"* && -n "$login_cookie" ]] \
  || fail "make dev : /auth/login ne redirige pas vers Keycloak ($authz)"
page="$(curl -fsS -c "$kc_jar" -b "$kc_jar" "$authz")" || fail "make dev : page de connexion de Keycloak injoignable"
action="$(grep -o 'action="[^"]*"' <<<"$page" | sed -n 1p | sed 's/^action="//; s/"$//; s/&amp;/\&/g')"
callback="$(curl -sS -c "$kc_jar" -b "$kc_jar" -o /dev/null -w '%{redirect_url}' --data-urlencode username=alice \
  --data-urlencode "password=dev-only-alice" "$action")"
[[ "$callback" == "$api_url/auth/callback?"* ]] || fail "make dev : Keycloak ne renvoie pas vers le back ($callback)"
curl -sS -D "$tmp/callback.h" -o "$tmp/callback.b" -H "Cookie: __Host-login=$login_cookie" "$callback"
session="$(cookie_of __Host-session "$tmp/callback.h")"
head -1 "$tmp/callback.h" | gq ' 302' && [[ -n "$session" ]] || { cat "$tmp/callback.h" "$tmp/callback.b"; fail "make dev : le retour de Keycloak n'ouvre pas de session"; }
info="$(curl -fsS -H "Cookie: __Host-session=$session" "$api_url/auth/session")"
csrf="$(jq -r '.csrfToken // empty' <<<"$info")"
[[ "$(jq -r .authenticated <<<"$info")" == true && -n "$csrf" && "$(jq -r .user.issuer <<<"$info")" == "http://localhost:$idp_port/realms/app" ]] \
  || fail "make dev : session non ouverte par Keycloak : $info"
created="$(curl -fsS -H "Cookie: __Host-session=$session" -H "X-CSRF-Token: $csrf" -H 'Content-Type: application/json' \
  -d '{"title":"première note","body":"créée par la session web"}' "$api_url/v1/notes")" || fail "make dev : création d'une note par la session web refusée"
[[ "$(jq -r .title <<<"$created")" == "première note" ]] || fail "make dev : note créée inattendue : $created"
[[ "$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H "Cookie: __Host-session=$session" -H "X-CSRF-Token: $csrf" "$api_url/auth/logout")" == 204 ]] \
  || fail "make dev : déconnexion refusée"
[[ "$(curl -fsS -H "Cookie: __Host-session=$session" "$api_url/auth/session" | jq -r .authenticated)" == false ]] || fail "make dev : session encore ouverte après la déconnexion"
# V3.3.2 : une session Keycloak encore ouverte reconnecte sans formulaire tant
# que l'authentification a moins de max_age (60 s ici) ; au-delà, Keycloak
# redemande le mot de passe. Nouvelle session Keycloak, la déconnexion ci-dessus
# ayant pu fermer la précédente.
login_location() { curl -sS -D "$tmp/login-again.h" -o /dev/null "$api_url/auth/login"; sed -n 's/^[Ll]ocation: //p' "$tmp/login-again.h" | tr -d '\r'; }
kc2="$tmp/kc2.jar"
loc="$(login_location)"
[[ "$loc" == *"max_age=60"* ]] || fail "make dev : la demande d'autorisation ne porte pas max_age=60 ($loc)"
page="$(curl -fsS -c "$kc2" -b "$kc2" "$loc")" || fail "make dev : page de connexion de Keycloak injoignable"
action="$(grep -o 'action="[^"]*"' <<<"$page" | sed -n 1p | sed 's/^action="//; s/"$//; s/&amp;/\&/g')"
[[ "$(curl -sS -c "$kc2" -b "$kc2" -o /dev/null -w '%{redirect_url}' --data-urlencode username=alice \
  --data-urlencode "password=dev-only-alice" "$action")" == "$api_url/auth/callback?"* ]] || fail "make dev : seconde connexion d'alice refusée par Keycloak"
[[ "$(curl -sS -c "$kc2" -b "$kc2" -o /dev/null -w '%{redirect_url}' "$(login_location)")" == "$api_url/auth/callback?"* ]] \
  || fail "make dev : sous max_age, la session Keycloak ouverte ne reconnecte pas sans formulaire"
sleep 62
code="$(curl -sS -c "$kc2" -b "$kc2" -o "$tmp/kc-again.html" -w '%{http_code}' "$(login_location)")"
[[ "$code" == 200 ]] && gq 'name="password"' "$tmp/kc-again.html" \
  || fail "make dev : au-delà de max_age, Keycloak reconnecte sans redemander le mot de passe ($code)"
ok "V3.3.2 contre Keycloak : sous max_age (SESSION_IDLE_TTL) la session du fournisseur reconnecte, au-delà le mot de passe est redemandé"
docker stop -t 10 "$(basename "$p")-api-toolchain-dev" >/dev/null 2>&1 || fail "make dev : conteneur du back introuvable"
wait "$dev_pid" 2>/dev/null || true
foreign="$(find "$p/apps/api" ! -user "$(id -un)" | sed -n 1p)"
[[ -z "$foreign" ]] || fail "make dev en conteneur : l'arrêt laisse des fichiers qui n'appartiennent pas à l'utilisateur ($foreign)"
gq -F 'no local Go, make dev in the toolchain container' "$tmp/make-dev.log" || fail "make dev : l'image d'outils n'a pas été employée"
ok "make dev sans Go sur le poste : PostgreSQL, Keycloak, migrations et API ; connexion d'alice par le formulaire de Keycloak (PKCE), session HttpOnly, note créée avec le jeton CSRF, déconnexion révoquée"

echo "═══ make dev sans Go : l'environnement l'emporte sur le fichier, comme sur le poste ═══"
# Le fichier porte un port, un émetteur et un port de fournisseur faux ; les
# bonnes valeurs viennent de l'environnement. Le back du conteneur doit écouter
# sur le port fourni et lire la découverte du fournisseur fourni.
cp "$p/.env" "$tmp/env.keep"
sed -i.bak -e "s/^PORT=.*/PORT=8000/" -e "s#^OIDC_ISSUER=.*#OIDC_ISSUER=http://localhost:1/realms/absent#" \
  -e "s/^IDP_PORT=.*/IDP_PORT=1/" "$p/.env" && rm -f "$p/.env.bak"
eport="$(free_port)"
( cd "$p/apps/api" && PATH="$nogo" exec env PORT="$eport" IDP_PORT="$idp_port" OIDC_ISSUER="http://localhost:$idp_port/realms/app" \
    PUBLIC_BASE_URL="http://localhost:$eport" make dev ) >"$tmp/make-dev-env.log" 2>&1 &
dev_pid=$!
ready=0
for _ in $(seq 1 240); do
  if curl -fsS -o /dev/null "http://localhost:$eport/readyz" 2>/dev/null; then ready=1; break; fi
  kill -0 "$dev_pid" 2>/dev/null || break
  sleep 1
done
[[ "$ready" -eq 1 ]] || { tail -40 "$tmp/make-dev-env.log"; fail "make dev sans Go : le back n'écoute pas sur le port fourni par l'environnement ($eport)"; }
if (exec 3<>/dev/tcp/127.0.0.1/8000) 2>/dev/null; then fail "make dev sans Go : le port du fichier (8000) est publié malgré l'environnement"; fi
curl -sS -D "$tmp/login-env.h" -o /dev/null "http://localhost:$eport/auth/login"
authz="$(sed -n 's/^[Ll]ocation: //p' "$tmp/login-env.h" | tr -d '\r')"
[[ "$authz" == "http://localhost:$idp_port/realms/app/protocol/openid-connect/auth?"* && "$authz" == *"redirect_uri=http%3A%2F%2Flocalhost%3A$eport%2Fauth%2Fcallback"* ]] \
  || { cat "$tmp/login-env.h"; fail "make dev sans Go : l'émetteur ou l'adresse publique de l'environnement ne sont pas appliqués ($authz)"; }
docker stop -t 10 "$(basename "$p")-api-toolchain-dev" >/dev/null 2>&1 || fail "make dev sans Go : conteneur du back introuvable"
wait "$dev_pid" 2>/dev/null || true
foreign="$(find "$p/apps/api" ! -user "$(id -un)" | sed -n 1p)"
[[ -z "$foreign" ]] || fail "make dev en conteneur : l'arrêt laisse des fichiers qui n'appartiennent pas à l'utilisateur ($foreign)"
cp "$tmp/env.keep" "$p/.env"
ok "make dev sans Go : port, émetteur, port du fournisseur et adresse publique pris dans l'environnement avant le fichier"

echo "═══ CTR-4 : suite de conformité (run) contre le back démarré par make dev ═══"
conf="$p/infra/conformance/bin/conformance"
[[ -x "$conf" ]] || fail "CTR-4 : suite non construite par make check"
"$conf" issuer --addr 127.0.0.1:0 --url-file "$tmp/issuer.url" >"$tmp/issuer.log" 2>&1 &
issuer_pid=$!
for _ in $(seq 1 50); do [[ -s "$tmp/issuer.url" ]] && break; sleep 0.1; done
iss="$(cat "$tmp/issuer.url")/a"
dport="$(free_port)"; mport="$(free_port)"
( cd "$p" && exec env OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT="$dport" \
    PUBLIC_BASE_URL="http://127.0.0.1:$dport" METRICS_ENABLED=true METRICS_ADDR="127.0.0.1:$mport" ROUTES_FILE="$tmp/dev-routes.jsonl" \
    make -s --no-print-directory -C apps/api dev LOCAL_DB=0 ) >"$tmp/dev-api.log" 2>"$tmp/dev-api.err" &
dev_pid=$!
for _ in $(seq 1 120); do curl -fsS -o /dev/null "http://127.0.0.1:$dport/readyz" 2>/dev/null && break; sleep 0.5; done
CONFORMANCE_BASE_URL="http://127.0.0.1:$dport" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/dev-api.log" \
  CONFORMANCE_ROUTES_FILE="$tmp/dev-routes.jsonl" CONFORMANCE_METRICS_URL="http://127.0.0.1:$mport/metrics" \
  "$conf" run --openapi "$api/openapi.yaml" >"$tmp/run.log" 2>&1 || { grep -E '^(FAIL|VERDICT)' "$tmp/run.log" | sed -n '1,30p'; fail "CTR-4 : suite de conformité rouge contre le back de make dev"; }
api_pid="$(lsof -nP -iTCP:"$dport" -sTCP:LISTEN -t | sed -n 1p)"
[[ -n "$api_pid" ]] && kill -TERM "$api_pid"
wait "$dev_pid" 2>/dev/null || true
kill "$issuer_pid" 2>/dev/null || true
gq '^CONFORMANCE: ok profile=full' "$tmp/run.log" || fail "CTR-4 : verdict de la suite absent"
ok "suite de conformité (run, profil full) verte contre le back démarré par make dev : $(grep -c '^PASS' "$tmp/run.log") cas"

echo "═══ DAT-1 : make migrate sur base vide, deux fois ═══"
make -s -C "$p" infra-db >/dev/null 2>&1
dc="docker compose -p $(make -s -C "$p" compose-project) --env-file $p/.env -f $p/infra/compose.yaml"
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null
make -C "$p" migrate >"$tmp/migrate1.log" 2>&1 || { cat "$tmp/migrate1.log"; fail "DAT-1 : make migrate rouge sur base vide"; }
make -C "$p" migrate >"$tmp/migrate2.log" 2>&1 || { cat "$tmp/migrate2.log"; fail "DAT-1 : second make migrate rouge"; }
gq '"count":3' "$tmp/migrate1.log" && gq '"count":0' "$tmp/migrate2.log" || fail "DAT-1 : trois migrations puis aucune attendues"
ok "make migrate : 3 versions sur base vide, puis 0 (rejouable), étape séparée du démarrage"

echo "═══ EXP-1 : la commande migrate du README, telle quelle, sur l'image de production ═══"
# Seule DATABASE_URL est fournie, comme dans le guide « Déployer » ; la base est
# jointe par le réseau Compose, l'image est celle que make check a construite.
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null
image="$(basename "$p" | tr 'A-Z' 'a-z')-api:local"
gq -F 'docker run --rm -e DATABASE_URL=… <registre>/api:<version> migrate' "$api/README.md" || fail "EXP-1 : commande migrate du README changée"
docker run --rm --network "$(make -s -C "$p" compose-project)_default" \
  -e DATABASE_URL='postgres://app:dev-only-postgres@postgres:5432/app?sslmode=disable' "$image" migrate >"$tmp/migrate-image.log" 2>&1 \
  || { cat "$tmp/migrate-image.log"; fail "EXP-1 : la commande migrate du README échoue avec DATABASE_URL seule"; }
gq '"count":3' "$tmp/migrate-image.log" || { cat "$tmp/migrate-image.log"; fail "EXP-1 : migrations non appliquées par l'image"; }
ok "commande migrate du README : l'image applique les 3 migrations sur base vide avec DATABASE_URL seule"

echo "═══ Témoins : QLT-2 (seuil de couverture), SEC-6 (vulnérabilité), SEC-5 (secret) ═══"
make -C "$api" test COVER_MIN=101 >"$tmp/cover-witness.log" 2>&1 && fail "QLT-2 : un seuil de couverture inatteignable ne fait pas échouer make test"
gq 'minimum 101' "$tmp/cover-witness.log" || fail "QLT-2 : échec sans le contrôle du seuil"
cp "$api/go.mod" "$tmp/go.mod.bak"; cp "$api/go.sum" "$tmp/go.sum.bak"
cat > "$api/internal/platform/config/vulnerable.go" <<'EOF'
package config

import jwt "github.com/dgrijalva/jwt-go"

// WitnessVulnerable (tests/unit/test-starter-go-api.sh) calls a dependency with a
// known vulnerability; exported, so govulncheck sees the call as reachable.
func WitnessVulnerable() bool { return jwt.MapClaims{}.VerifyAudience("app", true) }
EOF
( cd "$api" && go get github.com/dgrijalva/jwt-go@v3.2.0+incompatible ) >"$tmp/vuln-get.log" 2>&1 || { cat "$tmp/vuln-get.log"; fail "SEC-6 : témoin non installable"; }
make -C "$api" audit >"$tmp/audit-witness.log" 2>&1 && fail "SEC-6 : make audit vert malgré une dépendance vulnérable"
gq -E 'GO-[0-9]{4}-[0-9]+' "$tmp/audit-witness.log" || fail "SEC-6 : échec de make audit sans identifiant de vulnérabilité"
rm "$api/internal/platform/config/vulnerable.go"; cp "$tmp/go.mod.bak" "$api/go.mod"; cp "$tmp/go.sum.bak" "$api/go.sum"
make -s -C "$api" audit >/dev/null 2>&1 || fail "SEC-6 : make audit rouge après retrait du témoin"
# Ce que la CI analyse : le contenu versionné du projet (une extraction neuve),
# sans les sorties ignorées de make (bin/, caches de modules).
scan_versioned() { # <journal>
  local dir="$tmp/scan.$RANDOM"
  mkdir -p "$dir" && git -C "$p" archive HEAD | tar -x -C "$dir"
  docker run --rm -v "$dir:/repo:ro" zricethezav/gitleaks:v8.30.1 dir /repo --no-banner --redact >"$1" 2>&1
}
( cd "$p" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "after make check" --allow-empty )
scan_versioned "$tmp/gitleaks.log" || { cat "$tmp/gitleaks.log"; fail "SEC-5 : gitleaks signale un secret dans le rendu"; }
printf 'aws_key_id = "%s%s"\n' AKIA Q7TZ3WXK5MPL2RYD > "$api/internal/leak.txt"
( cd "$p" && git add -A && git -c user.email=t@t -c user.name=t commit -qm leak )
scan_versioned "$tmp/gitleaks2.log" && fail "SEC-5 : secret planté non détecté"
( cd "$p" && git reset -q --hard HEAD~1 )
ok "seuil de couverture imposé (témoin 101 % rouge) ; govulncheck rouge sur jwt-go 3.2.0 puis vert ; gitleaks vert sur le rendu, secret planté détecté"

echo "═══ MOD-1 : procédure d'ajout de domaine du README, exécutée, puis retrait de l'exemple ═══"
# Le domaine tasks suit le README sur ce rendu même : contrat avec ses propres
# schémas, branchements hors des blocs example:begin/end ; make remove-example et
# make check tournent ensuite sur le projet enrichi (principe 6).
mapi="$api"
cp -R "$mapi/internal/notes" "$mapi/internal/tasks"
for f in "$mapi"/internal/tasks/*.go "$mapi"/internal/tasks/queries.sql; do
  perl -pi -e 's/\bnotes\b/tasks/g; s#/v1/notes#/v1/tasks#g; s/notes_owner_created_id_idx/tasks_owner_created_id_idx/g' "$f"
done
perl -pe 's/notes/tasks/g' "$mapi/migrations/00003_notes.sql" > "$mapi/migrations/00004_tasks.sql"
perl -0pi -e 's#(  \# example:end\n)#$1  - engine: postgresql\n    schema: migrations\n    queries: internal/tasks/queries.sql\n    gen:\n      go:\n        <<: *go\n        package: tasks\n        out: internal/tasks\n#' "$mapi/sqlc.yaml"
perl -0pi -e 's#(\t// example:end\n)(\))#$1\t"api/internal/tasks"\n$2#; s#(\t// example:end\n)(\n\ta := &app)#$1\trouter.Handle(tasks.NewHandler(tasks.NewService(tasks.NewPostgres(pool)), userService, log).Routes()...)\n$2#' "$mapi/cmd/api/main.go"
perl -0pi -e 's#(\t// example:end\n)(\})#$1\t"GET /v1/tasks", "HEAD /v1/tasks", "POST /v1/tasks",\n\t"DELETE /v1/tasks/{id}", "GET /v1/tasks/{id}", "HEAD /v1/tasks/{id}", "PATCH /v1/tasks/{id}",\n$2#' "$mapi/cmd/api/main_test.go"
yq -i '.paths["/v1/tasks"] = .paths["/v1/notes"] | .paths["/v1/tasks/{id}"] = .paths["/v1/notes/{id}"]
  | .components.schemas.Task = .components.schemas.Note | .components.schemas.TaskPage = .components.schemas.NotePage
  | .components.schemas.TaskCreate = .components.schemas.NoteCreate | .components.schemas.TaskUpdate = .components.schemas.NoteUpdate
  | .components.parameters.TaskId = .components.parameters.NoteId
  | (.paths["/v1/tasks"], .paths["/v1/tasks/{id}"], .components.schemas.Task, .components.schemas.TaskPage, .components.schemas.TaskCreate, .components.schemas.TaskUpdate)
      |= (.. |= (select(tag == "!!str") |= (sub("#/components/schemas/Note", "#/components/schemas/Task") | sub("#/components/parameters/NoteId", "#/components/parameters/TaskId"))))
  | .paths["/v1/tasks"].get.operationId = "listTasks" | .paths["/v1/tasks"].post.operationId = "createTask"
  | .paths["/v1/tasks/{id}"].get.operationId = "getTask" | .paths["/v1/tasks/{id}"].patch.operationId = "updateTask"
  | .paths["/v1/tasks/{id}"].delete.operationId = "deleteTask"
  | .paths["/v1/tasks"].get.tags = ["tasks"] | .paths["/v1/tasks"].post.tags = ["tasks"]
  | .paths["/v1/tasks/{id}"].get.tags = ["tasks"] | .paths["/v1/tasks/{id}"].patch.tags = ["tasks"] | .paths["/v1/tasks/{id}"].delete.tags = ["tasks"]
  | .tags += [(.tags[] | select(.name == "notes") | .name = "tasks")]' "$mapi/openapi.yaml"
[[ "$(yq '[.paths["/v1/tasks"], .paths["/v1/tasks/{id}"]] | .. | select(tag == "!!str") | select(test("#/components/(schemas|parameters)/Note"))' "$mapi/openapi.yaml")" == "" ]] \
  || fail "MOD-1 : le contrat du domaine tasks renvoie encore aux schémas des notes"
make -C "$p" contract >"$tmp/mod-contract.log" 2>&1 || { tail -20 "$tmp/mod-contract.log"; fail "MOD-1 : le contrat étendu échoue au linter (étape 1 du README)"; }
( cd "$mapi" && go tool sqlc generate && gofmt -w internal/tasks cmd/api ) >"$tmp/mod.log" 2>&1 || { cat "$tmp/mod.log"; fail "MOD-1 : make generate du nouveau domaine en échec"; }
make -C "$mapi" lint >>"$tmp/mod.log" 2>&1 || { tail -30 "$tmp/mod.log"; fail "MOD-1 : make lint rouge après l'ajout du domaine"; }
( cd "$mapi" && TEST_DATABASE_URL="$(sed -n 's/^TEST_DATABASE_URL=//p' "$p/.env")" REQUIRE_DB=1 go test -count=1 ./internal/tasks/... ./cmd/api/... ) >>"$tmp/mod.log" 2>&1 \
  || { tail -30 "$tmp/mod.log"; fail "MOD-1 : tests rouges après l'ajout du domaine"; }
ok "domaine tasks ajouté en suivant le README (copie, migration, sqlc, câblage, contrat à schémas propres) : make lint et tests verts"

echo "═══ remove-example : back seul, sur le projet enrichi du domaine tasks ═══"
make -C "$p" remove-example >"$tmp/remove.log" 2>&1 || { cat "$tmp/remove.log"; fail "remove-example en échec (back seul)"; }
[[ ! -e "$api/internal/notes" && ! -e "$api/migrations/00003_notes.sql" && ! -e "$p/packages/api-client" ]] || fail "remove-example : notes encore présent, ou client créé sur un back seul"
gq -E 'notes' "$api/cmd/api/main.go" "$api/sqlc.yaml" && fail "remove-example : notes encore câblé"
[[ "$(yq '.paths | has("/v1/notes")' "$api/openapi.yaml")" == false ]] || fail "remove-example : /v1/notes encore dans le contrat"
gq -F 'tasks.NewHandler' "$api/cmd/api/main.go" && gq -F '"api/internal/tasks"' "$api/cmd/api/main.go" && gq -F 'internal/tasks/queries.sql' "$api/sqlc.yaml" \
  && gq -F '"GET /v1/tasks"' "$api/cmd/api/main_test.go" || fail "remove-example : le domaine ajouté par le README a perdu son branchement"
[[ "$(yq '.paths | has("/v1/tasks")' "$api/openapi.yaml")" == true && "$(yq '(.components.parameters | has("Cursor")) and (.components.parameters | has("Limit"))' "$api/openapi.yaml")" == true ]] \
  || fail "remove-example : le contrat du domaine tasks a perdu ses routes ou sa pagination"
[[ "$(make -s -C "$p" conformance-profile)" == core ]] || fail "remove-example : profil déduit ≠ core"
make -C "$p" check >"$tmp/check-core.log" 2>&1 || { tail -40 "$tmp/check-core.log"; fail "remove-example : make check rouge après le retrait"; }
gq 'CONFORMANCE_EXEC: ok profile=core' "$tmp/check-core.log" || fail "remove-example : conformité pas en profil core"
CONFORMANCE_PROFILE=full make -C "$p" conformance >"$tmp/check-full.log" 2>&1 && fail "témoin : CONFORMANCE_PROFILE=full reste vert après le retrait des notes"
check_baseline_core "$p" 'à la charge du projet'
ok "back seul enrichi de tasks : notes retiré (code, migration, câblage, contrat), tasks toujours branché, aucun client créé, make check vert en profil core, témoin full rouge, référentiel sans preuve de l'exemple"

echo "═══ remove-example : paire avec un front ═══"
render go-pair front_tech=react
pair="$tmp/go-pair"
isolate "$pair"
gq -F '/v1/notes' "$pair/packages/api-client/openapi.yaml" || fail "paire : client initial sans les notes"
make -C "$pair" remove-example >"$tmp/remove-pair.log" 2>&1 || { cat "$tmp/remove-pair.log"; fail "remove-example en échec (paire)"; }
gq -F '/v1/notes' "$pair/packages/api-client/openapi.yaml" && fail "paire : client non régénéré (opérations notes restantes)"
make -C "$pair" check >"$tmp/check-pair.log" 2>&1 || { tail -40 "$tmp/check-pair.log"; fail "paire : make check rouge après remove-example"; }
gq 'CONFORMANCE_EXEC: ok profile=core' "$tmp/check-pair.log" || fail "paire : conformité pas en profil core"
check_baseline_core "$pair" 'à la charge du projet'
ok "paire go × react : client régénéré sans notes, make check vert en profil core, référentiel sans preuve de l'exemple"

echo "✅ test-starter-go-api PASS (volet réel compris)"
