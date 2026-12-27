# apps/mobile — Flutter front of the starter code (core/starter-flutter-app):
# iOS and Android. Contract with the root Makefile (starter.mk): lint test build
# audit dev remove-example; README.md explains each target.
#
#   make lint              locked and exact dependencies, Flutter of .fvmrc, dart format, localisations, flutter analyze (no issue), architecture checks
#   make test              flutter test --coverage, then >= 80 % of the lines of the business logic and of the session, each apart
#   make build             release APK of PROFILE (production by default) built twice from scratch: same content; size against the reference
#   make audit             known vulnerabilities (osv-scanner, app and generated client; OSV advisories of the pinned Flutter SDK), discontinued packages
#   make dev               flutter run on a running emulator, simulator or device, profile development (values of ../../.env)
#   make e2e               scenario of the pair against the running back and identity provider (see README)
#   make bundle-reference  record the size of the release APK as the reference (tool/bundle-reference.json)
#   make remove-example    remove the example module notes (feature, routes, texts, tests)
#
# Requires Docker and make. With a local Flutter of the version of .fvmrc,
# targets run on this machine (`make build` also needs an Android SDK);
# otherwise, or with FLUTTER_IN_DOCKER=1, they run in the toolchain image
# (Dockerfile.toolchain, linux/amd64, emulated on an arm64 machine);
# FLUTTER_IN_DOCKER=0 forces the local tools. `make dev` and `make e2e` need the
# local Flutter (devices, network of this machine).

STARTER_TECH := flutter

ROOT       := ../..
ENV_FILE   := $(firstword $(wildcard $(ROOT)/.env) $(ROOT)/.env.example)
PROFILE    ?= production
# Each `flutter build` of `make build` is bounded where GNU timeout exists (the
# toolchain image): an emulated Gradle can hang for good under Rosetta; past the
# bound, the build and all its processes are stopped, and the pass is tried once
# again; a second hang fails.
BUILD_TIMEOUT ?= 40m
# Gradle of the Android project, which lists the native libraries of the app.
GRADLEW ?= ./gradlew
OSV_IMAGE  := ghcr.io/google/osv-scanner:v2.7.1@sha256:a70ffffc2bfd33482953e5d6b64c6fcdb30239717a07b0f0d3ab2859ce3e4cde
YQ_IMAGE   := mikefarah/yq:4.54.3
# Docker images and volumes of this copy of the project: name and checksum of
# its full path, so two copies with the same name never share them.
PROJECT    := $(shell basename "$(abspath $(ROOT))" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')-$(shell printf '%s' "$(abspath $(ROOT))" | cksum | cut -d' ' -f1)
TOOLCHAIN  ?= $(PROJECT)-mobile-toolchain

FLUTTER_VERSION := $(shell sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
LOCAL_FLUTTER   := $(shell flutter --version --machine 2>/dev/null | sed -n 's/.*"frameworkVersion": *"\([^"]*\)".*/\1/p')
ANDROID_SDK     := $(firstword $(foreach d,$(ANDROID_HOME) $(ANDROID_SDK_ROOT) $(HOME)/Library/Android/sdk $(HOME)/Android/Sdk,$(wildcard $(d)/platform-tools)))
APK             := build/app/outputs/flutter-apk/app-$(PROFILE)-release.apk
# adb of the Android SDK (PATH first), for the port forwarding of `make dev`.
ADB             ?= $(firstword $(shell command -v adb 2>/dev/null) $(wildcard $(ANDROID_SDK)/adb))

# Where the targets run: here, or in the toolchain container (IN_TOOLCHAIN=1
# marks the make that runs inside it).
ifeq ($(IN_TOOLCHAIN),1)
  CONTAINER :=
else ifeq ($(FLUTTER_IN_DOCKER),1)
  CONTAINER := 1
else ifeq ($(FLUTTER_IN_DOCKER),0)
  CONTAINER :=
else
  CONTAINER := $(if $(filter $(FLUTTER_VERSION),$(LOCAL_FLUTTER)),,1)
endif
BUILD_CONTAINER := $(if $(CONTAINER),1,$(if $(or $(IN_TOOLCHAIN),$(ANDROID_SDK),$(filter 0,$(FLUTTER_IN_DOCKER))),,1))

# Exports the values of the env file that the environment does not set (no
# single quote here: the commands below may run inside sh -c '...').
LOAD_ENV = while IFS= read -r line || [ -n "$$line" ]; do \
    case "$$line" in ""|[\#]*) continue ;; esac; name="$${line%%=*}"; \
    case "$$name" in ""|*[!A-Za-z0-9_]*) continue ;; esac; \
    eval "isset=\$${$$name+x}"; [ -n "$$isset" ] || export "$$line"; \
  done < $(ENV_FILE)

# The same target, run by the make of the toolchain container: the project is
# mounted at /project; the pub cache, Gradle and the .dart_tool folders live in
# volumes named after this project; files written inside are given back to the
# user of this machine.
IN_CONTAINER = @echo "apps/mobile: no Flutter $(FLUTTER_VERSION)$(if $(filter build,$@), or no Android SDK,) here, make $@ in the toolchain image $(TOOLCHAIN) (linux/amd64; the first build of the image takes several minutes)"; \
  docker build -q --platform linux/amd64 -t $(TOOLCHAIN) -f Dockerfile.toolchain . >/dev/null && \
  docker run --rm --init --platform linux/amd64 -v "$(abspath $(ROOT))":/project -w /project/apps/mobile \
    -v $(PROJECT)-pub-cache:/root/.pub-cache -v $(PROJECT)-gradle:/root/.gradle \
    -v $(PROJECT)-mobile-dart-tool:/project/apps/mobile/.dart_tool -v $(PROJECT)-client-dart-tool:/project/packages/api-client/.dart_tool \
    -e IN_TOOLCHAIN=1 -e HOST_IDS=$$(id -u):$$(id -g) -e CI -e PROFILE -e SIZE_CHECK -e BUILD_TIMEOUT $(TOOLCHAIN) \
    sh -c 'trap "s=1; kill -TERM \$$p 2>/dev/null" INT TERM; make --no-print-directory $@ & p=$$!; [ -z "$$s" ] || kill -TERM $$p; wait $$p; rc=$$?; while kill -0 $$p 2>/dev/null; do wait $$p; rc=$$?; done; chown -R "$$HOST_IDS" /project/apps/mobile /project/packages/api-client 2>/dev/null; exit $$rc'

NEED_LOCAL = @[ "$(LOCAL_FLUTTER)" = "$(FLUTTER_VERSION)" ] || { echo "apps/mobile: make $@ needs Flutter $(FLUTTER_VERSION) (.fvmrc) on this machine, found '$(LOCAL_FLUTTER)'; see README.md"; exit 1; }
DEPS = flutter pub get --enforce-lockfile >/dev/null

.PHONY: lint test build audit dev e2e bundle-reference remove-example remove-example-check remove-example-apply

ifeq ($(CONTAINER),1)
lint test audit bundle-reference remove-example-check remove-example-apply:
	$(IN_CONTAINER)
else
lint:
	$(NEED_LOCAL)
	@bad="$$(grep -nE '^ {2,4}[a-z_]+: *(["'\'']?[\^~<>]|any)' pubspec.yaml $(ROOT)/packages/api-client/pubspec.yaml | grep -vE ':[0-9]+:  sdk: ' || true)"; \
	  test -z "$$bad" || { echo "lint: version not pinned exactly (D13):"; echo "$$bad"; exit 1; }; echo "lint: every dependency pinned exactly"
	$(DEPS)
	flutter gen-l10n
	dart format --output=none --set-exit-if-changed .
	flutter analyze
	dart run tool/architecture.dart

test:
	$(NEED_LOCAL)
	$(DEPS)
	flutter test --coverage
	dart run tool/coverage.dart

audit:
	$(NEED_LOCAL)
	$(DEPS)
	@if command -v osv-scanner >/dev/null 2>&1; then \
	  osv-scanner scan source --lockfile=pubspec.lock --lockfile=$(ROOT)/packages/api-client/pubspec.lock; \
	else docker run --rm -v "$(abspath $(ROOT))":/project:ro -w /project $(OSV_IMAGE) scan source \
	  --lockfile=apps/mobile/pubspec.lock --lockfile=packages/api-client/pubspec.lock; fi
	dart run tool/flutter_advisories.dart
	@mkdir -p build && flutter pub outdated --json --show-all > build/outdated.json \
	  && (cd $(ROOT)/packages/api-client && dart pub outdated --json --show-all) > build/outdated-client.json \
	  && dart run tool/discontinued.dart build/outdated.json build/outdated-client.json

bundle-reference:
	$(MAKE) --no-print-directory build SIZE_CHECK=0
	dart run tool/bundle_size.dart $(APK) --record

remove-example-check:
	$(DEPS)
	dart run tool/remove_example.dart --check

remove-example-apply:
	$(DEPS)
	dart run tool/remove_example.dart
endif

ifeq ($(BUILD_CONTAINER),1)
build:
	$(IN_CONTAINER)
else
# Release APK (arm64) of PROFILE, obfuscated, symbols kept in build/symbols
# (never in the app). Built twice from a clean state: the content must be the
# same (MNT-2); then the merged Android manifest, plugins included: entry points,
# permissions, backup (tool/check_manifest.dart); then the native Android
# libraries the app embeds, listed by Gradle and checked by osv-scanner (SEC-6,
# tool/android_dependencies.dart); then the size against
# tool/bundle-reference.json (PRF-4, production profile; SIZE_CHECK=0 skips it).
build:
	$(NEED_LOCAL)
	$(DEPS)
	dart run tool/check_config.dart config/$(PROFILE).json
	@set -e; bound=; command -v timeout >/dev/null 2>&1 && bound="timeout -k 60 $(BUILD_TIMEOUT)"; \
	for pass in first again; do \
	  for try in 1 2; do \
	    rm -rf build/app android/local.properties; rc=0; \
	    $$bound flutter build apk --release --flavor $(PROFILE) --target-platform android-arm64 --obfuscate \
	      --split-debug-info=build/symbols/$(PROFILE) --dart-define-from-file=config/$(PROFILE).json --no-pub || rc=$$?; \
	    [ $$rc -eq 0 ] && break; \
	    if [ $$rc -eq 124 ] || [ $$rc -eq 137 ]; then \
	      echo "build: flutter build stopped after $(BUILD_TIMEOUT) (pass $$pass, try $$try): the build tools hung"; \
	      [ $$try -lt 2 ] && continue; fi; \
	    exit $$rc; \
	  done; \
	  dart run tool/bundle_size.dart $(APK) --fingerprint > build/fingerprint-$$pass.txt; \
	done; \
	cmp -s build/fingerprint-first.txt build/fingerprint-again.txt \
	  || { echo "build: the build is not reproducible: $$(cat build/fingerprint-first.txt) / $$(cat build/fingerprint-again.txt)"; exit 1; }; \
	echo "build: $(APK), same content on two builds ($$(cat build/fingerprint-first.txt))"
	dart run tool/check_manifest.dart --profile $(PROFILE)
	@set -e; bound=; command -v timeout >/dev/null 2>&1 && bound="timeout -k 60 $(BUILD_TIMEOUT)"; mkdir -p build/audit; \
	rc=0; (cd android && $$bound $(GRADLEW) -q :app:dependencies --configuration $(PROFILE)ReleaseRuntimeClasspath) \
	  > build/audit/android-dependencies.txt || rc=$$?; \
	[ $$rc -eq 0 ] || { echo "build: Gradle could not list the native Android libraries (exit $$rc)"; exit $$rc; }; \
	dart run tool/android_dependencies.dart build/audit/android-dependencies.txt $(PROFILE)ReleaseRuntimeClasspath > build/audit/gradle.lockfile; \
	echo "build: $$(grep -c ':.*=' build/audit/gradle.lockfile) native Android libraries of the app (build/audit/gradle.lockfile), checked by osv-scanner"; \
	if command -v osv-scanner >/dev/null 2>&1; then osv-scanner scan source --lockfile=build/audit/gradle.lockfile; \
	else docker run --rm -v "$(abspath build/audit)":/audit:ro $(OSV_IMAGE) scan source --lockfile=/audit/gradle.lockfile; fi
	@if [ "$(PROFILE)" = production ] && [ "$(SIZE_CHECK)" != 0 ]; then dart run tool/bundle_size.dart $(APK); \
	  else echo "build: size not compared (profile $(PROFILE), reference of production)"; fi
endif

# The app on a running emulator, simulator or device (profile development),
# with the values of the env file: address of the back, issuer and client.
# DEVICE=<id> picks one (`flutter devices`), otherwise the first Android or iOS
# one; the Android flavor is passed to Android only (iOS has a single scheme).
# Without a device, the back and the services of `make dev` keep running.
dev:
	$(NEED_LOCAL)
	@set -- $$(flutter devices --machine 2>/dev/null | dart tool/dev_device.dart $(DEVICE)); \
	if [ -z "$$1" ]; then \
	  echo "apps/mobile: no Android emulator, iOS simulator or device found$(if $(DEVICE), with the id $(DEVICE),); start one, then run 'make -C apps/mobile dev' (see README.md)"; exit 0; fi; \
	device="$$1"; platform="$$2"; flavor=; \
	case "$$platform" in android*) flavor="--flavor development" ;; esac; \
	$(LOAD_ENV); \
	if [ -n "$$flavor" ]; then \
	  [ -n "$(ADB)" ] || { echo "apps/mobile: adb not found (Android SDK platform-tools): the app on $$device could not reach the back and the identity provider at localhost; install the platform-tools or set ADB=<path> (see README.md)"; exit 1; }; \
	  for port in $${PORT:-8000} $${IDP_PORT:-8080}; do \
	    "$(ADB)" -s "$$device" reverse tcp:$$port tcp:$$port >/dev/null 2>&1 \
	      || { echo "apps/mobile: adb reverse of the port $$port failed on $$device: the app could not reach localhost:$$port (see README.md)"; exit 1; }; \
	  done; \
	  echo "apps/mobile: ports $${PORT:-8000} and $${IDP_PORT:-8080} of this machine forwarded to $$device"; fi; \
	echo "apps/mobile: flutter run on $$device ($$platform)"; \
	flutter run -d "$$device" $$flavor --dart-define-from-file=config/development.json \
	  --dart-define=API_BASE_URL="$$PUBLIC_BASE_URL" --dart-define=OIDC_ISSUER="$$OIDC_ISSUER" --dart-define=OIDC_CLIENT_ID="$$OIDC_CLIENT_ID"

# Scenario of the pair (CTR-5): sign-in through the identity provider, note
# created and listed, sign-out with revocation, account deletion. Needs the
# back on PUBLIC_BASE_URL and the identity provider of infra/compose.yaml
# running (`make infra-up` at the root, then `make -C apps/api dev`).
# E2E_DEFINES adds values to the scenario, for instance a second identity
# provider: --dart-define=E2E_OTHER_ISSUER=… (and E2E_OTHER_CLIENT, _USER, _PASSWORD).
e2e:
	$(NEED_LOCAL)
	$(DEPS)
	@$(LOAD_ENV); flutter test e2e --dart-define-from-file=config/development.json \
	  --dart-define=API_BASE_URL="$$PUBLIC_BASE_URL" --dart-define=OIDC_ISSUER="$$OIDC_ISSUER" --dart-define=OIDC_CLIENT_ID="$$OIDC_CLIENT_ID" $(E2E_DEFINES)

# All or nothing: every file to change is checked first; then, without a back
# (front alone), notes leave the contract apps/api/openapi.yaml; then the app.
remove-example:
	@$(MAKE) --no-print-directory remove-example-check
	@$(MAKE) --no-print-directory remove-contract-notes
	@$(MAKE) --no-print-directory remove-example-apply

.PHONY: remove-contract-notes
remove-contract-notes:
	@if [ ! -f ../api/Makefile ] && [ -f ../api/openapi.yaml ]; then \
	  yq=yq; yq --version 2>/dev/null | grep -q 'mikefarah.* v4\.' || yq="docker run --rm -i $(YQ_IMAGE)"; \
	  $$yq 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"]) | del(.components.schemas.Note) | del(.components.schemas.NotePage) | del(.components.schemas.NoteCreate) | del(.components.schemas.NoteUpdate) | del(.components.parameters.NoteId) | .tags |= map(select(.name != "notes")) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Cursor")] | length) == 0); del(.components.parameters.Cursor)) | with(select(([.. | select(tag == "!!str" and . == "#/components/parameters/Limit")] | length) == 0); del(.components.parameters.Limit))' \
	    - < ../api/openapi.yaml > ../api/openapi.yaml.tmp \
	    || { rm -f ../api/openapi.yaml.tmp; echo "remove-example: apps/api/openapi.yaml could not be changed; nothing removed from the app" >&2; exit 1; }; \
	  mv ../api/openapi.yaml.tmp ../api/openapi.yaml \
	    || { echo "remove-example: apps/api/openapi.yaml could not be replaced; nothing removed from the app" >&2; exit 1; }; \
	  echo "remove-example: notes removed from apps/api/openapi.yaml (contract only, no back app)"; fi
