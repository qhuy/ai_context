---
frame_id: "2026-12-19-recherche-references-depots-declares"
status: "draft"
scope_probable: "core (recherche), puis workflow (procédure) par passage de relais"
route: "feature"
level: "high"
evidence: "Lectures du 2026-12-19 sur main (b29a24ab) : .ai/scripts/features-search.sh, .ai/scripts/knowledge.sh:345-470, .ai/workflows/business-knowledge.md § Plusieurs dépôts, fiches core/rule-reference-search et workflow/knowledge-reference-repo-routing. Relevé sur les sessions Claude Code d'un poste (2 au 18 décembre 2026), recherches rejouées dans deux dépôts, temps mesurés."
next_hint: "Lots 1 (core/rule-reference-search) et 2 (workflow/knowledge-business-rule-links) faits le 2026-12-19. Lot 3 (--rules) fait le même jour ; les trois lots sortent dans la v1.33.0. Suite : déclarer les voisins dans les projets mis à jour, puis refaire la mesure."
created_at: "2026-12-19"
updated_at: "2026-12-19"
---

# Frame 2026-12-19 — Montrer les références des dépôts déclarés dans la recherche ordinaire

## Intention

Une règle métier est souvent écrite dans un autre dépôt que celui où l'on travaille. L'agent doit la voir avant de créer une fiche, sans avoir à penser à une commande spéciale.

Demande du mainteneur : la solution vit dans ai_context et sert à tous les projets équipés ; rien n'y est propre à un projet.

Anti-objectif : ajouter une consigne de plus. Si l'agent doit retenir une nouvelle commande, la livraison est un échec même si la commande fonctionne.

## Constats

### Mesure

42 fiches de fonction créées sur la période, dont 24 touchent clairement une règle métier (classement manuel, au titre).

| Avant de créer la fiche, l'agent… | Fiches |
|---|---:|
| a cherché ou lu une référence volontairement | 9 |
| en a seulement vu passer une | 8 |
| n'en a vu aucune | 7 |

- La commande prescrite (`features-search.sh --rules` ou `aic.sh knowledge search`) a servi 2 fois sur 24. La recherche ordinaire (`features-search.sh` sans option) a précédé la fiche 17 fois sur 24, et dans 6 oublis sur 7.
- Les 7 oublis viennent d'un dépôt de cadrage, qui ne porte pas les références. Les dépôts qui les portent n'en ont aucun.
- Recherches de ces sessions rejouées dans deux dépôts qui portent les références, en mode ordinaire et en ne gardant que les références : la bonne sort **première pour 5 oublis sur 7**. Pour un sixième, la référence la plus proche n'existait pas encore. Pour le septième, aucune recherche n'avait été lancée avant la fiche : cette solution ne l'aurait pas aidé.

### Existant

- `.ai/scripts/features-search.sh` ne lit que l'index du dépôt courant.
- `.ai/neighbors.local` (ou `AI_CONTEXT_NEIGHBOR_REPOS`) donne le chemin des dépôts voisins. `knowledge.sh` sait déjà les lire sans y écrire ni exécuter leurs scripts (`neighbor_map_json`, `neighbor_feature_index`) ; seuls `check-links`, `impacts` et la recherche de copies s'en servent.
- `knowledge.reference_repos` (`.ai/project/config.yml`, versionné) nomme les dépôts qui portent les références, sans chemin.
- La procédure demande de chercher dans l'autre dépôt « avec l'outil documentaire dont dispose le projet » (`.ai/workflows/business-knowledge.md`, § Plusieurs dépôts) : une consigne sans commande.
- Aucune décision antérieure trouvée contre une recherche entre dépôts.

### Deux défauts voisins, propres à `--rules`, corrigés au lot 3

- **Lenteur.** 15,4 secondes pour 112 références, contre 1,2 seconde en mode ordinaire (même dépôt, version actuelle, copie jetable). 14,8 secondes passent dans l'étape `jq` de comparaison. Découper ces textes en mots par `jq` prend 4,9 secondes à lui seul ; le reste n'est pas détaillé.
- **Classement.** Les références non applicables passent après toutes les autres, quel que soit leur score. Pour « second facteur », la référence de ce nom, en brouillon, arrive 34e sur 36 ; cinq résultats sont affichés par défaut. La fiche `core/rule-reference-search` voulait pourtant que « les non applicables restent affichés ».

## Façons de faire

| Façon | Coût | Décision |
|---|---|---|
| Écrire dans la procédure de chercher aussi ailleurs | Aucun code, une consigne de plus | Écartée : une commande écrite dans la procédure a servi 2 fois sur 24 |
| Ajouter les références des dépôts déclarés à la recherche ordinaire | Un script à étendre, un index de voisin à mémoriser | **Retenue par le mainteneur le 2026-12-19** |
| Refuser une fiche créée sans recherche | Contrôle rigide | Reportée : inutile tant que la recherche ne trouve pas, et la 1.32.0 oblige déjà une fiche à déclarer ses règles |

## Comportement visé

- `features-search.sh <mots>` rend ses résultats habituels, puis un bloc court « Références des dépôts déclarés » : trois au plus, fiches `reference` et `contract` seulement, avec le nom du dépôt, le statut, l'applicabilité et le lien `feature://<dépôt>/<scope>/<id>` prêt à recopier.
- Classement du bloc : celui du mode ordinaire. Un brouillon bien trouvé reste en tête, étiqueté non applicable.
- **Sans dépôt déclaré : sortie et temps inchangés.**
- Dépôt déclaré mais illisible sur le poste : une ligne « recherche incomplète », avec le nom du dépôt. Jamais un silence qui ferait croire que rien n'existe.
- Lecture seule : rien n'est écrit dans le voisin et aucun de ses scripts n'est exécuté.

### Cas limites

- Aucun résultat local, mais une référence voisine : elle s'affiche et le code de sortie est 0.
- Un nom de `knowledge.reference_repos` sans chemin sur le poste : signalé comme illisible.
- Copie de travail Git neuve : `.ai/neighbors.local` n'y est pas. Repli proposé : lire celui de la copie principale.
- Voisin sans Git (TFVC), avec un autre dossier de documentation ou une version plus ancienne d'ai_context : lu par le constructeur d'index du dépôt courant, comme aujourd'hui.
- Le dépôt courant déclaré comme son propre voisin, ou deux noms pour un même chemin : pas de doublon.

## Incertitudes classées

| Sujet | Catégorie | Traitement |
|---|---|---|
| Temps ajouté : environ 6 secondes pour indexer deux voisins (1 209 fiches) à froid | Validé au lot 1 | Index mémorisé dans le dépôt courant, ignoré par Git, accepté par `feature_index_is_fresh`. Mesure : 6,6 secondes la première fois, puis 1,9 seconde au lieu de 0,7 |
| Forme JSON : le tableau actuel ne doit pas changer pour ses consommateurs | Validé au lot 1 | Mêmes objets ; `repo`, `uri` et `applicable` sur les seuls résultats voisins |
| Repli sur la copie principale : la procédure dit aujourd'hui de recopier le fichier | Validé au lot 1 | Repli codé pour la recherche seulement ; `check-links` et `impacts` demandent toujours le fichier, le guide le dit |
| Échantillon petit, un seul poste, Codex non mesuré, classement fait par une seule personne | Risque accepté | Refaire la même mesure après diffusion |
| Voir une référence ne garantit pas que l'agent l'applique | Risque accepté | Mesurer aussi la référence citée dans la fiche |

## Hors périmètre

- Déclarer les voisins dans chaque projet : réglage de projet, hors d'ai_context.
- Toute écriture dans un dépôt voisin, et toute recherche dans ses fiches ordinaires.
- Un nouveau contrôle bloquant.
- Le rappel lu dans un autre dossier que celui de la session, constaté le même jour : sujet distinct.

## Plan

1. **Lot 1, `core` : recherche ordinaire élargie.** Partager les fonctions de lecture d'un voisin entre `knowledge.sh` et `features-search.sh`, sans les dupliquer ; mémoriser l'index des voisins ; ajouter le bloc et ses signalements ; tests.
2. **Lot 2, `workflow`, après passage de relais.** Dans la procédure, remplacer la consigne vague par le comportement du script et supprimer ce qui devient inutile. Le texte doit raccourcir.
3. **Lot 3, `core`, séparable : `--rules`.** Accélérer, et classer d'abord par nombre de mots trouvés, puis par applicabilité.
4. **Après diffusion.** Déclarer les voisins dans les projets concernés, puis refaire la mesure. Décider alors s'il faut un contrôle.

Le lot 1 suffit à traiter les cinq oublis rejoués. Le lot 3 ne le conditionne pas.

## Fiche

Reprendre `core/rule-reference-search` (close) plutôt que d'en créer une : même script, même besoin, « retrouver la référence en vigueur ». Sa ligne hors périmètre « le comportement de `features-search.sh` sans l'option, inchangé » est à lever explicitement à la réouverture.

- Touches à prévoir : `.ai/scripts/features-search.sh`, `.ai/scripts/knowledge.sh`, la bibliothèque qui recevra les fonctions partagées, `.ai/.gitignore`, leurs copies dans `template/`, les tests. `knowledge.sh` appartient à `workflow/knowledge-publish-search-link` : trace à y poser.
- Règles métier : aucune appliquée ni modifiée.

## Critères d'acceptation

- Sans voisin déclaré, la sortie texte, le JSON et le code de sortie sont identiques à aujourd'hui sur les tests existants.
- Avec un voisin de test, une référence trouvée seulement chez lui s'affiche avec son dépôt et son lien ; une fiche ordinaire du voisin ne s'affiche pas.
- Un brouillon qui correspond le mieux sort en tête du bloc, étiqueté non applicable.
- Un voisin illisible produit la ligne « recherche incomplète ».
- Aucun fichier du voisin n'est créé ni modifié.
- À chaud, avec deux voisins de la taille mesurée, le temps ajouté est chiffré et accepté par le mainteneur avant livraison.
- Claude et Codex passent par le même script : aucun réglage propre à un agent.

## Vérifications prévues

Tests de recherche existants (`test-features-search*.sh`, `test-features-search-rule-references.sh`, `test-knowledge-business-links.sh`, `test-knowledge-reference-repos.sh`), un test neuf avec voisin, contrôles des copies du gabarit, relecture croisée, suite complète avant livraison.
