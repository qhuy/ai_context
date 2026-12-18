#!/bin/bash
# test-bench-ablation.sh — conditions minus-<composant> et placebo-<composant> du
# banc d'essai (tests/bench/ablation.py), sans agent payant : contrat du module,
# puis une campagne factice de bout en bout avec un faux agent qui décrit ce qu'il
# voit. Vérifie aussi que la matrice par défaut (with/without) ne change pas.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1

if ! python3 -c 'import os, sys; sys.exit(0 if hasattr(os, "killpg") else 1)'; then
  echo "SKIP test-bench-ablation: groupes POSIX requis ; utiliser Linux/macOS/WSL"
  exit 0
fi

cd "$(dirname "$0")/../.."
runner="$PWD/tests/bench/run-bench.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/bench-ablation.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fails=0
ok() { printf '  ✓ %s\n' "$1"; }
ko() { printf '  ✗ %s\n' "$1" >&2; fails=$((fails + 1)); }
expect() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }

echo "[1/4] contrat du module (tests/bench/test_ablation.py)"
if python3 tests/bench/test_ablation.py >"$tmp/unit.log" 2>&1; then
  ok "retrait exact, placebo de même taille, hooks, câblage"
else
  ko "test_ablation.py en échec"; sed -n '1,40p' "$tmp/unit.log" >&2
fi

# Le lanceur refuse macOS avec Python < 3.10 (budget partagé) : seule la campagne
# factice est alors sautée, le contrat du module ci-dessus reste joué.
if ! python3 -c 'import sys; sys.exit(1 if sys.platform == "darwin" and sys.version_info < (3, 10) else 0)'; then
  echo "SKIP campagne factice : macOS requiert Python 3.10 ou supérieur dans PATH"
  if [[ "$fails" -ne 0 ]]; then echo "❌ test-bench-ablation : $fails échec(s)"; exit 1; fi
  echo "✅ test-bench-ablation PASS (contrat du module seul)"
  exit 0
fi

echo "[2/4] fixture : dépôt équipé, tâche et faux agent"
mkdir -p "$tmp/repo" "$tmp/tasks/case" "$tmp/bin" "$tmp/runs" "$tmp/reports"
repo="$tmp/repo"
mkdir -p "$repo/.ai/scripts" "$repo/.docs/features/core" "$repo/.claude"
printf 'Lire .ai/index.md avant toute action.\n' > "$repo/AGENTS.md"
printf '# Index\n' > "$repo/.ai/index.md"
printf '#!/bin/bash\nexit 0\n' > "$repo/.ai/scripts/reminder.sh"
printf -- '---\nid: demo\n---\nDecision : cloture a 18 h.\n' > "$repo/.docs/features/core/demo.md"
printf '%s\n' '{' '  "hooks": {' '    "UserPromptSubmit": [' \
  '      {"hooks": [{"type": "command", "command": "bash .ai/scripts/reminder.sh"}]}' \
  '    ]' '  }' '}' > "$repo/.claude/settings.json"
git -C "$repo" init -q
git -C "$repo" config user.email test@example.com
git -C "$repo" config user.name Test
git -C "$repo" add -A
git -C "$repo" commit -qm init

printf 'Produce the requested local fixture.\n' > "$tmp/tasks/case/task.md"
printf 'fixture\n' > "$tmp/tasks/case/task.class"
printf '%s\n' '#!/bin/bash' '[[ -f generated.out ]]' > "$tmp/tasks/case/check.sh"
chmod +x "$tmp/tasks/case/check.sh"
# Le faux agent décrit l'état des trois composants observés, puis produit le livrable.
cat > "$tmp/bin/agent-observe" <<'AGENT'
#!/bin/bash
read -r _ || true
for f in AGENTS.md .docs/features/core/demo.md .claude/settings.json; do
  if [[ -f "$f" ]]; then
    printf 'OBS %s size=%s head=%s\n' "$f" "$(wc -c < "$f" | tr -d ' ')" "$(head -c 11 "$f" | tr '\n' ' ')"
  else
    printf 'OBS %s ABSENT\n' "$f"
  fi
done
grep -Eo '"command": *"true"' .claude/settings.json | wc -l | tr -d ' ' 2>/dev/null | sed 's/^/OBS inert_hooks=/'
grep -Eo '"command": *"bash \.ai/scripts/' .claude/settings.json | wc -l | tr -d ' ' 2>/dev/null | sed 's/^/OBS script_hooks=/'
printf 'generated\n' > generated.out
AGENT
chmod +x "$tmp/bin/agent-observe"
ok "fixture prête"

run_fixture() {
  local stamp="$1" ablate="$2"
  TMPDIR="$tmp" BENCH_STAMP="$stamp" BENCH_RUN_DIR="$tmp/runs/$stamp" \
    BENCH_REPORT_DIR="$tmp/reports" BENCH_TASKS="$tmp/tasks" BENCH_REPOS="$repo" \
    BENCH_N=1 BENCH_SEED=7 BENCH_TIMEOUT_SECONDS=20 BENCH_AGENT_LABEL=fake-local \
    BENCH_MODEL=fake-model BENCH_RUNTIME_VERSION=fake-runtime \
    BENCH_EXPERIMENT_KIND=system BENCH_ABLATE="$ablate" AGENT_CMD="$tmp/bin/agent-observe" \
    bash "$runner" >"$tmp/$stamp.log" 2>&1
}
cell_log() {  # <stamp> <condition>
  local dir
  dir="$(find "$tmp/runs/$1/cells" -maxdepth 1 -type d -name "*-$2-1" | sed -n 1p)"
  cat "$dir/agent.stdout.log"
}

echo "[3/4] matrice par défaut inchangée (BENCH_ABLATE vide)"
if run_fixture default ""; then ok "campagne par défaut terminée"; else ko "campagne par défaut en échec"; tail -20 "$tmp/default.log" >&2; fi
matrix="$tmp/runs/default/matrix.tsv"
expect "deux cellules seulement" '[[ "$(tail -n +2 "$matrix" | wc -l | tr -d " ")" == 2 ]]'
expect "conditions with et without" '[[ "$(tail -n +2 "$matrix" | cut -f5 | sort | tr "\n" " ")" == "with without " ]]'
report_default="$(grep -l 'default' "$tmp"/reports/*.md | sed -n 1p)"
expect "une seule ligne de Δ succès" '[[ "$(grep -c "^Δ succès" "$report_default")" == 1 ]]'
expect "Δ historique conservé" 'grep -q "^Δ succès (\`with\` - \`without\`)" "$report_default"'
wd="$(cell_log default with)"; wo="$(cell_log default without)"
expect "with : hook vers .ai/scripts déclaré" 'grep -q "OBS script_hooks=1" <<<"$wd"'
expect "without : déclarations de hooks retirées" 'grep -q "OBS script_hooks=0" <<<"$wo" && grep -q "OBS .claude/settings.json size=3 head={" <<<"$wo"'

echo "[4/4] campagne d'ablation : mesh et hooks"
if run_fixture ablate "mesh,hooks"; then ok "campagne d'ablation terminée"; else ko "campagne d'ablation en échec"; tail -20 "$tmp/ablate.log" >&2; fi
matrix="$tmp/runs/ablate/matrix.tsv"
expect "six cellules (2 + 2 × 2)" '[[ "$(tail -n +2 "$matrix" | wc -l | tr -d " ")" == 6 ]]'
expect "conditions annoncées" 'grep -q "conditions : with without minus-mesh placebo-mesh minus-hooks placebo-hooks" "$tmp/ablate.log"'
mm="$(cell_log ablate minus-mesh)"; pm="$(cell_log ablate placebo-mesh)"
mh="$(cell_log ablate minus-hooks)"; ph="$(cell_log ablate placebo-hooks)"
w="$(cell_log ablate with)"
expect "with : mémoire réelle" 'grep -q "OBS .docs/features/core/demo.md size=44 head=---" <<<"$w"'
expect "minus-mesh : mémoire absente" 'grep -q "OBS .docs/features/core/demo.md ABSENT" <<<"$mm"'
expect "minus-mesh : consignes intactes" 'grep -q "OBS AGENTS.md size=38 head=Lire .ai/in" <<<"$mm"'
expect "placebo-mesh : même taille, contenu inerte" 'grep -q "OBS .docs/features/core/demo.md size=44 head=Lorem ipsum" <<<"$pm"'
expect "minus-hooks : déclarations retirées" '! grep -q "inert_hooks=[1-9]" <<<"$mh" && ! grep -q "reminder" "$(find "$tmp/runs/ablate/cells" -maxdepth 1 -type d -name "*-minus-hooks-1")/prepare.log" 2>/dev/null'
expect "placebo-hooks : un hook inerte" 'grep -q "OBS inert_hooks=1" <<<"$ph"'
report="$(grep -l 'ablate' "$tmp"/reports/*.md | sed -n 1p)"
expect "Δ with - placebo-mesh" 'grep -q "^Δ succès (\`with\` - \`placebo-mesh\`)" "$report"'
expect "Δ placebo-mesh - minus-mesh" 'grep -q "^Δ succès (\`placebo-mesh\` - \`minus-mesh\`)" "$report"'
expect "Δ placebo-hooks - minus-hooks" 'grep -q "^Δ succès (\`placebo-hooks\` - \`minus-hooks\`)" "$report"'
expect "taux par condition d'ablation" 'grep -q "^| \`placebo-hooks\` | 1 | 1 |" "$report"'
expect "rapport sans chemin du dépôt source" '! grep -qF "$repo" "$report"'
expect "module d'ablation scellé dans le bundle" 'grep -q "^ablation.py	" "$tmp/runs/ablate/support.tsv"'
if bash "$runner" --verify-evidence "$tmp/runs/ablate" >"$tmp/verify.log" 2>&1; then ok "bundle d'ablation vérifiable"; else ko "bundle d'ablation non vérifiable"; tail -5 "$tmp/verify.log" >&2; fi

echo
if [[ "$fails" -ne 0 ]]; then
  echo "❌ test-bench-ablation : $fails échec(s)"
  exit 1
fi
echo "✅ test-bench-ablation PASS"
