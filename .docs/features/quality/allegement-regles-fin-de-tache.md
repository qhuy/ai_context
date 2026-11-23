---
id: allegement-regles-fin-de-tache
scope: quality
title: Alléger les règles de fin de tâche — moins de relances et de lectures, mêmes protections
status: draft
type: feature
description: "Réduire le coût des règles à la clôture d'une tâche (relances inutiles de la non-régression, états de fin de tâche répétés, contrat de restitution relu, gate proportionnée) en quatre lots ordonnés, sans retirer de protection sans accord explicite du mainteneur."
depends_on:
  - quality/review-evidence-gate
  - workflow/agent-behavior
  - product/agent-efficacy-benchmark
touches:
  - .docs/features/quality/allegement-regles-fin-de-tache.md
  - .docs/features/quality/allegement-regles-fin-de-tache.worklog.md
touches_shared:
  - AGENTS.md
  - template/AGENTS.md.jinja
  - .ai/index.md
  - template/.ai/index.md.jinja
  - .ai/reminder.md
  - template/.ai/reminder.md.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .ai/quality/QUALITY_GATE.md
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - .ai/workflows/evidence-discipline.md
  - template/.ai/workflows/evidence-discipline.md.jinja
  - template/.github/copilot-instructions.md.jinja
  - .ai/workflows/feature-done.md
  - template/.ai/workflows/feature-done.md.jinja
  - .ai/scripts/check-baseline-regression.sh
  - template/.ai/scripts/check-baseline-regression.sh.jinja
  - .ai/agent/response-style.md
  - template/.ai/agent/response-style.md.jinja
  - tests/unit/test-task-completion-states.sh
  - tests/unit/test-check-baseline-regression.sh
keywords:
  - l'agent met trop de temps à finir une tâche
  - allègement des règles de fin de tâche
  - relance inutile de la non-régression
  - contrôle impossible ici copie de la base non créée
  - états de fin de tâche répétés dans plusieurs fichiers
  - coût de chargement de la gate et du contrat de restitution
  - gate proportionnée à la modification
  - campagne de retrait des règles
external_refs:
  campagne: "docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md"
  decision_anterieure: ".docs/features/quality/review-evidence-gate.md (historique du 2026-10-17)"
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: spec
  step: "cadrage rédigé, relu par Codex ; aucun lot implémenté"
  blockers: []
  resume_hint: "Fiche de cadrage seule : aucun fichier de règle ni de code n'a été modifié. Ordre des lots : 1, 2, 3, puis 4. Le lot 4 revient sur la décision du 2026-10-17 et exige l'accord explicite de Huy (voir Risques). Avant d'implémenter un lot, relire les surfaces partagées : toutes sont portées par d'autres fiches, chaque changement va aussi dans template/ (fichiers .jinja), sinon le contrôle de dérive échoue."
  updated: 2026-11-23
---

# Alléger les règles de fin de tâche — moins de relances et de lectures, mêmes protections

## Résumé

La campagne de diagnostic du 23 novembre 2026 montre que les règles d'ai_context
coûtent surtout à la fin d'une tâche, pas au début. Un essai avec les règles dure
202 s en moyenne, contre 78 s quand les règles sont remplacées par un texte
neutre de même taille, et 52 s sans ai_context. Cette fiche cadre quatre lots,
du plus sûr au plus risqué, pour réduire ce coût sans retirer de protection :
supprimer les relances inutiles (lot 1), dire une seule fois les trois états de
fin de tâche (lot 2), alléger le chargement du contrat de restitution (lot 3),
puis seulement, avec l'accord de Huy, proportionner la validation complète (lot 4).
La fiche ne change aucune règle ni aucun code : elle prépare les décisions.

## Objectif

Rendre la clôture d'une tâche moins longue et moins lourde en jetons, tout en
gardant ce que la gate garantit aujourd'hui : revue liée au delta exact, recherche
de régression, fiches et fraîcheur documentaire. Chaque lot doit pouvoir être
prouvé par une mesure simple, et défait sans toucher aux autres.

## Problème mesuré

Source : `docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md` (campagne de
144 essais, Codex CLI `gpt-5.6-sol`, réflexion `medium`, limite de 300 s par essai).
**Cette campagne est un diagnostic non probant** : un refus du fournisseur a été
mal classé par le banc d'essai (rapport, section « Statut »). Elle n'a détecté
aucun écart de réussite, et ne peut voir que des écarts de 21 à 29 points ou plus.

| Condition | Durée moyenne | Jetons médians |
|---|---:|---:|
| `with` (couche complète) | 202,2 s | 36 437 |
| `placebo-rules` (règles remplacées par un texte de même taille) | 77,8 s | 23 709 |
| `without` (aucune couche ai_context) | 52,2 s | 7 871 |

Le rapport attribue environ 124 s par essai au **contenu** des règles
(`with` moins `placebo-rules`, intervalle approché 106 à 142 s). Le composant
« règles » du banc mêle l'index, les procédures, le contrat de restitution et la
gate (`tests/bench/ablation.py:51-73`) : la mesure ne dit pas lequel coûte quoi.

**Où va le temps : recomptage local, non publié, heuristique.** J'ai relu les
journaux du bundle privé (`docs/benchmarks/runs/local-preparation-20261017-3093kqz7/campaign/2026-11-23-macos-gpt56-medium-retrait-mesh-rules/cells/*/agent.stderr.log`,
ignoré par git : `.gitignore:6`, donc non vérifiable depuis un clone seul). Je compte
une commande par ligne `/bin/zsh -c` et je prends comme première modification la
première création de `BENCH_RESULT.json`. Les chiffres sont à reprendre avec un
script versionné avant toute décision (voir Validation).

- **Avant la première modification, la lecture change peu.** Médiane de 5,5 commandes
  avec les règles (24 essais) contre 5 avec le placebo (23 essais où la modification est
  détectée sur 24). Le brief de cadrage donnait 6 contre 5 : même ordre de grandeur.
- **Après, l'écart est grand.** Dans `ai_context`, médiane de 18 commandes après la
  première modification avec les règles, contre 2 avec le placebo (12 essais chacun).
  Dans `bob-cadrage`, 6,5 contre 3.
- **Deux procédures lues presque à chaque fois.** `.ai/workflows/quality-gate.md` et
  `.ai/agent/response-style.md` sont citées dans les 24 journaux `with` ; lues par une
  commande dans 22 (gate) et 20 (contrat) de ces 24 essais.
- **Relances de la non-régression dans `ai_context`.** Dans 10 des 12 essais
  `ai_context` en condition `with`, le journal contient `BASELINE: inconclusive reason=base-non-creee`
  (0 sur 12 dans `bob-cadrage`). Exemple vérifiable dans le bundle :
  `cells/ai_context-2278172632-0006-decision-retrieval-with-2/agent.stderr.log:1057`,
  où `bash .ai/scripts/check-baseline-regression.sh` « exited 1 in 92799ms » avec,
  en sortie : `BASELINE: inconclusive reason=base-non-creee`, puis « git worktree add
  a échoué pour le commit de base : la base n'a pas pu être rejouée ».
- **Artefact du banc d'essai (hypothèse).** La sortie dit seulement que la création
  de la copie de travail de la base a échoué (`git worktree add`,
  `.ai/scripts/check-baseline-regression.sh:247-250`) ; le script a pourtant trouvé
  une base, sinon il aurait rendu `skipped reason=base-introuvable` (ligne 99-100). La
  cause exacte de l'échec Git n'est pas établie ; une piste est que les copies du banc
  n'ont pas l'historique de ce commit. Le résultat `inconclusive` est classé en échec par
  la gate (`.ai/workflows/quality-gate.md:50`) et l'agent relance. En usage réel, la
  copie de base se crée normalement : le coût vu ici est peut-être en partie propre au banc.
- **Procédure `dev.md` lue dans 4 essais `with` sur 24**, tous dans `ai_context`
  (4 sur 12, environ un tiers), alors que la description du skill vise déjà la
  livraison jusqu'à la PR (`.agents/skills/aic-dev/SKILL.md:3`). Pourquoi : à investiguer
  (voir Hors lots).

**Les gains par essai restent des hypothèses.** Aucun chiffre ci-dessus n'établit
combien chaque lot fera gagner.

## Décisions antérieures à respecter

- **17 octobre 2026 : garder la validation complète après toute modification, même
  sans commit** (`.docs/features/quality/review-evidence-gate.md:283`). Cette validation
  comprend la preuve de relecture et les contrôles documentaires
  (`.ai/workflows/quality-gate.md:37-52`). Le lot 4 est le seul qui la remet en cause.
- **Mai 2026, révisé le 7 août 2026 : sortir le contrat de restitution du chargement
  l'avait éteint.** La révision a rétabli un condensé en session, une ancre par tour
  et le contrat complet à la demande, avec parité Claude/Codex
  (`.docs/features/workflow/agent-behavior.md:103-106,115,148,160`). Tout allègement qui
  retire un texte d'une surface toujours chargée (`AGENTS.md`, rappel de tour) risque le
  même effet : on y garde au moins une ligne d'ancrage, et on vérifie le comportement.

## Périmètre

### Inclus

Quatre lots, dans cet ordre (classement révisé après une relecture Codex qui avait rendu
un « no-go » sur un premier classement) :

- **Lot 1 — Supprimer les relances inutiles, sans changer les règles de fond.**
- **Lot 2 — Dédoublonner les états de fin de tâche.**
- **Lot 3 — Alléger le chargement du contrat de restitution.**
- **Lot 4 — Expérience : gate proportionnée.**

### Hors périmètre

- Idées refusées par Huy, à ne pas reproposer : catalogue par langage, garde-fou
  obligatoire « faits d'abord », apprentissage automatique des instincts, multi-modèle
  par outil externe, profils de hooks, lint bloquant des descriptions.
- Modifier le banc d'essai, les scripts de contrôle ou les gabarits dans cette fiche :
  elle ne cadre que des lots futurs.
- **À investiguer, sans correction décidée : la lecture de `.ai/workflows/dev.md`
  (17 139 octets).** Question : pourquoi un agent à qui on demande une correction
  simple lit-il la procédure du skill `aic-dev` dans un tiers des essais `ai_context` ?
  Pistes à vérifier, aucune n'est établie : renvoi depuis le gate ou l'index, mot
  déclencheur dans la tâche du banc, ou lecture « par prudence » après une mention du
  skill. Sortie attendue : une cause prouvée, ou « non reproduit ».
- Mesure de coût monétaire : les compteurs de jetons du CLI ne décrivent ni la
  préparation ni les relectures (rapport, section « Durée et jetons »).

### Granularité / nommage

Une seule fiche pour les quatre lots, car ils partagent la même mesure (coût de fin de
tâche) et la même contrainte (aucune protection retirée sans accord). Si un lot est
implémenté, il garde sa propre ligne de worklog et peut recevoir une fiche fille si son
périmètre grossit. Le lot 3 appartient au scope `workflow` (`agent-behavior`) : voir
HANDOFF dans les Décisions.

## Invariants

- Aucune protection existante n'est retirée sans l'accord explicite de Huy ; avant lui,
  seuls les lots 1 à 3 sont autorisés.
- Un résultat `inconclusive` de la non-régression reste **non vert** : il ne peut ouvrir ni
  « Modification vérifiée » ni « Prêt à livrer », et il ne se rend jamais en `ok`.
- Après les lots 1 à 3, la gate exige encore tout ce qu'elle exige aujourd'hui.
- Chaque changement de fichier de règle ou de script est reporté dans `template/`
  (fichiers `.jinja`) dans le même commit, sinon le contrôle de dérive entre le gabarit et
  ai_context échoue (`check-dogfood-drift.sh`).
- Un texte retiré d'une surface toujours chargée laisse une ligne d'ancrage.
- Les chiffres de cette fiche sont des mesures de diagnostic ; ils ne deviennent pas des
  promesses de gain.

## Décisions

- **Primaire : scope `quality`.** Les lots 1, 2 et 4 portent sur des surfaces de
  `quality/review-evidence-gate`.
- **HANDOFF vers `workflow/agent-behavior` pour le lot 3** (contrat de restitution et sa
  parité Claude/Codex). Il faut confirmer ce transfert avant d'éditer ces surfaces.
- **Pas de `touches` sur les surfaces partagées.** Tous les fichiers de règles et de
  tests concernés ont déjà un propriétaire (`review-evidence-gate`, `agent-behavior`,
  `dogfood-runtime-sync`…). Ils sont listés en `touches_shared`, pour que chaque édition
  future de la gate n'exige pas le worklog de ce brouillon. À l'implémentation d'un lot,
  la ligne de worklog est écrite ici et dans la fiche propriétaire.
- **Détail des lots.**

### Lot 1 — Supprimer les relances inutiles

Ce sont deux correctifs distincts, qu'il ne faut pas confondre.

1. **Rejouer moins la suite complète.** Utiliser par défaut `--reuse` dans la gate
   (option existante : `.ai/scripts/check-baseline-regression.sh:24-36`). Elle rend le
   résultat mémorisé quand le contenu, la commande de suite, HEAD et la base sont
   identiques. `.ai/workflows/dev.md:83` l'applique déjà dans `aic-dev` ; la gate seule
   (`.ai/workflows/quality-gate.md:47-52`) lance toujours la suite. Limites à écrire dans
   les règles : la clé ne couvre ni l'environnement ni les versions d'outils ; un résultat
   `inconclusive` ou `skipped` n'est jamais mémorisé ; si le dossier des fiches est ignoré par
   git, ou contient un fichier ignoré, aucune clé n'est construite et `--reuse` ne sert à rien
   (`.ai/scripts/check-baseline-regression.sh:30-33`). **À vérifier** : dans `ai_context` même,
   ce dernier cas se produit-il ? Si oui, le gain de ce correctif y est nul.
2. **Ne pas relancer un contrôle qui ne peut pas aboutir ici.** `--reuse` ne règle pas
   le cas du banc, puisque `inconclusive` n'est pas mémorisé. Règle à écrire : quand la
   sortie est `inconclusive reason=base-non-creee`, l'agent le dit **une fois**, avec la
   raison — « contrôle impossible ici : la copie de travail de la base n'a pas pu être
   créée » — et ne relance pas. La cause Git précise reste une hypothèse tant que
   l'erreur n'est pas lue. Ce cas est distinct de `skipped reason=base-introuvable` (aucune
   base de comparaison : passer `--base=<ref>`, `.ai/scripts/check-baseline-regression.sh:99-100`)
   et de « suite non exécutable sur la base et la branche », où l'action demandée
   (« rendre la suite exécutable ») reste valable. Les scénarios existants « base inconnue » et
   « création impossible » de `tests/unit/test-check-baseline-regression.sh` (lignes 61 et 131)
   servent de référence. Le contrôle reste en échec dans les cas `inconclusive`
   (invariant) : ce qui change, c'est la consigne de ne pas boucler.

Gain attendu : hypothèse. Dans le journal cité, une seule exécution du contrôle prend 92,8 s.

### Lot 2 — Dédoublonner les trois états de fin de tâche

Les états (**Lecture terminée**, **Modification vérifiée**, **Prêt à livrer**) sont écrits
dans au moins sept fichiers rendus, plus leurs gabarits :

- `AGENTS.md:11` (et `template/AGENTS.md.jinja`) ;
- `.ai/index.md:22` ;
- `.ai/reminder.md:6` (le brief de cadrage disait la ligne 7, qui est la ligne de recherche
  par intention) ;
- `.ai/workflows/quality-gate.md:3-7` ;
- `.ai/quality/QUALITY_GATE.md:5` ;
- `.ai/workflows/evidence-discipline.md:37` ;
- `template/.github/copilot-instructions.md.jinja:10`, point d'entrée distinct de
  Copilot, qui ne suivra pas forcément un renvoi.

Le test `tests/unit/test-task-completion-states.sh:21-42` exige les trois noms et
« validation complète » dans treize fichiers (surfaces et gabarits).

Proposition : **source unique `.ai/workflows/quality-gate.md`** (la gate est le texte qui
applique les états), renvois ailleurs. Surfaces toujours chargées (`AGENTS.md`, rappel de
tour, copilot-instructions) : on garde les **trois noms et une phrase**, pas la définition
complète. Garder intacte la section « On Demand » de `.ai/index.md`, qui impose la recherche
ciblée. Le test passe d'« occurrences de la définition » à « chaque surface cite les trois
noms et renvoie à la source ».

Précédent de mai : un texte retiré d'une surface toujours chargée s'éteint. Le critère de
réussite est donc **comportemental**, pas seulement un test vert.

### Lot 3 — Alléger le chargement du contrat de restitution

Garder le condensé dans `AGENTS.md` (bloc balisé `AIC-RESTITUTION-CONDENSE`, vérifié par
`check-shims.sh`). Le contrat complet `.ai/agent/response-style.md` reste la source
canonique, accessible à toute clôture significative, avec la parité Claude/Codex
(`.docs/features/workflow/agent-behavior.md:106`). À définir par le lot : ce qui n'impose
plus la lecture complète à chaque clôture (par exemple, clôture sans question à l'utilisateur ni
décision). Vérifier ensuite le comportement réel des réponses, pas seulement la structure.

### Lot 4 — Expérience : gate proportionnée

« Modification vérifiée » sans suite complète de tests, mais avec une **liste explicite des
protections qui restent obligatoires** : preuve de relecture liée au delta exact, contrats de
fiche, gabarits et dérive, fraîcheur documentaire, hygiène du texte. La non-régression
(suite complète) serait alors réservée à « Prêt à livrer ». **Ce lot revient sur la décision du
17 octobre 2026 et exige l'accord explicite de Huy**, ainsi qu'une mesure isolée de cette
seule règle (voir Mesure de contrôle). Rien n'est implémenté tant que cet accord manque.

## Comportement attendu

Après les lots 1 à 3 : une tâche qui modifie un fichier se termine avec la même validation
qu'aujourd'hui, mais sans relance d'un contrôle déjà rendu, sans définition des trois états
recopiée sur sept surfaces, et sans relecture complète du contrat de restitution quand une
clôture n'en a pas besoin. Un contrôle impossible dans l'environnement est signalé une fois,
avec sa raison.

## Contrats

- Sortie du contrôle : `BASELINE: ok|preexisting|skipped|regression|inconclusive`, inchangée.
  Les raisons `base-non-creee`, `rouge-sur-base-et-branche`, `suite-verte`,
  `vert-sur-base-rouge-sur-branche` sont celles du script
  (`.ai/scripts/check-baseline-regression.sh`) ; aucune nouvelle sortie n'est créée par ce lot.
- Cohérence gabarit : chaque fichier de règle modifié a son `.jinja`
  (`check-dogfood-drift.sh`) ; condensé de restitution identique partout
  (`check-shims.sh`).
- Parité Claude/Codex : `check-skills-parity.sh`.

## Validation

Critères de réussite par lot, à mesurer **avant et après** sur le même type de tâche :

| Lot | Ce qu'il doit prouver | Mesure |
|---|---|---|
| 1 | Pas de relance d'un contrôle déjà rendu ; `inconclusive` toujours bloquant | Nombre de lancements de `check-baseline-regression.sh` dans une tâche sans livraison (cible : 1 par delta, sans compter la mémoire) ; test sur la sortie `inconclusive` |
| 2 | Les trois états sont dits une fois, et l'agent nomme toujours le bon état | Octets des surfaces toujours chargées (`measure-context-size.sh`) ; transcripts Claude et Codex sur trois cas : lecture seule, modification sans commit, livraison |
| 3 | Réponses de clôture inchangées en qualité, moins de lectures | Taille chargée à la clôture ; nombre de lectures de `response-style.md` ; relecture de réponses réelles sur les deux outils |
| 4 | Aucune protection perdue en réel | Cas d'échec injectés : preuve de relecture périmée, gabarit dérivé, fiche invalide doivent rester refusés dès « Modification vérifiée » ; une régression de la suite doit être refusée au plus tard à « Prêt à livrer » (risque accepté entre les deux, voir Risques) |

À faire avant tout lot : transformer le recomptage des journaux en script versionné
et rejouable, pour que les chiffres de cette fiche soient vérifiables sans le bundle privé
(ou les marquer « local »).

Contrôles à lancer à chaque lot : `check-feature-docs.sh --strict quality/allegement-regles-fin-de-tache`,
`check-dogfood-drift.sh`, `check-shims.sh`, `test-task-completion-states.sh`,
`test-check-baseline-regression.sh`, gate complète.

### Mesure de contrôle possible ensuite

Une **petite campagne limitée aux règles** sur le banc d'essai (`tests/bench/ablation.py`,
conditions `with` avant et après le lot, mêmes exercices). Réserves à écrire dans son
protocole : le runner doit être celui où le refus « modèle saturé » est classé en erreur
d'infrastructure (commit `22aa948`) ; avec 24 essais par condition, seuls des écarts de
réussite d'environ 21 à 29 points sont distinguables, donc la **mesure primaire est la
durée, le nombre de commandes et les jetons**, la réussite n'étant que garde-fou ; mesurer
aussi une variante où la copie de la base se crée, pour séparer l'artefact du banc de
l'effet réel du lot 1. Lancement soumis à un budget distinct, aucun achat autorisé ici.

## Risques

- **Arbitrage ouvert pour Huy — lot 4.** Accepter ou non de revenir sur la décision du
  17 octobre 2026 (validation complète après toute modification, même sans commit), pour
  expérimenter une « Modification vérifiée » sans suite complète. Conséquence si oui : une
  régression peut passer jusqu'au passage en « Prêt à livrer ». Conséquence si non : le
  coût de la suite complète reste ; les lots 1 à 3 s'appliquent seuls. Recommandation :
  ne pas décider avant d'avoir mesuré les lots 1 à 3.
- Le lot 2 peut éteindre la règle sur les surfaces toujours chargées (précédent de mai) :
  garder l'ancrage et mesurer le comportement.
- Le lot 1 mémorise un résultat sans couvrir l'environnement ni les versions d'outils :
  une suite instable peut rester verte par mémoire.
- Le gain de la gate allégée est peut-être surtout un artefact du banc (copie de la base impossible à créer).
  Il faut le mesurer avant de présenter un chiffre.
- **À revalider** : le composant « règles » du banc mêle quatre contenus ; une campagne
  qui n'en retire qu'un seul isolerait mieux la cause.
- **À investiguer** : lecture de `dev.md` (Hors périmètre).

## Cross-refs

- `quality/review-evidence-gate` : propriétaire de la gate, de `--reuse` et de la décision
  du 17 octobre 2026.
- `workflow/agent-behavior` : propriétaire du contrat de restitution (lot 3).
- `product/agent-efficacy-benchmark` : propriétaire de la campagne et du banc d'essai.

## Historique / décisions

- 2026-11-23 : cadrage écrit en autopilote après la campagne de diagnostic
  du même jour ; ordre des lots issu d'une première relecture Codex (« no-go » sur un
  classement antérieur). Aucun lot implémenté.
