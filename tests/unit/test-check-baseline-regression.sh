#!/bin/bash
# Contrat check-baseline-regression.sh : rouge introduit (regression, bloquant),
# rouge hérité (preexisting), vert (ok), non configuré (skipped, jamais vert) ;
# toute ligne skipped dit si le dépôt contient du code (code=present|absent|unknown) ;
# le worktree temporaire de la base est supprimé en fin de course.

set -euo pipefail

cd "$(dirname "$0")/../.."
# shellcheck source=../lib/windows.sh
. "$PWD/tests/lib/windows.sh"
SCRIPT="$PWD/.ai/scripts/check-baseline-regression.sh"
FP_SCRIPT="$PWD/.ai/scripts/delta-fingerprint.sh"

fails=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [ "$actual" = "$expected" ]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu : $expected"
    echo "      obtenu  : $actual"
    fails=$((fails + 1))
  fi
}
word() { printf '%s\n' "$1" | sed -n 1p | sed -n 's/^BASELINE: \([a-z]*\).*/\1/p'; }
reason() { printf '%s\n' "$1" | sed -n 1p | sed -n 's/.*reason=\([^ ]*\).*/\1/p'; }
run() { RC=0; OUT="$(bash "$SCRIPT" "$@" 2>/dev/null)" || RC=$?; }
run_with_err() {
  local err_file="$tmp/baseline-stderr.$$"
  RC=0
  OUT="$(bash "$SCRIPT" "$@" 2>"$err_file")" || RC=$?
  ERR="$(cat "$err_file")"
  rm -f "$err_file"
}

tmp="$(mktemp -d /tmp/aic-baseline-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

git init -q "$tmp/repo"
cd "$tmp/repo"
git config user.email test@example.com
git config user.name test
git checkout -q -b main 2>/dev/null || true
printf 'sain\n' > code.txt
git add code.txt
git commit -qm init
git checkout -q -b feature

unset AI_CONTEXT_FULL_TEST_CMD

# --- Non configuré -------------------------------------------------------------
run
check "sans commande : skipped" "skipped" "$(word "$OUT")"
check "sans commande : raison nommée" "quality.full_test_cmd-absent" "$(reason "$OUT")"
check "sans commande : code 0 (jamais présenté comme vert)" "0" "$RC"

# --- Provider / base ---------------------------------------------------------------
export AI_CONTEXT_FULL_TEST_CMD='true'
RC=0; OUT="$(AI_CONTEXT_VCS_PROVIDER=none bash "$SCRIPT" 2>/dev/null)" || RC=$?
check "hors git : skipped provider-non-git" "provider-non-git" "$(reason "$OUT")"
run --base=inexistante
check "base inconnue : skipped base-introuvable" "base-introuvable" "$(reason "$OUT")"
rc=0; bash "$SCRIPT" --inconnu >/dev/null 2>&1 || rc=$?
check "option inconnue : code 2" "2" "$rc"

# --- Vert -------------------------------------------------------------------------
run
check "suite verte : ok" "ok" "$(word "$OUT")"
check "suite verte : code 0" "0" "$RC"

# --- Plan : rien n'est exécuté -----------------------------------------------------------
export AI_CONTEXT_FULL_TEST_CMD='touch a-tourne'
run --plan
check "--plan : planned" "planned" "$(word "$OUT")"
check "--plan : n'exécute pas la suite" "absent" "$([ -e a-tourne ] && echo present || echo absent)"
unset AI_CONTEXT_FULL_TEST_CMD

# --- Commande lue dans la config project-owned, prioritaire ----------------------------------
mkdir -p .ai/project
printf 'quality:\n  full_test_cmd: '"'"'false'"'"'\n' > .ai/project/config.yml
printf 'quality:\n  full_test_cmd: true\n' > .ai/config.yml
run
check "config projet prioritaire : suite rouge des deux côtés = preexisting" "preexisting" "$(word "$OUT")"
rm .ai/project/config.yml
run
check "config de base utilisée en l'absence d'override" "ok" "$(word "$OUT")"
rm -rf .ai

# --- Régression : vert sur la base, rouge sur la branche -----------------------------------------
export AI_CONTEXT_FULL_TEST_CMD='test ! -f casse.txt'
printf 'regression\n' > casse.txt
run
check "rouge seulement sur la branche (non suivi) : regression" "regression" "$(word "$OUT")"
check "regression : code 1" "1" "$RC"
check "regression : base nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'base=[0-9a-f]\{40\}')"
check "regression : journaux rendus" "2" "$(printf '%s\n' "$OUT" | grep -c '^\(branch\|base\)_log=')"
git add casse.txt; git commit -qm "casse"
run
check "rouge commité sur la branche : regression" "regression" "$(word "$OUT")"
run --base=main
check "--base explicite : regression" "regression" "$(word "$OUT")"

# --- Rouge hérité ---------------------------------------------------------------------------------
git checkout -q main
printf 'herite\n' > casse.txt; git add casse.txt; git commit -qm "rouge sur main"
git checkout -q feature
git reset -q --hard main
printf 'travail de la branche\n' > travail.txt; git add travail.txt; git commit -qm "travail"
run
check "rouge sur la base et la branche : preexisting" "preexisting" "$(word "$OUT")"
check "preexisting : code 0" "0" "$RC"

# --- Base non rejouable : inconclusive, jamais preexisting ------------------------------------------
printf 'regression\n' > marque.txt
export AI_CONTEXT_FULL_TEST_CMD='if [ -f marque.txt ]; then exit 1; else exit 127; fi'
run
check "commande introuvable sur la base : inconclusive" "inconclusive" "$(word "$OUT")"
check "inconclusive base : raison nommée" "commande-introuvable-base" "$(reason "$OUT")"
check "inconclusive base : bloquant (code 1)" "1" "$RC"
export AI_CONTEXT_FULL_TEST_CMD='commande-qui-n-existe-pas-xyz'
run
check "commande introuvable sur la branche : inconclusive" "commande-introuvable-branche" "$(reason "$OUT")"
check "inconclusive branche : code 1" "1" "$RC"
export AI_CONTEXT_FULL_TEST_CMD='if [ -f marque.txt ]; then exit 1; else kill -9 $$; fi'
run
check "suite tuée par un signal sur la base : inconclusive" "suite-interrompue-base" "$(reason "$OUT")"
export AI_CONTEXT_FULL_TEST_CMD='test ! -f marque.txt'
run
check "suite bien exécutée des deux côtés : regression (contrôle)" "regression" "$(word "$OUT")"

# worktree de base impossible à créer (faux git qui refuse `worktree add`)
vrai_git="$(type -P git)"
mkdir -p "$tmp/fauxgit"
cat > "$tmp/fauxgit/git" <<FAUXGIT
#!/bin/bash
case "\$*" in *"worktree add"*) exit 1 ;; esac
exec "$vrai_git" "\$@"
FAUXGIT
chmod +x "$tmp/fauxgit/git"
RC=0; OUT="$(PATH="$tmp/fauxgit:$PATH" bash "$SCRIPT" 2>/dev/null)" || RC=$?
check "worktree de base non créé : inconclusive" "base-non-creee" "$(reason "$OUT")"
check "worktree de base non créé : code 1" "1" "$RC"
rm -rf "$tmp/fauxgit"
RC=0; OUT="$(TMPDIR=/repertoire/inexistant bash "$SCRIPT" 2>/dev/null)" || RC=$?
check "répertoire temporaire indisponible : inconclusive" "tmp-indisponible" "$(reason "$OUT")"
check "répertoire temporaire indisponible : code 1" "1" "$RC"

# --- Aucun hook git sur le checkout temporaire ------------------------------------------------------------
printf '#!/bin/sh\ntouch "%s/hook-ran"\n' "$tmp" > .git/hooks/post-checkout
chmod +x .git/hooks/post-checkout
rm -f "$tmp/hook-ran"
run
check "post-checkout non déclenché par le worktree de base" "absent" "$([ -e "$tmp/hook-ran" ] && echo present || echo absent)"
rm -f .git/hooks/post-checkout

# --- Signal pendant la suite de base : worktree et suite nettoyés -------------------------------------------
export AI_CONTEXT_FULL_TEST_CMD='if [ -f marque.txt ]; then exit 1; fi; echo $$ > "'"$tmp"'/suite.pid"; sleep 60'
# Bash lance une commande asynchrone avec SIGINT ignoré, et un SIGINT ignoré à l'entrée
# d'un shell ne peut plus être piégé (y compris quand ce test tourne lui-même sous un
# lanceur en arrière-plan) : sans remise à la disposition par défaut, le script ne
# recevrait jamais le SIGINT et finirait seul après le `sleep 60`. perl rétablit la
# disposition par défaut puis exécute le script (même PID : `kill` vise bien le script).
if command -v perl >/dev/null 2>&1; then
  # shellcheck disable=SC2016 # code perl, pas une expansion shell
  launch=(perl -e '$SIG{INT}="DEFAULT"; $SIG{TERM}="DEFAULT"; exec @ARGV or die' bash "$SCRIPT")
  signals="TERM INT"
else
  launch=(bash "$SCRIPT")
  signals="TERM"
  echo "  ⚠ perl absent : cas SIGINT non vérifiable (SIGINT ignoré par une commande asynchrone)"
fi
for sig in $signals; do
  rm -f "$tmp/suite.pid"
  "${launch[@]}" >/dev/null 2>&1 &
  script_pid=$!
  tries=0
  while [ ! -s "$tmp/suite.pid" ] && [ "$tries" -lt 100 ]; do sleep 0.1; tries=$((tries + 1)); done
  check "SIG$sig : la suite de base tourne" "oui" "$([ -s "$tmp/suite.pid" ] && echo oui || echo non)"
  kill -"$sig" "$script_pid" 2>/dev/null || true
  script_rc=0
  wait "$script_pid" 2>/dev/null || script_rc=$?
  if [ "$sig" = TERM ]; then expected_rc=143; else expected_rc=130; fi
  check "SIG$sig : le script s'arrête sur le signal" "$expected_rc" "$script_rc"
  suite_pid="$(cat "$tmp/suite.pid" 2>/dev/null || true)"
  [ -n "$suite_pid" ] || suite_pid=999999999
  check "SIG$sig : worktree de base supprimé" "1" "$(git worktree list | wc -l | tr -d ' ')"
  check "SIG$sig : suite de base arrêtée" "mort" "$(kill -0 "$suite_pid" 2>/dev/null && echo vivant || echo mort)"
  kill -KILL "$suite_pid" 2>/dev/null || true
done
git worktree prune
unset AI_CONTEXT_FULL_TEST_CMD
rm -f marque.txt

# --- Nettoyage du worktree de base ---------------------------------------------------------------------
check "worktree de base supprimé" "1" "$(git worktree list | wc -l | tr -d ' ')"
check "aucune branche ou worktree résiduel" "1" "$(git worktree list --porcelain | grep -c '^worktree ')"

# --- --reuse : résultat mémorisé par empreinte du delta et commande --------------------------------------
cd "$tmp"
git init -q repo-reuse
cd repo-reuse
git config user.email test@example.com
git config user.name test
git checkout -q -b main 2>/dev/null || true
printf '.ai/.baseline-results\n' > .gitignore
mkdir -p .ai
printf 'sain\n' > code.txt
git add -A; git commit -qm init
git checkout -q -b feature
export COUNT="$tmp/reuse-count"
: > "$COUNT"
runs() { wc -l < "$COUNT" | tr -d ' '; }
export AI_CONTEXT_FULL_TEST_CMD='echo run >> "$COUNT"; true'
printf 'travail\n' > travail.txt
run
check "--reuse : première exécution, ok" "ok" "$(word "$OUT")"
check "  la suite a tourné une fois" "1" "$(runs)"
check "  résultat mémorisé dans un fichier ignoré par git" "0" "$(git status --porcelain | grep -c baseline-results | tr -d ' ')"
# Signaux d'une suite verte : recopiés après le verdict, jamais rejoués par --reuse.
(
  export AI_CONTEXT_FULL_TEST_CMD='echo "PASS t 1s"; echo "SLOW t 400s (seuil 300s)"; echo "DOCKER_LEFTOVERS: containers=+1 networks=+0 volumes=+0 : c proj-x"; echo "UNIT_TESTS: ok"'
  run
  check "signaux : verdict inchangé en première ligne" "BASELINE: ok reason=suite-verte" "$(printf '%s\n' "$OUT" | sed -n '1p')"
  check "signaux : ligne SLOW recopiée" "1" "$(printf '%s\n' "$OUT" | grep -c '^SLOW t 400s' | tr -d ' ')"
  check "signaux : ligne DOCKER_LEFTOVERS recopiée" "1" "$(printf '%s\n' "$OUT" | grep -c '^DOCKER_LEFTOVERS: containers=+1' | tr -d ' ')"
  check "signaux : le reste du journal n'est pas recopié" "0" "$(printf '%s\n' "$OUT" | grep -c '^PASS t' | tr -d ' ')"
  run --reuse
  check "signaux : --reuse ne les rejoue pas" "0" "$(printf '%s\n' "$OUT" | grep -cE '^(SLOW |DOCKER_LEFTOVERS:)' | tr -d ' ')"
  [ "$fails" -eq 0 ] || exit 1
) || fails=$((fails + 1))
run --reuse
check "--reuse, même delta et même commande : ok" "ok" "$(word "$OUT")"
check "  ligne rendue avec reused=" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -cE '^BASELINE: ok reason=suite-verte reused=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z$' | tr -d ' ')"
check "  la suite n'a pas été rejouée" "1" "$(runs)"
check "  code 0" "0" "$RC"
printf 'autre\n' >> travail.txt
run --reuse
check "--reuse, delta modifié : la suite tourne" "2" "$(runs)"
check "  pas de reused= quand elle tourne" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
run --reuse
check "--reuse sur le nouveau delta : mémorisé" "2" "$(runs)"
export AI_CONTEXT_FULL_TEST_CMD='echo run >> "$COUNT"; true # autre commande'
run --reuse
check "--reuse, commande modifiée : la suite tourne" "3" "$(runs)"
run
check "sans --reuse : la suite tourne toujours" "4" "$(runs)"
# Une régression est mémorisée avec son code.
export AI_CONTEXT_FULL_TEST_CMD='test ! -f casse.txt'
printf 'x\n' > casse.txt
run
check "régression : exécutée" "regression" "$(word "$OUT")"
run --reuse
check "régression mémorisée : rendue avec reused=" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -cE '^BASELINE: regression reason=vert-sur-base-rouge-sur-branche base=[0-9a-f]{40} reused=' | tr -d ' ')"
check "  code 1 conservé" "1" "$RC"
check "  pas de journaux (rien n'a été rejoué)" "0" "$(printf '%s\n' "$OUT" | grep -c '_log=' | tr -d ' ')"
rm -f casse.txt
# Fichier de mémoire non ignoré : rien n'est mémorisé (il entrerait dans le delta).
export AI_CONTEXT_FULL_TEST_CMD='echo run >> "$COUNT"; true'
: > "$COUNT"
git rm -q --cached .gitignore; rm -f .gitignore .ai/.baseline-results
run
run --reuse
check "mémoire non ignorée par git : la suite est rejouée, jamais mémorisée" "2" "$(runs)"
check "  aucun fichier de mémoire créé" "absent" "$([ -e .ai/.baseline-results ] && echo present || echo absent)"
# Fiches hors VCS (dossier des fiches ignoré) : pas de clé, ni mémorisation ni réutilisation.
# Sinon une suite qui lit les fiches resterait verte après leur modification (hors empreinte).
printf '.ai/.baseline-results\n/.docs/\n' > .gitignore
git add .gitignore; git commit -qm "fiches hors VCS"
: > "$COUNT"
run_with_err
run_with_err --reuse
check "fiches hors VCS : --reuse rejoue la suite" "2" "$(runs)"
check "fiches hors VCS : raison de désactivation visible" "1" \
  "$(printf '%s\n' "$ERR" | grep -c '^check-baseline-regression.sh : cache désactivé reason=dossier-fiches-ignore$' | tr -d ' ')"
check "fiches hors VCS : jamais reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
check "  aucun fichier de mémoire créé" "absent" "$([ -e .ai/.baseline-results ] && echo present || echo absent)"
export AI_CONTEXT_FULL_TEST_CMD='test ! -f .docs/casse.txt'
run
check "fiches hors VCS : suite verte" "ok" "$(word "$OUT")"
mkdir -p .docs; printf 'x\n' > .docs/casse.txt
run --reuse
check "fiches hors VCS : fiche modifiée, --reuse ne rend pas le vert d'avant" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
check "  la suite rejouée voit la fiche" "regression" "$(word "$OUT")"
rm -rf .docs
# Cas mixte : une fiche suivie (ajout forcé) sous le dossier ignoré ; la garde ne dépend pas du suivi.
mkdir -p .docs/features/s
printf 'fiche\n' > .docs/features/s/i.md
git add -f .docs/features/s/i.md; git commit -qm "fiche suivie sous dossier ignoré"
export AI_CONTEXT_FULL_TEST_CMD='test ! -f .docs/features/s/casse.md'
run
check "fiches suivies sous dossier ignoré : suite verte" "ok" "$(word "$OUT")"
printf 'x\n' > .docs/features/s/casse.md
run --reuse
check "fiches suivies sous dossier ignoré : nouvel enfant ignoré, pas de reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
check "  la suite rejouée voit le fichier" "regression" "$(word "$OUT")"
rm -f .docs/features/s/casse.md
unset COUNT AI_CONTEXT_FULL_TEST_CMD

# --- --reuse : worklogs et preuves lus par la suite invalident le cache --------------------------
cd "$tmp"
git init -q repo-reuse-review-artifacts
cd repo-reuse-review-artifacts
git config user.email test@example.com
git config user.name test
git checkout -q -b main 2>/dev/null || true
printf '.ai/.baseline-results\n' > .gitignore
mkdir -p .ai .docs/features/s/i/review
printf 'sain\n' > code.txt
git add -A; git commit -qm init
git checkout -q -b feature
printf 'travail\n' > travail.txt
printf 'sain\n' > .docs/features/s/i.worklog.md
printf 'sain\n' > .docs/features/s/i/review/2026-10-17-abcd1234.md
export COUNT="$tmp/reuse-review-artifacts-count"
: > "$COUNT"
runs() { wc -l < "$COUNT" | tr -d ' '; }
export AI_CONTEXT_FULL_TEST_CMD='echo run >> "$COUNT"; if grep -q casse .docs/features/s/i.worklog.md 2>/dev/null || grep -q casse .docs/features/s/i/review/2026-10-17-abcd1234.md 2>/dev/null; then exit 1; fi'

# Une entrée au format historique (empreinte de revue, sans marqueur de schéma)
# ne doit jamais être acceptée par la nouvelle clé de non-régression.
old_fp="$(bash "$FP_SCRIPT")"
old_key_input="$tmp/old-baseline-key"
printf '%s\n%s\n%s\n%s\n' "$old_fp" "$AI_CONTEXT_FULL_TEST_CMD" \
  "$(git rev-parse HEAD)" "$(git merge-base main HEAD)" > "$old_key_input"
if command -v shasum >/dev/null 2>&1; then
  old_key="$(shasum -a 256 "$old_key_input" | awk '{print $1}')"
else
  old_key="$(sha256sum "$old_key_input" | awk '{print $1}')"
fi
printf '%s\t2026-10-17T00:00:00Z\t0\tBASELINE: ok reason=suite-verte\n' "$old_key" > .ai/.baseline-results
run --reuse
check "ancienne clé : résultat historique invalidé" "1" "$(runs)"
check "ancienne clé : aucun reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
run --reuse
check "clé de non-régression inchangée : réutilisation réelle" "1" "$(runs)"
check "clé de non-régression inchangée : reused= rendu" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"

printf 'casse\n' > .docs/features/s/i.worklog.md
run --reuse
check "worklog lu par la suite : cache invalidé" "3" "$(runs)"
check "worklog lu par la suite : régression vue" "regression" "$(word "$OUT")"
printf 'sain\n' > .docs/features/s/i.worklog.md
run
check "retour au vert exécuté sans --reuse" "4" "$(runs)"
printf 'casse\n' > .docs/features/s/i/review/2026-10-17-abcd1234.md
run --reuse
check "preuve lue par la suite : cache invalidé" "6" "$(runs)"
check "preuve lue par la suite : régression vue" "regression" "$(word "$OUT")"
unset COUNT AI_CONTEXT_FULL_TEST_CMD

# --- --reuse : un artefact ignoré ou une inspection impossible désactive le cache ---------------
cd "$tmp"
git init -q repo-reuse-ignored-review-artifacts
cd repo-reuse-ignored-review-artifacts
git config user.email test@example.com
git config user.name test
git checkout -q -b main 2>/dev/null || true
printf '.ai/.baseline-results\n*.worklog.md\n' > .gitignore
mkdir -p .ai .docs/features/s/i/review
printf 'sain\n' > code.txt
git add -A; git commit -qm init
git checkout -q -b feature
printf 'travail\n' > travail.txt
export COUNT="$tmp/reuse-ignored-review-artifacts-count"
: > "$COUNT"
runs() { wc -l < "$COUNT" | tr -d ' '; }
export AI_CONTEXT_FULL_TEST_CMD='echo run >> "$COUNT"; true'

printf 'journal ignoré\n' > .docs/features/s/i.worklog.md
run_with_err
run_with_err --reuse
check "worklog ignoré : --reuse rejoue toujours la suite" "2" "$(runs)"
check "worklog ignoré : raison de désactivation visible" "1" \
  "$(printf '%s\n' "$ERR" | grep -c '^check-baseline-regression.sh : cache désactivé reason=fichier-ignore-sous-fiches premier_chemin=' | tr -d ' ')"
check "worklog ignoré : chemin indiqué" "1" \
  "$(printf '%s\n' "$ERR" | grep -c 'premier_chemin=.docs/features/s/i.worklog.md$' | tr -d ' ')"
check "worklog ignoré : jamais reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
check "worklog ignoré : aucun cache écrit" "absent" "$([ -e .ai/.baseline-results ] && echo present || echo absent)"

rm -f .docs/features/s/i.worklog.md .ai/.baseline-results
printf '.ai/.baseline-results\n**/review/*.md\n' > .gitignore
: > "$COUNT"
printf 'preuve ignorée\n' > .docs/features/s/i/review/2026-10-17-abcd1234.md
run_with_err
run_with_err --reuse
check "preuve ignorée : --reuse rejoue toujours la suite" "2" "$(runs)"
check "preuve ignorée : raison de désactivation visible" "1" \
  "$(printf '%s\n' "$ERR" | grep -c '^check-baseline-regression.sh : cache désactivé reason=fichier-ignore-sous-fiches premier_chemin=' | tr -d ' ')"
check "preuve ignorée : chemin indiqué" "1" \
  "$(printf '%s\n' "$ERR" | grep -c 'premier_chemin=.docs/features/s/i/review/2026-10-17-abcd1234.md$' | tr -d ' ')"
check "preuve ignorée : jamais reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
check "preuve ignorée : aucun cache écrit" "absent" "$([ -e .ai/.baseline-results ] && echo present || echo absent)"

# Un fichier d’éditeur ignoré par la configuration globale coupe aussi le cache.
rm -f .docs/features/s/i/review/2026-10-17-abcd1234.md .ai/.baseline-results
printf '.ai/.baseline-results\n' > .gitignore
printf '.DS_Store\n' > "$tmp/excludes-globaux"
git config core.excludesFile "$tmp/excludes-globaux"
printf 'métadonnées locales\n' > .docs/features/s/.DS_Store
: > "$COUNT"
run_with_err
run_with_err --reuse
check "ignore global : suite toujours rejouée" "2" "$(runs)"
check "ignore global : premier chemin indiqué" "1" \
  "$(printf '%s\n' "$ERR" | grep -c 'premier_chemin=.docs/features/s/.DS_Store$' | tr -d ' ')"
check "ignore global : stdout BASELINE conservé" "BASELINE: ok reason=suite-verte" "$(head -1 <<<"$OUT")"
check "ignore global : aucun cache écrit" "absent" "$([ -e .ai/.baseline-results ] && echo present || echo absent)"
rm -f .docs/features/s/.DS_Store
: > "$COUNT"
run_with_err
run_with_err --reuse
check "fichier déplacé : cache réactivé" "1" "$(runs)"
check "fichier déplacé : reused retrouvé" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
check "fichier déplacé : diagnostic disparu" "" "$ERR"
git config --unset core.excludesFile

# Une erreur de l'inspection des fichiers ignorés ne doit jamais autoriser une clé.
rm -f .docs/features/s/i/review/2026-10-17-abcd1234.md .ai/.baseline-results
printf '.ai/.baseline-results\n' > .gitignore
: > "$COUNT"
vrai_git="$(type -P git)"
mkdir -p "$tmp/fauxgit-ignore"
cat > "$tmp/fauxgit-ignore/git" <<FAUXGITIGNORE
#!/bin/bash
if [[ "\$*" == "ls-files -o -i --exclude-standard -- .docs/features" ]]; then exit 1; fi
exec "$vrai_git" "\$@"
FAUXGITIGNORE
chmod +x "$tmp/fauxgit-ignore/git"
err_file="$tmp/baseline-stderr-fauxgit"
RC=0; OUT="$(PATH="$tmp/fauxgit-ignore:$PATH" bash "$SCRIPT" --reuse 2>"$err_file")" || RC=$?
RC=0; OUT="$(PATH="$tmp/fauxgit-ignore:$PATH" bash "$SCRIPT" --reuse 2>"$err_file")" || RC=$?
ERR="$(cat "$err_file")"
check "inspection ls-files en erreur : --reuse rejoue toujours la suite" "2" "$(runs)"
check "inspection ls-files en erreur : raison visible" "1" \
  "$(printf '%s\n' "$ERR" | grep -c '^check-baseline-regression.sh : cache désactivé reason=inspection-fichiers-ignores-en-echec$' | tr -d ' ')"
check "inspection ls-files en erreur : jamais reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"

# Même garantie si `ls-files` réussit mais que la vérification du dossier échoue.
rm -f .ai/.baseline-results
: > "$COUNT"
mkdir -p "$tmp/fauxgit-check-ignore"
cat > "$tmp/fauxgit-check-ignore/git" <<FAUXGITCHECKIGNORE
#!/bin/bash
if [[ "\$*" == "check-ignore --no-index -q -- .docs/features/" ]]; then exit 128; fi
exec "$vrai_git" "\$@"
FAUXGITCHECKIGNORE
chmod +x "$tmp/fauxgit-check-ignore/git"
err_file="$tmp/baseline-stderr-check-ignore"
RC=0; OUT="$(PATH="$tmp/fauxgit-check-ignore:$PATH" bash "$SCRIPT" --reuse 2>"$err_file")" || RC=$?
RC=0; OUT="$(PATH="$tmp/fauxgit-check-ignore:$PATH" bash "$SCRIPT" --reuse 2>"$err_file")" || RC=$?
ERR="$(cat "$err_file")"
check "inspection check-ignore en erreur : --reuse rejoue toujours la suite" "2" "$(runs)"
check "inspection check-ignore en erreur : raison visible" "1" \
  "$(printf '%s\n' "$ERR" | grep -c '^check-baseline-regression.sh : cache désactivé reason=inspection-fichiers-ignores-en-echec$' | tr -d ' ')"
check "inspection check-ignore en erreur : jamais reused=" "0" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reused=' | tr -d ' ')"
unset COUNT AI_CONTEXT_FULL_TEST_CMD

# --- Dépôt qui contient du code : champ code= de toute ligne skipped (aic-dev) ----------
# Sans commande de suite, `skipped` reste toléré sur un dépôt documentaire (code=absent),
# jamais sur un dépôt de code (present, ou unknown qui vaut present).
code_field() { printf '%s\n' "$1" | sed -n 1p | sed -n 's/.* code=\([^ ]*\).*/\1/p'; }
code_repo() {
  rm -rf "$tmp/code"; git init -q "$tmp/code"
  git -C "$tmp/code" config user.email test@example.com
  git -C "$tmp/code" config user.name test
  local f
  for f in "$@"; do mkdir -p "$tmp/code/$(dirname "$f")"; printf 'x\n' > "$tmp/code/$f"; done
  git -C "$tmp/code" add -A >/dev/null 2>&1 || true
  git -C "$tmp/code" commit -qm init >/dev/null 2>&1 || true
}
run_code() { RC=0; OUT="$(cd "$tmp/code" && bash "$SCRIPT" "$@" 2>/dev/null)" || RC=$?; }

code_repo README.md docs/guide.md
run_code
check "dépôt documentaire : skipped" "skipped" "$(word "$OUT")"
check "dépôt documentaire : raison inchangée" "quality.full_test_cmd-absent" "$(reason "$OUT")"
check "dépôt documentaire : code=absent" "absent" "$(code_field "$OUT")"

code_repo README.md src/app.ts
run_code
check "code sous une racine coverage par défaut (src/) : code=present" "present" "$(code_field "$OUT")"
run_code --plan
check "--plan sans commande : même verdict de code" "present" "$(code_field "$OUT")"

code_repo README.md Apps/Billetterie/Service.cs
run_code
check "code hors des racines par défaut (Apps/*.cs) : code=present" "present" "$(code_field "$OUT")"

code_repo README.md "Applis/Données/Création.cs"
run_code
check "code sous un dossier accentué (chemin échappé par git sans -z) : code=present" "present" "$(code_field "$OUT")"

code_repo README.md 'src/guil"lemet et espace.ts'
run_code
check "chemin avec guillemet et espace : code=present" "present" "$(code_field "$OUT")"

code_repo README.md
mkdir -p "$tmp/code/src/partie"$'\n'".docs"
printf 'x\n' > "$tmp/code/src/partie"$'\n'".docs/Service.cs"
git -C "$tmp/code" add -A >/dev/null 2>&1
run_code
# Windows remplace le saut de ligne d'un nom de fichier : le cas n'y existe pas.
on_windows || check "chemin avec saut de ligne : jamais absent (unknown)" "unknown" "$(code_field "$OUT")"

code_repo README.md .claude/skills/x/outil.py .agents/skills/x/outil.py .ai/project/scripts/a.py .docs/notes/mapping.py
run_code
check "scripts d'outillage d'agent et de la racine documentaire seuls : code=absent" "absent" "$(code_field "$OUT")"

code_repo README.md .application.py
run_code
check "fichier de code caché à la racine (pas un dossier d'outillage) : code=present" "present" "$(code_field "$OUT")"

code_repo README.md src/node_modules/lib/index.js build/gen.cs
run_code
check "fichiers de code sous des dossiers exclus seulement : code=absent" "absent" "$(code_field "$OUT")"

code_repo README.md outils/verifier.sh
mkdir -p "$tmp/code/.ai/project"
printf 'coverage:\n  roots:\n    - outils\n  extensions:\n    - sh\n' > "$tmp/code/.ai/project/config.yml"
run_code
check "périmètre coverage du projet (racine et extension déclarées) : code=present" "present" "$(code_field "$OUT")"

RC=0; OUT="$(cd "$tmp/code" && AI_CONTEXT_VCS_PROVIDER=none bash "$SCRIPT" 2>/dev/null)" || RC=$?
check "provider non git : code=unknown (vaut present pour aic-dev)" "unknown" "$(code_field "$OUT")"

code_repo README.md src/app.ts
RC=0; OUT="$(cd "$tmp/code" && AI_CONTEXT_FULL_TEST_CMD='true' bash "$SCRIPT" --base=inexistante 2>/dev/null)" || RC=$?
check "base introuvable sur un dépôt de code : code=present" "present" "$(code_field "$OUT")"

cd - >/dev/null
echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-check-baseline-regression : PASS"
else
  echo "❌ test-check-baseline-regression : $fails assertion(s) en échec"
  exit 1
fi
