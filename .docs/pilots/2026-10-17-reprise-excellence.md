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

## Après la fusion dans `main` (autorisée par le mainteneur, sans PR)

Les sept lots ci-dessus sont fusionnés dans `main` (`864f416`). Lots ajoutés ensuite
directement sur `main`, chacun avec sa revue croisée Codex :

| Lot | Objet | Commit | Revue |
|---|---|---|---|
| Résidus | Aide complète de `review-level.sh`, test de l'absence du champ d'intégrité avant tentative, message des écritures automatiques sans `jq` | `4d2a9e8` | go |
| Déduplication | Fondée sur le contenu : fiche modifiée ou raccourcie réinjectée, fiche seulement touchée non ; décision sous verrou par fiche ; latence inchangée (331/460 ms contre 340/475 ms) | `bf89d16` | go avec réserves, quatre passes |
| Banc | Tests du banc stabilisés sous charge : synchronisation par marqueur, 44 assertions rendues explicites | `d6a036d` | go avec réserves |
| Dérive | Points de contrôle temporaires de l'index ignorés par la dérive et préservés par `--apply` | `67202cd` | go |
| Banc (preuves) | Les tests d'enfant tardif exigent la preuve de son démarrage (marqueur publié atomiquement) et vérifient sa disparition ; un échec inattendu du test des preuves affiche sa commande, sans message sur les échecs attendus | `435bda8`, `f2de801` | go avec réserves, trois passes ; réserve de formulation corrigée en relecture |
| Cycles | Message explicite si `jq` échoue pendant la détection des cycles ; diagnostic du test diamant. **Pas une correction** : l'échec intermittent reste inexpliqué, la fiche `quality/cycle-detection` reste ouverte avec sa prochaine étape | `c03e13e` | go avec réserves, cinq passes |
| Déduplication (concurrence) | Test concurrent à budgets différents renforcé ; cas déterministe « verrou tenu » qui échoue à chaque fois si le verrou n'est plus respecté ; fiche alignée sur la mémoire validée par le contenu | `ade703f` | go avec réserves, trois passes (aucun constat restant) |

Lots du 18 octobre, après les réponses du mainteneur au questionnaire (cap : la maîtrise
prime sur le coût, aucune protection retirée pour économiser des tokens) :

| Lot | Objet | Branche | État |
|---|---|---|---|
| A1 | Ligne « Sources : » dans les réponses fondées sur le projet (fiches, code, commandes), en fin de réponse ou juste avant une fin imposée ; forme courte dans le rappel par tour (+182 octets) | `claude/a1-sources-reponses` | en revue ; preuve en usage réel Claude et Codex consignée dans le journal de `workflow/agent-behavior` |
| A2 | Entrées automatiques de journal : **conservées**, elles satisfont le contrôle de fraîcheur pour des propriétaires secondaires (7 commits sur 150) ; constat consigné dans `workflow/auto-worklog` | `claude/a2-constat-auto-worklog` | relu en session |

Instabilité encore connue : `test-cycle-detection-diamond` a échoué une fois sous la
suite parallèle (un cycle non rejeté), sans reproduction depuis. L'hypothèse d'un cache
d'index périmé est écartée (`--no-write` reconstruit l'index) ; prochaine étape consignée
dans la fiche : conserver l'index exact de l'exécution fautive. Le test du banc n'attend
plus de délai fixe : il exige la preuve du démarrage de l'enfant puis de sa disparition.

## Mesures qui orientent

- Pilote d'octobre : ni découverte ni mémoire mesurées ; échecs causés par les
  contrôles de fin de travail hors livraison.
- Usage réel par tâche (observation locale, une machine) : au moins 46 % du
  temps de contrôle hors livraison prouvée, dont 42 % en modification et 4 % en
  lecture ; relances inutiles 9 %. Le lot A0 touche donc peu de temps réel ; le
  poste principal relève de la phase B, soumise à protection effective.

## Décisions qui reviennent au mainteneur

1. ~~Fusionner les PR~~ : fait le 2026-10-17 par fusion directe dans `main`.
2. Phase B (alléger la validation des modifications) : seulement avec une
   vérification de revue exécutée sur toute PR, bloquante et exigée avant fusion.
3. Budget du benchmark de valeur propre (environ 2,5 à 8,1 millions de tokens
   pour 192 cellules en phase 1), et choix d'un dépôt externe.
4. Questionnaire aux développeurs : brouillon prêt à valider dans
   [2026-10-17-questionnaire-developpeurs.md](2026-10-17-questionnaire-developpeurs.md)
   (cinq questions, usage prévu de chaque réponse) ; l'envoi revient au mainteneur.
5. Branches locales `claude/mesure-par-tache-wip` (mesure par tâche) et
   `claude/benchmark-valeur-propre` (cadrage) : reprendre, intégrer ou abandonner.
