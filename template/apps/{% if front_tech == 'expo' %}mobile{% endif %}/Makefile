# apps/mobile — Expo front of the starter code (core/starter-expo-app): iOS,
# Android and web. Contract with the root Makefile (starter.mk): lint test build
# audit dev remove-example; README.md explains each target.
#
#   make lint              TypeScript strict, ESLint (zero warning), Prettier, architecture checks
#   make test              Jest on the native and web platforms, coverage >= 80 % (session, API, features)
#   make build             web, iOS and Android bundles exported twice (same fingerprint), bundle size
#   make audit             known vulnerabilities (npm audit), app and generated client
#   make dev               Expo development server on port 3000 (values of ../../.env, or ../../.env.example)
#   make e2e               web scenario (Playwright) against the running back (see README)
#   make bundle-reference  record the current bundle sizes as the reference (scripts/bundle-reference.json)
#   make remove-example    remove the example module notes (feature, routes, texts, tests)
#
# Requires Docker and make. With a local Node supported by Expo SDK 58 (22.13+,
# 24.3+ or 26+; 25 is not), targets run on this machine; otherwise, or with
# NODE_IN_DOCKER=1, they run in the pinned Node image below (NODE_IN_DOCKER=0
# forces the local Node). Dependencies are installed by `npm ci` from
# package-lock.json whenever it changed.

STARTER_TECH := expo

ROOT       := ../..
ENV_FILE   := $(firstword $(wildcard $(ROOT)/.env) $(ROOT)/.env.example)
NODE_IMAGE := node:26.13.1-bookworm-slim@sha256:0042e17d232a87a2cd485be1da7900fca4d10a4ad11b29e9285da1d2e54798c9
YQ_IMAGE   := mikefarah/yq:4.54.3
# Docker volumes of this copy of the project: name and checksum of its full path,
# so two copies with the same name never share their dependencies.
PROJECT    := $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-$(shell printf '%s' "$(abspath $(ROOT))" | cksum | cut -d' ' -f1)

# Exports the values of the env file that the environment does not set (no
# single quote here: the commands below run inside sh -c '...').
LOAD_ENV = while IFS= read -r line || [ -n "$$line" ]; do \
    case "$$line" in ""|[\#]*) continue ;; esac; name="$${line%%=*}"; \
    case "$$name" in ""|*[!A-Za-z0-9_]*) continue ;; esac; \
    eval "isset=\$${$$name+x}"; [ -n "$$isset" ] || export "$$line"; \
  done < $(ENV_FILE)

NODE_SUPPORTED := $(shell node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit((a===22&&b>=13)||(a===24&&b>=3)||a>=26?0:1)' 2>/dev/null && echo yes)
ifeq ($(NODE_IN_DOCKER),1)
  CONTAINER := 1
else ifeq ($(NODE_IN_DOCKER),0)
  CONTAINER :=
else
  CONTAINER := $(if $(NODE_SUPPORTED),,1)
endif

# Installs the locked dependencies when package-lock.json changed.
DEPS = h="$$(cat package-lock.json | cksum)"; \
  [ "$$(cat node_modules/.install-stamp 2>/dev/null)" = "$$h" ] || { npm ci --no-audit --no-fund && echo "$$h" > node_modules/.install-stamp; }

# A shell command, run here or in the Node image (project mounted; node_modules
# and the npm cache in volumes named after this project).
ifeq ($(CONTAINER),1)
  # Runs the command given ($$1); a stop is passed on to it, and the files it wrote,
  # root's in the container, always go back to the user of this machine.
  GIVE_BACK = sh -c 'trap "s=1; kill -TERM \$$p 2>/dev/null" INT TERM; exec 3<&0; sh -c "$$1" <&3 3<&- & p=$$!; [ -z "$$s" ] || kill -TERM $$p; wait $$p; rc=$$?; \
    while kill -0 $$p 2>/dev/null; do wait $$p; rc=$$?; done; [ -z "$$s" ] || sleep 1; \
    find /project/apps/mobile /project/packages/api-client -name node_modules -prune -o ! -user "$${HOST_IDS%%:*}" -exec chown -h "$$HOST_IDS" {} +; exit $$rc' sh
  RUN = mkdir -p node_modules && docker run --rm -e TINI_KILL_PROCESS_GROUP=1 -e HOST_IDS=$$(id -u):$$(id -g) $(DOCKER_FLAGS) -e CI -e IN_CONTAINER=1 \
    -v "$(abspath $(ROOT))":/project -w /project/apps/mobile \
    -v $(PROJECT)-mobile-node-modules:/project/apps/mobile/node_modules \
    -v $(PROJECT)-npm-cache:/root/.npm $(NODE_IMAGE) $(GIVE_BACK)
else
  RUN = sh -c
endif

.PHONY: lint test build audit dev e2e bundle-reference remove-example

lint:
	@$(RUN) '$(DEPS) && npm run -s lint'

test:
	@$(RUN) '$(DEPS) && npm run -s test'

build:
	@$(RUN) '$(LOAD_ENV); $(DEPS) && npm run -s build'

audit:
	@$(RUN) 'npm run -s audit'

bundle-reference:
	@$(RUN) '$(LOAD_ENV); $(DEPS) && npm run -s build -- --no-size && npm run -s bundle-reference'

# Port of the web front fixed by the engine: the back sends the browser back to
# WEB_APP_URL (http://localhost:3000 in .env.example) after the web sign-in.
WEB_PORT ?= 3000

# A terminal is attached when there is one (Expo shortcuts); none in CI.
dev: DOCKER_FLAGS = --init $(shell test -t 0 && echo -it) -p 127.0.0.1:$(WEB_PORT):$(WEB_PORT)
dev:
	@$(RUN) '$(LOAD_ENV); $(DEPS) && npx expo start --port $(WEB_PORT)'

# Web scenario of the pair (CTR-5): sign-in through the identity provider, notes,
# sign-out, keyboard, accessibility (light and dark) and storage checks; then the
# native session against the same back. Needs the back on PUBLIC_BASE_URL (its
# WEB_APP_URL on port $(WEB_PORT)), the identity provider of infra/compose.yaml, a
# local Node and a Chromium for Playwright (`npx playwright install chromium`).
e2e: APP_ID = $(shell sed -n "s/^const APP_ID = '\(.*\)';/\1/p" app.config.ts)
e2e:
	@sh -c '$(LOAD_ENV); $(DEPS) && npm run -s build && E2E_REDIRECT_SCHEME=$(APP_ID) npm run -s e2e'

remove-example:
	@$(RUN) '$(DEPS) && node scripts/remove-example.mjs'
	@if [ ! -f ../api/Makefile ] && [ -f ../api/openapi.yaml ]; then \
	  yq=yq; yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.' || yq="docker run --rm -i $(YQ_IMAGE)"; \
	  $$yq 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"]) | del(.components.schemas.Note) | del(.components.schemas.NotePage) | del(.components.schemas.NoteCreate) | del(.components.schemas.NoteUpdate) | del(.components.parameters.NoteId) | .tags |= map(select(.name != "notes")) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Cursor")] | length) == 0); del(.components.parameters.Cursor)) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Limit")] | length) == 0); del(.components.parameters.Limit))' \
	    - < ../api/openapi.yaml > ../api/openapi.yaml.tmp && mv ../api/openapi.yaml.tmp ../api/openapi.yaml; \
	  echo "remove-example: notes removed from apps/api/openapi.yaml (contract only, no back app)"; fi
	@echo "remove-example: notes removed from apps/mobile"
