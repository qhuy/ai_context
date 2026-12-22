#!/bin/bash
# Non-regression: check-agent-config validates present agent configs without requiring them.

set -euo pipefail

cd "$(dirname "$0")/../.."

tmp="$(mktemp -d /tmp/aic-agent-config-test-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

make_repo() {
  local d="$1"
  mkdir -p "$d/.ai/scripts"
  cp .ai/scripts/check-agent-config.sh "$d/.ai/scripts/check-agent-config.sh"
  chmod +x "$d/.ai/scripts/check-agent-config.sh"
}

repo_empty="$tmp/empty"
make_repo "$repo_empty"
if ! ( cd "$repo_empty" && bash .ai/scripts/check-agent-config.sh ) >/dev/null; then
  echo "✗ check-agent-config doit passer sans config agent"
  exit 1
fi

repo_claude="$tmp/claude"
make_repo "$repo_claude"
mkdir -p "$repo_claude/.claude"
touch "$repo_claude/.ai/scripts/pre-turn-reminder.sh"
touch "$repo_claude/.ai/scripts/check-commit-features.sh"
touch "$repo_claude/.ai/scripts/features-for-path.sh"
touch "$repo_claude/.ai/scripts/auto-worklog-log.sh"
touch "$repo_claude/.ai/scripts/auto-worklog-flush.sh"
cat > "$repo_claude/.claude/settings.json" <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/pre-turn-reminder.sh --format=json", "timeout": 5}]}],
    "PreToolUse": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/check-commit-features.sh", "timeout": 5}, {"type": "command", "command": "bash .ai/scripts/features-for-path.sh", "timeout": 3}]}],
    "PostToolUse": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/auto-worklog-log.sh", "timeout": 3}]}],
    "Stop": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/auto-worklog-flush.sh", "timeout": 5}]}]
  }
}
JSON
if ! ( cd "$repo_claude" && bash .ai/scripts/check-agent-config.sh ) >/dev/null; then
  echo "✗ check-agent-config doit accepter une config Claude valide"
  ( cd "$repo_claude" && bash .ai/scripts/check-agent-config.sh )
  exit 1
fi

repo_bad="$tmp/bad"
make_repo "$repo_bad"
mkdir -p "$repo_bad/.claude"
cat > "$repo_bad/.claude/settings.json" <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/missing.sh", "timeout": 5}]}],
    "PreToolUse": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/missing.sh", "timeout": 5}]}],
    "PostToolUse": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/missing.sh", "timeout": 3}]}],
    "Stop": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/missing.sh", "timeout": 5}]}]
  }
}
JSON
if ( cd "$repo_bad" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un script Claude absent"
  exit 1
fi

repo_codex="$tmp/codex"
make_repo "$repo_codex"
mkdir -p "$repo_codex/.codex"
touch "$repo_codex/.ai/scripts/check-commit-features.sh"
cat > "$repo_codex/.codex/hooks.toml" <<'TOML'
[[hooks]]
command = "bash .ai/scripts/check-commit-features.sh"
TOML
if ! ( cd "$repo_codex" && bash .ai/scripts/check-agent-config.sh ) >/dev/null; then
  echo "✗ check-agent-config doit accepter une config Codex référencée vers un script existant"
  ( cd "$repo_codex" && bash .ai/scripts/check-agent-config.sh )
  exit 1
fi

cat > "$repo_codex/.codex/hooks.toml" <<'TOML'
[[hooks]]
command = "bash .ai/scripts/missing.sh"
TOML
if ( cd "$repo_codex" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un script Codex absent"
  exit 1
fi

# hooks.json Codex (objet hooks) : validation stricte, parité avec le bloc Claude
repo_codex_json="$tmp/codex-json"
make_repo "$repo_codex_json"
mkdir -p "$repo_codex_json/.codex"
touch "$repo_codex_json/.ai/scripts/pre-turn-reminder.sh"
touch "$repo_codex_json/.ai/scripts/stop-doc-gate.sh"
cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/pre-turn-reminder.sh --format=text", "timeout": 5}]}],
    "Stop": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/stop-doc-gate.sh", "timeout": 20}]}]
  }
}
JSON
if ! ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null; then
  echo "✗ check-agent-config doit accepter un hooks.json Codex valide (commands + timeouts + scripts existants)"
  ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh )
  exit 1
fi

cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {
    "Stop": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/stop-doc-gate.sh"}]}]
  }
}
JSON
if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un hook Codex sans timeout explicite"
  exit 1
fi

cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {
    "Stop": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/missing-gate.sh", "timeout": 20}]}]
  }
}
JSON
if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un hooks.json Codex référençant un script absent"
  exit 1
fi

cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {}
}
JSON
if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un hooks.json Codex avec objet hooks vide"
  exit 1
fi

cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {
    "Stop": [{"hooks": [{"command": "bash .ai/scripts/stop-doc-gate.sh", "timeout": 20}]}]
  }
}
JSON
if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser une entrée de hook sans type \"command\" (Codex ne l'exécutera pas)"
  exit 1
fi

cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {
    "Stop": []
  }
}
JSON
if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un événement mappé sur un tableau vide"
  exit 1
fi

cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{
  "hooks": {
    "UserPromptSubmitted": [{"hooks": [{"type": "command", "command": "bash .ai/scripts/pre-turn-reminder.sh --format=text", "timeout": 5}]}]
  }
}
JSON
if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un événement Codex hors allowlist"
  exit 1
fi

# Stop : le primitive brut check-feature-freshness.sh est refusé (code retour ignoré sur Stop)
touch "$repo_codex_json/.ai/scripts/check-feature-freshness.sh" "$repo_codex_json/.ai/scripts/stop-sequence.sh"
stop_json() { # <commande Stop>
  printf '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"%s","timeout":20}]}]}}\n' "$1" \
    > "$repo_codex_json/.codex/hooks.json"
}
stop_json "bash .ai/scripts/check-feature-freshness.sh --worktree --strict"
if out="$( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh 2>&1 )"; then
  echo "✗ check-agent-config doit refuser un hook Codex Stop qui lance check-feature-freshness.sh"
  exit 1
fi
grep -q "hook Stop qui lance check-feature-freshness.sh" <<<"$out" || { echo "$out"; echo "✗ message attendu pour le hook Stop refusé"; exit 1; }
for mixed in "bash .ai/scripts/check-feature-freshness.sh --warn || bash .ai/scripts/stop-doc-gate.sh" "bash .ai/scripts/stop-sequence.sh; bash .ai/scripts/check-feature-freshness.sh"; do
  stop_json "$mixed"
  if ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
    echo "✗ commande Stop composée avec le script brut acceptée : $mixed"
    exit 1
  fi
done
for ok_cmd in "bash .ai/scripts/stop-doc-gate.sh" "bash .ai/scripts/stop-sequence.sh"; do
  stop_json "$ok_cmd"
  ( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1 \
    || { echo "✗ hook Stop autorisé refusé : $ok_cmd"; exit 1; }
done
# Le même script sur un autre événement reste accepté
cat > "$repo_codex_json/.codex/hooks.json" <<'JSON'
{"hooks":{"PostToolUse":[{"hooks":[{"type":"command","command":"bash .ai/scripts/check-feature-freshness.sh --worktree --warn","timeout":20}]}]}}
JSON
( cd "$repo_codex_json" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1 \
  || { echo "✗ freshness hors Stop refusé à tort"; exit 1; }
# Côté Claude
cp "$repo_claude/.claude/settings.json" "$tmp/settings.ok"
touch "$repo_claude/.ai/scripts/check-feature-freshness.sh"
sed 's#bash .ai/scripts/auto-worklog-flush.sh#bash .ai/scripts/check-feature-freshness.sh --worktree --strict#' "$tmp/settings.ok" > "$repo_claude/.claude/settings.json"
if ( cd "$repo_claude" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "✗ check-agent-config doit refuser un hook Claude Stop qui lance check-feature-freshness.sh"
  exit 1
fi
cp "$tmp/settings.ok" "$repo_claude/.claude/settings.json"
( cd "$repo_claude" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1 || { echo "✗ config Claude valide refusée"; exit 1; }

# ─── Sous Bash 3.2 : sorties volumineuses lues lentement ───
# Avec le Bash 3.2 de macOS, une boucle nourrie par `< <(…)` qui écrit (ok sur la sortie
# standard, ko sur la sortie d'erreur) pendant que sa commande tourne encore voit son écriture
# interrompue (« Interrupted system call ») : le script s'arrête et perd des lignes. Le script lit
# toute l'entrée avant d'écrire. Une cale fait attendre jq après son travail ; le lecteur attend
# avant de lire. Ailleurs que sous un /bin/bash 3.2 avec perl, le scénario est sauté et annoncé.
if [[ -x /bin/bash ]] && command -v perl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 \
  && [[ "$(/bin/bash -c 'echo "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"')" == 3.2 ]]; then
  b32="$tmp/bash32"; mkdir -p "$b32/bin"
  # Cale : le vrai jq, puis une attente de B32_WAIT secondes quand ses arguments contiennent
  # B32_SLOW (la lecture qui nourrit la boucle visée ; les autres lectures ne retardent rien).
  # La boucle des hooks valides lance des commandes à chaque ligne : il lui faut environ deux
  # secondes pour remplir le tube, d'où une attente plus longue de ce côté.
  # shellcheck disable=SC2016 # le texte de la cale garde ses $ : il est développé par la cale.
  { printf '#!/bin/sh\n"%s" "$@"\nrc=$?\n' "$(type -P jq)"
    printf 'case "$*" in *"$B32_SLOW"*) sleep "$B32_WAIT" ;; esac\nexit $rc\n'; } > "$b32/bin/jq"
  chmod +x "$b32/bin/jq"
  b32_long="$(printf 'a%.0s' {1..180})"
  # Sortie d'erreur : 400 événements vides et hors surface (deux ko chacun).
  make_repo "$b32/err"; mkdir -p "$b32/err/.codex"
  { printf '{"hooks":{'; for i in {1..400}; do [[ $i -gt 1 ]] && printf ','; printf '"Ev%s%s":[]' "$b32_long" "$i"; done
    printf '}}\n'; } > "$b32/err/.codex/hooks.json"
  # Sortie standard : 400 hooks valides (deux ok chacun).
  make_repo "$b32/out"; mkdir -p "$b32/out/.codex"
  { printf '{"hooks":{"PostToolUse":[{"hooks":['
    for i in {1..400}; do [[ $i -gt 1 ]] && printf ','; : > "$b32/out/.ai/scripts/$b32_long$i.sh"
      printf '{"type":"command","command":"bash .ai/scripts/%s%s.sh","timeout":5}' "$b32_long" "$i"; done
    printf ']}]}}\n'; } > "$b32/out/.codex/hooks.json"
  { ( cd "$b32/err" && PATH="$b32/bin:$PATH" B32_SLOW="to_entries" B32_WAIT=1 /bin/bash .ai/scripts/check-agent-config.sh 2>&1 >/dev/null; echo "$?" > "$b32/err.rc" ) || true; } \
    | perl -e 'select(undef, undef, undef, 2); print while <STDIN>' > "$b32/err.txt"
  { ( cd "$b32/out" && PATH="$b32/bin:$PATH" B32_SLOW='type? == "command"' B32_WAIT=3 /bin/bash .ai/scripts/check-agent-config.sh 2>"$b32/out.stderr"; echo "$?" > "$b32/out.rc" ) || true; } \
    | perl -e 'select(undef, undef, undef, 4); print while <STDIN>' > "$b32/out.txt"
  b32_bad=""
  [[ "$(grep -c 'mappé sur un tableau vide' "$b32/err.txt")" == 400 ]] || b32_bad="$b32_bad événements vides perdus ;"
  [[ "$(grep -c 'hors surface Codex' "$b32/err.txt")" == 400 ]] || b32_bad="$b32_bad événements hors surface perdus ;"
  [[ "$(cat "$b32/err.rc")" == 1 ]] || b32_bad="$b32_bad code de retour $(cat "$b32/err.rc") au lieu de 1 (sortie d'erreur) ;"
  [[ "$(grep -c 'timeout hook Codex OK' "$b32/out.txt")" == 400 ]] || b32_bad="$b32_bad délais acceptés perdus ;"
  [[ "$(grep -c 'hook Codex référence' "$b32/out.txt")" == 400 ]] || b32_bad="$b32_bad références acceptées perdues ;"
  [[ "$(cat "$b32/out.rc")" == 0 ]] || b32_bad="$b32_bad code de retour $(cat "$b32/out.rc") au lieu de 0 (sortie standard) ;"
  # grep lit les fichiers lui-même : pas de tube, donc pas de faux vert sous pipefail quand grep -q sort tôt.
  if grep -q 'Interrupted system call' "$b32/err.txt" "$b32/out.stderr"; then b32_bad="$b32_bad « Interrupted system call » ;"; fi
  if [[ -n "$b32_bad" ]]; then
    echo "✗ check-agent-config sous Bash 3.2, lecteur lent :$b32_bad"
    exit 1
  fi
  echo "  ✓ sous Bash 3.2, sorties volumineuses lues lentement : aucune ligne perdue"
else
  echo "  ⏭️  check-agent-config sous Bash 3.2 : scénario sauté (/bin/bash absent ou autre que 3.2, ou perl ou jq absent)"
fi

echo "✅ test-check-agent-config PASS"
