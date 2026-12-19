#!/bin/bash
# test-features-search-rule-references.sh — core/rule-reference-search.
#
# Cas de la revue adverse (constat N1) : six fiches ordinaires qui
# correspondent aux termes, une référence active dont le terme d'exception
# n'apparaît que dans sa section « Exceptions », une référence concurrente en
# brouillon mieux classée par ses métadonnées. `features-search.sh --rules`
# doit rendre la référence active en tête, étiquetée applicable, avec son état
# de relecture ; le brouillon étiqueté non applicable ; aucune fiche
# ordinaire ; la coupure signalée ; le repli vers le hub. Le nombre de mots
# trouvés prime sur l'applicabilité, et un long texte de règle ne bloque pas.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-features-search-rule-refs.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() {
  echo "✗ $*" >&2
  exit 1
}

root="$tmp/repo"
mkdir -p "$root/.ai/scripts" "$root/.ai/schema"
for script in _lib.sh _vcs.sh build-feature-index.sh features-search.sh _knowledge-review.sh; do
  cp "$repo_root/.ai/scripts/$script" "$root/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$root/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "rule-refs"\n' > "$root/.ai/config.yml"
(cd "$root" && git init -q)

fiche() {
  # fiche <scope> <id> <status> <type> <title> <corps>
  local scope="$1" id="$2" fstatus="$3" ftype="$4" title="$5" body="$6"
  mkdir -p "$root/.docs/features/$scope"
  {
    echo "---"
    echo "id: $id"
    echo "scope: $scope"
    echo "title: \"$title\""
    echo "status: $fstatus"
    echo "type: $ftype"
    echo "depends_on: []"
    echo "touches: []"
    echo "---"
    echo
    echo "# $title"
    echo
    printf '%s\n' "$body"
  } > "$root/.docs/features/$scope/$id.md"
}

# Six fiches ordinaires dont le titre contient les deux termes.
for n in 1 2 3 4 5 6; do
  fiche billetterie "export-billets-nominatifs-$n" active feature \
    "Export $n des billets nominatifs" "## Résumé

Livrable $n."
done

# Référence active : le terme d'exception est absent du titre, de l'id et des
# mots-clés ; il n'apparaît que dans la section « Exceptions » (titre
# complété).
fiche reference relance-panier-eligibilite active reference \
  "Éligibilité des produits à la relance de panier" "## Résumé

Éligibilité à la relance.

## Règle

Seuls les produits en vente libre sont éligibles à la relance.

## Périmètre

Paniers abandonnés du site public.

## Exceptions (cas particuliers)

Billets nominatifs : jamais relancés."

# Brouillon concurrent : ses métadonnées correspondent mieux.
fiche reference relance-billets-nominatifs draft reference \
  "Relance des billets nominatifs" "## Règle

Les billets nominatifs sont relancés une fois."

# Référence hors sujet : les termes n'apparaissent que hors des sections de
# la règle (historique) ; un titre de section écrit dans un bloc de code ne
# change pas de section.
fiche reference remboursement-delai active reference \
  "Délai de remboursement" "## Règle

Remboursement sous 14 jours.

\`\`\`text
## Exceptions
\`\`\`

## Historique / décisions

- 2026-11-20 : billets nominatifs écartés du périmètre."

# Blocs de code (revue 1) : une clôture d'un autre caractère, ou plus courte
# que l'ouverture, ne ferme pas le bloc ; le titre qu'il contient ne coupe
# donc pas la section, et le terme écrit après la vraie clôture reste trouvé.
fiche reference vente-jauge-abonnes active reference \
  "Vente au-delà de la jauge" "## Exceptions

~~~text
\`\`\`
## Historique / décisions
~~~

Surbooking autorisé pour les abonnés."
fiche reference vente-capacite-partenaires active reference \
  "Vente au-delà de la capacité" "## Exceptions

\`\`\`\`text
\`\`\`
## Historique / décisions
\`\`\`\`

Overbooking autorisé pour les partenaires."

# Classement (cadrage du 2026-12-19, lot 3) : cinq références applicables ne
# contiennent qu'un des deux mots cherchés ; le brouillon contient les deux.
for n in 1 2 3 4 5; do
  fiche reference "tarif-facteur-$n" active reference "Facteur tarifaire $n" "## Règle

Le facteur $n s'applique au prix."
done
fiche reference connexion-second-facteur draft reference "Connexion à second facteur" "## Règle

Un code est demandé À CHAQUE connexion DÉLÉGUÉE."

search() { (cd "$root" && bash .ai/scripts/features-search.sh "$@"); }

# 1. Sans --rules : le comportement historique est conservé ; la référence
#    active est masquée par les fiches ordinaires (le cas de la revue).
plain_json="$(search --json -- billets nominatifs)"
[[ "$(jq 'length' <<<"$plain_json")" -eq 5 ]] || fail "sans --rules : cinq résultats attendus"
jq -e 'all(.[]; .id != "relance-panier-eligibilite")' <<<"$plain_json" >/dev/null \
  || fail "sans --rules : le cas de la revue n'est plus reproduit"
jq -e 'all(.[]; has("applicable") | not)' <<<"$plain_json" >/dev/null \
  || fail "sans --rules : champ applicable inattendu"
plain_text="$(search -- billets nominatifs)"
if grep -q "knowledge search" <<<"$plain_text"; then fail "sans --rules : ligne de repli inattendue"; fi

# 2. --rules, JSON : référence active en tête, brouillon ensuite, rien d'autre.
rules_json="$(search --rules --json -- billets nominatifs)"
[[ "$(jq -r '.[0].id' <<<"$rules_json")" == "relance-panier-eligibilite" ]] \
  || fail "--rules : la référence active n'est pas en tête ($rules_json)"
jq -e '.[0].applicable == true and .[0].match_kind == "rule_text"' <<<"$rules_json" >/dev/null \
  || fail "--rules : référence active non applicable ou mauvais signal"
jq -e '.[0].review | type == "object" and (.reviewed == false)' <<<"$rules_json" >/dev/null \
  || fail "--rules : état de relecture absent"
jq -e '.[] | select(.id == "relance-billets-nominatifs") | .applicable == false' <<<"$rules_json" >/dev/null \
  || fail "--rules : brouillon absent ou applicable"
[[ "$(jq -r '[.[].id] | sort | join(",")' <<<"$rules_json")" \
   == "relance-billets-nominatifs,relance-panier-eligibilite" ]] \
  || fail "--rules : résultats inattendus ($(jq -c '[.[].id]' <<<"$rules_json"))"

# 3. --rules, texte : étiquettes, relecture, repli vers le hub.
rules_text="$(search --rules -- billets nominatifs)"
first="$(grep -m1 '^  • ' <<<"$rules_text")"
[[ "$first" == *"reference/relance-panier-eligibilite"* ]] || fail "texte : mauvaise fiche en tête ($first)"
grep -qx "    applicable : oui" <<<"$rules_text" || fail "texte : « applicable : oui » absent"
grep -qx "    applicable : non (brouillon)" <<<"$rules_text" || fail "texte : brouillon non étiqueté"
grep -q "^    relecture : non relue par le métier" <<<"$rules_text" || fail "texte : relecture absente"
grep -qx 'Règle héritée du hub : bash .ai/scripts/aic.sh knowledge search <termes>' <<<"$rules_text" \
  || fail "texte : repli vers le hub absent"
# La requête n'est jamais recopiée dans la commande proposée (revue 1).
inj_text="$(search --rules -- billets nominatifs '$(touch pwned)' || true)"
if grep -q 'pwned' <<<"$(grep 'knowledge search' <<<"$inj_text")"; then
  fail "texte : requête recopiée dans la commande de repli"
fi

# 3 bis. Blocs de code : le terme après la vraie clôture est trouvé.
[[ "$(search --rules --json -- surbooking | jq -r '.[0].id')" == "vente-jauge-abonnes" ]] \
  || fail "bloc ~~~ contenant des accents graves : terme masqué"
[[ "$(search --rules --json -- overbooking | jq -r '.[0].id')" == "vente-capacite-partenaires" ]] \
  || fail "bloc à quatre accents graves : terme masqué"

# 3 ter. Plus de mots trouvés d'abord : le brouillon exact n'est pas caché sous
#    la coupure, et reste étiqueté ; puis les applicables.
rank_json="$(search --rules --json -- second facteur 2>/dev/null)"
[[ "$(jq -r '[.[] | "\(.matched)\(.applicable)"] | join(" ")' <<<"$rank_json")" \
   == "2false 1true 1true 1true 1true" && "$(jq -r '.[0].id' <<<"$rank_json")" == "connexion-second-facteur" ]] \
  || fail "classement : nombre de mots trouvés puis applicabilité attendus ($(jq -c '[.[] | [.id, .matched, .applicable]]' <<<"$rank_json"))"

# 3 quater. Accents et majuscules du texte de la règle.
[[ "$(search --rules --json -- 'à chaque' deleguee | jq -r '.[0].id')" == "connexion-second-facteur" ]] \
  || fail "texte de la règle : accents ou majuscules non repliés"

# 3 quinquies. Long texte de règle : le temps de l'ancien découpage quadruplait
#    quand le texte doublait (34 s ici, 0,1 s désormais). Créé ici pour qu'une
#    régression échoue à la limite, sans ralentir les autres recherches.
fiche reference reglement-integral active reference "Règlement intégral" "## Règle

$(awk 'BEGIN { for (i = 0; i < 8000; i++) printf "article_%d : été, ", i }')
Clause terminale."
[[ "$(cd "$root" && perl -e 'alarm 15; exec @ARGV' bash .ai/scripts/features-search.sh --rules --json -- clause terminale | jq -r '.[0].id')" \
   == "reglement-integral" ]] || fail "long texte de règle : recherche trop lente ou terme final absent"

# 4. Coupure signalée, en texte et en JSON (sur la sortie d'erreur).
cut_text="$(search --rules --limit 1 -- billets nominatifs)"
grep -qx "  … 1 autre(s) fiche(s) non affichée(s) (--limit pour élargir)" <<<"$cut_text" \
  || fail "texte : coupure silencieuse"
cut_err="$(search --rules --json --limit 1 -- billets nominatifs 2>&1 >/dev/null)"
[[ "$cut_err" == *"1 autre(s) fiche(s) non affichée(s)"* ]] || fail "JSON : coupure silencieuse"

# 5. Aucun résultat : code 1 et repli vers le hub.
rc=0
none_text="$(search --rules -- tarification groupe scolaire)" || rc=$?
[[ "$rc" -eq 1 ]] || fail "aucun résultat : code $rc au lieu de 1"
grep -q "Aucune fiche de référence ou de contrat" <<<"$none_text" || fail "aucun résultat : message absent"
grep -q "aic.sh knowledge search" <<<"$none_text" || fail "aucun résultat : repli absent"

# 5 bis. Aucun résultat en JSON (revue 2) : tableau vide sur la sortie
# standard, repli sur la sortie d'erreur, code 1.
rc=0
none_out="$(search --rules --json -- tarification groupe scolaire 2>"$tmp/none.err")" || rc=$?
[[ "$rc" -eq 1 ]] || fail "JSON sans résultat : code $rc au lieu de 1"
[[ "$(jq -c . <<<"$none_out")" == "[]" ]] || fail "JSON sans résultat : sortie standard inattendue ($none_out)"
grep -q "aic.sh knowledge search <termes>" "$tmp/none.err" || fail "JSON sans résultat : repli absent de la sortie d'erreur"

# 6. Lecteur des références absent : --rules échoue explicitement, la
#    recherche ordinaire continue de fonctionner.
mv "$root/.ai/scripts/_knowledge-review.sh" "$tmp/reader.bak"
rc=0
search --rules --json -- billets nominatifs >/dev/null 2>"$tmp/noreader.err" || rc=$?
[[ "$rc" -eq 1 ]] || fail "lecteur absent : code $rc au lieu de 1"
grep -q "lecteur des références absent" "$tmp/noreader.err" || fail "lecteur absent : message absent"
search --json -- billets nominatifs >/dev/null || fail "lecteur absent : recherche ordinaire cassée"
mv "$tmp/reader.bak" "$root/.ai/scripts/_knowledge-review.sh"

echo "✅ test-features-search-rule-references PASS"
