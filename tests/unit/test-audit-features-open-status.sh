#!/bin/bash
# test-audit-features-open-status.sh — core/dogfood-runtime-sync, workflow/feature-audit.
#
# Verrouille la couverture d'un scope par audit-features.sh discover :
# - les statuts ouverts (draft, planned, active) couvrent les fichiers de leurs
#   `touches:` ; une règle métier `planned` (validée, pas encore codée) compte
#   comme ouverte, comme dans le worklog automatique et la reprise ;
# - les statuts clos (done, deprecated, archived) laissent le fichier orphelin ;
# - le miroir template est identique au script runtime, une fois retirées les
#   balises d'échappement Jinja `{% raw %}` / `{% endraw %}` ;
# - sans aucun orphelin, discover conclut « Aucun orphelin détecté » au lieu
#   d'échouer sous bash 3.2 (liste vide parcourue avec set -u) ;
# - le script n'écrit aucune fiche : l'ancienne option `--apply` est refusée.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

command -v jq >/dev/null 2>&1 || { echo "⏭️  test-audit-features-open-status SKIP (jq absent)"; exit 0; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-audit-open.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $1" >&2; exit 1; }

# ─── Miroir template ───
runtime="$repo_root/.ai/scripts/audit-features.sh"
mirror="$repo_root/template/.ai/scripts/audit-features.sh.jinja"
diff -q "$runtime" <(sed -e 's/{% raw %}//g' -e 's/{% endraw %}//g' "$mirror") >/dev/null \
  || fail "miroir template divergent de .ai/scripts/audit-features.sh (hors balises raw)"
echo "  ✓ miroir template identique au script runtime"

# ─── Dépôt temporaire ───
mkdir -p "$tmp/.ai" "$tmp/.docs/features/back" "$tmp/src"
cp -R "$repo_root/.ai/scripts" "$tmp/.ai/"
printf 'docs_root: ".docs"\nproject_id: "audit-open-test"\n' > "$tmp/.ai/config.yml"
echo 'export const rule = 1;' > "$tmp/src/rule.ts"
(cd "$tmp" && git init -q)

write_index() {
  # write_index <status> : une fiche du scope back qui couvre src/rule.ts.
  jq -n --arg s "$1" '{features: [{id: "rule", scope: "back", status: $s, touches: ["src/rule.ts"]}]}' \
    > "$tmp/.ai/.feature-index.json"
}
discover() { ( cd "$tmp" && bash .ai/scripts/audit-features.sh discover back 2>&1 ); }

for status in draft planned active; do
  write_index "$status"
  out="$(discover)" || { echo "$out"; fail "$status : discover a échoué"; }
  grep -qF "Aucun orphelin détecté" <<<"$out" \
    || { echo "$out"; fail "$status : src/rule.ts devrait être couvert, sans orphelin"; }
  echo "  ✓ $status couvre src/rule.ts"
done

for status in done deprecated archived; do
  write_index "$status"
  out="$(discover)" || { echo "$out"; fail "$status : discover a échoué"; }
  grep -qF "| src/rule.ts |" <<<"$out" \
    || { echo "$out"; fail "$status : src/rule.ts devrait être orphelin"; }
  echo "  ✓ $status laisse src/rule.ts orphelin"
done

# ─── Aucune écriture de fiche ───
if out="$( cd "$tmp" && bash .ai/scripts/audit-features.sh discover back --apply 2>&1 )"; then
  echo "$out"; fail "--apply devrait être refusé"
fi
grep -qF "feature-new.md" <<<"$out" || { echo "$out"; fail "le refus de --apply ne renvoie pas vers feature-new.md"; }
[[ -z "$(find "$tmp/.docs/features" -type f)" ]] || fail "audit-features a écrit une fiche"
echo "  ✓ --apply refusé, aucune fiche écrite"

echo "✅ test-audit-features-open-status OK"
