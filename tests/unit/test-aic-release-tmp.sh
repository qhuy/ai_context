#!/bin/bash
# Contrat aic-release.sh — temporaires : gabarit mktemp portable (X en fin de nom,
# mktemp BSD ne remplace que les X finaux) et nettoyage en sortie. Deux passages
# successifs réussissent et ne laissent rien sous TMPDIR ; un journal d'échec est
# gardé, à un nom distinct par passage ; une interruption ne laisse rien, une fois
# la commande en cours terminée. Le script
# tourne dans un dépôt factice où la suite unitaire et le contrôle de cohérence
# sont remplacés par des bouchons : la vraie suite n'est jamais relancée.

set -euo pipefail

cd "$(dirname "$0")/../.."
SRC="$PWD/.ai/scripts"

TMP="$(mktemp -d)" || { echo "✗ mktemp a échoué" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail() { echo "✗ test-aic-release-tmp : $1 — ligne $2" >&2; exit 1; }

REPO="$TMP/repo"
mkdir -p "$REPO/.ai/scripts" "$REPO/tests" "$TMP/t"
cp "$SRC/aic-release.sh" "$SRC/_lib.sh" "$REPO/.ai/scripts/"
printf '#!/bin/bash\necho coherence-ok\n' >"$REPO/.ai/scripts/check-release-coherence.sh"
git -C "$REPO" init -q -b main

# unit_stub <pass|fail|term> : bouchon de tests/run-unit-tests.sh.
# Le bouchon « term » signale le seul script puis dort encore : bash ne joue le
# piège qu'à la fin de la commande au premier plan, le nettoyage est donc différé.
unit_stub() {
  # shellcheck disable=SC2016  # $PPID est évalué par le bouchon, pas ici
  case "$1" in
    pass) printf '#!/bin/bash\necho "UNIT_TESTS: 1 passed"\n' ;;
    signal) printf '#!/bin/bash\necho "SLOW bouchon 400s (seuil 300s)"\necho "DOCKER_LEFTOVERS: containers=+1 networks=+0 volumes=+0 : proj-x"\necho "UNIT_TESTS: 1 passed"\n' ;;
    fail) printf '#!/bin/bash\necho "FAIL bouchon-%s"\necho "UNIT_TESTS: 1 failed"\nexit 1\n' "$RANDOM" ;;
    term) printf '#!/bin/bash\nkill -TERM "$PPID"\nsleep 1\necho "UNIT_TESTS: interrompu"\n' ;;
  esac >"$REPO/tests/run-unit-tests.sh"
}

run_release() {
  (cd "$REPO" && TMPDIR="$TMP/t/" bash .ai/scripts/aic-release.sh --skip-smoke --skip-renders)
}

leftovers() { find "$TMP/t" -mindepth 1 -maxdepth 1 -name 'aic-release-*' | sort; }

# 1. Deux passages réussis de suite : code 0, aucun temporaire restant.
unit_stub pass
for i in 1 2; do
  rc=0
  out="$(run_release 2>&1)" || rc=$?
  [[ "$rc" -eq 0 ]] || fail "passage réussi $i : code 0 attendu, obtenu $rc [$(printf '%s' "$out" | tail -5)]" "$LINENO"
  [[ "$out" == *"tests unitaires PASS (1 passed)"* ]] || fail "passage réussi $i : verdict PASS absent" "$LINENO"
  [[ -z "$(leftovers)" ]] || fail "passage réussi $i : temporaires restants [$(leftovers)]" "$LINENO"
done

# 1 bis. Suite verte avec signaux : ils sont affichés avec le verdict PASS.
unit_stub signal
rc=0
out="$(run_release 2>&1)" || rc=$?
[[ "$rc" -eq 0 ]] || fail "signaux : code 0 attendu, obtenu $rc" "$LINENO"
[[ "$out" == *"tests unitaires PASS (1 passed)"* ]] || fail "signaux : verdict PASS absent" "$LINENO"
[[ "$out" == *"SLOW bouchon 400s"* ]] || fail "signaux : ligne SLOW absente" "$LINENO"
[[ "$out" == *"DOCKER_LEFTOVERS: containers=+1"* ]] || fail "signaux : ligne DOCKER_LEFTOVERS absente" "$LINENO"
[[ -z "$(leftovers)" ]] || fail "signaux : temporaires restants [$(leftovers)]" "$LINENO"

# 2. Deux échecs de suite : le second ne bute pas sur le journal du premier ; chaque
# journal gardé existe, porte la sortie de son passage et seul lui reste.
logs=()
for i in 1 2; do
  unit_stub fail
  rc=0
  out="$(run_release 2>&1)" || rc=$?
  [[ "$rc" -eq 1 ]] || fail "échec $i : code 1 attendu, obtenu $rc" "$LINENO"
  log="$(printf '%s\n' "$out" | sed -n 's/.*tests unitaires FAIL — log complet : //p')"
  [[ -n "$log" && -f "$log" ]] || fail "échec $i : journal affiché absent [$log]" "$LINENO"
  [[ "$log" != *XXXXXX* ]] || fail "échec $i : nom de journal non aléatoire [$log]" "$LINENO"
  grep -q '^FAIL bouchon-' "$log" || fail "échec $i : journal sans la sortie de la suite" "$LINENO"
  logs+=("$log")
done
[[ "${logs[0]}" != "${logs[1]}" ]] || fail "deux échecs : même journal réutilisé" "$LINENO"
[[ "$(leftovers)" == "$(printf '%s\n' "${logs[@]}" | sort)" ]] \
  || fail "deux échecs : seuls les deux journaux doivent rester [$(leftovers)]" "$LINENO"
rm -f "${logs[@]}"

# 3. TERM envoyé au seul script pendant la suite : sortie 143 à la fin de la
# commande en cours, aucun temporaire restant.
unit_stub term
rc=0
run_release >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 143 ]] || fail "interruption : code 143 attendu, obtenu $rc" "$LINENO"
[[ -z "$(leftovers)" ]] || fail "interruption : temporaires restants [$(leftovers)]" "$LINENO"

echo "✅ test-aic-release-tmp PASS"
