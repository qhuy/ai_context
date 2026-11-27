#!/bin/bash
# test-knowledge-copy-campaign.sh — workflow/knowledge-rule-copy-campaign, lot 2.
#
# Couvre, sur le corpus figé de tests/fixtures/knowledge-copies-corpus.sh :
# - le contrôle mécanique de fidélité `knowledge copies <référence> --check
#   <fiche>:<début>-<fin>` (codes 0 fidèle, 2 divergente, 1 erreur) ;
# - l'essai complet d'une campagne : l'agent (simulé ici) n'écrit que les
#   copies fidèles, sous forme de renvoi fixe et de lien knowledge_applies ;
#   les divergences et faux positifs restent intacts, le dépôt voisin n'est
#   jamais écrit, l'inventaire suivant rend les fiches reprises exclues
#   `linked` ;
# - le gabarit de pilotage de reprise (colonnes de la trace avant/après) et
#   son miroir.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-campaign.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_HUB

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"
# shellcheck source=../fixtures/knowledge-copies-corpus.sh
. "$repo_root/tests/fixtures/knowledge-copies-corpus.sh"

mkdir -p "$tmp/a/.ai/scripts" "$tmp/a/.ai/schema" "$tmp/voisin/.ai"
for script in _lib.sh _vcs.sh _knowledge.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/a/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$tmp/a/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "copies-test"\n' > "$tmp/a/.ai/config.yml"
printf 'docs_root: ".docs"\nproject_id: "voisin"\n' > "$tmp/voisin/.ai/config.yml"
build_copies_corpus "$tmp/a" "$tmp/voisin"
printf 'voisin=../voisin\n' > "$tmp/a/.ai/neighbors.local"
(cd "$tmp/a" && git init -q)

cd "$tmp/a"
k() { bash .ai/scripts/knowledge.sh "$@"; }
snapshot() { find "$1" -path "$1/.git" -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 shasum | shasum; }
REF=feature://crm/conditions-beneficiaire
VREF=feature://voisin/crm/regle-voisine
HREF=knowledge://crm/relance-eligibilite
F=.docs/features

# Plages des passages, lues dans l'inventaire (jamais des numéros écrits en dur).
inv="$(k copies "$REF" --json)"
vinv="$(k copies "$VREF" --json)"
hinv="$(k copies --hub hub "$HREF" --json)"
span() {
  # span <inventaire> <id> [rang du premier passage] [rang du dernier passage]
  jq -r --arg id "$2" --argjson a "${3:-0}" --argjson b "${4:-${3:-0}}" \
    '.candidates[] | select(.id == $id) | .passages | "\(.[$a].line)-\(.[$b].end_line)"' <<<"$1"
}

# --- Contrôle de fidélité : codes et verdicts -------------------------------
check_case() {
  # check_case <code attendu> <verdict attendu> <valeurs manquantes (JSON)> <arguments de copies...>
  local want="$1" verdict="$2" missing="$3" out rc=0
  shift 3
  out="$(k copies "$@" --json)" || rc=$?
  [[ "$rc" -eq "$want" ]] || fail "copies $* : code $rc au lieu de $want ($out)"
  jq -e --arg v "$verdict" --argjson m "$missing" '.verdict == $v and .values_missing == $m' <<<"$out" >/dev/null \
    || fail "copies $* : verdict ou valeurs manquantes inattendus : $(jq -c '{verdict, values_missing}' <<<"$out")"
}
check_case 0 fidèle '[]' "$REF" --check "$F/crm/vente-guichet.md:$(span "$inv" vente-guichet)"
check_case 0 fidèle '[]' "$REF" --check "$F/front/espace-client.md:$(span "$inv" espace-client)"
check_case 0 fidèle '[]' "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)"
check_case 2 divergente '["2 changements"]' "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0)"
check_case 2 divergente '["48 h"]' "$REF" --check "$F/billetterie/revente.md:$(span "$inv" revente)"
check_case 2 divergente '["48 h","2 changements"]' "$REF" --check "$F/crm/export-entrepot.md:$(span "$inv" export-entrepot)"
# Valeurs délimitées : « 148 h » et « 12 changements » ne valent pas « 48 h » et
# « 2 changements » (constat bloquant du passage 1 de relecture du lot 2).
check_case 2 divergente '["48 h","2 changements"]' "$REF" --check "$F/crm/seuils-proches.md:$(span "$inv" seuils-proches)"
check_case 0 fidèle '[]' "$VREF" --check "$F/crm/remboursement-guichet.md:$(span "$vinv" remboursement-guichet)"
check_case 0 fidèle '[]' --hub hub "$HREF" --check "$F/crm/relance-panier.md:$(span "$hinv" relance-panier)"
check_case 2 divergente '["billets nominatifs sont exclus"]' --hub hub "$HREF" \
  --check "$F/billetterie/relance-billets.md:$(span "$hinv" relance-billets)"

# Bornes des valeurs (constat bloquant du passage 2 de relecture du lot 2) :
# borne droite toujours contrôlée, nombre prolongé par « . » ou « , » suivi
# d'un chiffre, ponctuation non ASCII comme borne, lettre accentuée comme lettre.
PREF=feature://crm/protocole-echange
pinv="$(k copies "$PREF" --json)"
check_case 0 fidèle '[]' "$PREF" --check "$F/crm/echange-fidele.md:$(span "$pinv" echange-fidele)"
check_case 2 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-divergent.md:$(span "$pinv" echange-divergent)"
check_case 2 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-accent.md:$(span "$pinv" echange-accent)"
# Bornes inversées (constat bloquant du passage 3) : une lettre sur trois ou
# quatre octets n'est pas une borne ; les bornes non ASCII forment une liste fermée.
check_case 2 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-large.md:$(span "$pinv" echange-large)"
check_case 0 fidèle '[]' "$PREF" --check "$F/crm/echange-bornes.md:$(span "$pinv" echange-bornes)"

# Une plage d'une seule ligne s'écrit aussi « <fiche>:<ligne> ».
one="$(jq -r '.candidates[] | select(.id == "revente") | .passages[0].line' <<<"$inv")"
check_case 2 divergente '["48 h"]' "$REF" --check "$F/billetterie/revente.md:$one"

# Sortie JSON : fiche, plage, passages contrôlés et termes trouvés.
out="$(k copies "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)" --json)"
jq -e '
  .reference.uri == "feature://crm/conditions-beneficiaire"
  and .fiche.path == ".docs/features/crm/terme-coupe.md" and .fiche.scope == "crm" and .fiche.id == "terme-coupe"
  and .end_line > .line and .values_found == ["48 h", "2 changements"]
  and .terms_found == ["bénéficiaire modifiable", "NB_MOD_BENEF"]
  and (.passages | length == 4) and (.passages[0].values == ["48 h"])
  and (.passages[3] | .values == ["2 changements"] and .text == "| NB_MOD_BENEF | 2 changements |")
' <<<"$out" >/dev/null || fail "--check --json : forme inattendue : $out"

# Sortie texte : verdict, valeurs, passages avec leur plage.
rc=0
text="$(k copies "$REF" --check "$F/billetterie/revente.md:$one")" || rc=$?
[[ "$rc" -eq 2 ]] || fail "--check texte : code $rc au lieu de 2"
[[ "$text" == *"Verdict : divergente"* && "$text" == *"valeurs manquantes : 48 h"* && "$text" == *"l.$one : Règle : le bénéficiaire modifiable jusqu'à 24 h"* ]] \
  || fail "--check texte : sortie inattendue : $text"

# --- Contrôle de fidélité : erreurs (code 1) ---------------------------------
expect_error() {
  # expect_error <message attendu> <arguments...>
  local want="$1" err rc=0
  shift
  err="$(k copies "$@" 2>&1 >/dev/null)" || rc=$?
  [[ "$rc" -eq 1 ]] || fail "copies $* : code $rc au lieu de 1"
  [[ "$err" == *"$want"* ]] || fail "copies $* : message attendu « $want », reçu « $err »"
}
p0="$(jq -r '.candidates[] | select(.id == "terme-coupe") | .passages[0] | "\(.line) \(.end_line)"' <<<"$inv")"
l0="${p0% *}" e0="${p0#* }"
expect_error "pas un début de passage" "$REF" --check "$F/crm/terme-coupe.md:$e0-$e0"
expect_error "pas une fin de passage" "$REF" --check "$F/crm/terme-coupe.md:$l0-$l0"
expect_error "pas un début de passage" "$REF" --check "$F/crm/vente-guichet.md:2-2"
expect_error "fin avant le début" "$REF" --check "$F/crm/terme-coupe.md:$e0-$l0"
expect_error "--check attend <fiche>:<début>-<fin>" "$REF" --check "$F/crm/terme-coupe.md"
expect_error "--check attend <fiche>:<début>-<fin>" "$REF" --check "$F/crm/terme-coupe.md:a-b"
expect_error "fiche inconnue" "$REF" --check "$F/crm/absente.md:1-1"
expect_error "fiche exclue (linked" "$REF" --check "$F/front/changer-beneficiaire.md:1-1"
expect_error "fiche exclue (closed" "$REF" --check "$F/crm/ancien-guichet.md:1-1"
expect_error "aucune valeur copy_values" feature://crm/termes-seuls --check "$F/crm/vente-guichet.md:$(span "$inv" vente-guichet)"

# --- Essai complet d'une campagne --------------------------------------------
# L'agent est simulé : pour chaque copie jugée fidèle, contrôle (code 0
# exigé), puis exactement deux écritures — la plage remplacée par le renvoi
# fixe, la référence ajoutée à external_refs.knowledge_applies.
voisin_before="$(snapshot "$tmp/voisin")"
reprise() {
  # reprise <référence> <titre> <fiche> <plage> [--hub hub]
  local ref="$1" title="$2" file="$3" range="$4" a b
  shift 4
  k copies "$@" "$ref" --check "$file:$range" >/dev/null || fail "reprise $file : contrôle non fidèle"
  a="${range%-*}" b="${range#*-}"
  cp "$file" "$tmp/tmp/avant.md"
  awk -v a="$a" -v b="$b" -v s="Applique la règle $title, voir le lien." -v u="$ref" '
    $0 == "external_refs: {}" && !done { print "external_refs:"; print "  knowledge_applies: [" u "]"; done = 1; next }
    FNR == a { print s } FNR >= a && FNR <= b { next } { print }' "$tmp/tmp/avant.md" > "$file"
  # Hors plage et lien, la fiche est inchangée.
  diff <(awk -v a="$a" -v b="$b" '$0 == "external_refs: {}" || (FNR >= a && FNR <= b) { next } { print }' "$tmp/tmp/avant.md") \
       <(awk -v s="Applique la règle $title, voir le lien." '/^external_refs:$/ || /^  knowledge_applies: \[/ || $0 == s { next } { print }' "$file") >/dev/null \
    || fail "reprise $file : écriture hors de la plage et du lien"
}
reprise "$REF" "Conditions du bénéficiaire" "$F/crm/vente-guichet.md" "$(span "$inv" vente-guichet)"
reprise "$REF" "Conditions du bénéficiaire" "$F/front/espace-client.md" "$(span "$inv" espace-client)"
reprise "$REF" "Conditions du bénéficiaire" "$F/crm/terme-coupe.md" "$(span "$inv" terme-coupe 0 1)"
reprise "$VREF" "Plafond de remboursement" "$F/crm/remboursement-guichet.md" "$(span "$vinv" remboursement-guichet)"

after="$(k copies "$REF" --json)"
jq -e '
  ([.candidates[] | .scope + "/" + .id] == ["billetterie/revente", "crm/export-entrepot", "crm/seuils-proches"])
  and ([.excluded[] | select(.reason == "linked") | .scope + "/" + .id] | sort)
      == ["crm/proposition-delai", "front/changer-beneficiaire"]
' <<<"$after" >/dev/null || fail "après campagne : inventaire inattendu : $(jq -c '[.candidates[].id], [.excluded[] | .id + ":" + .reason]' <<<"$after")"
# Les fiches reprises n'ont plus de terme dans le corps : elles quittent
# l'inventaire ; une fiche qui garde un terme hors plage resterait exclue
# `linked`, jamais candidate.
grep -q "^  knowledge_applies: \[feature://crm/conditions-beneficiaire\]$" "$F/front/espace-client.md" \
  || fail "après campagne : lien absent de la fiche done reprise"
grep -q "^status: done$" "$F/front/espace-client.md" || fail "après campagne : statut de la fiche done modifié"
vafter="$(k copies "$VREF" --json)"
jq -e '.candidates == []' <<<"$vafter" >/dev/null || fail "après campagne : copie voisine encore candidate"
[[ "$(snapshot "$tmp/voisin")" == "$voisin_before" ]] || fail "campagne : le dépôt voisin a été écrit"

# --- Gabarit de pilotage de reprise -------------------------------------------
gabarit="$repo_root/.docs/pilots/0000-template-reprise.md"
miroir="$repo_root/template/{{docs_root}}/pilots/0000-template-reprise.md.jinja"
for file in "$gabarit" "$miroir"; do
  grep -qF '| ID | Fiche | Plage | Référence | Classement | Contrôle | Suite |' "$file" \
    || fail "gabarit $file : tableau de classement des candidates absent"
  grep -qF '| Date | Fiche | Plage | Référence | Texte avant | Renvoi après | Contrôle |' "$file" \
    || fail "gabarit $file : trace avant/après des copies reprises absente"
done

echo "✓ knowledge copies --check : verdicts, erreurs ; essai de campagne ; gabarit de pilotage"
