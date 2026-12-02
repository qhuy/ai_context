---
pilot_id: "0000-template-reprise"
status: "active"
source: "reprise opportuniste des règles métier"
scope_primary: "product"
created_at: "YYYY-MM-DD"
updated_at: "YYYY-MM-DD"
active_item: ""
active_question: ""
next_hint: ""
---

# Pilot 0000-template-reprise — Reprise des règles <famille>

Copier vers `.docs/pilots/<AAAA-MM-JJ>-reprise-<famille>.md`. Gestes et
règles : `.ai/workflows/business-knowledge.md`, « Reprise des fiches
existantes ». Un agent remplit ce registre. Pendant la reprise, le code fait
foi : une copie que le code contredit est remplacée par le lien après avoir
été consignée ici ; seul ce que le code ne permet pas de trancher reste
ouvert. Aucune question n'arrête la reprise : chaque écart porte une
question, posée à qui consulte la fiche ou la référence.

## Famille

- Règles couvertes : <ensemble de règles, en mots métier>.
- Référence de la famille : <lien `feature://…` ou `knowledge://…`, ou « à créer »>.

## Création de la référence

Seulement si la référence est à créer ou à rapatrier
(`.ai/workflows/business-knowledge.md`, « Créer la référence d'un projet »).
La campagne démarre sur une référence relue et signée par le métier, ou
publiée non relue avec son bandeau et ses incohérences ouvertes (« Référence
non relue et incohérences ouvertes »).

| Étape | Détail | Preuve | Date |
|---|---|---|---|
| Origine | extraction du code, ou rapatriement depuis <lien de l'ancienne> |  |  |
| Référence créée | `feature://reference/<domaine>-<objet>-<aspect>` (brouillon) |  |  |
| Sources lues | dépôt, branche et révision lus ; comparaison à la production ; fichiers et lignes du code, documents |  |  |
| Signatures vérifiées | `copy_terms`, `copy_values` ; toutes les candidates de l'inventaire relues, graphies des valeurs comparées |  |  |
| Vérification contre le code | relecteur autre que l'extracteur (autre fournisseur pour un modèle), verdict go, chemin du rapport dans `<id>/review/`, en-tête `revision:`, `production:` (et `production_incoherence:` si différente) et `reference_sha256:` (`aic.sh knowledge fingerprint`), section « Éléments vérifiés » avec sources `fichier:ligne`, constats bloquants clos ; vaut relecture croisée pour une publication non relue |  |  |
| Relecture métier | qui, sur quelle preuve (cite le rapport de vérification) ; ou « publiée non relue » (bandeau, incohérences ouvertes) |  |  |
| Autres projets recensés | rapatriement seulement : projets qui visent l'ancienne, décision de chacun |  |  |
| Ancienne retirée | rapatriement seulement : `deprecated` avec renvoi, fait par le mainteneur du dépôt d'origine |  |  |

## Classement des candidates

Campagne seulement (`.ai/workflows/business-knowledge.md`, « Campagne de
reprise d'une famille ») : une ligne par passage que propose
`aic.sh knowledge copies <référence>`. Classement de l'agent, sur le sens :
`fidèle`, `contredite par le code`, `non tranchable` ou `faux positif`.
Contrôle : code de `copies <référence> --check <fiche>:<début>-<fin>` (0
fidèle, 2 divergente, 3 référence non vérifiée contre le code ou non
applicable). Le code 2 compare des écritures, pas le sens. Une copie fidèle
n'est reprise que contrôlée 0 ; classée fidèle mais contrôlée 2 (valeur
écrite autrement ou tue), elle est liée sans retouche ; une copie contredite
par le code, contrôlée 2 et consignée au tableau suivant. Code 3 : aucune
écriture, quel que soit le classement ; noter `code 3` dans la colonne
Contrôle, vérifier la référence, puis relancer le contrôle.

| ID | Fiche | Plage | Référence | Classement | Contrôle | Suite |
|---|---|---|---|---|---|---|
| C1 |  | l.… |  |  |  | reprise, liée sans retouche, reprise consignée D…, cas ouvert N…, ou faux positif |

## Copies contredites par le code

Remplacées par le lien sans question préalable. Avant d'écrire : texte exact
d'avant (champ `before` de `--check --json`), lignes de code qui font foi, et
ligne `R<n>` dans `## Copies remplacées` de la référence, qui n'est pas une
incohérence (`.ai/workflows/business-knowledge.md`, « Campagne de reprise
d'une famille », étape 6).

Le texte exact d'avant ne va jamais dans une cellule de tableau (une copie
peut être elle-même une ligne de tableau ou tenir sur plusieurs lignes) : la
cellule `Texte avant` renvoie à un bloc placé sous le tableau, une ligne
`Texte avant <ID>` suivie du texte exact entre deux lignes `~~~~`.

| ID | Fiche | Plage | Référence | Texte avant | Code qui fait foi (`fichier:ligne`) | Écart dans la référence | Renvoi après | Contrôle |
|---|---|---|---|---|---|---|---|---|
| D1 |  | l.… |  | bloc D1 |  | R… |  | code 2 |

Texte avant D1
~~~~
~~~~

## Cas que le code ne permet pas de trancher

Seul cas ouvert : code illisible, chemins contradictoires, production
différente de la révision lue. La fiche reste intacte ; l'écart est inscrit
dans `## Incohérences ouvertes` de la référence (nature `copie` ou `règle`).
La campagne continue.

| ID | Fiche | Référence | Formulation de la fiche | Formulation de la référence | Pourquoi le code ne tranche pas | Écart dans la référence | Statut |
|---|---|---|---|---|---|---|---|
| N1 |  |  |  |  |  | I… | consigné |

Statuts : `consigné`, `répondu`, `appliqué`, `dropped`.

## Références corrigées d'après le code

Une référence qui contredisait le code, corrigée ; aucune autre reprise sur
elle avant le nouveau rapport de vérification scellé, d'un autre modèle que
celui qui corrige.

| Date | Référence | Élément corrigé | Avant | Après | Code (`fichier:ligne`) | Nouveau rapport |
|---|---|---|---|---|---|---|
| YYYY-MM-DD |  |  |  |  |  | `<id>/review/…` |

## Questions de consultation

Une question par écart consigné (copie remplacée ou cas ouvert), rédigée pour
un décideur non technique : ce qui change pour l'utilisateur ou le client
selon la réponse, sans vocabulaire de code. Elle est posée à qui consulte la
fiche ou la référence, jamais avant la reprise ; la réponse se note ici
quand elle vient.

| ID | Écart | Question | Réponse | Par | Date |
|---|---|---|---|---|---|
| Q1 | D… ou N… |  |  |  |  |

## Temps humain consigné

| Date | Item | Personne | Durée | Ce qui a été décidé ou vérifié |
|---|---|---|---|---|
| YYYY-MM-DD |  |  |  |  |

## Copies fidèles reprises

Une ligne par reprise : texte exact avant, renvoi écrit après (« Applique la
règle <titre>, voir le lien. ») ; le lien `knowledge_applies` vers la
référence est posé dans la même fiche. Hors campagne, le contrôle peut rester
vide.

| Date | Fiche | Plage | Référence | Texte avant | Renvoi après | Contrôle |
|---|---|---|---|---|---|---|
| YYYY-MM-DD |  |  |  | bloc F1 |  | code 0 |

Texte avant F1
~~~~
~~~~
