#!/bin/bash
# Contrat aic.sh — temporaires : gabarit mktemp portable (X en fin de nom, mktemp
# BSD ne remplace que les X finaux) et nettoyage de sortie effectif (inscription
# faite dans le shell principal, pas dans un sous-shell $(…)). Deux passages
# successifs ne laissent aucun « ai-context-* » sous TMPDIR, un reste au nom
# littéral d'un ancien passage ne bloque plus, et une sortie en erreur est
# nettoyée. Le rendu Copier de template-diff est remplacé par un bouchon.

set -euo pipefail

cd "$(dirname "$0")/../.."
ROOT="$PWD"

TMP="$(mktemp -d)" || { echo "✗ mktemp a échoué" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail() { echo "✗ test-aic-tmp : $1 — ligne $2" >&2; exit 1; }

T="$TMP/t"
mkdir -p "$T" "$TMP/bin"

aic() { TMPDIR="$T/" bash "$ROOT/.ai/scripts/aic.sh" "$@"; }
# Restes hors du rendu de template-diff, gardé exprès pour inspection.
leftovers() {
  find "$T" -mindepth 1 -maxdepth 1 -name 'ai-context-*' ! -name 'ai-context-template-diff.*' | sort
}

# 1. Aucun gabarit mktemp ne porte de suffixe après ses X (runtime et miroir).
for f in .ai/scripts/aic.sh template/.ai/scripts/aic.sh.jinja; do
  bad="$(grep -nE '^[^#]*mktemp[^#]*XXX+[^X"/]' "$f" || true)"
  [[ -z "$bad" ]] || fail "$f : suffixe après les X [$bad]" "$LINENO"
done

# 2. repair-copier-metadata : un reste au nom littéral (ancien gabarit) ne bloque
# plus ; deux passages réussissent et seul ce reste demeure.
literal="$T/ai-context-copier-answers.XXXXXX.yml"
: >"$literal"
for i in 1 2; do
  rc=0
  out="$(aic repair-copier-metadata 2>&1)" || rc=$?
  [[ "$rc" -eq 0 ]] || fail "repair passage $i : code 0 attendu, obtenu $rc [$(printf '%s' "$out" | tail -3)]" "$LINENO"
  [[ "$out" == *"_src_path:"* ]] || fail "repair passage $i : metadata proposée absente" "$LINENO"
  [[ "$(leftovers)" == "$literal" ]] || fail "repair passage $i : restes [$(leftovers)]" "$LINENO"
done
rm -f "$literal"

# 3. Sortie en erreur (sortie standard fermée) : le nettoyage de sortie supprime
# le temporaire déjà créé.
rc=0
aic repair-copier-metadata >&- 2>/dev/null || rc=$?
[[ "$rc" -ne 0 ]] || fail "sortie fermée : échec attendu" "$LINENO"
[[ -z "$(leftovers)" ]] || fail "sortie en erreur : restes [$(leftovers)]" "$LINENO"

# 4. status (index des fiches en temporaire) : deux passages, aucun reste.
for i in 1 2; do
  rc=0
  out="$(aic status 2>&1)" || rc=$?
  [[ "$rc" -eq 0 ]] || fail "status passage $i : code 0 attendu, obtenu $rc" "$LINENO"
  [[ "$out" =~ total\ +:\ [1-9] ]] || fail "status passage $i : index des fiches non lu" "$LINENO"
  [[ -z "$(leftovers)" ]] || fail "status passage $i : restes [$(leftovers)]" "$LINENO"
done

# 5. template-diff avec un Copier bouchon : deux passages, seuls les rendus
# (gardés exprès) restent.
# shellcheck disable=SC2016  # évalué par le bouchon, pas ici
printf '#!/bin/bash\nfor a; do d="$a"; done\nmkdir -p "$d" && echo rendu >"$d/BOUCHON.md"\n' >"$TMP/bin/copier"
chmod +x "$TMP/bin/copier"
for i in 1 2; do
  rc=0
  out="$(PATH="$TMP/bin:$PATH" aic template-diff --src-path "$TMP/src" 2>&1)" || rc=$?
  [[ "$rc" -eq 0 ]] || fail "template-diff passage $i : code 0 attendu, obtenu $rc [$(printf '%s' "$out" | tail -3)]" "$LINENO"
  [[ "$out" == *"ADD BOUCHON.md"* ]] || fail "template-diff passage $i : rendu bouchon non comparé" "$LINENO"
  [[ -z "$(leftovers)" ]] || fail "template-diff passage $i : restes [$(leftovers)]" "$LINENO"
done
renders="$(find "$T" -mindepth 1 -maxdepth 1 -name 'ai-context-template-diff.*' | wc -l | tr -d ' ')"
[[ "$renders" -eq 2 ]] || fail "template-diff : deux rendus gardés attendus, obtenu $renders" "$LINENO"

echo "✅ test-aic-tmp PASS"
