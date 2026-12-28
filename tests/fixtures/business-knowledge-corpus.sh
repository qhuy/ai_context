#!/bin/bash
# business-knowledge-corpus.sh — Corpus fictif pour workflow/knowledge-business-rule-links.
#
# Usage (sourcé) : build_business_corpus <racine-projet> <A|B|C>
#   A  existant : la règle est recopiée dans le corps des fiches feature,
#      dont une version contradictoire ; aucun hub.
#   B  classement seul : corpus A + mots-clés métier ajoutés aux fiches.
#   C  séparation : règles dans le hub (racine-projet/hub), liens
#      knowledge_applies / knowledge_proposes dans les fiches.
# Les fiches feature sont écrites sous <racine>/.docs/features/<scope>/.

# Les tests qui chargent ce corpus lisent leurs résultats par jq, qui ajoute un retour chariot
# sous Windows.
# shellcheck source=../lib/windows.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/windows.sh"

_bk_rule() {
  # _bk_rule <hub> <projet> <id> <status> <freshness> <evidence> <title> <summary> [canonical_ref]
  local hub="$1" project="$2" id="$3" rstatus="$4" freshness="$5" evidence="$6" title="$7" summary="$8" canonical="${9:-}"
  mkdir -p "$hub/knowledge/$project"
  {
    echo "---"
    echo "id: $id"
    echo "type: business_rule"
    echo "title: \"$title\""
    echo "summary: \"$summary\""
    echo "source_project: $project"
    echo "owner: metier-$project"
    echo "confidence: high"
    echo "freshness:"
    echo "  status: $freshness"
    echo "  checked_at: 2026-11-20"
    [[ -n "$evidence" ]] && echo "  evidence: \"$evidence\""
    echo "sensitivity: internal"
    echo "source_refs:"
    echo "  - $project:/regles/$id"
    echo "usable_by:"
    echo "  - tous"
    echo "status: $rstatus"
    [[ -n "$canonical" ]] && echo "canonical_ref: $canonical"
    echo "---"
    echo
    echo "# $title"
    echo
    echo "## Règle"
    echo
    echo "$summary"
  } > "$hub/knowledge/$project/$id.md"
}

_bk_feature() {
  # _bk_feature <root> <scope> <id> <status> <title> <keywords-inline> <external_refs-yaml> <body> [type]
  local root="$1" scope="$2" id="$3" fstatus="$4" title="$5" keywords="$6" refs="$7" body="$8" ftype="${9:-feature}"
  mkdir -p "$root/.docs/features/$scope"
  {
    echo "---"
    echo "id: $id"
    echo "scope: $scope"
    echo "title: \"$title\""
    echo "status: $fstatus"
    echo "type: $ftype"
    echo "depends_on: []"
    echo "touches:"
    echo "  - src/$scope/$id/**"
    [[ -n "$keywords" ]] && echo "keywords: $keywords"
    printf '%s\n' "$refs"
    echo "---"
    echo
    echo "# $title"
    echo
    printf '%s\n' "$body"
  } > "$root/.docs/features/$scope/$id.md"
}

BK_RULE_OK="Seuls les produits en vente libre sont éligibles à la relance de panier ; les billets nominatifs sont exclus."
BK_RULE_KO="Tous les produits du panier sont éligibles à la relance."
BK_RULE_FACT="Une facture impayée est relancée à J+15 puis à J+30."
BK_RULE_PLAFOND="Plafond de remboursement : 500 euros par commande."

build_business_corpus() {
  local root="$1" variant="$2"
  local hub="$root/hub"
  local kw_elig="" none='external_refs: {}'
  local r_panier="$none" r_bandeau="$none" r_billets="$none" r_sms="$none" r_rembourse="$none"
  local b_panier b_bandeau b_billets b_sms b_rembourse

  b_panier="Livre la reprise d'un panier abandonné depuis le lien d'un e-mail de relance."
  b_bandeau="Affiche un bandeau de reprise du panier sur le site."
  b_billets="Ouvre la relance aux billets nominatifs, aujourd'hui exclus."
  b_sms="Envoie les relances de factures impayées par SMS."
  b_rembourse="Permet le remboursement anticipé d'une commande."

  if [[ "$variant" == "A" || "$variant" == "B" ]]; then
    # Existant : la règle est recopiée, une copie est déjà contradictoire.
    b_panier="$b_panier"$'\n\n'"Règle : $BK_RULE_OK"
    b_bandeau="$b_bandeau"$'\n\n'"Règle : $BK_RULE_OK"
    b_billets="$b_billets"$'\n\n'"Règle : $BK_RULE_KO"
    b_sms="$b_sms"$'\n\n'"Règle : $BK_RULE_FACT"
    b_rembourse="$b_rembourse"$'\n\n'"Règle : $BK_RULE_PLAFOND"
  fi
  if [[ "$variant" == "B" ]]; then
    kw_elig='["éligibilité des produits à la relance"]'
  fi
  if [[ "$variant" == "C" ]]; then
    r_panier=$'external_refs:\n  knowledge_applies:\n    - knowledge://crm/relance-eligibilite-produits'
    r_bandeau='external_refs:
  knowledge_applies: [knowledge://crm/relance-eligibilite-produits]'
    r_billets=$'external_refs:\n  knowledge_proposes:\n    - knowledge://crm/relance-eligibilite-produits'
    r_sms=$'external_refs:\n  knowledge_applies:\n    - knowledge://crm/relance-factures-impayees'
    r_rembourse=$'external_refs:\n  knowledge:\n    - knowledge://crm/plafond-remboursement'

    _bk_rule "$hub" crm relance-eligibilite-produits published verified \
      "Revue CRM du 2026-11-20, ticket CRM-412" \
      "Éligibilité des produits à la relance de panier" "$BK_RULE_OK"
    _bk_rule "$hub" billetterie relance-eligibilite-produits-copie published unknown "" \
      "Éligibilité à la relance (copie billetterie)" "$BK_RULE_KO" \
      knowledge://crm/relance-eligibilite-produits
    _bk_rule "$hub" crm relance-factures-impayees published verified \
      "Procédure recouvrement v3, revue du 2026-11-02" \
      "Relance des factures impayées" "$BK_RULE_FACT"
    _bk_rule "$hub" crm remise-fidelite-v2 draft unknown "" \
      "Remise fidélité (projet v2)" "Remise de 10 % dès la troisième commande."
    _bk_rule "$hub" crm plafond-remboursement retracted stale "" \
      "Plafond de remboursement" "$BK_RULE_PLAFOND"
    _bk_rule "$hub" crm delai-retractation published verified "" \
      "Délai de rétractation" "Le client dispose de 14 jours pour se rétracter."

    _bk_feature "$root" crm campagne-printemps active "Campagne fidélité de printemps" "" \
      'external_refs:
  knowledge_applies: [knowledge://crm/inexistante, knowledge://crm/remise-fidelite-v2, knowledge://billetterie/relance-eligibilite-produits-copie]' \
      "Campagne saisonnière."

    # Liens vers une fiche feature existante (feature://) plutôt que vers le hub.
    _bk_feature "$root" crm conditions-beneficiaire "done" "Conditions du bénéficiaire" "" "$none" \
      "Référence : conditions pour changer de bénéficiaire." reference
    _bk_feature "$root" crm regle-brouillon draft "Règle en brouillon" "" "$none" \
      "Règle pas encore validée." reference
    _bk_feature "$root" front changer-beneficiaire active "Changer de bénéficiaire" "" \
      'external_refs:
  knowledge_applies: [feature://crm/conditions-beneficiaire]' \
      "Livre le changement de bénéficiaire."
    _bk_feature "$root" crm campagne-ete active "Campagne d'été" "" \
      'external_refs:
  knowledge_applies: [feature://crm/regle-brouillon, feature://crm/reprendre-panier-email, feature://autre-depot/crm/conditions-x, feature://crm/absente]' \
      "Campagne saisonnière."
  fi

  _bk_feature "$root" crm reprendre-panier-email active "Reprendre un panier depuis un e-mail" \
    "$kw_elig" "$r_panier" "$b_panier"
  _bk_feature "$root" front bandeau-relance-panier active "Bandeau de reprise du panier sur le site" \
    "$kw_elig" "$r_bandeau" "$b_bandeau"
  _bk_feature "$root" billetterie billets-nominatifs-relance active "Autoriser la relance des billets nominatifs" \
    "$kw_elig" "$r_billets" "$b_billets"
  _bk_feature "$root" crm relance-factures-sms "done" "Relancer les factures impayées par SMS" \
    "" "$r_sms" "$b_sms"
  _bk_feature "$root" crm remboursement-anticipe "done" "Remboursement anticipé d'une commande" \
    "" "$r_rembourse" "$b_rembourse"
  # Règle propre à une seule feature : elle reste dans l'OKF, sans hub.
  _bk_feature "$root" crm export-comptable active "Export comptable mensuel" "" "$none" \
    "Exporte les ventes du mois. Règle propre à cet export : montants arrondis au centime supérieur."
  # Ancienne fiche, sans lien métier ni mots-clés.
  _bk_feature "$root" front legacy-page "done" "Legacy page" "" "$none" "Ancienne page."
}
