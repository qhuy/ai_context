# apps/api — Python back of the starter code (core/starter-python-api).
# The root Makefile (starter.mk) calls lint test build audit dev migrate
# conformance remove-example; README.md explains each target.
#
#   make lint            uv.lock up to date, ruff format and check, mypy --strict, lint-imports, architecture checks
#   make test            unit and integration tests on PostgreSQL, coverage >= 80 % (services, and auth, apart)
#   make build           two environments from uv.lock (identical), production image, image checks
#   make audit           known vulnerabilities (pip-audit on every locked package)
#   make dev             migrations, then the API (values of ../../.env, or ../../.env.example)
#   make migrate         migrations on DATABASE_URL (a separate step, never at start-up)
#   make conformance     conformance suite (infra/conformance) against this back, start-up measured
#   make remove-example  remove the example module notes (code, tests, wiring, contract; its table dropped by a last migration)
#
# Requires Docker and make. With uv on this machine (it brings the Python of
# .python-version), targets run here; without it, or with UV_IN_DOCKER=1, each
# target runs in the toolchain image (Dockerfile.toolchain) on the network of
# the local services. PostgreSQL for test, conformance, migrate and dev is
# started here (`make infra-db` at the root).

STARTER_TECH := python

UV       ?= uv
ROOT     := ../..
ENV_FILE := $(firstword $(wildcard $(ROOT)/.env) $(ROOT)/.env.example)
# One value of the env file; a value already in the environment wins.
env_value = $(shell grep -E '^$(1)=' $(ENV_FILE) 2>/dev/null | tail -n 1 | cut -d= -f2-)
TEST_DATABASE_URL ?= $(call env_value,TEST_DATABASE_URL)
IMAGE    ?= $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-api:local
COVER_MIN := 80
YQ_IMAGE  := mikefarah/yq:4.54.3
RUN       := $(UV) run --frozen
# The installed packages are compiled first, as in the image: a cold start without it took up to 4.8 s.
PYTEST    := UV_COMPILE_BYTECODE=1 $(RUN) pytest -q -p no:cacheprovider
export PYTHONPATH := src
export PYTHONDONTWRITEBYTECODE := 1

# Exports the values of the env file that the environment does not set.
LOAD_ENV = while IFS= read -r line || [ -n "$$line" ]; do \
    case "$$line" in ''|'\#'*) continue ;; esac; name="$${line%%=*}"; \
    case "$$name" in ''|*[!A-Za-z0-9_]*) continue ;; esac; \
    eval "isset=\$${$$name+x}"; [ -n "$$isset" ] || export "$$line"; \
  done < $(ENV_FILE)

# The local PostgreSQL of infra/compose.yaml is started when a target needs it;
# LOCAL_DB=0 uses the database URLs as they are (a database managed elsewhere).
LOCAL_DB ?= 1
DB_UP    = $(if $(filter 1,$(LOCAL_DB)),@$(MAKE) --no-print-directory -C $(ROOT) -f starter.mk infra-db)

# Toolchain container: chosen without uv on this machine, or with UV_IN_DOCKER=1;
# IN_TOOLCHAIN=1 marks the make that runs inside it.
HAS_UV    := $(shell $(UV) --version >/dev/null 2>&1 && echo yes)
CONTAINER := $(if $(filter 1,$(IN_TOOLCHAIN)),,$(if $(or $(filter 1,$(UV_IN_DOCKER)),$(if $(HAS_UV),,1)),1))
TOOLCHAIN ?= $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-api-toolchain
TOOLCHAIN_PLATFORM ?=

NEED_DB = @test -n "$(TEST_DATABASE_URL)" || { echo "apps/api: TEST_DATABASE_URL is required (see .env.example); start PostgreSQL with 'make infra-db' at the root"; exit 1; }
NEED_UV = @$(UV) --version >/dev/null 2>&1 || { echo "apps/api: uv is required: https://docs.astral.sh/uv/getting-started/installation/"; exit 1; }
# Coverage of one part of the code, against its own minimum (QLT-2).
COVER = cover() { v="$$(COVERAGE_FILE=bin/.coverage $(RUN) coverage report --include="$$1" --format=total)" || exit 1; \
  awk -v v="$$v" -v min=$(COVER_MIN) -v what="$$2" 'BEGIN { printf "coverage of %s: %s %% (minimum %s %%)\n", what, v, min; if (v == "" || v + 0 < min) exit 1 }'; }

.PHONY: lint test build audit dev migrate conformance remove-example

ifeq ($(CONTAINER),1)
# The same target, run by the make of the toolchain container: the project is
# mounted at /project, PostgreSQL is reached as postgres:5432 on the Compose
# network (the local URLs are rewritten), the identity provider as idp:8080,
# and the Docker socket builds and checks the image. The environment of the
# container lives in bin/ (never the .venv of this machine). Files written
# inside are given back to the user of this machine.
# PERF_BASELINE_DIR, the apps/api of the base version (its sources), is
# mounted read-only: make conformance inside compares the start with it (PRF-1).
# The values seen by the back are the same as on this machine: a variable of
# the environment wins over the env file (app_vars are passed as they are, the
# make inside loads the file for the others), and ports, hosts and addresses
# are computed from these effective values.
COMPOSE_NET = $(shell $(MAKE) -s --no-print-directory -C $(ROOT) -f starter.mk compose-project)_default
setting     = $(or $($(1)),$(call env_value,$(1)),$(2))
app_vars    = PORT LISTEN_HOST PUBLIC_BASE_URL WEB_APP_URL CORS_ALLOWED_ORIGINS CLIENT_IP_HEADER ROUTES_FILE LOG_LEVEL \
  METRICS_ENABLED METRICS_ADDR OIDC_ISSUER OIDC_AUDIENCE OIDC_CLIENT_ID SESSION_TTL SESSION_IDLE_TTL SHUTDOWN_GRACE \
  POSTGRES_PORT IDP_PORT
PG_PORT     = $(call setting,POSTGRES_PORT,5432)
IDP_PORT_V  = $(call setting,IDP_PORT,8080)
API_PORT    = $(call setting,PORT,8000)
API_HOST    = $(call setting,LISTEN_HOST,127.0.0.1)
METRICS_AT  = $(call setting,METRICS_ADDR,127.0.0.1:9090)
METRICS_PORT = $(lastword $(subst :, ,$(METRICS_AT)))
to_net      = $(subst 127.0.0.1:$(PG_PORT),postgres:5432,$(subst localhost:$(PG_PORT),postgres:5432,$(1)))
to_idp      = $(subst 127.0.0.1:$(IDP_PORT_V),idp:8080,$(subst localhost:$(IDP_PORT_V),idp:8080,$(1)))
DISCOVERY   = $(call setting,OIDC_DISCOVERY_URL,$(patsubst %/,%,$(call setting,OIDC_ISSUER))/.well-known/openid-configuration)
JWKS_URL    = $(call setting,OIDC_JWKS_URL)
DEV_ARGS    = $(if $(filter dev,$@),--name $(TOOLCHAIN)-dev -p $(API_HOST):$(API_PORT):$(API_PORT) \
  $(if $(filter true TRUE True 1 t T,$(call setting,METRICS_ENABLED)),-p $(firstword $(subst :, ,$(METRICS_AT))):$(METRICS_PORT):$(METRICS_PORT)) \
  -e LISTEN_HOST=0.0.0.0 -e METRICS_ADDR=0.0.0.0:$(METRICS_PORT) -e OIDC_DISCOVERY_URL='$(call to_idp,$(DISCOVERY))' \
  $(if $(JWKS_URL),-e OIDC_JWKS_URL='$(call to_idp,$(JWKS_URL))'))

lint test build audit dev migrate conformance remove-example:
	@$(MAKE) --no-print-directory -C $(ROOT) -f starter.mk infra-db
	@echo "apps/api: no uv on this machine, make $@ in the toolchain container $(TOOLCHAIN)"
	@docker build -q $(if $(TOOLCHAIN_PLATFORM),--platform $(TOOLCHAIN_PLATFORM)) -t $(TOOLCHAIN) -f Dockerfile.toolchain . >/dev/null
	docker run --rm --init $(shell [ -t 0 ] && echo -it) $(if $(TOOLCHAIN_PLATFORM),--platform $(TOOLCHAIN_PLATFORM)) \
	  -v "$(abspath $(ROOT)):/project" -w /project/apps/api --network $(COMPOSE_NET) -v /var/run/docker.sock:/var/run/docker.sock \
	  $(foreach v,$(app_vars),-e $(v)) -e IN_TOOLCHAIN=1 -e LOCAL_DB=0 -e HOST_IDS=$$(id -u):$$(id -g) -e CI -e PERF_ENFORCE -e PERF_BASELINE_IMAGE -e COVER_MIN -e CONFORMANCE_PROFILE -e DOCKER_DEFAULT_PLATFORM \
	  $(if $(PERF_BASELINE_DIR),-v "$(abspath $(PERF_BASELINE_DIR)):/perf-base:ro" -e PERF_BASELINE_DIR=/perf-base) \
	  -e TEST_DATABASE_URL='$(call to_net,$(TEST_DATABASE_URL))' -e DATABASE_URL='$(call to_net,$(or $(DATABASE_URL),$(call env_value,DATABASE_URL)))' \
	  -e API_IMAGE_NETWORK=$(COMPOSE_NET) -e IMAGE=$(IMAGE) -e UV_PROJECT_ENVIRONMENT=/project/apps/api/bin/.venv-toolchain \
	  -e UV_CACHE_DIR=/project/apps/api/bin/.uv-cache -e GOMODCACHE=/project/apps/api/bin/.go/mod -e GOCACHE=/project/apps/api/bin/.go/cache \
	  $(DEV_ARGS) $(TOOLCHAIN) sh -c 'trap "s=1; kill -TERM \$$p 2>/dev/null" INT TERM; make --no-print-directory $@ & p=$$!; [ -z "$$s" ] || kill -TERM $$p; wait $$p; rc=$$?; while kill -0 $$p 2>/dev/null; do wait $$p; rc=$$?; done; chown -R "$$HOST_IDS" /project/apps/api /project/infra/conformance /project/packages 2>/dev/null; exit $$rc'

else
lint:
	$(NEED_UV)
	$(UV) lock --check
	$(UV) sync --frozen --quiet
	$(RUN) ruff format --check .
	$(RUN) ruff check .
	$(RUN) mypy
	$(RUN) lint-imports
	$(PYTEST) tests/unit/test_architecture.py
	@echo "lint: architecture checks passed (mutable globals, constant SQL, cryptographic randomness, routes and rights of the contract, ports wired)"

test:
	$(NEED_UV)
	$(NEED_DB)
	$(DB_UP)
	@mkdir -p bin && rm -f bin/.coverage
	TEST_DATABASE_URL='$(TEST_DATABASE_URL)' REQUIRE_DB=1 COVERAGE_FILE=bin/.coverage $(PYTEST) --cov=src/app --cov-report=
	@$(COVER); cover 'src/app/*/service.py' 'the services' && cover 'src/app/auth/*' 'auth'

build:
	$(NEED_UV)
	@rm -rf bin/env-a bin/env-b && mkdir -p bin
	UV_PROJECT_ENVIRONMENT=bin/env-a $(UV) sync --frozen --no-dev --no-install-project --quiet
	UV_PROJECT_ENVIRONMENT=bin/env-b $(UV) sync --frozen --no-dev --no-install-project --quiet
	@# RECORD lists the entry-point scripts, whose first line names their own environment: left out.
	@for e in env-a env-b; do (cd bin/$$e && find lib -type f -not -path '*/__pycache__/*' -not -path '*.dist-info/RECORD' \
	  | LC_ALL=C sort | xargs shasum -a 256) > bin/$$e.sums; done; \
	  cmp -s bin/env-a.sums bin/env-b.sums || { echo "build: two environments from uv.lock differ (not reproducible)"; diff bin/env-a.sums bin/env-b.sums | head; exit 1; }; \
	  rm -rf bin/env-a bin/env-b; echo "build: two environments from uv.lock are identical ($$(wc -l < bin/env-a.sums | tr -d ' ') files)"
	docker build -t $(IMAGE) .
	API_IMAGE=$(IMAGE) PERF_REPORT=$(CURDIR)/bin/perf-image.txt $(PYTEST) -s tests/integration/test_image.py
	@echo "PRF-3: $$(cat bin/perf-image.txt)"

audit:
	$(NEED_UV)
	@mkdir -p bin
	$(UV) export --frozen --all-groups --format requirements-txt --no-emit-project --quiet -o bin/requirements-audit.txt
	$(RUN) pip-audit --strict --disable-pip --require-hashes --progress-spinner off -r bin/requirements-audit.txt
	@echo "audit: no known vulnerability in the $$(grep -c '==' bin/requirements-audit.txt) locked packages"

migrate:
	$(NEED_UV)
	$(DB_UP)
	@$(LOAD_ENV); $(RUN) python -m app migrate

dev:
	$(NEED_UV)
	$(DB_UP)
	@$(UV) sync --frozen --quiet
	@$(LOAD_ENV); $(RUN) python -m app migrate && exec $(RUN) python -m app

conformance:
	$(NEED_UV)
	$(NEED_DB)
	$(DB_UP)
	@rm -f bin/perf-start.txt && mkdir -p bin
	@TEST_DATABASE_URL='$(TEST_DATABASE_URL)' REQUIRE_DB=1 CONFORMANCE=1 CONFORMANCE_PROFILE='$(CONFORMANCE_PROFILE)' \
	  PERF_REPORT=$(CURDIR)/bin/perf-start.txt $(PYTEST) -s tests/integration/test_conformance.py; rc=$$?; \
	  [ ! -f bin/perf-start.txt ] || echo "PRF-1: $$(tr '\n' ' ' < bin/perf-start.txt)"; exit $$rc

# Removes the example module: its package and tests, its migration, its wiring
# (blocks between "example:begin" and "example:end" in src/app/main.py and
# pyproject.toml), the routes of the contract,
# and the proofs it gives in docs/security-baseline.md. The contract is edited
# with yq v4 (local, or the pinned image).
# Perl filter of remove-example for docs/security-baseline.md: drops the proofs
# of the notes example (its tests, and the conformance cases of the full profile
# only, FULL); a row left without proof becomes the project's (MENTION).
export STRIP_EXAMPLE_PROOFS = next if /^\| `notes` \(/; if (/^(\| V\d[^|]*\|[^|]*\| )(.*`.*?) \|\s*$$/) { my ($$head, $$p) = ($$1, $$2); my @keep = grep { !m{tests/(?:unit|integration)/notes/} && !($$ENV{FULL} ne "" && m{^`conformance \S+ (?:$$ENV{FULL})`$$}) } split /, /, $$p; $$_ = $$head . (@keep ? join(", ", @keep) : $$ENV{MENTION}) . " |\n"; } print;

remove-example:
	@# History stays: a merged migration is never changed, so 0003 is kept as it is
	@# and a last revision drops the table; going down recreates it for 0003.
	@v=migrations/versions; if [ -f $$v/0003_notes.py ] && ! ls $$v/*_drop_notes.py >/dev/null 2>&1; then \
	  last=$$(ls $$v | sed -n 's/^\([0-9][0-9][0-9][0-9]\)_.*\.py$$/\1/p' | sort | tail -1); \
	  head=$$(sed -n 's/^revision: Final = "\(.*\)"$$/\1/p' $$v/$${last}_*.py); \
	  [ -n "$$head" ] || { echo "remove-example: no revision found in $$v/$${last}_*.py" >&2; exit 1; }; \
	  restore=$$(sed -n '/^_UP: Final = ($$/,/^)$$/p' $$v/0003_notes.py | sed '1s/^_UP:/_RESTORE:/'); \
	  [ -n "$$restore" ] || { echo "remove-example: statements of $$v/0003_notes.py not found" >&2; exit 1; }; \
	  next=$$(printf '%04d' "$$(expr "$$last" + 1)"); \
	  printf '%s\n' '"""Drop the table of the example module notes, removed by ``make remove-example``.' '' \
	    'A database migrated before the removal still has it; a new one has it from 0003 until' \
	    'here. Revision 0003 stays as it is (a merged migration is never changed): going down' \
	    'recreates the table as 0003 made it, so that 0003 can go down in its turn.' '' \
	    "Revision ID: $$next" "Revises: $$head" '"""' '' \
	    'from typing import Final' '' 'from alembic import op' '' "revision: Final = \"$$next\"" "down_revision: Final = \"$$head\"" \
	    'branch_labels: Final = None' 'depends_on: Final = None' '' "$$restore" '' '' 'def upgrade() -> None:' \
	    '    """Drop the example table where it exists."""' '    op.execute("DROP TABLE IF EXISTS notes")' '' '' \
	    'def downgrade() -> None:' '    """Recreate the example table as revision 0003 made it, one statement at a time."""' \
	    '    for statement in _RESTORE:' '        op.execute(statement)' > $$v/$${next}_drop_notes.py; \
	  echo "remove-example: revision 0003 kept as it is, $$next drops the table notes"; fi
	rm -rf src/app/notes tests/unit/notes tests/integration/notes
	@for f in src/app/main.py pyproject.toml; do \
	  sed '/example:begin/,/example:end/d' "$$f" > "$$f.tmp" && mv "$$f.tmp" "$$f"; done
	@yq=yq; yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.' || yq="docker run --rm -i $(YQ_IMAGE)"; \
	  $$yq 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"]) | del(.components.schemas.Note) | del(.components.schemas.NotePage) | del(.components.schemas.NoteCreate) | del(.components.schemas.NoteUpdate) | del(.components.parameters.NoteId) | .tags |= map(select(.name != "notes")) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Cursor")] | length) == 0); del(.components.parameters.Cursor)) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Limit")] | length) == 0); del(.components.parameters.Limit))' \
	  - < openapi.yaml > openapi.yaml.tmp && mv openapi.yaml.tmp openapi.yaml
	@doc=$(ROOT)/docs/security-baseline.md; if [ -f "$$doc" ]; then \
	  FULL="$$(sed -n 's/.*name: "\([^"]*\)", fullOnly: true.*/\1/p' $(ROOT)/infra/conformance/*.go | paste -sd'|' -)" \
	  MENTION="$$(grep -q 'à la charge du projet' "$$doc" && echo 'à la charge du projet' || echo "project's responsibility")" \
	  perl -i -ne "$$STRIP_EXAMPLE_PROOFS" "$$doc" && echo "remove-example: proofs of the example removed from docs/security-baseline.md"; fi
	@echo "remove-example: notes removed from apps/api (code, tests, migration, wiring, contract)"
endif
