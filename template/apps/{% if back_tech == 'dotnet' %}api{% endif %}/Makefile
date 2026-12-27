# apps/api — .NET back of the starter code (core/starter-dotnet-api).
# The root Makefile (starter.mk) calls lint test build audit dev migrate
# conformance remove-example; README.md explains each target.
#
#   make lint            locked restore, dotnet format, build with analyzers (warnings are errors), architecture checks
#   make test            unit and integration tests on PostgreSQL, coverage >= 80 % (Auth and Modules)
#   make build           publish twice (reproducible), production image, image checks
#   make audit           known vulnerabilities (dotnet list package --vulnerable)
#   make dev             migrations, then the API (values of ../../.env, or ../../.env.example)
#   make migrate         migrations on DATABASE_URL (a separate step, never at start-up)
#   make conformance     conformance suite (infra/conformance) against this back, start-up measured
#   make remove-example  remove the example module Notes (code, tests, migration, contract)
#
# Requires Docker and make. With a local .NET SDK (version of global.json),
# targets run on this machine; without it, or with DOTNET_IN_DOCKER=1, each
# target runs in the toolchain image (Dockerfile.toolchain) on the network of
# the local services. PostgreSQL for test, conformance, migrate and dev is
# started here (`make infra-db` at the root).

STARTER_TECH := dotnet

DOTNET   ?= dotnet
CONFIG   ?= Release
ROOT     := ../..
ENV_FILE := $(firstword $(wildcard $(ROOT)/.env) $(ROOT)/.env.example)
# One value of the env file; a value already in the environment wins.
env_value = $(shell grep -E '^$(1)=' $(ENV_FILE) 2>/dev/null | tail -n 1 | cut -d= -f2-)
TEST_DATABASE_URL ?= $(call env_value,TEST_DATABASE_URL)
IMAGE    ?= $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-api:local
COVER_MIN := 80
YQ_IMAGE  := mikefarah/yq:4.54.3
TESTS     := --project tests/Api.Tests -c $(CONFIG)
export DOTNET_CLI_TELEMETRY_OPTOUT := 1
export DOTNET_NOLOGO := 1
export DOTNET_SKIP_FIRST_TIME_EXPERIENCE := 1
export DOTNET_CLI_UI_LANGUAGE := en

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

# Toolchain container: chosen without a local .NET SDK of global.json, or with
# DOTNET_IN_DOCKER=1; IN_TOOLCHAIN=1 marks the make that runs inside it.
HAS_DOTNET := $(shell $(DOTNET) --version >/dev/null 2>&1 && echo yes)
CONTAINER  := $(if $(filter 1,$(IN_TOOLCHAIN)),,$(if $(or $(filter 1,$(DOTNET_IN_DOCKER)),$(if $(HAS_DOTNET),,1)),1))
TOOLCHAIN  ?= $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-api-toolchain
TOOLCHAIN_PLATFORM ?=

NEED_DB     = @test -n "$(TEST_DATABASE_URL)" || { echo "apps/api: TEST_DATABASE_URL is required (see .env.example); start PostgreSQL with 'make infra-db' at the root"; exit 1; }
NEED_DOTNET = @$(DOTNET) --version >/dev/null 2>&1 || { echo "apps/api: the .NET SDK of global.json is required: https://dotnet.microsoft.com/download"; exit 1; }

.PHONY: lint test build audit dev migrate conformance remove-example

ifeq ($(CONTAINER),1)
# The same target, run by the make of the toolchain container: the project is
# mounted at /project, PostgreSQL is reached as postgres:5432 on the Compose
# network (the local URLs are rewritten), the identity provider as idp:8080,
# and the Docker socket builds and checks the image. Files written inside are
# given back to the user of this machine.
# PERF_BASELINE_BIN, the back of the base version (the apphost of a Linux
# publication of the platform of the container), is mounted read-only with its
# folder: make conformance inside compares the start with it (PRF-1).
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
	@echo "apps/api: no local .NET SDK, make $@ in the toolchain container $(TOOLCHAIN)"
	@docker build -q $(if $(TOOLCHAIN_PLATFORM),--platform $(TOOLCHAIN_PLATFORM)) -t $(TOOLCHAIN) -f Dockerfile.toolchain . >/dev/null
	docker run --rm --init $(shell [ -t 0 ] && echo -it) $(if $(TOOLCHAIN_PLATFORM),--platform $(TOOLCHAIN_PLATFORM)) \
	  -v "$(abspath $(ROOT)):/project" -w /project/apps/api --network $(COMPOSE_NET) -v /var/run/docker.sock:/var/run/docker.sock \
	  $(foreach v,$(app_vars),-e $(v)) -e IN_TOOLCHAIN=1 -e LOCAL_DB=0 -e HOST_IDS=$$(id -u):$$(id -g) -e CI -e PERF_ENFORCE -e PERF_BASELINE_IMAGE -e COVER_MIN -e CONFORMANCE_PROFILE -e DOCKER_DEFAULT_PLATFORM \
	  $(if $(PERF_BASELINE_BIN),-v "$(abspath $(dir $(PERF_BASELINE_BIN))):/perf-base:ro" -e PERF_BASELINE_BIN=/perf-base/$(notdir $(PERF_BASELINE_BIN))) \
	  -e TEST_DATABASE_URL='$(call to_net,$(TEST_DATABASE_URL))' -e DATABASE_URL='$(call to_net,$(or $(DATABASE_URL),$(call env_value,DATABASE_URL)))' \
	  -e API_IMAGE_NETWORK=$(COMPOSE_NET) -e IMAGE=$(IMAGE) -e NUGET_PACKAGES=/project/apps/api/bin/.nuget/packages \
	  -e DOTNET_CLI_HOME=/project/apps/api/bin/.dotnet -e GOMODCACHE=/project/apps/api/bin/.go/mod -e GOCACHE=/project/apps/api/bin/.go/cache \
	  $(DEV_ARGS) $(TOOLCHAIN) sh -c 'trap "s=1; kill -TERM \$$p 2>/dev/null" INT TERM; make --no-print-directory $@ & p=$$!; [ -z "$$s" ] || kill -TERM $$p; wait $$p; rc=$$?; while kill -0 $$p 2>/dev/null; do wait $$p; rc=$$?; done; chown -R "$$HOST_IDS" /project/apps/api /project/infra/conformance /project/packages 2>/dev/null; exit $$rc'

else
lint:
	$(NEED_DOTNET)
	$(DOTNET) restore Api.slnx --locked-mode
	$(DOTNET) format Api.slnx --verify-no-changes --no-restore
	@echo "dotnet format: no file to format"
	$(DOTNET) build Api.slnx -c $(CONFIG) --no-restore -warnaserror
	$(DOTNET) test $(TESTS) --no-build --filter 'FullyQualifiedName~Architecture'
	@echo "lint: ArchitectureTests passed (module and layer boundaries, mutable static state, wiring, contract routes, constant SQL)"

test:
	$(NEED_DOTNET)
	$(NEED_DB)
	$(DB_UP)
	@rm -rf bin/coverage && mkdir -p bin/coverage
	TEST_DATABASE_URL='$(TEST_DATABASE_URL)' REQUIRE_DB=1 $(DOTNET) test $(TESTS) --coverlet --coverlet-output-format cobertura \
	  --coverlet-include '[Api]Api.Auth.*' --coverlet-include '[Api]Api.Modules.*' --results-directory $(CURDIR)/bin/coverage
	@rate="$$(sed -n 's/.*<coverage line-rate="\([0-9.]*\)".*/\1/p' bin/coverage/*.xml | head -n 1)"; \
	  awk -v r="$$rate" -v min=$(COVER_MIN) 'BEGIN { v = r * 100; printf "coverage of Auth and Modules: %.1f %% (minimum %s %%)\n", v, min; if (r == "" || v + 0 < min) exit 1 }'

build:
	$(NEED_DOTNET)
	@rm -rf bin/publish bin/publish.again
	$(DOTNET) build src/Api -c $(CONFIG) --no-incremental
	$(DOTNET) publish src/Api -c $(CONFIG) --no-build -o bin/publish
	$(DOTNET) build src/Api -c $(CONFIG) --no-incremental
	$(DOTNET) publish src/Api -c $(CONFIG) --no-build -o bin/publish.again
	@diff -r bin/publish bin/publish.again >/dev/null || { echo "build: two builds of the same sources differ (not reproducible)"; exit 1; }
	@rm -rf bin/publish.again; echo "build: publish output identical on two builds"
	docker build -t $(IMAGE) .
	API_IMAGE=$(IMAGE) PERF_REPORT=$(CURDIR)/bin/perf-image.txt $(DOTNET) test $(TESTS) --filter 'FullyQualifiedName~ImageTests' --output Detailed
	@echo "PRF-3: $$(cat bin/perf-image.txt)"

audit:
	$(NEED_DOTNET)
	$(DOTNET) restore Api.slnx
	@out="$$($(DOTNET) list Api.slnx package --vulnerable --include-transitive 2>&1)"; rc=$$?; echo "$$out"; \
	  if [ $$rc -ne 0 ] || echo "$$out" | grep -q 'has the following vulnerable packages'; then echo "audit: vulnerable packages, or the check failed"; exit 1; fi; \
	  [ "$$(echo "$$out" | grep -c 'has no vulnerable packages')" -ge 2 ] || { echo "audit: the vulnerability data could not be read"; exit 1; }; \
	  echo "audit: no vulnerable package"

migrate:
	$(NEED_DOTNET)
	$(DB_UP)
	@$(DOTNET) publish src/Api -c $(CONFIG) -o bin/dev -v q >/dev/null
	@$(LOAD_ENV); bin/dev/Api migrate

dev:
	$(NEED_DOTNET)
	$(DB_UP)
	@$(DOTNET) publish src/Api -c $(CONFIG) -o bin/dev -v q >/dev/null
	@$(LOAD_ENV); bin/dev/Api migrate && exec bin/dev/Api

conformance:
	$(NEED_DOTNET)
	$(NEED_DB)
	$(DB_UP)
	$(DOTNET) publish src/Api -c $(CONFIG) -o bin/publish
	@rm -f bin/conformance.txt bin/perf-start.txt
	@TEST_DATABASE_URL='$(TEST_DATABASE_URL)' REQUIRE_DB=1 CONFORMANCE=1 CONFORMANCE_PROFILE='$(CONFORMANCE_PROFILE)' API_BINARY=$(CURDIR)/bin/publish/Api \
	  CONFORMANCE_REPORT=$(CURDIR)/bin/conformance.txt PERF_REPORT=$(CURDIR)/bin/perf-start.txt \
	  $(DOTNET) test $(TESTS) --filter 'FullyQualifiedName~ConformanceTests' --output Detailed; rc=$$?; \
	  cat bin/conformance.txt 2>/dev/null; [ ! -f bin/perf-start.txt ] || echo "PRF-1: $$(tr '\n' ' ' < bin/perf-start.txt)"; exit $$rc

# Removes the example module: its folders (code and tests), its migration,
# its wiring (blocks between "example:begin" and "example:end" in Program.cs),
# the routes of the contract, and the proofs it gives in
# docs/security-baseline.md. The contract is edited with yq v4 (local, or the
# pinned image).
# Perl filter of remove-example for docs/security-baseline.md: drops the proofs
# of the notes example (its tests, and the conformance cases of the full profile
# only, FULL); a row left without proof becomes the project's (MENTION).
export STRIP_EXAMPLE_PROOFS = next if /^\| `notes` \(/; if (/^(\| V\d[^|]*\|[^|]*\| )(.*`.*?) \|\s*$$/) { my ($$head, $$p) = ($$1, $$2); my @keep = grep { !m{Modules/Notes/} && !($$ENV{FULL} ne "" && m{^`conformance \S+ (?:$$ENV{FULL})`$$}) } split /, /, $$p; $$_ = $$head . (@keep ? join(", ", @keep) : $$ENV{MENTION}) . " |\n"; } print;

remove-example:
	rm -rf src/Api/Modules/Notes tests/Api.Tests/Modules/Notes src/Api/Migrations/0003_notes.sql
	@sed '/example:begin/,/example:end/d' src/Api/Program.cs > src/Api/Program.cs.tmp && mv src/Api/Program.cs.tmp src/Api/Program.cs
	@yq=yq; yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.' || yq="docker run --rm -i $(YQ_IMAGE)"; \
	  $$yq 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"]) | del(.components.schemas.Note) | del(.components.schemas.NotePage) | del(.components.schemas.NoteCreate) | del(.components.schemas.NoteUpdate) | del(.components.parameters.NoteId) | .tags |= map(select(.name != "notes")) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Cursor")] | length) == 0); del(.components.parameters.Cursor)) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Limit")] | length) == 0); del(.components.parameters.Limit))' \
	  - < openapi.yaml > openapi.yaml.tmp && mv openapi.yaml.tmp openapi.yaml
	@doc=$(ROOT)/docs/security-baseline.md; if [ -f "$$doc" ]; then \
	  FULL="$$(sed -n 's/.*name: "\([^"]*\)", fullOnly: true.*/\1/p' $(ROOT)/infra/conformance/*.go | paste -sd'|' -)" \
	  MENTION="$$(grep -q 'à la charge du projet' "$$doc" && echo 'à la charge du projet' || echo "project's responsibility")" \
	  perl -i -ne "$$STRIP_EXAMPLE_PROOFS" "$$doc" && echo "remove-example: proofs of the example removed from docs/security-baseline.md"; fi
	@echo "remove-example: Notes removed from apps/api (code, tests, migration, wiring, contract)"
endif
