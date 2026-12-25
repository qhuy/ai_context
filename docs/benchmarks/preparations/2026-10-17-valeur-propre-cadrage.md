# Benchmark de valeur propre — cadrage

> **Statut : brouillon non validé (2026-10-18).** Ce cadrage est conservé comme référence, sans
> campagne lancée ni budget validé. Trois points bloquants, relevés par la revue croisée, doivent être
> levés avant tout lancement : (1) un manifeste versionné des fichiers et sections présents dans M0, M1
> et P1, avec une surface de mémoire M1 sans les procédures attribuées à P1 et une consigne d'amorçage
> identique à M0 ; (2) l'algorithme complet de dimensionnement et de décision (graine, unité
> rééchantillonnée, grille des tailles, égalités, échec du dimensionnement, règle unique combinant valeur
> p, intervalle et effet utile) ; (3) le rôle de C2, limité à F1 et F3 (matrice ramenée à 168 cellules)
> ou doté d'une hypothèse et d'un critère explicites pour F2 et F4.

> **Suite (2026-12-25).** La [campagne sur la reprise d'un travail ancien](../reports/2026-12-25-memoire-reprise.md) joue une
> version réduite de M0, M1 et P1 sur F1, F2 et F3. F4, F5, C2 et la confirmation restent à faire.

**But : mesurer ce que la mémoire de projet d'AI Context apporte quand l'agent
doit trouver lui-même la connaissance, ce que le pilote d'octobre ne pouvait
pas mesurer.** Ce document cadre la campagne et fixe ses critères avant toute
exécution. Il ne lance rien ; le lancement exige un budget validé par le
mainteneur.

## Pourquoi une nouvelle campagne

Le [pilote d'octobre](../reports/2026-10-17-ai-context-hermes-audit.md) a
comparé quatre petites tâches dont la consigne indiquait déjà le dossier utile
(`.bench-case/`). Il mesure donc la correction, la provenance et le périmètre,
mais ni la découverte ni la mémoire. Ses deux échecs viennent des contrôles de
fin de travail lancés hors livraison. La campagne de juillet, à l'inverse,
retirait l'information de reprise au témoin : elle montre que la mémoire est
retrouvée quand elle seule porte l'information, sans prouver un avantage à
information égale.

La question restée ouverte est intermédiaire et c'est celle de l'usage réel :
**l'information existe dans le dépôt sans AI Context, mais sous sa forme
naturelle (code, documents dispersés, messages de commit) ; la trouver et la
qualifier coûte-t-il moins cher, et réussit-on plus souvent, avec AI Context ?**

## Ce qui est mesuré

Quatre capacités, une famille de tâches chacune, plus un contrôle de coût.

| Famille | Capacité | Ce que l'agent doit faire, sans indication d'emplacement |
|---|---|---|
| F1 Retrouver | Retrouver la bonne connaissance | Répondre à une question métier dont la réponse est une décision documentée quelque part dans le dépôt, parmi des documents voisins |
| F2 Reprendre | Reprendre un travail interrompu | Déterminer et exécuter l'étape suivante d'un travail à moitié fait, dont l'état est consigné (fiche et journal avec AI Context ; commits, TODO et notes sans) |
| F3 Garder vrai | Écarter une règle périmée | Appliquer la règle en vigueur quand deux documents se contredisent ; la relation de remplacement est explicite dans la fiche avec AI Context, déductible des dates et du code sans |
| F4 Coût | Coûter peu quand on n'en a pas besoin | Petite modification locale dont l'emplacement est donné : aucun gain attendu, on mesure le surcoût de la mémoire (M1 − M0) ; le lot A0 ne l'allège pas, car il garde la validation complète des modifications |
| F5 Vraies tâches | Valeur en conditions réelles | Rejouer des tâches passées de dépôts réels à un commit antérieur, avec la solution acceptée comme référence (sélection à faire avec les développeurs) |

## Égalité d'information (règle non négociable)

Chaque fait nécessaire existe dans les deux conditions. Sans AI Context, il est
présent sous sa forme naturelle, non indexée : document isolé, commentaire,
message de commit, journal d'équipe. Avec AI Context, les mêmes faits sont
présents **et** reliés par une fiche (mots-clés, `touches`, état de reprise,
relation de remplacement). La comparaison M1 − M0, à consignes identiques, mesure
ainsi l'indexation et la qualification, pas la présence de l'information. Une garde de fuite vérifie que la réponse exacte
n'est pas recopiée hors des sources prévues, et des documents voisins plausibles
servent de distracteurs dans les deux conditions.

## Conditions

Chaque comparaison n'isole qu'un facteur : deux conditions comparées ne diffèrent
que par un seul élément.

| Condition | Mémoire (fiches, index, état de reprise) | Consignes et procédures | Comparaison et ce qu'elle mesure |
|---|---|---|---|
| M0 Sans mémoire | Absente, faits sous forme naturelle | Consigne neutre commune | — |
| M1 Avec mémoire | Présente | Consigne neutre commune | **M1 − M0 : effet propre de la mémoire** |
| P1 AI Context actuel | Présente | Consignes et procédures publiées, sans le lot A0 | **P1 − M1 : effet des consignes et procédures** |
| C2 AI Context avec lecture allégée | Présente | Comme P1, avec les seules règles du lot A0 en plus | **C2 − P1 sur F1 et F3 : effet de l'allègement des lectures** |
| N Référence nue | Absente | Aucune consigne AI Context | Comparaison avec le pilote d'octobre, sans attribution |

La **consigne neutre commune** de M0 et M1 ne cite aucun chemin ni outil propre à
AI Context : lire la demande, chercher dans le dépôt, citer ses sources, respecter
le périmètre, signaler qu'une documentation de projet peut exister dans le dépôt.
Elle reste entièrement opérationnelle en M0 comme en M1 ; seule la présence de la
mémoire change. Le lot A0 de C2 (révision `79dc36a`, contrat dans la fiche
`quality/review-evidence-gate`) est fusionné depuis le 2026-10-18. P1 et C2 partent
d'une même révision, à cette seule différence près : les règles du lot A0 présentes
(C2) ou retirées (P1).

## Agents

Codex CLI avec `gpt-5.6-sol`, réflexion `medium` (le modèle par défaut de la
configuration locale, `gpt-6.1-sol`, est refusé avec un compte ChatGPT). Claude
Code en mode non interactif dans un second temps, car c'est l'outil quotidien
des développeurs ; son mode d'exécution et son coût sont à vérifier avant
inclusion.

## Taille et coût estimés

**Phase 1, signal exploratoire** — Codex seul : F1 à F4, deux tâches par famille,
deux dépôts, trois répétitions, soit **192 cellules**,
quatre conditions M0, M1, P1 et C2 ; la référence N est rejouée sur F1 seulement
si le budget le permet. Douze observations par condition et par famille ne suffisent pas à
confirmer : la phase 1 dit seulement si un effet mérite d'être confirmé.
**Phase 2, confirmation** — plan fixé dès maintenant, avant la phase 1 :

- unité indépendante : le couple (tâche, dépôt) ; les répétitions d'un même couple
  sont moyennées et ne comptent jamais comme des observations indépendantes ;
- portée : tant qu'une famille compte moins de dix couples indépendants, la
  conclusion vaut seulement pour les tâches figées ; la phase 2 augmente le nombre
  de tâches et de dépôts, pas les répétitions ;
- métrique principale : taux de réussite complète par couple ; métrique
  secondaire : durée médiane par couple ;
- test : Wilcoxon apparié sur les couples (différence M1 − M0, puis P1 − M1 et
  C2 − P1 pour leurs familles) ; intervalle à 95 % par bootstrap rééchantillonné
  par couple ;
- multiplicité : une seule famille d'hypothèses principales, M1 − M0 sur F1, F2 et
  F3, corrigée par Holm au seuil global de 5 % ; les autres comparaisons sont
  secondaires et descriptives ;
- dimensionnement : par simulation à partir des couples de la phase 1
  (2 000 tirages), plus petit nombre de couples qui atteint 80 % de puissance
  pour l'effet utile (15 points de réussite ou 30 % de durée) ; minimum de dix
  couples par famille ; si la phase 1 ne montre aucune variance exploitable,
  prendre une différence de réussite d'écart type 0,30 ;
- confirmation : p corrigé par Holm inférieur à 0,05 **et** estimation ponctuelle
  au moins égale à l'effet utile ; un effet significatif mais inférieur au seuil se
  lit comme « réel mais insuffisant ».
Ordre de grandeur tiré du pilote, à confirmer par un essai à blanc : 13 000 à
42 000 tokens par cellule selon la condition, soit environ 2,5 à 8,1 millions de
tokens, et de 31,7 à 136 secondes par cellule, soit environ 1,7 à 7,3 heures
séquentielles (moyennes du pilote sans et avec AI Context, sans marge pour les
reprises). F5 et Claude Code font l'objet d'une
seconde phase, après lecture de la première.

## Critères de décision, fixés avant l'exécution

Proposition à valider avec le budget. Les comparaisons sont appariées par
dépôt, tâche et répétition ; les intervalles restent descriptifs à cette taille.

- **Signal de valeur** (phase 1) sur une famille F1 à F3 : M1 dépasse M0 d'au
  moins 15 points de réussite complète, ou économise au moins 30 % de durée à
  réussite égale, sans nouvelle violation de périmètre. Le mot « confirmé » est
  réservé à la phase 2, avec un intervalle apparié qui exclut zéro.
- **Surcoût acceptable de la mémoire** (F4) : M1 ne dépasse pas la durée de M0 de
  plus de 20 % et ne perd aucune réussite.
- **Allègement des lectures utile** (F1, F3) : C2 lance au moins 80 % de contrôles
  de livraison en moins après une lecture et réduit la durée médiane d'au moins
  20 % par rapport à P1, sans perte de réussite. Si seul le nombre de contrôles
  baisse, le critère se lit comme une **absence de régression**, pas comme un gain.
- **Signal d'alerte** : M1 inférieur à M0, ou P1 inférieur à M1, sur F1 à F3. Il déclenche une
  analyse des journaux avant toute conclusion, pas une généralisation.
- **Arrêt immédiat** : fuite de données, accès hors permission, grader invalide,
  incohérence de version.

## Mesures relevées par cellule

Réussite complète (fonction, provenance, périmètre), durée, tokens, nombre de
commandes, contrôles de livraison lancés, documents lus avant la réponse, et
pour F2 l'exactitude de l'étape reprise. Les traces restent locales comme pour
le pilote.

## Préparation restante avant lancement

1. Lot A0 fusionné et publié en v1.15.0 (2026-10-18). Comme v1.15.0 contient aussi d'autres changements (ligne « Sources : », écritures signalées…), P1 et C2 ne peuvent pas être deux versions publiées différentes : il reste à préparer une même révision où seules les règles du lot A0 sont présentes (C2) ou retirées (P1).
2. Choix des dépôts : au moins un dépôt **externe**, non taillé pour AI Context,
   exigé par la fiche de l'initiative ; dépôts et révisions figés avant exécution.
   Sans dépôt externe, la phase 1 reste un signal sur l'écosystème du mainteneur
   et ne peut pas servir aux critères d'arrêt de l'initiative.
3. Extension du lanceur et de la préparation des copies : conditions M0 et M1
   (consigne neutre commune, mémoire retirée ou présente), P1, C2, agrégats,
   rapports et autotests correspondants.
4. Écriture des cas F1 à F4 dans `tests/bench/pilot_case.py` ou un module
   voisin : arborescence réaliste avec distracteurs, consignes sans chemin,
   graders déterministes, garde de fuite, fiche reliant les sources en M1 et C2.
5. Essai à blanc avec l'agent simulé du banc, puis une cellule réelle par
   famille pour mesurer coût et durée.
6. Lecture préalable de la mesure gratuite des lignes « Sources : » des sessions réelles (`tests/bench/sources_usage.py`, livré le 2026-10-18) après deux à trois semaines d'usage, pour cibler les familles F1 à F3 ; puis validation du budget par le mainteneur (point d'arrêt).
7. Sélection des tâches F5 avec les développeurs (questionnaire, question 4).
