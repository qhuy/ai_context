#!/bin/bash
# test-knowledge-large-index.sh — workflow/knowledge-rule-copy-campaign (fiabilisation du 2026-11-28).
#
# Sur un vrai projet (477 fiches), l'index des fiches pèse 1,4 Mo, au-delà du
# plafond d'arguments d'une commande (1 Mo sous macOS, 128 Ko par argument sous
# Linux). Les commandes knowledge passaient cet index, et la liste des copies
# restantes, en argument de jq : `search`, `impacts` d'une règle du hub et
# `check-links --copies` s'arrêtaient en code 126 (« Argument list too long »)
# sans rien rendre. Ce test construit un corpus dont l'index et la liste des
# copies dépassent ces plafonds, et vérifie que chaque commande répond.
#
# Il vérifie aussi que le préfiltre de l'inventaire (fiches lues passage par
# passage seulement si elles portent un morceau de terme) garde les candidates
# dont le terme est coupé par un retour à la ligne ou écrit dans une autre casse.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-large.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_HUB AI_CONTEXT_KNOWLEDGE_LINKS_STRICT \
  AI_CONTEXT_KNOWLEDGE_COPIES_STRICT AIC_COPY_ALL

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

mkdir -p "$tmp/a/.ai/scripts" "$tmp/a/.ai/schema"
for script in _lib.sh _vcs.sh _knowledge.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/a/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$tmp/a/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "large-test"\n' > "$tmp/a/.ai/config.yml"
build_business_corpus "$tmp/a" C

# Référence signée : un terme présent dans toutes les fiches du lot.
_bk_feature "$tmp/a" crm reference-volume done "Référence de volume" "" "$(printf 'copy_terms:\n  - marqueur volumineux\ncopy_values:\n  - 42 jours')" \
  "La règle de volume : marqueur volumineux, délai de 42 jours." reference

# 360 fiches aux mots-clés longs (index > 1,2 Mo) ; chacune porte le terme dans
# 60 passages (liste des copies restantes > 1 Mo).
kw="$(printf 'mot-cle-long-numero-%04d, ' $(seq 1 120))"
body="$(for i in $(seq 1 60); do printf 'Passage %d du marqueur volumineux, sans valeur.\n\n' "$i"; done)"
for n in $(seq 1 360); do
  _bk_feature "$tmp/a" volume "fiche-$n" active "Fiche de volume $n" "[${kw%, }]" "" "$body"
done
# Terme coupé par un retour à la ligne et écrit en capitales : le préfiltre
# doit garder ces deux fiches.
_bk_feature "$tmp/a" crm terme-coupe active "Terme coupé" "" "" "$(printf 'Cette fiche porte le marqueur\nvolumineux sur deux lignes.')"
_bk_feature "$tmp/a" crm terme-capitales active "Terme en capitales" "" "" "Cette fiche porte le MARQUEUR VOLUMINEUX en capitales."
(cd "$tmp/a" && git init -q)

cd "$tmp/a"
k() { bash .ai/scripts/knowledge.sh "$@"; }

size="$(bash .ai/scripts/build-feature-index.sh | wc -c | tr -d ' ')"
[[ "$size" -gt 1200000 ]] || fail "corpus trop petit pour le test : index de $size octets"

# search : l'index des fiches entre dans le calcul des propositions.
rc=0; out="$(k search --hub hub relance 2>&1)" || rc=$?
[[ "$out" != *"Argument list too long"* && ( "$rc" -eq 0 || "$rc" -eq 1 ) ]] \
  || fail "search sur un gros index : code $rc ($out)"
[[ "$out" == *"relance-eligibilite-produits"* ]] || fail "search sur un gros index : règle attendue absente ($out)"

# impacts d'une règle du hub.
rc=0; out="$(k impacts --hub hub knowledge://crm/relance-eligibilite-produits 2>&1)" || rc=$?
[[ "$rc" -eq 0 && "$out" != *"Argument list too long"* ]] || fail "impacts sur un gros index : code $rc ($out)"
[[ "$out" == *"crm/campagne-printemps"* ]] || fail "impacts sur un gros index : livrable attendu absent ($out)"

# check-links, avec et sans copies.
rc=0; out="$(k check-links --hub hub 2>&1)" || rc=$?
[[ "$out" != *"Argument list too long"* && ( "$rc" -eq 0 || "$rc" -eq 1 ) ]] \
  || fail "check-links sur un gros index : code $rc ($out)"
rc=0; all="$(k check-links --hub hub --copies --json 2>"$tmp/err")" || rc=$?
[[ "$rc" -eq 0 ]] || fail "check-links --copies sur un gros index : code $rc ($(cat "$tmp/err"))"
copies="$(jq -r '[.[] | select(.problem == "unlinked_copy" and .uri == "feature://crm/reference-volume") | .feature] | sort | .[]' <<<"$all")"
[[ "$(grep -c '^volume/' <<<"$copies")" -eq 360 ]] || fail "check-links --copies : $(grep -c '^volume/' <<<"$copies") copies de volume, 360 attendues"
grep -qx 'crm/terme-coupe' <<<"$copies" || fail "préfiltre : terme coupé par un retour à la ligne perdu"
grep -qx 'crm/terme-capitales' <<<"$copies" || fail "préfiltre : terme en capitales perdu"
[[ "$(printf '%s' "$all" | wc -c | tr -d ' ')" -gt 1048576 ]] || fail "liste des copies trop petite pour le test"

echo "✓ test-knowledge-large-index"
