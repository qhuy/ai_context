#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-probe.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/.ai/project" "$tmp/cockpit/bin" "$tmp/bin"
cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
printf '%s\n' "$*" >> "$(dirname "$0")/../call.log"
if [[ "${1:-}" == "contract-version" ]]; then
  printf '%s\n' "${FAKE_CONTRACT:-ai-debate-contract 1}"
  exit 0
fi
case "$* ${FAKE_MODE:-}" in
  *gpt-5.6-sol*)
    printf 'PROBE claude: structural unavailable - remediation: installer claude\n'
    printf 'PROBE codex: structural model - remediation: choisir un modèle autorisé - detail: not supported\n'
    exit 40 ;;
  *sonnet*)
    printf 'PROBE claude: ok 0.1s\n'
    printf 'PROBE codex: structural unavailable - remediation: installer codex\n'
    exit 40 ;;
  *codex-only*)
    printf 'PROBE claude: structural auth - remediation: reauthentifier claude\n'
    printf 'PROBE codex: ok 0.1s\n'
    exit 40 ;;
  *none*)
    printf 'PROBE claude: structural auth - remediation: reauthentifier claude\n'
    printf 'PROBE codex: structural auth - remediation: reauthentifier codex\n'
    exit 40 ;;
  *)
    printf 'PROBE claude: ok 0.1s\nPROBE codex: ok 0.1s\n' ;;
esac
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"

# Faux CLI directs : aucune sonde ne doit appeler un vrai fournisseur. Les
# modèles pilotent les réponses afin de couvrir sélection, refus et remède.
cat > "$tmp/bin/codex" <<'FAKE_CODEX'
#!/bin/bash
printf 'codex %s\n' "$*" >> "$AIC_TEST_DIRECT_LOG"
out="" model=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    -m) model="$2"; shift 2 ;;
    *) shift ;;
  esac
done
case "$model" in
  unsupported) printf 'model not supported\n' > "$out" ;;
  unauthorized) printf 'HTTP 401 unauthorized\n' > "$out"; exit 1 ;;
  *) printf 'OK\n' > "$out" ;;
esac
FAKE_CODEX
cat > "$tmp/bin/claude" <<'FAKE_CLAUDE'
#!/bin/bash
printf 'claude %s\n' "$*" >> "$AIC_TEST_DIRECT_LOG"
model=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --model) model="$2"; shift 2 ;;
    *) shift ;;
  esac
done
case "$model" in
  unauthorized) printf 'HTTP 401 unauthorized\n' >&2; exit 1 ;;
  *) printf 'OK\n' ;;
esac
FAKE_CLAUDE
chmod +x "$tmp/bin/codex" "$tmp/bin/claude"
export AIC_TEST_DIRECT_LOG="$tmp/direct-call.log"

# Compatibilité : sans table, les arguments historiques sont transmis et un
# seul agent qui répond suffit malgré le code 40 du cockpit.
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m test"\n  claude_args: ""\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" --author=claude)"
grep -qF 'AIC_DEV_PROBE: ok' <<<"$out"
grep -qF 'run 0000 --probe-only --allow-real-agents --codex-args -m test --claude-args ' "$tmp/cockpit/call.log"

out="$(cd "$tmp/project" && FAKE_MODE=codex-only bash "$source_root/.ai/scripts/aic-dev-probe.sh" --author=codex)"
grep -qF 'selected=codex:legacy:legacy' <<<"$out"
grep -qF 'crossed=no' <<<"$out"

# Une revue adverse doit disposer de triples qualifiés. Les arguments opaques
# peuvent être sondés par le cockpit, mais ne sont jamais substitués par les
# valeurs par défaut lors du repli (grille absente ou plafond invalide).
mkdir -p "$tmp/cockpit/.ai-debate/grids"
for broken_cockpit in missing-grid invalid-budget; do
  if [[ "$broken_cockpit" == missing-grid ]]; then
    rm -f "$tmp/cockpit/.ai-debate/grids/v3.md"
    budget=8
  else
    printf 'grille simulée\n' > "$tmp/cockpit/.ai-debate/grids/v3.md"
    budget=2
  fi
  printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m legacy-custom -c model_reasoning_effort=xhigh"\n  claude_args: "--model legacy-claude --effort high"\n  max_iterations: %s\n' "$tmp/cockpit" "$budget" > "$tmp/project/.ai/project/config.yml"
  out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=risky --author=codex)"
  grep -qF 'available=claude:legacy:legacy,codex:legacy:legacy' <<<"$out"
  : > "$tmp/cockpit/call.log"
  : > "$AIC_TEST_DIRECT_LOG"
  rc=0
  out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=risky --author=codex --for-adverse 2>/dev/null)" || rc=$?
  [[ "$rc" -eq 40 ]] || { echo "FAIL: garde du repli historique absent ou inefficace ($broken_cockpit, rc=$rc)" >&2; exit 1; }
  grep -qF 'configurer debate.review_risky' <<<"$out"
  [[ ! -s "$AIC_TEST_DIRECT_LOG" ]] || { echo 'FAIL: revue directe lancée sans modèle qualifié' >&2; exit 1; }
  ! grep -qF 'run 0000' "$tmp/cockpit/call.log" || { echo 'FAIL: arguments historiques resondés pour la revue directe' >&2; exit 1; }
  # Une table explicite permet la reprise avec le même modèle annoncé et sondé.
  printf '  review_risky:\n    - codex|approved-adverse|high\n' >> "$tmp/project/.ai/project/config.yml"
  out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=risky --author=codex --for-adverse)"
  grep -qF 'selected=codex:approved-adverse:high' <<<"$out"
  grep -qF -- '-m approved-adverse -c model_reasoning_effort=high' "$tmp/cockpit/call.log"
done
# Le garde s'applique aussi aux revues standard/trivial utilisant ces paramètres.
for adverse_level in standard trivial; do
  printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m legacy-custom"\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
  rc=0
  out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level="$adverse_level" --for-adverse 2>/dev/null)" || rc=$?
  [[ "$rc" -eq 40 ]]
  grep -qF "configurer debate.review_$adverse_level" <<<"$out"
done
# Restaurer la configuration pour le scénario historique suivant.
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m test"\n  claude_args: ""\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"

# Aucun agent : arrêt 40 et remédiations exactes du cockpit conservées.
rc=0
out="$(cd "$tmp/project" && FAKE_MODE=none bash "$source_root/.ai/scripts/aic-dev-probe.sh" 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]]
grep -qF 'AIC_DEV_PROBE: unavailable' <<<"$out"
grep -qF 'reauthentifier claude' <<<"$out"
grep -qF 'reauthentifier codex' <<<"$out"

# Table ordonnée : le premier modèle refusé ne bloque pas, le second est retenu
# et la raison « not supported » figure dans l'annonce.
printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n    - codex|gpt-5.6-sol|medium\n    - claude|sonnet|medium\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex)"
grep -qF 'PROBE_CANDIDATE codex gpt-5.6-sol medium: refused' <<<"$out"
grep -qF 'selected=claude:sonnet:medium' <<<"$out"
grep -qF 'codex gpt-5.6-sol refusé : structural model' <<<"$out"
grep -qF 'not supported' <<<"$out"

# Liste explicitement vide : aucun agent configuré, remédiation actionnable.
printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
rc=0
out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-probe.sh" 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]]
grep -qF 'configurer au moins un candidat debate.review_standard' <<<"$out"

# Un cockpit exécutable mais incompatible ne reçoit jamais la sonde : le
# candidat est appelé directement avec les mêmes garanties de lecture seule.
: > "$tmp/cockpit/call.log"
: > "$AIC_TEST_DIRECT_LOG"
printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n    - codex|direct-ok|medium\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && FAKE_CONTRACT='ai-debate-contract 2' PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex)"
grep -qF 'selected=codex:direct-ok:medium' <<<"$out" || { echo 'FAIL: cockpit incompatible sans repli direct' >&2; exit 1; }
grep -qF 'contract-version' "$tmp/cockpit/call.log" || { echo 'FAIL: contrat cockpit non lu' >&2; exit 1; }
! grep -qF 'run 0000' "$tmp/cockpit/call.log" || { echo 'FAIL: cockpit incompatible appelé' >&2; exit 1; }
grep -qF 'codex exec -m direct-ok -c model_reasoning_effort=medium -s read-only --skip-git-repo-check ' "$AIC_TEST_DIRECT_LOG" || { echo 'FAIL: CLI directe non appelée' >&2; exit 1; }

# Sans table, les arguments historiques restent opaques et exigent un cockpit
# compatible. Ils ne sont ni interprétés ni remplacés par les candidats par défaut.
: > "$tmp/cockpit/call.log"
: > "$AIC_TEST_DIRECT_LOG"
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m legacy-custom -c model_reasoning_effort=xhigh"\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
rc=0
out="$(cd "$tmp/project" && FAKE_CONTRACT='ai-debate-contract 2' PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]] || { echo "FAIL: historique opaque substitué (rc=$rc)" >&2; exit 1; }
grep -qF 'configurer debate.review_standard' <<<"$out" || { echo 'FAIL: remédiation vers la table standard absente' >&2; exit 1; }
[[ ! -s "$AIC_TEST_DIRECT_LOG" ]] || { echo 'FAIL: arguments historiques exécutés directement' >&2; exit 1; }
! grep -qF 'run 0000' "$tmp/cockpit/call.log" || { echo 'FAIL: cockpit incompatible appelé avec historique' >&2; exit 1; }

# Une forme historique non reconnue est refusée avec remédiation ; elle n'est
# ni évaluée ni remplacée silencieusement par un modèle par défaut.
: > "$AIC_TEST_DIRECT_LOG"
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "--profile equipe"\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
rc=0
out="$(cd "$tmp/project" && FAKE_CONTRACT='ai-debate-contract 2' PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]] || { echo "FAIL: arguments historiques ambigus acceptés (rc=$rc)" >&2; exit 1; }
grep -qF 'configurer debate.review_standard' <<<"$out" || { echo 'FAIL: remédiation historique absente' >&2; exit 1; }
[[ ! -s "$AIC_TEST_DIRECT_LOG" ]] || { echo 'FAIL: substitution silencieuse vers CLI directe' >&2; exit 1; }

# Sans cockpit, la sonde appelle directement le premier candidat avec les
# mêmes options de lecture seule que la revue adverse.
printf 'debate:\n  review_standard:\n    - codex|direct-ok|medium\n' > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex)"
grep -qF 'PROBE_CANDIDATE codex direct-ok medium: ok' <<<"$out"
grep -qF 'selected=codex:direct-ok:medium' <<<"$out"
grep -qF 'crossed=no' <<<"$out"
grep -qF 'codex exec -m direct-ok -c model_reasoning_effort=medium -s read-only --skip-git-repo-check ' "$AIC_TEST_DIRECT_LOG"

# Un modèle refusé par la CLI n'empêche pas d'essayer le candidat suivant.
: > "$AIC_TEST_DIRECT_LOG"
printf 'debate:\n  review_standard:\n    - codex|unsupported|medium\n    - claude|sonnet|medium\n' > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex)"
grep -qF 'PROBE_CANDIDATE codex unsupported medium: refused' <<<"$out"
grep -qF 'not supported' <<<"$out"
grep -qF 'PROBE_CANDIDATE claude sonnet medium: ok' <<<"$out"
grep -qF 'selected=claude:sonnet:medium' <<<"$out"
grep -qF 'claude --model sonnet --effort medium -p Réponds uniquement par OK.' "$AIC_TEST_DIRECT_LOG"

# Un chemin de cockpit configuré mais introuvable utilise le même repli direct.
printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n    - codex|direct-ok|medium\n' "$tmp/cockpit-absent" > "$tmp/project/.ai/project/config.yml"
out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard --author=codex)"
grep -qF 'selected=codex:direct-ok:medium' <<<"$out"

# Sans aucun candidat exploitable : même code 40 et remédiation détaillée.
printf 'debate:\n  review_standard:\n    - codex|unauthorized|medium\n    - claude|unauthorized|medium\n' > "$tmp/project/.ai/project/config.yml"
rc=0
out="$(cd "$tmp/project" && PATH="$tmp/bin:/usr/bin:/bin" bash "$source_root/.ai/scripts/aic-dev-probe.sh" --level=standard 2>/dev/null)" || rc=$?
[[ "$rc" -eq 40 ]]
grep -qF 'AIC_DEV_PROBE: unavailable level=standard remediation=' <<<"$out"
grep -qF '401' <<<"$out"
echo "PASS: aic-dev-probe"
