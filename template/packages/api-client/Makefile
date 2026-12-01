# packages/api-client — client generated from apps/api/openapi.yaml, never
# written by hand (core/starter-engine). With a TypeScript front (package.json
# present: core/starter-expo-app, core/starter-react-web), `generate` writes the
# types of the contract with openapi-typescript (version pinned in
# package-lock.json) into src/schema.ts, and `check` regenerates them aside and
# fails on any difference.
# openapi.yaml is the snapshot of the contract the client was generated from;
# without a generator, it is the generated artefact itself.
#
# The TypeScript generator runs with a local Node supported by the front (22.13+,
# 24.3+ or 26+), otherwise, or with NODE_IN_DOCKER=1, in the pinned Node image.

CONTRACT   := ../../apps/api/openapi.yaml
NODE_IMAGE := node:26.13.1-bookworm-slim@sha256:0042e17d232a87a2cd485be1da7900fca4d10a4ad11b29e9285da1d2e54798c9
# Docker volumes of this copy of the project: name and checksum of its full path,
# so two copies with the same name never share their dependencies.
PROJECT    := $(shell basename "$(abspath ../..)" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-$(shell printf '%s' "$(abspath ../..)" | cksum | cut -d' ' -f1)
TS_CLIENT  := $(wildcard package.json)

NODE_SUPPORTED := $(shell node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit((a===22&&b>=13)||(a===24&&b>=3)||a>=26?0:1)' 2>/dev/null && echo yes)
ifeq ($(NODE_IN_DOCKER),1)
  CONTAINER := 1
else ifeq ($(NODE_IN_DOCKER),0)
  CONTAINER :=
else
  CONTAINER := $(if $(NODE_SUPPORTED),,1)
endif
DEPS = h="$$(cat package-lock.json | cksum)"; \
  [ "$$(cat node_modules/.install-stamp 2>/dev/null)" = "$$h" ] || { npm ci --no-audit --no-fund >/dev/null && echo "$$h" > node_modules/.install-stamp; }
GENERATE = npx openapi-typescript $(CONTRACT) --output
ifeq ($(CONTAINER),1)
  RUN = docker run --rm -v "$(abspath ../..)":/project -w /project/packages/api-client \
    -v $(PROJECT)-api-client-node-modules:/project/packages/api-client/node_modules \
    -v $(PROJECT)-npm-cache:/root/.npm $(NODE_IMAGE) sh -c
else
  RUN = sh -c
endif

.PHONY: generate check

ifneq ($(TS_CLIENT),)
generate:
	@$(RUN) '$(DEPS) && $(GENERATE) src/schema.ts >/dev/null'
	cp $(CONTRACT) openapi.yaml
	@echo "packages/api-client: src/schema.ts generated from apps/api/openapi.yaml"

check:
	@cmp -s $(CONTRACT) openapi.yaml || { echo "packages/api-client: out of date with apps/api/openapi.yaml, run 'make gen-client'"; exit 1; }
	@$(RUN) '$(DEPS) && $(GENERATE) node_modules/.schema.check.ts >/dev/null && cmp -s node_modules/.schema.check.ts src/schema.ts' \
	  || { echo "packages/api-client: src/schema.ts differs from a fresh generation, run 'make gen-client' (never edit it by hand)"; exit 1; }
	@echo "packages/api-client: matches apps/api/openapi.yaml (snapshot and regenerated types)"
else
generate:
	cp $(CONTRACT) openapi.yaml

check:
	@cmp -s $(CONTRACT) openapi.yaml || { echo "packages/api-client: out of date with apps/api/openapi.yaml, run 'make gen-client'"; exit 1; }
	@echo "packages/api-client: matches apps/api/openapi.yaml"
endif
