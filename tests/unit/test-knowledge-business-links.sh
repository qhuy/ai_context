#!/bin/bash
# test-knowledge-business-links.sh — workflow/knowledge-business-rule-links.
#
# Couvre : compatibilité des fiches sans lien métier, autorité des règles dans
# la recherche du hub, recherche inverse des livrables impactés, contrôle des
# liens cassés, refus de publier une règle métier dans le hub (simulation et
# écriture ; les autres types gardent leur publication).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-business.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

make_project() {
  local dir="$1" variant="$2"
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema"
  for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh features-search.sh; do
    cp "$repo_root/.ai/scripts/$script" "$dir/.ai/scripts/$script"
  done
  cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$dir/.ai/schema/"
  printf 'docs_root: ".docs"\nproject_id: "business-links-test"\n' > "$dir/.ai/config.yml"
  (cd "$dir" && build_business_corpus . "$variant" && git init -q)
}

make_project "$tmp/a" A
make_project "$tmp/c" C

# --- Compatibilité : une fiche sans lien métier ressort comme avant ---------
rank_of() {
  # rank_of <projet> <scope/id> <requête...> : rang 1-based, 0 si absent.
  local dir="$1" want="$2"
  shift 2
  (cd "$dir" && bash .ai/scripts/features-search.sh --json --limit 10 -- "$@" || true) \
    | jq --arg want "$want" '[.[] | .scope + "/" + .id] | (index($want) // -1) + 1'
}
[[ "$(rank_of "$tmp/a" front/legacy-page legacy page)" == "1" ]] || fail "corpus A : legacy-page pas en tête"
[[ "$(rank_of "$tmp/c" front/legacy-page legacy page)" == "1" ]] \
  || fail "corpus C : une ancienne fiche sans lien ne ressort plus en tête"
[[ "$(rank_of "$tmp/c" crm/reprendre-panier-email reprendre panier email)" == "1" ]] \
  || fail "corpus C : la feature livrable n'est plus retrouvée par son intention"

cd "$tmp/c"
k() { bash .ai/scripts/knowledge.sh "$@"; }

# --- Autorité dans la recherche du hub --------------------------------------
search_json="$(k search --hub hub --json eligibilite relance)"
echo "$search_json" | jq -e '
  .[0].uri == "knowledge://crm/relance-eligibilite-produits"
  and .[0].applicable == true and .[0].authority == "reference"
  and .[0].verification == "verified"
  and (.[0].pending_proposals | map(.feature)) == ["billetterie/billets-nominatifs-relance"]
' >/dev/null || fail "la règle applicable n'est pas en tête avec son autorité"
echo "$search_json" | jq -e '
  .[] | select(.uri == "knowledge://billetterie/relance-eligibilite-produits-copie")
  | .applicable == false and .authority == "local_copy" and .divergence == true
    and .canonical_ref == "knowledge://crm/relance-eligibilite-produits"
' >/dev/null || fail "la copie locale contradictoire n'est pas signalée"

# Une copie trouvée seule fait remonter la source applicable.
copy_only="$(k search --hub hub --json copie billetterie)"
echo "$copy_only" | jq -e '
  [.[] | select(.matched_via == "canonical_ref") | .uri] == ["knowledge://crm/relance-eligibilite-produits"]
' >/dev/null || fail "une copie trouvée seule ne renvoie pas à la source applicable"

# Brouillon : trouvé mais jamais applicable. Règle retirée : jamais proposée.
k search --hub hub --json remise fidelite | jq -e '.[0].applicable == false and .[0].authority == "draft"' >/dev/null \
  || fail "un brouillon est présenté comme applicable"
if k search --hub hub plafond remboursement >/dev/null 2>&1; then
  fail "une règle retirée est encore proposée par la recherche"
fi
k search --hub hub --json retractation | jq -e '.[0].verification == "claimed_without_evidence"' >/dev/null \
  || fail "verified sans preuve devrait être signalé"
# Terme métier répété hors sujet : les deux termes doivent figurer.
k search --hub hub --json relance factures | jq -e '[.[].uri] == ["knowledge://crm/relance-factures-impayees"]' >/dev/null \
  || fail "relance factures ne doit retrouver que la règle des factures"
# Compatibilité : la recherche par phrase exacte reste valide.
k search --hub hub --json "relance des factures" | jq -e 'length == 1' >/dev/null \
  || fail "la recherche par phrase exacte ne retrouve plus la règle"
search_text="$(k search --hub hub eligibilite relance)"
grep -q 'ÉCART' <<<"$search_text" || fail "la sortie texte ne signale pas l'écart"
grep -q 'changement proposé par billetterie/billets-nominatifs-relance' <<<"$search_text" \
  || fail "la sortie texte ne signale pas la proposition en cours"

# --- Recherche inverse des livrables impactés -------------------------------
impacts="$(k impacts --hub hub --json crm/relance-eligibilite-produits)"
echo "$impacts" | jq -e '
  [.impacts[] | .feature + ":" + .relation + ":" + (.via // "-")] | sort ==
  ([ "billetterie/billets-nominatifs-relance:proposes:-",
     "crm/reprendre-panier-email:applies:-",
     "front/bandeau-relance-panier:applies:-",
     "crm/campagne-printemps:applies:knowledge://billetterie/relance-eligibilite-produits-copie" ] | sort)
' >/dev/null || fail "impacts : livrables attendus absents ou en trop ($impacts)"
# Une règle retirée reste interrogeable, y compris par le lien historique.
k impacts --hub hub --json knowledge://crm/plafond-remboursement | jq -e '
  .status == "retracted" and [.impacts[] | .feature + ":" + .relation] == ["crm/remboursement-anticipe:references"]
' >/dev/null || fail "impacts sur une règle retirée ou lien historique"
# Référence absente du hub : signalée, sans erreur.
k impacts --hub hub --json knowledge://crm/inexistante | jq -e '.known == false and (.impacts | length) == 1' >/dev/null \
  || fail "impacts sur une référence inconnue"

# --- Contrôle des liens ------------------------------------------------------
links="$(k check-links --hub hub --json)"
echo "$links" | jq -e '
  [.[] | .uri + ":" + .problem] | sort == ([
    "knowledge://crm/inexistante:unknown",
    "knowledge://crm/remise-fidelite-v2:applies_draft",
    "knowledge://billetterie/relance-eligibilite-produits-copie:local_copy",
    "knowledge://crm/plafond-remboursement:retracted",
    "feature://crm/regle-brouillon:applies_draft",
    "feature://crm/reprendre-panier-email:not_reference",
    "feature://autre-depot/crm/conditions-x:external",
    "feature://crm/absente:unknown"
  ] | sort)
' >/dev/null || fail "check-links : problèmes attendus ($links)"
k check-links --hub hub >/dev/null || fail "check-links doit rester non bloquant par défaut"
if k check-links --hub hub --strict >/dev/null; then
  fail "check-links --strict doit échouer sur un lien cassé"
fi

# --- Liens vers une fiche feature (feature://) ------------------------------
k impacts --hub hub --json feature://crm/conditions-beneficiaire | jq -e '
  .type == "reference" and .known == true and .target_kind == "feature"
  and [.impacts[] | .feature + ":" + .relation] == ["front/changer-beneficiaire:applies"]
' >/dev/null || fail "impacts sur une fiche locale de référence"
k impacts --hub hub --json feature://autre-depot/crm/conditions-x | jq -e '
  .known == null and .target_kind == "external_feature" and (.impacts | length) == 1
' >/dev/null || fail "impacts sur une fiche d'un autre dépôt"
k impacts --hub hub feature://crm/conditions-beneficiaire | grep 'type : reference' >/dev/null \
  || fail "sortie texte des impacts : type de la fiche cible absent"
k impacts --hub hub feature://autre-depot/crm/conditions-x | grep 'autre dépôt, non vérifiable' >/dev/null \
  || fail "sortie texte des impacts : fiche externe non signalée"

# Seul un lien externe, sans liste de voisins : non vérifiable, donc bloquant
# en mode strict ; informatif sinon.
mkdir -p "$tmp/ext"
make_project "$tmp/ext" C
rm -f "$tmp/ext/.docs/features/crm/campagne-printemps.md" "$tmp/ext/.docs/features/crm/campagne-ete.md" \
  "$tmp/ext/.docs/features/crm/reprendre-panier-email.md" "$tmp/ext/.docs/features/front/bandeau-relance-panier.md" \
  "$tmp/ext/.docs/features/billetterie/billets-nominatifs-relance.md" "$tmp/ext/.docs/features/crm/relance-factures-sms.md" \
  "$tmp/ext/.docs/features/crm/remboursement-anticipe.md"
(cd "$tmp/ext" && _bk_feature . crm seul-externe active "Seul lien externe" "" \
  'external_refs:
  knowledge_applies: [feature://autre-depot/crm/conditions-x]' "Corps.")
ext_links="$(cd "$tmp/ext" && bash .ai/scripts/knowledge.sh check-links --hub hub --json)"
echo "$ext_links" | jq -e '[.[] | .problem] == ["external"]' >/dev/null || fail "lien externe seul : problèmes inattendus ($ext_links)"
(cd "$tmp/ext" && bash .ai/scripts/knowledge.sh check-links --hub hub >/dev/null) \
  || fail "lien externe seul : check-links hors mode strict doit rester informatif"
(cd "$tmp/ext" && bash .ai/scripts/knowledge.sh check-links --hub hub --gate >/dev/null) \
  || fail "lien externe seul : --gate sans réglage doit rester informatif"
if (cd "$tmp/ext" && bash .ai/scripts/knowledge.sh check-links --hub hub --strict >/dev/null); then
  fail "un lien externe seul doit faire échouer --strict"
fi
if (cd "$tmp/ext" && AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=true bash .ai/scripts/knowledge.sh check-links --hub hub --gate >/dev/null); then
  fail "un lien externe seul doit faire échouer --gate en mode strict"
fi

# --- Liens qualifiés produits par link --------------------------------------
k link --hub hub --relation proposes --json crm/relance-eligibilite-produits \
  | jq -e '.external_refs.knowledge_proposes == ["knowledge://crm/relance-eligibilite-produits"] and .relation == "proposes"' >/dev/null \
  || fail "link --relation proposes"
k link --hub hub --relation applies crm/relance-eligibilite-produits \
  | grep -x '  knowledge_applies: \[knowledge://crm/relance-eligibilite-produits\]' >/dev/null \
  || fail "link --relation doit produire la forme en ligne, lisible sans yq"
k link --hub hub --json crm/relance-eligibilite-produits | jq -e '.external_refs.knowledge | length == 1' >/dev/null \
  || fail "link sans relation doit garder la forme historique"
k link --hub hub --relation applies crm/remise-fidelite-v2 2>&1 >/dev/null | grep 'non applicable' >/dev/null \
  || fail "link applies sur un brouillon doit avertir"
if k link --hub hub --relation remplace crm/relance-eligibilite-produits >/dev/null 2>&1; then
  fail "relation inconnue acceptée"
fi

# --- Publication : le hub ne reçoit plus de nouvelle règle métier ----------
pub() {
  k publish --hub hub --id regle-import --type business_rule --title "Regle importee" \
    --summary "Texte importe" --source-project crm --owner crm --confidence medium \
    --sensitivity internal --source-ref crm:/doc --usable-by tous "$@"
}
for mode in "" "--apply"; do
  # shellcheck disable=SC2086
  if out="$(pub $mode 2>&1)"; then
    fail "publish business_rule ${mode:-simulation} acceptée"
  fi
  [[ "$out" == *"fiche reference"* ]] \
    || fail "publish business_rule ${mode:-simulation} : refus sans renvoi vers une fiche reference"
done
[[ ! -e hub/knowledge/crm/regle-import.md ]] || fail "publish business_rule refusée mais fichier écrit"
k publish --hub hub --id autre-type --type domain_knowledge --title T --summary S --source-project crm \
  --owner crm --confidence low --sensitivity internal --source-ref crm:/x --usable-by tous \
  | grep '  status: verified' >/dev/null || fail "les autres types doivent garder leur défaut historique"

# --- Sans yq : mêmes résultats (l'index des fiches lit les listes en bloc) ---
noyq="$tmp/noyq-bin"
mkdir -p "$noyq"
for d in /usr/bin /bin; do
  for f in "$d"/*; do
    [[ -x "$f" && ! -d "$f" ]] || continue
    case "${f##*/}" in yq|yq.exe) continue ;; esac
    link_tool "$f" "$noyq" 2>/dev/null || true
  done
done
link_tool "$(type -P jq)" "$noyq" jq
link_tool "$(type -P git)" "$noyq" git
[[ ! -e "$noyq/yq" ]] || fail "le dossier de test sans yq contient yq"
if PATH="$noyq" command -v yq >/dev/null 2>&1; then
  fail "yq reste trouvable avec le PATH restreint"
fi
for sub in "impacts --hub hub --json crm/relance-eligibilite-produits" "check-links --hub hub --json"; do
  # shellcheck disable=SC2086
  with_yq="$(k $sub | jq -S .)"
  # shellcheck disable=SC2086
  without_yq="$(PATH="$noyq" bash .ai/scripts/knowledge.sh $sub | jq -S .)"
  [[ "$with_yq" == "$without_yq" ]] || fail "sans yq, '$sub' diffère du résultat avec yq"
done
PATH="$noyq" bash .ai/scripts/knowledge.sh impacts --hub hub --json crm/relance-eligibilite-produits \
  | jq -e '[.impacts[] | .feature] | length == 4' >/dev/null \
  || fail "sans yq, les listes en bloc ne sont pas toutes lues"

# --- Index des fiches indisponible : jamais un résultat vide valide ----------
mkdir -p "$tmp/noindex"
make_project "$tmp/noindex" C
printf '#!/bin/bash\necho "constructeur en panne" >&2\nexit 3\n' > "$tmp/noindex/.ai/scripts/build-feature-index.sh"
kn() { (cd "$tmp/noindex" && bash .ai/scripts/knowledge.sh "$@"); }
for sub in "impacts --hub hub crm/relance-eligibilite-produits" "impacts --hub hub --json crm/relance-eligibilite-produits" \
  "impacts --hub hub feature://crm/conditions-beneficiaire" "check-links --hub hub" "check-links --hub hub --json" "check-links --hub hub --strict"; do
  # shellcheck disable=SC2086
  if out="$(kn $sub 2>"$tmp/err")"; then fail "index en panne : '$sub' doit échouer"; fi
  grep -q "index des fiches indisponible" "$tmp/err" || fail "index en panne : '$sub' sans message explicite"
  [[ -z "$out" ]] || fail "index en panne : '$sub' ne doit rien écrire sur stdout"
done
kn search --hub hub --json eligibilite relance 2>"$tmp/err" | jq -e '.[0].pending_proposals == []' >/dev/null \
  || fail "search sans index : pending_proposals doit être vide"
grep -q "propositions de changement non calculées : index des fiches indisponible" "$tmp/err" \
  || fail "search sans index : avertissement absent"
kn search --hub hub eligibilite relance >/dev/null 2>&1 || fail "search sans index : le code de retour doit rester 0"

# --- URI feature:// mal formées : même règle pour check-links et impacts ------
mkdir -p "$tmp/bad"
make_project "$tmp/bad" C
rm -rf "$tmp/bad/.docs/features/crm" "$tmp/bad/.docs/features/front" "$tmp/bad/.docs/features/billetterie"
(cd "$tmp/bad" && _bk_feature . crm liens-casses active "Liens cassés" "" \
  'external_refs:
  knowledge_applies:
    - feature://seul
    - feature://a//b
    - feature://a/b/c/d
    - feature://A/B' "Corps.")
bad_links="$(cd "$tmp/bad" && bash .ai/scripts/knowledge.sh check-links --hub hub --json)"
echo "$bad_links" | jq -e '[.[] | .uri + ":" + .problem] | sort ==
  (["feature://seul:invalid", "feature://a//b:invalid", "feature://a/b/c/d:invalid", "feature://A/B:invalid"] | sort)' >/dev/null \
  || fail "URI mal formées : problèmes inattendus ($bad_links)"
(cd "$tmp/bad" && bash .ai/scripts/knowledge.sh check-links --hub hub | grep "lien feature mal formé" >/dev/null) \
  || fail "URI mal formées : message texte absent"
if (cd "$tmp/bad" && bash .ai/scripts/knowledge.sh check-links --hub hub --strict >/dev/null); then
  fail "URI mal formées : --strict doit échouer"
fi
for uri in feature://seul feature://a//b feature://a/b/c/d feature://A/B; do
  if (cd "$tmp/bad" && bash .ai/scripts/knowledge.sh impacts --hub hub "$uri" >/dev/null 2>"$tmp/err"); then
    fail "impacts doit refuser $uri"
  fi
  grep -q "mal formé" "$tmp/err" || fail "impacts $uri : message explicite absent"
done

echo "✅ test-knowledge-business-links PASS"
