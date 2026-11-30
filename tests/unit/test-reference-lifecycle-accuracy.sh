#!/bin/bash
# test-reference-lifecycle-accuracy.sh — core/feature-reference-lifecycle-accuracy.
#
# Verrouille le contrat des deux axes d'une référence de règle métier :
# - schéma : `planned` dans l'énumération de `status`, propriété `accuracy`
#   (conflict, to_validate, to_propagate, aligned) ;
# - check-features.sh : référence `planned` + `to_propagate` acceptée ;
#   `planned` ou `accuracy` sur une fiche de livrable refusés ; valeur hors
#   énumération refusée ; combinaisons refusées (`draft` avec `to_propagate`
#   ou `aligned`, `planned` avec `to_validate` ou `aligned`) ; `deprecated` et
#   `archived` sans contrôle de combinaison ; clé dupliquée refusée ; absence
#   d'`accuracy` sur une référence active seulement signalée (fenêtre de
#   migration), jamais sur un contrat technique ;
# - index des fiches : champ `accuracy`, vide si absent, identique en lecture
#   groupée et en lecture par fiche ;
# - aic.sh : une référence `planned` est comptée et listée comme ouverte.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

for bin in jq yq; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-reference-lifecycle-accuracy SKIP ($bin absent)"; exit 0; }
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-ref-accuracy.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $1" >&2; exit 1; }

# ─── Contrat du schéma ───
schema="$repo_root/.ai/schema/feature.schema.json"
jq -e '.properties.status.enum == ["draft","planned","active","done","deprecated","archived"]' "$schema" >/dev/null \
  || fail "schéma : status.enum attendu draft, planned, active, done, deprecated, archived"
jq -e '.properties.accuracy.enum == ["conflict","to_validate","to_propagate","aligned"]' "$schema" >/dev/null \
  || fail "schéma : accuracy.enum attendu conflict, to_validate, to_propagate, aligned (ordre de gravité)"
jq -e '.required | index("accuracy") | not' "$schema" >/dev/null \
  || fail "schéma : accuracy ne doit pas être requis pendant la fenêtre de migration"
cmp -s "$schema" "$repo_root/template/.ai/schema/feature.schema.json" \
  || fail "schéma : miroir template divergent"
echo "  ✓ schéma : planned et accuracy déclarés, miroir identique"

mkdir -p "$tmp/.ai" "$tmp/.docs/features/back"
cp -R "$repo_root/.ai/scripts" "$repo_root/.ai/schema" "$tmp/.ai/"
printf 'docs_root: ".docs"\nproject_id: "ref-accuracy-test"\n' > "$tmp/.ai/config.yml"
(cd "$tmp" && git init -q)

fiche="$tmp/.docs/features/back/sample.md"
write_fiche() {
  # write_fiche <type> <status> <lignes accuracy (peut être vide)> [corps]
  {
    echo "---"
    echo "id: sample"
    echo "scope: back"
    echo "title: Fiche de test"
    echo "status: $2"
    echo "type: $1"
    [[ -n "$3" ]] && printf '%s\n' "$3"
    echo "depends_on: []"
    echo "touches: []"
    echo "---"
    echo
    echo "# Fiche de test"
    [[ -n "${4:-}" ]] && printf '\n%s\n' "$4"
    return 0
  } > "$fiche"
}
check() { ( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 ); }
expect_pass() {
  local out
  out="$(check)" || { echo "$out"; fail "$1 : devrait passer"; }
  printf '%s' "$out"
}
expect_fail() {
  local out
  if out="$(check)"; then echo "$out"; fail "$1 : devrait échouer"; fi
  grep -qF -- "$2" <<<"$out" || { echo "$out"; fail "$1 : message attendu « $2 »"; }
}

# ─── Cas acceptés ───
write_fiche reference planned "accuracy: to_propagate"
expect_pass "référence planned + to_propagate" >/dev/null
write_fiche contract planned "accuracy: conflict"
expect_pass "contrat planned + conflict" >/dev/null
write_fiche reference active "accuracy: aligned"
expect_pass "référence active + aligned" >/dev/null
write_fiche reference draft "accuracy: to_validate"
expect_pass "référence draft + to_validate" >/dev/null
write_fiche reference deprecated "accuracy: aligned"
expect_pass "référence deprecated + aligned (sans contrôle)" >/dev/null
write_fiche reference archived "accuracy: to_validate"
expect_pass "référence archived + to_validate (sans contrôle)" >/dev/null
echo "  ✓ valeurs et combinaisons admises : PASS"

# ─── Restriction de type ───
write_fiche feature planned ""
expect_fail "feature planned" "status='planned' réservé aux fiches de type reference ou contract"
write_fiche workflow active "accuracy: aligned"
expect_fail "workflow avec accuracy" "accuracy réservé aux fiches de type reference ou contract"
echo "  ✓ planned et accuracy refusés sur une fiche de livrable"

# ─── Énumération et clé dupliquée ───
write_fiche reference active "accuracy: validated"
expect_fail "accuracy hors enum" "accuracy='validated' hors enum"
write_fiche reference active $'accuracy: aligned\naccuracy: conflict'
expect_fail "accuracy dupliqué" "clé 'accuracy:' dupliquée"
echo "  ✓ accuracy hors énumération ou dupliqué refusé"

# ─── Combinaisons refusées ───
for combo in "draft to_propagate" "draft aligned" "planned to_validate" "planned aligned"; do
  read -r s a <<<"$combo"
  write_fiche reference "$s" "accuracy: $a"
  expect_fail "combinaison $s/$a" "combinaison refusée : status='$s' avec accuracy='$a'"
done
echo "  ✓ combinaisons draft/to_propagate, draft/aligned, planned/to_validate, planned/aligned refusées"

# ─── Fenêtre de migration : absence signalée sans bloquer ───
write_fiche reference active ""
out="$(expect_pass "référence active sans accuracy")"
grep -qF "accuracy absent" <<<"$out" || { echo "$out"; fail "absence d'accuracy non signalée sur une référence active"; }
grep -qF "migrate reference-accuracy" <<<"$out" || { echo "$out"; fail "hint de migration absent"; }
write_fiche reference planned ""
out="$(expect_pass "référence planned sans accuracy")"
grep -qF "accuracy absent" <<<"$out" || { echo "$out"; fail "absence d'accuracy non signalée sur une référence planned"; }
write_fiche reference draft ""
out="$(expect_pass "référence draft sans accuracy")"
if grep -qF "accuracy absent" <<<"$out"; then echo "$out"; fail "absence signalée sur un brouillon"; fi
write_fiche contract active ""
out="$(expect_pass "contrat technique sans accuracy")"
if grep -qF "accuracy absent" <<<"$out"; then echo "$out"; fail "absence signalée sur un contrat technique"; fi
write_fiche contract active "" $'## Incohérences ouvertes\n\n| ID | Nature | Fiche | Constat | Question |\n|---|---|---|---|---|'
out="$(expect_pass "contrat métier sans accuracy")"
grep -qF "accuracy absent" <<<"$out" || { echo "$out"; fail "absence non signalée sur un contrat qui porte une règle"; }
echo "  ✓ absence d'accuracy : avertissement sur référence active/planned et contrat métier, rien ailleurs"

# ─── Index : champ accuracy, lecture groupée et par fiche ───
mkdir -p "$tmp/.docs/features/rules"
write_fiche reference planned "accuracy: to_propagate"
mv "$fiche" "$tmp/.docs/features/rules/regle.md"
sed -i.bak 's/^id: sample$/id: regle/; s/^scope: back$/scope: rules/' "$tmp/.docs/features/rules/regle.md" && rm -f "$tmp/.docs/features/rules/regle.md.bak"
write_fiche feature active ""
idx="$( cd "$tmp" && bash .ai/scripts/build-feature-index.sh 2>/dev/null )"
jq -e '.features[] | select(.id == "regle") | .accuracy == "to_propagate"' <<<"$idx" >/dev/null \
  || fail "index (lecture groupée) : accuracy de la référence absent ($idx)"
jq -e '.features[] | select(.id == "sample") | .accuracy == ""' <<<"$idx" >/dev/null \
  || fail "index : accuracy doit valoir \"\" quand il est absent"
single="$( cd "$tmp" && AI_CONTEXT_INDEX_BATCH=0 bash .ai/scripts/build-feature-index.sh 2>/dev/null )"
[[ "$(jq -cS '.features' <<<"$idx")" == "$(jq -cS '.features' <<<"$single")" ]] \
  || fail "index : lecture groupée et lecture par fiche divergent"
# Repli sans yq v4 (lecture awk) : un faux yq qui ne se déclare pas en v4.
mkdir -p "$tmp/bin"
printf '#!/bin/sh\necho "yq (faux) version 3.0"\n' > "$tmp/bin/yq"; chmod +x "$tmp/bin/yq"
noyq="$( cd "$tmp" && PATH="$tmp/bin:$PATH" bash .ai/scripts/build-feature-index.sh 2>/dev/null )"
jq -e '.features[] | select(.id == "regle") | .accuracy == "to_propagate"' <<<"$noyq" >/dev/null \
  || fail "index (repli sans yq) : accuracy absent ($noyq)"
echo "  ✓ index : accuracy lu, vide si absent"

# ─── aic.sh : planned compté et listé comme ouvert ───
status_out="$( cd "$tmp" && bash .ai/scripts/aic.sh status 2>/dev/null )"
grep -qE '^- planned +: 1$' <<<"$status_out" || { echo "$status_out"; fail "aic.sh status : planned non compté"; }
frame_out="$( cd "$tmp" && bash .ai/scripts/aic.sh frame cadrer 2>/dev/null )"
grep -qF ".docs/features/rules/regle.md" <<<"$frame_out" || { echo "$frame_out"; fail "aic.sh frame : référence planned absente des fiches ouvertes"; }
echo "  ✓ aic.sh : référence planned comptée et listée comme ouverte"

echo "✅ test-reference-lifecycle-accuracy PASS"
