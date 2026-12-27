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
#
# With the Flutter front (pubspec.yaml present: core/starter-flutter-app),
# `generate` writes the Dart client of the contract with openapi-generator
# (generator dart-dio, pinned image), then its serializers with build_runner
# (versions of pubspec.lock); pubspec.yaml stays out of the generation
# (.openapi-generator-ignore). `check` generates the client again aside, in
# build/check, and fails on any difference. build_runner runs with a local
# Dart of the version of the front, otherwise, or with DART_IN_DOCKER=1, in the
# pinned Dart image.

CONTRACT   := ../../apps/api/openapi.yaml
NODE_IMAGE := node:26.13.1-bookworm-slim@sha256:0042e17d232a87a2cd485be1da7900fca4d10a4ad11b29e9285da1d2e54798c9
# Docker volumes of this copy of the project: name and checksum of its full path,
# so two copies with the same name never share their dependencies.
PROJECT    := $(shell basename "$(abspath ../..)" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-$(shell printf '%s' "$(abspath ../..)" | cksum | cut -d' ' -f1)
TS_CLIENT  := $(wildcard package.json)
DART_CLIENT := $(wildcard pubspec.yaml)
GENERATOR_IMAGE := openapitools/openapi-generator-cli:v7.28.0@sha256:249e571fca62e542534772bbc20a9f9f76bccedd3632c865a9c12a0450cbfb30
DART_IMAGE := dart:3.14.0@sha256:c78970229c8944bd6076caf4e5977ef569ba66750d301a2149f63b41a6725cec
DART_VERSION := 3.14.0
LOCAL_DART := $(shell dart --version 2>&1 | sed -n 's/.*Dart SDK version: \([0-9.]*\).*/\1/p')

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
  # Runs the command given ($$1); a stop is passed on to it, and the files it wrote,
  # root's in the container, always go back to the user of this machine.
  GIVE_BACK = sh -c 'trap "s=1; kill -TERM \$$p 2>/dev/null" INT TERM; exec 3<&0; sh -c "$$1" <&3 3<&- & p=$$!; [ -z "$$s" ] || kill -TERM $$p; wait $$p; rc=$$?; \
    while kill -0 $$p 2>/dev/null; do wait $$p; rc=$$?; done; [ -z "$$s" ] || sleep 1; \
    find /project/packages/api-client -name node_modules -prune -o ! -user "$${HOST_IDS%%:*}" -exec chown -h "$$HOST_IDS" {} +; exit $$rc' sh
  RUN = mkdir -p node_modules && docker run --rm -e TINI_KILL_PROCESS_GROUP=1 -e HOST_IDS=$$(id -u):$$(id -g) -v "$(abspath ../..)":/project -w /project/packages/api-client \
    -v $(PROJECT)-api-client-node-modules:/project/packages/api-client/node_modules \
    -v $(PROJECT)-npm-cache:/root/.npm $(NODE_IMAGE) $(GIVE_BACK)
else
  RUN = sh -c
endif

.PHONY: generate check

# Dart client: openapi-generator writes lib/ and .openapi-generator/ into the
# folder given ($(1), relative to this one), then build_runner its serializers.
DART_LOCAL := $(if $(filter 1,$(DART_IN_DOCKER)),,$(filter $(DART_VERSION),$(LOCAL_DART)))
ifneq ($(DART_LOCAL),)
  DART_RUN = sh -c
else
  DART_RUN = docker run --rm -v "$(abspath ../..)":/project -w /project/packages/api-client \
    -v $(PROJECT)-dart-pub-cache:/root/.pub-cache -v $(PROJECT)-client-dart-tool-dart:/project/packages/api-client/.dart_tool \
    -e HOST_IDS=$$(id -u):$$(id -g) $(DART_IMAGE) sh -c
endif
define DART_GENERATE
	docker run --rm -u $$(id -u):$$(id -g) -v "$(abspath ../..)":/project $(GENERATOR_IMAGE) generate \
	  -i /project/apps/api/openapi.yaml -g dart-dio -o /project/packages/api-client/$(1) \
	  --additional-properties=pubName=api_client,pubLibrary=api_client >/dev/null
	@$(DART_RUN) 'cd $(1) && dart pub get --enforce-lockfile >/dev/null && dart run build_runner build --delete-conflicting-outputs >/dev/null; rc=$$?; \
	  [ -z "$$HOST_IDS" ] || chown -R "$$HOST_IDS" /project/packages/api-client 2>/dev/null; exit $$rc'
endef

ifneq ($(DART_CLIENT),)
generate:
	rm -rf lib .openapi-generator
	$(call DART_GENERATE,.)
	cp $(CONTRACT) openapi.yaml
	@echo "packages/api-client: Dart client generated from apps/api/openapi.yaml"

check:
	@cmp -s $(CONTRACT) openapi.yaml || { echo "packages/api-client: out of date with apps/api/openapi.yaml, run 'make gen-client'"; exit 1; }
	@rm -rf build/check && mkdir -p build/check && cp pubspec.yaml pubspec.lock .openapi-generator-ignore build/check/
	$(call DART_GENERATE,build/check)
	@diff -r lib build/check/lib >/dev/null && diff -r .openapi-generator build/check/.openapi-generator >/dev/null \
	  || { echo "packages/api-client: lib/ differs from a fresh generation, run 'make gen-client' (never edit it by hand)"; exit 1; }
	@echo "packages/api-client: matches apps/api/openapi.yaml (snapshot and regenerated Dart client)"
else ifneq ($(TS_CLIENT),)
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
