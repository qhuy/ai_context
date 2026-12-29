#!/bin/bash
# test-debate-config.sh — configuration d'aic-dev (workflow/aic-dev-skill) :
#   - project_config_scalar : précédence variable > .ai/project/config.yml > .ai/config.yml,
#     variable vide = clé désactivée, valeurs entre guillemets ;
#   - absent / explicitement vide : project_config_has, affichage de `aic.sh dev` ;
#   - motif de secrets du diff (extrait de .ai/workflows/dev-annexe.md) ;
#   - debate_max_turns : défaut 10, valeur invalide repliée ;
#   - debate_max_iterations : plafond par discussion, défaut 8, minimum 5, valeur
#     illisible = erreur (jamais le défaut), affichée par `aic.sh dev` qui fait
#     proposer la session ;
#   - tables de candidats par niveau et conversion modèle/effort en arguments ;
#   - nudge du reminder : une ligne même sans cockpit, robuste
#     sans VCS ni stdin ;
#   - route `aic.sh dev` : lecture seule, code 0, ne lance que `contract-version`.
# L'absence de chemin personnel dans le template est garantie pour tout le dépôt
# par .ai/scripts/check-text-hygiene.sh (quality/ci-guard).

set -euo pipefail
# Isolation : une variable du cockpit définie sur le poste primerait sur la configuration des cas de test.
unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-debate-config.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failures="$tmp/failures"
: > "$failures"
fail_mark() { echo x >> "$failures"; }
check() {
  local label="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu : $expected"
    echo "      obtenu  : $actual"
    fail_mark
  fi
}
contains() {
  local label="$1" needle="$2" haystack="$3"
  if printf '%s' "$haystack" | grep -F -- "$needle" >/dev/null; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label (absent : $needle)"
    fail_mark
  fi
}
lacks() {
  local label="$1" needle="$2" haystack="$3"
  if printf '%s' "$haystack" | grep -F -- "$needle" >/dev/null; then
    echo "  ✗ $label (présent : $needle)"
    fail_mark
  else
    echo "  ✓ $label"
  fi
}

# ─── 1. project_config_scalar et debate_max_turns ───
echo "[1/4] lecture de la configuration"
fx="$tmp/cfg"
mkdir -p "$fx/.ai/project"
cat > "$fx/.ai/config.yml" <<'YAML'
docs_root: ".docs"
debate:
  cockpit_path: "/base/cockpit"
  codex_args: "-m base-model"
  max_turns: 4
YAML
cat > "$fx/.ai/project/config.yml" <<'YAML'
debate:
  cockpit_path: "/projet/cockpit"
  claude_args: "--model sonnet # pas un commentaire"
  max_turns: 7
delivery:
  pr_create_cmd: 'gh pr create --title "$AIC_PR_TITLE"'
YAML
(
  cd "$fx"
  # shellcheck source=/dev/null
  . "$source_root/.ai/scripts/_lib.sh"
  unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS 2>/dev/null || true

  check "le projet prime sur la config de base" "/projet/cockpit" \
    "$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT .)"
  check "repli sur .ai/config.yml quand le projet ne dit rien" "-m base-model" \
    "$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS .)"
  check "guillemets : # interne préservé" "--model sonnet # pas un commentaire" \
    "$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS .)"
  check "commande de PR entre guillemets simples" 'gh pr create --title "$AIC_PR_TITLE"' \
    "$(project_config_scalar delivery pr_create_cmd "" .)"
  check "clé absente : vide" "" "$(project_config_scalar delivery absent "" .)"
  check "budget de tours lu (projet)" "7" "$(debate_max_turns .)"

  export AI_CONTEXT_DEBATE_COCKPIT="/env/cockpit"
  check "la variable prime sur les deux fichiers" "/env/cockpit" \
    "$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT .)"
  export AI_CONTEXT_DEBATE_COCKPIT=""
  check "variable définie mais vide : clé désactivée" "" \
    "$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT .)"
  unset AI_CONTEXT_DEBATE_COCKPIT

  # Absent ≠ explicitement vide.
  project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS . \
    && echo "  ✓ clé déclarée : définie" || { echo "  ✗ clé déclarée vue absente"; fail_mark; }
  project_config_has debate absent_key AI_CONTEXT_DEBATE_ABSENT . \
    && { echo "  ✗ clé absente vue définie"; fail_mark; } || echo "  ✓ clé absente : non définie"
  export AI_CONTEXT_DEBATE_CODEX_ARGS=""
  project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS . \
    && echo "  ✓ variable définie mais vide : définie" || { echo "  ✗ variable vide vue absente"; fail_mark; }
  unset AI_CONTEXT_DEBATE_CODEX_ARGS
  mkdir -p "$fx/empty/.ai/project"
  cp "$fx/.ai/config.yml" "$fx/empty/.ai/config.yml"
  printf 'debate:\n  codex_args: ""\n' > "$fx/empty/.ai/project/config.yml"
  project_config_has debate codex_args "" "$fx/empty" \
    && echo "  ✓ clé vide dans le projet : définie" || { echo "  ✗ clé vide du projet vue absente"; fail_mark; }
  check "clé vide du projet : pas de repli sur la valeur de base" "" \
    "$(project_config_scalar debate codex_args "" "$fx/empty")"
  check "la valeur de base reste lue quand le projet ne déclare pas la clé" "-m base-model" \
    "$(project_config_scalar debate codex_args "" "$fx")"

  cd "$tmp"
  check "racine passée en argument, indépendante du répertoire courant" "/projet/cockpit" \
    "$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT "$fx")"
) || fail_mark

for case_value in "|10" "abc|10" "0|10" "-3|10" "12|12"; do
  value="${case_value%%|*}"
  expected="${case_value##*|}"
  d="$tmp/turns"
  rm -rf "$d"; mkdir -p "$d/.ai"
  [[ -z "$value" ]] || printf 'debate:\n  max_turns: %s\n' "$value" > "$d/.ai/config.yml"
  actual="$(. "$source_root/.ai/scripts/_lib.sh"; debate_max_turns "$d")"
  check "max_turns '${value:-absent}' => $expected" "$expected" "$actual"
done

for case_value in "|900" "abc|900" "0|900" "-3|900" "1200|1200"; do
  value="${case_value%%|*}"
  expected="${case_value##*|}"
  d="$tmp/timeout"
  rm -rf "$d"; mkdir -p "$d/.ai"
  [[ -z "$value" ]] || printf 'debate:\n  timeout_seconds: %s\n' "$value" > "$d/.ai/config.yml"
  actual="$(. "$source_root/.ai/scripts/_lib.sh"; debate_timeout_seconds "$d")"
  check "timeout_seconds '${value:-absent}' => $expected" "$expected" "$actual"
done
check "AI_CONTEXT_DEBATE_TIMEOUT l'emporte sur le fichier" "300" \
  "$(AI_CONTEXT_DEBATE_TIMEOUT=300 bash -c '. "$1/.ai/scripts/_lib.sh"; debate_timeout_seconds "$2"' _ "$source_root" "$tmp/timeout")"
for case_value in "|3" "abc|3" "0|3" "2|2"; do
  value="${case_value%%|*}"
  expected="${case_value##*|}"
  d="$tmp/grid"
  rm -rf "$d"; mkdir -p "$d/.ai"
  [[ -z "$value" ]] || printf 'debate:\n  grid_version: %s\n' "$value" > "$d/.ai/config.yml"
  actual="$(. "$source_root/.ai/scripts/_lib.sh"; debate_grid_version "$d")"
  check "grid_version '${value:-absent}' => $expected" "$expected" "$actual"
done
check "AI_CONTEXT_DEBATE_GRID_VERSION l'emporte sur le fichier" "5" \
  "$(AI_CONTEXT_DEBATE_GRID_VERSION=5 bash -c '. "$1/.ai/scripts/_lib.sh"; debate_grid_version "$2"' _ "$source_root" "$tmp/grid")"

# debate_max_iterations : `new --max-iterations` ; illisible => code non nul, rien sur stdout.
for case_value in "absent|8|0" "5|5|0" "8|8|0" "12|12|0" "4|err|1" "0|err|1" "abc|err|1" "-3|err|1" "08|err|1" "vide|err|1"; do
  IFS='|' read -r value expected want_rc <<< "$case_value"
  d="$tmp/iterations"
  rm -rf "$d"; mkdir -p "$d/.ai"
  case "$value" in
    absent) ;;
    vide) printf 'debate:\n  max_iterations: ""\n' > "$d/.ai/config.yml" ;;
    *) printf 'debate:\n  max_iterations: %s\n' "$value" > "$d/.ai/config.yml" ;;
  esac
  rc=0
  actual="$(. "$source_root/.ai/scripts/_lib.sh"; debate_max_iterations "$d" 2>"$tmp/iter.err")" || rc=$?
  if [[ "$want_rc" -eq 0 ]]; then
    check "max_iterations '$value' => $expected" "$expected|0" "$actual|$rc"
  else
    check "max_iterations '$value' => erreur, jamais le défaut" "|nonzero" "$actual|$([[ "$rc" -ne 0 ]] && echo nonzero || echo zero)"
    contains "max_iterations '$value' : raison sur stderr" "debate.max_iterations" "$(cat "$tmp/iter.err")"
  fi
done
mkdir -p "$tmp/iterations-proj/.ai/project"
printf 'debate:\n  max_iterations: 6\n' > "$tmp/iterations-proj/.ai/config.yml"
printf 'debate:\n  max_iterations: 10\n' > "$tmp/iterations-proj/.ai/project/config.yml"
check "max_iterations : le projet prime sur la config de base" "10" \
  "$(. "$source_root/.ai/scripts/_lib.sh"; debate_max_iterations "$tmp/iterations-proj")"

check "candidats standard par défaut, tous fournisseurs ordonnés" \
  $'codex|gpt-6-astra|medium\nclaude|sonnet|medium' \
  "$(. "$source_root/.ai/scripts/_lib.sh"; debate_review_candidates standard "$tmp/turns")"
check "candidats trivial par défaut : Claude au plancher Sonnet" \
  $'codex|gpt-5.6-luna|low\nclaude|sonnet|low' \
  "$(. "$source_root/.ai/scripts/_lib.sh"; debate_review_candidates trivial "$tmp/turns")"
# Plancher Claude : Sonnet 5 (.ai/agent/response-style.md, « Échelle de coût des modèles ») ;
# aucun candidat par défaut, à aucun niveau, ne descend sous ce barreau.
check "aucun candidat par défaut sous le plancher Claude" "0" \
  "$(. "$source_root/.ai/scripts/_lib.sh"; for l in trivial standard risky; do debate_review_candidates "$l" "$tmp/turns"; done | grep -ci 'haiku' || true)"
check "arguments Codex modèle + effort" "-m gpt-5.6-sol -c model_reasoning_effort=medium" \
  "$(. "$source_root/.ai/scripts/_lib.sh"; debate_candidate_args codex gpt-5.6-sol medium)"
check "arguments Claude modèle + effort" "--model opus --effort high" \
  "$(. "$source_root/.ai/scripts/_lib.sh"; debate_candidate_args claude opus high)"
mkdir -p "$tmp/candidates/.ai/project"
printf 'debate:\n  review_standard:\n    - claude|sonnet|medium\n' > "$tmp/candidates/.ai/project/config.yml"
check "configuration mono-fournisseur" "claude|sonnet|medium" \
  "$(. "$source_root/.ai/scripts/_lib.sh"; debate_review_candidates standard "$tmp/candidates")"

# ─── 2. nudge du reminder ───
echo "[2/4] nudge du reminder"
rm="$tmp/reminder"
mkdir -p "$rm/.ai/scripts" "$rm/.docs/features/back" "$rm/.ai/project"
for script in _lib.sh build-feature-index.sh pre-turn-reminder.sh; do
  cp "$source_root/.ai/scripts/$script" "$rm/.ai/scripts/$script"
done
cp "$source_root/.ai/reminder.md" "$rm/.ai/reminder.md"
printf 'docs_root: ".docs"\nproject_id: "debate-nudge-test"\ncontext:\n  max_tokens_warn: 0\n' > "$rm/.ai/config.yml"
cat > "$rm/.docs/features/back/une-fiche.md" <<'MD'
---
id: une-fiche
scope: back
title: Une fiche
keywords: []
status: active
type: feature
depends_on: []
touches: []
---
MD
(
  cd "$rm"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  out_none="$(bash .ai/scripts/pre-turn-reminder.sh </dev/null)"
  contains "sans cockpit : nudge direct présent" "Exécution : aic-dev" "$out_none"

  printf 'debate:\n  cockpit_path: "/quelque/part"\n' > .ai/project/config.yml
  out_cfg="$(bash .ai/scripts/pre-turn-reminder.sh </dev/null)"
  contains "cockpit configuré : nudge présent" "Exécution : aic-dev" "$out_cfg"
  nudge_lines="$(printf '%s\n' "$out_cfg" | grep -c 'Exécution : aic-dev' || true)"
  check "une seule ligne de nudge" "1" "$nudge_lines"
  contains "le nudge apparaît aussi en JSON" "Exécution : aic-dev" \
    "$(bash .ai/scripts/pre-turn-reminder.sh --format=json </dev/null)"
  contains "le reminder de base propose le mode autonome" "aic-dev (…) | en session" "$out_none"

  out_off="$(AI_CONTEXT_DEBATE_COCKPIT="" bash .ai/scripts/pre-turn-reminder.sh </dev/null)"
  contains "variable vide : sonde directe proposée" "Exécution : aic-dev" "$out_off"
  out_env="$(rm -f .ai/project/config.yml; AI_CONTEXT_DEBATE_COCKPIT="/env" bash .ai/scripts/pre-turn-reminder.sh </dev/null)"
  contains "variable seule : nudge présent" "Exécution : aic-dev" "$out_env"

  # Robustesse : config illisible ou VCS absent ne cassent jamais le reminder.
  printf 'debate: [pas du yaml\n\x01\n' > .ai/project/config.yml
  bash .ai/scripts/pre-turn-reminder.sh </dev/null >/dev/null 2>&1 \
    && echo "  ✓ config malformée : le reminder rend 0" \
    || { echo "  ✗ config malformée : le reminder échoue"; exit 1; }
  grep -q 'vcs_' .ai/scripts/pre-turn-reminder.sh \
    && { echo "  ✗ le reminder appelle vcs_*"; exit 1; } \
    || echo "  ✓ le reminder n'appelle aucune fonction vcs_*"
) || fail_mark

# ─── 3. route aic.sh dev ───
echo "[3/4] route aic.sh dev"
dv="$tmp/dev"
mkdir -p "$dv/.ai/scripts" "$dv/.ai/project" "$tmp/cockpit/bin"
for script in _lib.sh _vcs.sh aic.sh check-baseline-regression.sh; do
  cp "$source_root/.ai/scripts/$script" "$dv/.ai/scripts/$script"
done
printf 'docs_root: ".docs"\n' > "$dv/.ai/config.yml"
git -C "$dv" init -q 2>/dev/null
fake="$tmp/cockpit/bin/ai-debate"
cat > "$fake" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >> "$(dirname "$0")/calls.log"
if [ "${1:-}" = "contract-version" ]; then
  printf '%s\n' "${FAKE_CONTRACT:-ai-debate-contract 1}"
  exit 0
fi
exit 99
SH
chmod +x "$fake"
mkdir -p "$tmp/cockpit/.ai-debate/grids"
printf '# Grille v3\n' > "$tmp/cockpit/.ai-debate/grids/v3.md"

run_dev() { ( cd "$dv" && bash .ai/scripts/aic.sh dev "$@" ); }
unset AI_CONTEXT_FULL_TEST_CMD

rc=0; out="$(run_dev)" || rc=$?
check "sans cockpit : code 0" "0" "$rc"
contains "sans cockpit : titre" "## AIC Dev" "$out"
contains "sans cockpit : déclaré non configuré" "- cockpit AI Debate : non configuré" "$out"
contains "sans cockpit : sonde directe annoncée" "sonde directe des CLI" "$out"
contains "sans cockpit : proposable" "proposable si la fiche est prête" "$out"
contains "commande de PR absente : humain" "aucune commande configurée" "$out"

printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m mon-modele"\n  max_turns: 6\ndelivery:\n  pr_create_cmd: "mon-outil pr"\n' "$tmp/cockpit" > "$dv/.ai/project/config.yml"
rm -f "$tmp/cockpit/bin/calls.log"
rc=0; out="$(run_dev)" || rc=$?
check "cockpit configuré : code 0" "0" "$rc"
contains "contrat compatible lu" "- contrat du cockpit : OK (ai-debate-contract 1)" "$out"
contains "cockpit joignable" "- cockpit AI Debate : OK ($tmp/cockpit)" "$out"
# Anciennes clés seules : la sonde les refuse (code 40), la revue adverse n'aurait
# aucun modèle qualifié. La précondition le dit tôt, avec la remédiation.
contains "anciennes clés seules : non proposable" "en session (raison : anciennes clés debate.codex_args/claude_args sans debate.review_<niveau> : configurer debate.review_trivial debate.review_standard debate.review_risky)" "$out"
lacks "anciennes clés seules : pas proposable" "proposable si la fiche est prête" "$out"
contains "arguments d'agent affichés" "- debate.codex_args : -m mon-modele (.ai/project/config.yml)" "$out"
contains "table absente : refus annoncé" "- debate.review_standard : ATTENTION : anciennes clés seules, refusées par la sonde (code 40) ; configurer debate.review_standard" "$out"
contains "budget affiché" "- debate.max_turns : 6" "$out"
contains "délai par tour affiché (défaut 900)" "- debate.timeout_seconds : 900 (non configuré, défaut 900, délai par tour)" "$out"
contains "version de grille affichée (défaut 3)" "- debate.grid_version : 3 (non configuré, défaut 3)" "$out"
contains "plafond par discussion affiché (défaut 8)" "- debate.max_iterations : 8 (non configuré, défaut 8, plafond par discussion, minimum 5)" "$out"
contains "commande de PR affichée" "- delivery.pr_create_cmd : mon-outil pr" "$out"
check "seul contract-version a été lancé" "contract-version" "$(cat "$tmp/cockpit/bin/calls.log")"
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m mon-modele"\n  review_trivial:\n    - codex|gpt-5.5|low\n  review_standard:\n    - codex|gpt-5.6-sol|medium\n' "$tmp/cockpit" > "$dv/.ai/project/config.yml"
out="$(run_dev)"
contains "table risky seule manquante : nommée" "configurer debate.review_risky)" "$out"
lacks "table risky manquante : pas de trivial nommé" "configurer debate.review_trivial" "$out"
printf 'debate:\n  cockpit_path: "%s"\n  max_iterations: 4\n' "$tmp/cockpit" > "$dv/.ai/project/config.yml"
rc=0; out="$(run_dev)" || rc=$?
check "plafond illisible : code 0 (affichage)" "0" "$rc"
contains "plafond illisible signalé" "- debate.max_iterations : ATTENTION : « 4 » illisible (entier au moins égal à 5 attendu)" "$out"
contains "plafond illisible : orientation encore proposable" "proposable si la fiche est prête" "$out"
contains "plafond illisible : contrôle différé au débat" "contrôles du cockpit différés" "$out"
printf 'debate:\n  cockpit_path: "%s"\n  codex_args: "-m mon-modele"\n  max_turns: 6\n  review_trivial:\n    - codex|gpt-5.5|low\n  review_standard:\n    - codex|gpt-5.6-sol|medium\n  review_risky:\n    - codex|gpt-6-astra|high\ndelivery:\n  pr_create_cmd: "mon-outil pr"\n' "$tmp/cockpit" > "$dv/.ai/project/config.yml"
mv "$tmp/cockpit/.ai-debate/grids/v3.md" "$tmp/cockpit/.ai-debate/grids/v3.md.off"
out="$(run_dev)"
contains "grille par défaut absente du cockpit : signalée" "ATTENTION : grille .ai-debate/grids/v3.md absente" "$out"
contains "grille absente : orientation encore proposable" "proposable si la fiche est prête" "$out"
mv "$tmp/cockpit/.ai-debate/grids/v3.md.off" "$tmp/cockpit/.ai-debate/grids/v3.md"
out="$(run_dev)"
contains "non-régression : dépôt documentaire sans suite, toléré" "- non-régression : non vérifiée, dépôt documentaire (BASELINE: skipped reason=quality.full_test_cmd-absent code=absent)" "$out"

# Précondition 8 de dev.md : dépôt qui contient du code sans suite complète => session.
mkdir -p "$dv/src"; printf 'export const x = 1;\n' > "$dv/src/x.ts"
git -C "$dv" add src/x.ts
git -C "$dv" -c user.email=t@example.com -c user.name=t commit -qm code
out="$(run_dev)"
contains "dépôt de code sans suite complète : en session" "en session (raison : commande de suite complète absente)" "$out"
contains "dépôt de code sans suite complète : signalé" "- non-régression : ATTENTION : BASELINE: skipped reason=quality.full_test_cmd-absent code=present (dépôt qui contient du code)" "$out"
lacks "dépôt de code sans suite complète : pas proposable" "proposable si la fiche est prête" "$out"
out="$(AI_CONTEXT_FULL_TEST_CMD='true' run_dev)"
contains "dépôt de code avec suite complète : non-régression planifiée" "- non-régression : OK (BASELINE: planned base=" "$out"
contains "dépôt de code avec suite complète : proposable" "proposable si la fiche est prête" "$out"
git -C "$dv" rm -q --cached src/x.ts; rm -rf "$dv/src"
out="$(run_dev)"
contains "code retiré de l'index : de nouveau documentaire" "code=absent" "$out"

rc=0; out="$(FAKE_CONTRACT='ai-debate-contract 2' run_dev)" || rc=$?
check "contrat incompatible : code 0" "0" "$rc"
contains "contrat incompatible signalé" "ATTENTION : lu « ai-debate-contract 2 »" "$out"
contains "contrat incompatible : orientation encore proposable" "proposable si la fiche est prête" "$out"
contains "contrat incompatible : contrôle différé au débat" "contrôles du cockpit différés" "$out"

if on_windows; then mv "$fake" "$fake.off"; else chmod -x "$fake"; fi   # aucun droit d'exécution à retirer sous Windows
rc=0; out="$(run_dev)" || rc=$?
check "cockpit injoignable : code 0" "0" "$rc"
contains "cockpit injoignable signalé" "introuvable ou non exécutable" "$out"
contains "cockpit injoignable : sonde directe annoncée" "sonde directe des CLI" "$out"
contains "cockpit injoignable : proposable" "proposable si la fiche est prête" "$out"
if on_windows; then mv "$fake.off" "$fake"; else chmod +x "$fake"; fi

out="$(AI_CONTEXT_DEBATE_COCKPIT="" run_dev)"
contains "variable vide : cockpit désactivé" "- cockpit AI Debate : non configuré" "$out"
contains "variable vide : aic-dev reste proposable" "proposable si la fiche est prête" "$out"

printf 'debate:\n  cockpit_path: "%s"\n  codex_args: ""\n' "$tmp/cockpit" > "$dv/.ai/project/config.yml"
out="$(run_dev)"
contains "arguments explicitement vides signalés" "- debate.codex_args : (vide explicite" "$out"
contains "arguments absents : tiret" "- debate.claude_args : — (non configuré)" "$out"

printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n    - codex|gpt-5.6-sol|medium\n    - claude|sonnet|medium\n' "$tmp/cockpit" > "$dv/.ai/project/config.yml"
out="$(run_dev)"
contains "table standard affichée dans l'ordre" "- debate.review_standard : codex|gpt-5.6-sol|medium → claude|sonnet|medium" "$out"

help_out="$(cd "$dv" && bash .ai/scripts/aic.sh --help)"
contains "aide : route dev listée" "  dev          préconditions" "$help_out"

# ─── 4. motif de secrets de la procédure ───
echo "[4/4] motif de secrets du diff (dev-annexe.md)"
secret_re="$(sed -n "s/^[[:space:]]*SECRET_RE='\(.*\)'\$/\1/p" "$source_root/.ai/workflows/dev-annexe.md" | sed -n 1p)"
if [[ -z "$secret_re" ]]; then
  echo "  ✗ SECRET_RE introuvable dans .ai/workflows/dev-annexe.md"; fail_mark
else
  export_secret_re="$(sed -n "s/^[[:space:]]*secret_re='\(.*\)'\$/\1/p" "$source_root/.ai/scripts/aic-dev-export-evidence.sh" | sed -n 1p)"
  check "motif identique dans l'annexe et le script d'export" "$secret_re" "$export_secret_re"
  scan() { printf '%s\n' "$1" | grep -EiI -e "$secret_re" >/dev/null; }
  hit() { if scan "$2"; then echo "  ✓ détecté : $1"; else echo "  ✗ non détecté : $1"; fail_mark; fi; }
  miss() { if scan "$2"; then echo "  ✗ faux positif : $1"; fail_mark; else echo "  ✓ ignoré : $1"; fi; }
  hit "Bearer ajouté" '+curl -H "Authorization: Bearer abcdef0123456789abcdef"'
  hit "Bearer supprimé" '-  headers = "Bearer abcdef0123456789abcdef"'
  hit "sk-" '+key = sk-abcdefgh12345678'
  hit "ghp_" '+GH=ghp_abcdefghijklmnopqrstuvwxyz0123'
  hit "JWT" '+t = eyJhbGciOiJIUzI1.eyJzdWIiOiIxMjM0.SflKxwRJSMeKKF2QT4'
  hit "password: valeur" '+password: hunter2'
  hit "token JSON" '+  "token": "abc123"'
  hit "api_key=" '-api_key=zzz'
  miss "prose Basic" '+Basic configuration of the page'
  miss "task-based" '+a task-based approach'
  miss "token sans valeur" '+token:'
  miss "en-tête de diff" '+++ b/token-file.txt'
  hit "ligne de contexte (transmise avec le diff)" ' password: hunter2'
  hit "sortie de gate jointe au contexte" 'BASELINE: ok cmd=deploy --token=abc123secret'
fi

echo
fails="$(wc -l < "$failures" | tr -d '[:space:]')"
if [[ "$fails" -ne 0 ]]; then
  echo "❌ test-debate-config : $fails échec(s)"
  exit 1
fi
echo "✅ test-debate-config PASS"
