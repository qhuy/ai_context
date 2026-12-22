#!/bin/bash
# test-check-features-type-required.sh — core/okf-strict-profile.
#
# Verrouille le durcissement v1.0 : le champ `type` est REQUIS (il était en warn
# pendant la fenêtre de migration OKF Phase 0). Trois cas discriminants :
#   1. type absent          -> échec, avec le hint de backfill
#   2. type hors enum       -> échec
#   3. type valide          -> succès
# Plus une garde anti-régression : l'absence ne doit produire QU'UN SEUL ✗
# (la présence est dérivée de `.required` du schéma ; une revalidation locale
# dupliquerait le message — régression réellement introduite puis corrigée en
# v1.0, d'où cette assertion).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

for bin in jq yq; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-check-features-type-required SKIP ($bin absent)"; exit 0; }
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-type-required.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $1"; exit 1; }

mkdir -p "$tmp/.ai" "$tmp/.docs/features/back"
cp -R "$repo_root/.ai/scripts" "$repo_root/.ai/schema" "$tmp/.ai/"
printf 'docs_root: ".docs"\nproject_id: "type-required-test"\n' > "$tmp/.ai/config.yml"

fiche="$tmp/.docs/features/back/sample.md"
write_fiche() {
  # $1 = ligne type (peut être vide)
  {
    echo "---"
    echo "id: sample"
    echo "scope: back"
    echo "title: Fiche de test"
    echo "status: active"
    [[ -n "${1:-}" ]] && echo "$1"
    echo "depends_on: []"
    echo "touches: []"
    echo "---"
    echo
    echo "# Fiche de test"
  } > "$fiche"
}

# ─── Cas 1 : type absent -> échec + hint, une seule fois ───
write_fiche ""
out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" && \
  fail "type absent devrait faire échouer check-features"

grep -q "clé frontmatter 'type' manquante" <<<"$out" \
  || { echo "$out"; fail "message attendu pour type manquant"; }
grep -q "migrate okf-type --apply" <<<"$out" \
  || { echo "$out"; fail "hint de backfill attendu dans le message"; }

count="$(echo "$out" | grep -c "sample.md.*type" || true)"
[[ "$count" -eq 1 ]] \
  || { echo "$out"; fail "type manquant doit produire 1 seul diagnostic, vu $count"; }
echo "  ✓ type absent : échec bloquant, hint présent, pas de doublon"

# ─── Cas 2 : type hors enum -> échec ───
write_fiche "type: bogus"
out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" && \
  fail "type hors enum devrait faire échouer check-features"
grep -q "type='bogus' hors enum" <<<"$out" \
  || { echo "$out"; fail "message attendu pour type hors enum"; }
echo "  ✓ type hors enum : échec bloquant"

# ─── Cas 3 : type valide -> succès ───
write_fiche "type: feature"
( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 ) \
  || { ( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write ); fail "type valide devrait passer"; }
echo "  ✓ type valide : PASS"

# ─── Garde : `type` est bien dans .required du schéma ───
jq -e '.required | index("type")' "$repo_root/.ai/schema/feature.schema.json" >/dev/null \
  || fail "type doit figurer dans .required du schéma (contrat v1.0)"
echo "  ✓ schéma : type présent dans .required"

# ─── Id générique : liste exacte signalée (jamais bloquante), sous-chaîne silencieuse ───
# (règle feature-new, « check anti fourre-tout » ; core/feature-mesh)
write_id_fiche() { # <id> <type>
  mkdir -p "$tmp/.docs/features/back"
  rm -f "$tmp"/.docs/features/back/*.md
  printf -- '---\nid: %s\nscope: back\ntitle: T\nstatus: active\ntype: %s\ndepends_on: []\ntouches: []\n---\n\n# T\n' "$1" "$2" \
    > "$tmp/.docs/features/back/$1.md"
}
for generic in passage global misc common; do
  write_id_fiche "$generic" feature
  out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" \
    || { echo "$out"; fail "id générique '$generic' refusé (doit seulement être signalé)"; }
  grep -q "id='$generic' trop générique" <<<"$out" || { echo "$out"; fail "signal attendu pour '$generic'"; }
done
for ok_id in passage-partner global-search common2 misc-tools; do
  write_id_fiche "$ok_id" feature
  ( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 ) \
    || { ( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write ); fail "id '$ok_id' refusé à tort"; }
  out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )"
  grep -q "trop générique" <<<"$out" && fail "id '$ok_id' signalé à tort"
done
echo "  ✓ id générique : 4 signalés sans refus, 4 ids voisins silencieux"

# ─── Journal : signalé seulement, jamais bloquant, type feature uniquement ───
write_id_fiche sans-journal feature
out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" \
  || { echo "$out"; fail "fiche feature sans journal refusée (doit seulement être signalée)"; }
grep -q "sans-journal.md : journal .worklog.md absent" <<<"$out" || { echo "$out"; fail "signal attendu : journal absent"; }
printf '# Journal\n' > "$tmp/.docs/features/back/sans-journal.worklog.md"
out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" || fail "fiche avec journal refusée"
grep -q "journal .worklog.md absent" <<<"$out" && fail "signal à tort : le journal existe"
# Journal sans fiche : signalé, jamais bloquant
write_id_fiche vivante feature
printf '# Journal\n' > "$tmp/.docs/features/back/orphelin.worklog.md"
printf '# Journal\n' > "$tmp/.docs/features/back/vivante.worklog.md"
out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" || { echo "$out"; fail "journal orphelin refusé"; }
grep -q "orphelin.worklog.md : journal sans fiche" <<<"$out" || { echo "$out"; fail "signal attendu : journal sans fiche"; }
grep -q "vivante.worklog.md : journal sans fiche" <<<"$out" && fail "signal à tort : la fiche existe"
rm -f "$tmp"/.docs/features/back/orphelin.worklog.md
write_id_fiche fiche-contrat contract
out="$( cd "$tmp" && bash .ai/scripts/check-features.sh --no-write 2>&1 )" || { echo "$out"; fail "fiche contract refusée"; }
grep -q "journal .worklog.md absent" <<<"$out" && fail "signal à tort sur une fiche de type contract"
echo "  ✓ journal : signalé pour feature sans journal, silencieux sinon, jamais bloquant"

# ─── Champs progress longs : signalés au-delà de 200 caractères, jamais bloquants ───
# (règle business-knowledge « Champs d'en-tête »). Accents : des caractères, pas des octets.
write_long() { # <step> <resume_hint>
  rm -f "$tmp"/.docs/features/back/*.md
  printf -- '---\nid: longue\nscope: back\ntitle: T\nstatus: active\ntype: contract\ndepends_on: []\ntouches: []\nprogress:\n  phase: test\n  step: "%s"\n  blockers: []\n  resume_hint: "%s"\n  updated: 2026-12-20\n---\n\n# T\n' "$1" "$2" \
    > "$tmp/.docs/features/back/longue.md"
  out="$( cd "$tmp" && LC_ALL=C bash .ai/scripts/check-features.sh --no-write 2>&1 )" || { echo "$out"; fail "champ long refusé"; }
}
e200="$(printf 'é%.0s' {1..200})"
write_long "$e200" "$e200"
grep -q "plus de 200 caractères" <<<"$out" && fail "200 caractères accentués signalés à tort"
write_long "${e200}é" court
grep -q "1 champ(s) progress de plus de 200 caractères.*back/longue step 201" <<<"$out" || { echo "$out"; fail "step de 201 caractères non signalé"; }
write_long court "${e200}é"
grep -q "back/longue resume_hint 201" <<<"$out" || { echo "$out"; fail "resume_hint de 201 caractères non signalé"; }
echo "  ✓ champs progress : 201 caractères signalés, 200 silencieux, jamais bloquant"

echo "✅ test-check-features-type-required PASS"
