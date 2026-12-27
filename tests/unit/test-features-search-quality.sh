#!/bin/bash
# test-features-search-quality.sh — invariant keywords + corpus golden indépendant.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
golden="$repo_root/tests/fixtures/features-search-golden.json"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-search-quality.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" \
  "$tmp/.docs/features/noise" "$tmp/.docs/features/ztarget"
for script in _lib.sh build-feature-index.sh features-search.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "search-quality-test"\n' > "$tmp/.ai/config.yml"

cat > "$tmp/.docs/features/ztarget/comp-rights.md" <<'MD'
---
id: comp-rights
scope: ztarget
title: Habilitations du module de compensation
keywords:
  - droit COMP
  - autoriser compensation utilisateur
status: done
type: feature
depends_on: []
touches: []
---
MD

cat > "$tmp/.docs/features/ztarget/countries.md" <<'MD'
---
id: countries
scope: ztarget
title: Paramétrage des pays
keywords:
  - suppression bloquée
  - blocage suppression pays
status: done
type: feature
depends_on: []
touches: []
---
MD

# Conserver la garantie golden historique distincte de l'exact Countries.
cat > "$tmp/.docs/features/ztarget/blocked-deletion.md" <<'MD'
---
id: blocked-deletion
scope: ztarget
title: Blocage lors de la suppression d'un dossier
keywords:
  - autorisation de suppression sensible
status: done
type: feature
depends_on: []
touches: []
---
MD

cat > "$tmp/.docs/features/ztarget/vat-rates.md" <<'MD'
---
id: vat-rates
scope: ztarget
title: API des taux de TVA
keywords:
  - suppression refusée si utilisée
status: done
type: feature
depends_on: []
touches: []
---
MD

# Chaque candidat composé peut utiliser une ancre structurelle et un seul
# keyword. Ces deux formulations indépendantes ne doivent jamais fusionner.
cat > "$tmp/.docs/features/ztarget/split-keywords.md" <<'MD'
---
id: split-keywords
scope: ztarget
title: Configuration sans rapport
keywords:
  - alpha beta
  - gamma delta
status: done
type: feature
depends_on: []
touches: []
---
MD

# Une formulation exacte partagée reste une ambiguïté visible et déterministe.
for duplicate in a b; do
  cat > "$tmp/.docs/features/ztarget/customer-card-$duplicate.md" <<MD
---
id: customer-card-$duplicate
scope: ztarget
title: Variante $duplicate de la fiche client
keywords:
  - fiche client
status: done
type: feature
depends_on: []
touches: []
---
MD
done

# Quatre fiches ne couvrant chacune qu'un terme de la requête doivent être
# filtrées par la règle de confiance multi-termes.
for sparse in \
  "a|Sujet alpha|recherche" \
  "b|Sujet bravo|intentionnelle" \
  "c|Sujet charlie|feature" \
  "d|Sujet delta|contexte"; do
  sparse_id="${sparse%%|*}"
  sparse_rest="${sparse#*|}"
  sparse_title="${sparse_rest%%|*}"
  sparse_keyword="${sparse_rest##*|}"
  cat > "$tmp/.docs/features/noise/sparse-$sparse_id.md" <<MD
---
id: sparse-$sparse_id
scope: noise
title: $sparse_title
keywords:
  - $sparse_keyword
status: done
type: feature
depends_on: []
touches: []
---
MD
done

cat > "$tmp/.docs/features/ztarget/bil-sport.md" <<'MD'
---
id: bil-sport
scope: ztarget
title: Comptabilité de la billetterie sportive
keywords:
  - BIL_SPORT
  - rapprochement billetterie sportive
status: done
type: feature
depends_on: []
touches: []
---
MD

cat > "$tmp/.docs/features/ztarget/cross-sensitive.md" <<'MD'
---
id: cross-sensitive
scope: ztarget
title: Contrôle transverse des opérations sensibles
keywords:
  - droit transversal
  - autorisation de suppression
status: done
type: feature
depends_on: []
touches: []
---
MD

cat > "$tmp/.docs/features/ztarget/payment-crypto.md" <<'MD'
---
id: payment-crypto
scope: ztarget
title: Rotation du chiffrement des paiements
keywords:
  - renouveler les clés de paiement
status: done
type: feature
depends_on: []
touches: []
---
MD

# Ces fiches couvrent tous les termes demandés, mais seulement en fusionnant des
# formulations distinctes. Elles ne doivent pas égaler un keyword exact.
for i in $(seq -w 1 12); do
  cat > "$tmp/.docs/features/noise/noise-$i.md" <<MD
---
id: noise-$i
scope: noise
title: Bruit lexical $i
keywords:
  - droit générique $i
  - traitement COMP $i
  - suppression générique $i
  - opération bloquée $i
  - code BIL $i
  - domaine SPORT $i
status: done
type: feature
depends_on: []
touches: []
---
MD
done

(
  cd "$tmp"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null

  # Invariant exhaustif : chaque keyword déclaré retrouve sa fiche dans le top 5.
  keyword_total=0
  unique_keyword_total=0
  unique_keyword_top1=0
  duplicated_keyword_occurrences=0
  while IFS= read -r encoded; do
    row="$(printf '%s' "$encoded" | base64 --decode 2>/dev/null || printf '%s' "$encoded" | base64 -D)"
    key="$(printf '%s' "$row" | jq -r '.key')"
    keyword="$(printf '%s' "$row" | jq -r '.keyword')"
    results="$(bash .ai/scripts/features-search.sh --json "$keyword")" \
      || fail "keyword sans résultat : $keyword ($key)"
    printf '%s' "$results" | jq -e --arg key "$key" \
      'map(.scope + "/" + .id) | index($key) != null' >/dev/null \
      || fail "keyword hors top 5 : $keyword ($key)"
    owner_count="$(jq --arg keyword "$keyword" '
      [.features[] | select((.keywords // []) | index($keyword) != null)] | length
    ' .ai/.feature-index.json)"
    if [[ "$owner_count" -eq 1 ]]; then
      unique_keyword_total=$((unique_keyword_total + 1))
      printf '%s' "$results" | jq -e --arg key "$key" \
        '.[0] | (.scope + "/" + .id) == $key' >/dev/null \
        || fail "keyword unique hors top 1 : $keyword ($key)"
      unique_keyword_top1=$((unique_keyword_top1 + 1))
    else
      duplicated_keyword_occurrences=$((duplicated_keyword_occurrences + 1))
    fi
    keyword_total=$((keyword_total + 1))
  done < <(jq -r '.features[] | (.scope + "/" + .id) as $key | .keywords[]? | {key: $key, keyword: .} | @base64' .ai/.feature-index.json)

  top1=0
  top5=0
  query_total=0
  declared_ambiguities=0
  score_ties=0
  forbidden_total=0
  forbidden_absent=0

  while IFS= read -r encoded; do
    case_json="$(printf '%s' "$encoded" | base64 --decode 2>/dev/null || printf '%s' "$encoded" | base64 -D)"
    query="$(printf '%s' "$case_json" | jq -r '.query')"
    acceptable="$(printf '%s' "$case_json" | jq -c '.acceptable')"
    forbidden="$(printf '%s' "$case_json" | jq -c '.forbidden')"
    top_n="$(printf '%s' "$case_json" | jq -r '.top_n')"
    results="$(bash .ai/scripts/features-search.sh --json "$query")" \
      || fail "golden sans résultat : $query"
    keys="$(printf '%s' "$results" | jq -c 'map(.scope + "/" + .id)')"
    rank="$(jq -n --argjson keys "$keys" --argjson acceptable "$acceptable" '
      [range(0; $keys | length) | select($keys[.] as $key | $acceptable | index($key) != null)]
      | if length == 0 then 0 else (.[0] + 1) end
    ')"
    [[ "$rank" -gt 0 && "$rank" -le "$top_n" ]] \
      || fail "golden hors top $top_n : $query (rang=$rank, résultats=$keys)"
    [[ "$rank" -eq 1 ]] && top1=$((top1 + 1))
    [[ "$rank" -le 5 ]] && top5=$((top5 + 1))
    [[ "$(printf '%s' "$acceptable" | jq 'length')" -gt 1 ]] \
      && declared_ambiguities=$((declared_ambiguities + 1))
    tie_count="$(printf '%s' "$results" | jq 'if length == 0 then 0 else .[0].score as $s | map(select(.score == $s)) | length end')"
    [[ "$tie_count" -gt 1 ]] && score_ties=$((score_ties + 1))
    forbidden_count="$(jq -n --argjson keys "$keys" --argjson forbidden "$forbidden" '
      [$forbidden[] | select(. as $key | $keys | index($key) != null)] | length
    ')"
    [[ "$forbidden_count" -eq 0 ]] \
      || fail "contre-exemple présent dans le résultat par défaut : $query (résultats=$keys)"
    forbidden_total=$((forbidden_total + $(printf '%s' "$forbidden" | jq 'length')))
    forbidden_absent=$((forbidden_absent + $(printf '%s' "$forbidden" | jq 'length') - forbidden_count))
    query_total=$((query_total + 1))
  done < <(jq -r '.[] | @base64' "$golden")

  # Les régressions exactes visent le top 1 sans perdre leur nature exacte.
  for regression in "droit COMP|comp-rights" "suppression bloquée|countries" "BIL_SPORT|bil-sport"; do
    query="${regression%%|*}"
    expected="${regression##*|}"
    results="$(bash .ai/scripts/features-search.sh --json "$query")"
    printf '%s' "$results" | jq -e --arg expected "$expected" \
      '.[0].id == $expected
       and .[0].match_kind == "exact_keyword"
       and .[0].confidence == "exact_phrase"
       and .[0].coverage.matched == .[0].matched
       and .[0].coverage.total == .[0].terms' >/dev/null \
      || fail "régression exacte non prioritaire : $query"
  done

  # Le contexte structurel du titre peut compléter le symptôme d'un keyword.
  vat_results="$(bash .ai/scripts/features-search.sh --json "suppression taux tva déjà utilisé")"
  printf '%s' "$vat_results" | jq -e '
    .[0].id == "vat-rates"
    and .[0].match_kind == "title_keyword"
    and .[0].candidate_sources == ["title", "keyword"]
    and .[0].matched_keyword == "suppression refusée si utilisée"
    and .[0].matched >= .[0].required_matches
  ' >/dev/null || fail "intention composée titre + keyword non prioritaire : $vat_results"

  countries_results="$(bash .ai/scripts/features-search.sh --json "pays suppression bloquée")"
  printf '%s' "$countries_results" | jq -e '
    .[0].id == "countries"
    and .[0].match_kind == "title_keyword"
    and .[0].matched == 3
  ' >/dev/null || fail "ancre pays + suppression bloquée non prioritaire : $countries_results"

  # Deux keywords ne sont jamais combinés entre eux : le meilleur reste à 2/4.
  split_results="$(bash .ai/scripts/features-search.sh --json "alpha beta gamma delta")"
  printf '%s' "$split_results" | jq -e '
    map(select(.id == "split-keywords"))
    | length == 1 and .[0].matched == 2 and .[0].terms == 4
  ' >/dev/null || fail "cumul artificiel entre keywords : $split_results"

  # Une requête multi-termes insuffisamment couverte ne retourne aucun bruit.
  set +e
  sparse_results="$(bash .ai/scripts/features-search.sh --json "recherche intentionnelle feature contexte")"
  sparse_rc=$?
  set -e
  [[ "$sparse_rc" -eq 1 ]] || fail "couverture 1/4 acceptée : $sparse_results"
  printf '%s' "$sparse_results" | jq -e 'length == 0' >/dev/null \
    || fail "résultats insuffisamment couverts présents : $sparse_results"

  # Répéter un terme ne crée pas plusieurs unités de couverture distinctes.
  set +e
  repeated_results="$(bash .ai/scripts/features-search.sh --json \
    "recherche recherche recherche zxqv blorf quux")"
  repeated_rc=$?
  set -e
  [[ "$repeated_rc" -eq 1 ]] || fail "répétition comptée comme couverture : $repeated_results"
  printf '%s' "$repeated_results" | jq -e 'length == 0' >/dev/null \
    || fail "bruit accepté grâce à des termes répétés : $repeated_results"

  # Les formulations dupliquées restent toutes visibles, à score égal, avec
  # un ordre lexical stable entre deux exécutions.
  duplicate_results="$(bash .ai/scripts/features-search.sh --json "fiche client")"
  duplicate_results_again="$(bash .ai/scripts/features-search.sh --json "fiche client")"
  [[ "$duplicate_results" == "$duplicate_results_again" ]] \
    || fail "ordre non déterministe sur une formulation dupliquée"
  printf '%s' "$duplicate_results" | jq -e '
    [.[0:2][] | .id] == ["customer-card-a", "customer-card-b"]
    and .[0].score == .[1].score
    and all(.[0:2][]; .match_kind == "exact_keyword")
  ' >/dev/null || fail "ambiguïté exacte dupliquée masquée : $duplicate_results"

  printf 'keywords_top5=%s/%s unique_keywords_top1=%s/%s duplicated_keyword_occurrences=%s recall_top1=%s/%s recall_top5=%s/%s ambiguities=%s score_ties=%s forbidden_absent=%s/%s\n' \
    "$keyword_total" "$keyword_total" "$unique_keyword_top1" "$unique_keyword_total" \
    "$duplicated_keyword_occurrences" "$top1" "$query_total" "$top5" "$query_total" \
    "$declared_ambiguities" "$score_ties" "$forbidden_absent" "$forbidden_total"
)

echo "✅ test-features-search-quality PASS"
