#!/bin/bash
# test-pipefail-early-reader.sh — core/tubes-lecteur-sortie-precoce.
#
# Sous `set -o pipefail`, `echo "$x" | grep -q …` échoue quand grep sort avant
# la fin de l'écriture : l'écrivain reçoit SIGPIPE (code 141) ou une erreur
# d'écriture, et la condition devient fausse alors que le motif est présent.
# Les commandes internes echo/printf de bash écrivent ligne par ligne dans un
# tube : le défaut ne demande qu'un lecteur rapide ou une machine chargée.
#
# 1. Comportement : une fiche dont l'en-tête dépasse la mémoire tampon d'un
#    tube (≈ 300 Ko) passe check-features. Avant la correction, ses clés
#    obligatoires étaient annoncées « manquantes » à chaque passage.
# 2. Garde : aucun script du runtime ni du modèle ne remet un lecteur qui sort
#    tôt (`grep -q`, `grep -m`, `head`) derrière un tube.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

for bin in jq yq; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-pipefail-early-reader SKIP ($bin absent)"; exit 0; }
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-pipefail-early-reader.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $1"; exit 1; }

# ─── 1. Comportement : en-tête plus gros que la mémoire tampon d'un tube ───
mkdir -p "$tmp/p/.ai" "$tmp/p/.docs/features/core"
cp -R "$repo_root/.ai/scripts" "$repo_root/.ai/schema" "$tmp/p/.ai/"
printf 'docs_root: ".docs"\nproject_id: "pipefail-early-reader"\n' > "$tmp/p/.ai/config.yml"
(cd "$tmp/p" && git init -q)
{
  printf -- '---\nid: gros-entete\nscope: core\ntitle: "Gros en-tête"\nstatus: active\ntype: feature\n'
  printf 'depends_on: []\ntouches: []\nkeywords:\n'
  awk 'BEGIN { for (i = 1; i <= 12000; i++) printf "  - mot-cle-numero-%05d\n", i }'
  printf -- '---\n\n# Gros en-tête\n'
} > "$tmp/p/.docs/features/core/gros-entete.md"
size="$(wc -c < "$tmp/p/.docs/features/core/gros-entete.md" | tr -d ' ')"
[[ "$size" -gt 262144 ]] || fail "préparation : en-tête de $size octets, trop petit pour dépasser un tube"

rc=0
out="$(cd "$tmp/p" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || rc=$?
if [[ "$rc" -ne 0 ]] || grep -F "manquante" >/dev/null <<<"$out"; then
  echo "$out" | sed -n '1,20p'
  fail "check-features : clé présente annoncée manquante sur un en-tête de $size octets (rc=$rc)"
fi
echo "  ✓ check-features : en-tête de $size octets validé, aucune clé annoncée manquante"

# ─── 2. Garde : pas de lecteur qui sort tôt derrière un tube ───
# Un tube simple (pas `||`) suivi de grep -q/--quiet/--silent, grep -m ou head.
re='(^|[^|])\|[[:space:]]*(grep([[:space:]]+-[[:alnum:]-]+)*[[:space:]]+(-[[:alpha:]]*[qm][[:alpha:]]*|--quiet|--silent|--max-count[=[:alnum:]]*)([[:space:]]|$)|head([[:space:]]|$|\)))'
hits=""
for f in "$repo_root"/.ai/scripts/*.sh "$repo_root"/template/.ai/scripts/*.jinja; do
  [[ -f "$f" ]] || continue
  found="$(grep -nE "$re" "$f" | grep -vE '^[0-9]+:[[:space:]]*#' || true)"
  [[ -z "$found" ]] || hits+="${f#"$repo_root"/}:"$'\n'"$found"$'\n'
done
if [[ -n "$hits" ]]; then
  printf '%s' "$hits" | sed -n '1,40p'
  fail "lecteur qui sort tôt derrière un tube : préférer « grep -q … <<<\"\$var\" », ou un lecteur qui lit toute son entrée (grep … >/dev/null, sed -n '1p')"
fi
echo "  ✓ garde : aucun grep -q, grep -m ni head derrière un tube dans le runtime et le modèle"

echo "✅ test-pipefail-early-reader PASS"
