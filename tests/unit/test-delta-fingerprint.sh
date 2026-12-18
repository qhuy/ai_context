#!/bin/bash
# Contrat delta-fingerprint.sh : empreinte stable, sensible à un octet, par mode
# (non commité, staged, plage, TFVC) ; les preuves de revue n'y entrent pas par
# défaut, mais le mode interne de non-régression les inclut avec les worklogs.
# `--list` : la même lecture du delta, un fichier par ligne avec son volume.

set -euo pipefail

cd "$(dirname "$0")/../.."
SCRIPT="$PWD/.ai/scripts/delta-fingerprint.sh"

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
differ() {
  local label="$1" a="$2" b="$3"
  if [ "$a" != "$b" ]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label (empreintes identiques : $a)"
    fails=$((fails + 1))
  fi
}
fp() { bash "$SCRIPT" "$@" 2>/dev/null; }

tmp="$(mktemp -d /tmp/aic-delta-fp-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

# Version HEAD et dépendances : la nouvelle option ne doit changer aucun octet
# de l'empreinte de revue historique quand elle n'est pas demandée.
head_script_dir="$tmp/head-scripts"
mkdir -p "$head_script_dir"
git show HEAD:.ai/scripts/delta-fingerprint.sh > "$head_script_dir/delta-fingerprint.sh"
git show HEAD:.ai/scripts/_lib.sh > "$head_script_dir/_lib.sh"
git show HEAD:.ai/scripts/_vcs.sh > "$head_script_dir/_vcs.sh"
HEAD_SCRIPT="$head_script_dir/delta-fingerprint.sh"
head_fp() { bash "$HEAD_SCRIPT" "$@" 2>/dev/null; }

# --- Usage -------------------------------------------------------------------
rc=0; bash "$SCRIPT" --inconnu >/dev/null 2>&1 || rc=$?
check "argument inconnu : erreur d'usage" "2" "$rc"
rc=0; bash "$SCRIPT" --base=a >/dev/null 2>&1 || rc=$?
check "--base sans --head : erreur d'usage" "2" "$rc"

# --- Dépôt sans commit : non suivi seulement ---------------------------------
git init -q "$tmp/repo"
cd "$tmp/repo"
git config user.email test@example.com
git config user.name test
check "dépôt vierge sans fichier : delta vide" "DELTA: empty" "$(fp)"
printf 'a\n' > nouveau.txt
sans_head="$(fp)"
case "$sans_head" in sha256:*) echo "  ✓ dépôt sans commit : empreinte rendue" ;; *) echo "  ✗ dépôt sans commit : $sans_head"; fails=$((fails + 1)) ;; esac
rm nouveau.txt

# --- Modification à taille égale dans la même seconde (racy git) ---------------
# Un index temporaire copié sans son horodatage rendrait ce delta invisible.
for i in 1 2 3 4 5; do
  printf 'aaaa%s\n' "$i" > racy.txt
  git add racy.txt; git commit -qm "racy $i"
  printf 'bbbb%s\n' "$i" > racy.txt
  racy="$(fp)"
  case "$racy" in sha256:*) ;; *) echo "  ✗ racy git (tour $i) : delta vu vide ($racy)"; fails=$((fails + 1)) ;; esac
done
echo "  ✓ racy git : cinq modifications à taille égale toutes vues"
git rm -qf racy.txt; git commit -qm "fin racy"

# --- Delta non commité --------------------------------------------------------
printf 'contenu initial\n' > suivi.txt
git add suivi.txt
git commit -qm init
check "arbre propre : delta vide" "DELTA: empty" "$(fp)"
check "arbre propre --staged : delta vide" "DELTA: empty" "$(fp --staged)"

printf 'modifie\n' > suivi.txt
f1="$(fp)"
case "$f1" in sha256:????????????????????????????????????????????????????????????????) echo "  ✓ format sha256:<64 hex>" ;; *) echo "  ✗ format inattendu : $f1"; fails=$((fails + 1)) ;; esac
check "empreinte stable d'un appel à l'autre" "$f1" "$(fp)"
printf 'modifiE\n' > suivi.txt
differ "un octet modifié change l'empreinte" "$f1" "$(fp)"

printf 'modifie\n' > suivi.txt
printf 'non suivi\n' > extra.txt
f2="$(fp)"
differ "un fichier non suivi change l'empreinte" "$f1" "$f2"
printf 'non suiv1\n' > extra.txt
differ "le contenu d'un fichier non suivi compte" "$f2" "$(fp)"
printf 'non suivi\n' > extra.txt

# Mode-indépendance : tout stagé, la même matière donne la même empreinte.
git add -A
check "tout stagé : --staged = non commité" "$f2" "$(fp --staged)"
check "tout stagé : non commité inchangé" "$f2" "$(fp)"

# --- Preuves de revue exclues ---------------------------------------------------
mkdir -p .docs/features/quality/exemple/review
printf -- '---\ndelta: x\n---\nrevue\n' > .docs/features/quality/exemple/review/2026-10-04-abcd1234.md
check "preuve non suivie : empreinte inchangée" "$f2" "$(fp)"
git add .docs
check "preuve stagée : empreinte inchangée" "$f2" "$(fp --staged)"
printf 'autre doc\n' > .docs/features/quality/exemple.md
git add .docs/features/quality/exemple.md
differ "un document feature voisin, lui, compte" "$f2" "$(fp --staged)"
git rm -q --cached .docs/features/quality/exemple.md 2>/dev/null || true
rm -f .docs/features/quality/exemple.md

# --- Plage ----------------------------------------------------------------------
git commit -qm "delta"
r1="$(fp --base=HEAD~1 --head=HEAD)"
case "$r1" in sha256:*) echo "  ✓ plage : empreinte rendue" ;; *) echo "  ✗ plage : $r1"; fails=$((fails + 1)) ;; esac
check "plage : stable" "$r1" "$(fp --base=HEAD~1 --head=HEAD)"
check "plage : arbre commité sans delta local" "DELTA: empty" "$(fp)"
check "plage identique au delta relu avant commit" "$f2" "$r1"
printf 'suite\n' >> suivi.txt; git commit -qam "suite"
differ "plage différente, empreinte différente" "$r1" "$(fp --base=HEAD~1 --head=HEAD)"
check "plage vide : delta vide" "DELTA: empty" "$(fp --base=HEAD --head=HEAD)"

# --- Insensible à la config locale de git -----------------------------------------
printf 'x\n' > suivi.txt
c1="$(fp)"
git config core.abbrev 4
git config diff.noprefix true
check "config diff locale sans effet" "$c1" "$(fp)"
git config --unset core.abbrev; git config --unset diff.noprefix
git checkout -q -- suivi.txt

# --- Une erreur n'est jamais un delta vide ---------------------------------------------
rc=0; err_out="$(bash "$SCRIPT" --base=inexistante --head=HEAD 2>/dev/null)" || rc=$?
check "ref inexistante : DELTA: error" "1" "$(printf '%s\n' "$err_out" | sed -n 1p | grep -c '^DELTA: error reason=ref-introuvable$')"
check "ref inexistante : code 1" "1" "$rc"
rc=0; err_out="$(bash "$SCRIPT" --base=HEAD --head=inexistante 2>/dev/null)" || rc=$?
check "head inexistante : code 1" "1" "$rc"
check "head inexistante : jamais DELTA: empty" "0" "$(printf '%s\n' "$err_out" | grep -c 'empty')"
# Index illisible : `git add` sur l'index temporaire échoue.
printf 'corrompu' > "$tmp/mauvais-index"
rc=0; err_out="$(GIT_INDEX_FILE="$tmp/mauvais-index" bash "$SCRIPT" --staged 2>/dev/null)" || rc=$?
check "index corrompu (--staged) : code 1" "1" "$rc"
check "index corrompu : DELTA: error" "1" "$(printf '%s\n' "$err_out" | sed -n 1p | grep -c '^DELTA: error')"

# --- Exclusions à profondeur exacte ------------------------------------------------------------
printf 'v\n' > suivi.txt
git add -A; git commit -qm "base exclusions" 2>/dev/null || true
printf 'w\n' > suivi.txt
base_fp="$(fp)"
regression_base_fp="$(fp --include-review-artifacts)"
check "mode non-régression sans artefact : même matière" "$base_fp" "$regression_base_fp"
mkdir -p .docs/features/quality/exemple/review/sous .docs/features/quality/exemple
printf 'preuve\n' > .docs/features/quality/exemple/review/2026-10-04-abcd1234.md
check "preuve exacte exclue" "$base_fp" "$(fp)"
regression_proof_fp="$(fp --include-review-artifacts)"
differ "mode non-régression : preuve non suivie incluse" "$regression_base_fp" "$regression_proof_fp"
printf 'journal\n' > .docs/features/quality/exemple.worklog.md
check "worklog exclu" "$base_fp" "$(fp)"
regression_worklog_fp="$(fp --include-review-artifacts)"
differ "mode non-régression : worklog non suivi inclus" "$regression_proof_fp" "$regression_worklog_fp"
mkdir -p .docs/features/quality/sous
printf 'journal\n' > .docs/features/quality/sous/profond.worklog.md
check "worklog en sous-dossier exclu" "$base_fp" "$(fp)"
differ "mode non-régression : worklog profond inclus" "$regression_worklog_fp" "$(fp --include-review-artifacts)"
printf 'echo cache\n' > .docs/features/quality/exemple/review/cache.sh
differ "du code sous review/ compte" "$base_fp" "$(fp)"
rm .docs/features/quality/exemple/review/cache.sh
printf 'x\n' > .docs/features/quality/exemple/review/sous/profond.md
differ "un .md sous review/<sous-dossier> compte" "$base_fp" "$(fp)"
rm .docs/features/quality/exemple/review/sous/profond.md
printf 'x\n' > .docs/features/quality/exemple/review/2026-10-04-abcd1234.md.log
differ "un .log à côté de la preuve compte" "$base_fp" "$(fp)"
rm .docs/features/quality/exemple/review/2026-10-04-abcd1234.md.log
mkdir -p .docs/features/quality/review; printf 'x\n' > .docs/features/quality/review/note.md
differ "review/ sans <id> (profondeur 2) compte" "$base_fp" "$(fp)"
rm .docs/features/quality/review/note.md
rm -rf .docs

# --- Compatibilité exacte avec HEAD et combinaisons du mode de non-régression -------
cd "$tmp"
git init -q repo-head-parity
cd repo-head-parity
git config user.email test@example.com
git config user.name test
mkdir -p .docs/features/quality/exemple/review
printf 'v1\n' > code.txt
printf 'journal v1\n' > .docs/features/quality/exemple.worklog.md
printf 'revue v1\n' > .docs/features/quality/exemple/review/2026-10-17-abcd1234.md
git add -A; git commit -qm base
printf 'v2\n' > code.txt
printf 'journal v2\n' > .docs/features/quality/exemple.worklog.md
printf 'revue v2\n' > .docs/features/quality/exemple/review/2026-10-17-abcd1234.md
head_review_fp="$(head_fp)"
check "empreinte de revue : identique à HEAD avec worklog et preuve modifiés" "$head_review_fp" "$(fp)"
head_review_list="$(head_fp --list)"
check "liste de revue : identique à HEAD avec worklog et preuve modifiés" "$head_review_list" "$(fp --list)"
regression_fp="$(fp --include-review-artifacts)"
differ "mode non-régression : empreinte distincte de la revue" "$head_review_fp" "$regression_fp"
regression_list="$(printf '1\t1\t.docs/features/quality/exemple.worklog.md\n1\t1\t.docs/features/quality/exemple/review/2026-10-17-abcd1234.md\n1\t1\tcode.txt')"
check "--list --include-review-artifacts : combinaison supportée" "$regression_list" \
  "$(fp --list --include-review-artifacts)"
git add -A
check "--staged --include-review-artifacts : combinaison supportée" "$regression_fp" \
  "$(fp --staged --include-review-artifacts)"
check "--staged --list --include-review-artifacts : combinaison supportée" "$regression_list" \
  "$(fp --staged --list --include-review-artifacts)"
cd "$tmp/repo"

# --- Aucun hook git déclenché ------------------------------------------------------------------
mkdir -p .git/hooks
printf '#!/bin/sh\ntouch "%s/hook-ran"\n' "$tmp" > .git/hooks/post-index-change
chmod +x .git/hooks/post-index-change
printf 'hook\n' > hook-probe.txt
git add hook-probe.txt
check "sonde : le hook post-index-change se déclenche sur un git add réel" "present" "$([ -e "$tmp/hook-ran" ] && echo present || echo absent)"
rm -f "$tmp/hook-ran"
printf 'hook2\n' > hook-probe2.txt
fp >/dev/null
check "empreinte non commitée : aucun hook déclenché" "absent" "$([ -e "$tmp/hook-ran" ] && echo present || echo absent)"
rm -f .git/hooks/post-index-change
git rm -qf --cached hook-probe.txt; rm -f hook-probe.txt hook-probe2.txt

# --- Provider sans périmètre ---------------------------------------------------
rc=0; none_out="$(AI_CONTEXT_VCS_PROVIDER=none bash "$SCRIPT" 2>/dev/null)" || rc=$?
check "provider none : périmètre indisponible (code 1)" "1" "$rc"
check "provider none : DELTA: error" "1" "$(printf '%s\n' "$none_out" | sed -n 1p | grep -c '^DELTA: error reason=provider-sans-perimetre$')"

# --- TFVC (faux client tf) -------------------------------------------------------
mkdir -p .ai bin
printf 'racine\n' > .ai/index.md
cat > bin/tf <<'FAKE_TF'
#!/bin/sh
case "$1" in
  status)
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      printf '  Server item: $/Project/%s\n  Change: edit\n  Local item: [MACHINE] %s/%s\n\n' "$rel" "$FAKE_ROOT" "$rel"
    done < "$FAKE_LIST"
    ;;
  *) exit 1 ;;
esac
FAKE_TF
chmod +x bin/tf
printf 'suivi.txt\n' > "$tmp/pending.txt"
export FAKE_LIST="$tmp/pending.txt" FAKE_ROOT="$PWD"
printf 'v1\n' > suivi.txt
t1="$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc fp)"
case "$t1" in sha256:*) echo "  ✓ TFVC : empreinte rendue" ;; *) echo "  ✗ TFVC : $t1"; fails=$((fails + 1)) ;; esac
check "TFVC : stable" "$t1" "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc fp)"
mkdir -p .docs/features/s/i/review
printf 'journal\n' > .docs/features/s/i.worklog.md
printf 'revue\n' > .docs/features/s/i/review/2026-10-04-abcd1234.md
printf 'suivi.txt\n.docs/features/s/i.worklog.md\n.docs/features/s/i/review/2026-10-04-abcd1234.md\n' > "$tmp/pending.txt"
check "TFVC : artefacts de revue exclus par défaut" "$t1" "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc fp)"
differ "TFVC : mode non-régression inclut les artefacts de revue" "$t1" \
  "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc fp --include-review-artifacts)"
printf 'suivi.txt\n' > "$tmp/pending.txt"
printf 'v2\n' > suivi.txt
differ "TFVC : un octet modifié change l'empreinte" "$t1" "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc fp)"
printf '#!/bin/sh\nexit 1\n' > bin/tf-ko
mkdir -p bin-ko; cp bin/tf-ko bin-ko/tf; chmod +x bin-ko/tf
rc=0; tf_out="$(PATH="$PWD/bin-ko:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc bash "$SCRIPT" 2>/dev/null)" || rc=$?
check "TFVC : tf status en échec, code 1" "1" "$rc"
check "TFVC : tf status en échec, DELTA: error" "1" "$(printf '%s\n' "$tf_out" | sed -n 1p | grep -c '^DELTA: error')"
rc=0; PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc bash "$SCRIPT" --base=a --head=b >/dev/null 2>&1 || rc=$?
check "TFVC : plage refusée (code 2)" "2" "$rc"
: > "$tmp/pending.txt"
check "TFVC : aucun pending : delta vide" "DELTA: empty" "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc fp)"
check "TFVC --list, aucun pending : delta vide" "DELTA: empty" "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc bash "$SCRIPT" --list 2>/dev/null)"
printf 'suivi.txt\n' > "$tmp/pending.txt"
check "TFVC --list : compte illisible, jamais 0" "$(printf '?\t?\tsuivi.txt')" "$(PATH="$PWD/bin:$PATH" AI_CONTEXT_VCS_PROVIDER=tfvc bash "$SCRIPT" --list 2>/dev/null)"

# --- --list : même lecture, fichier par fichier -------------------------------------
cd "$tmp"
git init -q repo-list
cd repo-list
git config user.email test@example.com
git config user.name test
printf '1\n2\n3\n' > a.txt
git add a.txt; git commit -qm base
printf '1\n2x\n3\n4\n5\n' > a.txt
printf 'u\nv\n' > c.txt
printf '\000\001\002\n' > d.bin
mkdir -p .docs/features/s/i/review
printf 'journal\n' > .docs/features/s/i.worklog.md
printf '%s\n' '---' 'delta: x' '---' 'revue' > .docs/features/s/i/review/2026-10-04-abcd1234.md
printf 'a.txt\n' > "$tmp/ref-paths.txt"
lst="$(bash "$SCRIPT" --list 2>/dev/null)"
check "--list : fichier modifié, nouveau et binaire (preuve et worklog exclus)" \
  "$(printf '3\t1\ta.txt\n2\t0\tc.txt\n?\t?\td.bin')" "$lst"
case "$(fp)" in sha256:*) echo "  ✓ --list n'altère pas la sortie par défaut" ;; *) echo "  ✗ sortie par défaut modifiée"; fails=$((fails + 1)) ;; esac
check "--list --staged, rien d'indexé : delta vide" "DELTA: empty" "$(bash "$SCRIPT" --list --staged 2>/dev/null)"
git add a.txt c.txt
check "--list --staged : seulement l'index" "$(printf '3\t1\ta.txt\n2\t0\tc.txt')" "$(bash "$SCRIPT" --list --staged 2>/dev/null)"
git commit -qm second
check "--list --base/--head : la plage" "$(printf '3\t1\ta.txt\n2\t0\tc.txt')" "$(bash "$SCRIPT" --list --base=HEAD~1 --head=HEAD 2>/dev/null)"
rc=0; out="$(bash "$SCRIPT" --list --base=inexistante --head=HEAD 2>/dev/null)" || rc=$?
check "--list : référence inexistante, code 1" "1" "$rc"
check "--list : référence inexistante, DELTA: error (jamais un delta vide)" "1" "$(printf '%s\n' "$out" | sed -n 1p | grep -c '^DELTA: error')"
rc=0; bash "$SCRIPT" --list --base=a >/dev/null 2>&1 || rc=$?
check "--list --base sans --head : erreur d'usage" "2" "$rc"

# --- Mode « fiches hors VCS » : <docs_root>/ ignoré par git ---------------------------
# Un motif d'exclusion visant un dossier ignoré faisait échouer `git add` (delta illisible).
cd "$tmp"
git init -q repo-hors-vcs
cd repo-hors-vcs
git config user.email test@example.com
git config user.name test
printf '/.docs/\n' > .gitignore
printf 'v1\n' > code.txt
git add .gitignore code.txt; git commit -qm base
mkdir -p .docs/features/s/i/review
printf 'fiche\n' > .docs/features/s/i.md
printf 'journal\n' > .docs/features/s/i.worklog.md
printf 'revue\n' > .docs/features/s/i/review/2026-10-04-abcd1234.md
check "hors VCS, arbre propre : delta vide" "DELTA: empty" "$(fp)"
printf 'v2\n' > code.txt
hv="$(fp)"
case "$hv" in sha256:*) echo "  ✓ hors VCS : empreinte rendue" ;; *) echo "  ✗ hors VCS : $hv"; fails=$((fails + 1)) ;; esac
check "hors VCS --list : seul le code suivi" "$(printf '1\t1\tcode.txt')" "$(bash "$SCRIPT" --list 2>/dev/null)"
git add code.txt
check "hors VCS --staged : même empreinte" "$hv" "$(fp --staged)"
git reset -q
# Fichiers suivis (ajout forcé) sous le dossier ignoré : une fiche compte, preuve et worklog restent exclus.
git add -f .docs/features/s/i.md .docs/features/s/i.worklog.md .docs/features/s/i/review/2026-10-04-abcd1234.md
git commit -qm "fiches suivies sous dossier ignoré"
printf 'journal 2\n' >> .docs/features/s/i.worklog.md
printf 'revue 2\n' >> .docs/features/s/i/review/2026-10-04-abcd1234.md
check "hors VCS, suivis : preuve et worklog modifiés exclus" "$hv" "$(fp)"
printf 'fiche 2\n' >> .docs/features/s/i.md
check "hors VCS, suivis : la fiche modifiée compte" \
  "$(printf '1\t1\tcode.txt\n1\t0\t.docs/features/s/i.md' | LC_ALL=C sort -t "$(printf '\t')" -k3)" \
  "$(bash "$SCRIPT" --list 2>/dev/null | LC_ALL=C sort -t "$(printf '\t')" -k3)"

# --- Exclusions appliquées dès l'ajout : un filtre obligatoire en échec ---------------
# Un worklog ou une preuve exclus ne passent jamais par les filtres git : leur échec ne
# bloque pas le delta utile ; le même filtre sur le code donne une erreur, jamais un vide.
cd "$tmp"
git init -q repo-filtre
cd repo-filtre
git config user.email test@example.com
git config user.name test
git config filter.casse.clean false
git config filter.casse.required true
printf '*.worklog.md filter=casse\n*/review/*.md filter=casse\n' > .gitattributes
printf 'v1\n' > code.txt
git add .gitattributes code.txt; git commit -qm base
mkdir -p .docs/features/s/i/review
printf 'journal\n' > .docs/features/s/i.worklog.md
printf 'revue\n' > .docs/features/s/i/review/2026-10-04-abcd1234.md
printf 'v2\n' > code.txt
fl="$(fp)" || true
case "$fl" in sha256:*) echo "  ✓ filtre en échec sur des fichiers exclus : empreinte rendue" ;; *) echo "  ✗ filtre sur fichiers exclus : $fl"; fails=$((fails + 1)) ;; esac
check "filtre en échec sur des fichiers exclus : --list" "$(printf '1\t1\tcode.txt')" "$(bash "$SCRIPT" --list 2>/dev/null)"
rc=0; out="$(bash "$SCRIPT" --include-review-artifacts 2>/dev/null)" || rc=$?
check "empreinte de non-régression impossible : code 1" "1" "$rc"
check "empreinte de non-régression impossible : erreur explicite, jamais vide" "DELTA: error reason=git-add-en-echec" "$out"
# Écritures non canoniques de docs_root : motif d'ajout identique à celui du diff, mêmes exclusions.
for root in ./.docs .//.docs .docs/; do
  r="$(AI_CONTEXT_DOCS_ROOT="$root" bash "$SCRIPT" 2>/dev/null)" || true
  check "docs_root '$root' : même empreinte que .docs" "$fl" "$r"
  check "docs_root '$root' --list : seul le code" "$(printf '1\t1\tcode.txt')" "$(AI_CONTEXT_DOCS_ROOT="$root" bash "$SCRIPT" --list 2>/dev/null)"
done
printf 'code.txt filter=casse\n' >> .gitattributes
rc=0; out="$(bash "$SCRIPT" 2>/dev/null)" || rc=$?
check "filtre en échec sur le code : code 1" "1" "$rc"
check "filtre en échec sur le code : DELTA: error, jamais vide" "DELTA: error reason=git-add-en-echec" "$out"

# --- docs_root sans point initial (classe [d]) et forme non canonique hors VCS -------------
cd "$tmp"
git init -q repo-docs
cd repo-docs
git config user.email test@example.com
git config user.name test
git config filter.casse.clean false
git config filter.casse.required true
printf '*.worklog.md filter=casse\n*/review/*.md filter=casse\n' > .gitattributes
printf 'v1\n' > code.txt
git add .gitattributes code.txt; git commit -qm base
mkdir -p docs/features/s/i/review
printf 'journal\n' > docs/features/s/i.worklog.md
printf 'revue\n' > docs/features/s/i/review/2026-10-04-abcd1234.md
printf 'v2\n' > code.txt
dd="$(AI_CONTEXT_DOCS_ROOT=docs bash "$SCRIPT" 2>/dev/null)" || true
case "$dd" in sha256:*) echo "  ✓ docs_root 'docs', dépôt ordinaire : exclus jamais filtrés" ;; *) echo "  ✗ docs_root 'docs', dépôt ordinaire : $dd"; fails=$((fails + 1)) ;; esac
printf '/docs/\n' > .gitignore
git add .gitignore; git commit -qm "docs ignoré"
dh="$(AI_CONTEXT_DOCS_ROOT=docs bash "$SCRIPT" 2>/dev/null)" || true
case "$dh" in sha256:*) echo "  ✓ docs_root 'docs', hors VCS : empreinte rendue" ;; *) echo "  ✗ docs_root 'docs', hors VCS : $dh"; fails=$((fails + 1)) ;; esac
check "docs_root 'docs', hors VCS --list : seul le code" "$(printf '1\t1\tcode.txt')" "$(AI_CONTEXT_DOCS_ROOT=docs bash "$SCRIPT" --list 2>/dev/null)"
# Racine contenant « : » (forme d'un chemin absolu Windows) : motif littéral de la base, jamais la classe.
# Dossier réellement nommé « C: » (POSIX) et ignoré : même erreur explicite que la base.
mkdir -p "C:/.docs/features/s"
printf 'fiche\n' > "C:/.docs/features/s/i.md"
printf '/C:/\n' >> .gitignore
git add .gitignore; git commit -qm "racine C: ignorée"
rc=0; out="$(AI_CONTEXT_DOCS_ROOT=C:/.docs bash "$SCRIPT" 2>/dev/null)" || rc=$?
check "docs_root 'C:/.docs' ignoré : motif littéral, erreur explicite" "DELTA: error reason=git-add-en-echec" "$out"
# Preuve et worklog suivis (ajout forcé) sous le dossier ignoré, filtre obligatoire en échec : jamais filtrés.
# Préparation : filtre neutralisé le temps de l'ajout (sinon l'ajout forcé échoue lui-même).
git -c filter.casse.clean=cat add -f docs/features/s/i.worklog.md docs/features/s/i/review/2026-10-04-abcd1234.md
git -c filter.casse.clean=cat commit -qm "exclus suivis sous dossier ignoré"
[ "$(git ls-files docs/features/s | wc -l | tr -d ' ')" = "2" ] || { echo "  ✗ préparation : exclus non suivis"; fails=$((fails + 1)); }
printf 'journal 2\n' >> docs/features/s/i.worklog.md
printf 'revue 2\n' >> docs/features/s/i/review/2026-10-04-abcd1234.md
d2="$(AI_CONTEXT_DOCS_ROOT=docs bash "$SCRIPT" 2>/dev/null)" || true
case "$d2" in sha256:*) echo "  ✓ exclus suivis sous dossier ignoré, filtre en échec : empreinte rendue" ;; *) echo "  ✗ exclus suivis sous dossier ignoré : $d2"; fails=$((fails + 1)) ;; esac
check "exclus suivis sous dossier ignoré --list : seul le code" "$(printf '1\t1\tcode.txt')" "$(AI_CONTEXT_DOCS_ROOT=docs bash "$SCRIPT" --list 2>/dev/null)"
# Réserve assumée : une écriture non canonique et ignorée garde le comportement d'origine (erreur explicite).
rc=0; out="$(AI_CONTEXT_DOCS_ROOT=./docs bash "$SCRIPT" 2>/dev/null)" || rc=$?
check "docs_root './docs' hors VCS : erreur explicite, jamais vide" "DELTA: error reason=git-add-en-echec" "$out"

cd - >/dev/null
echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-delta-fingerprint : PASS"
else
  echo "❌ test-delta-fingerprint : $fails assertion(s) en échec"
  exit 1
fi
