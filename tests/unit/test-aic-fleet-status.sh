#!/bin/bash
# Contrat aic-fleet-status.sh : état du parc en lecture seule — version
# d'AI Context installée par projet, écart avec la dernière version du modèle,
# copie de travail et dernier fetch. Autonome, sans réseau, dans un dossier
# temporaire nettoyé par trap.

set -euo pipefail

cd "$(dirname "$0")/../.."
SCRIPT="$PWD/.ai/scripts/aic-fleet-status.sh"

TMP="$(mktemp -d)" || { echo "✗ mktemp a échoué" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

g() { git -c user.name=t -c user.email=t@t "$@"; }
fail() { echo "✗ $1 — ligne $2" >&2; exit 1; }

answers() { # <version> <src_path> <fichier>
  printf '_commit: %s\n_src_path: %s\n' "$1" "$2" >"$3"
}

SRC_PATH="/chemin/vers/ai_context"

# ── Dépôt source : tags v1.0.0 .. v1.3.0 ────────────────────────────────────
SOURCE="$TMP/source"
git init -q -b main "$SOURCE"
for v in v1.0.0 v1.1.0 v1.2.0 v1.3.0; do
  echo "$v" >"$SOURCE/version.txt"
  g -C "$SOURCE" add version.txt
  g -C "$SOURCE" commit -q -m "release $v"
  g -C "$SOURCE" tag "$v"
done

ROOT="$TMP/parc"
mkdir -p "$ROOT"

# clone_project <nom> <branche par défaut> <version> [racine] : dépôt nu + clone avec origin/HEAD.
clone_project() {
  local name="$1" branch="$2" version="$3" dest="${4:-$ROOT}" id
  id="$(printf '%s' "$name" | tr -c 'A-Za-z0-9' '_')"
  git init -q --bare -b "$branch" "$TMP/bare-$id.git"
  git init -q -b "$branch" "$TMP/seed-$id"
  answers "$version" "$SRC_PATH" "$TMP/seed-$id/.copier-answers.yml"
  g -C "$TMP/seed-$id" add .copier-answers.yml
  g -C "$TMP/seed-$id" commit -q -m "init"
  g -C "$TMP/seed-$id" push -q "$TMP/bare-$id.git" "$branch"
  git clone -q "$TMP/bare-$id.git" "$dest/$name"
}

# alpha : main, v1.1.0, propre
clone_project alpha main v1.1.0
# beta : master, à jour, une modification non commitée
clone_project beta master v1.3.0
echo "modif" >>"$ROOT/beta/.copier-answers.yml"

# gamma : dépôt sans .copier-answers.yml (ignoré)
git init -q -b main "$ROOT/gamma"
echo x >"$ROOT/gamma/f.txt"
g -C "$ROOT/gamma" add f.txt
g -C "$ROOT/gamma" commit -q -m "init"

# delta : autre modèle (ignoré)
git init -q -b main "$ROOT/delta"
answers v1.0.0 "gh:autre/modele" "$ROOT/delta/.copier-answers.yml"
g -C "$ROOT/delta" add .copier-answers.yml
g -C "$ROOT/delta" commit -q -m "init"

# epsilon : non Git, fichier de réponses vers ai_context
mkdir -p "$ROOT/epsilon"
answers v1.2.0 "$SRC_PATH" "$ROOT/epsilon/.copier-answers.yml"

# zeta : branche locale seulement, sans remote
git init -q -b trunk "$ROOT/zeta"
answers v1.2.0 "$SRC_PATH" "$ROOT/zeta/.copier-answers.yml"
g -C "$ROOT/zeta" add .copier-answers.yml
g -C "$ROOT/zeta" commit -q -m "init"

fingerprint() {
  local d out=""
  for d in "$ROOT"/*/; do
    [[ -d "$d/.git" ]] || continue
    out="$out$(basename "$d"):$(git -C "$d" status --porcelain | tr '\n' '|'):$(git -C "$d" rev-parse HEAD)"$'\n'
  done
  printf '%s' "$out"
}

before="$(fingerprint)"

# ── Format tsv ──────────────────────────────────────────────────────────────
rc=0
tsv="$(bash "$SCRIPT" --format tsv --source "$SOURCE" --root "$ROOT")" || rc=$?
[[ "$rc" -eq 0 ]] || fail "tsv : code retour $rc au lieu de 0" "$LINENO"

t="$(printf '\t')"

line_of() { printf '%s\n' "$tsv" | awk -F '\t' -v n="$1" '$1 == n'; }

alpha="$(line_of alpha)"
beta="$(line_of beta)"
epsilon="$(line_of epsilon)"
zeta="$(line_of zeta)"

# Le dernier fetch d'un clone est la date de FETCH_HEAD, ou « jamais » : lire l'attendu depuis le disque.
fetch_expect() {
  local f
  f="$(git -C "$ROOT/$1" rev-parse --git-path FETCH_HEAD)"
  case "$f" in /*) ;; *) f="$ROOT/$1/$f" ;; esac
  if [[ -e "$f" ]]; then date -r "$f" +%Y-%m-%d; else echo "jamais"; fi
}

exp_alpha="alpha${t}origin/main${t}v1.1.0${t}v1.3.0${t}2 version(s) de retard${t}propre${t}$(fetch_expect alpha)${t}main"
exp_beta="beta${t}origin/master${t}v1.3.0${t}v1.3.0${t}à jour${t}1 modification(s)${t}$(fetch_expect beta)${t}master"
exp_epsilon="epsilon${t}-${t}-${t}v1.3.0${t}non lisible (pas un dépôt Git)${t}-${t}-${t}-"
exp_zeta="zeta${t}branche locale${t}v1.2.0${t}v1.3.0${t}1 version(s) de retard${t}propre${t}jamais${t}trunk"

[[ "$alpha" == "$exp_alpha" ]] || fail "ligne alpha inattendue : [$alpha] attendu [$exp_alpha]" "$LINENO"
[[ "$beta" == "$exp_beta" ]] || fail "ligne beta inattendue : [$beta] attendu [$exp_beta]" "$LINENO"
[[ "$epsilon" == "$exp_epsilon" ]] || fail "ligne epsilon inattendue : [$epsilon]" "$LINENO"
[[ "$zeta" == "$exp_zeta" ]] || fail "ligne zeta inattendue : [$zeta] attendu [$exp_zeta]" "$LINENO"

[[ -z "$(line_of gamma)" ]] || fail "gamma (sans fichier de réponses) doit être ignoré" "$LINENO"
[[ -z "$(line_of delta)" ]] || fail "delta (autre modèle) doit être ignoré" "$LINENO"

header="$(printf '%s\n' "$tsv" | sed -n '1p')"
[[ "$header" == projet${t}* ]] || fail "en-tête tsv absent : [$header]" "$LINENO"
[[ "$(printf '%s\n' "$tsv" | wc -l | tr -d ' ')" -eq 5 ]] || fail "5 lignes attendues (en-tête + 4 projets)" "$LINENO"

# ── Codes de sortie ─────────────────────────────────────────────────────────
rc=0
env -u AIC_FLEET_ROOT bash "$SCRIPT" --source "$SOURCE" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "sans --root ni AIC_FLEET_ROOT : code $rc au lieu de 2" "$LINENO"

rc=0
bash "$SCRIPT" --inconnu --root "$ROOT" >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "argument inconnu : code $rc au lieu de 2" "$LINENO"

# Motif vide : refusé, sinon tout projet Copier (delta, autre modèle) serait retenu.
rc=0
out_vide="$(bash "$SCRIPT" --match "" --source "$SOURCE" --root "$ROOT" 2>/dev/null)" || rc=$?
[[ "$rc" -eq 2 ]] || fail "--match vide : code $rc au lieu de 2" "$LINENO"
[[ "$out_vide" != *vcs-ref* ]] || fail "--match vide : commande proposée malgré le refus" "$LINENO"

# ── AIC_FLEET_ROOT pris en compte (plusieurs dossiers séparés par « : ») ────
mkdir -p "$TMP/vide"
rc=0
env_out="$(AIC_FLEET_ROOT="$TMP/vide:$ROOT" bash "$SCRIPT" --format tsv --source "$SOURCE")" || rc=$?
[[ "$rc" -eq 0 ]] || fail "AIC_FLEET_ROOT : code $rc au lieu de 0" "$LINENO"
[[ "$env_out" == "$tsv" ]] || fail "AIC_FLEET_ROOT : sortie différente de --root" "$LINENO"

# ── Format text ─────────────────────────────────────────────────────────────
rc=0
text="$(bash "$SCRIPT" --source "$SOURCE" --root "$ROOT")" || rc=$?
[[ "$rc" -eq 0 ]] || fail "text : code $rc au lieu de 0" "$LINENO"

alpha_help="$(printf '%s\n' "$text" | awk '/copier update/ && /alpha/')"
[[ "$alpha_help" == "  cd $ROOT/alpha && copier update --trust --vcs-ref=v1.3.0" || "$alpha_help" == "  cd "*"/alpha && copier update --trust --vcs-ref=v1.3.0" ]] || fail "ligne d'aide alpha inattendue : [$alpha_help]" "$LINENO"
[[ "$alpha_help" == *"copier update --trust --vcs-ref=v1.3.0"* ]] || fail "ligne d'aide alpha absente : [$alpha_help]" "$LINENO"
[[ "$alpha_help" != *"à nettoyer"* ]] || fail "alpha est propre : pas de mention de nettoyage" "$LINENO"
[[ -z "$(printf '%s\n' "$text" | awk '/copier update/ && /beta/')" ]] || fail "beta est à jour : pas de ligne d'aide" "$LINENO"
[[ "$text" == *"non lisible (pas un dépôt Git)"* ]] || fail "epsilon absent du tableau text" "$LINENO"

# ── Copie de travail sale en retard : mention de nettoyage ──────────────────
echo "modif" >>"$ROOT/alpha/.copier-answers.yml"
dirty_text="$(bash "$SCRIPT" --source "$SOURCE" --root "$ROOT")"
dirty_help="$(printf '%s\n' "$dirty_text" | awk '/copier update/ && /alpha/')"
[[ "$dirty_help" == *"copie de travail à nettoyer d'abord"* ]] || fail "alpha sale : mention de nettoyage absente" "$LINENO"
git -C "$ROOT/alpha" checkout -q -- .copier-answers.yml

# ── Racine de parc qui est elle-même un dépôt Git (faux projet parent) ──────
PARENT="$TMP/parc-depot"
git init -q -b main "$PARENT"
answers v1.0.0 "$SRC_PATH" "$PARENT/.copier-answers.yml"
g -C "$PARENT" add .copier-answers.yml
g -C "$PARENT" commit -q -m "init"
mkdir -p "$PARENT/ordinaire" "$PARENT/propre-reponses"
echo x >"$PARENT/ordinaire/f.txt"
answers v1.2.0 "$SRC_PATH" "$PARENT/propre-reponses/.copier-answers.yml"
clone_project vrai main v1.2.0 "$PARENT"

rc=0
parent_out="$(bash "$SCRIPT" --format tsv --source "$SOURCE" --root "$PARENT")" || rc=$?
[[ "$rc" -eq 0 ]] || fail "racine dépôt : code $rc au lieu de 0" "$LINENO"
[[ -z "$(printf '%s\n' "$parent_out" | awk -F '\t' '$1 == "ordinaire"')" ]] || fail "sous-dossier ordinaire d'un dépôt parent pris pour un projet" "$LINENO"
parent_vrai="$(printf '%s\n' "$parent_out" | awk -F '\t' '$1 == "vrai"')"
[[ "$parent_vrai" == "vrai${t}origin/main${t}v1.2.0${t}v1.3.0${t}1 version(s) de retard${t}propre${t}"* ]] || fail "vrai projet cloné non lu : [$parent_vrai]" "$LINENO"
parent_resp="$(printf '%s\n' "$parent_out" | awk -F '\t' '$1 == "propre-reponses"')"
[[ "$parent_resp" == "propre-reponses${t}-${t}-${t}v1.3.0${t}non lisible (pas un dépôt Git)${t}-${t}-${t}-" ]] || fail "sous-dossier non autonome avec réponses propres : [$parent_resp]" "$LINENO"

# ── Aide : chemin et tag échappés (espace, apostrophe, point-virgule, $(…)) ─
SAFE="$TMP/parc-sur"
mkdir -p "$SAFE"
EVIL="sp ace';x\$(touch PWNED)"
clone_project "$EVIL" main v1.1.0 "$SAFE"

WORK="$TMP/cwd"
mkdir -p "$WORK"
safe_text="$(bash "$SCRIPT" --source "$SOURCE" --root "$SAFE")"
evil_line="$(printf '%s\n' "$safe_text" | awk '/vcs-ref/ && /PWNED/')"
[[ -n "$evil_line" ]] || fail "ligne d'aide du projet à nom piégé absente" "$LINENO"
evil_cmd="${evil_line#  }"
captured="$(cd "$WORK" && bash -c 'cd() { printf "%s\n" "$@"; }; copier() { printf "%s\n" "$@"; }; '"$evil_cmd")"
expected="$(printf '%s\n' "$(cd "$SAFE" && pwd)/$EVIL" "update" "--trust" "--vcs-ref=v1.3.0")"
[[ "$captured" == "$expected" ]] || fail "aide mal échappée : obtenu [$captured] attendu [$expected]" "$LINENO"
[[ -z "$(find "$TMP" -name PWNED 2>/dev/null)" ]] || fail "un fichier PWNED a été créé : injection exécutée" "$LINENO"

# ── Branche courante ≠ branche lue : aucune commande exécutable ─────────────
BR="$TMP/parc-branches"
mkdir -p "$BR"
clone_project bon main v1.1.0 "$BR"
clone_project autre main v1.1.0 "$BR"
git -C "$BR/autre" checkout -q -b feature
clone_project detache main v1.1.0 "$BR"
git -C "$BR/detache" checkout -q --detach

br_text="$(bash "$SCRIPT" --source "$SOURCE" --root "$BR")"
br_tsv="$(bash "$SCRIPT" --format tsv --source "$SOURCE" --root "$BR")"

[[ -n "$(printf '%s\n' "$br_text" | awk '/copier update/ && /\/bon /')" ]] || fail "bon (sur la branche lue) : commande attendue" "$LINENO"
[[ -z "$(printf '%s\n' "$br_text" | awk '/copier update/ && /autre/')" ]] || fail "autre (branche feature) : aucune commande attendue" "$LINENO"
[[ -z "$(printf '%s\n' "$br_text" | awk '/copier update/ && /detache/')" ]] || fail "detache (HEAD détaché) : aucune commande attendue" "$LINENO"
autre_info="$(printf '%s\n' "$br_text" | awk '/^  autre : /')"
[[ "$autre_info" == "  autre : copie de travail sur feature, pas sur origin/main — se placer sur main avant de mettre à jour" ]] || fail "info autre inattendue : [$autre_info]" "$LINENO"
detache_info="$(printf '%s\n' "$br_text" | awk '/^  detache : /')"
[[ "$detache_info" == "  detache : copie de travail en HEAD détaché, pas sur origin/main — se placer sur main avant de mettre à jour" ]] || fail "info detache inattendue : [$detache_info]" "$LINENO"
[[ "$(printf '%s\n' "$br_tsv" | awk -F '\t' '$1 == "autre" { print $8 }')" == "feature" ]] || fail "branche courante autre absente du tsv" "$LINENO"
[[ "$(printf '%s\n' "$br_tsv" | awk -F '\t' '$1 == "detache" { print $8 }')" == "HEAD détaché" ]] || fail "branche courante detache absente du tsv" "$LINENO"

# Même nom de branche mais amont différent : pas de commande non plus.
clone_project amont main v1.1.0 "$BR"
git -C "$BR/amont" checkout -q -b main2
git -C "$BR/amont" branch -q --unset-upstream 2>/dev/null || true
amont_text="$(bash "$SCRIPT" --source "$SOURCE" --root "$BR")"
[[ -z "$(printf '%s\n' "$amont_text" | awk '/copier update/ && /amont/')" ]] || fail "amont (sans amont) : aucune commande attendue" "$LINENO"

# ── Branche qui suit la branche lue mais pas au même commit ─────────────────
# push_commit <projet> <version> : commit de _commit=<version> poussé sur origin/main.
push_commit() {
  answers "$2" "$SRC_PATH" "$BR/$1/.copier-answers.yml"
  g -C "$BR/$1" commit -q -am "maj $2"
  g -C "$BR/$1" push -q origin main
}
local_commit() { # <projet> <version> : commit local seulement
  answers "$2" "$SRC_PATH" "$BR/$1/.copier-answers.yml"
  g -C "$BR/$1" commit -q -am "local $2"
}
clone_project avance main v1.1.0 "$BR"
local_commit avance v1.0.0
clone_project retard main v1.1.0 "$BR"
push_commit retard v1.2.0
git -C "$BR/retard" reset -q --hard HEAD~1
clone_project diverge main v1.1.0 "$BR"
push_commit diverge v1.2.0
git -C "$BR/diverge" reset -q --hard HEAD~1
local_commit diverge v1.0.0

sync_text="$(bash "$SCRIPT" --source "$SOURCE" --root "$BR")"
for p in avance retard diverge; do
  [[ -z "$(printf '%s\n' "$sync_text" | awk -v n="$p" '/vcs-ref/ && index($0, "/" n " ")')" ]] || fail "$p : aucune commande attendue (HEAD différent de la branche lue)" "$LINENO"
done
[[ "$(printf '%s\n' "$sync_text" | awk '/^  avance : /')" == "  avance : branche main en avance par rapport à origin/main — synchroniser avant de mettre à jour" ]] || fail "info avance inattendue" "$LINENO"
[[ "$(printf '%s\n' "$sync_text" | awk '/^  retard : /')" == "  retard : branche main en retard par rapport à origin/main — synchroniser avant de mettre à jour" ]] || fail "info retard inattendue" "$LINENO"
[[ "$(printf '%s\n' "$sync_text" | awk '/^  diverge : /')" == "  diverge : branche main divergente par rapport à origin/main — synchroniser avant de mettre à jour" ]] || fail "info diverge inattendue" "$LINENO"
[[ -n "$(printf '%s\n' "$sync_text" | awk '/vcs-ref/ && index($0, "/bon ")')" ]] || fail "bon (synchronisé) : commande attendue" "$LINENO"

# ── git status en échec : « état inconnu », jamais « propre » ───────────────
FAILROOT="$TMP/parc-statut"
mkdir -p "$FAILROOT" "$TMP/fakebin"
clone_project casse main v1.1.0 "$FAILROOT"
REAL_GIT="$(command -v git)"
# shellcheck disable=SC2016 # le faux git est écrit tel quel, sans expansion
printf '#!/bin/bash\nfor a in "$@"; do\n  if [ "$a" = status ]; then exit 128; fi\ndone\nexec "%s" "$@"\n' "$REAL_GIT" >"$TMP/fakebin/git"
chmod +x "$TMP/fakebin/git"

rc=0
fail_tsv="$(PATH="$TMP/fakebin:$PATH" bash "$SCRIPT" --format tsv --source "$SOURCE" --root "$FAILROOT")" || rc=$?
[[ "$rc" -eq 0 ]] || fail "git status en échec : code $rc au lieu de 0" "$LINENO"
fail_line="$(printf '%s\n' "$fail_tsv" | awk -F '\t' '$1 == "casse"')"
[[ "$fail_line" == "casse${t}origin/main${t}v1.1.0${t}v1.3.0${t}2 version(s) de retard${t}état inconnu${t}"* ]] || fail "projet à état inconnu : [$fail_line]" "$LINENO"
fail_text="$(PATH="$TMP/fakebin:$PATH" bash "$SCRIPT" --source "$SOURCE" --root "$FAILROOT")"
[[ -z "$(printf '%s\n' "$fail_text" | awk '/vcs-ref/')" ]] || fail "état inconnu : aucune commande attendue" "$LINENO"
[[ "$fail_text" == *"état de la copie de travail inconnu"* ]] || fail "état inconnu : ligne d'information absente" "$LINENO"

# ── Sans écriture temporaire : TMPDIR inexistant ────────────────────────────
rc=0
TMPDIR="$TMP/inexistant" bash "$SCRIPT" --format tsv --source "$SOURCE" --root "$ROOT" >/dev/null 2>"$TMP/err.txt" || rc=$?
[[ "$rc" -eq 0 ]] || fail "TMPDIR inexistant : code $rc ($(cat "$TMP/err.txt"))" "$LINENO"
[[ ! -s "$TMP/err.txt" ]] || fail "TMPDIR inexistant : stderr non vide : $(cat "$TMP/err.txt")" "$LINENO"

# ── Rappel : le script n'utilise aucun here-document ni here-string ─────────
if grep -nE '<<' "$SCRIPT" >/dev/null; then
  fail "here-document ou here-string dans aic-fleet-status.sh" "$LINENO"
fi

# ── Lecture seule : empreinte identique avant et après ──────────────────────
after="$(fingerprint)"
[[ "$before" == "$after" ]] || fail "empreinte modifiée : lecture seule violée" "$LINENO"

echo "✅ test-aic-fleet-status PASS"
