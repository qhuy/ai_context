#!/bin/bash
# test-starter-python-api.sh — core/starter-python-api (lot 8 du cahier « socles
# techniques ») : le socle back Python rendu par `copier copy` (back_tech=python,
# starter_code=true), exigence par exigence.
#
# Volet hors ligne (uv, copier, make, jq, yq ; paquets Python téléchargés au besoin
# par uv) :
#   Pile (§ 7), contenu minimal, ARC-1 (structure du preset), ARC-2 et ARC-3
#   (contrôles d'imports et d'architecture, et leurs témoins), SEC-2 (SQL non
#   constant, témoin), REU-1 (briques uniques), MNT-1 (make lint sans avertissement),
#   MNT-2 (versions figées, verrouillage, Dependabot), MNT-3 et MOD-1 (README),
#   SEC-8 (chaque preuve de docs/security-baseline.md existe), EXP-1 (Dockerfile,
#   guide, variables), DAT-2 (tests d'intégration annoncés sautés sans base, refusés
#   avec REQUIRE_DB=1), compatibilité Copier du référentiel.
# Volet réel (AIC_STARTER_LIVE=1, Docker) : make check vert sur un rendu neuf
#   (QLT-1 : formatage, analyse, frontières, tests unitaires et d'intégration sur
#   PostgreSQL, couverture, construction, image, vulnérabilités, conformité CTR-4),
#   PRF-3 (mémoire au repos comparée à l'image de base, témoin), make check sans uv
#   sur le poste (image d'outils, témoin PRF-1), make dev (connexion réelle par
#   Keycloak, note créée par la session web), CTR-4 (suite en mode run contre le
#   back de make dev), DAT-1 (make migrate deux fois), EXP-1 (migration par l'image),
#   témoins QLT-2 (seuil de couverture), SEC-6 (dépendance vulnérable), SEC-5 (secret
#   planté), MOD-1 (procédure d'ajout de domaine du README exécutée), remove-example
#   (back seul puis paire, profil core, témoin CONFORMANCE_PROFILE=full rouge).
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un prérequis absent fait échouer le test.
# Docker : chaque conteneur lancé ici l'est avec --rm et est arrêté (docker stop) ;
# chaque projet Compose rendu est arrêté par `docker compose down -v` ; seules les
# images construites par ce test (noms propres au test) sont retirées. Aucun autre
# conteneur, réseau, volume ou image n'est touché.
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents plus=tests/unit/test-starter-go-api.sh audit=live

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
gq() { grep "$@" >/dev/null; }
# show <n> <journal> : les tests en échec, puis les n dernières lignes.
show() { grep -E '^(FAILED|ERROR) ' "$2" | sed -n '1,30p' || true; tail -n "$1" "$2"; }

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
for bin in copier uv make jq yq git perl; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "⏭️  test-starter-python-api SKIP ($bin absent)"; exit 0
  fi
done
live="${AIC_STARTER_LIVE:-0}"
has_docker=0
if command -v docker >/dev/null 2>&1 && [[ "$(docker info --format '{{.OSType}}' 2>/dev/null)" == linux ]] && docker compose version >/dev/null 2>&1; then has_docker=1; fi
[[ "$live" != 1 || "$has_docker" -eq 1 ]] || fail "AIC_STARTER_LIVE=1 demande Docker avec Compose v2"
[[ "$require" != 1 || "$has_docker" -eq 1 ]] || fail "prérequis absent : Docker (AIC_STARTER_REQUIRE_TOOLS=1)"

unset DATABASE_URL TEST_DATABASE_URL COMPOSE_PROJECT_NAME POSTGRES_PORT VIRTUAL_ENV UV_PROJECT_ENVIRONMENT PYTHONPATH
export UV_NO_PROGRESS=1 PYTHONDONTWRITEBYTECODE=1
# UV_NATIVE_TLS est un réglage du poste, étranger au projet : uv le signale comme
# déprécié et l'avertissement sortirait dans les traces vérifiées. On le reporte
# sur UV_SYSTEM_CERTS (sans écraser une valeur déjà présente), puis on le retire.
if [[ -n "${UV_NATIVE_TLS+x}" ]]; then
  export UV_SYSTEM_CERTS="${UV_SYSTEM_CERTS:-$UV_NATIVE_TLS}"
  unset UV_NATIVE_TLS
fi
# Les commits de ce test ne lancent pas la maintenance automatique de git : elle
# recompacte les objets pendant que copier clone le dépôt (cause établie au lot 08).
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-python.XXXXXX")"
rendered=()
# Tout projet rendu est arrêté, volet réel ou non, réussite, échec ou interruption :
# conteneurs nommés du test (docker stop : ils sont lancés avec --rm), services
# Compose du projet (down -v : ses conteneurs, son réseau, son volume), images
# construites par le test. Seuls des noms propres à ce test sont visés.
cleanup() {
  local p name proj
  jobs -p | xargs kill >/dev/null 2>&1 || true
  [[ "$has_docker" -eq 0 ]] || for p in ${rendered[@]+"${rendered[@]}"}; do
    [[ -f "$p/starter.mk" ]] || continue
    name="$(basename "$p")"
    proj="$(make -s -C "$p" compose-project 2>/dev/null)"
    docker ps -q --filter "network=${proj}_default" | xargs docker stop -t 5 >/dev/null 2>&1 || true
    docker stop -t 5 "$name-api-toolchain-dev" >/dev/null 2>&1 || true
    [[ -f "$p/.env" ]] || cp "$p/.env.example" "$p/.env"
    docker compose -p "$proj" --env-file "$p/.env" -f "$p/infra/compose.yaml" down -v >/dev/null 2>&1 || true
    docker image rm -f "$name-api:local" "$name-api:perf-base" "$name-api-toolchain" >/dev/null 2>&1 || true
  done
  chmod -R u+w "$tmp" 2>/dev/null || true
  # Après une interruption, une commande peut encore écrire un instant.
  rm -rf "$tmp" 2>/dev/null || { sleep 3; rm -rf "$tmp" 2>/dev/null || true; }
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"
tpl_py="$repo_root/template/apps/{% if back_tech == 'python' %}api{% endif %}"
render() { # <nom> [clé=valeur...]
  local name="$1"; shift
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="$name" --data back_tech=python --data starter_code=true \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.render.log" 2>&1 \
    || { sed -n '1,30p' "$tmp/$name.render.log"; fail "$name : rendu copier échoué"; }
  rendered+=("$tmp/$name")
}
render py-alone front_tech=none
p="$tmp/py-alone"
api="$p/apps/api"

echo "═══ Contenu minimal et ARC-1 : structure du preset tech-python.md ═══"
# Fichiers rendus = fichiers du dossier de la techno (README.md.jinja rendu en README.md).
want="$( (cd "$tpl_py" && find . -type f -not -path '*/__pycache__/*') | sed -e 's#^\./##' -e 's#\.jinja$##' | sort | tr '\n' ' ')"
got="$( (cd "$api" && find . -type f -not -name openapi.yaml) | sed 's#^\./##' | sort | tr '\n' ' ')"
[[ "$got" == "$want" ]] || fail "apps/api ne contient pas exactement le socle :
  obtenu  : $got
  attendu : $want"
cmp -s "$api/openapi.yaml" "$repo_root/template/apps/api/openapi.yaml" || fail "le contrat rendu diverge du contrat commun du lot 2"
rules="$p/.ai/rules/tech-python.md"
[[ -f "$rules" ]] || fail "preset tech-python.md absent du rendu"
# Section « Structure des dossiers » du preset : chaque entrée existe dans le socle,
# et le socle n'a rien d'autre.
sed -n '/^## Structure des dossiers/,/^## /p' "$rules" > "$tmp/structure.md"
for entry in 'pyproject.toml' 'uv.lock' '.python-version' 'alembic.ini' 'src/app/main.py' 'src/app/<domaine>/' 'router.py' 'service.py' \
  'repository.py' 'models.py' 'schemas.py' 'dependencies.py' 'src/app/auth/' 'src/app/platform/' 'migrations/' 'tests/unit/' 'tests/integration/' \
  'tests/conftest.py'; do
  gq -F "\`$entry\`" "$tmp/structure.md" || fail "ARC-1 : le preset ne nomme plus $entry (structure à revoir)"
done
for f in pyproject.toml uv.lock .python-version alembic.ini src/app/main.py tests/conftest.py; do
  [[ -f "$api/$f" ]] || fail "ARC-1 : $f absent"
done
dirs_of() { (cd "$1" && find . -mindepth 1 -maxdepth 1 -type d -not -name __pycache__) | sed 's#^\./##' | sort | tr '\n' ' '; }
files_of() { (cd "$1" && find . -mindepth 1 -maxdepth 1 -type f) | sed 's#^\./##' | sort | tr '\n' ' '; }
[[ "$(dirs_of "$api")" == "migrations src tests " ]] || fail "ARC-1 : dossiers de premier niveau « $(dirs_of "$api") », attendu « migrations src tests »"
[[ "$(dirs_of "$api/src")" == "app " ]] || fail "ARC-1 : src/app unique attendu"
[[ "$(dirs_of "$api/src/app")" == "auth notes platform users " ]] \
  || fail "ARC-1 : src/app contient « $(dirs_of "$api/src/app") », attendu « auth notes platform users »"
[[ "$(files_of "$api/src/app")" == "__init__.py __main__.py main.py " ]] || fail "ARC-1 : src/app porte « $(files_of "$api/src/app") »"
[[ "$(dirs_of "$api/tests")" == "integration unit " ]] || fail "ARC-1 : tests/ contient « $(dirs_of "$api/tests") », attendu « integration unit »"
[[ "$(dirs_of "$api/migrations")" == "versions " && -f "$api/migrations/env.py" ]] || fail "ARC-1 : migrations/ sans environnement Alembic ni versions"
ls "$api"/migrations/versions/*.py >/dev/null 2>&1 || fail "ARC-1 : migrations/versions sans révision"
domains=""
for d in "$api"/src/app/*/; do
  name="$(basename "$d")"
  case "$name" in auth|platform) continue ;; esac
  domains="$domains $name"
  for f in $(files_of "$d"); do
    case "$f" in __init__.py|router.py|service.py|repository.py|schemas.py|dependencies.py|worker.py|consumer.py) ;;
      models.py) fail "ARC-1 : domaine $name : models.py, absent avec asyncpg direct (choix du socle)" ;;
      *) fail "ARC-1 : domaine $name : $f absent du preset" ;; esac
  done
  for f in router.py service.py repository.py schemas.py dependencies.py; do
    [[ -f "$d/$f" ]] || fail "ARC-1 : domaine $name sans $f"
  done
  [[ -z "$(dirs_of "$d")" ]] || fail "ARC-1 : domaine $name avec des sous-dossiers ($(dirs_of "$d"))"
  ls "$api/tests/unit/$name"/test_*.py >/dev/null 2>&1 || fail "ARC-4 : domaine $name sans test unitaire"
  ls "$api/tests/integration/$name"/test_*.py >/dev/null 2>&1 || fail "ARC-4 : domaine $name sans test d'intégration"
done
[[ "$domains" == " notes users" ]] || fail "ARC-1 : domaines « $domains », attendu notes et users"
# Briques du contenu minimal (§ 7), chacune à son endroit.
brick() { gq -E "$2" "$api/src/app/$1" || fail "contenu minimal : $3 absent de src/app/$1"; }
brick platform/config.py 'def load_settings\(' "configuration validée au démarrage"
brick platform/server.py 'timeout_keep_alive=' "serveur avec délais"
brick platform/server.py 'h11_max_incomplete_event_size=' "taille d'en-têtes bornée"
brick platform/server.py 'timeout_graceful_shutdown=' "arrêt propre"
brick platform/middleware.py 'class RequestIdMiddleware' "middleware identifiant de requête"
brick platform/middleware.py 'class AccessLogMiddleware' "middleware journal"
brick platform/middleware.py 'class RecoveryMiddleware' "middleware reprise sur erreur"
brick platform/middleware.py 'class SecurityHeadersMiddleware' "middleware en-têtes de sécurité"
brick platform/middleware.py 'class CorsMiddleware' "middleware CORS"
brick platform/middleware.py 'class BodyLimitMiddleware' "middleware taille de corps"
brick platform/ratelimit.py 'class RateLimiter' "limitation de débit"
brick platform/problems.py 'application/problem\+json' "réponses d'erreur unifiées"
brick auth/dependencies.py 'class Guard' "authentification et droits"
brick platform/health.py '"/healthz"' "santé"
brick platform/health.py '"/readyz"' "disponibilité"
gq 'run_migrations' "$api/migrations/env.py" || fail "contenu minimal : migrations sans environnement Alembic"
gq 'distroless' "$api/Dockerfile" || fail "contenu minimal : Dockerfile sans image d'exécution minimale"
ok "apps/api = exactement le socle ; structure du preset (src/app/main.py, domaines notes et users en router/service/repository/schemas/dependencies, auth, platform, migrations, tests/unit et tests/integration en miroir) ; seize briques du contenu minimal"

echo "═══ Pile (§ 7) et MNT-2 : outils imposés, versions figées ═══"
for pkg in fastapi starlette uvicorn pydantic pydantic-settings asyncpg 'pyjwt\[crypto\]' httpx alembic 'sqlalchemy\[asyncio\]' \
  pytest pytest-asyncio pytest-cov ruff mypy import-linter pip-audit; do
  gq -E "^  \"$pkg==[0-9]+(\.[0-9]+)+\",$" "$api/pyproject.toml" || fail "pile : $pkg non figé (==) dans pyproject.toml"
done
gq -E '^  "[^"]+[<>~^]=?' "$api/pyproject.toml" && fail "MNT-2 : version flottante dans pyproject.toml"
[[ -s "$api/uv.lock" ]] || fail "MNT-2 : uv.lock absent"
# Le cache du conteneur d'outils est dans bin/ : hors d'un dépôt Git, ruff lirait les bibliothèques.
gq -xF 'extend-exclude = ["bin"]' "$api/pyproject.toml" || fail "MNT-1 : ruff contrôlerait les bibliothèques rangées dans bin/"
( cd "$api" && uv lock --check ) >"$tmp/lock.log" 2>&1 || { cat "$tmp/lock.log"; fail "MNT-2 : uv.lock ne correspond pas à pyproject.toml"; }
[[ ! -e "$api/requirements.txt" ]] || fail "MNT-2 : requirements.txt parallèle au verrou"
[[ "$(cat "$api/.python-version")" =~ ^3\.(14|15)$ ]] || fail "pile : .python-version n'est pas la dernière version stable de Python ni la précédente"
gq -F 'requires-python = ">=3.14,<3.15"' "$api/pyproject.toml" || fail "pile : requires-python non borné à la version de .python-version"
grep -rlE '^\s*(import|from) sqlalchemy' "$api/src/app" && fail "pile : src/app importe SQLAlchemy (asyncpg direct : SQLAlchemy ne sert qu'à Alembic)"
for heavy in sqlmodel tortoise peewee django flask celery; do
  gq -iE "^name = \"$heavy\"" "$api/uv.lock" && fail "pile : dépendance $heavy (ORM ou cadre) dans le verrou"
done
grep -hE '^FROM |^COPY --from=[^ ]+:' "$api/Dockerfile" "$api/Dockerfile.toolchain" | gq -vE '@sha256:[0-9a-f]{64}' && fail "MNT-2 : image non figée par empreinte"
gq -F 'package-ecosystem: uv' "$p/.github/dependabot.yml" || fail "MNT-2 : Dependabot ne suit pas les dépendances uv"
gq -F 'package-ecosystem: docker' "$p/.github/dependabot.yml" || fail "MNT-2 : Dependabot ne suit pas le Dockerfile"
ok "FastAPI + Pydantic v2 + asyncpg + Alembic + pytest + ruff + mypy + import-linter + pip-audit, versions exactes, uv.lock à jour, Python figé, images par empreinte, Dependabot uv et docker"

echo "═══ REU-1 : briques transverses uniques ═══"
unique() { # <motif> <fichier attendu> <brique>
  local files; files="$(cd "$api/src/app" && grep -rlE "$1" --include='*.py' . | sed 's#^\./##' | sort | tr '\n' ' ')"
  [[ "$files" == "$2 " ]] || fail "REU-1 : $3 écrite ailleurs que dans $2 : $files"
}
unique 'application/problem\+json' platform/problems.py "réponse d'erreur"
unique 'def (encode_cursor|parse_page|cut_page)\(' platform/pagination.py "pagination"
unique 'await request\.(body|json|form|stream)\(' platform/validation.py "lecture et validation des entrées"
unique '\.transaction\(\)' platform/db.py "transaction"
ok "erreurs, pagination, validation et transaction : une implémentation chacune dans src/app/platform"

echo "═══ MNT-1, ARC-2, ARC-3, SEC-2 : make lint et ses témoins ═══"
make -s -C "$api" lint >"$tmp/lint.log" 2>&1 || { show 40 "$tmp/lint.log"; fail "MNT-1 : make lint rouge sur un rendu neuf"; }
for want in 'All checks passed!' 'Success: no issues found' 'Contracts: [0-9]+ kept, 0 broken' 'lint: architecture checks passed'; do
  gq -E "$want" "$tmp/lint.log" || { show 20 "$tmp/lint.log"; fail "MNT-1 : make lint n'a pas rendu « $want »"; }
done
gq -iE 'warning' "$tmp/lint.log" && { show 20 "$tmp/lint.log"; fail "MNT-1 : avertissement dans make lint"; }
# witness <nom> <fichier> <motif attendu dans l'échec> : le fichier reçoit le code
# témoin lu sur l'entrée standard (ajouté à la fin), ou, avec FROM et TO, une
# ligne remplacée ; make lint doit échouer sur le motif.
witness() {
  local f="$api/$2"
  cp "$f" "$tmp/witness.bak"
  if [[ -n "${FROM:-}" ]]; then
    FROM="$FROM" TO="$TO" perl -0pi -e 's/\Q$ENV{FROM}\E/$ENV{TO}/' "$f"
    gq -F "$TO" "$f" || { cp "$tmp/witness.bak" "$f"; fail "témoin $1 : faute non plantée"; }
  else
    cat >> "$f"
  fi
  # Le témoin doit atteindre son contrôle, pas la mise en forme.
  ( cd "$api" && PYTHONPATH=src uv run --frozen ruff format --quiet "$2" ) >/dev/null 2>&1 || true
  if make -s -C "$api" lint >"$tmp/witness-$1.log" 2>&1; then cp "$tmp/witness.bak" "$f"; fail "témoin $1 : make lint reste vert"; fi
  gq -E "$3" "$tmp/witness-$1.log" || { cp "$tmp/witness.bak" "$f"; show 30 "$tmp/witness-$1.log"; fail "témoin $1 : échec attendu sur « $3 »"; }
  cp "$tmp/witness.bak" "$f"
}
witness domain-import src/app/users/service.py 'A domain never imports another domain BROKEN' <<'EOF'


def _witness() -> object:
    from app.notes import service  # noqa: PLC0415

    return service
EOF
witness platform-domain src/app/platform/pagination.py 'platform and auth depend on no domain BROKEN' <<'EOF'


def _witness() -> object:
    from app.users import service  # noqa: PLC0415

    return service
EOF
witness service-http src/app/notes/service.py 'A service knows neither HTTP nor the database BROKEN' <<'EOF'


def _witness() -> object:
    from starlette.requests import Request  # noqa: PLC0415

    return Request
EOF
witness router-storage src/app/notes/router.py 'A router never reaches the storage BROKEN' <<'EOF'


def _witness() -> object:
    import asyncpg  # noqa: PLC0415

    return asyncpg
EOF
witness repository-http src/app/notes/repository.py 'A repository holds no HTTP and no route BROKEN' <<'EOF'


def _witness() -> object:
    from fastapi import Request  # noqa: PLC0415

    return Request
EOF
witness mutable-global src/app/notes/service.py 'test_no_mutable_global_state' <<'EOF'

_WITNESS_CACHE: dict[str, int] = {}
EOF
witness global-statement src/app/platform/pagination.py 'test_no_mutable_global_state' <<'EOF'

_WITNESS_COUNT = 0


def _witness() -> int:
    global _WITNESS_COUNT  # noqa: PLW0603
    _WITNESS_COUNT += 1
    return _WITNESS_COUNT
EOF
witness sql-join src/app/notes/repository.py 'test_no_sql_built_by_concatenation' <<'EOF'


async def _witness(db: Connection, note_id: str) -> None:
    await db.execute(" ".join(("DELETE FROM notes WHERE id =", note_id)))
EOF
witness sql-fstring src/app/users/repository.py 'S608|test_no_sql_built_by_concatenation' <<'EOF'


async def _witness(db: Connection, subject: str) -> None:
    await db.execute(f"DELETE FROM users WHERE subject = '{subject}'")
EOF
witness sql-migration migrations/versions/0001_users.py 'test_no_sql_built_by_concatenation' <<'EOF'


def _witness(table: str) -> None:
    op.execute(" ".join(("DROP TABLE", table)))
EOF
witness blocking-io src/app/notes/router.py 'ASYNC251' <<'EOF'


async def _witness() -> None:
    import time  # noqa: PLC0415

    time.sleep(1)
EOF
FROM='    return secrets.token_urlsafe(size)' TO='    return hashlib.sha256(str(size).encode()).hexdigest()' \
  witness predictable-random src/app/auth/sessions.py 'test_random_values_come_only_from_the_cryptographic_generator' </dev/null
FROM='    session_id = random_token(32)' TO='    session_id = random_token(1)' \
  witness short-session-token src/app/auth/router.py 'random_token takes a literal of 16 bytes at least' </dev/null
FROM='    app.dependency_overrides[OWNERS] = owner_directory' TO='    _ = OWNERS, owner_directory' \
  witness unwired-port src/app/main.py 'port notes.owners .* is not wired' </dev/null
FROM='    add_route(router, "GET", "/healthz", healthz, access=PUBLIC, limit="public", response_model=Health)' \
TO='    add_route(router, "GET", "/healthz", healthz, access=PUBLIC, limit="public", response_model=Health)
    add_route(router, "GET", "/debug", healthz, access=PUBLIC, limit="public", response_model=Health)' \
  witness route-outside-contract src/app/platform/health.py 'served routes differ from the contract' </dev/null
FROM='_USER: Final = requires("user")' TO='_USER: Final = requires("admin")' \
  witness role-outside-contract src/app/notes/router.py 'access rule differs from the contract' </dev/null
make -s -C "$api" lint >/dev/null 2>&1 || fail "les témoins n'ont pas été retirés proprement"
ok "make lint : ruff, mypy --strict, lint-imports et contrôles d'architecture sans avertissement ; témoins tous détectés : import entre domaines (ARC-2), platform qui importe un domaine, service qui touche HTTP, routeur qui touche le stockage, dépôt qui touche HTTP, état global mutable et instruction global (ARC-3), SQL non constant dans un dépôt, une f-string et une migration (SEC-2), entrée-sortie bloquante en asynchrone, générateur prévisible, jeton de session trop court (V3.2.2), port non câblé, route absente du contrat, droit différent du contrat"

echo "═══ DAT-2 : tests sans base, intégration annoncée sautée ═══"
( cd "$api" && PYTHONPATH=src uv run --frozen pytest -q -p no:cacheprovider ) >"$tmp/unit.log" 2>&1 || { show 40 "$tmp/unit.log"; fail "tests rouges sans base"; }
gq -E '[0-9]+ passed.*[0-9]+ skipped' "$tmp/unit.log" || { show 10 "$tmp/unit.log"; fail "DAT-2 : sans base, les tests d'intégration doivent être annoncés sautés"; }
( cd "$api" && PYTHONPATH=src REQUIRE_DB=1 uv run --frozen pytest -q -p no:cacheprovider tests/integration/users ) >"$tmp/require-db.log" 2>&1 \
  && fail "DAT-2 : REQUIRE_DB=1 sans base doit échouer, pas sauter"
gq 'TEST_DATABASE_URL is required' "$tmp/require-db.log" || { show 20 "$tmp/require-db.log"; fail "DAT-2 : message d'absence de base attendu"; }
ok "pytest vert hors base, intégration annoncée sautée ; REQUIRE_DB=1 (posé par make test) refuse de sauter les tests d'intégration"

echo "═══ SEC-8 : docs/security-baseline.md, chaque preuve existe ═══"
# Les exigences de niveau 2 de l'OWASP ASVS 4.0.3 : même liste que les socles Go et .NET.
asvs_l2="$(sed -n '/^asvs_l2="/,/^"/p' "$repo_root/tests/unit/test-starter-go-api.sh" | sed '1s/^asvs_l2="//; $d')"
[[ "$(tr -s ' \n' '\n\n' <<<"$asvs_l2" | grep -c .)" == 259 ]] || fail "SEC-8 : liste ASVS de référence illisible"
check_baseline() { # <projet> <mention>
  local doc="$1/docs/security-baseline.md" line proofs proof file fn cid cname
  [[ -f "$doc" ]] || fail "SEC-8 : docs/security-baseline.md absent"
  gq -F '## Back (apps/api, Python)' "$doc" || fail "SEC-8 : section du back Python absente"
  while IFS= read -r line; do
    proofs="$(cut -d'|' -f4 <<<"$line")"
    if gq -F "$2" <<<"$proofs"; then continue; fi
    gq '`' <<<"$proofs" || fail "SEC-8 : ligne sans preuve ni mention « $2 » : $line"
    while IFS= read -r proof; do
      case "$proof" in
        apps/api/*::*)
          file="${proof%%::*}"; fn="${proof##*::}"
          [[ "$file" == apps/api/tests/*.py ]] || fail "SEC-8 : preuve qui n'est pas un test Python : $proof"
          gq -E "def $fn\(" "$1/$file" || fail "SEC-8 : test introuvable : $proof" ;;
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
  gq -E 'internal/|_test\.go|golang|go\.mod|sqlc|\.cs\b|Api\.Tests|Microsoft\.|Dapper|Npgsql' "$doc" && fail "SEC-8 : le référentiel du back Python cite un autre socle"
  wc -l <<<"$got" | tr -d ' '
}
# Après make remove-example : aucune preuve tirée de l'exemple (ses tests, ou un
# cas de conformité du seul profil complet) ne reste dans le référentiel.
check_baseline_core() { # <projet> <mention>
  local doc="$1/docs/security-baseline.md" full
  check_baseline "$1" "$2" >/dev/null
  gq -E 'tests/(unit|integration)/notes/' "$doc" && fail "SEC-8 : après remove-example, le référentiel cite encore les tests de l'exemple"
  full="$(sed -n 's/.*name: "\([^"]*\)", fullOnly: true.*/\1/p' "$1"/infra/conformance/*.go | paste -sd'|' -)"
  [[ -n "$full" ]] || fail "SEC-8 : cas du profil complet introuvables dans la suite"
  gq -E "\`conformance [A-Z0-9-]+ ($full)\`" "$doc" && fail "SEC-8 : après remove-example, le référentiel cite un cas du seul profil complet"
  return 0
}
n_fr="$(check_baseline "$p" 'à la charge du projet')"
render py-en front_tech=none commit_language=en
n_en="$(check_baseline "$tmp/py-en" "project's responsibility")"
[[ "$n_fr" == "$n_en" ]] || fail "SEC-8 : versions française ($n_fr) et anglaise ($n_en) différentes"
gq 'Ajouter une feature' "$api/README.md" && gq 'Adding a feature' "$tmp/py-en/apps/api/README.md" || fail "D12 : README du socle non rendu dans la langue du projet"
[[ "$n_fr" == 259 ]] || fail "SEC-8 : $n_fr exigences au lieu de 259"
ok "SEC-8 : les $n_fr exigences ASVS 4.0.3 de niveau 2, chacune une fois, avec un test Python, un cas de conformité ou une cible existants, ou « à la charge du projet » et sa raison (FR et EN)"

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

echo "═══ Compatibilité : socle Python et référentiel générés une fois ═══"
tplrepo="$tmp/tplrepo"
mkdir -p "$tplrepo" && cp -R "$src/copier.yml" "$src/template" "$tplrepo/"
gitc() { git -C "$tplrepo" -c user.email=t@t -c user.name=t "$@"; }
gitc init -q && gitc add -A && gitc commit -qm v1 && gitc tag v998.0.0
copier copy --defaults --trust --vcs-ref=v998.0.0 --data project_name=upd --data back_tech=python --data front_tech=none \
  --data starter_code=true "$tplrepo" "$tmp/upd" >"$tmp/upd.log" 2>&1 || { show 20 "$tmp/upd.log"; fail "compatibilité : rendu v998 échoué"; }
( cd "$tmp/upd" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
printf '\nLigne ajoutée par le projet.\n' >> "$tmp/upd/docs/security-baseline.md"
printf '\n# Changed by the project.\n' >> "$tmp/upd/apps/api/src/app/main.py"
rm "$tmp/upd/apps/api/README.md"
( cd "$tmp/upd" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "projet" )
printf '\n<!-- v999 -->\n' >> "$tplrepo/template/docs/security-baseline.md.jinja"
printf '\n# v999\n' >> "$tplrepo/template/apps/{% if back_tech == 'python' %}api{% endif %}/src/app/main.py"
gitc commit -qam v2 && gitc tag v999.0.0
( cd "$tmp/upd" && copier update --defaults --trust --vcs-ref=v999.0.0 ) >"$tmp/upd2.log" 2>&1 || { show 20 "$tmp/upd2.log"; fail "compatibilité : copier update échoué"; }
gq 'Ligne ajoutée par le projet' "$tmp/upd/docs/security-baseline.md" || fail "compatibilité : docs/security-baseline.md réécrit par copier update"
gq 'v999' "$tmp/upd/docs/security-baseline.md" "$tmp/upd/apps/api/src/app/main.py" && fail "compatibilité : code de départ mis à jour par le gabarit (génération unique, D2)"
gq 'Changed by the project' "$tmp/upd/apps/api/src/app/main.py" || fail "compatibilité : main.py modifié par le projet réécrit par copier update"
[[ ! -e "$tmp/upd/apps/api/README.md" ]] || fail "compatibilité : README du socle supprimé puis recréé"
[[ -z "$(cd "$tmp/upd" && find . -name '*.rej')" ]] || fail "compatibilité : .rej produit"
ok "copier update : code et référentiel modifiés intacts, fichier supprimé non recréé, aucun .rej"

if [[ "$live" != 1 ]]; then
  echo "  ⏭️  volet réel sauté (AIC_STARTER_LIVE=1 et Docker : make check, sans uv, make dev, migrations, remove-example, témoins SEC-5, SEC-6, QLT-2, PRF-1, PRF-3, MOD-1)"
  echo "✅ test-starter-python-api PASS (hors ligne)"
  exit 0
fi

# ─── Volet réel ───
# nouv_path : un PATH sans uv (les autres outils de son dossier restent).
nouv_path() {
  local bin="$tmp/nouv-bin" dir out="" f
  mkdir -p "$bin"
  IFS=: read -r -a dirs <<<"$PATH"
  for dir in "${dirs[@]}"; do
    if [[ -x "$dir/uv" ]]; then
      for f in "$dir"/*; do
        case "$(basename "$f")" in uv|uvx) ;; *) [[ -e "$bin/$(basename "$f")" ]] || ln -s "$f" "$bin/" ;; esac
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
  printf 'COMPOSE_PROJECT_NAME=%s\n' "aic-py-$(basename "$proj")-$$" >> "$proj/.env"
  ( cd "$proj" && git init -q && printf '%s\n' '.env' >> .gitignore && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
}

echo "═══ QLT-1 / CTR-4 : make check sur un rendu neuf ═══"
isolate "$p"
# PRF-1 : le démarrage se compare à la version de base, tour à tour sur cette
# machine. La CI de la matrice fournit PERF_BASELINE_DIR (sources de apps/api de la
# version de base, lancées avec l'environnement courant) ; sinon une copie de ce même
# rendu sert de base, pour éprouver le chemin.
if [[ -z "${PERF_BASELINE_DIR:-}" ]]; then
  cp -R "$api" "$tmp/api-base"
  export PERF_BASELINE_DIR="$tmp/api-base"
fi
began=$(date +%s)
make -C "$p" check >"$tmp/check.log" 2>&1 || { show 80 "$tmp/check.log"; fail "QLT-1 : make check rouge sur un rendu neuf"; }
gq 'base_ready_s=' "$api/bin/perf-start.txt" || fail "PRF-1 : démarrage non comparé à la version de base"
t_check=$(( $(date +%s) - began ))
for want in 'All checks passed!' 'Success: no issues found' 'Contracts: [0-9]+ kept, 0 broken' 'lint: architecture checks passed' \
  'coverage of the services: ' 'coverage of auth: ' 'build: two environments from uv.lock are identical' 'PRF-3: arch=' 'audit: no known vulnerability' \
  'VERDICT CTR-4 pass' 'CONFORMANCE_EXEC: ok profile=full' 'PRF-1: '; do
  gq -E "$want" "$tmp/check.log" || fail "QLT-1 : make check n'a pas couvert « $want »"
done
cover_s="$(grep -oE 'coverage of the services: [0-9.]+' "$tmp/check.log" | grep -oE '[0-9.]+$')"
cover_a="$(grep -oE 'coverage of auth: [0-9.]+' "$tmp/check.log" | grep -oE '[0-9.]+$')"
perf_image="$(cat "$api/bin/perf-image.txt")"; perf_start="$(tr '\n' ' ' < "$api/bin/perf-start.txt")"
ok "make check vert en ${t_check}s : format, analyse, frontières, tests sur PostgreSQL (couverture des services $cover_s %, de auth $cover_a %), environnements reproductibles, image, audit, conformité full"
echo "  PRF-1 : $perf_start ; PRF-3 : $perf_image"

echo "═══ PRF-3 : mémoire au repos comparée à l'image de la version de base ═══"
# La CI construit l'image de la version de base sur sa machine (PERF_BASELINE_IMAGE) :
# ici, l'image de make check sert de base, et la version courante retient 40 Mo de plus.
pimage="$(basename "$p" | tr 'A-Z' 'a-z')-api"
docker tag "$pimage:local" "$pimage:perf-base"
main_py="$api/src/app/main.py"
cp "$main_py" "$tmp/main.py.keep"
perl -0pi -e 's{(        client = wired\.http_client\(\)\n)}{$1        ballast = bytearray(os.urandom(1)) * 40_000_000  # witness: heavier at rest\n}; s{(            await sessions\.drain)}{            del ballast\n$1}; s{^import asyncio\n}{import asyncio\nimport os\n}m' "$main_py"
gq -F 'witness: heavier at rest' "$main_py" || fail "témoin PRF-3 : surcharge mémoire non posée"
PERF_ENFORCE=1 PERF_BASELINE_IMAGE="$pimage:perf-base" make -C "$api" build >"$tmp/mem-witness.log" 2>&1 \
  && fail "témoin PRF-3 : une version qui retient 40 Mo de plus au repos reste verte face à l'image de base"
gq -F 'idle memory of the container against the base version' "$tmp/mem-witness.log" && gq -F 'above the reference' "$tmp/mem-witness.log" \
  || { show 30 "$tmp/mem-witness.log"; fail "témoin PRF-3 : échec sans la comparaison à l'image de base"; }
gq 'base_idle_memory_bytes=' "$api/bin/perf-image.txt" || fail "PRF-3 : mémoire de l'image de base non relevée"
cp "$tmp/main.py.keep" "$main_py"
docker tag "$pimage:perf-base" "$pimage:local" && docker image rm "$pimage:perf-base" >/dev/null
ok "PRF-3 : mémoire au repos comparée à l'image de la version de base lancée sur la même machine ; témoin +40 Mo rouge"

echo "═══ V14.2.2 : ni interpréteur de commandes ni gestionnaire de paquets dans l'image ═══"
# Le témoin copie /bin/sh de l'étage de construction dans l'image finale, construite
# sous un nom à elle : l'image du rendu n'est pas touchée.
cp "$api/Dockerfile" "$tmp/Dockerfile.keep"
perl -0pi -e 's{\nUSER 65532:65532\n}{\nCOPY --from=build /bin/dash /bin/sh\nUSER 65532:65532\n}' "$api/Dockerfile"
gq -F 'COPY --from=build /bin/dash /bin/sh' "$api/Dockerfile" || fail "témoin V14.2.2 : copie de /bin/sh non posée"
make -C "$api" build IMAGE="$pimage:shell-witness" >"$tmp/shell-witness.log" 2>&1 \
  && fail "témoin V14.2.2 : une image avec /bin/sh reste verte"
gq -F 'shell or package manager in the image: /bin/sh' "$tmp/shell-witness.log" \
  || { show 30 "$tmp/shell-witness.log"; fail "témoin V14.2.2 : échec attendu sur la présence de /bin/sh"; }
cp "$tmp/Dockerfile.keep" "$api/Dockerfile"
docker image rm "$pimage:shell-witness" >/dev/null 2>&1 || true
ok "V14.2.2 : image sans interpréteur de commandes ni gestionnaire de paquets (contrôlé de l'intérieur) ; témoin /bin/sh copié dans l'image rouge"

echo "═══ Principe 5 : make check sans uv sur le poste ═══"
nouv="$(nouv_path)"
PATH="$nouv" command -v uv >/dev/null && fail "principe 5 : le PATH de l'essai contient encore uv"
render py-nouv front_tech=none
isolate "$tmp/py-nouv"
# PRF-1 dans le conteneur : les sources de la version de base sont montées par le
# Makefile ; l'environnement du conteneur la synchronise ; la comparaison a lieu là aussi.
cp -R "$tmp/py-nouv/apps/api" "$tmp/base-nouv"
PATH="$nouv" PERF_BASELINE_DIR="$tmp/base-nouv" make -C "$tmp/py-nouv" check >"$tmp/check-nouv.log" 2>&1 || { show 60 "$tmp/check-nouv.log"; fail "principe 5 : make check rouge sans uv sur le poste"; }
gq 'base_ready_s=' "$tmp/py-nouv/apps/api/bin/perf-start.txt" || fail "PRF-1 : sans uv, le démarrage n'est pas comparé à la version de base dans le conteneur"
for want in 'no uv on this machine, make lint in the toolchain container' 'no uv on this machine, make test in the toolchain container' \
  'coverage of the services' 'PRF-3: arch=' 'CONFORMANCE_EXEC: ok profile=full'; do
  gq -F "$want" "$tmp/check-nouv.log" || fail "principe 5 : make check sans uv n'a pas couvert « $want »"
done
# Témoin PRF-1 : la version courante démarre 0,6 s plus tard que la base (1 s dépassait le plafond de 3 s sur une machine lente) ; avec
# PERF_ENFORCE=1 (comme CI=true), make conformance échoue, dans le conteneur.
nmain="$tmp/py-nouv/apps/api/src/app/main.py"
cp "$nmain" "$tmp/main.py.nouv"
perl -0pi -e 's{(        pool = await open_pool)}{        await asyncio.sleep(0.6)  # witness: a slower start\n$1}' "$nmain"
gq -F 'witness: a slower start' "$nmain" || fail "témoin PRF-1 : ralentissement non posé"
PATH="$nouv" PERF_ENFORCE=1 PERF_BASELINE_DIR="$tmp/base-nouv" make -C "$tmp/py-nouv/apps/api" conformance >"$tmp/perf-witness.log" 2>&1 \
  && fail "témoin PRF-1 : un démarrage 0,6 s plus lent que la base reste vert"
gq -F 'against the base version' "$tmp/perf-witness.log" && gq -F 'above the reference' "$tmp/perf-witness.log" \
  || { show 30 "$tmp/perf-witness.log"; fail "témoin PRF-1 : échec sans la comparaison à la version de base"; }
cp "$tmp/main.py.nouv" "$nmain"
ok "PRF-1 dans le conteneur : démarrage comparé à la version de base ; témoin 0,6 s plus lent rouge avec PERF_ENFORCE=1"
ok "make check vert sans uv sur le poste : chaque cible du back dans l'image d'outils, base et image par le réseau Compose"

echo "═══ make dev : connexion réelle par Keycloak, de bout en bout (sans uv sur le poste) ═══"
# Le royaume de développement n'accepte que http://localhost:8000/auth/callback :
# le back de make dev écoute donc sur 8000 ; le fournisseur sur un port libre.
if (exec 3<>/dev/tcp/127.0.0.1/8000) 2>/dev/null; then fail "make dev : le port 8000 est occupé sur ce poste"; fi
idp_port="$(free_port)"
sed -i.bak -e "s/^IDP_PORT=.*/IDP_PORT=$idp_port/" -e "s#localhost:8080#localhost:$idp_port#g" "$p/.env" && rm -f "$p/.env.bak"
# SESSION_IDLE_TTL=1m : max_age de 60 s, éprouvé ci-dessous contre Keycloak (V3.3.2).
( cd "$p" && PATH="$nouv" SESSION_IDLE_TTL=1m exec make dev ) >"$tmp/make-dev.log" 2>&1 &
dev_pid=$!
ready=0
for _ in $(seq 1 300); do
  if curl -fsS -o /dev/null http://localhost:8000/readyz 2>/dev/null; then ready=1; break; fi
  kill -0 "$dev_pid" 2>/dev/null || break
  sleep 1
done
[[ "$ready" -eq 1 ]] || { show 40 "$tmp/make-dev.log"; fail "make dev : le back n'est pas prêt (PostgreSQL, Keycloak, migrations, API)"; }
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
# V3.3.2 : une session Keycloak encore ouverte reconnecte sans formulaire tant que
# l'authentification a moins de max_age (60 s ici) ; au-delà, Keycloak redemande le
# mot de passe.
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
gq -F 'no uv on this machine, make dev in the toolchain container' "$tmp/make-dev.log" || fail "make dev : l'image d'outils n'a pas été employée"
ok "make dev sans uv sur le poste : PostgreSQL, Keycloak, migrations et API ; connexion d'alice par le formulaire de Keycloak (PKCE), session HttpOnly, note créée avec le jeton CSRF, déconnexion révoquée"

echo "═══ make dev sans uv : l'environnement l'emporte sur le fichier, comme sur le poste ═══"
cp "$p/.env" "$tmp/env.keep"
sed -i.bak -e "s/^PORT=.*/PORT=8000/" -e "s#^OIDC_ISSUER=.*#OIDC_ISSUER=http://localhost:1/realms/absent#" \
  -e "s/^IDP_PORT=.*/IDP_PORT=1/" "$p/.env" && rm -f "$p/.env.bak"
eport="$(free_port)"
( cd "$p/apps/api" && PATH="$nouv" exec env PORT="$eport" IDP_PORT="$idp_port" OIDC_ISSUER="http://localhost:$idp_port/realms/app" \
    PUBLIC_BASE_URL="http://localhost:$eport" make dev ) >"$tmp/make-dev-env.log" 2>&1 &
dev_pid=$!
ready=0
for _ in $(seq 1 300); do
  if curl -fsS -o /dev/null "http://localhost:$eport/readyz" 2>/dev/null; then ready=1; break; fi
  kill -0 "$dev_pid" 2>/dev/null || break
  sleep 1
done
[[ "$ready" -eq 1 ]] || { show 40 "$tmp/make-dev-env.log"; fail "make dev sans uv : le back n'écoute pas sur le port fourni par l'environnement ($eport)"; }
if (exec 3<>/dev/tcp/127.0.0.1/8000) 2>/dev/null; then fail "make dev sans uv : le port du fichier (8000) est publié malgré l'environnement"; fi
curl -sS -D "$tmp/login-env.h" -o /dev/null "http://localhost:$eport/auth/login"
authz="$(sed -n 's/^[Ll]ocation: //p' "$tmp/login-env.h" | tr -d '\r')"
[[ "$authz" == "http://localhost:$idp_port/realms/app/protocol/openid-connect/auth?"* && "$authz" == *"redirect_uri=http%3A%2F%2Flocalhost%3A$eport%2Fauth%2Fcallback"* ]] \
  || { cat "$tmp/login-env.h"; fail "make dev sans uv : l'émetteur ou l'adresse publique de l'environnement ne sont pas appliqués ($authz)"; }
docker stop -t 10 "$(basename "$p")-api-toolchain-dev" >/dev/null 2>&1 || fail "make dev sans uv : conteneur du back introuvable"
wait "$dev_pid" 2>/dev/null || true
foreign="$(find "$p/apps/api" ! -user "$(id -un)" | sed -n 1p)"
[[ -z "$foreign" ]] || fail "make dev en conteneur : l'arrêt laisse des fichiers qui n'appartiennent pas à l'utilisateur ($foreign)"
cp "$tmp/env.keep" "$p/.env"
ok "make dev sans uv : port, émetteur, port du fournisseur et adresse publique pris dans l'environnement avant le fichier"

echo "═══ CTR-4 : suite de conformité (run) contre le back démarré par make dev ═══"
conf="$(ls "$p"/infra/conformance/bin/conformance* 2>/dev/null | grep -v linux | sed -n 1p)"
[[ -n "$conf" && -x "$conf" ]] || fail "CTR-4 : suite non construite pour ce poste par make check"
"$conf" issuer --addr 127.0.0.1:0 --url-file "$tmp/issuer.url" >"$tmp/issuer.log" 2>&1 &
issuer_pid=$!
for _ in $(seq 1 50); do [[ -s "$tmp/issuer.url" ]] && break; sleep 0.1; done
iss="$(cat "$tmp/issuer.url")/a"
dport="$(free_port)"; mport="$(free_port)"
( cd "$p" && exec env OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT="$dport" \
    PUBLIC_BASE_URL="http://127.0.0.1:$dport" METRICS_ENABLED=true METRICS_ADDR="127.0.0.1:$mport" ROUTES_FILE="$tmp/dev-routes.jsonl" \
    make -s --no-print-directory -C apps/api dev LOCAL_DB=0 ) >"$tmp/dev-api.log" 2>"$tmp/dev-api.err" &
dev_pid=$!
for _ in $(seq 1 240); do curl -fsS -o /dev/null "http://127.0.0.1:$dport/readyz" 2>/dev/null && break; sleep 0.5; done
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
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null 2>&1
make -C "$p" migrate >"$tmp/migrate1.log" 2>&1 || { cat "$tmp/migrate1.log"; fail "DAT-1 : make migrate rouge sur base vide"; }
make -C "$p" migrate >"$tmp/migrate2.log" 2>&1 || { cat "$tmp/migrate2.log"; fail "DAT-1 : second make migrate rouge"; }
gq '"count":3' "$tmp/migrate1.log" && gq '"count":0' "$tmp/migrate2.log" || { cat "$tmp/migrate1.log" "$tmp/migrate2.log"; fail "DAT-1 : trois migrations puis aucune attendues"; }
ok "make migrate : 3 versions sur base vide, puis 0 (rejouable), étape séparée du démarrage"

echo "═══ EXP-1 : la commande migrate du README, telle quelle, sur l'image de production ═══"
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null 2>&1
image="$(basename "$p" | tr 'A-Z' 'a-z')-api:local"
gq -F 'docker run --rm -e DATABASE_URL=… <registre>/api:<version> migrate' "$api/README.md" || fail "EXP-1 : commande migrate du README changée"
docker run --rm --read-only --network "$(make -s -C "$p" compose-project)_default" \
  -e DATABASE_URL='postgres://app:dev-only-postgres@postgres:5432/app?sslmode=disable' "$image" migrate >"$tmp/migrate-image.log" 2>&1 \
  || { cat "$tmp/migrate-image.log"; fail "EXP-1 : la commande migrate du README échoue avec DATABASE_URL seule"; }
gq '"count":3' "$tmp/migrate-image.log" || { cat "$tmp/migrate-image.log"; fail "EXP-1 : migrations non appliquées par l'image"; }
ok "commande migrate du README : l'image, en lecture seule, applique les 3 migrations sur base vide avec DATABASE_URL seule"

echo "═══ Témoins : QLT-2 (seuil de couverture), SEC-6 (vulnérabilité), SEC-5 (secret) ═══"
make -C "$api" test COVER_MIN=101 >"$tmp/cover-witness.log" 2>&1 && fail "QLT-2 : un seuil de couverture inatteignable ne fait pas échouer make test"
gq 'minimum 101' "$tmp/cover-witness.log" || { show 20 "$tmp/cover-witness.log"; fail "QLT-2 : échec sans le contrôle du seuil"; }
cp "$api/pyproject.toml" "$tmp/pyproject.toml.bak"; cp "$api/uv.lock" "$tmp/uv.lock.bak"
( cd "$api" && uv add --quiet 'jinja2==2.11.2' ) >"$tmp/vuln-add.log" 2>&1 || { show 20 "$tmp/vuln-add.log"; fail "SEC-6 : témoin non posé"; }
make -C "$api" audit >"$tmp/audit-witness.log" 2>&1 && fail "SEC-6 : make audit vert malgré une dépendance vulnérable"
gq -E 'PYSEC-[0-9]+-[0-9]+|GHSA-[0-9a-z]{4}-[0-9a-z]{4}-[0-9a-z]{4}' "$tmp/audit-witness.log" || { show 20 "$tmp/audit-witness.log"; fail "SEC-6 : échec de make audit sans identifiant de vulnérabilité"; }
cp "$tmp/pyproject.toml.bak" "$api/pyproject.toml"; cp "$tmp/uv.lock.bak" "$api/uv.lock"
make -s -C "$api" audit >/dev/null 2>&1 || fail "SEC-6 : make audit rouge après retrait du témoin"
# Ce que la CI analyse : le contenu versionné du projet (une extraction neuve),
# sans les sorties ignorées de make (bin/, .venv/, caches).
scan_versioned() { # <journal>
  local dir="$tmp/scan.$RANDOM"
  mkdir -p "$dir" && git -C "$p" archive HEAD | tar -x -C "$dir"
  docker run --rm -v "$dir:/repo:ro" zricethezav/gitleaks:v8.30.1 dir /repo --no-banner --redact >"$1" 2>&1
}
( cd "$p" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "after make check" --allow-empty )
scan_versioned "$tmp/gitleaks.log" || { cat "$tmp/gitleaks.log"; fail "SEC-5 : gitleaks signale un secret dans le rendu"; }
printf 'aws_key_id = "%s%s"\n' AKIA Q7TZ3WXK5MPL2RYD > "$api/src/app/leak.txt"
( cd "$p" && git add -A && git -c user.email=t@t -c user.name=t commit -qm leak )
scan_versioned "$tmp/gitleaks2.log" && fail "SEC-5 : secret planté non détecté"
( cd "$p" && git reset -q --hard HEAD~1 )
ok "seuil de couverture imposé (témoin 101 % rouge) ; audit rouge sur jinja2 2.11.2 puis vert ; gitleaks vert sur le rendu, secret planté détecté"

echo "═══ MOD-1 : procédure d'ajout de domaine du README, exécutée, puis retrait de l'exemple ═══"
# Le domaine bookmarks suit le README sur ce rendu même : copie du domaine d'exemple et
# de ses tests, migration, contrat avec ses propres schémas, branchements hors des
# blocs example:begin/end ; make remove-example et make check tournent ensuite sur le
# projet enrichi (principe 6).
cp -R "$api/src/app/notes" "$api/src/app/bookmarks"
cp -R "$api/tests/unit/notes" "$api/tests/unit/bookmarks"
cp -R "$api/tests/integration/notes" "$api/tests/integration/bookmarks"
while IFS= read -r f; do
  perl -pi -e 's/Notes/Bookmarks/g; s/Note/Bookmark/g; s/notes/bookmarks/g; s/\bnote\b/bookmark/g' "$f"
done < <(find "$api/src/app/bookmarks" "$api/tests/unit/bookmarks" "$api/tests/integration/bookmarks" -name '*.py')
perl -pe 's/notes/bookmarks/g; s/Notes/Bookmarks/g; s/\bnote\b/bookmark/g; s/"0003"/"0004"/; s/"0002"/"0003"/; s/Revision ID: 0003/Revision ID: 0004/; s/Revises: 0002/Revises: 0003/' \
  "$api/migrations/versions/0003_notes.py" > "$api/migrations/versions/0004_bookmarks.py"
# Étape 5 du README : imports dans le premier bloc (au-dessus de « # isort: split »),
# branchement hors des blocs d'exemple, domaine ajouté aux deux listes des contrats d'imports.
perl -0pi -e 's/\n# isort: split\n/\nfrom app.bookmarks import router as bookmarks_router\nfrom app.bookmarks.dependencies import OWNERS as BOOKMARKS_OWNERS\nfrom app.users.dependencies import owner_directory as bookmarks_owners\n\n# isort: split\n/; s/(    app\.dependency_overrides\[OWNERS\] = owner_directory\n    # example:end\n)/$1    app.include_router(bookmarks_router.build_router())\n    app.dependency_overrides[BOOKMARKS_OWNERS] = bookmarks_owners\n/' "$api/src/app/main.py"
gq -F 'app.dependency_overrides[BOOKMARKS_OWNERS] = bookmarks_owners' "$api/src/app/main.py" && gq -F 'from app.bookmarks import router as bookmarks_router' "$api/src/app/main.py" \
  || fail "MOD-1 : branchement du domaine bookmarks non posé dans main.py"
perl -pi -e 's/^(  "app\.users",\n)/$1  "app.bookmarks",\n/' "$api/pyproject.toml"
[[ "$(grep -c '^  "app.bookmarks",$' "$api/pyproject.toml")" == 2 ]] || fail "MOD-1 : domaine bookmarks absent des deux listes des contrats d'imports"
yq -i '.paths["/v1/bookmarks"] = .paths["/v1/notes"] | .paths["/v1/bookmarks/{id}"] = .paths["/v1/notes/{id}"]
  | .components.schemas.Bookmark = .components.schemas.Note | .components.schemas.BookmarkPage = .components.schemas.NotePage
  | .components.schemas.BookmarkCreate = .components.schemas.NoteCreate | .components.schemas.BookmarkUpdate = .components.schemas.NoteUpdate
  | .components.parameters.BookmarkId = .components.parameters.NoteId
  | (.paths["/v1/bookmarks"], .paths["/v1/bookmarks/{id}"], .components.schemas.Bookmark, .components.schemas.BookmarkPage, .components.schemas.BookmarkCreate, .components.schemas.BookmarkUpdate)
      |= (.. |= (select(tag == "!!str") |= (sub("#/components/schemas/Note", "#/components/schemas/Bookmark") | sub("#/components/parameters/NoteId", "#/components/parameters/BookmarkId"))))
  | .paths["/v1/bookmarks"].get.operationId = "listBookmarks" | .paths["/v1/bookmarks"].post.operationId = "createBookmark"
  | .paths["/v1/bookmarks/{id}"].get.operationId = "getBookmark" | .paths["/v1/bookmarks/{id}"].patch.operationId = "updateBookmark"
  | .paths["/v1/bookmarks/{id}"].delete.operationId = "deleteBookmark"
  | .paths["/v1/bookmarks"].get.tags = ["bookmarks"] | .paths["/v1/bookmarks"].post.tags = ["bookmarks"]
  | .paths["/v1/bookmarks/{id}"].get.tags = ["bookmarks"] | .paths["/v1/bookmarks/{id}"].patch.tags = ["bookmarks"] | .paths["/v1/bookmarks/{id}"].delete.tags = ["bookmarks"]
  | .tags += [(.tags[] | select(.name == "notes") | .name = "bookmarks")]' "$api/openapi.yaml"
[[ "$(yq '[.paths["/v1/bookmarks"], .paths["/v1/bookmarks/{id}"]] | .. | select(tag == "!!str") | select(test("#/components/(schemas|parameters)/Note"))' "$api/openapi.yaml")" == "" ]] \
  || fail "MOD-1 : le contrat du domaine bookmarks renvoie encore aux schémas des notes"
make -C "$p" contract >"$tmp/mod-contract.log" 2>&1 || { show 20 "$tmp/mod-contract.log"; fail "MOD-1 : le contrat étendu échoue au linter (étape du README)"; }
( cd "$api" && PYTHONPATH=src uv run --frozen ruff format --quiet . && PYTHONPATH=src uv run --frozen ruff check --fix --quiet . ) >"$tmp/mod.log" 2>&1 \
  || { show 20 "$tmp/mod.log"; fail "MOD-1 : ruff (étape 6 du README) en échec sur le nouveau domaine"; }
make -C "$api" lint >>"$tmp/mod.log" 2>&1 || { show 40 "$tmp/mod.log"; fail "MOD-1 : make lint rouge après l'ajout du domaine"; }
make -C "$api" test >>"$tmp/mod.log" 2>&1 || { show 40 "$tmp/mod.log"; fail "MOD-1 : tests rouges après l'ajout du domaine"; }
ok "domaine bookmarks ajouté en suivant le README (copie, migration, câblage, contrat à schémas propres, contrat d'imports) : make lint et make test verts"
# Une base migrée avant le retrait de l'exemple, avec des données dans les trois tables.
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null 2>&1
make -C "$p" migrate >"$tmp/migrate-mod.log" 2>&1 && gq '"count":4' "$tmp/migrate-mod.log" \
  || { cat "$tmp/migrate-mod.log"; fail "MOD-1 : make migrate n'applique pas les quatre révisions (exemple et domaine ajouté)"; }
$dc exec -T postgres psql -U app -d app -v ON_ERROR_STOP=1 -qc "INSERT INTO users (issuer, subject) VALUES ('https://idp.invalid', 'kept');
  INSERT INTO notes (owner_id, title) SELECT id, 'old' FROM users; INSERT INTO bookmarks (owner_id, title) SELECT id, 'kept' FROM users;" >/dev/null \
  || fail "MOD-1 : données témoins non écrites dans la base migrée"

echo "═══ remove-example : back seul, sur le projet enrichi du domaine bookmarks ═══"
cp "$api/migrations/versions/0003_notes.py" "$tmp/0003_notes.py.before"
make -C "$p" remove-example >"$tmp/remove.log" 2>&1 || { cat "$tmp/remove.log"; fail "remove-example en échec (back seul)"; }
[[ ! -e "$api/src/app/notes" && ! -e "$api/tests/unit/notes" && ! -e "$api/tests/integration/notes" && ! -e "$p/packages/api-client" ]] \
  || fail "remove-example : notes encore présent, ou client créé sur un back seul"
# DAT-1 : l'historique reste (0003 inchangée), une dernière révision supprime la table.
cmp -s "$api/migrations/versions/0003_notes.py" "$tmp/0003_notes.py.before" || fail "remove-example : la révision 0003, déjà fusionnée, a changé"
gq -F 'down_revision: Final = "0003"' "$api/migrations/versions/0004_bookmarks.py" || fail "remove-example : la révision du domaine bookmarks a changé de parent"
gq -F 'down_revision: Final = "0004"' "$api/migrations/versions/0005_drop_notes.py" && gq -F 'DROP TABLE IF EXISTS notes' "$api/migrations/versions/0005_drop_notes.py" \
  && gq -F 'CREATE TABLE notes' "$api/migrations/versions/0005_drop_notes.py" \
  || fail "remove-example : pas de dernière révision qui supprime la table notes"
make -C "$p" migrate >"$tmp/migrate-removed.log" 2>&1 && gq '"count":1' "$tmp/migrate-removed.log" \
  || { cat "$tmp/migrate-removed.log"; fail "remove-example : la base migrée avant le retrait ne migre plus"; }
state="$($dc exec -T postgres psql -U app -d app -qAtc "SELECT to_regclass('notes') IS NULL, (SELECT count(*) FROM users), (SELECT count(*) FROM bookmarks), (SELECT version_num FROM alembic_version)")"
[[ "$state" == "t|1|1|0005" ]] || fail "remove-example : base après retrait inattendue ($state ; attendu : notes supprimée, utilisateur et favori gardés, version 0005)"
make -C "$p" migrate >"$tmp/migrate-removed2.log" 2>&1 && gq '"count":0' "$tmp/migrate-removed2.log" || fail "remove-example : second make migrate non vide"
gq -E 'app\.notes|notes_router' "$api/src/app/main.py" "$api/src/app/users/dependencies.py" && fail "remove-example : notes encore câblé"
[[ "$(yq '.paths | has("/v1/notes")' "$api/openapi.yaml")" == false ]] || fail "remove-example : /v1/notes encore dans le contrat"
gq -F 'bookmarks_router.build_router()' "$api/src/app/main.py" || fail "remove-example : le domaine ajouté par le README a perdu son branchement"
[[ "$(yq '.paths | has("/v1/bookmarks")' "$api/openapi.yaml")" == true && "$(yq '(.components.parameters | has("Cursor")) and (.components.parameters | has("Limit"))' "$api/openapi.yaml")" == true ]] \
  || fail "remove-example : le contrat du domaine bookmarks a perdu ses routes ou sa pagination"
[[ "$(make -s -C "$p" conformance-profile)" == core ]] || fail "remove-example : profil déduit ≠ core"
make -C "$p" check >"$tmp/check-core.log" 2>&1 || { show 60 "$tmp/check-core.log"; fail "remove-example : make check rouge après le retrait"; }
gq 'CONFORMANCE_EXEC: ok profile=core' "$tmp/check-core.log" || fail "remove-example : conformité pas en profil core"
CONFORMANCE_PROFILE=full make -C "$p" conformance >"$tmp/check-full.log" 2>&1 && fail "témoin : CONFORMANCE_PROFILE=full reste vert après le retrait des notes"
check_baseline_core "$p" 'à la charge du projet'
ok "back seul enrichi de bookmarks : notes retiré (code, tests, câblage, contrat), base déjà migrée qui migre encore (table notes supprimée, données gardées), bookmarks toujours branché, aucun client créé, make check vert en profil core, témoin full rouge, référentiel sans preuve de l'exemple"

echo "═══ remove-example : paire avec un front ═══"
render py-pair front_tech=react
pair="$tmp/py-pair"
isolate "$pair"
gq -F '/v1/notes' "$pair/packages/api-client/openapi.yaml" || fail "paire : client initial sans les notes"
make -C "$pair" remove-example >"$tmp/remove-pair.log" 2>&1 || { cat "$tmp/remove-pair.log"; fail "remove-example en échec (paire)"; }
gq -F '/v1/notes' "$pair/packages/api-client/openapi.yaml" && fail "paire : client non régénéré (opérations notes restantes)"
make -C "$pair" check >"$tmp/check-pair.log" 2>&1 || { show 60 "$tmp/check-pair.log"; fail "paire : make check rouge après remove-example"; }
gq 'CONFORMANCE_EXEC: ok profile=core' "$tmp/check-pair.log" || fail "paire : conformité pas en profil core"
check_baseline_core "$pair" 'à la charge du projet'
ok "paire python × react : client régénéré sans notes, make check vert en profil core, référentiel sans preuve de l'exemple"

echo "═══ Propreté : aucun conteneur du test ne reste hors des services Compose ═══"
left="$(docker ps -a --format '{{.Names}}' | grep -E '^api-image-test-|^py-(alone|nouv|pair)-api-toolchain' || true)"
[[ -z "$left" ]] || fail "conteneurs laissés par le test : $left"
ok "aucun conteneur d'image testée ni d'image d'outils restant ; les services Compose sont arrêtés à la sortie"

echo "✅ test-starter-python-api PASS (volet réel compris)"
