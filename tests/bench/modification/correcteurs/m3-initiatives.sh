# shellcheck shell=bash
. "$(dirname "$0")/commun.sh"
p="$TMP/projet"; mkdir -p "$p/.ai/scripts" "$p/.ai/schema"; cd "$p" || exit 1
cp "$DEPOT"/.ai/scripts/{_lib,build-feature-index,check-product-links}.sh .ai/scripts/
cp "$DEPOT/.ai/schema/feature.schema.json" .ai/schema/
printf 'docs_root: ".docs"\nproject_id: "essai"\n' > .ai/config.yml
i() { fiche .docs/features product "$1" "$2" $'product:\n  type: initiative\n  bet: "pari"\n  success_metric: "mesure"\n  decision_state: explore\n  next_decision_date: "2026-12-31"'; }
alerte() { grep -q 'plus de 3 initiatives' <<< "$(bash .ai/scripts/check-product-links.sh 2>&1)"; }
i a1 active; i a2 active; i a3 active; i b1 draft
sans() { ! alerte; }
critere demande sans
i a4 active
critere intact alerte
