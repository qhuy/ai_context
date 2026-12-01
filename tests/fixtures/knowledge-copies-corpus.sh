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
#   | crm/seuils-proches           | candidate (divergente)   | les deux       | 48 h ; 2 changements |
#
# Valeurs délimitées (ajout du 2026-11-27, constat bloquant du passage 1 de
# relecture du lot 2) : crm/seuils-proches écrit « 148 h » et « 12 changements » ;
# une valeur n'est trouvée que si elle n'est ni précédée ni suivie d'une lettre
# (accents compris), d'un chiffre ou d'un « _ » collé à elle (« 48 h » n'est pas
# dans « 148 h », ni dans « 48 heures »). Les termes restent cherchés comme
# texte exact (repérage, lot 1).
#
# Bornes des valeurs (ajout du 2026-11-27, constat bloquant du passage 2) :
# référence feature://crm/protocole-echange, valeurs « version 2. » et
# « 48 h ». La borne droite est toujours contrôlée, même quand la valeur finit
# par une ponctuation ; un nombre ne se prolonge pas par « . » ou « , » suivi
# d'un chiffre (« 0,48 h », « 48,5 h ») ; seule une lettre (ASCII, ou lettre
# UTF-8 sur deux octets hors « × » et « ÷ ») compte comme lettre : guillemets
# typographiques, espace insécable et ponctuation non ASCII sont des bornes.
#   crm/echange-fidele (« version 2. », « «48 h» ») : --check code 0 ;
#   crm/echange-divergent (« version 2.1 », « 0,48 h ») : --check code 2, les
#   deux valeurs manquantes ;
#   crm/echange-accent (« version 2.é », « 48 hé ») : --check code 2, les deux
#   valeurs manquantes.
#
# Bornes inversées (ajout du 2026-11-27, constat bloquant du passage 3, choix
# de l'utilisateur) : tout caractère non ASCII compte comme lettre, sauf une
# liste fermée de bornes : espace insécable (U+00A0) et espace fine insécable
# (U+202F), guillemets « », apostrophes et guillemets ‘ ’ “ ”, tirets – —,
# points de suspension …. Une lettre sur trois ou quatre octets n'est donc
# plus une borne ; un symbole hors liste (×, °, €) non plus : le doute penche
# vers « divergente », jamais vers « fidèle ».
#   crm/echange-large (« version 2.中 », « 48 hẞ » et « 48 h𝐀 ») : --check
#   code 2, les deux valeurs manquantes ;
#   crm/echange-bornes (« version 2. » suivi d'une espace insécable, « 48 h »
#   précédé de « — » et suivi d'une espace fine insécable) : --check code 0 ;
#   crm/echange-fidele (« «48 h» ») reste fidèle.
#
# Passages (ajout du 2026-11-27, correction 4 du passage 1 de relecture) :
# crm/terme-coupe porte « bénéficiaire » et « modifiable » de part et d'autre
# d'un retour à la ligne (un seul passage, deux lignes, avec « 48 h ») puis un
# tableau dont seule la ligne « NB_MOD_BENEF | 2 changements » est rendue,
# seule : exactement deux passages.
# Sortie texte (ajout du 2026-11-27, réserve 2 du passage 2, figé avant le
# code) : le premier passage s'affiche « l.<début>-<fin> : Le bénéficiaire… »,
# le second, d'une seule ligne, « l.<ligne> : | NB_MOD_BENEF | 2 changements | ».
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
# Contrôle de fidélité `copies <référence> --check <fiche>:<début>-<fin>`
# (lot 2, figé le 2026-11-27 avant le code ; codes 0 fidèle, 2 divergente,
# 1 erreur ; code 3 ajouté le 2026-11-30). Plage = passages entiers du corps.
# Les codes 0 et 2 ci-dessous supposent une référence vérifiée contre le code
# et applicable ; sinon le verdict est rendu mais le code vaut 3 (aucune
# reprise) : référence locale ou voisine non relue ni à relecture croisée
# valide, rapport périmé, statut autre que active ou done ; règle du hub non
# published, sans freshness.status verified ou sans freshness.evidence. Au
# départ, seule la règle du hub (published, verified, evidence) est vérifiée.
# Depuis le 2026-12-01, toute règle du hub rend le code 3 (motif
# hub_rule_to_migrate, suite « s'arrêter et demander ») : les deux lignes
# knowledge:// ci-dessous gardent leur verdict, avec le code 3.
#   | référence                  | fiche, plage                              | attendu                         |
#   | crm/conditions-beneficiaire| crm/vente-guichet, passage « Règle : »    | 0 fidèle                        |
#   | crm/conditions-beneficiaire| front/espace-client (done), son passage   | 0 fidèle                        |
#   | crm/conditions-beneficiaire| crm/terme-coupe, ses deux passages        | 0 fidèle (valeurs réunies)      |
#   | crm/conditions-beneficiaire| crm/terme-coupe, premier passage seul     | 2 divergente, manque 2 changements |
#   | crm/conditions-beneficiaire| billetterie/revente, son passage          | 2 divergente, manque 48 h       |
#   | crm/conditions-beneficiaire| crm/seuils-proches, son passage           | 2 divergente, manquent 48 h et 2 changements |
#   | crm/conditions-beneficiaire| crm/export-entrepot, son passage          | 2 (les deux valeurs manquent ; l'agent le classe faux positif) |
#   | voisin/crm/regle-voisine   | crm/remboursement-guichet, son passage    | 0 fidèle                        |
#   | knowledge://crm/relance-eligibilite | crm/relance-panier             | fidèle, code 3 (hub : arrêt)    |
#   | knowledge://crm/relance-eligibilite | billetterie/relance-billets    | divergente, code 3 (hub : arrêt) |
#   Erreurs (code 1) : début au milieu d'un passage, fin au milieu d'un
#   passage, plage dans le frontmatter, fin avant début, argument mal formé,
#   fiche inconnue, fiche exclue (front/changer-beneficiaire : linked ;
#   crm/ancien-guichet : closed), référence sans copy_values
#   (crm/termes-seuls, termes seuls).
#
# Essai complet de campagne (test de campagne, contrat du 2026-11-30, le code
# fait foi) : après vérification de chaque référence (code 3 avant), l'agent
# reprend les copies fidèles vente-guichet, espace-client, terme-coupe (deux
# passages) et remboursement-guichet (renvoi fixe « Applique la règle
# <titre>, voir le lien. » + knowledge_applies) ; remplace revente, que le
# code contredit, après trace (registre, « Copies remplacées » de la
# référence) ; laisse intacte seuils-proches, que le code ne permet pas de
# trancher (« Incohérences ouvertes ») ; ne touche pas export-entrepot (faux
# positif). Ensuite `copies` ne garde comme candidates qu'export-entrepot et
# seuils-proches ; hors plage et lien, chaque fiche reprise est inchangée ; le
# voisin n'est jamais écrit.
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
#
# Lot 3, contrôle des copies restantes (figé le 2026-11-27 avant le code).
# Exception « pas une copie » : crm/export-declare porte le terme
# NB_MOD_BENEF et external_refs.knowledge_not_copy vers
# feature://crm/conditions-beneficiaire : `copies` la rend exclue `not_copy`
# (texte : « déclarée pas une copie »), `--check` la refuse (code 1), elle
# n'est jamais signalée comme copie restante.
# `check-links --copies` (référence signée du dépôt courant, des voisins
# indiqués et du hub) ajoute un problème `unlinked_copy` par candidate :
#   conditions-beneficiaire : vente-guichet, espace-client, revente,
#   export-entrepot, terme-coupe, seuils-proches (jamais export-declare,
#   changer-beneficiaire, ancien-guichet) ;
#   voisin/crm/regle-voisine : remboursement-guichet ;
#   knowledge://crm/relance-eligibilite : relance-panier, relance-billets ;
#   aucune ligne pour les règles du hub refusées (relance-copie,
#   glossaire-relance) ; une ligne `copies_unavailable` pour crm/emoji
#   (signatures refusées).
# Sans `--copies`, la sortie de `check-links` est inchangée. Codes : `--gate
# --copies` rend 0 malgré les copies ; avec knowledge.copies_strict: true, 1 ;
# `--strict --copies` rend 1. AIC_COPY_ALL=1 dans l'environnement ne change
# pas la sortie de `copies --json`.
# Après une reprise des seules copies fidèles (scénario du contrôle des copies
# restantes, export-entrepot déclarée pas une copie), il reste pour
# conditions-beneficiaire revente et seuils-proches, copies divergentes pas
# encore comparées au code ; la campagne complète (essai ci-dessus) remplace
# aussi revente et laisse seuils-proches ouverte.
#
# Voisin illisible (ajout du 2026-11-27, constat bloquant du passage 1 de
# relecture du lot 3, choix de l'utilisateur) : un voisin indiqué mais absent
# ne produit aucune ligne de copie, en texte comme en JSON, et ne change aucun
# code. Projet sans aucun copy_terms avec ce voisin : `check-links --copies`
# rend la même sortie et le même code que sans l'option, en mode par défaut,
# --gate, --gate avec knowledge.copies_strict: true et --strict ; quand une
# fiche cite ce voisin, le problème neighbor_unavailable reste, seul. Sur ce
# corpus, ajouter un voisin absent ne change pas `check-links --copies`.
#
# Voisins en double (ajout du 2026-11-27, constat 2 du même passage) : deux
# noms vers le même voisin et un nom vers le dépôt courant donnent la même
# sortie que le seul nom d'origine : chaque référence et chaque candidate une
# seule fois, sous le premier nom du fichier.
#
# Index partagé (ajout du 2026-11-27, constat 3 du même passage) : pour chaque
# référence signée, les candidates et passages de `check-links --copies` sont
# exactement ceux de `copies <référence>`, et chaque copies_unavailable porte
# le message d'erreur de cette commande.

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
  _bk_feature "$root" crm export-declare active "Export déclaré" "" \
    $'external_refs:\n  knowledge_not_copy: [feature://crm/conditions-beneficiaire]' \
    "Exporte aussi la colonne NB_MOD_BENEF, sans en appliquer la règle."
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
  _bk_feature "$root" crm protocole-echange active "Protocole d'échange" "" \
    "$none"$'\ncopy_terms:\n  - protocole d\'échange\ncopy_values:\n  - version 2.\n  - 48 h' "Règle." reference
  _bk_feature "$root" crm echange-fidele active "Échange fidèle" "" "$none" \
    "Règle : le protocole d'échange suit la version 2. Délai de réponse «48 h»."
  _bk_feature "$root" crm echange-divergent active "Échange divergent" "" "$none" \
    "Règle : le protocole d'échange suit la version 2.1, délai de réponse 0,48 h."
  _bk_feature "$root" crm echange-accent active "Échange accentué" "" "$none" \
    "Règle : le protocole d'échange suit la version 2.é, délai de réponse 48 hé."
  _bk_feature "$root" crm echange-large active "Échange hors latin" "" "$none" \
    "Règle : le protocole d'échange suit la version 2.中, délai de réponse 48 hẞ ou 48 h𝐀."
  _bk_feature "$root" crm echange-bornes active "Échange entre bornes" "" "$none" \
    "Règle : le protocole d'échange suit la version 2."$'\xc2\xa0'"; délai de réponse —48 h"$'\xe2\x80\xaf'"au plus."
  _bk_feature "$root" crm seuils-proches active "Seuils proches" "" "$none" \
    "Règle : le bénéficiaire modifiable jusqu'à 148 h avant la séance, dans la limite de 12 changements (NB_MOD_BENEF)."

  # --- Références en erreur ---------------------------------------------------
  _bk_feature "$root" crm sans-signature active "Référence sans signature" "" "$none" "Règle." reference
  _bk_feature "$root" crm termes-seuls active "Référence à termes seuls" "" \
    "$none"$'\ncopy_terms:\n  - NB_MOD_BENEF' "Règle." reference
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
