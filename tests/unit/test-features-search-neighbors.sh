#!/bin/bash
# test-features-search-neighbors.sh — core/rule-reference-search.
#
# La recherche ordinaire montre aussi les références des dépôts déclarés
# (.ai/neighbors.local, AI_CONTEXT_NEIGHBOR_REPOS, knowledge.reference_repos) :
# fiches reference et contract seulement, avec le dépôt, l'applicabilité et le
# lien à recopier. Dépôt illisible : recherche annoncée incomplète, jamais un
# silence. Le dépôt voisin n'est ni écrit ni exécuté. Sans dépôt déclaré, rien
# ne change.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-features-search-neighbors.XXXXXX")"
tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_DOCS_ROOT

fail() {
  echo "✗ $*" >&2
  exit 1
}

make_repo() {
  # make_repo <dossier> <docs_root>
  local dir="$1" docs="$2" script
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema" "$dir/.ai/project" "$dir/$docs/features"
  for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh build-feature-index.sh features-search.sh; do
    cp "$repo_root/.ai/scripts/$script" "$dir/.ai/scripts/$script"
  done
  cp "$repo_root/.ai/schema/feature.schema.json" "$dir/.ai/schema/"
  cp "$repo_root/.ai/.gitignore" "$dir/.ai/.gitignore"
  printf 'docs_root: "%s"\nproject_id: "%s"\n' "$docs" "$(basename "$dir")" > "$dir/.ai/config.yml"
}

fiche() {
  # fiche <dossier des fiches> <scope> <id> <statut> <type> <titre>
  mkdir -p "$1/features/$2"
  printf -- '---\nid: %s\nscope: %s\ntitle: "%s"\nstatus: %s\ntype: %s\ndepends_on: []\ntouches: []\n---\n\n# %s\n\n## Règle\n\nTexte.\n' \
    "$3" "$2" "$6" "$4" "$5" "$6" > "$1/features/$2/$3.md"
}

state() { (cd "$1" && find . -type f -exec cksum {} + | LC_ALL=C sort); }

a="$tmp/a"; b="$tmp/b"; c="$tmp/c"
make_repo "$a" .docs
make_repo "$b" .docs
make_repo "$c" documentation
(cd "$a" && git init -q)
# B et C restent hors Git : un voisin TFVC n'a pas de dossier .git.

fiche "$a/.docs" front ecran-connexion active feature "Écran de connexion second facteur"
fiche "$b/.docs" regle second-facteur draft reference "Second facteur"
fiche "$b/.docs" regle connexion-duree active reference "Durée de connexion après un second facteur"
fiche "$b/.docs" back livraison-second-facteur active feature "Second facteur livré"
fiche "$c/documentation" regle remise-fidelite active contract "Remise de fidélité"

search() { (cd "$a" && bash .ai/scripts/features-search.sh "$@"); }

# --- Aucun dépôt déclaré : rien ne change ------------------------------------
out="$(search second facteur)" || fail "sans voisin : code 0 attendu"
[[ "$out" != *"dépôts déclarés"* && "$out" != *"incomplète"* ]] || fail "sans voisin : aucun bloc attendu ($out)"
jq -e 'length == 1 and all(.[]; has("repo") or has("uri") or has("applicable") | not)' >/dev/null \
  <<<"$(search --json second facteur)" || fail "sans voisin : JSON inchangé attendu"
if search remise fidelite >/dev/null; then fail "sans voisin : aucune fiche, code 1 attendu"; fi

# --- Dépôts déclarés ---------------------------------------------------------
printf '# poste de test\nrepo-b=../b\nrepo-c=%s\nalias-b=../b\nmoi=.\n' "$c" > "$a/.ai/neighbors.local"
# Constructeur piégé chez le voisin : jamais exécuté.
printf '#!/bin/bash\n: > "%s/execute"\n' "$tmp" > "$b/.ai/scripts/build-feature-index.sh"
state "$b" > "$tmp/b.avant"; state "$c" > "$tmp/c.avant"

json="$(search --json second facteur)" || fail "avec voisins : code 0 attendu"
jq -e '[.[] | select(.repo == null)] | length == 1 and .[0].id == "ecran-connexion" and (.[0] | has("applicable") | not)' \
  >/dev/null <<<"$json" || fail "les résultats locaux doivent rester inchangés ($json)"
jq -e '[.[] | select(.repo != null)] | map(.id) == ["second-facteur", "connexion-duree"]' >/dev/null <<<"$json" \
  || fail "références du voisin seulement, la mieux trouvée d'abord, sans doublon d'alias ($json)"
jq -e --arg p "$b/.docs/features/regle/second-facteur.md" '[.[] | select(.id == "second-facteur")][0]
  | .repo == "repo-b" and .uri == "feature://repo-b/regle/second-facteur" and .applicable == false and .path == $p
    and (has("_type") or has("_accuracy") | not)' >/dev/null <<<"$json" \
  || fail "dépôt, lien, applicabilité et chemin attendus ($json)"

out="$(search second facteur)"
for attendu in "Références des dépôts déclarés" "feature://repo-b/regle/second-facteur" "applicable : non (brouillon)"; do
  [[ "$out" == *"$attendu"* ]] || fail "sortie texte sans « $attendu » ($out)"
done
[[ "$out" != *"livraison-second-facteur"* ]] || fail "une fiche ordinaire du voisin ne doit pas sortir ($out)"
[[ "$out" != *"incomplète"* ]] || fail "tous les voisins sont lisibles ($out)"

# Rien ici, une référence chez le voisin (autre dossier de documentation).
out="$(search remise fidelite)" || fail "référence trouvée chez un voisin : code 0 attendu"
[[ "$out" == *"feature://repo-c/regle/remise-fidelite"* ]] || fail "référence de C attendue ($out)"
[[ "$out" == *"Aucune fiche de ce dépôt"* && "$out" != *"Aucune fiche ne matche"* && "$out" != *"Pistes"* ]] \
  || fail "résultat seulement chez un voisin : absence à dire locale, pas générale ($out)"
# Même bloc avec la recherche de règles ; le repli vers le hub reste la dernière ligne.
out="$(search --rules remise fidelite)" || fail "--rules, référence chez un voisin : code 0 attendu"
[[ "$out" == *"feature://repo-c/regle/remise-fidelite"* ]] || fail "--rules doit montrer les voisins aussi"
[[ "$out" == *"Aucune fiche de ce dépôt"* && "$out" != *"Aucune fiche de référence"* ]] \
  || fail "--rules, résultat seulement chez un voisin : absence à dire locale ($out)"
[[ "$(tail -1 <<<"$out")" == "Règle héritée du hub"* ]] || fail "--rules : repli vers le hub attendu en dernière ligne ($out)"
for option in --json "--json --rules"; do
  # shellcheck disable=SC2086  # options séparées voulues.
  search $option remise fidelite >/dev/null 2>"$tmp/err" || fail "$option : code 0 attendu"
  [[ ! -s "$tmp/err" ]] || fail "$option : aucun diagnostic d'absence attendu ($(cat "$tmp/err"))"
done
# Rien nulle part : code 1, et la recherche dit où elle a regardé.
if out="$(search zzzz-absent)"; then fail "aucun résultat : code 1 attendu"; fi
[[ "$out" == *"Aucune référence"*"repo-b"*"repo-c"* ]] || fail "dépôts consultés attendus ($out)"
# --status borne aussi les voisins.
jq -e '[.[] | select(.repo != null) | .id] == ["connexion-duree"]' >/dev/null \
  <<<"$(search --json --status active second facteur)" || fail "--status doit s'appliquer aux voisins"

[[ ! -e "$tmp/execute" ]] || fail "le constructeur du voisin a été exécuté"
state "$b" | cmp -s - "$tmp/b.avant" || fail "le voisin B a été modifié"
state "$c" | cmp -s - "$tmp/c.avant" || fail "le voisin C a été modifié"
[[ -z "$(cd "$a" && git status --porcelain --untracked-files=all | grep -F '.ai/.feature-index' || true)" ]] \
  || fail "l'index mémorisé doit être ignoré par Git"
[[ -z "$(ls -A "$TMPDIR")" ]] || fail "fichiers temporaires laissés : $(ls -A "$TMPDIR")"

# --- Index mémorisé : relu s'il est frais, refait sinon ----------------------
cached="$a/.ai/.feature-index.json.neighbor-repo-b"
[[ -s "$cached" ]] || fail "index du voisin non mémorisé"
avant="$(cksum < "$cached")"
stamp="$(jq -r .generated_at "$cached")"
sleep 1
search second facteur >/dev/null
[[ "$(cksum < "$cached")" == "$avant" && "$(jq -r .generated_at "$cached")" == "$stamp" ]] \
  || fail "un index frais ne doit pas être reconstruit"
fiche "$b/.docs" regle jeton-signe active reference "Signature du jeton"
[[ "$(search signature jeton)" == *"feature://repo-b/regle/jeton-signe"* ]] || fail "fiche ajoutée chez le voisin non vue"
rm "$b/.docs/features/regle/jeton-signe.md"
if search signature jeton >/dev/null; then fail "fiche retirée chez le voisin encore vue"; fi
printf '{tronque' > "$cached"
[[ "$(search second facteur)" == *"feature://repo-b/regle/second-facteur"* ]] || fail "index mémorisé abîmé : reconstruction attendue"

# --- Plafond signalé ---------------------------------------------------------
for n in 1 2 3 4 5; do fiche "$b/.docs" regle "quota-$n" active reference "Quota de vente $n"; done
jq -e 'length == 3' >/dev/null <<<"$(search --json quota vente 2>/dev/null)" || fail "trois références au plus par défaut"
[[ "$(search quota vente)" == *"2 autre(s) référence(s) non affichée(s)"* ]] || fail "coupure silencieuse"
[[ "$(search --json quota vente 2>&1 >/dev/null)" == *"2 autre(s) référence(s)"* ]] || fail "coupure silencieuse en JSON"
jq -e 'length == 5' >/dev/null <<<"$(search --json --limit 10 quota vente)" || fail "--limit doit élargir les voisins"
jq -e 'length == 1' >/dev/null <<<"$(search --json --limit 1 quota vente 2>/dev/null)" || fail "--limit doit borner les voisins"

# --limit borne chaque liste à part : un résultat local ne cache jamais la
# référence d'un voisin.
jq -e 'map(.repo) == [null, "repo-b"]' >/dev/null <<<"$(search --json --limit 1 second facteur 2>/dev/null)" \
  || fail "--limit 1 : un résultat local et une référence voisine attendus"

# Volume au-delà de la taille maximale d'un argument (128 Ko sous Linux).
for n in $(seq 1 260); do fiche "$b/.docs" regle "lot-volumineux-$n" active reference "Lot volumineux $n"; done
jq -e 'length == 260' >/dev/null <<<"$(search --json --limit 1000 lot volumineux)" || fail "résultats volumineux perdus"
[[ "$(search lot volumineux)" == *"257 autre(s) référence(s)"* ]] || fail "résultats volumineux : coupure signalée attendue"

# --- Environnement en lecture seule (bac à sable d'un agent) -----------------
# Index à jour : tout est rendu sans rien écrire. Index du voisin à refaire :
# recherche dite incomplète, résultats locaux rendus. Ailleurs que sous macOS,
# cas sauté (Bash récent n'écrit pas pour `<<<`).
if command -v sandbox-exec >/dev/null 2>&1; then
  printf '%s\n' '(version 1)' '(allow default)' '(deny file-write*)' \
    '(allow file-write* (literal "/dev/null") (regex #"^/dev/fd/"))' > "$tmp/lecture-seule.sb"
  fiche "$a/.docs" regle second-facteur-local active reference "Second facteur local"
  search second facteur >/dev/null
  out="$(cd "$a" && sandbox-exec -f "$tmp/lecture-seule.sb" bash .ai/scripts/features-search.sh second facteur 2>&1)" \
    || fail "lecture seule : code 0 attendu ($out)"
  [[ "$out" == *"second-facteur-local"*"feature://repo-b/regle/second-facteur"* && "$out" != *"incomplète"* ]] \
    || fail "lecture seule, index à jour : résultats complets attendus ($out)"
  touch "$b/.docs/features/regle/second-facteur.md"
  echo "Ajout." >> "$b/.docs/features/regle/second-facteur.md"
  out="$(cd "$a" && sandbox-exec -f "$tmp/lecture-seule.sb" bash .ai/scripts/features-search.sh second facteur 2>/dev/null)" \
    || fail "lecture seule, index du voisin périmé : résultats locaux attendus"
  [[ "$out" == *"ecran-connexion"*"Recherche incomplète"*"repo-b"* ]] \
    || fail "lecture seule, index du voisin périmé : signalement attendu ($out)"
  rm "$a/.docs/features/regle/second-facteur-local.md"
else
  echo "  (lecture seule : sandbox-exec absent, cas sauté)"
fi

# --- Copie de travail Git neuve : la liste de la copie principale sert --------
(cd "$a" && git add -A && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm init \
  && git worktree add -q "$tmp/wt/a2")
[[ ! -e "$tmp/wt/a2/.ai/neighbors.local" ]] || fail "prémisse : la liste n'est pas versionnée"
json="$(cd "$tmp/wt/a2" && bash .ai/scripts/features-search.sh --json second facteur)"
jq -e '[.[] | select(.repo == null)] | length == 1' >/dev/null <<<"$json" || fail "copie de travail : résultat local attendu ($json)"
jq -e '[.[] | select(.repo != null) | .repo] | unique == ["repo-b"]' >/dev/null <<<"$json" \
  || fail "copie de travail : voisins de la copie principale attendus, sans la copie principale elle-même ($json)"

# --- Recherche incomplète : toujours dite, jamais bloquante -------------------
printf 'repo-b=../b\nparti=../absent\n' > "$a/.ai/neighbors.local"
printf 'knowledge:\n  reference_repos:\n    - boutique|repo-b|docs\n    - caisse|sans-chemin\n' > "$a/.ai/project/config.yml"
out="$(search second facteur)" || fail "voisin illisible : les résultats restent rendus"
[[ "$out" == *"Recherche incomplète"*"parti"*"sans-chemin"* ]] || fail "dépôts illisibles non signalés ($out)"
[[ "$(grep "Recherche incomplète" <<<"$out")" != *"repo-b"* ]] || fail "repo-b est lisible ($out)"
search --json second facteur 2>"$tmp/err" | jq -e 'length == 3' >/dev/null || fail "JSON valide attendu"
grep -q "Recherche incomplète.*parti" "$tmp/err" || fail "signalement attendu sur la sortie d'erreur en JSON"
# Déclaré dans la configuration seulement, aucun chemin sur le poste.
rm "$a/.ai/neighbors.local"
if out="$(search zzzz-absent)"; then fail "aucun résultat : code 1 attendu"; fi
[[ "$out" == *"Recherche incomplète"*"repo-b"*"sans-chemin"* ]] || fail "déclaration sans chemin non signalée ($out)"
# Liste mal formée : résultats locaux rendus, recherche dite incomplète.
printf 'repo-b\n' > "$a/.ai/neighbors.local"
out="$(search second facteur 2>/dev/null)" || fail "liste mal formée : résultats locaux attendus"
[[ "$out" == *"ecran-connexion"*"Recherche incomplète"* ]] || fail "liste mal formée non signalée ($out)"
# La variable prime sur le fichier ; vide, elle retire tous les voisins.
[[ "$(AI_CONTEXT_NEIGHBOR_REPOS="repo-b=../b" search second facteur)" == *"feature://repo-b/regle/second-facteur"* ]] \
  || fail "AI_CONTEXT_NEIGHBOR_REPOS doit primer sur le fichier"

echo "✓ test-features-search-neighbors.sh OK"
