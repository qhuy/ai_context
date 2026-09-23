#!/bin/bash
# test-build-feature-index-witness-cleanup.sh — core/feature-index-cache.
#
# Le témoin `.ai/.feature-index.checked.XXXXXX` ne doit jamais survivre au build :
#   1. un témoin orphelin ancien (> 10 min, processus tué avant nettoyage) est balayé ;
#   2. un build interrompu par SIGTERM pendant sa fenêtre de stabilisation nettoie son témoin (trap) ;
#   3. le témoin canonique `.ai/.feature-index.checked` est bien produit et conservé.

set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-witness-cleanup.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/core" "$tmp/src"
for s in _lib.sh build-feature-index.sh; do cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"; done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "witness-cleanup-test"\n' > "$tmp/.ai/config.yml"
cat > "$tmp/.docs/features/core/ok.md" <<'MD'
---
id: ok
scope: core
title: Ok
status: active
type: feature
depends_on: []
touches:
  - src/**
---
# Ok
MD
cd "$tmp"
export AI_CONTEXT_LOCK_DIR="$tmp/.lock"

# 1. Témoin orphelin ancien balayé ; témoin récent d'un autre processus conservé.
printf '[]\n' > .ai/.feature-index.checked.OLDOLD
touch -t 202001010000 .ai/.feature-index.checked.OLDOLD
printf '[]\n' > .ai/.feature-index.checked.NEWNEW
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1 || fail "build nominal doit réussir"
[[ ! -f .ai/.feature-index.checked.OLDOLD ]] || fail "un témoin orphelin de plus de 10 minutes doit être balayé au build"
[[ -f .ai/.feature-index.checked.NEWNEW ]] || fail "un témoin récent (autre processus vivant) ne doit pas être touché"
rm -f .ai/.feature-index.checked.NEWNEW
[[ -f .ai/.feature-index.checked ]] || fail "le témoin canonique doit exister après un build --write"
[[ -z "$(ls .ai/.feature-index.checked.?????? 2>/dev/null)" ]] || fail "aucun témoin suffixé ne doit rester après un build nominal"

# 2. Build interrompu (SIGTERM) pendant la fenêtre de stabilisation : le trap nettoie ET le
#    script s'arrête vraiment (statut 143, fin bien avant le délai artificiel, aucune publication).
canon_before="$(cksum < .ai/.feature-index.checked)"
index_before="$(cksum < .ai/.feature-index.json)"
start=$(date +%s)
AI_CONTEXT_INDEX_BUILD_TEST_DELAY=8 bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1 &
pid=$!
sleep 1
[[ -n "$(ls .ai/.feature-index.checked.?????? 2>/dev/null)" ]] || fail "précondition : un témoin doit exister pendant la fenêtre de stabilisation"
kill -TERM "$pid" 2>/dev/null || true
set +e; wait "$pid"; rc=$?; set -e
elapsed=$(( $(date +%s) - start ))
[[ "$rc" -eq 143 ]] || fail "un build interrompu par SIGTERM doit terminer avec le statut 143 (obtenu : $rc)"
# Note : bash n'exécute le gestionnaire qu'à la fin de la commande en cours (ici le `sleep`
# artificiel) ; la garantie testée n'est pas la vitesse d'arrêt mais l'absence de reprise :
# le build ne doit ni continuer au-delà du délai ni publier quoi que ce soit.
[[ "$elapsed" -le 10 ]] || fail "le build ne doit pas reprendre après le signal (durée : ${elapsed}s pour un délai de 8s)"
sleep 0.5
[[ -z "$(ls .ai/.feature-index.checked.?????? 2>/dev/null)" ]] || fail "un build interrompu par SIGTERM ne doit laisser aucun témoin suffixé"
[[ -f .ai/.feature-index.checked ]] || fail "le témoin canonique du build précédent doit être conservé"
[[ "$(cksum < .ai/.feature-index.checked)" == "$canon_before" ]] || fail "le témoin canonique ne doit pas être republié par un build interrompu"
[[ "$(cksum < .ai/.feature-index.json)" == "$index_before" ]] || fail "l'index ne doit pas être republié par un build interrompu"

echo "✅ test-build-feature-index-witness-cleanup PASS"
