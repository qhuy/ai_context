# apps/api — Go back of the starter code (core/starter-go-api).
# The root Makefile (starter.mk) calls lint test build audit dev migrate
# conformance remove-example; README.md explains each target.
#
#   make lint            gofmt, go vet, golangci-lint, architecture checks, sqlc code and go.mod up to date
#   make test            unit and integration tests (-race) on PostgreSQL, coverage >= 80 % (auth and domains)
#   make build           static binary twice (reproducible), production image, image checks
#   make audit           known vulnerabilities (govulncheck)
#   make dev             migrations, then the API (values of ../../.env, or ../../.env.example)
#   make migrate         migrations on DATABASE_URL (a separate step, never at start-up)
#   make conformance     conformance suite (infra/conformance) against this back
#   make generate        regenerate the sqlc code from queries.sql and the migrations
#   make remove-example  remove the example module notes (code, migration, contract, tests)
#
# Requires Docker and make. With a local Go (version of go.mod, toolchain
# downloaded by go when older) and a C compiler for -race, targets run on this
# machine; without Go, or with GO_IN_DOCKER=1, each target runs in the
# toolchain image (Dockerfile.toolchain) on the network of the local services.
# PostgreSQL for test, conformance, migrate and dev is started here
# (`make infra-db` at the root).

STARTER_TECH := go

GO       ?= go
ROOT     := ../..
ENV_FILE := $(firstword $(wildcard $(ROOT)/.env) $(ROOT)/.env.example)
# One value of the env file; a value already in the environment wins.
env_value = $(shell grep -E '^$(1)=' $(ENV_FILE) 2>/dev/null | tail -n 1 | cut -d= -f2-)
TEST_DATABASE_URL ?= $(call env_value,TEST_DATABASE_URL)
IMAGE    ?= $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-api:local
COVER_MIN := 80
YQ_IMAGE  := mikefarah/yq:4.54.3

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

# Toolchain container: chosen without a local Go, or with GO_IN_DOCKER=1;
# IN_TOOLCHAIN=1 marks the make that runs inside it.
HAS_GO    := $(shell $(GO) version >/dev/null 2>&1 && echo yes)
CONTAINER := $(if $(filter 1,$(IN_TOOLCHAIN)),,$(if $(or $(filter 1,$(GO_IN_DOCKER)),$(if $(HAS_GO),,1)),1))
TOOLCHAIN ?= $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-api-toolchain
TOOLCHAIN_PLATFORM ?=

NEED_DB = @test -n "$(TEST_DATABASE_URL)" || { echo "apps/api: TEST_DATABASE_URL is required (see .env.example); start PostgreSQL with 'make infra-db' at the root"; exit 1; }
NEED_GO = @$(GO) version >/dev/null 2>&1 || { echo "apps/api: Go is required (version in go.mod): https://go.dev/dl/"; exit 1; }

.PHONY: lint test build audit dev migrate conformance generate remove-example

ifeq ($(CONTAINER),1)
# The same target, run by the make of the toolchain container: the project is
# mounted at /project, PostgreSQL is reached as postgres:5432 on the Compose
# network (the local URLs are rewritten), the identity provider as idp:8080,
# and the Docker socket builds and checks the image. Files written inside are
# given back to the user of this machine.
# PERF_BASELINE_BIN, the back of the base version (a Linux binary of the
# platform of the container), is mounted read-only: make conformance inside
# compares the start with it (PRF-1).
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

lint test build audit dev migrate conformance generate remove-example:
	@$(MAKE) --no-print-directory -C $(ROOT) -f starter.mk infra-db
	@echo "apps/api: no local Go, make $@ in the toolchain container $(TOOLCHAIN)"
	@docker build -q $(if $(TOOLCHAIN_PLATFORM),--platform $(TOOLCHAIN_PLATFORM)) -t $(TOOLCHAIN) -f Dockerfile.toolchain . >/dev/null
	docker run --rm --init $(shell [ -t 0 ] && echo -it) $(if $(TOOLCHAIN_PLATFORM),--platform $(TOOLCHAIN_PLATFORM)) \
	  -v "$(abspath $(ROOT)):/project" -w /project/apps/api --network $(COMPOSE_NET) -v /var/run/docker.sock:/var/run/docker.sock \
	  $(foreach v,$(app_vars),-e $(v)) -e IN_TOOLCHAIN=1 -e LOCAL_DB=0 -e HOST_IDS=$$(id -u):$$(id -g) -e CI -e PERF_ENFORCE -e COVER_MIN -e CONFORMANCE_PROFILE -e DOCKER_DEFAULT_PLATFORM \
	  $(if $(PERF_BASELINE_BIN),-v "$(abspath $(PERF_BASELINE_BIN)):/perf-base/api:ro" -e PERF_BASELINE_BIN=/perf-base/api) \
	  -e TEST_DATABASE_URL='$(call to_net,$(TEST_DATABASE_URL))' -e DATABASE_URL='$(call to_net,$(or $(DATABASE_URL),$(call env_value,DATABASE_URL)))' \
	  -e API_IMAGE_NETWORK=$(COMPOSE_NET) -e IMAGE=$(IMAGE) -e GOMODCACHE=/project/apps/api/bin/.go/mod -e GOCACHE=/project/apps/api/bin/.go/cache \
	  $(DEV_ARGS) $(TOOLCHAIN) sh -c 'trap "s=1; kill -TERM \$$p 2>/dev/null" INT TERM; make --no-print-directory $@ & p=$$!; [ -z "$$s" ] || kill -TERM $$p; wait $$p; rc=$$?; while kill -0 $$p 2>/dev/null; do wait $$p; rc=$$?; done; chown -R "$$HOST_IDS" /project/apps/api /project/infra/conformance /project/packages 2>/dev/null; exit $$rc'

else
lint:
	$(NEED_GO)
	@out="$$(gofmt -l cmd internal migrations)"; test -z "$$out" || { echo "gofmt: files not formatted:"; echo "$$out"; exit 1; }; echo "lint: gofmt -l reports no file"
	$(GO) vet ./...
	$(GO) tool golangci-lint run --allow-serial-runners ./...
	$(GO) test -count=1 -run '^(TestArchitecture|TestImportViolationsAreDetected|TestEveryConstructorIsWired|TestNoSQLBuiltByConcatenation)' ./cmd/api
	$(GO) tool sqlc diff
	$(GO) mod tidy -diff
	$(GO) mod verify

test:
	$(NEED_GO)
	$(NEED_DB)
	$(DB_UP)
	@mkdir -p bin
	TEST_DATABASE_URL='$(TEST_DATABASE_URL)' REQUIRE_DB=1 $(GO) test -race -count=1 \
	  -coverprofile=bin/coverage.out -coverpkg="$$($(GO) list ./internal/... | grep -v '/internal/platform' | paste -sd, -)" ./...
	@$(GO) tool cover -func=bin/coverage.out | awk -v min=$(COVER_MIN) '/^total:/ { v = $$3; sub("%", "", v); \
	  printf "coverage of internal/auth and the domains: %s %% (minimum %s %%)\n", v, min; if (v + 0 < min) exit 1 }'

build:
	$(NEED_GO)
	@mkdir -p bin
	CGO_ENABLED=0 $(GO) build -trimpath -buildvcs=false -ldflags='-s -w' -o bin/api ./cmd/api
	CGO_ENABLED=0 $(GO) build -trimpath -buildvcs=false -ldflags='-s -w' -o bin/api.again ./cmd/api
	@cmp -s bin/api bin/api.again || { echo "build: two builds of the same sources differ (not reproducible)"; exit 1; }
	@rm -f bin/api.again; echo "build: static binary bin/api, identical on two builds"
	docker build -t $(IMAGE) .
	API_IMAGE=$(IMAGE) PERF_REPORT=$(CURDIR)/bin/perf-image.txt $(GO) test -count=1 -v -run '^TestImage$$' ./cmd/api

audit:
	$(NEED_GO)
	$(GO) tool govulncheck ./...

migrate:
	$(NEED_GO)
	$(DB_UP)
	@$(LOAD_ENV); $(GO) run ./cmd/api migrate

dev:
	$(NEED_GO)
	$(DB_UP)
	@mkdir -p bin
	@$(LOAD_ENV); $(GO) build -o bin/api ./cmd/api && bin/api migrate && exec bin/api

conformance:
	$(NEED_GO)
	$(NEED_DB)
	$(DB_UP)
	@mkdir -p bin
	TEST_DATABASE_URL='$(TEST_DATABASE_URL)' REQUIRE_DB=1 CONFORMANCE=1 CONFORMANCE_PROFILE='$(CONFORMANCE_PROFILE)' \
	  PERF_REPORT=$(CURDIR)/bin/perf-start.txt $(GO) test -count=1 -timeout 30m -v -run '^TestConformance$$' ./cmd/api

generate:
	$(NEED_GO)
	$(GO) tool sqlc generate

# Removes the example module: its package, migration, wiring (blocks between
# "example:begin" and "example:end"), sqlc block, routes of the contract and
# test lines. The contract is edited with yq v4 (local, or the pinned image).
# Perl filter of remove-example for docs/security-baseline.md: drops the proofs
# of the notes example (its tests, and the conformance cases of the full profile
# only, FULL); a row left without proof becomes the project's (MENTION).
export STRIP_EXAMPLE_PROOFS = next if /^\| `notes` \(/; if (/^(\| V\d[^|]*\|[^|]*\| )(.*`.*?) \|\s*$$/) { my ($$head, $$p) = ($$1, $$2); my @keep = grep { !m{internal/notes/} && !($$ENV{FULL} ne "" && m{^`conformance \S+ (?:$$ENV{FULL})`$$}) } split /, /, $$p; $$_ = $$head . (@keep ? join(", ", @keep) : $$ENV{MENTION}) . " |\n"; } print;

remove-example:
	rm -rf internal/notes migrations/00003_notes.sql
	@for f in cmd/api/main.go cmd/api/main_test.go sqlc.yaml; do \
	  sed '/example:begin/,/example:end/d' "$$f" > "$$f.tmp" && mv "$$f.tmp" "$$f"; done
	gofmt -w cmd/api/main.go cmd/api/main_test.go
	@yq=yq; yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.' || yq="docker run --rm -i $(YQ_IMAGE)"; \
	  $$yq 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"]) | del(.components.schemas.Note) | del(.components.schemas.NotePage) | del(.components.schemas.NoteCreate) | del(.components.schemas.NoteUpdate) | del(.components.parameters.NoteId) | .tags |= map(select(.name != "notes")) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Cursor")] | length) == 0); del(.components.parameters.Cursor)) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Limit")] | length) == 0); del(.components.parameters.Limit))' \
	  - < openapi.yaml > openapi.yaml.tmp && mv openapi.yaml.tmp openapi.yaml
	@doc=$(ROOT)/docs/security-baseline.md; if [ -f "$$doc" ]; then \
	  FULL="$$(sed -n 's/.*name: "\([^"]*\)", fullOnly: true.*/\1/p' $(ROOT)/infra/conformance/*.go | paste -sd'|' -)" \
	  MENTION="$$(grep -q 'à la charge du projet' "$$doc" && echo 'à la charge du projet' || echo "project's responsibility")" \
	  perl -i -ne "$$STRIP_EXAMPLE_PROOFS" "$$doc" && echo "remove-example: proofs of the example removed from docs/security-baseline.md"; fi
	@echo "remove-example: notes removed from apps/api (code, migration, contract, tests)"
endif
