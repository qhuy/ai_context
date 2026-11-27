# packages/api-client — client generated from apps/api/openapi.yaml, never
# written by hand (core/starter-engine). Until a front starter brings its code
# generator, the generated artefact is the contract snapshot itself: `generate`
# refreshes it and `check` fails when the contract changed without regeneration.

CONTRACT := ../../apps/api/openapi.yaml

.PHONY: generate check

generate:
	cp $(CONTRACT) openapi.yaml

check:
	@cmp -s $(CONTRACT) openapi.yaml || { echo "packages/api-client: out of date with apps/api/openapi.yaml, run 'make gen-client'"; exit 1; }
	@echo "packages/api-client: matches apps/api/openapi.yaml"
