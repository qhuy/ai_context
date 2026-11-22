#!/bin/bash
set -euo pipefail
# Isolation : une variable du cockpit définie sur le poste primerait sur la configuration des cas de test.
unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-loop.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/.ai/project" "$tmp/cockpit/bin"
cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
root="$(dirname "$0")/.."
case "$1" in
  run)
    printf '%s\n' "$*" >> "$root/calls.log"
    if [[ "${UNCHANGED_STATUS:-0}" -ne 1 ]]; then
      n="$(cat "$root/count" 2>/dev/null || echo 0)"; n=$((n + 1)); printf '%s\n' "$n" > "$root/count"
    fi
    exit "${RUN_RC:-0}"
    ;;
  status)
    if [[ "${BAD_STATUS:-0}" -eq 1 ]]; then printf '{}\n'; exit 0; fi
    n="$(cat "$root/count" 2>/dev/null || echo 0)"
    if [[ "${UNCHANGED_STATUS:-0}" -eq 1 ]]; then
      printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":7,"last_turn_id":"0042-t7-codex"}\n'
    elif [[ "${ITERATION_ONLY:-0}" -eq 1 ]]; then
      if [[ "$n" -eq 0 ]]; then iteration=7; else iteration=8; fi
      printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":%s,"last_turn_id":"0042-t7-codex"}\n' "$iteration"
    elif [[ "${TURN_ID_ONLY:-0}" -eq 1 ]]; then
      if [[ "$n" -eq 0 ]]; then turn=0042-t7-codex; else turn=0042-t8-codex; fi
      printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":7,"last_turn_id":"%s"}\n' "$turn"
    elif [[ "${TERMINAL_STATUS:-0}" -eq 1 ]]; then
      if [[ "$n" -eq 0 ]]; then
        printf '{"contract":1,"outcome":"in_progress","next_agent":"codex","iteration":7,"last_turn_id":"0042-t7-claude"}\n'
      else
        printf '{"contract":1,"outcome":"consensus_auto","next_agent":"none","iteration":8,"last_turn_id":"0042-t8-codex"}\n'
      fi
    elif [[ "$n" -eq 0 ]]; then printf '{"contract":1,"outcome":"not_started","next_agent":"","iteration":0,"last_turn_id":""}\n';
    elif [[ "$n" -eq 1 ]]; then printf '{"contract":1,"outcome":"awaiting_judge","next_agent":"codex","iteration":1,"last_turn_id":"0042-t1-claude"}\n';
    else printf '{"contract":1,"outcome":"in_progress","next_agent":"claude","iteration":2,"last_turn_id":"0042-t2-codex"}\n'; fi
    ;;
esac
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"
printf 'debate:\n  cockpit_path: "%s"\n  max_turns: 5\n  timeout_seconds: 77\n' "$tmp/cockpit" > "$tmp/project/.ai/project/config.yml"
printf 'step=review\n' > "$tmp/state"

out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude --state-file="$tmp/state" \
  --codex-model=gpt-6-astra --codex-effort=high --claude-model=opus --claude-effort=high)"
grep -qF 'DEBATE_LOOP: outcome=in_progress next_agent=claude played=2 renvoi=1' <<<"$out"
grep -qF 'run 0042 --next claude --max-turns 1 --timeout-seconds 77 --context-mode read-only --allow-real-agents' "$tmp/cockpit/calls.log"
grep -qF 'run 0042 --next codex --max-turns 1 --timeout-seconds 77 --context-mode read-only --allow-real-agents' "$tmp/cockpit/calls.log"
grep -qF -- '--codex-args -m gpt-6-astra -c model_reasoning_effort=high --claude-args --model opus --effort high' "$tmp/cockpit/calls.log"
grep -qF 'prev_outcome=awaiting_judge' "$tmp/state"

# L'état doit être lisible et inscriptible avant le premier tour.
before_calls="$(wc -l < "$tmp/cockpit/calls.log" | tr -d ' ')"
rc=0
missing_state_out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" \
  --discussion=0042 --author=claude --state-file="$tmp/absent/state")" || rc=$?
[[ "$rc" -eq 1 ]] || { echo "FAIL: parent état absent accepté" >&2; exit 1; }
grep -qF 'DEBATE_LOOP: error reason=state-parent-absent played=0' <<<"$missing_state_out" || { echo "FAIL: raison parent absent manquante" >&2; exit 1; }
[[ "$(wc -l < "$tmp/cockpit/calls.log" | tr -d ' ')" == "$before_calls" ]]

mkdir -p "$tmp/state-readonly"
printf 'step=review\n' > "$tmp/state-readonly/state"
chmod 500 "$tmp/state-readonly"
readonly_supported=0
rc=0
if [[ ! -w "$tmp/state-readonly" ]]; then
  readonly_supported=1
  readonly_state_out="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" \
    --discussion=0042 --author=claude --state-file="$tmp/state-readonly/state")" || rc=$?
fi
chmod 700 "$tmp/state-readonly"
if [[ "$readonly_supported" -eq 1 ]]; then
  [[ "$rc" -eq 1 ]] || { echo "FAIL: état non inscriptible accepté" >&2; exit 1; }
  grep -qF 'DEBATE_LOOP: error reason=state-non-inscriptible played=0' <<<"$readonly_state_out" || { echo "FAIL: raison non inscriptible manquante" >&2; exit 1; }
else
  echo "SKIP: chmod ne rend pas le dossier non inscriptible sur cet environnement ; le refus de mv reste testé"
fi

# Une écriture qui échoue après un tour doit interrompre la boucle et nommer le
# nombre de tours déjà joués. La doublure ne touche qu'au mv atomique de l'état.
mkdir -p "$tmp/fail-bin"
real_mv="$(command -v mv)"
cat > "$tmp/fail-bin/mv" <<'FAKE_MV'
#!/bin/bash
if [[ "${FAIL_STATE_MV:-0}" -eq 1 ]]; then exit 1; fi
exec "$REAL_MV" "$@"
FAKE_MV
chmod +x "$tmp/fail-bin/mv"
rm -f "$tmp/cockpit/count"
printf 'step=review\n' > "$tmp/state"
rc=0
failed_after_turn="$(cd "$tmp/project" && PATH="$tmp/fail-bin:$PATH" REAL_MV="$real_mv" FAIL_STATE_MV=1 \
  bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
  --state-file="$tmp/state")" || rc=$?
[[ "$rc" -eq 1 ]] || { echo "FAIL: écriture état échouée après tour acceptée" >&2; exit 1; }
grep -qF 'DEBATE_LOOP: error reason=state-ecriture played=1' <<<"$failed_after_turn" || { echo "FAIL: raison écriture après tour manquante" >&2; exit 1; }

# Un run échoué sans nouveau tour ne peut pas transformer un ancien
# `awaiting_judge` en renvoi de correction.
rm -f "$tmp/cockpit/count"
rc=0
unchanged_out="$(cd "$tmp/project" && UNCHANGED_STATUS=1 RUN_RC=23 \
  bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
  --state-file="$tmp/state" --first-agent=codex --first-prev=awaiting_judge)" || rc=$?
if [[ "$rc" -ne 1 ]]; then
  echo "FAIL: statut inchangé et run_rc=23 accepté (rc=$rc, sortie=$unchanged_out)"
  exit 1
fi
grep -qF 'DEBATE_LOOP: error reason=tour-non-progresse played=1 run_rc=23' <<<"$unchanged_out"
! grep -qF 'renvoi=1' <<<"$unchanged_out"

# Un seul marqueur qui bouge ne suffit pas : un tour réel fait progresser à la
# fois le compteur et l'identifiant du dernier tour agent.
for mode in ITERATION_ONLY TURN_ID_ONLY; do
  rm -f "$tmp/cockpit/count"
  rc=0
  partial_out="$(cd "$tmp/project" && env "$mode=1" RUN_RC=23 \
    bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
    --state-file="$tmp/state" --first-agent=codex --first-prev=awaiting_judge)" || rc=$?
  [[ "$rc" -eq 1 ]]
  grep -qF 'DEBATE_LOOP: error reason=tour-non-progresse played=1 run_rc=23' <<<"$partial_out"
  ! grep -qF 'renvoi=1' <<<"$partial_out"
done

# Le code de `run` ne tranche pas une issue terminale : si un tour a bien été
# persisté, le statut terminal reste la source de vérité.
rm -f "$tmp/cockpit/count"
rc=0
terminal_out="$(cd "$tmp/project" && TERMINAL_STATUS=1 RUN_RC=23 \
  bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
  --state-file="$tmp/state" --first-agent=codex --first-prev=in_progress)" || rc=$?
[[ "$rc" -eq 0 ]]
grep -qF 'DEBATE_LOOP: outcome=consensus_auto next_agent=none played=1 renvoi=0 run_rc=23' <<<"$terminal_out"

rm -f "$tmp/cockpit/count"
rc=0
(cd "$tmp/project" && BAD_STATUS=1 bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude --state-file="$tmp/state" >/dev/null) || rc=$?
[[ "$rc" -eq 1 ]]

rc=0
(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=--option --author=claude --state-file="$tmp/state" >/dev/null 2>&1) || rc=$?
[[ "$rc" -eq 2 ]]

# `legacy` n'est jamais un modèle ni un effort transmissible : la sonde ne
# l'annonce plus et la boucle le refuse de la même façon pour le modèle et
# l'effort, avant tout appel au cockpit (jamais `-m legacy`).
for legacy_arg in --codex-model=legacy --codex-effort=legacy --claude-model=legacy --claude-effort=legacy; do
  : > "$tmp/cockpit/calls.log"
  rc=0
  err="$(cd "$tmp/project" && bash "$source_root/.ai/scripts/aic-dev-debate-loop.sh" --discussion=0042 --author=claude \
    --state-file="$tmp/state" "$legacy_arg" 2>&1 >/dev/null)" || rc=$?
  [[ "$rc" -eq 2 ]] || { echo "FAIL: $legacy_arg accepté (rc=$rc)" >&2; exit 1; }
  grep -qF 'configurer debate.review_' <<<"$err" || { echo "FAIL: $legacy_arg sans remédiation : $err" >&2; exit 1; }
  [[ ! -s "$tmp/cockpit/calls.log" ]] || { echo "FAIL: cockpit appelé avec $legacy_arg" >&2; exit 1; }
done
echo "PASS: aic-dev-debate-loop"
