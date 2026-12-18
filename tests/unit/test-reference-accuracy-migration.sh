#!/bin/bash
# test-reference-accuracy-migration.sh — core/feature-reference-lifecycle-accuracy.
#
# `aic.sh migrate reference-accuracy` pose `accuracy` sur les références de
# règle métier existantes, d'après leur état lisible :
#   conflict      : la section « Incohérences ouvertes » porte une ligne ;
#   to_validate   : le bandeau « non relue » est présent ;
#   to_propagate  : une relecture signée valide existe.
# Invariants : jamais `aligned` ; jamais d'écrasement d'une valeur posée ;
# dry-run par défaut ; relance sans effet ; fiche de livrable, contrat
# technique, référence close ou sans état lisible jamais modifiés ; une valeur
# interdite pour le statut (brouillon et `to_propagate`) n'est pas posée ;
# l'orchestrateur `migrate plan` liste la migration.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

for bin in jq yq; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-reference-accuracy-migration SKIP ($bin absent)"; exit 0; }
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-ref-accuracy-migration.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() { echo "✗ $1" >&2; exit 1; }

p="$tmp/p"
mkdir -p "$p/.ai" "$p/.docs/features/reference" "$p/.docs/features/core" "$p/.docs/features/back"
cp -R "$repo_root/.ai/scripts" "$repo_root/.ai/schema" "$p/.ai/"
printf 'docs_root: ".docs"\nproject_id: "ref-accuracy-migration"\n' > "$p/.ai/config.yml"
(cd "$p" && git init -q)

fiche() {
  # fiche <scope/id> <type> <statut> [ligne accuracy] ; corps sur stdin.
  local scope="${1%%/*}" id="${1##*/}"
  {
    printf -- '---\nid: %s\nscope: %s\ntitle: "%s"\nstatus: %s\ntype: %s\n' "$id" "$scope" "$id" "$3" "$2"
    [[ -n "${4:-}" ]] && printf '%s\n' "$4"
    printf 'depends_on: []\ntouches: []\n---\n\n'
    cat
  } > "$p/.docs/features/$1.md"
}
BANNER="> Règle décrite d'après le code, non relue par le métier."
ISSUES=$'## Incohérences ouvertes\n\n| ID | Nature | Fiche | Constat | Question |\n|---|---|---|---|---|'

printf '%s\n\n# Conflit\n\n%s\n| I1 | règle |  | le code compte deux années | une seule ? |\n' "$BANNER" "$ISSUES" \
  | fiche reference/ref-conflit reference active
printf '%s\n\n# Non relue\n\n%s\n' "$BANNER" "$ISSUES" | fiche reference/ref-non-relue reference active
printf '%s\n\n# Brouillon non relu\n' "$BANNER" | fiche reference/ref-brouillon reference draft
printf '%s\n\n# Déjà posée\n' "$BANNER" | fiche reference/ref-deja reference active "accuracy: aligned"
printf '%s\n\n# Close\n' "$BANNER" | fiche reference/ref-close reference deprecated
printf '# Sans état lisible\n\nUne règle.\n' | fiche reference/ref-indeterminee reference active
printf '# Contrat technique\n\n## Historique / décisions\n\n- 2026-11-01 : création.\n' | fiche core/contrat-technique contract active
printf '%s\n\n# Livrable\n' "$BANNER" | fiche back/livrable feature active

# Relecture signée valide : ligne signée, extracteur déclaré, rapport de
# vérification complet scellé par l'empreinte de la règle.
signed_body() {
  printf '# %s\n\nRévision du code lue : r1\n\nLa règle.\n\n## Historique / décisions\n\n' "$1"
  printf -- '- 2026-11-26 : règle extraite du code par claude.\n'
  printf -- '- 2026-11-27 : règle relue par metier-crm — `%s/review/s.md`.\n' "$1"
}
signed_body ref-signee | fiche reference/ref-signee reference active
signed_body ref-signee-brouillon | fiche reference/ref-signee-brouillon reference draft
for id in ref-signee ref-signee-brouillon; do
  fp="$(bash -c '. "$1"; knowledge_reference_fingerprint "$2"' _ "$p/.ai/scripts/_knowledge-review.sh" "$p/.docs/features/reference/$id.md")"
  mkdir -p "$p/.docs/features/reference/$id/review"
  printf -- '---\nreviewer: metier-crm\nverdict: go\nrevision: r1\nproduction: identique\nreference_sha256: %s\n---\n\n## Éléments vérifiés\n\n- seuil : `src/regle.sql:12`\n' \
    "$fp" > "$p/.docs/features/reference/$id/review/s.md"
done
bash -c '. "$1"; knowledge_reference_review_json "$2"' _ "$p/.ai/scripts/_knowledge-review.sh" "$p/.docs/features/reference/ref-signee.md" \
  | jq -e '.reviewed == true' >/dev/null || fail "préparation : la relecture signée de ref-signee devrait être valide"

snapshot() { (cd "$p" && find .docs -type f -name '*.md' -print0 | sort -z | xargs -0 shasum); }
acc() { awk '/^---$/{c++; next} c==1 && /^accuracy:/{sub(/^accuracy:[[:space:]]*/, ""); print}' "$p/.docs/features/$1.md"; }
migrate() { (cd "$p" && bash .ai/scripts/aic.sh migrate reference-accuracy "$@" 2>&1); }

# ─── Dry-run : rien n'est écrit, le compte est annoncé ───
before="$(snapshot)"
out="$(migrate)" || { echo "$out"; fail "dry-run en échec"; }
[[ "$(snapshot)" == "$before" ]] || fail "dry-run : des fiches ont été modifiées"
grep -qF "Dry-run: 4 fiche(s)" <<<"$out" || { echo "$out"; fail "dry-run : compte attendu 4"; }
grep -qF "ref-indeterminee.md" <<<"$out" || { echo "$out"; fail "dry-run : référence sans état lisible non signalée"; }
grep -qF "ref-signee-brouillon.md" <<<"$out" || { echo "$out"; fail "dry-run : brouillon signé non signalé"; }
echo "  ✓ dry-run : aucune écriture, quatre fiches annoncées, cas à décider signalés"

# ─── Apply : chaque cas ───
out="$(migrate --apply)" || { echo "$out"; fail "apply en échec"; }
[[ "$(acc reference/ref-conflit)" == conflict ]] || { echo "$out"; fail "incohérence ouverte : conflict attendu, vu '$(acc reference/ref-conflit)'"; }
[[ "$(acc reference/ref-non-relue)" == to_validate ]] || { echo "$out"; fail "bandeau : to_validate attendu, vu '$(acc reference/ref-non-relue)'"; }
[[ "$(acc reference/ref-brouillon)" == to_validate ]] || fail "brouillon avec bandeau : to_validate attendu"
[[ "$(acc reference/ref-signee)" == to_propagate ]] || { echo "$out"; fail "relecture signée : to_propagate attendu, vu '$(acc reference/ref-signee)'"; }
[[ "$(acc reference/ref-deja)" == aligned ]] || fail "valeur déjà posée écrasée"
[[ -z "$(acc reference/ref-signee-brouillon)" ]] || fail "brouillon : to_propagate interdit posé"
[[ -z "$(acc reference/ref-close)" ]] || fail "référence close modifiée"
[[ -z "$(acc reference/ref-indeterminee)" ]] || fail "référence sans état lisible modifiée"
[[ -z "$(acc core/contrat-technique)" ]] || fail "contrat technique modifié"
[[ -z "$(acc back/livrable)" ]] || fail "fiche de livrable modifiée"
echo "  ✓ apply : conflict, to_validate, to_propagate posés ; rien d'autre"

# Jamais aligned (seule la valeur posée à la main subsiste).
[[ "$(cd "$p" && grep -rl '^accuracy: aligned$' .docs/features | wc -l | tr -d ' ')" == 1 ]] \
  || fail "la migration a posé aligned"
# La valeur est écrite juste après status, le reste du fichier intact.
awk '/^status:/{getline n; print n; exit}' "$p/.docs/features/reference/ref-conflit.md" | grep -x 'accuracy: conflict' >/dev/null \
  || fail "accuracy non écrit juste après status"
grep -qF "| I1 | règle |" "$p/.docs/features/reference/ref-conflit.md" || fail "corps de la fiche altéré"
(cd "$p" && bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1) \
  || { (cd "$p" && bash .ai/scripts/check-features.sh --no-write); fail "check-features rouge après migration"; }
echo "  ✓ jamais aligned, écriture après status, check-features vert"

# ─── Relance : sans effet ───
after="$(snapshot)"
out="$(migrate --apply)" || { echo "$out"; fail "relance en échec"; }
[[ "$(snapshot)" == "$after" ]] || fail "relance : fiches modifiées"
out="$(migrate)"
if grep -qE 'Dry-run: [1-9]' <<<"$out"; then echo "$out"; fail "relance : migration encore annoncée"; fi
echo "  ✓ relance sans effet"

# ─── Orchestrateur ───
plan="$(cd "$p" && bash .ai/scripts/aic.sh migrate plan 2>&1)" || true
grep -qF "reference-accuracy" <<<"$plan" || { echo "$plan"; fail "migrate plan : migration reference-accuracy absente"; }
echo "  ✓ migrate plan liste reference-accuracy"

echo "✅ test-reference-accuracy-migration PASS"
