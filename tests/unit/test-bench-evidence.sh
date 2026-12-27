#!/bin/bash
# Contrat du bundle de preuve du benchmark. Aucun agent payant n'est invoqué.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
# Assertion explicite : un `[[ … ]]` nu en échec quitterait en silence sous
# `set -e` (le piège ERR ne s'y déclenche pas avec Bash 3.2).
assert_line() { echo "✗ test-bench-evidence : assertion en échec ligne $1" >&2; exit 1; }
# Toute autre commande en échec sous `set -e`, fonctions comprises (`set -E`) :
# le piège ERR se contente de noter la commande, et la sortie ne l'affiche que si
# le script échoue ; les échecs attendus (gardés ou en sous-shell) restent muets.
set -E
last_err=""
tmp=""
trap 'last_err="ligne $LINENO (code $?) : $BASH_COMMAND"' ERR
on_exit() {
  local rc=$?
  [[ -z "$tmp" ]] || rm -rf "$tmp"
  if [[ $rc -ne 0 && -n "$last_err" ]]; then
    echo "✗ test-bench-evidence : commande en échec $last_err" >&2
  fi
}
trap on_exit EXIT

# Le runner réel utilisait déjà /bin/bash et des groupes POSIX. Cette suite
# d'intégration ne prétend pas valider leur équivalent sous Windows natif.
if ! python3 -c 'import os, sys; sys.exit(0 if hasattr(os, "killpg") else 1)'; then
  echo "SKIP test-bench-evidence: groupes POSIX requis ; utiliser Linux/macOS/WSL"
  exit 0
fi
# Le runner refuse macOS avec Python < 3.10 (budget partagé) : la suite n'a
# alors rien à prouver sur les autres refus, elle s'annonce sautée.
if ! python3 -c 'import sys; sys.exit(1 if sys.platform == "darwin" and sys.version_info < (3, 10) else 0)'; then
  echo "SKIP test-bench-evidence: macOS requiert Python 3.10 ou supérieur dans PATH"
  exit 0
fi

cd "$(dirname "$0")/../.."
runner="$PWD/tests/bench/run-bench.sh"
evidence="$PWD/tests/bench/evidence.py"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/bench-evidence.XXXXXX")"
mkdir -p "$tmp/repo" "$tmp/tasks/case" "$tmp/bin" "$tmp/runs" "$tmp/reports"
printf '%s\n' '{' \
  '  "schema_version": 1,' \
  '  "runtime": "fake-local",' \
  '  "arguments": ["fixture"],' \
  '  "reasoning_effort": "none",' \
  '  "permissions": "workspace-write",' \
  '  "tools": ["shell-fixture"],' \
  '  "network": "disabled",' \
  '  "memory": "fresh process per cell",' \
  '  "budgets": {"max_calls": 1, "max_seconds": 10, "max_input_tokens": null, "max_output_tokens": null}' \
  '}' > "$tmp/runner-config.json"

git -C "$tmp/repo" init -q
git -C "$tmp/repo" config user.email test@example.com
git -C "$tmp/repo" config user.name Test
printf 'source\n' > "$tmp/repo/input.txt"
git -C "$tmp/repo" add input.txt
git -C "$tmp/repo" commit -qm init

printf 'Produce the requested local fixture.\n' > "$tmp/tasks/case/task.md"
printf 'fixture\n' > "$tmp/tasks/case/task.class"
apply_check="$tmp/tasks/case/check.sh"
printf '%s\n' '#!/bin/bash' '[[ -f generated.out ]]' > "$apply_check"
chmod +x "$apply_check"

printf '%s\n' '#!/bin/bash' 'read -r _ || true' 'printf "generated\n" > generated.out' > "$tmp/bin/agent-ok"
chmod +x "$tmp/bin/agent-ok"

run_fixture() {
  local stamp="$1" agent="$2" budget="${3:-10}"
  TMPDIR="$tmp" BENCH_STAMP="$stamp" BENCH_RUN_DIR="$tmp/runs/$stamp" \
    BENCH_REPORT_DIR="$tmp/reports" BENCH_TASKS="$tmp/tasks" BENCH_REPOS="$tmp/repo" \
    BENCH_N=1 BENCH_SEED=7 BENCH_TIMEOUT_SECONDS="$budget" BENCH_AGENT_LABEL=fake-local \
    BENCH_MODEL=fake-model BENCH_RUNTIME_VERSION=fake-runtime \
    BENCH_RUNNER_CONFIG="$tmp/runner-config.json" \
    BENCH_EXPERIMENT_KIND=equal-information AGENT_CMD="$agent" \
    bash "$runner"
}

# Un runtime sans killpg est refusé avant réservation et avant agent.
mkdir -p "$tmp/no-posix"
printf '%s\n' '#!/bin/sh' 'exit 1' > "$tmp/no-posix/python3"
chmod +x "$tmp/no-posix/python3"
rc=0
PATH="$tmp/no-posix:$PATH" run_fixture no-posix "$tmp/bin/agent-ok" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/runs/no-posix" ]] || assert_line "$LINENO"

# Simuler seulement la sonde de version ; les autres commandes utilisent
# l'interpréteur réel. Le refus doit précéder réservation et appel d'agent.
real_bench_python="$(command -v python3)"
mkdir -p "$tmp/python-version"
cat > "$tmp/python-version/python3" <<'PYTHON_WRAPPER'
#!/bin/bash
if [[ "${1:-}" == -c && "${2:-}" == *sys.version_info* ]]; then
  exec "$BENCH_TEST_PYTHON" -c 'import os, sys; sys.platform = "darwin"; sys.version_info = tuple(map(int, os.environ["BENCH_TEST_VERSION"].split("."))); exec(sys.argv[1])' "$2"
fi
exec "$BENCH_TEST_PYTHON" "$@"
PYTHON_WRAPPER
chmod +x "$tmp/python-version/python3"
printf '%s\n' '#!/bin/bash' 'touch "$BENCH_TEST_AGENT_MARKER"' > "$tmp/bin/agent-mark"
chmod +x "$tmp/bin/agent-mark"
rc=0
BENCH_TEST_PYTHON="$real_bench_python" BENCH_TEST_VERSION=3.9.6 \
  BENCH_TEST_AGENT_MARKER="$tmp/version-agent-called" PATH="$tmp/python-version:$PATH" \
  run_fixture macos-old-python "$tmp/bin/agent-mark" >"$tmp/version-refusal.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/runs/macos-old-python" && ! -e "$tmp/version-agent-called" ]] || assert_line "$LINENO"
grep -q 'macOS requiert Python 3.10' "$tmp/version-refusal.log"

# La même sonde autorise Python 3.10 ; la fixture complète passe ensuite.
BENCH_TEST_PYTHON="$real_bench_python" BENCH_TEST_VERSION=3.10.0 \
  PATH="$tmp/python-version:$PATH" run_fixture complete "$tmp/bin/agent-ok" >/dev/null
bundle="$tmp/runs/complete"
python3 "$evidence" verify "$bundle" >/dev/null
grep -q '"status": "complete"' "$bundle/manifest.json"
grep -q '"experiment_kind": "equal-information"' "$bundle/manifest.json"
grep -q '"model": "fake-model"' "$bundle/manifest.json"
grep -q $'^evidence.py\t[0-9a-f]\{64\}\t[01]$' "$bundle/support.tsv"
grep -q $'^run-bench.sh\t[0-9a-f]\{64\}\t1$' "$bundle/support.tsv"
grep -q $'^process_supervisor.py\t[0-9a-f]\{64\}\t[01]$' "$bundle/support.tsv"
if grep -q '^test_.*\.py' "$bundle/support.tsv"; then
  echo "FAIL: un faux agent de test est déclaré comme dépendance d'expérience" >&2
  exit 1
fi
awk -F '\t' 'NR == 2 { exit !($4 ~ /^[0-9a-f]{40,64}$/ && $5 ~ /^[0-9a-f]{64}$/) }' "$bundle/sources.tsv"
awk -F '\t' 'NR == 2 { exit !($12 == "NA") }' "$bundle/results.tsv"
grep -q '"tokens_used":null' "$bundle/results.jsonl"
grep -q '| `with` | 0/1 | NA | NA |' "$bundle"/reports/*.md
grep -q 'Aucun coût monétaire total' "$bundle"/reports/*.md
if grep -R -Fq "$tmp/bin/agent-ok" "$bundle"; then
  echo "FAIL: AGENT_CMD a fuité dans le bundle" >&2
  exit 1
fi

# Même un inventaire recalculé ne doit pas masquer des entrées contradictoires.
cp -R "$bundle" "$tmp/declared-input-mismatch"
changed_bundle="$tmp/declared-input-mismatch"
printf '#!/bin/bash\nexit 0\n' > "$changed_bundle/inputs/tasks/case/check.sh"
rm "$changed_bundle/manifest.json"
rc=0
python3 "$evidence" manifest --bundle "$changed_bundle" --status complete --exit-code 0 > "$tmp/seal-mismatch.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] || assert_line "$LINENO"
grep -q 'input hash mismatch' "$tmp/seal-mismatch.log"
python3 "$evidence" manifest --bundle "$changed_bundle" --status invalid --exit-code 2
rc=0
python3 "$evidence" verify "$changed_bundle" > "$tmp/verify-mismatch.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
grep -q 'input hash mismatch' "$tmp/verify-mismatch.log"

# Les droits d'exécution sont vérifiés même après réinventaire des fichiers.
cp -R "$bundle" "$tmp/mode-mismatch"
changed_bundle="$tmp/mode-mismatch"
chmod -x "$changed_bundle/inputs/tasks/case/check.sh"
rc=0
python3 "$evidence" verify "$changed_bundle" > "$tmp/verify-mode.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
grep -q 'executable mode' "$tmp/verify-mode.log"
rm "$changed_bundle/manifest.json"
python3 "$evidence" manifest --bundle "$changed_bundle" --status invalid --exit-code 2
rc=0
python3 "$evidence" verify "$changed_bundle" > "$tmp/verify-mode-resealed.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
grep -q 'input executable mode mismatch' "$tmp/verify-mode-resealed.log"

# Un stamp publié est immuable, y compris ses résultats hors bundle.
manifest_before="$(python3 "$evidence" hash "$bundle/manifest.json")"
rc=0
run_fixture complete "$tmp/bin/agent-ok" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
[[ "$(python3 "$evidence" hash "$bundle/manifest.json")" == "$manifest_before" ]] || assert_line "$LINENO"

# Le mode reproductible refuse un checkout sale avant de réserver le bundle.
printf 'dirty\n' > "$tmp/repo/untracked.txt"
rc=0
BENCH_REQUIRE_REPRODUCIBLE=1 run_fixture dirty-source "$tmp/bin/agent-ok" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/runs/dirty-source" ]] || assert_line "$LINENO"
rm "$tmp/repo/untracked.txt"

# Le repo et la tâche sont figés avant la matrice : une mutation concurrente
# après la première cellule ne modifie ni la seconde copie, ni le grader exécuté.
cp "$tmp/tasks/case/task.md" "$tmp/task.saved"
cp "$apply_check" "$tmp/check.snapshot.saved"
printf '%s\n' '#!/bin/bash' \
  'cat >> "$OBSERVED_PROMPTS"' \
  'cat input.txt >> "$OBSERVED_INPUTS"' \
  'printf "changed-after-snapshot\n" > "$MUTABLE_SOURCE/input.txt"' \
  'printf "changed task\n" > "$MUTABLE_TASK_DIR/task.md"' \
  'printf "#!/bin/bash\nexit 9\n" > "$MUTABLE_TASK_DIR/check.sh"' \
  'printf "generated\n" > generated.out' > "$tmp/bin/agent-mutate-source"
chmod +x "$tmp/bin/agent-mutate-source"
OBSERVED_INPUTS="$tmp/observed-inputs" OBSERVED_PROMPTS="$tmp/observed-prompts" \
  MUTABLE_SOURCE="$tmp/repo" MUTABLE_TASK_DIR="$tmp/tasks/case" \
  run_fixture snapshot "$tmp/bin/agent-mutate-source" >/dev/null
[[ "$(cat "$tmp/observed-inputs")" == $'source\nsource' ]] || assert_line "$LINENO"
[[ "$(cat "$tmp/observed-prompts")" == $'Produce the requested local fixture.\nProduce the requested local fixture.' ]] || assert_line "$LINENO"
printf 'source\n' > "$tmp/repo/input.txt"
cp "$tmp/task.saved" "$tmp/tasks/case/task.md"
cp "$tmp/check.snapshot.saved" "$apply_check"

# Une altération puis une absence sont toutes deux détectées.
stdout_log="$(find "$bundle/cells" -name agent.stdout.log | sed -n 1p)"
cp "$stdout_log" "$tmp/stdout.saved"
printf 'tamper\n' >> "$stdout_log"
rc=0; python3 "$evidence" verify "$bundle" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
cp "$tmp/stdout.saved" "$stdout_log"
rm "$stdout_log"
rc=0; python3 "$evidence" verify "$bundle" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
mkdir "$tmp/external-task-input"
mv "$bundle/inputs/tasks/case"/* "$tmp/external-task-input/"
rmdir "$bundle/inputs/tasks/case"
ln -s "$tmp/external-task-input" "$bundle/inputs/tasks/case"
rc=0
verify_error="$(python3 "$evidence" verify "$bundle" 2>&1)" || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
grep -Eq 'unsafe file path|symlink forbidden' <<< "$verify_error"

# Un prepare en échec invalide le run avant toute invocation de l'agent.
printf '%s\n' '#!/bin/bash' 'exit 9' > "$tmp/tasks/case/prepare.sh"
chmod +x "$tmp/tasks/case/prepare.sh"
printf '%s\n' '#!/bin/bash' 'touch "$FAKE_AGENT_MARKER"' > "$tmp/bin/agent-marker"
chmod +x "$tmp/bin/agent-marker"
rc=0
FAKE_AGENT_MARKER="$tmp/agent-invoked" run_fixture prepare-fail "$tmp/bin/agent-marker" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/agent-invoked" ]] || assert_line "$LINENO"
grep -q $'\tprepare_error\t125\t125\t' "$tmp/runs/prepare-fail/results.tsv"
grep -q '"status": "invalid"' "$tmp/runs/prepare-fail/manifest.json"
grep -q 'PREUVE INVALIDE — diagnostic uniquement' "$tmp/runs/prepare-fail"/reports/*.md

# Un grader invalide prime même si la commande agent échoue aussi.
rm "$tmp/tasks/case/prepare.sh"

# Une préparation ne peut pas changer le grader déclaré et lancer ensuite l'agent.
printf '%s\n' '#!/bin/bash' \
  'printf "#!/bin/bash\nexit 0\n" > "$BENCH_TASK_DIR/check.sh"' > "$tmp/tasks/case/prepare.sh"
chmod +x "$tmp/tasks/case/prepare.sh"
rc=0
FAKE_AGENT_MARKER="$tmp/mutated-input-agent" run_fixture mutated-input "$tmp/bin/agent-marker" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/mutated-input-agent" ]] || assert_line "$LINENO"
grep -q $'\tinput_mismatch\t125\t125\t' "$tmp/runs/mutated-input/results.tsv"
grep -q '"status": "invalid"' "$tmp/runs/mutated-input/manifest.json"
rc=0
python3 "$evidence" verify "$tmp/runs/mutated-input" > "$tmp/mutated-input.verify.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
grep -q 'input hash mismatch' "$tmp/mutated-input.verify.log"
rm "$tmp/tasks/case/prepare.sh"

# La classe des tâches reste cohérente avec les déclarations du run.
printf '%s\n' '#!/bin/bash' \
  'printf "mutated-class\n" > "$BENCH_TASK_DIR/task.class"' > "$tmp/tasks/case/prepare.sh"
chmod +x "$tmp/tasks/case/prepare.sh"
rc=0
FAKE_AGENT_MARKER="$tmp/mutated-class-agent" run_fixture mutated-class "$tmp/bin/agent-marker" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/mutated-class-agent" ]] || assert_line "$LINENO"
grep -q $'\tinput_mismatch\t125\t125\t' "$tmp/runs/mutated-class/results.tsv"
rc=0
python3 "$evidence" verify "$tmp/runs/mutated-class" > "$tmp/mutated-class.verify.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || assert_line "$LINENO"
grep -q 'input hash mismatch: inputs/tasks/case/task.class' "$tmp/mutated-class.verify.log"
rm "$tmp/tasks/case/prepare.sh"

# Le contrôle ne dépend pas du module de preuve modifiable exposé aux tâches.
printf '%s\n' '#!/bin/bash' \
  'printf "import sys\nsys.exit(0)\n" > "$BENCH_SUPPORT_DIR/evidence.py"' > "$tmp/tasks/case/prepare.sh"
chmod +x "$tmp/tasks/case/prepare.sh"
rc=0
FAKE_AGENT_MARKER="$tmp/mutated-support-agent" run_fixture mutated-support "$tmp/bin/agent-marker" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/mutated-support-agent" ]] || assert_line "$LINENO"
grep -q $'\tinput_mismatch\t125\t125\t' "$tmp/runs/mutated-support/results.tsv"
grep -q '"status": "invalid"' "$tmp/runs/mutated-support/manifest.json"
rm "$tmp/tasks/case/prepare.sh"

# Une mutation par le grader ne peut pas laisser une réussite publiée.
cp "$apply_check" "$tmp/check.before-mutation.saved"
printf '%s\n' '#!/bin/bash' \
  'printf "# drift\n" >> "$BENCH_TASK_DIR/check.sh"' \
  'exit 0' > "$apply_check"
rc=0
run_fixture grader-mutated-input "$tmp/bin/agent-ok" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
awk -F '\t' 'NR > 1 && $7 != 0 { exit 1 }' "$tmp/runs/grader-mutated-input/results.tsv"
grep -q $'\tinput_mismatch\t0\t3\t' "$tmp/runs/grader-mutated-input/results.tsv"
cp "$tmp/check.before-mutation.saved" "$apply_check"

# Le délai de préparation arrête aussi un descendant ignorant TERM. Les sleeps
# restent finis pour que la reproduction ancienne ne bloque pas les tests.
printf '%s\n' '#!/bin/bash' \
  '( trap "" TERM; python3 -c "import os; print(os.getppid())" > "$PREP_CHILD_PID"; sleep 5; printf "late\n" ) &' \
  'sleep 5' > "$tmp/tasks/case/prepare.sh"
chmod +x "$tmp/tasks/case/prepare.sh"
rc=0
PREP_CHILD_PID="$tmp/prepare-child.pid" FAKE_AGENT_MARKER="$tmp/prepare-timeout-agent" \
  run_fixture prepare-timeout "$tmp/bin/agent-marker" 1 >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/prepare-timeout-agent" ]] || assert_line "$LINENO"
grep -q $'\tprepare_timeout\t125\t125\t' "$tmp/runs/prepare-timeout/results.tsv"
python3 - "$tmp/prepare-child.pid" <<'PY'
from pathlib import Path
import os
import sys
pid = int(Path(sys.argv[1]).read_text())
try:
    os.kill(pid, 0)
    # A container init may leave an inert zombie; it cannot execute or write.
    try:
        state = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0]
    except FileNotFoundError:
        os.kill(pid, 0)  # no /proc on this system, or the process has just ended
        state = "?"
    if state != "Z":
        raise SystemExit("preparation descendant still active")
except ProcessLookupError:
    pass
PY
python3 "$evidence" verify "$tmp/runs/prepare-timeout" >/dev/null
prepare_log="$(find "$tmp/runs/prepare-timeout/cells" -name prepare.log | sed -n 1p)"
prepare_hash="$(python3 "$evidence" hash "$prepare_log")"
sleep 0.3
[[ "$(python3 "$evidence" hash "$prepare_log")" == "$prepare_hash" ]] || assert_line "$LINENO"
rm "$tmp/tasks/case/prepare.sh"

# Le grader partage le même budget ; son dépassement invalide la mesure.
cp "$apply_check" "$tmp/check.budget.saved"
printf '#!/bin/bash\nsleep 3\n' > "$apply_check"
rc=0
run_fixture check-timeout "$tmp/bin/agent-ok" 1 >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
grep -q $'\tcheck_timeout\t0\t124\t' "$tmp/runs/check-timeout/results.tsv"
grep -q '"status": "invalid"' "$tmp/runs/check-timeout/manifest.json"
python3 "$evidence" verify "$tmp/runs/check-timeout" >/dev/null
cp "$tmp/check.budget.saved" "$apply_check"

# Deux phases sous le seuil individuel dépassent tout de même le budget partagé.
# Marges asymétriques : la préparation (1 s) garde 2 s de marge sur le budget de
# 3 s, contrôles d'entrées et démarrages compris ; l'agent (2,5 s) le dépasse d'au
# moins 0,5 s, et tout surcoût ne fait qu'augmenter ce dépassement.
printf '#!/bin/bash\nsleep 1\n' > "$tmp/tasks/case/prepare.sh"
chmod +x "$tmp/tasks/case/prepare.sh"
printf '#!/bin/bash\nsleep 2.5\nprintf "generated\n" > generated.out\n' > "$tmp/bin/agent-slow"
chmod +x "$tmp/bin/agent-slow"
run_fixture shared-budget "$tmp/bin/agent-slow" 3 >/dev/null 2>&1
grep -q $'\ttimeout\t124\t125\t' "$tmp/runs/shared-budget/results.tsv"
python3 "$evidence" verify "$tmp/runs/shared-budget" >/dev/null
rm "$tmp/tasks/case/prepare.sh"

# Sous macOS, signaler un groupe dont il ne reste que des zombies non récoltés
# lève EPERM : l'arrêt doit récolter le meneur, pas planter (sinon un
# dépassement d'échéance sortait en code 1 au lieu de 124).
python3 - "$PWD/tests/bench" <<'PY'
import errno
import sys
from unittest import mock

sys.path.insert(0, sys.argv[1])
import process_supervisor as sup


class Leader:
    pid = 424242

    def __init__(self):
        self.reaped = False

    def wait(self, timeout=None):
        self.reaped = True


def killpg_for(leader):
    def killpg(pgid, signum):
        if leader.reaped:
            raise ProcessLookupError(errno.ESRCH, "no such group")
        raise PermissionError(errno.EPERM, "zombie group")
    return killpg


# Refus tant que le meneur n'est pas récolté, puis groupe disparu.
leader = Leader()
with mock.patch.object(sup.os, "killpg", side_effect=killpg_for(leader)):
    sup._stop_group(leader, 0.5)
assert leader.reaped, "leader not reaped"

# Refus jusqu'au bout, SIGKILL compris : l'arrêt se termine quand même.
leader = Leader()
with mock.patch.object(sup.os, "killpg",
                       side_effect=PermissionError(errno.EPERM, "zombie group")):
    sup._stop_group(leader, 0.05)
assert leader.reaped, "leader not reaped after refused SIGKILL"
PY

# Un grader invalide prime même si la commande agent échoue aussi.
cp "$apply_check" "$tmp/check.saved"
printf '%s\n' '#!/bin/bash' 'exit 3' > "$apply_check"
printf '%s\n' '#!/bin/bash' 'exit 1' > "$tmp/bin/agent-fail"
chmod +x "$tmp/bin/agent-fail"
rc=0
run_fixture invalid-and-agent-fail "$tmp/bin/agent-fail" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
grep -q $'\ttask_invalid\t1\t3\t' "$tmp/runs/invalid-and-agent-fail/results.tsv"
grep -q '"status": "invalid"' "$tmp/runs/invalid-and-agent-fail/manifest.json"
grep -q 'PREUVE INVALIDE — diagnostic uniquement' "$tmp/runs/invalid-and-agent-fail"/reports/*.md
cp "$tmp/check.saved" "$apply_check"

# Une erreur infra produit elle aussi un diagnostic explicitement invalide.
printf '%s\n' '#!/bin/bash' 'printf "quota exceeded\n" >&2' 'exit 1' > "$tmp/bin/agent-infra"
chmod +x "$tmp/bin/agent-infra"
rc=0
run_fixture infra-invalid "$tmp/bin/agent-infra" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || assert_line "$LINENO"
grep -q $'\tagent_infra_error\t1\t1\t' "$tmp/runs/infra-invalid/results.tsv"
grep -q 'PREUVE INVALIDE — diagnostic uniquement' "$tmp/runs/infra-invalid"/reports/*.md

# Un scellement impossible bloque la publication et rend un code non nul.
printf '%s\n' '#!/bin/bash' \
  'printf "{" > "$BENCH_EVIDENCE_DIR/../../run-metadata.json"' \
  '[[ -f generated.out ]]' > "$apply_check"
rc=0
seal_output="$(run_fixture seal-fail "$tmp/bin/agent-ok" 2>&1)" || rc=$?
[[ "$rc" -eq 3 ]] || assert_line "$LINENO"
[[ ! -e "$tmp/runs/seal-fail/manifest.json" ]] || assert_line "$LINENO"
[[ ! -e "$tmp/reports/seal-fail-results.tsv" ]] || assert_line "$LINENO"
grep -q 'publication refusée' <<< "$seal_output"
if grep -q 'preuve complète' <<< "$seal_output"; then
  echo "FAIL: un scellement en échec est annoncé complet" >&2
  exit 1
fi
cp "$tmp/check.saved" "$apply_check"

# Une interruption arrête aussi un descendant qui ignore TERM avant de sceller
# le manifeste. Toute écriture ultérieure rendrait sa vérification rouge.
printf '%s\n' '#!/bin/bash' \
  'trap "" INT TERM' \
  'touch "$INTERRUPT_READY"' \
  '( trap "" INT TERM; while :; do printf "pulse\n" >&2; sleep 0.05; done ) &' \
  'wait' > "$tmp/bin/agent-wait"
chmod +x "$tmp/bin/agent-wait"
TMPDIR="$tmp" BENCH_STAMP=interrupted BENCH_RUN_DIR="$tmp/runs/interrupted" \
  BENCH_REPORT_DIR="$tmp/reports" BENCH_TASKS="$tmp/tasks" BENCH_REPOS="$tmp/repo" \
  BENCH_N=1 BENCH_SEED=7 BENCH_TIMEOUT_SECONDS=10 BENCH_AGENT_LABEL=fake-local \
  BENCH_MODEL=fake-model BENCH_RUNTIME_VERSION=fake-runtime \
  BENCH_RUNNER_CONFIG="$tmp/runner-config.json" \
  BENCH_EXPERIMENT_KIND=equal-information INTERRUPT_READY="$tmp/interrupt-ready" \
  AGENT_CMD="$tmp/bin/agent-wait" bash "$runner" >/dev/null 2>&1 &
runner_pid=$!
for _ in $(seq 1 100); do
  [[ -e "$tmp/interrupt-ready" ]] && break
  sleep 0.02
done
[[ -e "$tmp/interrupt-ready" ]] || assert_line "$LINENO"
kill -TERM "$runner_pid"
rc=0; wait "$runner_pid" || rc=$?
[[ "$rc" -ne 0 ]] || assert_line "$LINENO"
[[ -f "$tmp/runs/interrupted/manifest.json" ]] || assert_line "$LINENO"
grep -q '"status": "interrupted"' "$tmp/runs/interrupted/manifest.json"
find "$tmp/runs/interrupted/cells" -name prompt.md -type f | grep . >/dev/null
interrupted_stderr="$(find "$tmp/runs/interrupted/cells" -name agent.stderr.log -type f | sed -n 1p)"
[[ -f "$interrupted_stderr" ]] || assert_line "$LINENO"
python3 "$evidence" verify "$tmp/runs/interrupted" >/dev/null
stderr_size="$(wc -c < "$interrupted_stderr")"
manifest_hash="$(python3 "$evidence" hash "$tmp/runs/interrupted/manifest.json")"
sleep 0.3
[[ "$(wc -c < "$interrupted_stderr")" == "$stderr_size" ]] || assert_line "$LINENO"
[[ "$(python3 "$evidence" hash "$tmp/runs/interrupted/manifest.json")" == "$manifest_hash" ]] || assert_line "$LINENO"
python3 "$evidence" verify "$tmp/runs/interrupted" >/dev/null

# Le même arrêt de groupe vaut au timeout : aucun descendant ignorant TERM ne
# peut continuer à écrire dans un bundle déclaré complet.
TMPDIR="$tmp" BENCH_STAMP=timed-out BENCH_RUN_DIR="$tmp/runs/timed-out" \
  BENCH_REPORT_DIR="$tmp/reports" BENCH_TASKS="$tmp/tasks" BENCH_REPOS="$tmp/repo" \
  BENCH_N=1 BENCH_SEED=7 BENCH_TIMEOUT_SECONDS=1 BENCH_AGENT_LABEL=fake-local \
  BENCH_MODEL=fake-model BENCH_RUNTIME_VERSION=fake-runtime \
  BENCH_RUNNER_CONFIG="$tmp/runner-config.json" \
  BENCH_EXPERIMENT_KIND=equal-information INTERRUPT_READY="$tmp/timeout-ready" \
  AGENT_CMD="$tmp/bin/agent-wait" bash "$runner" >/dev/null 2>&1
python3 "$evidence" verify "$tmp/runs/timed-out" >/dev/null
timeout_manifest_hash="$(python3 "$evidence" hash "$tmp/runs/timed-out/manifest.json")"
sleep 0.3
[[ "$(python3 "$evidence" hash "$tmp/runs/timed-out/manifest.json")" == "$timeout_manifest_hash" ]] || assert_line "$LINENO"
python3 "$evidence" verify "$tmp/runs/timed-out" >/dev/null

echo "✅ test-bench-evidence : PASS"
