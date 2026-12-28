#!/bin/bash
# test-essai-reel.sh — essai réel d'un changement (essai.sh) et sa demande en fin de tour.
#
# Couvre : muet sans réglage ; demande une fois par contenu, commits compris, jamais bloquante ; l'essai et le « non
# essayé » motivé éteignent la demande ; code et arguments rendus tels quels ; doc et tests seuls ne demandent rien ;
# un essai qui écrit dans le dépôt compte ; coupure ; muet hors Git.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-essai.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai" "$tmp/.docs/features/back" "$tmp/src" "$tmp/tests"
cp -R "$repo_root/.ai/scripts" "$repo_root/.ai/schema" "$tmp/.ai/"
printf 'docs_root: ".docs"\ncoverage:\n  roots:\n    - autre\n  extensions:\n    - ts\n' > "$tmp/.ai/config.yml"
printf '#!/bin/bash\nprintf "%%s|" "$@"\n[[ "${1:-}" != echec ]] || exit 7\n[[ "${1:-}" != ecrit ]] || echo x >> donnees\n' > "$tmp/src/app.sh"
cd "$tmp"
git init -q -b main
git config user.email test@example.com
git config user.name test
git config core.hooksPath /dev/null
git add . && git commit -qm "chore: seed"
git checkout -qb travail

stop() { printf '{"stop_hook_active":false}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null; }
demande() { grep -q "non essayé pour de vrai" <<<"$1"; }
edit() { echo "# $1" >> src/app.sh; }

edit un
[[ -z "$(stop)" ]] || fail "sans quality.try_cmd, le contrôle doit rester muet"
rc=0; bash .ai/scripts/essai.sh a >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "sans réglage, l'essai doit sortir en code 2 (reçu $rc)"

printf 'quality:\n  try_cmd: "bash src/app.sh"\n' >> .ai/config.yml
out="$(stop)"
demande "$out" || fail "changement non essayé : demande attendue"
jq -e '.decision == null and (.systemMessage | length > 0) and (.hookSpecificOutput.additionalContext | contains("aic.sh essai"))' \
  <<<"$out" >/dev/null || fail "la demande doit atteindre l'utilisateur et l'agent sans bloquer : $out"
[[ -z "$(stop)" ]] || fail "une seule demande par contenu"
git add -A && git commit -qm "feat: un"
[[ -z "$(stop)" ]] || fail "un commit du même contenu ne redemande rien"

edit deux
[[ "$(bash .ai/scripts/aic.sh essai 'deux mots' b)" == 'deux mots|b|' ]] || fail "arguments déformés"
[[ -z "$(stop)" ]] || fail "un changement essayé ne demande rien"
echo note > .docs/note.md; echo note > LISEZ.md; echo t > tests/t.sh
[[ -z "$(stop)" ]] || fail "documentation et tests ajoutés après l'essai ne le périment pas"

edit trois
rc=0; bash .ai/scripts/aic.sh essai echec >/dev/null || rc=$?
[[ "$rc" -eq 7 ]] || fail "le code de la commande doit être rendu (reçu $rc)"
bash .ai/scripts/aic.sh essai ecrit >/dev/null
[[ -z "$(stop)" ]] || fail "un essai qui écrit dans le dépôt doit compter"

edit quatre
rc=0; bash .ai/scripts/essai.sh --non '  ' >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "« non essayé » sans raison doit être refusé"
bash .ai/scripts/essai.sh --non "pas d'écran ici" | grep "pas d'écran ici" >/dev/null || fail "raison non redite"
grep -q "non-essaye.pas d'écran ici" .git/aic-essais || fail "raison non conservée"
[[ -z "$(stop)" ]] || fail "« non essayé » motivé est accepté"

edit cinq
[[ -z "$(AIC_TRY_GATE=off stop)" ]] || fail "AIC_TRY_GATE=off doit couper la demande"
[[ -z "$(AI_CONTEXT_VCS_PROVIDER=none bash .ai/scripts/essai.sh --fin-de-tour)" ]] || fail "muet hors Git"
demande "$(stop)" || fail "demande attendue après la coupure"
[[ -z "$(git status --porcelain -- .git .ai/scripts)" ]] || fail "la trace ne doit pas apparaître dans le dépôt"

# Un blocage emporte la demande : elle n'est faite qu'une fois.
edit six
out="$(AI_CONTEXT_FAST_TEST_CMD=false stop)"
jq -e '.decision == "block" and (.reason | contains("non essayé pour de vrai"))' <<<"$out" >/dev/null \
  || fail "la demande doit accompagner un blocage"

# Après retour au contenu de départ, plus rien à essayer.
git checkout -q main -- . && git checkout -q -B retour main
rm -f donnees LISEZ.md
[[ -z "$(AI_CONTEXT_TRY_CMD=true stop)" ]] || fail "aucun changement : aucune demande"

echo "✅ test-essai-reel PASS"
