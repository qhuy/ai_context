#!/bin/bash
# test-pre-turn-reminder-session.sh — core/session-injection-dedup.
#
# Verrouille : (1) dédup du rappel par tour (active par défaut, Claude et Codex) : complet au 1er tour, court
# ensuite, complet à nouveau tous les N tours ; (2) garde-fou de taille de session :
# une ligne au franchissement du seuil, silence sous le seuil, puis seulement au
# palier suivant ; (3) sans session_id (CLI) ou dédup coupée : texte complet.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
command -v jq >/dev/null 2>&1 || { echo "⏭️  test-pre-turn-reminder-session SKIP (jq absent)"; exit 0; }
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-reminder-session.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.docs/features/core"
for script in _lib.sh build-feature-index.sh pre-turn-reminder.sh; do
  cp "$source_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$source_root/.ai/reminder.md" "$tmp/.ai/reminder.md"
printf 'docs_root: ".docs"\nproject_id: "reminder-session-test"\ncontext:\n  max_tokens_warn: 0\n  reminder_full_every: 3\n' > "$tmp/.ai/config.yml"

# Index construit d'avance : sur un poste lent, le premier tour l'annonce « en cours de
# construction », et le rappel du deuxième tour, différent, repart complet.
(cd "$tmp" && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1) || fail "index initial"

transcript="$tmp/t.jsonl"
set_context() { # $1 = jetons de contexte à la dernière requête
  printf '{"type":"assistant","message":{"id":"m","usage":{"input_tokens":1,"cache_read_input_tokens":%s,"cache_creation_input_tokens":0}}}\n' "$1" > "$transcript"
}
run_hook() { # $1 = dédup (0|1), $2 = session_id
  printf '{"session_id":"%s","transcript_path":"%s"}' "$2" "$transcript" \
    | (cd "$tmp" && AI_CONTEXT_REMINDER_SESSION_DEDUP="$1" bash .ai/scripts/pre-turn-reminder.sh --format=json) \
    | jq -r '.hookSpecificOutput.additionalContext'
}

set_context 1000
full="$(run_hook 1 s1)"
short1="$(run_hook 1 s1)"
short2="$(run_hook 1 s1)"
again="$(run_hook 1 s1)"
[[ "${#full}" -gt 1500 ]] || fail "premier tour : texte complet attendu (${#full})"
[[ "${#short1}" -lt 600 && "$short1" == *"inchangés"* ]] || fail "tour 2 : rappel court attendu (${#short1})"
[[ "${#short2}" -lt 600 ]] || fail "tour 3 : rappel court attendu"
[[ "${#again}" -gt 1500 ]] || fail "tour 4 : texte complet attendu tous les 3 tours (${#again})"
echo "  ✓ dédup du rappel : complet, court, court, complet"

other="$(run_hook 1 s2)"
[[ "${#other}" -gt 1500 ]] || fail "une autre session repart du texte complet"
off1="$(run_hook 0 s3)"; off2="$(run_hook 0 s3)"
[[ "${#off1}" -gt 1500 && "${#off2}" -gt 1500 ]] || fail "dédup coupée : texte complet à chaque tour"
cli="$(cd "$tmp" && bash .ai/scripts/pre-turn-reminder.sh </dev/null)"
[[ "${#cli}" -gt 1500 ]] || fail "mode CLI sans session : texte complet"
echo "  ✓ sessions isolées, dédup coupée et mode CLI inchangés"

# Codex appelle le hook en --format=text avec le même JSON sur stdin.
run_text() { # $1 = session_id
  printf '{"session_id":"%s","transcript_path":"%s","hook_event_name":"UserPromptSubmit"}' "$1" "$transcript" \
    | (cd "$tmp" && AI_CONTEXT_REMINDER_SESSION_DEDUP=1 bash .ai/scripts/pre-turn-reminder.sh --format=text)
}
tfull="$(run_text c1)"; tshort="$(run_text c1)"
[[ "${#tfull}" -gt 1500 ]] || fail "Codex, tour 1 : texte complet attendu (${#tfull})"
[[ "${#tshort}" -lt 600 && "$tshort" == *"inchangés"* ]] || fail "Codex, tour 2 : rappel court attendu (${#tshort})"
echo "  ✓ dédup du rappel côté Codex (--format=text) : complet puis court"

# Sans variable ni clé de configuration, la dédup est active par défaut.
dflt() { printf '{"session_id":"d1","transcript_path":"%s"}' "$transcript" \
  | (cd "$tmp" && env -u AI_CONTEXT_REMINDER_SESSION_DEDUP bash .ai/scripts/pre-turn-reminder.sh --format=json) \
  | jq -r '.hookSpecificOutput.additionalContext'; }
d1="$(dflt)"; d2="$(dflt)"
[[ "${#d1}" -gt 1500 && "${#d2}" -lt 600 ]] || fail "défaut : dédup active attendue (${#d1} puis ${#d2})"
echo "  ✓ dédup active par défaut"

# Désactivation par la configuration (.ai/config.yml), sans variable d'environnement.
if command -v yq >/dev/null 2>&1; then
  cp "$tmp/.ai/config.yml" "$tmp/config.bak"
  printf '  reminder_session_dedup: false\n' >> "$tmp/.ai/config.yml"
  c1="$(dflt)"; c2="$(dflt)"
  [[ "${#c1}" -gt 1500 && "${#c2}" -gt 1500 ]] || fail "context.reminder_session_dedup: false : texte complet attendu deux fois (${#c1}, ${#c2})"
  mv "$tmp/config.bak" "$tmp/.ai/config.yml"
  echo "  ✓ context.reminder_session_dedup: false coupe la dédup"
else
  echo "  ⏭️  désactivation par configuration non testée (yq absent)"
fi

set_context 100000
under="$(run_hook 0 w1)"
[[ "$under" != *"Contexte de session"* ]] || fail "sous le seuil : aucune alerte attendue"
set_context 260000
over="$(run_hook 0 w1)"
[[ "$over" == *"Contexte de session ≈ 260 k jetons"* ]] || fail "au-dessus du seuil : alerte attendue"
repeat="$(run_hook 0 w1)"
[[ "$repeat" != *"Contexte de session"* ]] || fail "même palier : pas de répétition"
set_context 310000
next="$(run_hook 0 w1)"
[[ "$next" == *"Contexte de session ≈ 310 k jetons"* ]] || fail "palier suivant : alerte attendue"
[[ "$over" == *"prompt de reprise autonome dans un bloc à copier"* && "$over" == *"Ne change jamais de session sans accord"* ]] || fail "l'alerte doit demander un prompt de reprise et garder la règle d'accord"
[[ "$over" != *"point d'arrêt naturel"* ]] || fail "l'alerte ne doit plus reporter à un point d'arrêt"
[[ "$over" == *"si un processus de fond, un agent ou une relecture tourne encore, attends sa fin et rends le verdict avant ce prompt"* ]] || fail "l'alerte doit faire attendre la fin d'un processus et son verdict avant le prompt de reprise"
for handoff in "$source_root/.ai/workflows/feature-handoff.md" "$source_root/template/.ai/workflows/feature-handoff.md.jinja"; do
  grep -qF "Pas de report à un point d'arrêt ultérieur, sauf dans le cas suivant." "$handoff" || fail "$handoff : règle de relais sans renvoi à l'exception"
  grep -qF "Exception : tant qu'une commande de fond, un agent délégué, une session lancée ou une relecture tourne, ne pas proposer de relais." "$handoff" || fail "$handoff : exception de relais absente"
  grep -qF "attendre sa fin, rendre le verdict, puis seulement terminer la réponse par le prompt de reprise" "$handoff" || fail "$handoff : ordre fin, verdict, prompt absent"
done
echo "  ✓ garde-fou de taille : silence sous 250 k, une ligne par palier de 50 k"

printf 'docs_root: ".docs"\nproject_id: "x"\ncontext:\n  max_tokens_warn: 0\n  session_warn_tokens: 0\n' > "$tmp/.ai/config.yml"
set_context 900000
off="$(run_hook 0 w2)"
[[ "$off" != *"Contexte de session"* ]] || fail "session_warn_tokens: 0 doit désactiver l'alerte"
echo "  ✓ session_warn_tokens: 0 désactive l'alerte"

# Hooks Git livrés mais inactifs : signalés, puis plus rien une fois activés.
mkdir -p "$tmp/.githooks"; : > "$tmp/.githooks/commit-msg"
git -C "$tmp" init -q
[[ "$(run_hook 0 g1)" == *"Contrôles Git inactifs"* ]] || fail "hooks Git inactifs : signalement attendu"
: > "$tmp/.git/hooks/commit-msg"
[[ "$(run_hook 0 g1)" != *"Contrôles Git inactifs"* ]] || fail "commit-msg déjà installé : aucun signalement"
# Copie de travail liée (.git est un fichier) : le même hook y tourne.
git -C "$tmp" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty --no-verify -m seed
git -C "$tmp" worktree add -q "$tmp/wt" -b wt
cp -R "$tmp/.ai" "$tmp/.githooks" "$tmp/wt/"
[[ "$(cd "$tmp/wt" && bash .ai/scripts/pre-turn-reminder.sh </dev/null)" != *"Contrôles Git inactifs"* ]] \
  || fail "copie de travail liée avec commit-msg installé : aucun signalement"
rm "$tmp/.git/hooks/commit-msg"
[[ "$(cd "$tmp/wt" && bash .ai/scripts/pre-turn-reminder.sh </dev/null)" == *"Contrôles Git inactifs"* ]] \
  || fail "copie de travail liée sans hook : signalement attendu"
git -C "$tmp" config core.hooksPath .githooks
[[ "$(run_hook 0 g1)" != *"Contrôles Git inactifs"* ]] || fail "hooks Git actifs : aucun signalement"
echo "  ✓ hooks Git inactifs signalés, silence une fois activés"
