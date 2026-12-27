#!/bin/bash
# test-dev-batch.sh — planification d'un chantier autonome, `aic.sh dev plan` et ses
# contrôles (workflow/aic-dev-chantier-autonome, lot 4 ; dev-batch.sh) :
#   - annonce des périmètres secondaires (`secondary_scopes`) lue et contrôlée, aussi par
#     `aic.sh dev launch` ;
#   - éléments à couvrir d'une fiche à puces et d'une fiche en prose ;
#   - un exemple complet de fichier de lot pour chacun des sept états, conforme au tableau
#     des clés, et les refus du validateur ;
#   - plan en losange refusé (cycle, dépendance inconnue et auto-dépendance aussi), chaîne
#     avec dépendance redondante acceptée ;
#   - élément de fiche sans lot refusé, élément inconnu et lot d'une autre fiche refusés ;
#   - fiche à deux périmètres annoncés : au moins un lot par périmètre ;
#   - création nominale : branche de suivi poussée qui ne contient que le dossier du chantier,
#     fichiers de lot à l'état planned conformes, PR de suivi ouverte une fois en brouillon ;
#   - refus et option éteinte : rien de créé, aucune PR ; échec de la PR ou commit refusé par un
#     hook : blocage, code 5, dossier de travail et diagnostics conservés ;
#   - titre avec antislash refusé ; dossier temporaire dont le chemin contient des espaces ;
#   - fichier de lot : syntaxe jugée par yq v4, obligatoire option allumée (décision 6 de la
#     fiche) ; refus nommé sans yq (PATH réduit) ou avec un yq d'une autre version ; YAML refusé
#     par yq (cas des preuves de revue) ; clé répétée, frontmatter non refermé, octet nul, une
#     seule marque de document, caractères interdits ; valeur lue différemment par yq et par le
#     lecteur commun refusée (échappement, ancre, étiquette, bloc) ; commentaires acceptés ;
#     liste en bloc coupée par un commentaire lue jusqu'au bout ;
#   - hooks git du modèle actifs dans le dépôt d'essai pendant la création.
# Dépôt d'essai temporaire, dépôt distant nu, faux cockpit et fausse commande de PR.

set -euo pipefail
unset AI_CONTEXT_DEV_UNATTENDED AI_CONTEXT_CONFIG_FILE AI_CONTEXT_FULL_TEST_CMD AI_CONTEXT_DOCS_ROOT
unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
# yq v4 est obligatoire option allumée : `dev launch` (donc `dev plan`) et `dev check-lot` refusent
# sans lui. Sans yq v4 sur ce poste, le test est sauté et annoncé (même usage que
# test-context-config-keys.sh) ; la CI installe yq v4 sur ses trois systèmes.
if ! { command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -E '(^| )v?4\.' >/dev/null; }; then
  echo "⏭️  test-dev-batch SKIP (yq v4 absent : obligatoire pour le chantier autonome)"; exit 0
fi
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-batch-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failures="$tmp/failures"
: > "$failures"
fail_mark() { echo x >> "$failures"; }
check() {
  if [[ "$3" == "$2" ]]; then echo "  ✓ $1"; else
    echo "  ✗ $1"; echo "      attendu : $2"; echo "      obtenu  : $3"; fail_mark; fi
}
contains() {
  if [[ "$3" == *"$2"* ]]; then echo "  ✓ $1"; else
    echo "  ✗ $1"; echo "      attendu (extrait) : $2"; printf '%s\n' "$3" | sed 's/^/      | /' | sed -n '1,30p'; fail_mark; fi
}
same() {
  if [[ "$3" == "$2" ]]; then echo "  ✓ $1"; else
    echo "  ✗ $1"; diff <(printf '%s\n' "$2") <(printf '%s\n' "$3") | sed 's/^/      /' | sed -n '1,20p'; fail_mark; fi
}
absent() {
  if [[ "$3" != *"$2"* ]]; then echo "  ✓ $1"; else echo "  ✗ $1 (présent : $2)"; fail_mark; fi
}

# ─── check-lot sous Bash 3.2 : sorties volumineuses lues lentement ───
# Avec le Bash 3.2 de macOS, une boucle nourrie par `< <(…)` qui écrit sur la sortie standard,
# elle-même ou par une fonction (`lot_refuse`), pendant que son processus enfant se termine voit
# son écriture interrompue (« Interrupted system call ») : erreur parasite, ligne parfois perdue.
# check_lot_file lit toute l'entrée avant d'écrire. Rouge sur l'ancien code : caractères refusés
# (cale qui attend après awk, lecteur qui attend puis lit tout) et revues exigées (lecteur lent et
# régulier). Ailleurs que sous un /bin/bash 3.2 avec perl, le scénario est sauté et annoncé.
if [[ -x /bin/bash ]] && command -v perl >/dev/null 2>&1 \
  && [[ "$(/bin/bash -c 'echo "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"')" == 3.2 ]]; then
  b32="$tmp/bash32"; mkdir -p "$b32/bin"
  # Cale : le vrai awk, appelé par son chemin complet, puis une attente avant de finir.
  printf '#!/bin/sh\n"%s" "$@"\nrc=$?\nsleep 0.5\nexit $rc\n' "$(type -P awk)" > "$b32/bin/awk"
  chmod +x "$b32/bin/awk"
  { printf -- '---\nid: b32-01\n'; for i in {1..600}; do printf '# commentaire \302\200 %s\n' "$i"; done
    printf -- '---\n'; } > "$b32/car-01.md"
  b32_long="$(printf 'X%.0s' {1..200})"
  { printf -- '---\nid: b32-02\nrequired_reviews:\n'; for i in {1..600}; do printf '  - %s%s\n' "$b32_long" "$i"; done
    printf -- '---\n'; } > "$b32/rev-02.md"
  # run32 <fichier> <lecteur perl> <PATH> — check-lot sous /bin/bash, sortie lue par le lecteur.
  run32() {
    { PATH="$3" /bin/bash "$source_root/.ai/scripts/dev-batch.sh" check-lot "$1" 2>"$b32/err" || true; } \
      | perl -e "$2" > "$b32/out"
  }
  run32 "$b32/car-01.md" 'select(undef, undef, undef, 1.5); print while <STDIN>' "$b32/bin:$PATH"
  check "check-lot sous Bash 3.2, 600 caractères refusés, sortie lue tard : 600 refus" \
    "600" "$(grep -c 'LOT: REFUS .*commentaires compris' "$b32/out" || true)"
  absent "check-lot sous Bash 3.2, caractères refusés : aucune écriture interrompue" \
    "Interrupted system call" "$(cat "$b32/err")"
  run32 "$b32/rev-02.md" \
    'select(undef, undef, undef, 0.3); while (sysread(STDIN, $b, 1024)) { print $b; select(undef, undef, undef, 0.005) }' "$PATH"
  check "check-lot sous Bash 3.2, 600 types de revue refusés, lecteur lent : 600 refus" \
    "600" "$(grep -c 'hors de la forme' "$b32/out" || true)"
  absent "check-lot sous Bash 3.2, revues exigées : aucune écriture interrompue" \
    "Interrupted system call" "$(cat "$b32/err")"
else
  echo "  ⏭️  check-lot sous Bash 3.2 : scénario sauté (/bin/bash absent ou autre que 3.2, ou perl absent)"
fi

# ── Dépôt d'essai ───────────────────────────────────────────────────────────
proj="$tmp/proj"; origin="$tmp/origin.git"; cmdtmp="$tmp/cmdtmp"
export FAKE_PR_LOG="$tmp/pr.log" FAKE_PR_SCRIPT="$tmp/fake-pr.sh"
mkdir -p "$proj/.ai/project" "$proj/.docs/features/core" "$tmp/cockpit/bin" "$cmdtmp"
: > "$FAKE_PR_LOG"
cp -R "$source_root/.ai/scripts" "$proj/.ai/scripts"
# .ai/.gitignore du modèle : les caches écrits par les hooks restent ignorés, comme dans un projet.
cp "$source_root/.ai/.gitignore" "$proj/.ai/.gitignore"
printf 'docs_root: ".docs"\n' > "$proj/.ai/config.yml"
cat > "$proj/.ai/project/config.yml" <<EOF
debate:
  cockpit_path: "$tmp/cockpit"
  review_standard:
    - codex|gpt-essai|medium
quality:
  full_test_cmd: "true"
delivery:
  pr_create_cmd: 'bash "\$FAKE_PR_SCRIPT"'
  pr_draft: true
EOF
cat > "$tmp/cockpit/bin/ai-debate" <<'FAKE'
#!/bin/bash
if [[ "${1:-}" == "contract-version" ]]; then printf 'ai-debate-contract 1\n'; exit 0; fi
printf 'PROBE claude: ok 0.1s\nPROBE codex: ok 0.1s\n'
FAKE
cat > "$FAKE_PR_SCRIPT" <<'FAKE'
#!/bin/bash
printf 'draft=%s branch=%s base=%s title=%s body=%s\n' "${AIC_PR_DRAFT:-}" "$AIC_PR_BRANCH" "$AIC_PR_BASE" \
  "$AIC_PR_TITLE" "$(test -s "$AIC_PR_BODY_FILE" && echo oui)" >> "$FAKE_PR_LOG"
[[ "${FAKE_PR_RC:-0}" -eq 0 ]] || { echo "refus simulé de l'hébergeur" >&2; exit "$FAKE_PR_RC"; }
echo "https://example.invalid/pr/1"
FAKE
chmod +x "$tmp/cockpit/bin/ai-debate"

feature() {
  # $1 : id ; $2 : lignes de frontmatter en plus ; $3 : corps des sections attendu/validation
  cat > "$proj/.docs/features/core/$1.md" <<EOF
---
id: $1
scope: core
title: Fiche d'essai $1
status: active
type: feature
depends_on: []
touches: []
external_refs:
  knowledge_none: "fiche d'essai, aucune règle métier"
$2doc:
  level: standard
progress:
  phase: implement
---

# Fiche d'essai $1

## Résumé
Fiche d'essai de la planification d'un chantier.

## Objectif
Servir de fiche de chantier dans le test de la planification.

## Périmètre
Inclus : le dépôt d'essai. Hors périmètre : le reste.

## Invariants
Le dépôt d'essai est temporaire.

## Décisions
Aucune décision propre.

$3

## Contrats
Commande : bash .ai/scripts/aic.sh dev plan.

## Historique / décisions
Créée par le test.
EOF
}
PROSE='## Comportement attendu
Le chantier se planifie.
Suite du même paragraphe.

Un second comportement, en prose.

## Validation
Test unitaire test-dev-batch.sh.'
BULLETS='## Comportement attendu
- côté core : le calcul ;
  suite de la puce.
- côté front : l'"'"'écran.

## Validation

Par périmètre :

- core : test unitaire ;
- front : test d'"'"'écran.'
feature demo "" "$PROSE"
feature double "secondary_scopes:
  - front
" "$BULLETS"
feature flux "secondary_scopes: [front, back]
" "$PROSE"
feature mauvaise "secondary_scopes:
  - core
" "$PROSE"
# Ligne de commentaire au milieu d'une liste en bloc : la liste continue après elle.
feature commentee "secondary_scopes:
  - front
  # commentaire au milieu de la liste
  - back
" "$PROSE"
feature repetee "secondary_scopes:
  - front
  # commentaire au milieu de la liste
  - core
" "$PROSE"
# Marqueurs de liste « + » et « 1) » : une puce par élément.
feature marqueurs "" '## Comportement attendu
+ Premier comportement
+ Second comportement

## Validation
1) Test unitaire ;
2) Revue.'
# Passe 8 : puces de premier niveau indentées d'un à trois espaces ou suivies d'une tabulation ;
# puces imbriquées ignorées.
feature indentees "" "## Comportement attendu
 - Premier
 - Second
+$(printf '\t')Troisième
+$(printf '\t')Quatrième

- Cinquième
  - imbriquée
    - plus loin
1) Sixième
   2) imbriquée

## Validation
Paragraphe."
# Passe 9 : tabulation après le marqueur (texte en colonne 4, comme en CommonMark) suivie d'une
# puce indentée de deux espaces, qui reste de premier niveau ; témoin imbriqué à quatre espaces.
feature tabulee "" "## Comportement attendu
+$(printf '\t')Premier
    + imbriquée
  + Second

## Validation
Paragraphe."

git init -q -b main "$proj"
# Hooks git du modèle actifs : le commit de la branche de suivi passe par eux (aucun contournement).
cp -R "$source_root/.githooks" "$proj/.githooks"
git -C "$proj" config core.hooksPath .githooks
git -C "$proj" config user.email essai@example.invalid
git -C "$proj" config user.name essai
git -C "$proj" add -A
git -C "$proj" commit -q -m "chore: base d'essai" >/dev/null 2>&1
git init -q --bare "$origin"
git -C "$proj" remote add origin "$origin"
git -C "$proj" push -q origin main
git -C "$proj" fetch -q origin

for f in demo double; do
  if ! ( cd "$proj" && bash .ai/scripts/check-feature-docs.sh --strict "core/$f" && bash .ai/scripts/check-features.sh --no-write ) >/dev/null 2>&1; then
    echo "  ✗ montage : core/$f devrait passer check-feature-docs --strict et check-features"
    ( cd "$proj" && bash .ai/scripts/check-features.sh --no-write ) 2>&1 | tail -5
    exit 1
  fi
done

dev() { ( cd "$proj" && TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev "$@" 2>&1 ); }
dev_on() { ( cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev "$@" 2>&1 ); }
snapshot() {
  ( cd "$proj"
    git for-each-ref --format='%(refname) %(objectname)'
    git worktree list --porcelain
    git status --porcelain --untracked-files=all --ignored
    find . -path ./.git -prune -o -print | LC_ALL=C sort
    git -C "$origin" for-each-ref --format='%(refname) %(objectname)'
    ls -A "$cmdtmp" )
}
plan_file() {
  # $1 : nom ; $2 : lignes du tableau des lots ; $3 : lignes du tableau de couverture
  printf '# Plan\n\n## Lots\n\n| Lot | Périmètre | Fiche | Dépend de | Titre |\n|---|---|---|---|---|\n%b\n## Couverture\n\n| Élément | Lots |\n|---|---|\n%b' "$2" "$3" > "$tmp/$1.md"
  printf '%s\n' "$tmp/$1.md"
}
COV_DEMO='| core/demo#attendu-1 | 01 |\n| core/demo#attendu-2 | 01 |\n| core/demo#validation-1 | 01 |\n'

echo "[1/16] annonce des périmètres secondaires"
check "sans secondary_scopes : périmètre principal seul" "core" "$(dev scopes .docs/features/core/demo.md)"
check "liste en bloc" "core,front" "$(dev scopes .docs/features/core/double.md | paste -sd, -)"
check "liste en flux" "core,front,back" "$(dev scopes .docs/features/core/flux.md | paste -sd, -)"
rc=0; out="$(dev scopes .docs/features/core/mauvaise.md)" || rc=$?
check "périmètre principal répété : code 4" "4" "$rc"
contains "périmètre principal répété : motif" "« core » répété ou égal au périmètre principal" "$out"
printf -- '---\nscope: core\nsecondary_scopes: []\n---\n' > "$tmp/vide.md"
rc=0; out="$(dev scopes "$tmp/vide.md")" || rc=$?
check "liste vide : code 4" "4" "$rc"
printf -- '---\nscope: core\nsecondary_scopes:\n  - Front\n---\n' > "$tmp/forme.md"
rc=0; out="$(dev scopes "$tmp/forme.md")" || rc=$?
check "périmètre mal formé : code 4" "4" "$rc"
printf -- '---\nscope: core # périmètre principal\nsecondary_scopes: [front] # annoncé\n---\n' > "$tmp/commente.md"
check "commentaires de fin de ligne retirés (lecteur commun)" "core,front" "$(dev scopes "$tmp/commente.md" | paste -sd, -)"
printf -- '---\nscope: core\nsecondary_scopes: [front]\nsecondary_scopes: [back]\n---\n' > "$tmp/double-cle.md"
rc=0; out="$(dev scopes "$tmp/double-cle.md")" || rc=$?
check "secondary_scopes répétée : code 4" "4" "$rc"
check "liste en bloc coupée par un commentaire : lue jusqu'au bout" "core,front,back" "$(dev scopes .docs/features/core/commentee.md | paste -sd, -)"
rc=0; out="$(dev scopes .docs/features/core/repetee.md)" || rc=$?
check "périmètre principal répété après un commentaire : code 4" "4" "$rc"
contains "périmètre principal répété après un commentaire : motif" "« core » répété ou égal au périmètre principal" "$out"
rc=0; out="$(dev_on launch export-essai core/mauvaise)" || rc=$?
check "dev launch : annonce invalide refusée, code 4" "4" "$rc"
contains "dev launch : fiche et condition nommées" "- fiche core/mauvaise : REFUS — annonce des périmètres invalide" "$out"
out="$(dev_on launch export-essai core/double)" || true
contains "dev launch : périmètres annoncés affichés" "périmètres annoncés core, front" "$out"

echo "[2/16] éléments à couvrir"
check "fiche en prose : un élément par paragraphe" \
  "core/demo#attendu-1|core/demo#attendu-2|core/demo#validation-1" \
  "$(dev elements core/demo | cut -f1 | paste -sd'|' -)"
check "fiche à puces : une par puce, paragraphe d'introduction ignoré" \
  "core/double#attendu-1|core/double#attendu-2|core/double#validation-1|core/double#validation-2" \
  "$(dev elements core/double | cut -f1 | paste -sd'|' -)"
check "puces « + » et « 1) » : un élément par puce" \
  "core/marqueurs#attendu-1|core/marqueurs#attendu-2|core/marqueurs#validation-1|core/marqueurs#validation-2" \
  "$(dev elements core/marqueurs | cut -f1 | paste -sd'|' -)"
p="$(plan_file marqueurs '| 01 | core | core/marqueurs | — | A |\n' '| core/marqueurs#attendu-1 | 01 |\n| core/marqueurs#validation-1 | 01 |\n| core/marqueurs#validation-2 | 01 |\n')"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "second comportement « + » sans lot : code 4" "4" "$rc"
contains "second comportement « + » sans lot : nommé" "élément de fiche sans lot : core/marqueurs#attendu-2" "$out"
check "puces indentées ou suivies d'une tabulation : un élément par puce de premier niveau" \
  "Premier|Second|Troisième|Quatrième|Cinquième|Sixième" \
  "$(dev elements core/indentees | grep '#attendu-' | cut -f2 | paste -sd'|' -)"
p="$(plan_file indentees '| 01 | core | core/indentees | — | A |\n' '| core/indentees#attendu-1 | 01 |\n| core/indentees#attendu-3 | 01 |\n| core/indentees#attendu-4 | 01 |\n| core/indentees#attendu-5 | 01 |\n| core/indentees#attendu-6 | 01 |\n| core/indentees#validation-1 | 01 |\n')"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "puce indentée sans lot : code 4" "4" "$rc"
contains "puce indentée sans lot : nommée" "élément de fiche sans lot : core/indentees#attendu-2" "$out"
check "tabulation après le marqueur puis puce à deux espaces : deux éléments, l'imbriquée ignorée" \
  "Premier|Second" "$(dev elements core/tabulee | grep '#attendu-' | cut -f2 | paste -sd'|' -)"
p="$(plan_file tabulee '| 01 | core | core/tabulee | — | A |\n' '| core/tabulee#attendu-1 | 01 |\n| core/tabulee#validation-1 | 01 |\n')"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "puce après tabulation sans lot : code 4" "4" "$rc"
contains "puce après tabulation sans lot : nommée" "élément de fiche sans lot : core/tabulee#attendu-2" "$out"
rc=0; dev elements core/inconnue >/dev/null || rc=$?
check "fiche absente de la base : code 4" "4" "$rc"

echo "[3/16] fichiers de lot : un exemple par état, refus du validateur"
lots="$tmp/lots"; mkdir -p "$lots"
lot() { printf -- '---\nid: %s\nscope: core\ntitle: "Lot d essai"\nstatus: %s\n%sfeature: core/demo\nrounds: %s\n---\n\nCorps.\n' "$1" "$2" "$3" "${4:-0}" > "$lots/$1.md"; }
lot essai-01 planned ''
lot essai-02 running 'depends_on:\n  - essai-01\ntouches:\n  - src/a.sh\nprogress:\n  phase: implement\n' 1
lot essai-03 waiting 'host: poste-essai\nworktree: /chemin/vers/essai-03\nrequested_by: essai-02\n'
lot essai-04 delivered 'outcome: to-review\npr: https://example.invalid/pr/4\ntracking_pr: https://example.invalid/pr/1\n' 3
lot essai-05 not-converged 'outcome: not-delivered\npr: https://example.invalid/pr/5\n' 8
lot essai-06 blocked 'outcome: not-delivered\nhost: poste-essai\nworktree: /chemin/vers/essai-06\n' 2
lot essai-07 not-started 'outcome: not-delivered\n'
lot essai-08 delivered 'outcome: decisions-to-validate\npr: https://example.invalid/pr/8\n'
for f in "$lots"/essai-0*.md; do printf '%b' "$(cat "$f")" > "$f"; done
rc=0; out="$(dev check-lot "$lots"/essai-0*.md)" || rc=$?
check "sept états (et deux issues de livraison) conformes : code 0" "0" "$rc"
check "huit fichiers acceptés" "8" "$(printf '%s\n' "$out" | grep -c '^LOT: ok')"
bad() { printf '%b' "$2" > "$lots/$1.md"; }
bad rejet-01 '---\nid: rejet-01\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\nowner: moi\n---\n'
bad rejet-02 '---\nid: rejet-02\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\ndepends_on: []\n---\n'
bad rejet-03 '---\nid: rejet-03\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\n---\n'
bad rejet-04 '---\nid: rejet-04\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\npr: https://example.invalid/pr/9\n---\n'
bad rejet-05 '---\nid: rejet-05\nscope: core\ntitle: "x"\nstatus: delivered\nfeature: core/demo\nrounds: 0\noutcome: not-delivered\npr: https://example.invalid/pr/9\n---\n'
bad rejet-06 '---\nid: rejet-06\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: -1\n---\n'
bad rejet-07 '---\nid: autre-07\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-08 '---\nid: rejet-08\nscope: core\ntitle: "x"\nstatus: blocked\nfeature: core/demo\nrounds: 0\noutcome: not-delivered\nhost: poste\n---\n'
bad rejet-09 '---\nid: rejet-09\nscope: core\ntitle:\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-11 '---\nid: rejet-11\nscope: core\ntitle: "Corriger C:\\\\projet"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-12 '---\nid: rejet-12\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\ntracking_pr: PR 12\n---\n'
bad rejet-10 '---\nid: rejet-10\nscope: core\ntitle: "x"\nstatus: finished\nfeature: core/demo\nrounds: 0\n---\n'
for spec in "01|hors de la liste fermée" "02|clé « depends_on » vide" "03|clé « rounds » requise absente" \
            "04|pr interdite à l'état planned" "05|outcome « not-delivered » incohérente" \
            "06|rounds « -1 »" "07|différent du nom du fichier" "08|worktree requise à l'état blocked" \
            "09|clé « title » vide" "10|status « finished » inconnu" "11|clé « title » : valeur lue différemment par yq et par le lecteur commun" \
            "12|tracking_pr « PR 12 » : adresse de la PR de suivi attendue"; do
  n="${spec%%|*}"; motif="${spec#*|}"
  rc=0; out="$(dev check-lot "$lots/rejet-$n.md")" || rc=$?
  check "refus rejet-$n : code 4" "4" "$rc"
  contains "refus rejet-$n : motif" "$motif" "$out"
done

# Lecture par le lecteur commun : commentaires de fin de ligne et lignes de commentaire acceptés.
bad commente-01 '---\nid: commente-01 # nom du fichier\nscope: core\n# ligne de commentaire\ntitle: "x" # titre\nstatus: planned # commentaire\nfeature: core/demo\nrounds: 0\ndepends_on:\n  # dépendance\n  - essai-01\n---\n'
rc=0; out="$(dev check-lot "$lots/commente-01.md")" || rc=$?
check "commentaires (fin de ligne et ligne entière) acceptés : code 0" "0" "$rc"
# YAML mal formé refusé ; une clé refusée n'est jamais signalée aussi « requise absente ».
bad rejet-12 '---\nid: rejet-12\nscope: core\ntitle: "Essai\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-13 '---\nid: rejet-13\nscope: core\ntitle: "Essai" suite\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-14 '---\nid: rejet-14\nscope: core\nscope: front\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-15 '---\nid: rejet-15\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n'
bad rejet-16 '---\nid: rejet-16\nscope: core\ntitle: "x"\nstatus:planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-17 '---\nid: rejet-17\nscope: core\ntitle: a: b\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-18 '---\nid: rejet-18\nscope: core\ntitle: [a\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-19 "---\nid: rejet-19\nscope: core\ntitle: 'Essai\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n"
for spec in "12|frontmatter YAML invalide (refusé par yq" "13|frontmatter YAML invalide (refusé par yq" \
            "14|clé « scope » répétée" "15|frontmatter non refermé" "16|frontmatter YAML invalide (refusé par yq" \
            "17|frontmatter YAML invalide (refusé par yq" "18|frontmatter YAML invalide (refusé par yq" "19|frontmatter YAML invalide (refusé par yq"; do
  n="${spec%%|*}"; motif="${spec#*|}"
  rc=0; out="$(dev check-lot "$lots/rejet-$n.md")" || rc=$?
  check "refus rejet-$n : code 4" "4" "$rc"
  contains "refus rejet-$n : motif" "$motif" "$out"
  absent "refus rejet-$n : pas de « requise absente » en cascade" "requise absente" "$out"
done

# Cas des preuves de revue (passes 3 à 7), désormais jugés par yq : guillemets simples doublés
# acceptés ; valeur nue avec « : », liste imbriquée et sous-clé de progress mal formée refusées.
bad commente-02 "---\nid: commente-02\nscope: core\ntitle: '''Essai'\nstatus: planned\nfeature: core/demo\nrounds: 0\ntouches: [src/a.sh, \"b c\", src/**]\nprogress:\n  phase: implement # phase\n---\n"
bad rejet-20 '---\nid: rejet-20\nscope: core\ntitle: 1: suite\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-21 '---\nid: rejet-21\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\ndepends_on: [essai-00, [x]\n---\n'
bad rejet-22 '---\nid: rejet-22\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\nprogress:\n  phase: [\n---\n'
bad rejet-23 '---\nid: rejet-23\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\ndepends_on:\n  - essai-01\n  - [x]\n---\n'
# Passe 4 : caractères interdits en YAML (commentaires compris), commentaire après une clé de
# bloc ou de liste (valeur absente), texte UTF-8 valide.
bad commente-03 '---\nid: commente-03\nscope: core\ntitle: "Écran déjà prêt — ✓"\nstatus: planned\nfeature: core/demo\nrounds: 0\nprogress: # suivi\n  phase: implement\ndepends_on: # dépendances\n  - essai-01\n---\n'
bad rejet-24 '---\nid: rejet-24\nscope: core\ntitle: "Essai\0033[0m"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-25 '---\nid: rejet-25\nscope: core\n# note \0001\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-26 '---\nid: rejet-26\nscope: core\ntitle: "x\0377y"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-27 '---\nid: rejet-27\nscope: core\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\nprogress: # suivi\n---\n'
# Passe 5 : octet nul réel, dans un commentaire et dans une valeur.
bad rejet-28 '---\nid: rejet-28\nscope: core\n# note\0000fin\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-29 '---\nid: rejet-29\nscope: core\ntitle: "x\0000y"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
check "rejet-28 et rejet-29 contiennent un octet nul réel" "2" "$(for f in "$lots/rejet-28.md" "$lots/rejet-29.md"; do LC_ALL=C tr -d '\000' < "$f" | cmp -s - "$f" || echo x; done | grep -c x)"
# Passe 6 : octets E2 C2 A0 82 AC (C2 A0 valide au milieu d'un faux assemblage E2 82 AC).
bad rejet-30 '---\nid: rejet-30\nscope: core\n# note \0342\0302\0240\0202\0254\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-31 '---\nid: rejet-31\nscope: core\ntitle: "x \0342\0302\0240\0202\0254"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
# Passe 7 : séparateurs Unicode U+2028 et U+2029, dans une valeur nue et dans un commentaire.
bad rejet-32 '---\nid: rejet-32\nscope: core\ntitle: Alpha\0342\0200\0250Beta\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
bad rejet-33 '---\nid: rejet-33\nscope: core\n# note\0342\0200\0251texte sans clé\ntitle: "x"\nstatus: planned\nfeature: core/demo\nrounds: 0\n---\n'
# Décision 6 de la fiche (2026-11-24) : plus de grammaire faite main. Cas propres au contrôle par
# yq : valeur lue différemment par yq et par le lecteur commun, marque de document, caractères
# que yq accepte mais que badchar refuse, types attendus de chaque clé, en-tête vide ou qui
# n'est pas une table.
H='---\nid: %s\nscope: core\nstatus: planned\nfeature: core/demo\nrounds: 0\n'
cas() { printf -- "$H%b---\n" "$1" "$2" > "$lots/$1.md"; }
cas yq-01 'title: &a x\n'
cas yq-02 'title: !!str x\n'
cas yq-03 'title: |\n  x\n'
cas yq-04 'title: x\nprogress:\n    phase: implement\n'
cas yq-05 'title: x\n--- y\n'
cas yq-06 'title: x\n...\n'
cas yq-07 'title: "a\357\273\277b"\n'
cas yq-08 'title: "a\342\200\250b"\n'
cas yq-09 'title: x\nprogress:\n  phase: {a: b}\n'
cas yq-10 'title: x\nprogress:\n  phase: "a\\\\b"\n'
cas yq-11 'title: x\npr: ~\n'
cas yq-12 'title: [a]\n'
cas yq-13 'title: x\ntouches: a\n'
cas yq-14 'title: x\nprogress: a\n'
cas yq-15 'title: x\nprogress:\n  phase: a\n  phase: b\n'
cas yq-16 'title: x\ndepends_on: [essai-01, *x]\n'
printf -- '---\n- a\n---\n' > "$lots/yq-17.md"
printf -- '---\n# rien\n---\n' > "$lots/yq-18.md"
# Passe 8 : nom de clé contenant un retour à la ligne (ou une fausse ligne de transport), nom de
# sous-clé avec retour à la ligne.
cas yq-19 'title: x\n"title\\nunknown": value\n'
cas yq-20 'title: x\n"title\\nK\\x1fid": v\n'
cas yq-21 'title: x\nprogress:\n  "a\\nb": c\n'
cas yq-22 'title: x\nTitle: y\n'
# Passe 9 : doublon dont le nom est échappé (valeurs différentes ou identiques), sous-clé de
# progress comprise.
cas yq-23 'title: x\ndepends_on: [essai-02]\n"\\u0064epends_on": [essai-03]\n'
cas yq-24 'title: x\ndepends_on: [essai-02]\n"\\u0064epends_on": [essai-02]\n'
cas yq-25 'title: x\nprogress:\n  phase: a\n  "\\u0070hase": b\n'
cas accepte-01 'title: true\n'
cas accepte-02 'title: "x"\ndepends_on: [essai-01, "b c"]\nprogress:\n  phase: implement\n  note: 3\n'
ACCEPTES="commente-01 commente-02 commente-03 essai-01 essai-02 essai-03 essai-04 essai-05 essai-06 essai-07 essai-08 accepte-01 accepte-02"
YQ_INVALIDE="frontmatter YAML invalide (refusé par yq"
# rejet-24 : le texte de yq varie selon sa version, avant « control characters » et, depuis
# yq 4.53, après « not allowed » (« (value: 27) ») ; seul le milieu est commun. Chaque motif
# est cherché dans les lignes de refus seulement, et le refus doit être unique.
DIVERGE="valeur lue différemment par yq et par le lecteur commun"
REFUS="rejet-20|$YQ_INVALIDE
rejet-21|$YQ_INVALIDE
rejet-22|$YQ_INVALIDE
rejet-23|clé « depends_on » : élément de liste vide, imbriqué ou d'un type non scalaire
rejet-24|control characters are not allowed
rejet-25|$YQ_INVALIDE
rejet-26|$YQ_INVALIDE
rejet-27|clé « progress » vide
rejet-28|octet nul dans le fichier
rejet-29|octet nul dans le fichier
rejet-30|$YQ_INVALIDE
rejet-31|$YQ_INVALIDE
rejet-32|$YQ_INVALIDE
rejet-33|$YQ_INVALIDE
yq-01|clé « title » : $DIVERGE
yq-02|clé « title » : $DIVERGE
yq-03|clé « title » : $DIVERGE
yq-04|clé « progress » : sous-clé « phase » illisible ou répétée
yq-05|marque de document YAML
yq-06|marque de document YAML
yq-07|caractère U+FEFF interdit
yq-08|séparateur Unicode de ligne ou de paragraphe
yq-09|clé « progress » : sous-clé vide, imbriquée ou d'un type non scalaire
yq-10|clé « progress » : sous-clé « phase » : $DIVERGE
yq-11|clé « pr » vide
yq-12|clé « title » : liste à la place d'un scalaire
yq-13|clé « touches » : liste attendue
yq-14|clé « progress » : bloc de sous-clés attendu
yq-15|clé « progress » : sous-clé « phase » répétée
yq-16|$YQ_INVALIDE
yq-17|l'en-tête n'est pas une table de clés
yq-18|frontmatter vide
yq-19|nom de clé hors de la forme [a-z_]
yq-20|nom de clé hors de la forme [a-z_]
yq-21|clé « progress » : sous-clé vide, imbriquée ou d'un type non scalaire
yq-22|nom de clé hors de la forme [a-z_]
yq-23|clé « depends_on » répétée
yq-24|clé « depends_on » répétée
yq-25|clé « progress » : sous-clé « phase » répétée"
for f in $ACCEPTES; do
  rc=0; out="$(dev check-lot "$lots/$f.md")" || rc=$?
  check "$f accepté" "0" "$rc"; [[ $rc -eq 0 ]] || echo "  refus : $out"
done
while IFS= read -r spec; do
  n="${spec%%|*}"; motif="${spec#*|}"
  rc=0; out="$(dev check-lot "$lots/$n.md")" || rc=$?
  check "refus $n : code 4" "4" "$rc"
  contains "refus $n : motif" "$motif" "$(printf '%s\n' "$out" | grep '^LOT: REFUS' || true)"
  check "refus $n : un seul motif" "1" "$(printf '%s\n' "$out" | grep -c '^LOT: REFUS')"
done <<< "$REFUS"
# Aucune ligne des filtres yq ne part d'un texte littéral (`| "N" + …`) : de yq 4.45.2 à 4.45.4,
# `+` rend l'opérande présent quand l'autre manque, et un fichier de lot sain est refusé. La CI
# n'a qu'une version de yq : ce contrôle sur le texte du script tient lieu d'essai sur celles-là.
# Forme cherchée : une barre verticale, puis un texte entre guillemets (échappés ou non), puis `+`.
check "filtres yq : aucune ligne émise à partir d'un texte littéral" "0" "$(grep -cE '\|[[:space:]]*\\?"[^"\\]*\\?"[[:space:]]*\+' "$source_root/.ai/scripts/dev-batch.sh" || true)"
for n in 30 31; do
  rc=0; out="$(LC_ALL=C dev check-lot "$lots/rejet-$n.md")" || rc=$?
  check "LC_ALL=C : refus rejet-$n : code 4" "4" "$rc"
  contains "LC_ALL=C : refus rejet-$n : motif" "$YQ_INVALIDE" "$out"
done
rc=0; out="$(LC_ALL=C dev check-lot "$lots/commente-03.md")" || rc=$?
check "LC_ALL=C : UTF-8 valide accepté (témoin)" "0" "$rc"
# Sans yq v4 : refus nommé, quel que soit le fichier. PATH réduit : chaque dossier du PATH qui
# contient yq est remplacé par une copie en liens symboliques, sans yq.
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
dev_path() { local p="$1"; shift; ( cd "$proj" && PATH="$p" TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev "$@" 2>&1 ); }
check "yq masqué par le PATH réduit" "absent" "$(PATH="$SANS_YQ" command -v yq >/dev/null 2>&1 && echo présent || echo absent)"
for f in essai-01 rejet-12 rejet-28; do
  rc=0; out="$(dev_path "$SANS_YQ" check-lot "$lots/$f.md")" || rc=$?
  check "sans yq : $f refusé, code 4" "4" "$rc"
  contains "sans yq : $f : motif" "yq v4 requis pour contrôler un fichier de lot" "$out"
done
mkdir -p "$tmp/yq-python"; printf '#!/bin/sh\necho "yq 3.4.3"\n' > "$tmp/yq-python/yq"; chmod +x "$tmp/yq-python/yq"
rc=0; out="$(dev_path "$tmp/yq-python:$SANS_YQ" check-lot "$lots/essai-01.md")" || rc=$?
check "yq d'une autre version : code 4" "4" "$rc"
contains "yq d'une autre version : motif" "yq v4 requis pour contrôler un fichier de lot" "$out"
# Le contrôle de syntaxe par yq est bien appelé : un yq v4 qui refuse tout fait refuser un
# fichier par ailleurs conforme.
mkdir -p "$tmp/faux-yq"
printf '#!/bin/sh\n[ "$1" = "--version" ] && { echo "yq (https://github.com/mikefarah/yq/) version v4.0.0-essai"; exit 0; }\n[ "$(cat)" = "a: 1" ] && { echo "{\\"a\\":1}"; exit 0; }\nexit 1\n' > "$tmp/faux-yq/yq"
chmod +x "$tmp/faux-yq/yq"
rc=0; out="$(dev_path "$tmp/faux-yq:$SANS_YQ" check-lot "$lots/commente-01.md")" || rc=$?
check "yq v4 qui refuse l'en-tête : code 4" "4" "$rc"
contains "yq v4 qui refuse l'en-tête : motif" "$YQ_INVALIDE" "$out"

echo "[4/16] dépendances : losange refusé, chaîne redondante acceptée"
COV_DEMO4='| core/demo#attendu-1 | 01 |\n| core/demo#attendu-2 | 02 |\n| core/demo#validation-1 | 04 |\n'
p="$(plan_file losange '| 01 | core | core/demo | — | Socle |\n| 02 | core | core/demo | 01 | Gauche |\n| 03 | core | core/demo | 01 | Droite |\n| 04 | core | core/demo | 02, 03 | Réunion |\n' "$COV_DEMO4")"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "losange : code 4" "4" "$rc"
contains "losange : nommé" "losange : le lot 04 dépend des lots 02 et 03, deux branches divergentes" "$out"
p="$(plan_file chaine '| 01 | core | core/demo | — | Socle |\n| 02 | core | core/demo | 01 | Suite |\n| 03 | core | core/demo | 02 | Suite |\n| 04 | core | core/demo | 02, 03 | Fin |\n' "$COV_DEMO4")"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "chaîne avec dépendance redondante : code 0" "0" "$rc"
contains "chaîne : résumé" "PLAN: ok lots=4 elements=3" "$out"
p="$(plan_file cycle '| 01 | core | core/demo | 02 | A |\n| 02 | core | core/demo | 01 | B |\n| 03 | core | core/demo | 03, 07 | C |\n' "$COV_DEMO")"
out="$(dev check-plan essai "$p")" || true
contains "cycle refusé" "lot 01 : cycle de dépendances" "$out"
contains "auto-dépendance refusée" "lot 03 : dépend de lui-même" "$out"
contains "dépendance inconnue refusée" "lot 03 : dépendance « 07 » inconnue" "$out"
p="$(plan_file numeros '| 01 | core | core/demo | — | A |\n| 03 | core | core/demo | — | B |\n' "$COV_DEMO")"
out="$(dev check-plan essai "$p")" || true
contains "numéro hors du rang de création refusé" "numéro attendu 02" "$out"
p="$(plan_file antislash '| 01 | core | core/demo | — | Corriger C:\\\\projet |\n' "$COV_DEMO")"
out="$(dev check-plan essai "$p")" || true
contains "titre avec antislash refusé" "lot 01 : titre vide, ou contenant un guillemet double ou un antislash" "$out"

echo "[5/16] couverture des éléments de fiche"
p="$(plan_file trou '| 01 | core | core/demo | — | Seul |\n' '| core/demo#attendu-1 | 01 |\n| core/demo#validation-1 | 01 |\n')"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "élément sans lot : code 4" "4" "$rc"
contains "élément sans lot : nommé" "élément de fiche sans lot : core/demo#attendu-2" "$out"
p="$(plan_file inconnu '| 01 | core | core/demo | — | Seul |\n' "${COV_DEMO}| core/demo#attendu-9 | 01 |\n")"
out="$(dev check-plan essai "$p")" || true
contains "élément inconnu refusé" "élément « core/demo#attendu-9 » inconnu" "$out"
p="$(plan_file croise '| 01 | core | core/demo | — | A |\n| 02 | core | core/double | — | B |\n| 03 | front | core/double | 02 | C |\n' "${COV_DEMO}| core/double#attendu-1 | 01 |\n| core/double#attendu-2 | 03 |\n| core/double#validation-1 | 02 |\n| core/double#validation-2 | 03 |\n")"
out="$(dev check-plan essai "$p")" || true
contains "lot d'une autre fiche refusé" "couvert par le lot 01 d'une autre fiche (core/demo)" "$out"

echo "[6/16] fiche à deux périmètres annoncés"
COV_DOUBLE='| core/double#attendu-1 | 01 |\n| core/double#attendu-2 | 01 |\n| core/double#validation-1 | 01 |\n| core/double#validation-2 | 01 |\n'
p="$(plan_file unseul '| 01 | core | core/double | — | Tout |\n' "$COV_DOUBLE")"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "un seul lot pour deux périmètres : code 4" "4" "$rc"
contains "périmètre sans lot nommé" "fiche core/double : périmètre annoncé « front » sans lot" "$out"
p="$(plan_file horsannonce '| 01 | core | core/double | — | A |\n| 02 | front | core/double | 01 | B |\n| 03 | back | core/double | 02 | C |\n' "$COV_DOUBLE")"
out="$(dev check-plan essai "$p")" || true
contains "périmètre non annoncé refusé" "lot 03 : périmètre « back » non annoncé par la fiche core/double" "$out"
PLAN_OK="$(plan_file double '| 01 | core | core/double | — | Calcul |\n| 02 | front | core/double | 01 | Écran |\n' '| core/double#attendu-1 | 01 |\n| core/double#attendu-2 | 02 |\n| core/double#validation-1 | 01 |\n| core/double#validation-2 | 02 |\n')"
rc=0; out="$(dev check-plan essai "$PLAN_OK")" || rc=$?
check "un lot par périmètre annoncé : code 0" "0" "$rc"

p="$(plan_file controle "| 01 | core | core/demo | — | Essai$(printf '\033')[0m |\n" "$COV_DEMO")"
out="$(dev check-plan essai "$p")" || true
contains "titre du plan avec caractère de contrôle refusé" "lot 01 : titre refusé (caractère de contrôle interdit en YAML)" "$out"
p="$(plan_file nul '| 01 | core | core/demo | — | Essai\0000x |\n' "$COV_DEMO")"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "plan avec octet nul : code 4" "4" "$rc"
contains "plan avec octet nul : motif" "plan : octet nul dans le fichier" "$out"
p="$(plan_file utf8 '| 01 | core | core/demo | — | Essai \0342\0302\0240\0202\0254 |\n' "$COV_DEMO")"
out="$(dev check-plan essai "$p")" || true
contains "titre du plan non UTF-8 refusé" "lot 01 : titre refusé (texte non UTF-8)" "$out"
p="$(plan_file tab '| 01 | core | core/demo | — | Alpha\tBeta |\n' "$COV_DEMO")"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "titre du plan avec tabulation : code 4" "4" "$rc"
contains "titre du plan avec tabulation : refusé avant création" "plan : tabulation dans une cellule" "$out"
lignes=""; for i in $(seq 1 99); do lignes="$lignes| $i | core | core/demo | — | Lot $i |\n"; done
p="$(plan_file cent "$lignes| 100 | core | core/demo | — | Lot 100 |\n" "$COV_DEMO")"
out="$(dev check-plan essai "$p")" || true
contains "100 lots : refusé avant toute création" "plan de 100 lots : au plus 99" "$out"
p="$(plan_file quatrevingtdixneuf "$lignes" "$COV_DEMO")"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "99 lots : accepté" "0" "$rc"

p="$(plan_file sanssuite '| 01 | core | core/commentee | — | A |\n| 02 | front | core/commentee | 01 | B |\n' '| core/commentee#attendu-1 | 01 |\n| core/commentee#attendu-2 | 02 |\n| core/commentee#validation-1 | 01 |\n')"
rc=0; out="$(dev check-plan essai "$p")" || rc=$?
check "périmètre annoncé après un commentaire, sans lot : code 4" "4" "$rc"
contains "périmètre annoncé après un commentaire, sans lot : motif" "fiche core/commentee : périmètre annoncé « back » sans lot" "$out"

echo "[7/16] refus et option éteinte : rien de créé, aucune PR"
before="$(snapshot)"
p="$(plan_file losange2 '| 01 | core | core/demo | — | Socle |\n| 02 | core | core/demo | 01 | G |\n| 03 | core | core/demo | 01 | D |\n| 04 | core | core/demo | 02, 03 | R |\n' "$COV_DEMO4")"
rc=0; out="$(dev_on plan export-abonnes "$p")" || rc=$?
check "plan en losange : code 4" "4" "$rc"
contains "plan en losange : mode annoncé d'abord" "MODE SANS VALIDATION HUMAINE ACTIF" "$out"
contains "plan en losange : chantier non démarré" "Le chantier ne démarre pas ; rien n'a été créé." "$out"
same "plan en losange : rien de créé" "$before" "$(snapshot)"
rc=0; out="$(dev plan export-abonnes "$PLAN_OK")" || rc=$?
check "option éteinte : code 3" "3" "$rc"
same "option éteinte : rien de créé" "$before" "$(snapshot)"
check "aucune PR demandée" "" "$(cat "$FAKE_PR_LOG")"

echo "[8/16] création nominale"
today="$(date +%F)"; id="$today-export-abonnes"; br="aic/batch-$id"
rc=0; out="$(dev_on plan export-abonnes "$PLAN_OK")" || rc=$?
check "code 0" "0" "$rc"
contains "résumé machine" "BATCH: planned id=$id branch=$br lots=2 pr=https://example.invalid/pr/1" "$out"
check "branche de suivi locale" "1" "$(git -C "$proj" for-each-ref "refs/heads/$br" | grep -c . || true)"
check "branche de suivi poussée" "1" "$(git -C "$origin" for-each-ref "refs/heads/$br" | grep -c . || true)"
check "branche sans suivi de la base" "" "$(git -C "$proj" config "branch.$br.merge" || true)"
check "la branche ne contient que le dossier du chantier" \
  ".docs/batches/$id/coverage.md,.docs/batches/$id/export-abonnes-01.md,.docs/batches/$id/export-abonnes-02.md" \
  "$(git -C "$proj" diff --name-only origin/main "$br" | paste -sd, -)"
check "deux commits sur la base : planification, puis adresse de la PR de suivi" "2" "$(git -C "$proj" rev-list --count "origin/main..$br")"
check "messages des commits" "docs(batch): inscrire l'adresse de la PR de suivi du chantier $id,docs(batch): planifier le chantier $id" \
  "$(git -C "$proj" log -2 --format=%s "$br" | paste -sd, -)"
check "le second commit ne touche que les fichiers de lot" ".docs/batches/$id/export-abonnes-01.md,.docs/batches/$id/export-abonnes-02.md" \
  "$(git -C "$proj" diff --name-only "$br^" "$br" | paste -sd, -)"
check "adresse inscrite poussée" "$(git -C "$proj" rev-parse "$br")" "$(git -C "$origin" rev-parse "refs/heads/$br")"
contains "résumé : adresse inscrite" "(adresse inscrite dans chaque fichier de lot (tracking_pr))" "$out"
mkdir -p "$tmp/cree"
for n in 01 02; do git -C "$proj" show "$br:.docs/batches/$id/export-abonnes-$n.md" > "$tmp/cree/export-abonnes-$n.md"; done
rc=0; out="$(dev check-lot "$tmp/cree/export-abonnes-01.md" "$tmp/cree/export-abonnes-02.md")" || rc=$?
check "fichiers créés conformes au tableau des clés" "0" "$rc"
lot2="$(cat "$tmp/cree/export-abonnes-02.md")"
contains "lot 02 : état planned" "status: planned" "$lot2"
contains "lot 02 : dépendance vers le lot 01" "depends_on:
  - export-abonnes-01" "$lot2"
contains "lot 02 : périmètre front" "scope: front" "$lot2"
contains "lot 02 : rounds à 0" "rounds: 0" "$lot2"
contains "lot 02 : adresse de la PR de suivi, en fin d'en-tête" "rounds: 0
tracking_pr: https://example.invalid/pr/1
---" "$lot2"
contains "lot 01 : adresse de la PR de suivi" "tracking_pr: https://example.invalid/pr/1" "$(cat "$tmp/cree/export-abonnes-01.md")"
contains "lot 02 : couverture" '`core/double#attendu-2`' "$lot2"
absent "lot 01 : pas de depends_on" "depends_on" "$(cat "$tmp/cree/export-abonnes-01.md")"
contains "tableau de couverture" '| `core/double#validation-2` | 02 |' "$(git -C "$proj" show "$br:.docs/batches/$id/coverage.md")"
check "une seule PR, en brouillon, de la branche de suivi vers la base" \
  "draft=1 branch=$br base=main title=Chantier $id — suivi body=oui" "$(cat "$FAKE_PR_LOG")"
check "copie de travail principale intacte" "" "$(git -C "$proj" status --porcelain)"
check "aucun dossier de travail restant" "1" "$(git -C "$proj" worktree list | grep -c . || true)"
check "dossier temporaire vide" "" "$(ls -A "$cmdtmp")"
rc=0; out="$(dev_on plan export-abonnes "$PLAN_OK")" || rc=$?
check "relance du même nom : code 4" "4" "$rc"
contains "relance : nom pris" "- nom court libre : REFUS" "$out"

echo "[9/16] échec de la PR de suivi : blocage"
: > "$FAKE_PR_LOG"
rc=0; out="$(FAKE_PR_RC=1 dev_on plan export-pr "$PLAN_OK")" || rc=$?
check "code 5" "5" "$rc"
contains "blocage nommé" "Blocage : ouverture de la PR de suivi en échec" "$out"
contains "état laissé décrit" "branche aic/batch-$today-export-pr poussée, PR non ouverte" "$out"
check "branche poussée conservée" "1" "$(git -C "$origin" for-each-ref "refs/heads/aic/batch-$today-export-pr" | grep -c . || true)"
contains "dossiers conservés nommés" "Conservés pour la reprise : dossier de travail" "$out"
check "dossier de travail conservé" "2" "$(git -C "$proj" worktree list | grep -c . || true)"
check "diagnostics conservés" "1" "$(ls -A "$cmdtmp" | grep -c . || true)"

echo "[10/16] commit refusé par un hook, dossier temporaire avec espaces"
mkdir -p "$tmp/hooks-refus"
printf '#!/bin/bash\necho "refus simulé du hook" >&2\nexit 1\n' > "$tmp/hooks-refus/pre-commit"
chmod +x "$tmp/hooks-refus/pre-commit"
git -C "$proj" config core.hooksPath "$tmp/hooks-refus"
: > "$FAKE_PR_LOG"
rc=0; out="$(dev_on plan export-hook "$PLAN_OK")" || rc=$?
git -C "$proj" config core.hooksPath .githooks
check "commit refusé : code 5" "5" "$rc"
contains "commit refusé : blocage nommé" "Blocage : commit refusé (refus simulé du hook)" "$out"
# Dossier choisi par sa branche : `git worktree list` trie par chemin, et les chemins temporaires
# sont aléatoires (le dossier conservé à l'étape 9 peut être listé après).
kept="$(git -C "$proj" worktree list --porcelain | awk -v b="branch refs/heads/aic/batch-$today-export-hook" '/^worktree /{ w = substr($0, 10) } $0 == b { print w }')"
check "commit refusé : fichiers préparés conservés" "1" "$(ls "$kept/.docs/batches/$today-export-hook/" 2>/dev/null | grep -c 'export-hook-01.md' || true)"
check "commit refusé : rien de poussé" "0" "$(git -C "$origin" for-each-ref "refs/heads/aic/batch-$today-export-hook" | grep -c . || true)"
check "commit refusé : aucune PR" "" "$(cat "$FAKE_PR_LOG")"
# Hooks déclarés par un chemin relatif, dans un dossier local ignoré : ils s'appliquent aussi dans le
# dossier de travail temporaire de la planification (lot 7, même famille que dev finish).
mkdir -p "$proj/.git/info" "$proj/.hooks-local"; printf '.hooks-local/\n' >> "$proj/.git/info/exclude"
printf '#!/bin/bash\necho "refus simulé du hook local" >&2\nexit 1\n' > "$proj/.hooks-local/pre-commit"; chmod +x "$proj/.hooks-local/pre-commit"
git -C "$proj" config core.hooksPath .hooks-local
: > "$FAKE_PR_LOG"
rc=0; out="$(dev_on plan export-hookrel "$PLAN_OK")" || rc=$?
git -C "$proj" config core.hooksPath .githooks; rm -rf "$proj/.hooks-local"
check "hook local relatif : code 5" "5" "$rc"
contains "hook local relatif : blocage nommé" "Blocage : commit refusé (refus simulé du hook local)" "$out"
check "hook local relatif : rien de poussé" "0" "$(git -C "$origin" for-each-ref "refs/heads/aic/batch-$today-export-hookrel" | grep -c . || true)"
check "hook local relatif : aucune PR" "" "$(cat "$FAKE_PR_LOG")"
# Second commit (adresse de la PR de suivi) : un hook qui y glisse un fichier extérieur au chantier
# est refusé avant le push ; la branche distante garde le seul commit de planification.
mkdir -p "$tmp/hooks-intrus"
printf '#!/bin/bash\nif git diff --cached | grep -q "^+tracking_pr:"; then echo intrus > intrus.txt; git add intrus.txt; fi\nexit 0\n' > "$tmp/hooks-intrus/pre-commit"
chmod +x "$tmp/hooks-intrus/pre-commit"
git -C "$proj" config core.hooksPath "$tmp/hooks-intrus"
: > "$FAKE_PR_LOG"
rc=0; out="$(dev_on plan export-intrus "$PLAN_OK")" || rc=$?
git -C "$proj" config core.hooksPath .githooks
check "fichier glissé dans le second commit : code 5" "5" "$rc"
contains "fichier glissé dans le second commit : blocage nommé" "touche autre chose que les fichiers de lot" "$out"
check "fichier glissé dans le second commit : distant = commit de planification seul" "docs(batch): planifier le chantier $today-export-intrus" \
  "$(git -C "$origin" log -1 --format=%s "refs/heads/aic/batch-$today-export-intrus")"
check "fichier glissé dans le second commit : fichier absent du distant" "absent" \
  "$(git -C "$origin" cat-file -e "refs/heads/aic/batch-$today-export-intrus:intrus.txt" 2>/dev/null && echo present || echo absent)"
rm -rf "${cmdtmp:?}"/*; git -C "$proj" worktree prune
mkdir -p "$tmp/avec espaces"
rc=0; out="$( cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$tmp/avec espaces" bash .ai/scripts/aic.sh dev plan export-espaces "$PLAN_OK" 2>&1 )" || rc=$?
check "dossier temporaire avec espaces : code 0" "0" "$rc"
check "dossier temporaire avec espaces : nettoyé" "" "$(ls -A "$tmp/avec espaces")"

echo "[11/16] boucle de correction (lot 5) : trois sorties séparées, boucle longue, refus"
rl="$tmp/rondes"; mkdir -p "$rl"
rlot() { printf -- '---\nid: %s\nscope: core\ntitle: "Lot"\nstatus: %s\nfeature: core/demo\nrounds: %s\n---\n\nCorps.\n' "$1" "${2:-running}" "${3:-0}" > "$rl/$1.md"; }
on() { AI_CONTEXT_DEV_UNATTENDED=1 dev "$@"; }
first() { grep -m1 '^ROUND:' <<<"$1" || true; }
# Lot 9 : une option --review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs> par revue.
# fp <n> : empreinte d'essai ; rv <lot> <verdict> <bloquants> <majeurs> [mineurs] : revue adverse
# seule, sur une empreinte nouvelle à chaque ronde (une relance sur un delta inchangé est refusée).
fp() { printf 'sha256:%064x' "$1"; }
rv() {
  local f="$rl/$1.md" n
  n="$(grep -c '^- revue ' "$f" || true)"
  on round "$f" --verdict="$2" --review="adverse,$(fp "$((n + 1))"),$3,$4,${5:-0}"
}
etat="$(git -C "$proj" for-each-ref --format='%(refname) %(objectname)'; git -C "$origin" for-each-ref --format='%(refname) %(objectname)')"
pr_avant="$(cat "$FAKE_PR_LOG")"
# Option éteinte : la règle ordinaire s'applique, rien n'est écrit.
rlot eteinte-01; before="$(cat "$rl/eteinte-01.md")"
rc=0; out="$(dev round "$rl/eteinte-01.md" --verdict=go --open=0)" || rc=$?
check "option éteinte : code 3" "3" "$rc"
contains "option éteinte : règle ordinaire nommée" "une revue, au plus une ronde de correction" "$out"
check "option éteinte : fichier inchangé" "$before" "$(cat "$rl/eteinte-01.md")"
# Sortie 1 : revue favorable, livraison ordinaire.
rlot favorable-01
check "revue initiale favorable : deliver" "ROUND: deliver rounds=0" "$(first "$(rv favorable-01 go 0 0)")"
rlot favorable-02
rv favorable-02 blocked 1 1 >/dev/null
out="$(rv favorable-02 "go avec réserves" 0 0)"
check "go avec réserves sans bloquant ni majeur après une ronde : deliver" "ROUND: deliver rounds=1" "$(first "$out")"
contains "deliver : PR ordinaire annoncée" "PR ordinaire" "$out"
# Sortie 2 : blocage, ni commit, ni push, ni PR.
rlot bloque-01
rv bloque-01 blocked 1 2 >/dev/null
out="$(on round "$rl/bloque-01.md" --blocked="tests impossibles à lancer")"
check "blocage : décision" "ROUND: blocked rounds=0" "$(first "$out")"
contains "blocage : ni commit, ni push, ni PR" "sans commit, sans push et sans PR" "$out"
contains "blocage : inscrit au fichier" "- blocage après la revue 0 : tests impossibles à lancer" "$(cat "$rl/bloque-01.md")"
check "blocage : rounds inchangé" "0" "$(sed -n 's/^rounds: //p' "$rl/bloque-01.md")"
# Sortie 3 : deux rondes sans baisse, lot non abouti.
rlot stagne-01
rv stagne-01 blocked 0 3 >/dev/null
check "une ronde sans baisse : on continue" "ROUND: continue rounds=1 next=2" "$(first "$(rv stagne-01 blocked 0 3)")"
out="$(rv stagne-01 blocked 1 3)"
check "deux rondes sans baisse : not-converged" "ROUND: not-converged rounds=2" "$(first "$out")"
contains "not-converged : PR en brouillon « non abouti »" "PR en brouillon marquée « non abouti » (AIC_PR_DRAFT=1)" "$out"
contains "not-converged : aucune PR ordinaire" "aucune PR ordinaire" "$out"
# Une baisse entre deux stagnations remet le compte à zéro.
rlot reprise-01
for n in 5 4 4; do rv reprise-01 blocked 0 "$n" >/dev/null; done
check "baisse puis une stagnation : on continue" "ROUND: continue rounds=3 next=4" "$(first "$(rv reprise-01 blocked 0 3)")"
# Boucle longue : huit rondes en baisse, aucun arrêt avant la revue favorable.
rlot longue-01
arrets=0
for n in 9 8 7 6 5 4 3 2; do
  case "$(first "$(rv longue-01 blocked 0 "$n")")" in "ROUND: continue "*) ;; *) arrets=$((arrets + 1)) ;; esac
done
check "boucle longue : aucun arrêt pendant huit rondes en baisse" "0" "$arrets"
check "boucle longue : livraison à la revue 8" "ROUND: deliver rounds=8" "$(first "$(rv longue-01 go 0 0)")"
check "boucle longue : rounds vaut 8" "8" "$(sed -n 's/^rounds: //p' "$rl/longue-01.md")"
check "boucle longue : neuf revues inscrites" "9" "$(grep -c '^- revue ' "$rl/longue-01.md")"
rc=0; dev check-lot "$rl/longue-01.md" >/dev/null || rc=$?
check "boucle longue : fichier de lot toujours conforme" "0" "$rc"
# Aucune des sorties ne commite, ne pousse ni n'ouvre de PR.
check "boucle : aucune référence git créée ni déplacée" "$etat" "$(git -C "$proj" for-each-ref --format='%(refname) %(objectname)'; git -C "$origin" for-each-ref --format='%(refname) %(objectname)')"
check "boucle : aucune PR demandée" "$pr_avant" "$(cat "$FAKE_PR_LOG")"
# Refus : lot qui n'est pas running, historique incohérent, fichier non conforme, usage.
rlot planifie-01 planned
rc=0; out="$(rv planifie-01 go 0 0)" || rc=$?
check "lot planned : code 4" "4" "$rc"
rlot incoherent-01 running 3
rc=0; out="$(rv incoherent-01 go 0 0)" || rc=$?
check "rounds sans historique : code 4" "4" "$rc"
contains "rounds sans historique : nommé" "incohérent avec les 0 revue(s)" "$out"
printf -- '---\nid: mauvais-01\nscope: core\n---\n' > "$rl/mauvais-01.md"; before="$(cat "$rl/mauvais-01.md")"
rc=0; out="$(on round "$rl/mauvais-01.md" --verdict=go --review="adverse,$(fp 1),0,0,0")" || rc=$?
check "lot non conforme : code 4" "4" "$rc"
check "lot non conforme : fichier inchangé" "$before" "$(cat "$rl/mauvais-01.md")"
# Passe Codex du lot 5 : compteurs en décimal canonique (bash lirait 010 en base huit).
rlot octal-01
for n in 10 9; do rv octal-01 blocked 0 "$n" >/dev/null; done
check "10, 9, 9 : une seule stagnation, on continue" "ROUND: continue rounds=2 next=3" "$(first "$(rv octal-01 blocked 0 9)")"
rc=0; rv favorable-01 blocked 0 010 >/dev/null 2>&1 || rc=$?
check "majeurs 010 refusés (usage) : code 2" "2" "$rc"
rlot octal-02; printf '\n## Rondes\n\n- revue 0 : 010 défaut(s) ouvert(s), verdict blocked\n' >> "$rl/octal-02.md"
rc=0; out="$(rv octal-02 blocked 0 9)" || rc=$?
check "historique avec 010 : code 4" "4" "$rc"
contains "historique avec 010 : nommé" "hors du décimal canonique" "$out"
# Écriture sûre : installation en échec (fichier inchangé, code 4) ; installation qui abîme le fichier
# puis restauration en échec (code 5, sauvegarde conservée, intacte et nommée). Faux cp qui échoue aux
# appels listés dans FAIL_AT (1 sauvegarde, 2 installation, 3 restauration).
mkdir -p "$tmp/faux-cp"
cat > "$tmp/faux-cp/cp" <<'FAKE'
#!/bin/bash
n=$(( $(cat "$CP_COUNT" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$CP_COUNT"
case ",$FAIL_AT," in *",$n,"*) [[ -n "${GARBAGE:-}" ]] && printf 'abîmé\n' > "${@: -1}"; exit 1 ;; esac
exec /bin/cp "$@"
FAKE
chmod +x "$tmp/faux-cp/cp"
rlot ecrit-01; before="$(cat "$rl/ecrit-01.md")"
rc=0; out="$(AI_CONTEXT_DEV_UNATTENDED=1 CP_COUNT="$tmp/cp-a" FAIL_AT=2 dev_path "$tmp/faux-cp:$PATH" round "$rl/ecrit-01.md" --verdict=blocked --review="adverse,$(fp 1),1,1,0")" || rc=$?
check "installation en échec : code 4" "4" "$rc"
contains "installation en échec : nommée" "écriture du fichier de lot en échec ; fichier remis en l'état" "$out"
check "installation en échec : fichier inchangé" "$before" "$(cat "$rl/ecrit-01.md")"
rc=0; out="$(AI_CONTEXT_DEV_UNATTENDED=1 CP_COUNT="$tmp/cp-b" FAIL_AT=2,3 GARBAGE=1 dev_path "$tmp/faux-cp:$PATH" round "$rl/ecrit-01.md" --verdict=blocked --review="adverse,$(fp 1),1,1,0")" || rc=$?
check "écriture puis restauration en échec : code 5" "5" "$rc"
contains "restauration en échec : sauvegarde nommée" "restauration en échec ; sauvegarde conservée : " "$out"
sauve="$(printf '%s\n' "$out" | sed -n 's/.*sauvegarde conservée : //p' | sed -n 1p)"
check "restauration en échec : sauvegarde intacte" "$before" "$(cat "$sauve" 2>/dev/null)"
cp "$sauve" "$rl/ecrit-01.md"; rm -f "$sauve"
for args in "--verdict=peut-etre --review=adverse,$(fp 7),0,1,0" "--verdict=go" "--review=adverse,$(fp 7),0,0,0" "--blocked=x --review=adverse,$(fp 7),0,1,0" "--verdict=go --review=adverse,$(fp 7),0,0" "--verdict=go --review=adverse,sha256:abc,0,0,0" "--verdict=go --review=Adverse,$(fp 7),0,0,0"; do
  rc=0; on round "$rl/favorable-01.md" ${args} >/dev/null 2>&1 || rc=$?
  check "usage invalide ($args) : code 2" "2" "$rc"
done

echo "[12/16] boucle : raison de blocage exacte, reprise après un blocage (lot 6)"
# Réserve N1 du lot 5 : la raison passe telle quelle, antislashs compris (awk -v les interprétait).
rlot antislash-01
on round "$rl/antislash-01.md" --blocked='chemin C:\temp\new introuvable' >/dev/null
contains "raison avec antislashs inscrite telle quelle" '- blocage avant la revue initiale : chemin C:\temp\new introuvable' "$(cat "$rl/antislash-01.md")"
# Après un blocage et une relance, la stagnation ne compte que les revues qui le suivent.
rlot relance-01
for n in 5 5; do rv relance-01 blocked 0 "$n" >/dev/null; done
on round "$rl/relance-01.md" --blocked="dossier de travail perdu" >/dev/null
check "après blocage : première revue de la relance, on continue" "ROUND: continue rounds=2 next=3" "$(first "$(rv relance-01 blocked 0 7)")"
check "après blocage : une stagnation seule, on continue" "ROUND: continue rounds=3 next=4" "$(first "$(rv relance-01 blocked 0 7)")"
check "après blocage : deux stagnations, not-converged" "ROUND: not-converged rounds=4" "$(first "$(rv relance-01 blocked 0 7)")"

echo "[13/16] branche de départ d'un lot (lot 6) : lot non livré au milieu d'une fiche"
ch="$tmp/chantier"; mkdir -p "$ch"
printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$ch/coverage.md"
# clot <id> <scope> <fiche> <état> [lignes en plus]
clot() {
  local extra="${5:-}"
  case "$4" in
    delivered) extra="${extra}outcome: to-review\npr: https://example.invalid/pr/$1\n" ;;
    not-converged) extra="${extra}outcome: not-delivered\npr: https://example.invalid/pr/$1\n" ;;
    blocked) extra="${extra}outcome: not-delivered\n" ;;
    not-started) extra="${extra}outcome: not-delivered\n" ;;
  esac
  printf -- "---\nid: %s\nscope: %s\ntitle: \"Lot\"\nstatus: %s\n${extra}feature: %s\nrounds: 0\n---\n\nCorps.\n" "$1" "$2" "$4" "$3" > "$ch/$1.md"
  printf '%b' "$(cat "$ch/$1.md")" > "$ch/$1.md"
}
# Branches des lots livrés, comme après leur push : références de suivi créées par des commits
# sans arbre propre (ascendance seule). front-ch-04 descend de core-ch-01.
mkref() { local c; c="$(git -C "$proj" commit-tree "HEAD^{tree}" -p "$2" -m "$1")"; git -C "$proj" update-ref "refs/remotes/origin/$1" "$c"; }
mkref aic/core-ch-01 main
mkref aic/front-ch-04 refs/remotes/origin/aic/core-ch-01
# Chantier « asc » : le lot 01 a demandé le complément 03, a été repris depuis sa branche puis livré.
mkref aic/front-asc-03 main
mkref aic/core-asc-01 refs/remotes/origin/aic/front-asc-03
# Chantier « div » : deux lots livrés de la même fiche, partis tous deux de l'intégration.
mkref aic/core-div-01 main
mkref aic/front-div-02 main
bstate="$(snapshot)"
clot ch-01 core core/double delivered
clot ch-02 core core/double blocked 'host: poste-a\nworktree: /nulle/part\n'
clot ch-03 core core/double running
first_b() { grep -m1 '^BASE:' <<<"$1" || true; }
check "troisième lot : part de la branche du premier" "BASE: origin/aic/core-ch-01 from=ch-01" "$(first_b "$(on base "$ch/ch-03.md")")"
clot ch-02 core core/double not-converged
check "lot non abouti au milieu : jamais une base" "BASE: origin/aic/core-ch-01 from=ch-01" "$(first_b "$(on base "$ch/ch-03.md")")"
clot ch-01 core core/double not-converged
check "aucun lot livré : branche d'intégration" "BASE: origin/main from=integration" "$(first_b "$(on base "$ch/ch-03.md")")"
clot ch-01 core core/double delivered
clot ch-04 front core/demo running 'depends_on:\n  - ch-01\n'
check "autre fiche : part de sa dépendance livrée" "BASE: origin/aic/core-ch-01 from=ch-01" "$(first_b "$(on base "$ch/ch-04.md")")"
clot ch-04 front core/demo planned 'depends_on:\n  - ch-02\n'
out="$(on base "$ch/ch-04.md")"
check "dépendance non livrée : le lot ne part pas" "BASE: not-started dependency=ch-02 status=not-converged" "$(first_b "$out")"
contains "dépendance non livrée : état not-started nommé" "état not-started" "$out"
# Passe Codex du lot 6, N1 : dépendances non indentées lues comme le validateur les accepte.
printf -- '---\nid: ch-04\nscope: front\ntitle: "Lot"\nstatus: planned\ndepends_on:\n- ch-02\nfeature: core/demo\nrounds: 0\n---\n\nCorps.\n' > "$ch/ch-04.md"
clot ch-02 core core/double blocked 'host: poste-a\nworktree: /nulle/part\n'
rc=0; dev check-lot "$ch/ch-04.md" >/dev/null || rc=$?
check "liste de dépendances non indentée : acceptée par le validateur" "0" "$rc"
check "liste non indentée, dépendance bloquée : le lot ne part pas" "BASE: not-started dependency=ch-02 status=blocked" "$(first_b "$(on base "$ch/ch-04.md")")"
printf -- '---\nid: ch-04\nscope: front\ntitle: "Lot"\nstatus: planned\ndepends_on: [ch-01]\nfeature: core/demo\nrounds: 0\n---\n\nCorps.\n' > "$ch/ch-04.md"
check "liste en flux, dépendance livrée : part de sa branche" "BASE: origin/aic/core-ch-01 from=ch-01" "$(first_b "$(on base "$ch/ch-04.md")")"
clot ch-02 core core/double not-converged
rm -f "$ch/ch-04.md"
# Passe Codex du lot 6, N2 : ascendance des branches, jamais l'ordre de création. Le lot 02 dépend
# du lot 01, qui a reçu le complément 03 et a été livré après sa reprise : 02 part de 01.
asc="$tmp/asc"; mkdir -p "$asc"; cp "$ch/coverage.md" "$asc/"
for spec in "asc-01 core delivered depends_on:\n  - asc-03\n" "asc-02 core running depends_on:\n  - asc-01\n" "asc-03 front delivered requested_by: asc-01\n"; do
  read -r i sc stt extra <<< "$spec"
  case "$stt" in delivered) extra="${extra}outcome: to-review\npr: https://example.invalid/pr/$i\n" ;; esac
  printf -- "---\nid: %s\nscope: %s\ntitle: \"Lot\"\nstatus: %s\n${extra}feature: core/double\nrounds: 0\n---\n\nCorps.\n" "$i" "$sc" "$stt" | sed 's/^depends_on:\\n/depends_on:\n/' > "$asc/$i.md"
  printf '%b' "$(cat "$asc/$i.md")" > "$asc/$i.md"
done
rc=0; dev check-lot "$asc"/asc-0*.md >/dev/null || rc=$?
check "chantier asc : fichiers conformes" "0" "$rc"
check "complément livré puis demandeur livré : le suivant part du demandeur" "BASE: origin/aic/core-asc-01 from=asc-01" "$(first_b "$(on base "$asc/asc-02.md")")"
# Deux lots livrés aux branches divergentes : le lot ne part pas, rien n'est choisi au hasard.
div="$tmp/div"; mkdir -p "$div"; cp "$ch/coverage.md" "$div/"
for spec in "div-01 core delivered" "div-02 front delivered" "div-03 core running"; do
  read -r i sc stt <<< "$spec"; extra=""
  [[ "$stt" == delivered ]] && extra="outcome: to-review\npr: https://example.invalid/pr/$i\n"
  printf -- "---\nid: %s\nscope: %s\ntitle: \"Lot\"\nstatus: %s\n${extra}feature: core/double\nrounds: 0\n---\n\nCorps.\n" "$i" "$sc" "$stt" > "$div/$i.md"
  printf '%b' "$(cat "$div/$i.md")" > "$div/$i.md"
done
check "branches divergentes : le lot ne part pas" "BASE: not-started reason=branches-divergentes lots=div-01,div-02" "$(first_b "$(on base "$div/div-03.md")")"
# Branche d'un lot livré absente : refus, aucune décision.
sed -i.bak 's/^scope: front$/scope: back/' "$div/div-02.md"; rm -f "$div/div-02.md.bak"
rc=0; out="$(on base "$div/div-03.md")" || rc=$?
check "branche d'un lot livré introuvable : code 4" "4" "$rc"
contains "branche introuvable : nommée" "origin/aic/back-div-02 du lot livré div-02 introuvable" "$out"
rc=0; out="$(dev base "$ch/ch-03.md")" || rc=$?
check "option éteinte : code 3" "3" "$rc"
printf -- '---\nid: ch-05\nscope: core\n---\n' > "$ch/ch-05.md"
rc=0; out="$(on base "$ch/ch-03.md")" || rc=$?
check "lot non conforme dans le dossier : code 4" "4" "$rc"
contains "lot non conforme : nommé" "ch-05.md" "$out"
rm -f "$ch/ch-05.md"
mv "$ch/coverage.md" "$ch/coverage.sav"
rc=0; out="$(on base "$ch/ch-03.md")" || rc=$?
check "branche d'intégration inconnue : code 4" "4" "$rc"
mv "$ch/coverage.sav" "$ch/coverage.md"
check "base : rien d'écrit ni de créé" "$bstate" "$(snapshot)"

echo "[14/16] lot complémentaire (lot 6) : nominal, chaîne, refus, second besoin"
first_c() { grep -m1 '^COMPLEMENT:' <<<"$1" || true; }
cstate="$(snapshot)"; ch_avant="$(cat "$ch"/*.md)"
check "périmètre annoncé (front) : lot complémentaire ajouté" "COMPLEMENT: add id=ch-04 scope=front requested_by=ch-03 depends_on=—" "$(first_c "$(on complement "$ch/ch-03.md" --scope=front)")"
check "complement : rien d'écrit" "$ch_avant" "$(cat "$ch"/*.md)"
out="$(on complement "$ch/ch-03.md" --scope=back)"
check "périmètre non annoncé : blocage" "COMPLEMENT: blocked reason=périmètre-non-annoncé scope=back" "$(first_c "$out")"
contains "périmètre non annoncé : rien n'est poussé" "rien n'est poussé" "$out"
# Le coordinateur inscrit le lot complémentaire et met le demandeur en attente ; check-lot les accepte.
clot ch-03 core core/double waiting 'depends_on:\n  - ch-04\nhost: poste-a\nworktree: /nulle/part\n'
clot ch-04 front core/double running 'requested_by: ch-03\n'
rc=0; dev check-lot "$ch"/ch-0*.md >/dev/null || rc=$?
check "demandeur waiting et lot complémentaire conformes" "0" "$rc"
# Chaîne : le lot complémentaire demande lui-même un lot complémentaire ; aucun plafond global.
check "chaîne : le lot complémentaire en demande un autre" "COMPLEMENT: add id=ch-05 scope=core requested_by=ch-04 depends_on=—" "$(first_c "$(on complement "$ch/ch-04.md" --scope=core)")"
rc=0; out="$(on complement "$ch/ch-03.md" --scope=front)" || rc=$?
check "demandeur déjà waiting : code 4" "4" "$rc"
# Second besoin après la relance : blocage.
clot ch-04 front core/double delivered 'requested_by: ch-03\n'
clot ch-03 core core/double running 'depends_on:\n  - ch-04\n'
out="$(on complement "$ch/ch-03.md" --scope=front)"
check "second besoin après relance : blocage" "COMPLEMENT: blocked reason=second-besoin complement=ch-04" "$(first_c "$out")"
rc=0; on complement "$ch/ch-03.md" --scope=core >/dev/null 2>&1 || rc=$?
check "même périmètre que le lot : usage, code 2" "2" "$rc"
clot ch-06 core core/double planned
rc=0; out="$(on complement "$ch/ch-06.md" --scope=front)" || rc=$?
check "lot qui n'est pas running : code 4" "4" "$rc"
rm -f "$ch/ch-06.md"
rc=0; dev complement "$ch/ch-03.md" --scope=front >/dev/null 2>&1 || rc=$?
check "option éteinte : code 3" "3" "$rc"
check "complement : aucune référence, aucun fichier du dépôt créé" "$cstate" "$(snapshot)"

echo "[15/16] relance d'un lot bloqué ou en attente (lot 6) ; deux lots d'une même fiche"
first_r() { grep -m1 '^RELAUNCH:' <<<"$1" || true; }
wt_lot="$tmp/dossier-lot-02"; mkdir -p "$wt_lot"
clot ch-02 core core/double blocked "host: poste-a\nworktree: $wt_lot\n"
check "lot bloqué, dossier présent : reprise" "RELAUNCH: resume worktree=$wt_lot base=origin/aic/front-ch-04" "$(first_r "$(on relaunch "$ch/ch-02.md" --host=poste-a)")"
rmdir "$wt_lot"
check "lot bloqué, dossier disparu : départ de zéro" "RELAUNCH: fresh base=origin/aic/front-ch-04 reason=dossier-absent" "$(first_r "$(on relaunch "$ch/ch-02.md" --host=poste-a)")"
mkdir -p "$wt_lot"
check "lot bloqué, autre poste : départ de zéro" "RELAUNCH: fresh base=origin/aic/front-ch-04 reason=autre-poste" "$(first_r "$(on relaunch "$ch/ch-02.md" --host=poste-b)")"
# Lot en attente : lot complémentaire en cours, livré, non livré.
clot ch-03 core core/double waiting "depends_on:\n  - ch-04\nhost: poste-a\nworktree: $wt_lot\n"
clot ch-04 front core/double running 'requested_by: ch-03\n'
check "attente : lot complémentaire en cours" "RELAUNCH: wait complement=ch-04 status=running" "$(first_r "$(on relaunch "$ch/ch-03.md" --host=poste-a)")"
clot ch-04 front core/double delivered 'requested_by: ch-03\n'
check "attente : lot complémentaire livré, reprise depuis sa branche" "RELAUNCH: resume worktree=$wt_lot base=origin/aic/front-ch-04" "$(first_r "$(on relaunch "$ch/ch-03.md" --host=poste-a)")"
clot ch-04 front core/double blocked 'requested_by: ch-03\nhost: poste-a\nworktree: /ailleurs\n'
out="$(on relaunch "$ch/ch-03.md" --host=poste-a)"
check "attente : lot complémentaire non livré, le demandeur devient bloqué" "RELAUNCH: blocked complement=ch-04 status=blocked" "$(first_r "$out")"
contains "le demandeur garde poste et dossier" "garde host et worktree" "$out"
clot ch-04 front core/double not-converged 'requested_by: ch-03\n'
check "attente : lot complémentaire non abouti, blocage" "RELAUNCH: blocked complement=ch-04 status=not-converged" "$(first_r "$(on relaunch "$ch/ch-03.md" --host=poste-a)")"
rc=0; out="$(on relaunch "$ch/ch-01.md")" || rc=$?
check "lot livré : relance refusée, code 4" "4" "$rc"
rc=0; dev relaunch "$ch/ch-02.md" >/dev/null 2>&1 || rc=$?
check "option éteinte : code 3" "3" "$rc"
rmdir "$wt_lot"
# Deux lots d'une même fiche : le second part de la branche du premier ; la fraîcheur passe sur
# chacun sans modification du contrôle (chaque lot ajoute sa ligne au worklog de la fiche).
fr="$tmp/fraicheur"; mkdir -p "$fr/.ai" "$fr/.docs/features/core" "$fr/src"
cp -R "$source_root/.ai/scripts" "$fr/.ai/scripts"; cp "$source_root/.ai/.gitignore" "$fr/.ai/.gitignore"
printf 'docs_root: ".docs"\n' > "$fr/.ai/config.yml"
cat > "$fr/.docs/features/core/lots.md" <<'FICHE'
---
id: lots
scope: core
title: Fiche à deux lots
status: active
type: feature
depends_on: []
touches:
  - src/**
doc:
  level: standard
progress:
  phase: implement
---

# Fiche à deux lots
FICHE
printf '# Worklog\n' > "$fr/.docs/features/core/lots.worklog.md"
printf 'a\n' > "$fr/src/a.sh"; printf 'b\n' > "$fr/src/b.sh"
git init -q -b main "$fr"; git -C "$fr" config user.email essai@example.invalid; git -C "$fr" config user.name essai
git -C "$fr" add -A; git -C "$fr" commit -q -m "chore: base" >/dev/null
fresh() { ( cd "$fr" && bash .ai/scripts/check-feature-freshness.sh "$@" >/dev/null 2>&1 ); }
git -C "$fr" switch -q -c aic/core-lots-01
printf 'a2\n' > "$fr/src/a.sh"; printf -- '- lot 01 : a modifié\n' >> "$fr/.docs/features/core/lots.worklog.md"
git -C "$fr" add -A
rc=0; fresh --staged --strict || rc=$?
check "premier lot : fraîcheur --staged --strict" "0" "$rc"
git -C "$fr" commit -q -m "feat(core): lot 01" >/dev/null
git -C "$fr" switch -q -c aic/core-lots-02 aic/core-lots-01
printf 'b2\n' > "$fr/src/b.sh"; printf -- '- lot 02 : b modifié\n' >> "$fr/.docs/features/core/lots.worklog.md"
git -C "$fr" add -A
rc=0; fresh --staged --strict || rc=$?
check "second lot, parti du premier : fraîcheur --staged --strict" "0" "$rc"
git -C "$fr" commit -q -m "feat(core): lot 02" >/dev/null
rc=0; fresh --base=main --head=HEAD --strict || rc=$?
check "second lot : fraîcheur sur l'historique depuis l'intégration" "0" "$rc"
# Témoin : un lot sans ligne de worklog est refusé (le contrôle n'est pas neutralisé).
git -C "$fr" switch -q -c aic/core-lots-03 aic/core-lots-02
printf 'a3\n' > "$fr/src/a.sh"; git -C "$fr" add -A
rc=0; fresh --staged --strict || rc=$?
check "témoin : lot sans trace de fiche refusé" "1" "$rc"

echo "[16/16] livraison par gravité (lot 9) : revues exigées, sommes par gravité, refus"
# rlot9 <id> [lignes YAML en plus] [corps] : lot running, option allumée.
rlot9() { printf -- "---\nid: %s\nscope: core\ntitle: \"Lot\"\nstatus: running\n%bfeature: core/demo\nrounds: 0\n---\n\n%b" "$1" "${2:-}" "${3:-Corps.\n}" > "$rl/$1.md"; }
DEUX='required_reviews:\n  - adverse\n  - completude\n'
AVF='## À vérifier avant fusion\n\n- [ ] mineur à relire\n'
# Livraison : ni bloquant ni majeur dans les deux revues exigées, mineurs listés dans la section.
rlot9 grav-01 "$DEUX" "$AVF"
out="$(on round "$rl/grav-01.md" --verdict=go --review="adverse,$(fp 1),0,0,2" --review="completude,$(fp 1),0,0,1")"
check "sans bloquant ni majeur, mineurs listés : deliver" "ROUND: deliver rounds=0" "$(first "$out")"
contains "deliver : PR ordinaire" "PR ordinaire" "$out"
contains "ligne canonique : sommes, verdict, empreinte entière, détail dans l'ordre de required_reviews" \
  "- revue 0 : 0 bloquant(s), 0 majeur(s), 3 mineur(s), verdict go, delta $(fp 1), détail adverse=0/0/2 ; completude=0/0/1" "$(cat "$rl/grav-01.md")"
rc=0; dev check-lot "$rl/grav-01.md" >/dev/null || rc=$?
check "après la ronde : fichier de lot conforme" "0" "$rc"
# Plus strict qu'avant : « go avec réserves » qui garde un majeur ouvre une ronde de plus.
rlot9 grav-02
check "go avec réserves avec un majeur : continue" "ROUND: continue rounds=0 next=1" "$(first "$(rv grav-02 "go avec réserves" 0 1)")"
# Manque majeur de complétude malgré un adverse « go » : ronde de plus.
rlot9 grav-03 "$DEUX"
check "complétude avec un majeur, adverse go : continue" "ROUND: continue rounds=0 next=1" \
  "$(first "$(on round "$rl/grav-03.md" --verdict=go --review="adverse,$(fp 1),0,0,0" --review="completude,$(fp 1),0,1,0")")"
# Persistance puis reprise d'une ronde à deux types : la ligne écrite est relue à l'identique.
ligne0="$(grep '^- revue 0 ' "$rl/grav-03.md")"
check "ronde à deux types : sommes et détail inscrits" "- revue 0 : 0 bloquant(s), 1 majeur(s), 0 mineur(s), verdict go, delta $(fp 1), détail adverse=0/0/0 ; completude=0/1/0" "$ligne0"
check "reprise : ronde suivante en baisse, livraison" "ROUND: deliver rounds=1" \
  "$(first "$(on round "$rl/grav-03.md" --verdict=go --review="completude,$(fp 2),0,0,0" --review="adverse,$(fp 2),0,0,0")")"
check "reprise : ligne de la ronde 0 inchangée" "$ligne0" "$(grep '^- revue 0 ' "$rl/grav-03.md")"
contains "reprise : détail dans l'ordre de required_reviews, quel que soit l'ordre des options" "détail adverse=0/0/0 ; completude=0/0/0" "$(grep '^- revue 1 ' "$rl/grav-03.md")"
# Détail incohérent avec les sommes : historique refusé, rien d'écrit.
rlot9 grav-04 "$DEUX" "## Rondes\n\n- revue 0 : 0 bloquant(s), 2 majeur(s), 0 mineur(s), verdict blocked, delta $(fp 1), détail adverse=0/1/0 ; completude=0/0/0\n"
before="$(cat "$rl/grav-04.md")"
rc=0; out="$(on round "$rl/grav-04.md" --verdict=go --review="adverse,$(fp 2),0,0,0" --review="completude,$(fp 2),0,0,0")" || rc=$?
check "détail incohérent avec les sommes : code 4" "4" "$rc"
contains "détail incohérent : nommé" "historique des rondes incohérent" "$out"
check "détail incohérent : fichier intact" "$before" "$(cat "$rl/grav-04.md")"
# Non-convergence sur bloquants et majeurs seulement.
rlot9 grav-05
out=""; for t in "0 3 1" "0 2 5" "0 1 9"; do set -- $t; out="$out$(first "$(rv grav-05 blocked "$1" "$2" "$3")")"$'\n'; done
check "mineurs qui montent, majeurs qui baissent : jamais not-converged" "ROUND: continue rounds=0 next=1
ROUND: continue rounds=1 next=2
ROUND: continue rounds=2 next=3" "${out%$'\n'}"
rlot9 grav-06
for t in "0 2 5" "0 2 3"; do set -- $t; rv grav-06 blocked "$1" "$2" "$3" >/dev/null; done
check "majeurs qui stagnent deux rondes, mineurs qui baissent : not-converged" "ROUND: not-converged rounds=2" "$(first "$(rv grav-06 blocked 0 2 1)")"
# Ligne de l'ancien format : son total compte comme bloquants et majeurs (5, puis 4 : baisse).
rlot9 grav-07 "" "## Rondes\n\n- revue 0 : 5 défaut(s) ouvert(s), verdict blocked\n"
check "ancien format lu comme bloquants et majeurs : baisse, on continue" "ROUND: continue rounds=1 next=2" "$(first "$(rv grav-07 blocked 0 4)")"
check "ancien format puis une stagnation : on continue" "ROUND: continue rounds=2 next=3" "$(first "$(rv grav-07 blocked 0 4)")"
# Refus, code 2, fichier intact.
refus() { # refus <libellé> <fichier> <extrait attendu> <arguments…>
  local lib="$1" f="$2" want="$3" b r=0 o; shift 3
  b="$(cat "$f")"; o="$(on round "$f" "$@")" || r=$?
  check "$lib : code 2" "2" "$r"; contains "$lib : nommé" "$want" "$o"; check "$lib : fichier intact" "$b" "$(cat "$f")"
}
rlot9 grav-08 "$DEUX"
refus "empreintes différentes dans une ronde" "$rl/grav-08.md" "même delta" --verdict=go --review="adverse,$(fp 1),0,0,0" --review="completude,$(fp 2),0,0,0"
refus "ancien --open=" "$rl/grav-08.md" "--review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>" --verdict=go --open=0
refus "revue adverse absente" "$rl/grav-08.md" "adverse" --verdict=go --review="completude,$(fp 1),0,0,0"
refus "revue adverse répétée" "$rl/grav-08.md" "adverse" --verdict=go --review="adverse,$(fp 1),0,0,0" --review="adverse,$(fp 1),0,0,0" --review="completude,$(fp 1),0,0,0"
refus "type répété" "$rl/grav-08.md" "completude" --verdict=go --review="adverse,$(fp 1),0,0,0" --review="completude,$(fp 1),0,0,0" --review="completude,$(fp 1),0,0,0"
refus "type exigé absent" "$rl/grav-08.md" "required_reviews" --verdict=go --review="adverse,$(fp 1),0,0,0"
rlot9 grav-09
refus "type non exigé présent" "$rl/grav-09.md" "required_reviews" --verdict=go --review="adverse,$(fp 1),0,0,0" --review="completude,$(fp 1),0,0,0"
rv grav-09 blocked 0 2 >/dev/null
refus "relance sur un delta inchangé" "$rl/grav-09.md" "delta inchangé" --verdict=go --review="adverse,$(fp 1),0,0,0"
refus "mineurs ouverts sans section À vérifier avant fusion" "$rl/grav-09.md" "## À vérifier avant fusion" --verdict=go --review="adverse,$(fp 2),0,0,1"
rlot9 grav-10 "" "## À vérifier avant fusion\n\n## Rondes\n"
refus "mineurs ouverts, section vide" "$rl/grav-10.md" "## À vérifier avant fusion" --verdict=go --review="adverse,$(fp 1),0,0,2"
# Seules des notes restent : livraison sans section exigée.
rlot9 grav-11
check "seules des notes : deliver sans section" "ROUND: deliver rounds=0" "$(first "$(rv grav-11 go 0 0 0)")"
# Option éteinte avec la nouvelle forme : rien ne change.
rlot9 grav-12; before="$(cat "$rl/grav-12.md")"
rc=0; dev round "$rl/grav-12.md" --verdict=go --review="adverse,$(fp 1),0,0,0" >/dev/null || rc=$?
check "option éteinte, nouvelle forme : code 3" "3" "$rc"
check "option éteinte, nouvelle forme : fichier inchangé" "$before" "$(cat "$rl/grav-12.md")"
for args in "--inconnue" "$rl/grav-12.md $rl/grav-11.md" "$rl/grav-12.md --open=1"; do
  rc=0; dev round ${args} >/dev/null || rc=$?
  check "option éteinte, avant toute lecture des arguments ($args) : code 3" "3" "$rc"
done
check "option éteinte, arguments invalides : fichier inchangé" "$before" "$(cat "$rl/grav-12.md")"
# required_reviews dans check-lot : absente, valide, vide, doublon, type invalide, sans adverse.
rlot9 reqok-01 "required_reviews: [adverse, completude]\n"
rc=0; dev check-lot "$rl/grav-11.md" "$rl/reqok-01.md" >/dev/null || rc=$?
check "required_reviews absente ou valide : check-lot ok" "0" "$rc"
for cas in "vide|required_reviews: []\n|vide" "doublon|required_reviews: [adverse, adverse]\n|répété" \
           "invalide|required_reviews: [adverse, Completude]\n|[a-z0-9-]+" "sansadverse|required_reviews: [completude]\n|adverse"; do
  IFS='|' read -r nom yaml motif <<< "$cas"
  rlot9 "req$nom-01" "$yaml"
  rc=0; out="$(dev check-lot "$rl/req$nom-01.md")" || rc=$?
  check "required_reviews $nom : check-lot code 4" "4" "$rc"
  contains "required_reviews $nom : clé nommée" "required_reviews" "$out"
  contains "required_reviews $nom : motif" "$motif" "$out"
  check "required_reviews $nom : seul motif de refus" "1" "$(printf '%s\n' "$out" | grep -c 'REFUS')"
done
# required_reviews dans le plan : colonne « Revues » ; refus avant toute création.
plan_rev() { # plan_rev <nom> <cellule Revues>
  printf '# Plan\n\n## Lots\n\n| Lot | Périmètre | Fiche | Dépend de | Titre | Revues |\n|---|---|---|---|---|---|\n| 01 | core | core/demo | — | Socle | %s |\n\n## Couverture\n\n| Élément | Lots |\n|---|---|\n%b' "$2" "$COV_DEMO" > "$tmp/$1.md"
  printf '%s\n' "$tmp/$1.md"
}
for cas in "vide|[]|vide" "doublon|[adverse, adverse]|répété" "invalide|[adverse, Completude]|[a-z0-9-]+" "sansadverse|[completude]|adverse" "forme|adverse, completude|[adverse"; do
  IFS='|' read -r nom cell motif <<< "$cas"
  p="$(plan_rev "rev-$nom" "$cell")"
  before="$(snapshot)"
  rc=0; out="$(dev_on plan "rev-$nom" "$p")" || rc=$?
  check "plan, revues $nom : code 4" "4" "$rc"
  contains "plan, revues $nom : nommé" "required_reviews" "$out"
  contains "plan, revues $nom : motif" "$motif" "$out"
  same "plan, revues $nom : rien de créé" "$before" "$(snapshot)"
done
p="$(plan_rev rev-sans "—")"
rc=0; out="$(dev check-plan rev-sans "$p")" || rc=$?
check "plan, revues absentes : check-plan ok" "0" "$rc"
p="$(plan_rev rev-deux "[adverse, completude]")"
rc=0; out="$(dev_on plan rev-deux "$p")" || rc=$?
check "plan avec revues exigées : code 0" "0" "$rc"
lotrev="$(git -C "$origin" show "refs/heads/aic/batch-$today-rev-deux:.docs/batches/$today-rev-deux/rev-deux-01.md" 2>/dev/null || true)"
contains "plan : required_reviews écrite dans le fichier de lot" "required_reviews:
  - adverse
  - completude" "$lotrev"
rm -rf "${cmdtmp:?}"/*; git -C "$proj" worktree prune
# Même empreinte pour la ronde qui livre, la preuve déposée et le delta indexé : check-lot --proof
# compare les trois ; check-review-evidence.sh --require-delta lie de plus la preuve au delta courant.
printf 'lot 9\n' > "$proj/lot9.txt"; git -C "$proj" add lot9.txt
FP="$(cd "$proj" && bash .ai/scripts/delta-fingerprint.sh --staged)"
rlot9 preuve-01
rv preuve-01 blocked 0 1 >/dev/null
check "ronde livrée sur l'empreinte du delta indexé" "ROUND: deliver rounds=1" "$(first "$(on round "$rl/preuve-01.md" --verdict=go --review="adverse,$FP,0,0,0")")"
rev="$proj/.docs/features/core/demo/review"; mkdir -p "$rev"
preuve() { printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: codex\nverdict: go\nsource: adverse-review\nlevel: risky\ncrossed: yes\n---\nRevue : rien de bloquant.\n' "$2" > "$1"; }
preuve "$rev/$today-00000001.md" "$(fp 1)"
rc=0; out="$(cd "$proj" && bash .ai/scripts/check-review-evidence.sh core/demo --staged --require-delta 2>/dev/null)" || rc=$?
check "preuve d'une autre empreinte : refusée (code 1)" "1" "$rc"
absent "preuve d'une autre empreinte : jamais ok" "REVIEW_EVIDENCE: ok" "$out"
preuve "$rev/$today-${FP:7:8}.md" "$FP"
rc=0; out="$(cd "$proj" && bash .ai/scripts/check-review-evidence.sh core/demo --staged --require-delta 2>/dev/null)" || rc=$?
check "preuve de l'empreinte de la ronde livrée : acceptée" "0" "$rc"
rc=0; out="$(on check-lot "$rl/preuve-01.md" --proof="$rev/$today-${FP:7:8}.md")" || rc=$?
check "check-lot --proof : ronde, preuve et delta identiques : code 0" "0" "$rc"
contains "check-lot --proof : livraison ok" "LOT: livraison ok $rl/preuve-01.md delta=$FP" "$out"
rc=0; out="$(on check-lot "$rl/preuve-01.md" --proof="$rev/$today-00000001.md")" || rc=$?
check "check-lot --proof : preuve d'une autre empreinte refusée (code 4)" "4" "$rc"
contains "check-lot --proof : empreintes nommées" "empreintes différentes (ronde $FP, preuve $(fp 1), delta indexé $FP)" "$out"
# Ronde livrée sur A, preuve et delta indexé sur B : refusé (constat bloquant de la revue Codex).
rlot9 preuve-02
check "ronde livrée sur une autre empreinte" "ROUND: deliver rounds=0" "$(first "$(rv preuve-02 go 0 0)")"
rc=0; out="$(on check-lot "$rl/preuve-02.md" --proof="$rev/$today-${FP:7:8}.md")" || rc=$?
check "check-lot --proof : ronde A, preuve et delta B refusés (code 4)" "4" "$rc"
contains "check-lot --proof : ronde A nommée" "empreintes différentes (ronde $(fp 1), preuve $FP, delta indexé $FP)" "$out"
# Dernière ronde qui ne livre pas : refusée.
rlot9 preuve-03
rv preuve-03 "go avec réserves" 0 1 >/dev/null
rc=0; out="$(on check-lot "$rl/preuve-03.md" --proof="$rev/$today-${FP:7:8}.md")" || rc=$?
check "check-lot --proof : dernière ronde sans livraison refusée (code 4)" "4" "$rc"
contains "check-lot --proof : motif" "n'autorise pas la livraison" "$out"
rc=0; on check-lot "$rl/preuve-01.md" "$rl/preuve-02.md" --proof="$rev/$today-${FP:7:8}.md" >/dev/null || rc=$?
check "check-lot --proof avec deux fichiers : usage (code 2)" "2" "$rc"
git -C "$proj" reset -q -- lot9.txt; rm -rf "$proj/lot9.txt" "$rev"

if [[ -s "$failures" ]]; then
  echo "test-dev-batch : $(wc -l < "$failures" | tr -d ' ') échec(s)"
  exit 1
fi
echo "test-dev-batch : OK"
