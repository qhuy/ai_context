#!/bin/bash
# test-stop-turn-doc-gate.sh — gate Stop de fin de tour (workflow/stop-turn-doc-gate).
#
# Couvre :
#   - freshness --worktree : code couvert modifie sans fiche/worklog => fail strict
#   - stop-doc-gate.sh : block JSON quand fraicheur non satisfaite
#   - stop-doc-gate.sh : passe (exit 0) quand le worklog de la feature est aussi modifie
#   - anti-boucle stop_hook_active=true => exit 0
#   - echappatoire AIC_DOC_GATE=off => exit 0
#   - orphelin (chemin substantiel sans feature) => warn non bloquant, exit 0
#   - read-only : aucun .ai/.feature-index.json cree

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-stop-doc-gate.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/core" "$tmp/src"
for s in _lib.sh build-feature-index.sh check-feature-freshness.sh stop-doc-gate.sh \
         stop-sequence.sh auto-worklog-flush.sh auto-progress.sh context-relevance-log.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"

cat > "$tmp/.ai/config.yml" <<'YAML'
docs_root: ".docs"
project_id: "stop-doc-gate-test"
coverage:
  roots:
    - src
  extensions:
    - ts
YAML

cat > "$tmp/.docs/features/core/sample.md" <<'MD'
---
id: sample
scope: core
title: Sample
status: active
depends_on: []
touches:
  - src/**
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-06-01"
---
# Sample
MD

cat > "$tmp/.docs/features/core/sample.worklog.md" <<'MD'
# Worklog — core/sample

## 2026-06-01 — création
- seed
MD

printf 'export const x = 1;\n' > "$tmp/src/app.ts"

cd "$tmp"
git init -q
git config user.email "test@example.com"
git config user.name "test"
git config core.hooksPath /dev/null
git add . >/dev/null
git commit -qm "chore: seed"

# ── Cas 0 : working tree propre => pas de block ──
out="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" && fail "tree propre ne devrait pas bloquer"

# ── Cas 1 : code couvert modifie SANS doc => freshness --worktree --strict fail ──
printf 'export const x = 2;\n' > src/app.ts
set +e
fresh="$(bash .ai/scripts/check-feature-freshness.sh --worktree --strict 2>&1)"; frc=$?
set -e
[[ "$frc" -ne 0 ]] || fail "freshness --worktree --strict aurait du echouer (code couvert sans doc)"
grep -q "core/sample" <<<"$fresh" || fail "freshness --worktree devrait nommer core/sample"

# ── Cas 2 : gate bloque (decision:block) + reason mentionne la feature ──
out="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" || fail "gate aurait du bloquer (code couvert sans doc)"
grep -q "core/sample" <<<"$out" || fail "reason du gate devrait nommer core/sample"
[[ ! -e .ai/.feature-index.json ]] || fail "gate (block) a cree l'index (read-only viole)"

# ── Cas 3 : anti-boucle stop_hook_active=true => pas de block ──
out="$(printf '{"stop_hook_active":true}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" && fail "stop_hook_active=true ne devrait jamais bloquer"

# ── Cas 4 : echappatoire AIC_DOC_GATE=off => pas de block ──
out="$(printf '{"stop_hook_active":false}' | AIC_DOC_GATE=off bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" && fail "AIC_DOC_GATE=off ne devrait jamais bloquer"

# ── Cas 5 : worklog de la feature aussi modifie => gate passe ──
printf '\n## 2026-06-26 — maj\n- doc a jour\n' >> .docs/features/core/sample.worklog.md
out="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" && fail "gate ne devrait plus bloquer une fois le worklog modifie"
[[ ! -e .ai/.feature-index.json ]] || fail "gate (pass) a cree l'index (read-only viole)"

# ── Cas 6 : orphelin substantiel (couvert par AUCUNE feature) => warn, pas de block ──
# On commit l'etat a jour, puis on ajoute une racine coverage 'pkg' et un fichier
# pkg/lib.ts que le touches: src/** de sample ne couvre pas.
git add -A >/dev/null && git commit -qm "chore: doc a jour" >/dev/null
cat > .ai/config.yml <<'YAML'
docs_root: ".docs"
project_id: "stop-doc-gate-test"
coverage:
  roots:
    - src
    - pkg
  extensions:
    - ts
YAML
mkdir -p pkg
printf 'export const z = 1;\n' > pkg/lib.ts
out="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
err="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-doc-gate.sh 2>&1 1>/dev/null)"
grep -q '"decision":"block"' <<<"$out" && fail "orphelin seul ne devrait PAS bloquer (warn only)"
grep -q "pkg/lib.ts" <<<"$err" || fail "orphelin devrait etre signale en warn (stderr)"
[[ ! -e .ai/.feature-index.json ]] || fail "gate (orphan) a cree l'index (read-only viole)"

# ── Cas 7 : sequencer (stop-sequence.sh) — block saute l'archivage, pass l'execute ──
git add -A >/dev/null && git commit -qm "chore: clean avant sequencer" >/dev/null
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
printf 'export const x = 9;\n' > src/app.ts
printf '{"feature":"core/sample","file":"src/app.ts","ts":"2026-06-26T00:00:00Z"}\n' > .ai/.session-edits.log

# 7a : block => archivage saute (worklog non auto-appende, log de session preserve)
out="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-sequence.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" || fail "sequencer aurait du bloquer (code couvert sans doc)"
grep -q 'auto' .docs/features/core/sample.worklog.md && fail "archivage n'aurait PAS du tourner sur un block"
[[ -f .ai/.session-edits.log ]] || fail "le log de session aurait du etre preserve sur un block"

# 7b : doc touchee => pass => archivage execute (worklog auto-appende)
printf '\n## 2026-06-26 — maj manuelle\n- doc a jour\n' >> .docs/features/core/sample.worklog.md
out="$(printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-sequence.sh 2>/dev/null)"
grep -q '"decision":"block"' <<<"$out" && fail "sequencer ne devrait plus bloquer une fois la doc touchee"
grep -q 'auto' .docs/features/core/sample.worklog.md || fail "l'archivage aurait du tourner sur un pass (worklog auto-appende)"

# ── Cas 8 : tests rapides déclarés (quality.fast_test_cmd) ──
git add -A >/dev/null && git commit -qm "chore: avant tests rapides" >/dev/null
runs="$tmp.runs"; : > "$runs"
trap 'rm -rf "$tmp" "$runs" "$runs.ok" "$runs.pid"' EXIT
cat > quick.sh <<SH
echo run >> "$runs"
grep -q 'casse' src/app.ts && { echo "ECHEC_ATTENDU"; exit 1; }
grep -q 'lent' src/app.ts && sleep 200
grep -q 'enfant' src/app.ts && { sleep 4321 & echo "\$!" > "$runs.pid"; }
grep -q 'rapport' src/app.ts && { cat /proc/sys/kernel/random/uuid > rapport.txt 2>/dev/null || date > rapport.txt; exit 1; }
grep -q 'dehors' src/app.ts && { [ -f "$runs.ok" ] || exit 1; }
exit 0
SH
cat >> .ai/config.yml <<'YAML'
quality:
  fast_test_cmd: "bash quick.sh"
  fast_test_timeout: 2
YAML
git add -A >/dev/null && git commit -qm "chore: tests rapides" >/dev/null
stop() { printf '{"stop_hook_active":%s}' "${1:-false}" | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null; }
count() { wc -l < "$runs" | tr -d ' '; }
edit() { printf '%s\n' "$1" > src/app.ts; printf -- '- %s\n' "$1" >> .docs/features/core/sample.worklog.md; }

out="$(stop)"
[[ -z "$out" && "$(count)" == 0 ]] || fail "sans changement, les tests rapides ne doivent pas tourner"
printf -- '- doc seule\n' >> .docs/features/core/sample.worklog.md
out="$(stop)"
[[ "$(count)" == 0 ]] || fail "un changement de documentation seul ne doit pas lancer les tests rapides"

edit 'vert'
out="$(stop)"
[[ -z "$out" && "$(count)" == 1 ]] || fail "tests verts : une exécution, sans sortie"
printf -- '- doc encore\n' >> .docs/features/core/sample.worklog.md
out="$(stop)"
[[ -z "$out" && "$(count)" == 1 ]] || fail "contenu déjà vert : le verdict doit être réutilisé"

edit 'casse'
out="$(stop)"
jq -e '.decision == "block" and (.reason | contains("ECHEC_ATTENDU"))' <<<"$out" >/dev/null \
  || fail "tests rouges : blocage avec la fin du journal attendu"
out="$(stop)"
jq -e '.decision == null and (.systemMessage | contains("toujours rouges"))' <<<"$out" >/dev/null \
  || fail "même rouge : affiché, sans second blocage"
[[ "$(count)" == 3 ]] || fail "même rouge : la commande doit être rejouée"
edit 'casse encore'
out="$(stop true)"
jq -e '.decision == null and (.systemMessage | contains("rouges après correction"))' <<<"$out" >/dev/null \
  || fail "relance après blocage : rouge affiché, jamais bloquant"
edit 'casse a la main'
out="$(printf '{}' | AIC_TEST_GATE=off bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)"
[[ -z "$out" ]] || fail "AIC_TEST_GATE=off doit couper les tests rapides"
out="$(printf '{}' | bash .ai/scripts/stop-sequence.sh 2>/dev/null)"
grep -q 'ECHEC_ATTENDU' <<<"$out" || fail "le séquenceur doit relayer le blocage des tests"

edit 'lent'
SECONDS=0
out="$(stop)"
jq -e '.decision == null and (.systemMessage | contains("sans verdict"))' <<<"$out" >/dev/null \
  || fail "tests trop longs : signalés, non bloquants"
[[ "$SECONDS" -lt 100 ]] || fail "tests trop longs : la commande devait être arrêtée (${SECONDS} s)"

# Un rouge réparé hors du dépôt n'est plus annoncé rouge.
edit 'dehors'
out="$(stop)"
grep -q '"decision":"block"' <<<"$out" || fail "rouge attendu avant la réparation hors du dépôt"
: > "$runs.ok"
out="$(stop true)"
[[ -z "$out" ]] || fail "rouge réparé hors du dépôt : aucun message attendu ($out)"

# Un test qui écrit un fichier suivi par Git ne bloque qu'une fois.
edit 'rapport'
out="$(stop)"
grep -q '"decision":"block"' <<<"$out" || fail "rouge attendu pour le test qui écrit un rapport"
out="$(stop)"
jq -e '.decision == null and (.systemMessage | contains("toujours rouges"))' <<<"$out" >/dev/null \
  || fail "rapport réécrit par le test : second blocage"
rm -f rapport.txt

# Aucun processus de test ne survit, ni à une fin normale ni à une interruption.
alive() {
  local pid; pid="$(cat "$runs.pid" 2>/dev/null)" && [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null || return 1
  # Tué mais pas encore relevé par son parent (état Z) : arrêté. Le `ps` de Windows n'a pas -o.
  on_windows || case "$(ps -o stat= -p "$pid" 2>/dev/null)" in Z*|"") return 1 ;; esac
}
edit 'enfant'
out="$(stop)"
sleep 0.3
[[ -z "$out" && -s "$runs.pid" ]] && ! alive || fail "processus laissé par les tests après une fin normale"
edit 'interrompu'
rm -f "$runs.pid"
AI_CONTEXT_FAST_TEST_CMD="echo \$\$ > '$runs.pid'; exec sleep 4322" bash .ai/scripts/stop-doc-gate.sh </dev/null >/dev/null 2>&1 & gate=$!
for _ in {1..200}; do ! alive || break; sleep 0.3; done
alive || fail "le test interrompu n'a pas démarré"
kill -TERM "$gate"; wait "$gate" 2>/dev/null || true
sleep 0.3
! alive || fail "processus laissé par les tests après une interruption"

# Un changement déjà commité reste testé tant que la branche par défaut ne l'a pas.
git update-ref refs/remotes/origin/main HEAD
edit 'casse commitee'
git add -A >/dev/null && git commit -qm "chore: casse" >/dev/null
out="$(stop)"
grep -q '"decision":"block"' <<<"$out" || fail "un rouge commité sur la branche doit bloquer"
[[ -z "$(git status --porcelain)" ]] || fail "le verdict mémorisé ne doit pas apparaître dans le dépôt"

echo "✅ test-stop-turn-doc-gate PASS"
