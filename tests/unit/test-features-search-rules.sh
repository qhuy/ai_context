#!/bin/bash
# test-features-search-rules.sh — workflow/knowledge-business-rule-links.
#
# features-search.sh indique les règles métier liées à une fiche (champ JSON
# additif `rules`, lignes texte), sans changer le classement ni la sortie
# d'une fiche sans lien.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-features-search-rules.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

make_repo() {
  local dir="$1"
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema"
  for script in _lib.sh _vcs.sh build-feature-index.sh features-search.sh; do
    cp "$repo_root/.ai/scripts/$script" "$dir/.ai/scripts/$script"
  done
  cp "$repo_root/.ai/schema/feature.schema.json" "$dir/.ai/schema/"
  printf 'docs_root: ".docs"\nproject_id: "search-rules"\n' > "$dir/.ai/config.yml"
  (cd "$dir" && git init -q)
}

corpus() {
  # $1 : racine ; $2 : 1 pour poser les liens, 0 sinon.
  local root="$1" links="$2" refs_a="external_refs: {}" refs_b="external_refs: {}"
  if [[ "$links" -eq 1 ]]; then
    refs_a="external_refs:
  knowledge_applies:
    - feature://crm/conditions
  knowledge_proposes: [knowledge://crm/relance]"
    refs_b="external_refs:
  knowledge_applies: [feature://autre/crm/conditions]"
  fi
  _bk_feature "$root" front relance-bandeau active "Bandeau de relance du panier" "[relance panier]" "$refs_a" "Bandeau."
  _bk_feature "$root" crm relance-email active "Relance du panier par e-mail" "[relance panier]" "$refs_b" "E-mail."
  _bk_feature "$root" crm relance-export active "Export des relances" "[relance]" "external_refs: {}" "Export."
}

make_repo "$tmp/with"
make_repo "$tmp/without"
corpus "$tmp/with" 1
corpus "$tmp/without" 0

search() { (cd "$1" && bash .ai/scripts/features-search.sh "${@:2}"); }

with_json="$(search "$tmp/with" --json relance panier)"
without_json="$(search "$tmp/without" --json relance panier)"

# Classement identique avec et sans liens.
[[ "$(jq -c 'map(.scope + "/" + .id + ":" + (.score | tostring))' <<<"$with_json")" \
   == "$(jq -c 'map(.scope + "/" + .id + ":" + (.score | tostring))' <<<"$without_json")" ]] \
  || fail "le classement change avec les liens"

# Fiche sans lien : sortie identique, aucun champ rules.
[[ "$(jq -c '.[] | select(.id == "relance-export")' <<<"$with_json")" \
   == "$(jq -c '.[] | select(.id == "relance-export")' <<<"$without_json")" ]] \
  || fail "fiche sans lien : sortie modifiée"
jq -e 'all(.[]; has("rules") | not)' <<<"$without_json" >/dev/null || fail "corpus sans lien : champ rules inattendu"

# Fiche liée : règles appliquées et proposées, formes bloc et en ligne.
jq -e '.[] | select(.id == "relance-bandeau") | .rules == {applies: ["feature://crm/conditions"], proposes: ["knowledge://crm/relance"]}' \
  <<<"$with_json" >/dev/null || fail "règles de relance-bandeau absentes ($with_json)"
jq -e '.[] | select(.id == "relance-email") | .rules == {applies: ["feature://autre/crm/conditions"], proposes: []}' \
  <<<"$with_json" >/dev/null || fail "règles de relance-email absentes"

# Sortie texte : une ligne par règle, aucune pour la fiche sans lien.
text="$(search "$tmp/with" relance panier)"
grep -qx "    règle appliquée : feature://crm/conditions" <<<"$text" || fail "texte : règle appliquée absente ($text)"
grep -qx "    changement de règle proposé : knowledge://crm/relance" <<<"$text" || fail "texte : proposition absente"
[[ "$(grep -c "règle appliquée" <<<"$text")" -eq 2 ]] || fail "texte : nombre de lignes de règle inattendu"
plain="$(search "$tmp/without" relance panier)"
if grep -q "règle" <<<"$plain"; then fail "texte sans lien : ligne de règle inattendue"; fi

echo "✅ test-features-search-rules PASS"
