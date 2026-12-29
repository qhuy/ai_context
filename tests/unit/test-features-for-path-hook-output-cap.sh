#!/bin/bash
# test-features-for-path-hook-output-cap.sh
#
# Sortie du hook bornee sous le seuil de Claude Code : au-dela de 10 000
# caracteres, Claude Code remplace la sortie d'un hook par un apercu de 2 Ko.
# Le corps des fiches est alors perdu alors que la memoire de session les tient
# pour injectees (mesure du 2026-12-09 : 58 injections sur 115 tronquees).
# La sortie entiere du hook (en-tete et liste des fiches compris) doit donc
# rester sous ce seuil, quel que soit le budget configure ; le mode CLI garde
# le budget configure.

set -euo pipefail

cd "$(dirname "$0")/../.."
repo_root=$(pwd)

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-hook-cap.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
# Journal de pertinence coupé : écrit en arrière-plan, il croiserait le nettoyage ci-dessus.
export AI_CONTEXT_RELEVANCE_DISABLED=1

mkdir -p "$tmp/.ai/scripts" "$tmp/.docs/features/quality"
cp "$repo_root/.ai/scripts/_lib.sh" "$tmp/.ai/scripts/_lib.sh"
cp "$repo_root/.ai/scripts/features-for-path.sh" "$tmp/.ai/scripts/features-for-path.sh"
cp "$repo_root/.ai/scripts/context-relevance-log.sh" "$tmp/.ai/scripts/context-relevance-log.sh"

# Quatre fiches de plus de 3 000 octets chacune (budget par fiche), avec des
# accents pour que octets et caracteres different : une fiche directe et ses
# trois dependances depassent ensemble le budget total de 10 000.
filler="$(printf 'Ligne accentuée de remplissage : é à ç ù, répétée pour dépasser le budget.\n%.0s' $(seq 1 50))"
for id in alpha beta gamma delta; do
  touches="  - src/other-$id.ts"
  [[ "$id" == "alpha" ]] && touches="  - src/foo.ts"
  {
    printf -- '---\nid: %s\nscope: quality\ntitle: Fiche %s\nstatus: active\ntouches:\n%s\n---\n\n' "$id" "$id" "$touches"
    printf '# Fiche %s\n\nCORPS_%s\n%s\n' "$id" "$id" "$filler"
  } > "$tmp/.docs/features/quality/$id.md"
done

cat > "$tmp/.ai/.feature-index.json" <<'JSON'
{
  "features": [
    {"scope": "quality", "id": "alpha", "path": ".docs/features/quality/alpha.md", "status": "active",
     "touches": ["src/foo.ts"], "depends_on": ["quality/beta", "quality/gamma", "quality/delta"], "touches_shared": []},
    {"scope": "quality", "id": "beta", "path": ".docs/features/quality/beta.md", "status": "active",
     "touches": ["src/other-beta.ts"], "depends_on": [], "touches_shared": []},
    {"scope": "quality", "id": "gamma", "path": ".docs/features/quality/gamma.md", "status": "active",
     "touches": ["src/other-gamma.ts"], "depends_on": [], "touches_shared": []},
    {"scope": "quality", "id": "delta", "path": ".docs/features/quality/delta.md", "status": "active",
     "touches": ["src/other-delta.ts"], "depends_on": [], "touches_shared": []}
  ]
}
JSON
touch "$tmp/.ai/.feature-index.json"
printf '[".docs/features/quality/alpha.md",".docs/features/quality/beta.md",".docs/features/quality/gamma.md",".docs/features/quality/delta.md"]\n' \
  > "$tmp/.ai/.feature-index.checked"
digest="$(cd "$tmp" && bash -c '. .ai/scripts/_lib.sh && feature_mesh_digest_from_witness .ai/.feature-index.checked "$PWD"')"
[[ -n "$digest" ]] || { echo "✗ empreinte de la fixture non calculée" >&2; exit 1; }
jq --arg d "$digest" '. + {mesh_digest: $d}' "$tmp/.ai/.feature-index.json" > "$tmp/index.json" \
  && mv "$tmp/index.json" "$tmp/.ai/.feature-index.json"

# Seuil de Claude Code, en caracteres. Le test compte en octets : une sortie
# sous le seuil en octets l'est a fortiori en caracteres.
harness_cap=10000

hook_json() {
  local session="$1"
  shift
  printf '{"session_id":"%s","tool_name":"Edit","tool_input":{"file_path":"src/foo.ts"}}' "$session" \
    | (cd "$tmp" && "$@" bash .ai/scripts/features-for-path.sh)
}

assert_under_cap() {
  local desc="$1" json="$2" bytes
  bytes="$(printf '%s' "$json" | jq -r '.hookSpecificOutput.additionalContext // "" | utf8bytelength')"
  if [[ "$bytes" -ge "$harness_cap" ]]; then
    echo "FAIL: $desc -- sortie du hook de $bytes octets, seuil de Claude Code a $harness_cap caracteres" >&2
    exit 1
  fi
  echo "PASS: $desc ($bytes octets)"
}

# 1. Budget par defaut : la sortie entiere reste sous le seuil.
out_default="$(hook_json cap-A env)"
assert_under_cap "budget par defaut : sortie entiere sous le seuil" "$out_default"
ctx_default="$(printf '%s' "$out_default" | jq -r '.hookSpecificOutput.additionalContext')"
grep -q 'CORPS_alpha' <<< "$ctx_default" \
  || { echo "FAIL: le corps de la fiche directe est absent" >&2; exit 1; }
echo "PASS: la fiche directe reste injectee"
grep -q 'contexte tronqué par budget' <<< "$ctx_default" \
  || { echo "FAIL: la coupure par budget n'est pas annoncee" >&2; exit 1; }
echo "PASS: la coupure par budget est annoncee"

# 2. Budget configure au-dessus du seuil : ramene sous le seuil en mode hook.
assert_under_cap "budget configure a 20000 : ramene sous le seuil" \
  "$(hook_json cap-B env AI_CONTEXT_FEATURE_DOC_MAX_CHARS=20000)"

# 3. Valeur invalide : meme borne que le defaut.
assert_under_cap "budget invalide : ramene sous le seuil" \
  "$(hook_json cap-C env AI_CONTEXT_FEATURE_DOC_MAX_CHARS=abc)"

# 4. Un budget plus petit que le seuil reste respecte tel quel.
small_json="$(hook_json cap-D env AI_CONTEXT_FEATURE_DOC_MAX_CHARS=1500)"
small_bytes="$(printf '%s' "$small_json" | jq -r '.hookSpecificOutput.additionalContext | utf8bytelength')"
[[ "$small_bytes" -lt 2500 ]] \
  || { echo "FAIL: budget de 1500 non respecte ($small_bytes octets)" >&2; exit 1; }
echo "PASS: un petit budget reste respecte ($small_bytes octets)"

# 5. Le mode CLI n'est pas soumis au seuil du hook : budget configure conserve.
cli_bytes="$(cd "$tmp" && env AI_CONTEXT_FEATURE_DOC_MAX_CHARS=20000 bash .ai/scripts/features-for-path.sh src/foo.ts --with-docs | wc -c | tr -d ' ')"
[[ "$cli_bytes" -gt "$harness_cap" ]] \
  || { echo "FAIL: le mode CLI a ete borne par le seuil du hook ($cli_bytes octets)" >&2; exit 1; }
echo "PASS: le mode CLI garde le budget configure ($cli_bytes octets)"

echo "✅ test-features-for-path-hook-output-cap PASS"
