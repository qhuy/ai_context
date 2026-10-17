# Reprise des travaux et excellence d'AI Context — registre du 17 octobre 2026

**Cap fixé par le mainteneur : AI Context doit d'abord exceller dans son domaine,
la mémoire de projet ; Hermes est mis de côté.** Ce registre suit la reprise par
Claude du travail autonome de Codex (177 fichiers, non commités) et les objectifs
validés le 17 octobre. Il n'est pas une fiche : chaque changement est porté par
la fiche existante qui possède sa surface.

## Règles de la reprise

- Ne jamais affaiblir la mémoire ; aucune régression pour l'usage quotidien ;
  protections inchangées ou renforcées.
- Grille de tri de chaque changement : déclencheur factuel, coût mesuré, utilité
  démontrée, visible du développeur.
- Une branche et une revue croisée par lot ; jamais de fusion vers `main` sans
  le mainteneur ; aucune CI rendue bloquante ; pas de phase B.
- Sauvegarde intégrale du travail Codex : branche locale
  `sauvegarde/codex-fiabilite-2026-10-17` (`fe21e39`), jamais poussée.

## Lots

Toutes les branches sont poussées sauf mention contraire ; aucune n'est fusionnée.
Empilement : `main` ← A0 ← Q0 ← C0 et ← W0 (C0 et W0 sont deux branches sœurs sur
Q0) ; O4 et ce lot de documentation partent de A0 ; O2 part de `main`. Fusionner
dans l'ordre O2, A0, Q0, puis C0, W0, O4 et documentation ; les fiches et le
CHANGELOG reçoivent des lignes ajoutées en fin de section, d'où des conflits
d'ajout simples à résoudre.

| Lot | Objet | Décision | Branche | Revue croisée Codex |
|---|---|---|---|---|
| O2 | Rapport de benchmark recadré, usage réel par session joint | Livré | `codex/benchmark-pilote-local` | go |
| A0 | Trois états de fin de tâche, avertissements de revue | Gardé, **retravaillé** : « Lecture terminée » = aucune modification durable du dépôt (Codex : comparaison du contenu, plus coûteuse) ; consignes raccourcies ; CI de surveillance du workflow | `claude/a0-etats-fin-tache` | go, trois passes |
| Q0 | Cache de non-régression fiable, tests sûrs si `mktemp` échoue, niveau de revue étendu | Gardé | `claude/q0-preuves-fiables` | go avec réserves (aide de `review-level.sh` tronquée) |
| C0 | TFVC Windows (casse, séparateur final, lecteur, UNC), `--` de la recherche, intégrité de revue | Gardé et **recentré** | `claude/c0-coeur-fiable` | go avec réserves, sept passes (absence du champ d'intégrité avant tentative non testée) |
| W0 + W1 | Publication confinée, connaissances retirées exclues ; ancienne décision de reprise alignée | Gardés | `claude/w0-publication-confinee` | go |
| O4 | Écritures automatiques visibles en fin de tour | Nouveau ; empreintes avant/après | `claude/o4-ecritures-visibles` | go avec réserves, quatre passes (pas de message sans `jq`) |
| Documentation | Guides propagés, ce registre | Nouveau | `claude/docs-trois-etats` | voir le journal de la fiche `quality/review-evidence-gate` |
| docs-search | Recherche documentaire réécrite par lots | **Écarté** : mêmes résultats, deux fois plus lente sur ce dépôt (0,90 s → 1,85 s, moyenne de trois essais) | — (sauvegarde) | — |
| Déduplication par contenu | Marqueur de fiches injectées fondé sur le contenu | **Reporté** : cinq passes sans convergence (fiche raccourcie, appels simultanés) ; le comportement fondé sur la date reste en place | — (sauvegarde) | à reprendre dans un lot dédié |
| Compteur de contexte | Libellé `cl100k_base=` | **Retiré** : cosmétique, sans fiche qui le décrive | — (sauvegarde) | — |
| Q1 | Isolation des tests, index générés | Absorbé par Q0 ; index régénérables | — | — |
| O5 | Mesure par tâche de l'usage réel | Conclusion robuste, outil non livrable | `claude/mesure-par-tache-wip` (**locale**) | bloquée après six passes (commandes composées) |
| O6 | Cadrage du benchmark de valeur propre | Conditions emboîtées M0, M1, P1, C2, N ; plan statistique pré-enregistré | `claude/benchmark-valeur-propre` (**locale**) | bloquée après six passes (plan de confirmation), corrections appliquées ensuite |

## Mesures qui orientent

- Pilote d'octobre : ni découverte ni mémoire mesurées ; échecs causés par les
  contrôles de fin de travail hors livraison.
- Usage réel par tâche (observation locale, une machine) : au moins 46 % du
  temps de contrôle hors livraison prouvée, dont 42 % en modification et 4 % en
  lecture ; relances inutiles 9 %. Le lot A0 touche donc peu de temps réel ; le
  poste principal relève de la phase B, soumise à protection effective.

## Décisions qui reviennent au mainteneur

1. Fusionner les PR, dans l'ordre : O2, A0, puis les lots empilés.
2. Phase B (alléger la validation des modifications) : seulement avec une
   vérification de revue exécutée sur toute PR, bloquante et exigée avant fusion.
3. Budget du benchmark de valeur propre (environ 2,5 à 8,1 millions de tokens
   pour 192 cellules en phase 1), et choix d'un dépôt externe.
4. Questionnaire aux développeurs (cinq questions), pour sélectionner les vraies
   tâches et mesurer la maîtrise.
