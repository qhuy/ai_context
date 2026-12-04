# infra/conformance — conformance suite of the starter code
# (core/starter-api-contract): linter of apps/api/openapi.yaml, test issuer of
# tokens, and the HTTP black-box suite that accepts or refuses a back.
# docs/starter.md describes the contract and how a back runs the suite.
#
#   make -C infra/conformance lint      lint apps/api/openapi.yaml (OpenAPI 3.1 + contract rules)
#   make -C infra/conformance exec BACK_CMD='<command that starts the back>'
#                                       start the back twice (two issuers), run the suite
#   make -C infra/conformance issuer    serve the two test issuers on 127.0.0.1:8090
#   make -C infra/conformance test      vet and unit tests of the suite itself
#
# The suite is a Go program built (and tested) with the local Go toolchain, or,
# without it, inside the pinned Go image through Docker (a prerequisite of
# `make dev`), cross-compiled for this machine. CONFORMANCE_PROFILE=core|full is passed on
# when given; otherwise the suite deduces it from the contract like starter.mk.

GO                   ?= go
CONFORMANCE_GO_IMAGE := golang:1.27.4-alpine
# Go module cache of the Docker fallback, kept between runs; a run that must
# leave nothing behind gives its own name and removes the volume afterwards.
CONFORMANCE_GO_MOD_VOLUME ?= conformance-go-mod
BIN                  := bin/conformance
CONTRACT             := ../../apps/api/openapi.yaml
PROFILE_FLAG          = $(if $(CONFORMANCE_PROFILE),--profile $(CONFORMANCE_PROFILE))
SOURCES              := $(wildcard *.go) go.mod go.sum

.PHONY: build lint exec issuer test clean

build: $(BIN)

$(BIN): $(SOURCES)
	@if $(GO) version >/dev/null 2>&1; then \
	  $(GO) build -o $(BIN) . ; \
	elif docker info >/dev/null 2>&1; then \
	  echo "infra/conformance: no Go toolchain, building in $(CONFORMANCE_GO_IMAGE)"; \
	  os="$$(uname -s | tr 'A-Z' 'a-z')"; arch="$$(uname -m | sed 's/x86_64/amd64/; s/aarch64/arm64/')"; \
	  docker run --rm -v "$(CURDIR):/src" -v $(CONFORMANCE_GO_MOD_VOLUME):/go/pkg/mod -w /src \
	    -e CGO_ENABLED=0 -e GOOS="$$os" -e GOARCH="$$arch" -e GOFLAGS=-buildvcs=false \
	    $(CONFORMANCE_GO_IMAGE) go build -o $(BIN) . ; \
	else \
	  echo "infra/conformance: Go (go.mod) or Docker is required to build the suite"; exit 1; \
	fi

lint: $(BIN)
	$(BIN) lint --openapi $(CONTRACT) $(PROFILE_FLAG)

exec: $(BIN)
	@test -n "$(BACK_CMD)" || { echo "infra/conformance: give BACK_CMD='<command that starts the back>'"; exit 2; }
	$(BIN) exec --openapi $(CONTRACT) $(PROFILE_FLAG) -- $(BACK_CMD)

issuer: $(BIN)
	$(BIN) issuer

test:
	@if $(GO) version >/dev/null 2>&1; then \
	  $(GO) vet ./... && $(GO) test -count=1 ./... ; \
	elif docker info >/dev/null 2>&1; then \
	  echo "infra/conformance: no Go toolchain, testing in $(CONFORMANCE_GO_IMAGE)"; \
	  docker run --rm -v "$(abspath $(CURDIR)/../..):/project" -v $(CONFORMANCE_GO_MOD_VOLUME):/go/pkg/mod -w /project/infra/conformance \
	    -e CGO_ENABLED=0 -e GOFLAGS=-buildvcs=false \
	    $(CONFORMANCE_GO_IMAGE) sh -c 'go vet ./... && go test -count=1 ./...' ; \
	else \
	  echo "infra/conformance: Go (go.mod) or Docker is required to test the suite"; exit 1; \
	fi

clean:
	rm -rf bin
