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
existantes ». Un agent remplit ce registre ; il ne tranche jamais une
divergence.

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
`aic.sh knowledge copies <référence>`. Classement de l'agent : `fidèle`,
`divergente` ou `faux positif`. Contrôle : code de
`copies <référence> --check <fiche>:<début>-<fin>` (0 fidèle, 2 divergente).
Une copie n'est reprise que classée `fidèle` et contrôlée 0.

| ID | Fiche | Plage | Référence | Classement | Contrôle | Suite |
|---|---|---|---|---|---|---|
| C1 |  | l.… |  |  |  | reprise, divergence R…, ou faux positif |

## Divergences

Chaque divergence est aussi inscrite dans la section `## Incohérences
ouvertes` de la référence (nature `copie`), pour que toute recherche sur la
règle la montre (`.ai/workflows/business-knowledge.md`, « Référence non relue
et incohérences ouvertes »).

| ID | Fiche | Référence | Formulation de la fiche | Formulation de la référence | Différence constatée dans le code | Statut |
|---|---|---|---|---|---|---|
| R1 |  |  |  |  |  | inbox |

Statuts : `inbox`, `question posée`, `décidé`, `appliqué`, `dropped`.

## Questions métier

Une question par divergence, rédigée pour un décideur non technique : ce qui
change pour l'utilisateur ou le client selon la réponse, sans vocabulaire de
code.

| ID | Question | Options et conséquences | Décideur | Décision | Date |
|---|---|---|---|---|---|
| R1 |  |  |  |  |  |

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
| YYYY-MM-DD |  |  |  |  |  | code 0 |
