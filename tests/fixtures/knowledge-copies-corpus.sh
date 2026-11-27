#!/bin/bash
# knowledge-copies-corpus.sh — Corpus fictif de workflow/knowledge-rule-copy-campaign.
#
# Usage (sourcé, après tests/fixtures/business-knowledge-corpus.sh) :
#   build_copies_corpus <racine-projet> <racine-voisin>
# Le projet porte ses fiches sous .docs/features, un hub sous <racine>/hub ;
# le voisin (nom de lien « voisin ») porte une seule référence.
#
# Réponses attendues, figées avant l'écriture de la commande (2026-11-27).
#
# Référence locale feature://crm/conditions-beneficiaire
#   termes  : « bénéficiaire modifiable », « NB_MOD_BENEF »
#   valeurs : « 48 h », « 2 changements »
#   | fiche                        | attendu                  | termes trouvés | valeurs manquantes |
#   | crm/vente-guichet            | candidate (fidèle)       | les deux       | aucune             |
#   | front/espace-client (done)   | candidate (fidèle)       | les deux       | aucune             |
#   | billetterie/revente          | candidate (divergente)   | les deux       | 48 h               |
#   | crm/export-entrepot          | candidate (faux positif) | NB_MOD_BENEF   | les deux           |
#   | front/changer-beneficiaire   | exclue : linked          |                |                    |
#   | crm/proposition-delai        | exclue : linked          |                |                    |
#   | crm/ancien-guichet           | exclue : closed          |                |                    |
#   | crm/archive-guichet          | exclue : closed          |                |                    |
#   | crm/conditions-beneficiaire  | exclue : reference       |                |                    |
#   | crm/mots-cles-seuls          | absente (terme dans le seul frontmatter) |  |                    |
#   | crm/sans-rapport             | absente                  |                |                    |
#   | crm/terme-coupe              | candidate (fidèle)       | les deux       | aucune             |
#
# Passages (ajout du 2026-11-27, correction 4 du passage 1 de relecture) :
# crm/terme-coupe porte « bénéficiaire » et « modifiable » de part et d'autre
# d'un retour à la ligne (un seul passage, deux lignes, avec « 48 h ») puis un
# tableau dont seule la ligne « NB_MOD_BENEF | 2 changements » est rendue,
# seule : exactement deux passages.
#
# Référence voisine feature://voisin/crm/regle-voisine
#   terme « plafond de remboursement », valeur « 500 euros »
#   crm/remboursement-guichet : candidate, tout trouvé ;
#   crm/remboursement-web : exclue linked (lien feature://voisin/...).
#
# Règle du hub knowledge://crm/relance-eligibilite
#   terme « éligibles à la relance », valeur « billets nominatifs sont exclus »
#   crm/relance-panier : candidate, tout trouvé ;
#   billetterie/relance-billets : candidate, valeur manquante ;
#   front/bandeau-relance : exclue linked (knowledge_applies) ;
#   crm/relance-ancienne : exclue linked (ancien lien `knowledge`, forme courte).
#
#   Refusées (ajout du 2026-11-27, correction 1) : knowledge://crm/relance-copie
#   (copie locale, canonical_ref vers relance-eligibilite) et
#   knowledge://crm/glossaire-relance (type glossary), toutes deux signées.
#
# Erreurs (code 1) : référence absente, fiche qui n'est pas reference/contract,
# référence retirée, aucune signature, liste en ligne, caractère interdit,
# signature trop courte, clé en double, dépôt voisin non indiqué ou absent,
# règle du hub copie locale ou d'un autre type que business_rule.
#
# Liste blanche (ajout du 2026-11-27, correction 2) : crm/accents-admis
# (« Œuvre éligible », « Ÿ à ÿ », « jusqu'à 48 h ») est lue sans erreur ;
# crm/emoji (« 🔥 délai »), crm/euro (« 500 € ») et crm/apostrophe-typo
# (« jusqu’à 48 h ») sont refusées.

BKC_RULE="le bénéficiaire modifiable jusqu'à 48 h avant la séance, dans la limite de 2 changements par billet (NB_MOD_BENEF)."
BKC_SIGS=$'copy_terms:\n  - bénéficiaire modifiable\n  - NB_MOD_BENEF\ncopy_values:\n  - 48 h\n  - 2 changements'

build_copies_corpus() {
  local root="$1" neighbor="$2" none='external_refs: {}'

  # --- Référence locale et ses copies ---------------------------------------
  _bk_feature "$root" crm conditions-beneficiaire "done" "Conditions du bénéficiaire" "" \
    "$none"$'\n'"$BKC_SIGS" "Règle : $BKC_RULE" reference
  _bk_feature "$root" crm vente-guichet active "Vente au guichet" "" "$none" \
    "Vend au guichet."$'\n\n'"Règle : $BKC_RULE"
  _bk_feature "$root" front espace-client "done" "Espace client" "" "$none" \
    "Rappel : Bénéficiaire modifiable jusqu'à 48 h avant la séance, 2 changements au plus (nb_mod_benef)."
  _bk_feature "$root" billetterie revente active "Revente de billets" "" "$none" \
    "Règle : le bénéficiaire modifiable jusqu'à 24 h avant la séance, dans la limite de 2 changements (NB_MOD_BENEF)."
  _bk_feature "$root" crm export-entrepot active "Export vers l'entrepôt" "" "$none" \
    "Exporte la colonne NB_MOD_BENEF vers l'entrepôt de données."
  _bk_feature "$root" front changer-beneficiaire active "Changer de bénéficiaire" "" \
    'external_refs:
  knowledge_applies: [feature://crm/conditions-beneficiaire]' \
    "Règle : $BKC_RULE"
  _bk_feature "$root" crm proposition-delai active "Allonger le délai" "" \
    $'external_refs:\n  knowledge_proposes:\n    - feature://crm/conditions-beneficiaire' \
    "Propose de rendre le bénéficiaire modifiable jusqu'à 72 h avant la séance."
  _bk_feature "$root" crm ancien-guichet deprecated "Ancien guichet" "" "$none" "Règle : $BKC_RULE"
  _bk_feature "$root" crm archive-guichet archived "Guichet archivé" "" "$none" "Règle : $BKC_RULE"
  _bk_feature "$root" crm mots-cles-seuls active "Mots-clés seuls" '["bénéficiaire modifiable"]' "$none" \
    "Gère les mots-clés."
  _bk_feature "$root" crm sans-rapport active "Sans rapport" "" "$none" "Calcule la TVA."
  _bk_feature "$root" crm terme-coupe active "Terme coupé" "" "$none" \
    $'Le bénéficiaire\nmodifiable  jusqu\'à 48 h avant la séance.\n\n| Règle | Valeur |\n|---|---|\n| NB_MOD_BENEF | 2 changements |'

  # --- Références en erreur ---------------------------------------------------
  _bk_feature "$root" crm sans-signature active "Référence sans signature" "" "$none" "Règle." reference
  _bk_feature "$root" crm reference-retiree deprecated "Référence retirée" "" \
    "$none"$'\ncopy_terms:\n  - bénéficiaire modifiable' "Règle." reference
  _bk_feature "$root" crm forme-en-ligne active "Liste en ligne" "" \
    "$none"$'\ncopy_terms: [bénéficiaire modifiable, NB_MOD_BENEF]' "Règle." reference
  _bk_feature "$root" crm caractere-interdit active "Caractère interdit" "" \
    "$none"$'\ncopy_terms:\n  - délai: 48 h' "Règle." contract
  _bk_feature "$root" crm trop-court active "Signature trop courte" "" \
    "$none"$'\ncopy_terms:\n  - ab' "Règle." reference
  _bk_feature "$root" crm cle-double active "Clé en double" "" \
    "$none"$'\ncopy_terms:\n  - bénéficiaire modifiable\ncopy_terms:\n  - NB_MOD_BENEF' "Règle." reference
  _bk_feature "$root" crm accents-admis active "Accents admis" "" \
    "$none"$'\ncopy_terms:\n  - Œuvre éligible\n  - Ÿ à ÿ\ncopy_values:\n  - jusqu\'à 48 h' "Règle." reference
  _bk_feature "$root" crm emoji active "Emoji" "" "$none"$'\ncopy_terms:\n  - 🔥 délai' "Règle." reference
  _bk_feature "$root" crm euro active "Symbole euro" "" "$none"$'\ncopy_terms:\n  - 500 €' "Règle." reference
  _bk_feature "$root" crm apostrophe-typo active "Apostrophe typographique" "" \
    "$none"$'\ncopy_terms:\n  - jusqu’à 48 h' "Règle." reference

  # --- Référence d'un dépôt voisin -------------------------------------------
  _bk_feature "$neighbor" crm regle-voisine active "Plafond de remboursement" "" \
    "$none"$'\ncopy_terms:\n  - plafond de remboursement\ncopy_values:\n  - 500 euros' \
    "Plafond de remboursement : 500 euros par commande." reference
  _bk_feature "$root" crm remboursement-guichet active "Remboursement au guichet" "" "$none" \
    "Règle : plafond de remboursement de 500 euros par commande."
  _bk_feature "$root" crm remboursement-web active "Remboursement en ligne" "" \
    'external_refs:
  knowledge_applies: [feature://voisin/crm/regle-voisine]' \
    "Règle : plafond de remboursement de 500 euros par commande."

  # --- Règle du hub ------------------------------------------------------------
  _bk_rule "$root/hub" crm relance-eligibilite published verified "Revue du 2026-11-20" \
    "Éligibilité à la relance" "Seuls les produits en vente libre sont éligibles à la relance de panier ; les billets nominatifs sont exclus."
  _bk_rule "$root/hub" crm relance-copie published verified "Revue du 2026-11-20" \
    "Copie de l'éligibilité" "Seuls les produits en vente libre sont éligibles à la relance de panier." \
    knowledge://crm/relance-eligibilite
  _bk_rule "$root/hub" crm glossaire-relance published verified "Revue du 2026-11-20" \
    "Glossaire de la relance" "Relance : message envoyé aux clients éligibles à la relance."
  sed 's/^type: business_rule$/type: glossary/' "$root/hub/knowledge/crm/glossaire-relance.md" > "$root/hub/rule.tmp"
  mv "$root/hub/rule.tmp" "$root/hub/knowledge/crm/glossaire-relance.md"
  local rule
  for rule in relance-eligibilite relance-copie glossaire-relance; do
    awk 'NR > 1 && /^---$/ && !done { print "copy_terms:"; print "  - éligibles à la relance"; print "copy_values:"; print "  - billets nominatifs sont exclus"; done = 1 } { print }' \
      "$root/hub/knowledge/crm/$rule.md" > "$root/hub/rule.tmp"
    mv "$root/hub/rule.tmp" "$root/hub/knowledge/crm/$rule.md"
  done
  _bk_feature "$root" crm relance-panier active "Relance de panier" "" "$none" \
    "Règle : Seuls les produits en vente libre sont éligibles à la relance de panier ; les billets nominatifs sont exclus."
  _bk_feature "$root" billetterie relance-billets active "Relance des billets" "" "$none" \
    "Règle : Tous les produits du panier sont éligibles à la relance."
  _bk_feature "$root" front bandeau-relance active "Bandeau de relance" "" \
    'external_refs:
  knowledge_applies: [knowledge://crm/relance-eligibilite]' \
    "Règle : Seuls les produits en vente libre sont éligibles à la relance de panier."
  _bk_feature "$root" crm relance-ancienne "done" "Relance ancienne" "" \
    $'external_refs:\n  knowledge:\n    - crm/relance-eligibilite' \
    "Règle : Seuls les produits en vente libre sont éligibles à la relance."
}
