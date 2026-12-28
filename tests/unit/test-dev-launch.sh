#!/bin/bash
# test-dev-launch.sh — lancement d'un chantier autonome, `aic.sh dev launch`
# (workflow/aic-dev-chantier-autonome, lot 3, décisions 14, 17 et 27 du cadrage) :
#   - option éteinte : refus code 3, aucune annonce du mode, rien de créé ;
#   - option allumée, conditions réunies : code 0 ; le mode sans validation humaine,
#     l'identifiant <AAAA-MM-JJ>-<nom-court> et la branche aic/batch-<identifiant>
#     sont annoncés avant toute vérification ;
#   - refus code 4, qui nomme la condition et la fiche, quand une fiche ne passe pas
#     le contrôle strict, est absente de la branche d'intégration ou n'est pas en
#     phase spec ou implement ; quand le nom court est pris par une branche de lot
#     (locale ou distante), une branche de suivi ou un dossier de chantier d'une
#     autre date ; quand la commande d'ouverture de PR ou la déclaration de PR en
#     brouillon manque ;
#   - dossier temporaire impossible à créer, lecture ou extraction de la base en
#     échec : refus code 4 nommé, avec l'étape et la première ligne de son erreur
#     bornée à 200 caractères, dossier temporaire supprimé ; une branche qui versionne
#     les noms de l'archive et du sous-dossier d'extraction est copiée sans refus ;
#   - dans tous les cas, ni fichier, ni branche, ni dossier de travail créés, et le
#     dossier temporaire de la commande est supprimé ;
#   - usage invalide : code 2.
# Dépôt d'essai temporaire, avec un dépôt distant nu et un faux cockpit AI Debate :
# aucune sonde n'appelle un vrai fournisseur.

set -euo pipefail
unset AI_CONTEXT_DEV_UNATTENDED AI_CONTEXT_CONFIG_FILE AI_CONTEXT_FULL_TEST_CMD AI_CONTEXT_DOCS_ROOT
unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-launch-test.XXXXXX")"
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
  if [[ "$haystack" == *"$needle"* ]]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu (extrait) : $needle"
    printf '%s\n' "$haystack" | sed 's/^/      | /' | sed -n '1,30p'
    fail_mark
  fi
}
absent() {
  local label="$1" needle="$2" haystack="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label (présent : $needle)"
    fail_mark
  fi
}

# ── Dépôt d'essai ───────────────────────────────────────────────────────────
proj="$tmp/proj"
origin="$tmp/origin.git"
cmdtmp="$tmp/cmdtmp"   # TMPDIR de la commande : doit rester vide
mkdir -p "$proj/.ai/project" "$proj/.docs/features/core" "$tmp/cockpit/bin" "$cmdtmp"
cp -R "$source_root/.ai/scripts" "$proj/.ai/scripts"
printf 'docs_root: ".docs"\n' > "$proj/.ai/config.yml"
write_config() {
  # $1 : lignes de la section delivery (vide = section absente)
  {
    printf 'debate:\n  cockpit_path: "%s"\n  review_standard:\n    - codex|gpt-essai|medium\n' "$tmp/cockpit"
    printf 'quality:\n  full_test_cmd: "true"\n'
    if [[ -n "$1" ]]; then printf 'delivery:\n%b' "$1"; fi
  } > "$proj/.ai/project/config.yml"
}
FULL_DELIVERY='  pr_create_cmd: "true"\n  pr_draft: true\n'
write_config "$FULL_DELIVERY"

cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
if [[ "${1:-}" == "contract-version" ]]; then printf 'ai-debate-contract 1\n'; exit 0; fi
printf 'PROBE claude: ok 0.1s\nPROBE codex: ok 0.1s\n'
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"

feature() {
  # $1 : id, $2 : phase, $3 : 1 = fiche complète, 0 = sections manquantes
  local f="$proj/.docs/features/core/$1.md"
  cat > "$f" <<EOF
---
id: $1
scope: core
title: Fiche d'essai $1
status: active
type: feature
depends_on: []
touches: []
doc:
  level: standard
progress:
  phase: $2
---

# Fiche d'essai $1

## Résumé
Fiche d'essai du lancement d'un chantier.
EOF
  if [[ "$3" == "1" ]]; then
    cat >> "$f" <<'EOF'

## Objectif
Servir de fiche de chantier dans le test du lancement.

## Périmètre
Inclus : le dépôt d'essai. Hors périmètre : le reste.

## Invariants
Le dépôt d'essai est temporaire.

## Décisions
Aucune décision propre.

## Comportement attendu
Le lancement accepte cette fiche.

## Contrats
Commande : bash .ai/scripts/aic.sh dev launch.

## Validation
Test unitaire test-dev-launch.sh.

## Historique / décisions
Créée par le test.
EOF
  fi
}
feature demo implement 1
feature cadree spec 1
feature partielle implement 0
feature terminee done 1

git init -q -b main "$proj"
git -C "$proj" config user.email essai@example.invalid
git -C "$proj" config user.name essai
git -C "$proj" add -A
git -C "$proj" commit -q -m "base d'essai"
git init -q --bare "$origin"
git -C "$proj" remote add origin "$origin"
git -C "$proj" push -q origin main
git -C "$proj" fetch -q origin

# Contrôle préalable : la fiche complète passe le contrôle strict, la partielle non.
if ! ( cd "$proj" && bash .ai/scripts/check-feature-docs.sh --strict core/demo ) >/dev/null 2>&1; then
  echo "  ✗ montage : core/demo devrait passer le contrôle strict"
  ( cd "$proj" && bash .ai/scripts/check-feature-docs.sh --strict core/demo ) 2>&1 | tail -5
  exit 1
fi

snapshot() {
  (
    cd "$proj"
    git for-each-ref --format='%(refname) %(objectname)'
    git worktree list --porcelain
    git status --porcelain --untracked-files=all --ignored
    find . -path ./.git -prune -o -print | LC_ALL=C sort
    git -C "$origin" for-each-ref --format='%(refname) %(objectname)'
    ls -A "$cmdtmp"
  )
}
launch() { ( cd "$proj" && TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev launch "$@" 2>&1 ); }
launch_on() { ( cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev launch "$@" 2>&1 ); }
# Rang de la première ligne qui contient $1 (0 si absente).
line_of() { printf '%s\n' "$2" | grep -n -F -m1 -- "$1" | cut -d: -f1 || true; }

# yq v4 est une condition du lancement (décision 6 de la fiche) : sans lui sur ce poste, les
# cas qui attendent un succès sont sautés et annoncés ; le refus sans yq est testé à l'étape 10.
if command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -E '(^| )v?4\.' >/dev/null; then YQ4=1; else
  YQ4=0; echo "  · yq v4 absent de ce poste : les cas de lancement réussi sont sautés"; fi
ok_if_yq() { if [[ "$YQ4" == 1 ]]; then check "$1" "0" "$2"; else check "$1 (sans yq v4 : refus attendu)" "4" "$2"; fi; }

today="$(date +%F)"
BANNER="MODE SANS VALIDATION HUMAINE ACTIF (AI_CONTEXT_DEV_UNATTENDED=1)"

echo "[1/10] option éteinte : refus, aucune annonce, rien de créé"
before="$(snapshot)"
for value in "" "0" "true"; do
  rc=0
  if [[ -z "$value" ]]; then out="$(launch export-abonnes core/demo)" || rc=$?
  else out="$(AI_CONTEXT_DEV_UNATTENDED="$value" launch export-abonnes core/demo)" || rc=$?; fi
  check "valeur « $value » : code 3" "3" "$rc"
  contains "valeur « $value » : nomme la condition" "AI_CONTEXT_DEV_UNATTENDED=1" "$out"
  contains "valeur « $value » : nomme la fiche" "workflow/aic-dev-chantier-autonome" "$out"
  absent "valeur « $value » : mode non annoncé" "MODE SANS VALIDATION" "$out"
done
check "option éteinte : rien de créé" "$before" "$(snapshot)"

echo "[2/10] option allumée, conditions réunies"
before="$(snapshot)"
rc=0; out="$(launch_on export-abonnes core/demo core/cadree)" || rc=$?
ok_if_yq "code 0" "$rc"
if [[ "$YQ4" == 1 ]]; then contains "yq v4 présent" "- yq v4 : OK" "$out"; fi
contains "mode annoncé" "$BANNER" "$out"
contains "identifiant du chantier" "- chantier : $today-export-abonnes" "$out"
contains "branche de suivi" "- branche de suivi : aic/batch-$today-export-abonnes" "$out"
contains "fiche en phase implement acceptée" "- fiche core/demo : OK" "$out"
contains "fiche en phase spec acceptée" "- fiche core/cadree : OK" "$out"
contains "PR en brouillon déclarée" "- PR en brouillon : OK" "$out"
contains "agent disponible" "- agent disponible : OK" "$out"
check "annonce du mode en tête, avant l'identifiant" "1" \
  "$([[ "$(line_of "$BANNER" "$out")" -lt "$(line_of '- chantier :' "$out")" ]] && echo 1 || echo 0)"
check "identifiant et branche avant la première condition" "1" \
  "$([[ "$(line_of '- branche de suivi :' "$out")" -lt "$(line_of '- yq v4 :' "$out")" ]] && echo 1 || echo 0)"
check "succès : rien de créé" "$before" "$(snapshot)"

echo "[3/10] fiche qui ne passe pas le contrôle strict"
before="$(snapshot)"
rc=0; out="$(launch_on export-abonnes core/demo core/partielle)" || rc=$?
check "code 4" "4" "$rc"
contains "nomme la fiche et la condition" "- fiche core/partielle : REFUS — contrôle strict en échec" "$out"
contains "refus final" "Lancement refusé : 1 condition(s) non réunie(s)" "$out"
contains "renvoi au contrat" "« Conditions d'activation » de la fiche workflow/aic-dev-chantier-autonome" "$out"
check "mode annoncé avant le refus" "1" \
  "$([[ "$(line_of "$BANNER" "$out")" -lt "$(line_of 'REFUS' "$out")" ]] && echo 1 || echo 0)"
check "refus strict : rien de créé" "$before" "$(snapshot)"

echo "[4/10] fiche absente de la branche d'intégration, fiche terminée"
feature locale implement 1
before="$(snapshot)"
rc=0; out="$(launch_on export-abonnes core/locale)" || rc=$?
check "fiche seulement locale : code 4" "4" "$rc"
contains "fiche seulement locale : nommée" "- fiche core/locale : REFUS — absente de origin/main" "$out"
check "fiche seulement locale : rien de créé" "$before" "$(snapshot)"
rm -f "$proj/.docs/features/core/locale.md"
rc=0; out="$(launch_on export-abonnes core/terminee)" || rc=$?
check "fiche en phase done : code 4" "4" "$rc"
contains "fiche en phase done : nommée" "- fiche core/terminee : REFUS — phase « done »" "$out"

echo "[5/10] nom court pris par une branche de lot"
git -C "$proj" branch aic/core-export-abonnes-02
before="$(snapshot)"
rc=0; out="$(launch_on export-abonnes core/demo)" || rc=$?
check "branche de lot locale : code 4" "4" "$rc"
contains "branche de lot locale : nommée" "branche de lot heads/aic/core-export-abonnes-02" "$out"
contains "branche de lot locale : condition nommée" "- nom court libre : REFUS" "$out"
check "branche de lot locale : rien de créé" "$before" "$(snapshot)"
git -C "$proj" push -q origin aic/core-export-abonnes-02
git -C "$proj" branch -q -D aic/core-export-abonnes-02
git -C "$proj" fetch -q origin
rc=0; out="$(launch_on export-abonnes core/demo)" || rc=$?
check "branche de lot distante : code 4" "4" "$rc"
contains "branche de lot distante : nommée" "branche de lot remotes/origin/aic/core-export-abonnes-02" "$out"
rc=0; out="$(launch_on autre-chantier core/demo)" || rc=$?
ok_if_yq "autre nom court : accepté malgré la branche de lot" "$rc"

echo "[6/10] nom court pris par une branche de suivi ou un dossier d'une autre date"
git -C "$proj" branch aic/batch-2020-01-01-suivi-pris
rc=0; out="$(launch_on suivi-pris core/demo)" || rc=$?
check "branche de suivi d'une autre date : code 4" "4" "$rc"
contains "branche de suivi : nommée" "branche de suivi heads/aic/batch-2020-01-01-suivi-pris" "$out"
git -C "$proj" branch -q -D aic/batch-2020-01-01-suivi-pris
mkdir -p "$proj/.docs/batches/2020-01-01-dossier-pris"
rc=0; out="$(launch_on dossier-pris core/demo)" || rc=$?
check "dossier d'une autre date : code 4" "4" "$rc"
contains "dossier : nommé" "dossier .docs/batches/2020-01-01-dossier-pris" "$out"
rm -rf "$proj/.docs/batches"

echo "[7/10] commande d'ouverture de PR et PR en brouillon"
write_config '  pr_create_cmd: "true"\n'
before="$(snapshot)"
rc=0; out="$(launch_on export-pr core/demo)" || rc=$?
check "brouillon non déclaré : code 4" "4" "$rc"
contains "brouillon non déclaré : condition nommée" "- PR en brouillon : REFUS — delivery.pr_draft vaut « absent »" "$out"
check "brouillon non déclaré : rien de créé" "$before" "$(snapshot)"
write_config '  pr_draft: true\n'
rc=0; out="$(launch_on export-pr core/demo)" || rc=$?
check "commande de PR absente : code 4" "4" "$rc"
contains "commande de PR absente : condition nommée" "- commande d'ouverture de PR : REFUS — delivery.pr_create_cmd absente" "$out"
write_config "$FULL_DELIVERY"

echo "[8/10] usage invalide"
for args in "" "export-abonnes" "Export core/demo" "export-abonnes core" "export-abonnes core/demo --inconnue"; do
  rc=0
  # shellcheck disable=SC2086
  out="$(launch_on $args)" || rc=$?
  check "arguments « $args » : code 2" "2" "$rc"
done
rc=0; out="$(launch --help)" || rc=$?
check "--help : code 0 sans l'option" "0" "$rc"
contains "--help : codes documentés" "Codes : 0 conditions réunies ; 2 usage invalide ; 3 option éteinte" "$out"
check "dossier temporaire de la commande vide" "" "$(ls -A "$cmdtmp")"

echo "[9/10] dossier temporaire impossible à créer ou extraction en échec"
before="$(snapshot)"
rc=0; out="$(cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$tmp/inexistant" bash .ai/scripts/aic.sh dev launch export-tmp core/demo 2>&1)" || rc=$?
check "création impossible : code 4" "4" "$rc"
contains "création impossible : condition nommée" "- fiche core/demo : REFUS — contrôle strict impossible : copie de origin/main non créée" "$out"
contains "création impossible : autres conditions examinées" "- nom court libre : OK" "$out"
check "création impossible : rien de créé" "$before" "$(snapshot)"
contains "création impossible : étape et erreur de mktemp gardées" "(${tmp}/inexistant) : création du dossier (mktemp) en échec : mktemp:" "$out"
contains "création impossible : dossier visé cité par mktemp" "inexistant/aic-dev-launch." "$out"
mkdir -p "$tmp/fausse-tar"
cat > "$tmp/fausse-tar/tar" <<'FAKE'
#!/bin/bash
# Extraction partielle puis échec : écrit un fichier dans le dossier cible.
cat > /dev/null
printf 'tar: faux echec %s FIN\nseconde ligne\n' "$(printf 'x%.0s' $(seq 1 250))" >&2
while [[ $# -gt 0 ]]; do
  if [[ "$1" == "-C" ]]; then : > "$2/extrait-partiel"; fi
  shift
done
exit 1
FAKE
chmod +x "$tmp/fausse-tar/tar"
rc=0; out="$(cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" PATH="$tmp/fausse-tar:$PATH" bash .ai/scripts/aic.sh dev launch export-tmp core/demo 2>&1)" || rc=$?
check "extraction en échec : code 4" "4" "$rc"
contains "extraction en échec : condition nommée" "- fiche core/demo : REFUS — contrôle strict impossible : copie de origin/main non créée" "$out"
check "extraction en échec : dossier temporaire supprimé" "" "$(ls -A "$cmdtmp")"
check "extraction en échec : rien de créé" "$before" "$(snapshot)"
contains "extraction en échec : étape et erreur de tar gardées" "copie de origin/main non créée dans le dossier temporaire ($cmdtmp) : extraction (tar) en échec : tar: faux echec xxx" "$out"
absent "extraction en échec : erreur bornée à 200 caractères" "FIN" "$out"
absent "extraction en échec : première ligne seulement" "seconde ligne" "$out"
mkdir -p "$tmp/faux-git"
vrai_git="$(type -P git)"
cat > "$tmp/faux-git/git" <<FAKE
#!/bin/bash
# Lecture de la branche en échec : seul « git archive » échoue, le reste passe au vrai git.
if [[ "\${1:-}" == "archive" ]]; then echo "fatal: fausse lecture de branche" >&2; exit 128; fi
exec "$vrai_git" "\$@"
FAKE
chmod +x "$tmp/faux-git/git"
rc=0; out="$(cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" PATH="$tmp/faux-git:$PATH" bash .ai/scripts/aic.sh dev launch export-tmp core/demo 2>&1)" || rc=$?
check "lecture de la branche en échec : code 4" "4" "$rc"
contains "lecture de la branche en échec : étape et erreur de git gardées" "copie de origin/main non créée dans le dossier temporaire ($cmdtmp) : lecture de la branche (git archive) en échec : fatal: fausse lecture de branche" "$out"
check "lecture de la branche en échec : dossier temporaire supprimé" "" "$(ls -A "$cmdtmp")"
check "lecture de la branche en échec : rien de créé" "$before" "$(snapshot)"
# Garde : une branche d'intégration qui versionne à sa racine des entrées portant le
# nom de l'archive ou du sous-dossier d'extraction est copiée sans collision.
# Branche construite sans toucher à la copie de travail, supprimée ensuite.
sentinelle="$(printf 'sentinelle\n' | git -C "$proj" hash-object -w --stdin)"
export GIT_INDEX_FILE="$tmp/index-garde"
git -C "$proj" read-tree origin/main
for entree in .aic-dev-launch-base.tar base.tar copie; do
  git -C "$proj" update-index --add --cacheinfo "100644,$sentinelle,$entree/sentinelle"
done
arbre_garde="$(git -C "$proj" write-tree)"
unset GIT_INDEX_FILE
commit_garde="$(git -C "$proj" commit-tree "$arbre_garde" -p origin/main -m "garde archive")"
git -C "$proj" push -q origin "$commit_garde:refs/heads/garde-archive"
git -C "$proj" fetch -q origin
rc=0; out="$(launch_on export-tmp core/demo --base=garde-archive)" || rc=$?
absent "noms de l'archive versionnés : pas de refus à l'étape de copie" "non créée dans le dossier temporaire" "$out"
contains "noms de l'archive versionnés : contrôle strict sur la fiche" "- fiche core/demo : OK" "$out"
check "noms de l'archive versionnés : dossier temporaire supprimé" "" "$(ls -A "$cmdtmp")"
git -C "$proj" push -q origin --delete garde-archive
git -C "$proj" update-ref -d refs/remotes/origin/garde-archive
check "noms de l'archive versionnés : branche de garde retirée" "$before" "$(snapshot)"

echo "[10/10] yq absent ou d'une autre version que la 4 : condition nommée, code 4, rien de créé"
# PATH réduit : chaque dossier qui contient yq est remplacé par une copie en liens symboliques, sans yq.
sans_yq_path() {
  local d out="" i=0 dir e
  local IFS=:
  for d in $PATH; do
    [[ -n "$d" ]] || continue
    if [[ -x "$d/yq" || -x "$d/yq.exe" ]]; then
      i=$((i + 1)); dir="$tmp/sans-yq-$i"; mkdir -p "$dir"
      for e in "$d"/*; do case "${e##*/}" in yq|yq.exe) ;; *) link_tool "$e" "$dir" 2>/dev/null || true ;; esac; done
      out="$out${out:+:}$dir"
    else out="$out${out:+:}$d"; fi
  done
  printf '%s\n' "$out"
}
SANS_YQ="$(sans_yq_path)"
check "yq masqué par le PATH réduit" "absent" "$(PATH="$SANS_YQ" command -v yq >/dev/null 2>&1 && echo présent || echo absent)"
before="$(snapshot)"
rc=0; out="$(cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" PATH="$SANS_YQ" bash .ai/scripts/aic.sh dev launch sans-yq core/demo 2>&1)" || rc=$?
check "yq absent : code 4" "4" "$rc"
contains "yq absent : condition nommée" "- yq v4 : REFUS — yq absent du PATH" "$out"
contains "yq absent : autres conditions examinées" "- nom court libre : OK" "$out"
contains "yq absent : rien de créé annoncé" "Rien n'a été créé" "$out"
check "yq absent : rien de créé" "$before" "$(snapshot)"
mkdir -p "$tmp/yq-python"
printf '#!/bin/sh\necho "yq 3.4.3"\n' > "$tmp/yq-python/yq"; chmod +x "$tmp/yq-python/yq"
rc=0; out="$(cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" PATH="$tmp/yq-python:$SANS_YQ" bash .ai/scripts/aic.sh dev launch sans-yq core/demo 2>&1)" || rc=$?
check "yq d'une autre version : code 4" "4" "$rc"
contains "yq d'une autre version : condition nommée" "- yq v4 : REFUS — le yq du PATH n'est pas yq v4 (« yq 3.4.3 »)" "$out"
check "yq d'une autre version : rien de créé" "$before" "$(snapshot)"
rc=0; out="$(cd "$proj" && TMPDIR="$cmdtmp" PATH="$SANS_YQ" bash .ai/scripts/aic.sh dev launch sans-yq core/demo 2>&1)" || rc=$?
check "option éteinte sans yq : code 3, rien ne change" "3" "$rc"
absent "option éteinte sans yq : yq non mentionné" "yq v4" "$out"

if [[ -s "$failures" ]]; then
  echo "test-dev-launch : $(wc -l < "$failures" | tr -d ' ') échec(s)"
  exit 1
fi
echo "test-dev-launch : OK"
