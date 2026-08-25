#!/bin/bash
# test-features-search-quality.sh — invariant keywords + corpus golden indépendant.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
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

cat > "$tmp/.docs/features/ztarget/blocked-deletion.md" <<'MD'
---
id: blocked-deletion
scope: ztarget
title: Blocage lors de la suppression d'un dossier
keywords:
  - suppression bloquée
  - autorisation de suppression sensible
status: done
type: feature
depends_on: []
touches: []
---
MD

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
  while IFS= read -r encoded; do
    row="$(printf '%s' "$encoded" | base64 --decode 2>/dev/null || printf '%s' "$encoded" | base64 -D)"
    key="$(printf '%s' "$row" | jq -r '.key')"
    keyword="$(printf '%s' "$row" | jq -r '.keyword')"
    results="$(bash .ai/scripts/features-search.sh --json "$keyword")" \
      || fail "keyword sans résultat : $keyword ($key)"
    printf '%s' "$results" | jq -e --arg key "$key" \
      'map(.scope + "/" + .id) | index($key) != null' >/dev/null \
      || fail "keyword hors top 5 : $keyword ($key)"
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

  # Les trois régressions exactes visent le top 1 sans ambiguïté déclarée.
  for regression in "droit COMP|comp-rights" "suppression bloquée|blocked-deletion" "BIL_SPORT|bil-sport"; do
    query="${regression%%|*}"
    expected="${regression##*|}"
    results="$(bash .ai/scripts/features-search.sh --json "$query")"
    printf '%s' "$results" | jq -e --arg expected "$expected" \
      '.[0].id == $expected and .[0].match_kind == "exact_keyword"' >/dev/null \
      || fail "régression exacte non prioritaire : $query"
  done

  printf 'keywords_top5=%s/%s recall_top1=%s/%s recall_top5=%s/%s ambiguities=%s score_ties=%s forbidden_absent=%s/%s\n' \
    "$keyword_total" "$keyword_total" "$top1" "$query_total" "$top5" "$query_total" \
    "$declared_ambiguities" "$score_ties" "$forbidden_absent" "$forbidden_total"
)

echo "✅ test-features-search-quality PASS"
