**VERDICT bloqué.** Onze des douze constats précédents sont levés. La version TFVC examinée reste inconnue. La réécriture a aussi laissé le pilote affirmer à tort que la nouvelle référence a été validée par le métier.

Relecteur effectif : Codex, revue adverse non croisée. Aucun fichier n’a été modifié.

## Vérification des constats précédents

| Constat précédent | État | Preuve |
|---|---|---|
| Période fausse | **Levé** | La référence décrit maintenant les commandes depuis l’année précédente et les annonces actives sans limite de date. Le code applique bien ces deux règles (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:100-110`, `sp_2nd_get_tax_info.sql:44-99`, `sp_2nd_get_tax_info.sql:136-193`). |
| Annonces non vendues oubliées | **Levé** | Les statuts 1 et 3 sont explicitement comptés dans le nombre et le montant (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:96-110`, `sp_2nd_get_tax_info.sql:57-66`, `sp_2nd_get_tax_info.sql:85-99`). |
| Statut payé mal décrit | **Levé avec une imprécision mineure** | Le cas particulier du statut 5 est maintenant expliqué (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:105-117`, `sp_2nd_get_tax_info.sql:68-83`). La phrase oublie toutefois que le statut 3 peut aussi retenir une année. |
| Valeurs de repli absentes | **Levé** | Les valeurs 30 et 2 000, leur remplacement valeur par valeur et le cas zéro sont documentés (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:74-78`, `sp_2nd_get_tax_info.sql:25-40`). |
| Question R1 ambiguë | **Levé** | L’absence de paramétrage et la valeur zéro sont désormais distinguées, avec leurs conséquences (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:158`, `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:63,71`). |
| Question R2 orientée | **Levé** | Les deux choix documentaires et leurs coûts sont exposés sans décision implicite (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:159`, `.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:64,72`). |
| Copie partielle C6 oubliée | **Levé** | C6 est maintenant reconnue comme copie partielle et rattachée à R3 (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:50,54-56,65`). |
| Passage C3, lignes 203-204, oublié | **Levé** | Ce passage figure dans C3 et R1 (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:47,63`, `.docs/features/back/marche-secondaire-parametrage-fiscalite-frais.md:203-204`). |
| Effet du lot sur chaque vendeur oublié | **Levé** | La référence indique que chaque vendeur reçoit le montant de tout le lot (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:127-132`, `sp_ws_2ndsetlisting.sql:781-846`). |
| Réserve sur les valeurs non convertibles absente | **Levé** | La référence précise que la valeur de repli subsiste après un échec de conversion (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:74-78`, `sp_2nd_get_tax_info.sql:36-40`). |
| Société sans pays mal décrite | **Levé** | Le pays est exigé, mais le SIRET ou la TVA ne le sont que si le pays vaut France (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:84-92`, `sp_2nd_get_tax_info.sql:204-223`). |
| Branche et changeset non relevés | **Non levé** | La référence reconnaît elle-même que le changeset n’est pas connu (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:187-189`). Or la copie locale de `Src` peut être en retard sur `Recette` (`.ai/project/index.md:39-43`). |

## Exactitude des sections métier

| Section et phrase | Résultat |
|---|---|
| **Règle : dépassement par le nombre, le montant net ou `2NDSEUILNIF`** | Exact. Les comparaisons sont strictes (`sp_2nd_get_tax_info.sql:112-119`, `sp_2nd_get_tax_info.sql:206-213`). |
| **Règle : première ligne du paramétrage, replis 30 et 2 000, valeur zéro appliquée** | Exact (`sp_2nd_get_tax_info.sql:25-40`). |
| **Ce qui est exigé : quatre cas du tableau** | Exact. Les quatre plages citées sont justes (`sp_2nd_get_tax_info.sql:112-119`, `sp_2nd_get_tax_info.sql:206-213`). |
| **Société sans pays et indicateurs rendus** | Exact, mais la phrase sur les indicateurs n’a pas sa propre citation. Les lignes utiles sont `sp_2nd_get_tax_info.sql:127-132` et `sp_2nd_get_tax_info.sql:220-225`. |
| **Comptage par annonce et par année, non limité aux ventes conclues** | Exact (`sp_2nd_get_tax_info.sql:44-105`, `sp_2nd_get_tax_info.sql:136-199`). |
| **Années retenues** | Exact (`sp_2nd_get_tax_info.sql:44-66`, `sp_2nd_get_tax_info.sql:136-158`). |
| **Annonces comptées** | Exact (`sp_2nd_get_tax_info.sql:68-99`, `sp_2nd_get_tax_info.sql:160-193`). |
| **Montant net et montant brut rendu** | Exact, mais la citation ne couvre que le calcul. Le montant brut rendu se trouve aux lignes 120 et 214 (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:111-113`, `sp_2nd_get_tax_info.sql:101-120`, `sp_2nd_get_tax_info.sql:195-214`). |
| **Cas d’un vendeur qui ne possède que des annonces payées** | Exact. La mention « revendue ou en vente » devrait aussi citer les annonces en cours d’achat, statut 3 (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:115-117`, `sp_2nd_get_tax_info.sql:53-66`, `sp_2nd_get_tax_info.sql:80-83`). |
| **Choix entre société et client** | Exact (`sp_2nd_get_tax_info.sql:50-54`, `sp_2nd_get_tax_info.sql:142-146`, `sp_ws_2ndsetlisting.sql:806-827`). |
| **Nouvelle annonce : ajout d’une annonce et du montant net du lot** | Exact, mais la citation doit finir à la ligne 785, pas 783. Le filtre sur le statut et le prix est à la ligne 784 (`sp_ws_2ndsetlisting.sql:778-785`). |
| **Contrôle billet par billet et même ajout pour chaque vendeur** | Exact (`sp_ws_2ndsetlisting.sql:792-846`). |
| **Ajout à une annonce existante : aucun ajout au cumul** | Exact, mais non sourcé dans la référence. La preuve est `sp_ws_2ndsetlisting.sql:205-206`, `sp_ws_2ndsetlisting.sql:247-270` et `sp_ws_2ndsetlisting.sql:778-785`. |
| **Blocage conditionné par `2ND_IS_TAXID_MD`** | Exact pour le seul contrôle fiscal (`sp_ws_2ndsetlisting.sql:208-210`, `sp_ws_2ndsetlisting.sql:864-877`). |
| **« Sinon elle passe »** | Inexact. Seul le refus fiscal est évité. D’autres contrôles ou écritures peuvent encore refuser la mise en vente. Le type fiscal reste rendu dans la réponse (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:137-140`, `sp_ws_2ndsetlisting.sql:856-877`, `sp_ws_2ndsetlisting.sql:1583-1599`). |
| **Règle voisine du paiement hors référence** | Non vérifiable dans les deux procédures demandées. La référence le présente correctement comme hors périmètre (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:142-144`). |

## Incohérences et questions ouvertes

| ID | Exactitude | Neutralité et compréhension |
|---|---|---|
| I1 | Exacte. Les statuts 1 et 3 sont comptés sans limite de date de séance (`sp_2nd_get_tax_info.sql:57-66`, `sp_2nd_get_tax_info.sql:85-99`). | Question neutre et compréhensible (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:154`). |
| I2 | Exacte sur le fond. La formulation oublie le statut 3 parmi les annonces pouvant retenir l’année (`sp_2nd_get_tax_info.sql:53-66`, `sp_2nd_get_tax_info.sql:80-83`). | Question neutre et compréhensible (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:155`). |
| I3 | Exacte (`sp_2nd_get_tax_info.sql:44-66`, `sp_2nd_get_tax_info.sql:136-158`). | Question neutre et compréhensible (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:156`). |
| I4 | Exacte (`sp_ws_2ndsetlisting.sql:778-846`). | Question neutre et compréhensible (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:157`). |
| R1 | Exacte. La copie omet les replis et conserve une hypothèse désormais réfutée (`.docs/features/back/marche-secondaire-parametrage-fiscalite-frais.md:108-116,129-135,203-204`, `sp_2nd_get_tax_info.sql:25-40`). | La question est neutre et distingue clairement absence de ligne et valeur zéro (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:71`). |
| R2 | Exacte. La copie décrit les statuts et le montant net, mais pas les seuils ni la période (`.docs/features/back/marche-secondaire-creation-listing-ws-partenaire.md:120-125`). | La question est neutre et présente les deux coûts documentaires (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:72`). |
| R3 | Exacte. La copie décrit correctement l’effet de `2NDSEUILNIF`, mais seulement partiellement (`.docs/features/back/nif-payout-blocage-defaut.md:58-69`, `sp_2nd_get_tax_info.sql:34,112-119,206-213`). | La question est neutre et compréhensible (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:73`). |

## Nouveau défaut introduit

Oui. La référence a été repassée « non relue par le métier », mais le pilote affirme encore qu’elle est « relue et signée par qhuy ». Il conserve aussi une ligne de relecture métier sans préciser qu’elle portait sur l’ancien texte. La ligne historique plus récente dit pourtant que cette validation ne vaut plus (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:22,32,80`, `.docs/features/reference/revente-vendeur-seuil-fiscal.md:37,43,190-197`).

## Constats classés

### Bloquants

- **Validation métier faussement acquise.** Le pilote présente la référence réécrite comme signée alors qu’elle ne l’est pas. Un décideur peut donc reprendre une règle non validée comme vérité métier. Il faut aligner les lignes 22 et 32 sur l’état réel, puis refaire une validation métier du nouveau texte (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:22,32,80`, `.docs/features/reference/revente-vendeur-seuil-fiscal.md:37,43,190-197`).

- **Version du code non identifiable.** Le changeset n’est toujours pas relevé et `Src` peut être en retard sur `Recette`. La règle n’est donc prouvée que contre la copie locale examinée. Il faut relever la branche serveur et le changeset exact, puis relire les deux procédures dans cette version (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:187-189`, `.ai/project/index.md:39-43`).

### Majeurs

- **Exception formulée trop largement.** « Sinon elle passe » affirme que la mise en vente réussit. Le code prouve seulement que le contrôle fiscal ne bloque pas. Il faut écrire « sinon le contrôle fiscal ne la refuse pas » et citer le retour du type fiscal (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:137-140`, `sp_ws_2ndsetlisting.sql:864-877`, `sp_ws_2ndsetlisting.sql:1583-1599`).

- **Résumé du pilote encore faux.** Le pilote réduit la règle à « plus de 30 reventes ou plus de 2 000 € ». Ces valeurs sont des replis paramétrables, et les annonces non vendues sont aussi comptées. Il faut décrire des seuils paramétrés, avec replis, appliqués aux annonces comptées (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:21`, `sp_2nd_get_tax_info.sql:25-40`, `sp_2nd_get_tax_info.sql:44-105`).

### Mineurs

- **Citations incomplètes.** Le filtre de la nouvelle annonce est à la ligne 784, plusieurs phrases exactes n’ont pas leur plage source, et le type fiscal rendu exige les lignes 856-862 et 1583-1599 (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:89-92,111-113,127-140`).

- **Statut 3 omis dans une conséquence.** Une annonce en cours d’achat peut aussi retenir l’année d’une annonce payée (`.docs/features/reference/revente-vendeur-seuil-fiscal.md:115-117,155`, `sp_2nd_get_tax_info.sql:57-66`).

- **C6 qualifiée à la fois de divergente et de non contradictoire.** La copie est partielle, mais son contenu est exact. Le classement devrait employer le même terme dans les deux tableaux (`.docs/pilots/2026-11-28-reprise-seuil-fiscal.md:50,65`).

VERDICT: blocked