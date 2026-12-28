#!/bin/bash
# test-hook-index-bounded-refresh.sh — les hooks à délai court ne reconstruisent
# jamais l'index de fiches de façon synchrone.
#
# Cause réelle (mesurée sur un mesh de ~300 fiches) : une fiche modifiée rend
# l'index périmé ; le hook reconstruisait en ~6 s, était tué à 3 s avant la
# publication, et chaque hook suivant recommençait. Ici la lenteur est simulée
# par AI_CONTEXT_INDEX_BUILD_TEST_DELAY (pause du build).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-hook-bounded.XXXXXX")"
# Marqueur de reconstruction du dépôt de test uniquement (clé = cksum du chemin,
# comme feature_index_refresh_bounded) : ne jamais toucher à ceux d'autres dépôts.
test_marker() {
  local root key
  root="$(cd "$tmp" && pwd)"
  key=$(printf '%s' "$root" | cksum | cut -d' ' -f1)
  printf '%s/.ai-context-%s-index-building-%s' "${TMPDIR:-/tmp}" "$(id -u)" "$key"
}
trap 'rmdir "$(test_marker)" 2>/dev/null || true; rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }
now() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }
elapsed_lt() { awk -v a="$1" -v b="$2" -v max="$3" 'BEGIN { exit !((b - a) < max) }'; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/core"
for script in _lib.sh _vcs.sh build-feature-index.sh features-for-path.sh \
  check-feature-freshness.sh pre-turn-reminder.sh stop-doc-gate.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/reminder.md" "$tmp/.ai/reminder.md"
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "bounded-test"\n' > "$tmp/.ai/config.yml"
git -C "$tmp" init -q

cat > "$tmp/.docs/features/core/alpha.md" <<'MD'
---
id: alpha
scope: core
title: Alpha
status: active
type: feature
depends_on: []
touches:
  - src/alpha.sh
---
MD

cd "$tmp"
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1 || fail "build initial"
input='{"session_id":"t","tool_name":"Edit","tool_input":{"file_path":"src/alpha.sh"}}'

# 1. Index frais : réponse immédiate, sans build.
t0="$(now)"
out="$(printf '%s' "$input" | bash .ai/scripts/features-for-path.sh)" || fail "features-for-path (index frais)"
printf '%s' "$out" | grep 'alpha' >/dev/null || fail "index frais : feature alpha attendue"
# Limite du hook : 2,9 s. Sous Windows, lancer un programme coûte bien plus et varie d'un appel à
# l'autre : la limite y prouve seulement que le hook n'attend pas le build, ralenti d'autant.
limit=2.9 limit_check=4.5 delay=6
if on_windows; then limit=15 limit_check=15 delay=20; fi

# 2. Index périmé + build lent (3 s) : le hook rend la main vite avec l'ancien index.
sleep 1; touch .docs/features/core/alpha.md
t0="$(now)"
out="$(printf '%s' "$input" | AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS=3 \
  bash .ai/scripts/features-for-path.sh)" || fail "features-for-path (index périmé) doit réussir"
t1="$(now)"
elapsed_lt "$t0" "$t1" "$limit" || fail "le hook a attendu le build lent (> $limit s)"
printf '%s' "$out" | grep 'alpha' >/dev/null || fail "index périmé : l'ancien index doit répondre"

# 2 bis. Valeurs invalides ou démesurées de AI_CONTEXT_INDEX_WAIT_DS : le hook réussit sous 3 s.
for bad in foo -4 1.5 9999; do
  sleep 1; touch .docs/features/core/alpha.md
  t0="$(now)"
  printf '%s' "$input" | AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS="$bad" \
    bash .ai/scripts/features-for-path.sh >/dev/null || fail "WAIT_DS='$bad' : le hook doit réussir"
  t1="$(now)"
  elapsed_lt "$t0" "$t1" "$limit" || fail "WAIT_DS='$bad' : hook > $limit s"
  for _ in $(seq 1 200); do
    [[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] && break
    sleep 0.2
  done
done

# 3. Le build détaché va au bout seul, hook déjà terminé.
for _ in $(seq 1 200); do
  [[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] && break
  sleep 0.2
done
[[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] \
  || fail "le build détaché n'a pas publié le témoin"

# 4. Le build détaché survit à l'arrêt brutal du groupe de processus du hook.
if on_windows; then
  echo "  cas sauté : Windows n'a pas de groupe de processus à tuer"
else
sleep 1; touch .docs/features/core/alpha.md
python3 - "$tmp" "$input" <<'PY'
import os, signal, subprocess, sys, time
tmp, payload = sys.argv[1], sys.argv[2]
env = dict(os.environ, AI_CONTEXT_INDEX_BUILD_TEST_DELAY="2")
p = subprocess.Popen(["bash", ".ai/scripts/features-for-path.sh"], cwd=tmp, env=env,
                     stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)
p.stdin.write(payload.encode()); p.stdin.close()
time.sleep(0.5)
os.killpg(p.pid, signal.SIGKILL)
PY
for _ in $(seq 1 200); do
  [[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] && break
  sleep 0.2
done
[[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] \
  || fail "hook tué : la reconstruction détachée n'a pas abouti"
fi

# 5. Le contrôle de fraîcheur réutilise l'index frais au lieu de le reconstruire.
t0="$(now)"
AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" bash .ai/scripts/check-feature-freshness.sh --worktree >/dev/null 2>&1 || true
t1="$(now)"
elapsed_lt "$t0" "$t1" "$limit_check" || fail "check-feature-freshness a reconstruit l'index malgré un cache frais"

# 6. Aucun temporaire orphelin laissé dans .ai/.
orphans="$(find .ai -maxdepth 1 -name '.feature-index.*.??????' | wc -l | tr -d ' ')"
[[ "$orphans" == "0" ]] || fail "temporaires orphelins dans .ai/ ($orphans)"

# 7. Contrôles « lecture seule » : ni témoin réécrit, ni temporaire, même quand
#    un fichier non canonique (worklog) avance le mtime du dossier des fiches.
sleep 1; touch .docs/features/core/alpha.worklog.md
before_sum="$(cksum < .ai/.feature-index.checked)"; before_ts="$(stat -c %Y .ai/.feature-index.checked 2>/dev/null || stat -f %m .ai/.feature-index.checked)"
bash .ai/scripts/check-feature-freshness.sh --worktree >/dev/null 2>&1
echo '{}' | bash .ai/scripts/stop-doc-gate.sh >/dev/null 2>&1
after_sum="$(cksum < .ai/.feature-index.checked)"; after_ts="$(stat -c %Y .ai/.feature-index.checked 2>/dev/null || stat -f %m .ai/.feature-index.checked)"
[[ "$before_sum" == "$after_sum" && "$before_ts" == "$after_ts" ]] \
  || fail "un contrôle lecture seule a réécrit .feature-index.checked"
[[ "$(find .ai -maxdepth 1 -name '.feature-index.checked.??????' | wc -l | tr -d ' ')" == "0" ]] \
  || fail "un contrôle lecture seule a laissé un temporaire"

# 8. Mode ligne de commande : reconstruction synchrone, jamais d'ancienne correspondance.
sleep 1
cat > .docs/features/core/gamma.md <<'MD'
---
id: gamma
scope: core
title: Gamma
status: active
type: feature
depends_on: []
touches:
  - src/gamma.sh
---
MD
bash .ai/scripts/features-for-path.sh src/gamma.sh 2>&1 | grep 'core/gamma' >/dev/null \
  || fail "CLI : la nouvelle fiche doit être vue immédiatement"

# 9. Échec de cksum : aucun index ni témoin publié.
mkdir -p "$tmp/fakebin"
printf '#!/bin/bash\nexit 1\n' > "$tmp/fakebin/cksum"; chmod +x "$tmp/fakebin/cksum"
sleep 1; touch .docs/features/core/gamma.md
idx_before="$(cksum < .ai/.feature-index.json)"; chk_before="$(cksum < .ai/.feature-index.checked)"
if PATH="$tmp/fakebin:$PATH" bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1; then
  fail "build avec cksum en échec doit sortir non nul"
fi
[[ "$idx_before" == "$(cksum < .ai/.feature-index.json)" && "$chk_before" == "$(cksum < .ai/.feature-index.checked)" ]] \
  || fail "build avec cksum en échec a publié un index ou un témoin"

# 10. Le nettoyage du test ne touche pas au marqueur d'un autre dépôt.
foreign="${TMPDIR:-/tmp}/.ai-context-$(id -u)-index-building-foreign$$"
mkdir -p "$foreign"
rmdir "$(test_marker)" 2>/dev/null || true
[[ -d "$foreign" ]] || fail "marqueur étranger supprimé"
rmdir "$foreign"

# 11. pre-turn-reminder : index frais, périmé (build lent) et absent.
# Dédup coupée : ce cas compare trois injections complètes de la même session.
pt() { printf '{"session_id":"t","prompt":"x"}' | AI_CONTEXT_REMINDER_SESSION_DEDUP=0 "$@" bash .ai/scripts/pre-turn-reminder.sh --format=json; }
pt env | grep 'core' >/dev/null || fail "pre-turn (frais) : inventaire attendu"
sleep 1; touch .docs/features/core/alpha.md
t0="$(now)"
out="$(pt env AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS=3)" || fail "pre-turn (périmé) doit réussir"
t1="$(now)"
elapsed_lt "$t0" "$t1" "$limit_check" || fail "pre-turn a attendu le build lent"
printf '%s' "$out" | grep 'alpha' >/dev/null || fail "pre-turn (périmé) : ancien index attendu"
for _ in $(seq 1 200); do
  [[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] && break
  sleep 0.2
done
# index absent + build lent : le hook rend la main à temps avec un état explicite,
# et le build détaché publie seul, même si le groupe du hook est tué.
wait_published() {
  for _ in $(seq 1 200); do
    [[ -s .ai/.feature-index.json && -s .ai/.feature-index.checked ]] \
      && [[ -z "$(find .docs/features -mindepth 2 -maxdepth 2 -name '*.md' -newer .ai/.feature-index.checked)" ]] && return 0
    sleep 0.2
  done
  return 1
}
rm -f .ai/.feature-index.json .ai/.feature-index.checked
t0="$(now)"
out="$(pt env AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS=3)" || fail "pre-turn (absent) doit réussir"
t1="$(now)"
elapsed_lt "$t0" "$t1" "$limit_check" || fail "pre-turn (absent) a attendu le build lent"
printf '%s' "$out" | grep 'en cours de construction' >/dev/null || fail "pre-turn (absent) : état explicite attendu"
wait_published || fail "pre-turn (absent) : le build détaché n'a pas publié"

rm -f .ai/.feature-index.json .ai/.feature-index.checked
t0="$(now)"
out="$(printf '%s' "$input" | AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS=3 bash .ai/scripts/features-for-path.sh)" \
  || fail "features-for-path hook (absent) doit réussir"
t1="$(now)"
elapsed_lt "$t0" "$t1" "$limit" || fail "features-for-path hook (absent) a attendu le build lent"
printf '%s' "$out" | grep 'en cours de construction' >/dev/null || fail "features-for-path hook (absent) : état explicite attendu"
wait_published || fail "features-for-path hook (absent) : le build détaché n'a pas publié"
printf '%s' "$input" | bash .ai/scripts/features-for-path.sh | grep 'alpha' >/dev/null \
  || fail "après publication : alpha attendu"

# 12. Cache corrompu (non vide, JSON invalide) : jamais jugé frais ; le contrôle strict
#     reconstruit et voit la couverture au lieu de la laisser disparaître.
printf 'pas du json' > .ai/.feature-index.json
mkdir -p src; echo x > src/alpha.sh; git add src/alpha.sh
out="$(bash .ai/scripts/check-feature-freshness.sh --staged --strict 2>&1 || true)"
printf '%s' "$out" | grep 'core/alpha' >/dev/null || fail "cache corrompu : la couverture de alpha doit rester visible"

# 13. Cache JSON valide mais hors schéma (touches non tableau) : jamais servi ;
#     les deux hooks rendent l'état explicite, puis le build détaché republie.
bad_schema='{"schema_version":"1","features":[{"id":"alpha","scope":"core","path":"x.md","touches":"oops"}]}'
printf '%s' "$bad_schema" > .ai/.feature-index.json
t0="$(now)"
out="$(printf '%s' "$input" | AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS=3 bash .ai/scripts/features-for-path.sh)" \
  || fail "hook features-for-path (hors schéma) doit réussir"
t1="$(now)"
elapsed_lt "$t0" "$t1" "$limit" || fail "features-for-path (hors schéma) trop lent"
printf '%s' "$out" | grep 'en cours de construction' >/dev/null || fail "features-for-path (hors schéma) : état explicite attendu"
wait_published || fail "hors schéma : le build détaché n'a pas publié"
printf '%s' "$bad_schema" > .ai/.feature-index.json
out="$(pt env AI_CONTEXT_INDEX_BUILD_TEST_DELAY="$delay" AI_CONTEXT_INDEX_WAIT_DS=3)" || fail "pre-turn (hors schéma) doit réussir"
printf '%s' "$out" | grep 'en cours de construction' >/dev/null || fail "pre-turn (hors schéma) : état explicite attendu"
wait_published || fail "pre-turn hors schéma : le build détaché n'a pas publié"

echo "✓ hooks : reconstruction d'index bornée, détachée et réutilisée"
