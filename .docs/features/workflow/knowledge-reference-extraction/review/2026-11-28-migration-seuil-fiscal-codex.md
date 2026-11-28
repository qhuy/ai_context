Le dossier est bloqué. Les comparaisons strictes et les valeurs de repli sont bien décrites, mais la référence se trompe sur la période et sur la nature des opérations comptées. Elle ne peut donc pas encore servir de source unique.

## Classement C1 à C8

| Candidate | Conclusion |
|---|---|
| C1 | Le classement « divergente » reste acceptable si une description incomplète entre dans cette catégorie. Il s’agit surtout d’une copie incomplète, sans contradiction établie. `.docs/features/back/marche-secondaire-creation-listing-ws-partenaire.md:118-125` |
| C2 | Le classement « règle propre » est juste. Ces passages portent sur le code de refus, les tests, les risques et l’historique. `.docs/features/back/marche-secondaire-creation-listing-ws-partenaire.md:191`, `:212`, `:221`, `:268-270` |
| C3 | Le classement « divergente » est juste. La fiche rattache les seuils configurés à la même procédure, mais omet les valeurs de repli, la période et le paramètre de forçage. `.docs/features/back/marche-secondaire-parametrage-fiscalite-frais.md:129-135` |
| C4 | Le classement « faux positif » est juste pour la ligne d’historique. `.docs/features/back/marche-secondaire-parametrage-fiscalite-frais.md:209` |
| C5 | Le classement « faux positif » est juste. Le passage renvoie au blocage du paiement, qui est une règle voisine. `.docs/features/back/adyen-lien-paiement-payout-revente.md:127-134` |
| C6 | Le classement global « faux positif » est faux. La fiche porte surtout sur le paiement, mais elle recopie aussi une partie de la règle de `sp_2nd_get_tax_info`, notamment la fonction du paramètre `2NDSEUILNIF`. Ce passage doit être classé comme copie partielle divergente. `.docs/features/back/nif-payout-blocage-defaut.md:58-69` |
| C7 | Le classement « faux positif » est juste. La fiche renvoie seulement vers la règle du paiement. `.docs/features/back/payout-forcage-manuel-generique.md:64-68`, `:123-124`, `:162-165` |
| C8 | Le classement « faux positif » est juste. La procédure et les seuils figurent seulement dans une exclusion de périmètre. `.docs/features/sql/proprietaire-billet-second-marche.md:62-66` |

Aucune copie entièrement fidèle n’a été manquée dans les six fiches. En revanche, une seconde répétition divergente a été oubliée dans C3 : la foire aux questions répète que les seuils configurés déclenchent l’indicateur fiscal. `.docs/features/back/marche-secondaire-parametrage-fiscalite-frais.md:203-204`, `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:47-48`

## Constats bloquants

- **La période décrite par la référence est fausse.** La procédure ne construit pas une liste fixe contenant l’année précédente et l’année en cours. Elle ajoute les années des ventes au statut 4 depuis l’année précédente, sans borne supérieure, puis toutes les années de séance des annonces aux statuts 1 et 3, sans filtre temporel. La référence et R2 réduisent à tort cette logique à deux années civiles. `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:44-66`, `:68-99`, `:136-193` ; `.docs/features/reference/revente-vendeur-seuil-fiscal.md:91-95` ; `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:63`

- **La référence parle de “reventes”, alors que le code compte aussi des annonces non vendues.** Les statuts 1 et 3 sont inclus dans le nombre et le montant. Le montant présenté comme « net revendu » comprend donc des montants encore listés ou en cours d’achat. `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:65-66`, `:81-104`, `:157-158`, `:174-198` ; `.docs/features/reference/revente-vendeur-seuil-fiscal.md:47-64`

- **Le statut “Payé” n’est pas compté dans tous les cas annoncés.** Une année est amorcée par un statut 4 ou par une annonce active, mais jamais par un statut 5 seul. Un vendeur qui ne possède que des annonces payées peut donc obtenir un cumul nul. Cette exception manque dans la référence. `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:53-66`, `:80-83`, `:145-158`, `:173-176` ; `.docs/features/reference/revente-vendeur-seuil-fiscal.md:91-95`

## Constats majeurs

- **La campagne présente 30 et 2 000 comme la règle générale, alors qu’il s’agit de valeurs de repli.** Toute première ligne valide de `VEN_FISCAL_PARAMETRE` les remplace. Le script historique contient même une configuration à 20 transactions et 3 000 €. Le résumé devrait annoncer d’abord les seuils configurés, puis le repli. `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:19-22` ; `.docs/features/reference/revente-vendeur-seuil-fiscal.md:7`, `:47-70` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:25-40` ; `Billetterie.SQL2/Scripts/Archive/V.09.xx/Sprint 123/biprod/01 - Tables.sql:133-136`

- **R1 reprend un constat faux sur l’absence de configuration.** La fiche affirme que les seuils restent à zéro, mais le contrôleur remplace son objet initial par `null` lorsque la table est vide, provoque une exception, puis renvoie `null`. La procédure fiscale applique, elle, 30 et 2 000. `.docs/features/back/marche-secondaire-parametrage-fiscalite-frais.md:108-116` ; `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:62` ; `App Web API/WebAPI.Organization/Controllers/FiscalReventeController.cs:19-32` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:25-40`

- **La question R1 est ambiguë.** « Aucun seuil » peut signifier désactiver le contrôle ou enregistrer zéro. Ces choix ont des effets opposés : avec un seuil égal à zéro, tout cumul positif dépasse le seuil. L’option proposée suppose seulement le premier sens. `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:69` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:112-119`, `:206-213`

- **R2 n’établit aucune divergence métier.** Le registre reconnaît lui-même qu’il manque seulement des informations. Sa question porte sur l’organisation de la documentation, pas sur une règle métier à trancher. Elle favorise aussi le renvoi en ne donnant qu’un risque à l’autre option. `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:63`, `:70`

- **`copy_values: [2000]` n’est défendable que comme signal de recherche manuelle.** Le registre montre que cette valeur classe C3 comme fidèle alors que l’agent la juge divergente. Inversement, une copie fidèle écrivant « 2 000 » est classée divergente. Les autres graphies sont également à vérifier. `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:30-39` ; `.docs/features/reference/revente-vendeur-seuil-fiscal.md:22-23`, `:160`

- **La référence masque un effet important du lot en cours.** Le montant de tout le lot est calculé une seule fois, puis le même montant est ajouté au cumul de chaque vendeur parcouru. La fiche candidate signale ce risque, mais la référence laisse croire que seul le montant propre au vendeur est ajouté. `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_ws_2ndsetlisting.sql:778-785`, `:792-846` ; `.docs/features/reference/revente-vendeur-seuil-fiscal.md:98-100` ; `.docs/features/back/marche-secondaire-creation-listing-ws-partenaire.md:221-223`

- **C6 contient bien une copie de la sous-règle du paramètre.** Elle explique que `2NDSEUILNIF` contourne les seuils dans `sp_2nd_get_tax_info`. La qualifier entièrement de règle voisine ferait conserver une deuxième description du même comportement. `.docs/features/back/nif-payout-blocage-defaut.md:58-69` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:112-119`, `:206-213`

## Constats mineurs

- **La première ligne de paramétrage ne remplace pas toujours les deux valeurs.** Une valeur nulle ou non convertible conserve le repli correspondant. La formulation actuelle affirme un remplacement sans cette réserve. `.docs/features/reference/revente-vendeur-seuil-fiscal.md:68-70` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:36-40`

- **Le seuil zéro n’est pas une hypothèse.** Le code prouve qu’une valeur zéro valide remplace le repli et que tout cumul positif la dépasse. `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:62` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:36-40`, `:112-119`

- **La description du frontmatter généralise trop les informations exigées.** Pour une société sans pays fiscal, le code exige le pays mais pas automatiquement un SIRET ou une TVA. Le tableau détaillé est correct, mais le résumé ne porte pas cette nuance. `.docs/features/reference/revente-vendeur-seuil-fiscal.md:7`, `:79-84` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:204-213`

- **R2 ne donne pas de lignes SQL précises.** Il renvoie seulement aux blocs nommés de la procédure. Cela ne permet pas à un relecteur de vérifier rapidement la période et les statuts, qui sont justement erronés dans la synthèse. `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:63`

- **La validation n’identifie ni branche ni changeset TFVC.** La référence dit seulement que le code a été lu le 28 novembre. Or le workspace local ne contient que `Src`, qui peut être en retard sur `Recette`. `.docs/features/reference/revente-vendeur-seuil-fiscal.md:150-153` ; `.ai/project/index.md:37-43`

Les comparaisons strictement supérieures, le paramètre `2NDSEUILNIF`, les conditions propres au client et à la société, ainsi que le blocage conditionné par `2ND_IS_TAXID_MD` sont conformes au code. `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_2nd_get_tax_info.sql:112-129`, `:204-223` ; `Billetterie.SQL2/Scripts/v0 - Referentiel/PROC/sp_ws_2ndsetlisting.sql:856-876`

Lecture terminée. Aucun fichier n’a été modifié.

Sources : pilote et référence relus intégralement ; six fiches candidates ; procédures `sp_2nd_get_tax_info` et `sp_ws_2ndsetlisting` ; contrôleur et modèle du paramétrage fiscal pour vérifier R1.

VERDICT: blocked