#!/bin/bash
# test-stop-sequence-visible-writes.sh — Le crochet de fin de tour liste les
# fichiers de fiches écrits automatiquement, sans rien afficher quand il n'y a
# pas d'écriture et sans altérer le blocage ni l'avertissement du gate.

set -euo pipefail

cd "$(dirname "$0")/../.."
# shellcheck source=../lib/windows.sh
. "$PWD/tests/lib/windows.sh"
repo_root="$PWD"
command -v jq >/dev/null 2>&1 || { echo "⏭️  test-stop-sequence-visible-writes SKIP (jq absent)"; exit 0; }

fail() { echo "✗ $*" >&2; exit 1; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-stop-writes-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

# Faux projet : le vrai stop-sequence.sh et des scripts d'archivage simulés.
setup() {
  local dir="$1" gate_json="$2" writes="$3" docs="${4:-.docs}"
  mkdir -p "$dir/.ai/scripts" "$dir/$docs/features/core"
  cp "$repo_root/.ai/scripts/stop-sequence.sh" "$repo_root/.ai/scripts/_lib.sh" "$dir/.ai/scripts/"
  printf 'old\n' > "$dir/$docs/features/core/demo.worklog.md"
  touch -t 202001010000 "$dir/$docs/features/core/demo.worklog.md"
  printf '#!/bin/bash\ncat >/dev/null\nprintf %%s %q\n' "$gate_json" > "$dir/.ai/scripts/stop-doc-gate.sh"
  if [[ "$writes" == yes ]]; then
    printf '#!/bin/bash\nprintf "auto\\n" >> "%s/%s/features/core/demo.worklog.md"\n' "$dir" "$docs" > "$dir/.ai/scripts/auto-worklog-flush.sh"
  else
    printf '#!/bin/bash\nexit 0\n' > "$dir/.ai/scripts/auto-worklog-flush.sh"
  fi
  if [[ "${PROGRESS_WRITES:-no}" == yes ]]; then
    # Comme le vrai auto-progress.sh : réécriture par fichier temporaire puis mv.
    printf 'phase: spec\n' > "$dir/$docs/features/core/demo.md"
    printf '#!/bin/bash\nt=$(mktemp "%s/.p.XXXXXX"); printf "phase: implement\\n" > "$t"; mv "$t" "%s/%s/features/core/demo.md"\n' "$dir" "$dir" "$docs" > "$dir/.ai/scripts/auto-progress.sh"
  else
    printf '#!/bin/bash\nexit 0\n' > "$dir/.ai/scripts/auto-progress.sh"
  fi
  printf '#!/bin/bash\nexit 0\n' > "$dir/.ai/scripts/context-relevance-log.sh"
}

run_stop() { (cd "$1" && printf '{}' | bash .ai/scripts/stop-sequence.sh 2>/dev/null); }

# 1. Écriture automatique sans avertissement du gate : un systemMessage la liste.
setup "$tmp/a" "" yes
out="$(run_stop "$tmp/a")"
printf '%s' "$out" | jq -e '.systemMessage | contains(".docs/features/core/demo.worklog.md")' >/dev/null \
  || fail "écriture automatique non signalée : $out"
echo "  ✓ écriture automatique listée dans systemMessage"

# 2. Aucune écriture, aucun avertissement : rien n'est affiché.
setup "$tmp/b" "" no
out="$(run_stop "$tmp/b")"
[[ -z "$out" ]] || fail "sortie inattendue sans écriture : $out"
echo "  ✓ aucune sortie sans écriture"

# 3. Avertissement du gate et écriture : les deux informations sont conservées.
warn='{"hookSpecificOutput":{"hookEventName":"Stop","additionalContext":"orphelins"}}'
setup "$tmp/c" "$warn" yes
out="$(run_stop "$tmp/c")"
printf '%s' "$out" | jq -e '.hookSpecificOutput.additionalContext == "orphelins" and (.systemMessage | contains("demo.worklog.md"))' >/dev/null \
  || fail "avertissement du gate ou liste perdue : $out"
echo "  ✓ avertissement du gate conservé avec la liste"

# 4. Avertissement du gate sans écriture : sortie identique à l'avant-changement.
setup "$tmp/d" "$warn" no
out="$(run_stop "$tmp/d")"
[[ "$out" == "$warn" ]] || fail "avertissement du gate altéré : $out"
echo "  ✓ avertissement du gate inchangé sans écriture"

# 5. Blocage du gate : relayé tel quel, aucun archivage.
block='{"decision":"block","reason":"fiche à jour requise"}'
setup "$tmp/e" "$block" yes
out="$(run_stop "$tmp/e")"
[[ "$out" == "$block" ]] || fail "blocage altéré : $out"
grep -q auto "$tmp/e/.docs/features/core/demo.worklog.md" && fail "archivage lancé malgré le blocage"
echo "  ✓ blocage relayé sans archivage"

# 6. docs_root personnalisé : le dossier des fiches vient de _lib.sh.
setup "$tmp/f" "" yes docs
out="$(cd "$tmp/f" && printf '{}' | AI_CONTEXT_DOCS_ROOT=docs bash .ai/scripts/stop-sequence.sh 2>/dev/null)"
printf '%s' "$out" | jq -e '.systemMessage | contains("docs/features/core/demo.worklog.md")' >/dev/null \
  || fail "docs_root personnalisé ignoré : $out"
grep -q '_lib.sh' "$repo_root/template/.ai/scripts/stop-sequence.sh.jinja" \
  || fail "le modèle ne lit pas le dossier des fiches dans _lib.sh"
echo "  ✓ docs_root personnalisé lu dans _lib.sh (dépôt et modèle)"

# 7. Chemin de dépôt contenant # et [ : préfixe retiré sans expression régulière.
odd="$tmp/dossier #1 [x]"
setup "$odd" "" yes
out="$(run_stop "$odd")"
printf '%s' "$out" | jq -e '.systemMessage | contains(": .docs/features/core/demo.worklog.md")' >/dev/null \
  || fail "chemin relatif incorrect pour un dépôt au nom particulier : $out"
echo "  ✓ chemin relatif correct avec # et [ dans le chemin du dépôt"

# 8. Changement de phase par fichier temporaire puis mv, sans attente : listé.
PROGRESS_WRITES=yes setup "$tmp/g" "" no
out="$(run_stop "$tmp/g")"
printf '%s' "$out" | jq -e '.systemMessage | contains(".docs/features/core/demo.md")' >/dev/null \
  || fail "changement de phase non signalé : $out"
echo "  ✓ changement de phase (fichier temporaire puis mv) listé sans attente"

# 9. Sans jq : la liste reste visible, message JSON construit à la main.
nojq="$tmp/nojq-bin"
mkdir -p "$nojq"
for tool in bash sh find cksum sort comm sed tr paste head cat dirname mktemp rm mv touch wc grep cut ls basename env; do
  src="$(type -P "$tool" 2>/dev/null || true)"
  [[ -n "$src" && "$src" == /* ]] && link_tool "$src" "$nojq" "$tool"
done
setup "$tmp/h" "" yes
out="$(cd "$tmp/h" && printf '{}' | PATH="$nojq" bash .ai/scripts/stop-sequence.sh 2>/dev/null)"
printf '%s' "$out" | jq -e '.systemMessage | contains(".docs/features/core/demo.worklog.md")' >/dev/null \
  || fail "sans jq : écriture automatique non signalée : $out"
echo "  ✓ sans jq : liste des écritures toujours visible (JSON valide)"

echo "✅ test-stop-sequence-visible-writes PASS"
