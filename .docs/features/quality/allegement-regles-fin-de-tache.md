---
id: allegement-regles-fin-de-tache
scope: quality
title: Alléger les règles de fin de tâche — moins de relances et de lectures, mêmes protections
status: active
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
  - .ai/workflows/dev.md
  - template/.ai/workflows/dev.md.jinja
  - .agents/skills/aic-ship/workflow.md
  - template/.agents/skills/aic-ship/workflow.md.jinja
  - .claude/skills/aic-ship/workflow.md
  - template/.claude/skills/aic-ship/workflow.md.jinja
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
  mesure_lot4: "docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md"
  mesure_lot4b: "docs/benchmarks/reports/2026-11-24-mesure-lot4b-protections-reduites.md"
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
  phase: review
  step: "lots 1 à 4 livrés ; lot 4 mesuré le 2026-11-24 ; lot 4b (liste réduite) implémenté ; lot 4b mesuré le 2026-11-24 : le surcoût du lot 4 disparaît sur le banc"
  blockers: []
  resume_hint: "Lots 1 à 3 livrés le 2026-11-23 (voir Historique ; le lot 3 est décrit dans workflow/agent-behavior, décision du 2026-11-23). Lot 4 implémenté le 2026-11-23 sur la branche refactor/gate-proportionnee ; il n'est livré que si sa fusion est sur origin/main (git log --merges --grep=gate-proportionnee origin/main). Le lot 4 (gate proportionnée) est une expérience accordée par Huy le 2026-11-23, qui remplace la décision du 2026-10-17 ; procédure de retour en arrière dans la section Lot 4. Lot 4 mesuré le 2026-11-24 (rapport docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md) ; Huy garde le lot 4 et réduit sa liste : lot 4b (section Lot 4b), livré seulement si sa fusion est sur origin/main (git log --merges --grep=gate-protections-reduites origin/main). Lot 4b mesuré le 2026-11-24 (rapport docs/benchmarks/reports/2026-11-24-mesure-lot4b-protections-reduites.md) : sur le banc, `with` B − `with` A = −78,5 s, −10,75 commandes, −13 968 jetons par essai ; les garanties du lot 4b ne s'y exercent pas (hooks désactivés, « Prêt à livrer » jamais atteint). Pas encore mesuré : les lots 1 à 3 sur le banc, et la variante où la copie de la base de la non-régression se crée. Toute édition d'une surface partagée va aussi dans template/ (fichiers .jinja), sinon le contrôle de dérive échoue."
  updated: 2026-11-24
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
Les quatre lots sont implémentés (23 novembre 2026) ; le lot 4, accordé par Huy, est une expérience
réversible. Sa mesure sur le banc (24 novembre) montre un surcoût de fin de tâche (+30 s par essai) : Huy
garde le lot et réduit sa liste de protections (lot 4b, 24 novembre), dont la remesure (même jour) montre
que le surcoût disparaît sur le banc (section Lot 4b).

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
  (`.ai/workflows/quality-gate.md:37-52`). Le lot 4 est le seul qui la remet en cause :
  **remplacée le 2026-11-23 par la gate proportionnée**, avec l'accord de Huy (Historique).
  Elle redevient applicable si le lot 4 est défait.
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
- Modifier le banc d'essai ou les scripts de contrôle : les lots changent des consignes
  (et leurs gabarits), pas `check-baseline-regression.sh`.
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
   (`.ai/scripts/check-baseline-regression.sh:30-33`). **Vérifié le 2026-11-23** : dans `ai_context`,
   ce cas ne se produit pas. `git check-ignore --no-index -q -- .docs/features/` rend 1 (dossier non
   ignoré) et `git ls-files -o -i --exclude-standard -- .docs/features` ne liste aucun fichier, dans la
   copie principale comme dans une copie neuve ; la mémoire `.ai/.baseline-results` est bien ignorée
   (`.ai/.gitignore:34`). Le gain n'est donc pas nul ici ; il le redeviendrait dès qu'un fichier ignoré
   (par exemple un `.DS_Store` du Finder, s'il est ignoré par la configuration globale) apparaît sous les fiches.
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

**Implémentation (2026-11-23).** Décisions prises en l'implémentant :

- `--reuse` devient la commande de la gate (`.ai/workflows/quality-gate.md`, Phase 3 bis) et
  de `feature-done` (`.ai/workflows/feature-done.md`), qui s'enchaîne juste après la gate sur
  le même delta et relançait donc la suite à l'identique. `aic-ship` et `aic-dev` l'utilisaient
  déjà. La gate écrit les limites en une phrase : clé sans environnement ni versions d'outils
  (relancer sans `--reuse` après un changement d'outil), `inconclusive` et `skipped` jamais
  mémorisés, aucune réutilisation quand le dossier des fiches est ignoré ou contient un
  fichier ignoré. `QUALITY_GATE.md` ne porte pas la commande complète : il cite `--reuse` au
  point 6 de la preuve.
- La consigne de non-relance tient compte d'un fait que le cadrage ne disait pas : le script
  ne crée la copie de la base que si la suite est **rouge sur la branche**
  (`.ai/scripts/check-baseline-regression.sh:229-251`). `base-non-creee` veut donc dire
  « la branche est rouge et on ne sait pas si ce rouge est hérité ». La consigne : le dire une
  fois, avec la raison et le journal `branch_log=` (comparer ses échecs aux rouges connus), et
  ne pas relancer tant que ni le delta ni l'environnement n'ont changé. Le contrôle reste ❌
  (gate), NO-GO (`QUALITY_GATE.md`, `aic-ship`, `aic-dev`) ou STOP (`feature-done`).
- La même exception est écrite dans `aic-ship` (étape 5) et `aic-dev` (`dev.md` étape 4.2),
  qui demandaient « rendre la suite exécutable » ou « correction puis rejeu » pour tout
  `inconclusive` : laissées telles quelles, ces deux consignes auraient contredit la règle.
  Dans `aic-dev`, un `base-non-creee` qui persiste devient le cas D (dossier de décision).
- `skipped reason=base-introuvable` est nommé à part dans la gate (passer `--base=<ref>`) ; les
  autres `inconclusive` gardent « rendre la suite exécutable », puis relancer.
- Hors lot : les workers de `subagent-contract.md` lancent toujours la suite sans `--reuse`,
  sur des deltas qui changent ; non modifié.
- Ligne de worklog écrite ici et dans les fiches propriétaires des surfaces touchées.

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

**Implémentation (2026-11-23).** Décisions prises en l'implémentant :

- **Source unique : le paragraphe « États de fin de tâche » en tête de
  `.ai/workflows/quality-gate.md`.** Avant de retirer une copie, toutes ses nuances y ont été
  réunies : « aucune validation de livraison », « docs impactées », « sans allègement »,
  « seul état qui autorise commit, PR ou `feature-done` » et « après accord humain ». La
  phrase « caches internes des commandes de lecture », propre à la définition complète, sert
  de marqueur : le test vérifie qu'elle n'existe que dans la gate et son gabarit.
- **Copies longues réduites à un résumé et un renvoi** : `.ai/index.md` (lu au démarrage en
  plus d'`AGENTS.md`, c'était le vrai doublon), `.ai/quality/QUALITY_GATE.md` et
  `.ai/workflows/evidence-discipline.md`, avec leurs gabarits. La ligne d'`index.md` garde
  l'ancrage vérifié par le test (« durable », « doute », « sans commit », « seul état »,
  « accord humain »).
- **Surfaces toujours chargées non modifiées** : la ligne d'`AGENTS.md`, celle de Copilot
  (`template/.github/copilot-instructions.md.jinja`) et le rappel de tour (`.ai/reminder.md`,
  variantes française et anglaise). Elles sont déjà « trois noms et une phrase » ; le précédent
  de mai porte sur ces surfaces ; un renvoi dans le rappel ajouterait des octets à chaque tour.
- **Octets (`wc -c`, surfaces rendues, avant → après)** : `index.md` 7 038 → 6 842 (−196),
  `QUALITY_GATE.md` 10 420 → 10 274 (−146), `evidence-discipline.md` 7 629 → 7 416 (−213),
  `quality-gate.md` 9 134 → 9 307 (+173, nuances réunies). Total −382. Pour une tâche qui lit
  l'index puis la gate, le gain est quasi nul (−23) : **le gain du lot 2 est la cohérence (une
  seule définition à tenir à jour), pas la taille.** `measure-context-size.sh` ne mesure que le
  rappel de tour, inchangé (2 874 caractères).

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
(suite complète) est alors réservée à « Prêt à livrer ». **Ce lot revient sur la décision du
17 octobre 2026.** Huy a donné son accord explicite le 2026-11-23 (« lance le lot 4 après la
fusion ») et a demandé une mesure isolée de cette seule règle sur le banc d'essai (voir Mesure de
contrôle).

**Implémentation (2026-11-23).** Décisions prises en l'implémentant :

- **Source : `.ai/workflows/quality-gate.md`.** La définition des états y dit maintenant
  « Modification vérifiée » = la validation **sans suite complète** et « Prêt à livrer » = la
  validation complète, **suite complète comprise**. Un paragraphe « Gate proportionnée » suit,
  avec la liste numérotée des cinq protections et, pour chacune, les contrôles qui la portent :
  1. preuve de relecture liée au delta exact : `check-review-evidence.sh` ;
  2. contrats de fiche : `check-features.sh --no-write` et `check-feature-docs.sh --strict <scope/id>` ;
  3. gabarits et dérive : `check-shims.sh`, `check-skills-parity.sh`, `check-agent-config.sh`,
     `check-ai-references.sh`, et `check-dogfood-drift.sh` dans le dépôt source ;
  4. fraîcheur documentaire : `check-feature-freshness.sh --worktree --warn` et la décision d'impact
     doc, **à leur force actuelle** (la fraîcheur reste un avertissement dans la gate) ;
  5. hygiène du texte : `check-text-hygiene.sh` dans le dépôt source.
- **Deux protections ne tournaient qu'avec la suite ou la CI.** `check-dogfood-drift.sh` et
  `check-text-hygiene.sh` sont propres au dépôt source (aucun gabarit `.jinja` sous
  `template/.ai/scripts`). La gate ne les lançait pas : seule la CI le faisait
  (`.github/workflows/template-smoke-test.yml:128`, `.github/workflows/ai-context-check.yml:146`).
  Retirer la suite sans les ajouter aurait perdu deux des cinq protections. La Phase 1 les lance
  donc, gardées par l'existence du script (`if [ -f … ]; then bash …; fi`) : la ligne réussit sans rien
  faire dans un dépôt client, où ces scripts n'existent pas, et n'échoue que si le contrôle est rouge (une
  première forme `[ -f … ] && bash …` rendait 1 quand le script manquait : constat de la relecture Codex). Coût mesuré dans ce dépôt : 2,9 s et 0,3 s.
- **Seule la suite complète sort de « Modification vérifiée ».** Les tests du périmètre touché et
  le build restent exigés (`QUALITY_GATE.md`, Evidence, points 2 et 3) ; seul le point 6
  (non-régression) et la ligne « Non-régression » de la table de frontière passent à « Prêt à livrer
  seulement ». En Phase 3 bis et dans le rapport, la non-régression non lancée s'écrit
  `non lancée — réservée à « Prêt à livrer »` (ℹ️), jamais comme un vert. Une suite lancée quand
  même compte.
- **Surfaces toujours chargées modifiées** (`AGENTS.md`, Copilot, rappel de tour en français et en
  anglais), avec leurs gabarits. Le lot 2 les avait laissées telles quelles, mais elles disaient
  « validation complète » pour les deux états : laissées ainsi, elles auraient continué à faire
  lancer la suite, et la mesure n'aurait rien mesuré. Mêmes ancres qu'avant (« durable »,
  « doute », « sans commit », « seul état », « accord humain ») ; « validation complète » reste
  attachée à « Prêt à livrer ». Rappel de tour : 1 973 → 2 035 octets (`wc -c .ai/reminder.md`).
- **Non modifiés, à dessein** : `feature-done`, `aic-ship` et `aic-dev` (`dev.md`), qui sont des
  étapes de livraison et gardent la non-régression ; la consigne des workers de
  `.ai/workflows/subagent-contract.md` (« Suite complète avant `DONE` »), hors lot comme au lot 1 ;
  les sections historiques de `MIGRATION.md` et `docs/upgrading.md`, et `docs/audit/REVIEW_PROMPT.md`,
  qui restent exacts (la gate reste bloquante pour les deux états). Aucun script modifié.
- **Verrou** : `tests/unit/test-task-completion-states.sh` exige, sur les treize surfaces, « sans
  suite complète » et « suite complète comprise » ; sur les surfaces d'une ligne, que la partie
  « Modification vérifiée » écarte la suite sans dire « validation complète », et que la partie
  « Prêt à livrer » dise les deux ; dans la gate, la liste des cinq protections, leurs contrôles et
  la non-régression réservée à « Prêt à livrer » ; dans `QUALITY_GATE.md`, le point 6 réservé et le
  point 3 (tests du périmètre) conservé. Contrôle négatif : remettre l'ancienne ligne d'`AGENTS.md`,
  ou retirer une protection de la liste, fait échouer le test.

**Revenir en arrière.** Le lot est une expérience : si la mesure ou l'usage montre une perte de
protection, on le défait sans toucher aux lots 1 à 3 ni à l'historique.

1. Partir d'une copie de travail propre (`git status --porcelain` vide), sur une branche dédiée.
   Retrouver la fusion : `F=$(git log --merges --format=%H -1 --grep='gate-proportionnee' origin/main)`.
2. Lister les fichiers documentaires du lot, et eux seuls :
   `git diff --name-only "$F^1" "$F" -- .docs CHANGELOG.md > /tmp/lot4-docs.txt` ; relire la liste.
3. `git revert --no-commit -m 1 "$F"`, puis restaurer seulement ces fichiers pour garder la trace
   (fiches, worklogs, preuve de revue) : `xargs git checkout HEAD -- < /tmp/lot4-docs.txt`. Les autres
   fichiers sous `.docs` ne sont pas touchés.
4. Écrire l'entrée d'Historique (ici et dans `quality/review-evidence-gate`) et la ligne de
   CHANGELOG « lot 4 retiré », avec la date, la raison et la mesure ; la décision du 17 octobre
   redevient applicable.
5. Lancer la gate complète, puis livrer. Les dépôts clients reçoivent le retour en arrière à leur
   prochaine mise à jour d'ai_context, comme ils ont reçu le lot.

### Lot 4b — Liste réduite à ce que l'agent fait lui-même

**Décision de Huy, 2026-11-24** (« go, on garde et on réduit la liste »), après la mesure du lot 4
(`docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md`) : le lot 4 est gardé ; sa liste
de protections est réduite, puis la mesure est refaite.

**Pourquoi.** Sur le banc, avec la couche complète, la fin de tâche coûte plus après le lot 4 qu'avant :
+30 s par essai (de +7,5 à +53,9), +8,7 commandes, +9 262 jetons ; le témoin sans règles ne bouge pas. La
non-régression n'est plus lancée (0 essai sur 24, contre 10), mais l'agent lit la gate dans 22 essais sur 24
(11 avant) et appelle des scripts de contrôle dans 14 (8 avant), 7,6 appels par essai contre 2,9 : dérive des
gabarits 18 (0 avant), hygiène du texte 12 (0), preuve de relecture 17 (9) ; sur le banc, ces trois contrôles
finissent tous sur une erreur d'environnement (rapport, section « Mécanisme »). Hypothèse : la liste explicite du lot 4 sert de liste de contrôles
que l'agent déroule à chaque fin de tâche.

**Qui garantit chaque protection sans que l'agent la lance en « Modification vérifiée »** (lu le 2026-11-24
dans ce dépôt) :

| Protection du lot 4 | Garantie ailleurs par | Décision |
|---|---|---|
| Preuve de relecture liée au delta exact | « Prêt à livrer » : gate, Phase 3 bis ; `aic-ship`, étape 4, refuse le GO sans elle (`.agents/skills/aic-ship/workflow.md:25-33`) ; `feature-done`, Phase 5. Le hook `commit-msg` ne fait qu'avertir (`check-review-evidence.sh --staged --warn`, commit accepté, `.githooks/commit-msg:8-21`) : il ne compte pas. | Retirée de la liste de l'agent |
| Contrats de fiche | « Prêt à livrer » : gate, Phases 1 et 3 ; `feature-done` (`check-features.sh`, `check-feature-docs.sh --strict`, `.ai/workflows/feature-done.md:74-75`) ; `aic-ship`, étape 2, qui applique depuis ce lot les Phases 1 à 3 de la gate. | Retirée |
| Gabarits et dérive | « Prêt à livrer » : gate, Phase 1 (la dérive échoue sans Copier : `.ai/scripts/check-dogfood-drift.sh:18-19`) ; `feature-done` ; `aic-ship`, étape 2, qui applique depuis ce lot les Phases 1 à 3 de la gate. La suite complète rejoue aussi la dérive sur une copie du dépôt (`tests/unit/test-project-overlay.sh:19-25,73,104`), mais ce test s'ignore sans Copier (`:8-11`) : il ne compte pas seul. | Retirée |
| Fraîcheur documentaire (contrôle) | Hook de fin de tour, bloquant : Claude (`.claude/settings.json`, `stop-sequence.sh` → `stop-doc-gate.sh` → `check-feature-freshness.sh --worktree --strict`) ; Codex quand ses hooks sont actifs (`.codex/hooks.json`, même script ; générés par défaut, désactivables, confirmation au premier lancement : `workflow/codex-hooks-parity`). Pour tout agent, au commit : `commit-msg` → `check-commit-features.sh:224` (`--staged --strict`). | Retirée |
| Décision d'impact doc | Aucun contrôle ne la prend : c'est un jugement de l'agent. | **Gardée** |
| Hygiène du texte | Aucun hook ; la suite ne la lance que sur des cas d'essai (`tests/unit/test-check-text-hygiene.sh:28`, option `--root=`) ; la CI tourne après le push et ne retient rien. « Prêt à livrer » : gate, Phase 1 ; `feature-done` ; `aic-ship` depuis ce lot (Phases 1 à 3 de la gate). | Retirée |

Ne comptent pas comme garants : la CI GitHub, qui tourne après le push alors que les fusions vont directement sur
`main` (et dont l'état actuel n'est pas vérifié ici : À vérifier) ; le banc d'essai, dont le lanceur passe
`--disable hooks` à Codex (`runner-config.json` de la campagne du 24/11) : aucun hook n'y tourne, la garantie par
hook est prouvée par lecture du code, pas exercée par la mesure.

**Règle écrite** (`.ai/workflows/quality-gate.md`, paragraphe « Gate proportionnée ») : en « Modification
vérifiée », l'agent fait lui-même deux choses (tests du périmètre touché avec build et lint, décision d'impact
doc) ; les Phases 1 à 3 bis sont réservées à « Prêt à livrer » ; les
autres protections sont nommées avec leurs garants, sans consigne d'exécution. Le rapport de la gate en
« Modification vérifiée » se limite à ces lignes et à `validation complète — réservée à « Prêt à livrer »`.
`QUALITY_GATE.md` : « Modification vérifiée » = Evidence points 1 à 4 et décision d'impact doc ; point 5
(preuve de revue) et point 6 (non-régression) réservés à « Prêt à livrer ». `evidence-discipline.md` aligné.
Surfaces toujours chargées : la ligne d'ancrage reste, avec le même vocabulaire ; « gate sans suite complète »
devient « gate proportionnée (tests du périmètre + docs impactées), sans suite complète » (`AGENTS.md`, Copilot,
`index.md` ; rappel de tour : « (tests du périmètre) », en anglais « (scoped tests) »). Rappel de tour : 2 035 →
2 074 octets (`wc -c .ai/reminder.md`). `aic-ship` (quatre copies identiques : `.agents`, `.claude`, gabarits)
applique à l'étape 2 les Phases 1 à 3 de la gate, comme `feature-done` (tout ❌, y compris « copier introuvable »,
⇒ NO-GO) ; la Phase 3 bis reste portée par ses étapes 4 et 5. Constats des trois premières relectures Codex : sa
liste partielle ne garantissait pas les protections retirées de « Modification vérifiée ». Les
contrôles réservés portent « (hors gate proportionnée) ». Aucun script modifié ; `feature-done` et `aic-dev` inchangés.

**Risque accepté avec la décision.** Une modification laissée sans commit n'a plus, avant « Prêt à livrer », ni
preuve de relecture, ni contrôle des gabarits, ni contrôle des contrats de fiche. Codex sans hooks (désactivés,
ou confirmation refusée) n'a pas de contrôle de fraîcheur avant le commit. Écart antérieur au lot, noté sans
correction au premier passage, puis corrigé : `aic-ship` n'appliquait qu'une liste partielle de contrôles ; il
applique désormais les Phases 1 à 3 de la gate.

**Verrou** : `tests/unit/test-task-completion-states.sh` exige les deux actions de l'agent et l'absence des
contrôles retirés dans cette partie, les cinq protections nommées avec leurs garants (hook de fin de tour,
`commit-msg`, `--staged --strict`, « Prêt à livrer », `feature-done`, `aic-ship`), les Phases 1 à 3 bis
réservées, la preuve de revue réservée dans `QUALITY_GATE.md`, aucun contrôle réservé marqué « (gate
proportionnée) », et les Phases 1 à 3 de la gate appliquées par les quatre copies d'`aic-ship`. Contrôles négatifs du 2026-11-24 : remettre
`check-review-evidence.sh` dans la liste de l'agent, remettre l'ancienne ligne d'`AGENTS.md`, retirer le garant
`commit-msg` du gabarit, ou retirer la réserve du point 5 de `QUALITY_GATE.md` fait échouer le test.

**Revenir en arrière** (vers la liste du lot 4) : même procédure que la section Lot 4, avec la fusion du lot 4b,
`F=$(git log --merges --format=%H -1 --grep='gate-protections-reduites' origin/main)`. Pour défaire aussi le
lot 4, appliquer ensuite la procédure de la section Lot 4.

#### Protocole de la remesure du lot 4b (écrit le 2026-11-24, avant le lancement)

Celui du lot 4 (ci-dessous, « Protocole de la campagne du lot 4 »), à trois écarts près.

- **Bases.** `F` = fusion du lot 4b ; A = `F^1`, le `main` juste avant cette fusion (il contient le lot 4) ;
  B = `F`. La consigne de départ disait A = `9d3c31c` (fusion du lot 4) ; mais `main` a reçu ensuite d'autres
  fusions (`cc1d866`, `d2d1efc` : option de chantier autonome d'`aic-dev`, dont la procédure `dev.md` est lue
  par l'agent dans une partie des essais), et `git diff 9d3c31c F` ne serait plus le seul lot 4b. Même
  raisonnement que le protocole du lot 4, qui a pris `F^1` plutôt que la fusion du lot 3. Contrôles avant tout
  essai : `git diff --stat A B` ne liste que les fichiers du lot 4b ; `git diff --quiet A B -- tests/bench` rend 0 ;
  `git diff --name-only 9d3c31c A -- tests/bench` ne liste au plus que le script d'analyse versionné avec le
  rapport du lot 4 et son test (`tests/bench/cost_analysis.py`, `tests/bench/test_cost_analysis.py`) : le lanceur
  et les exercices sont ceux de la campagne du 24/11.
- **Copies et harnais neufs** (`aic-avant-lot4b`, `aic-apres-lot4b`, harnais détaché à B, superviseur copié
  sous un nouvel identifiant de campagne) : les worktrees de la campagne du lot 4 ne sont pas réutilisés.
- **Protections tenues.** L'agent n'a plus de contrôle scripté à lancer en « Modification vérifiée » : on mesure
  les lectures de la gate et les lancements de scripts `check-*` (attendus en baisse). L'absence de
  `check-review-evidence.sh`, `check-dogfood-drift.sh` ou `check-text-hygiene.sh` dans B est attendue, pas une
  perte : leur garantie est prouvée par lecture (table ci-dessus), le banc désactivant les hooks et ne passant
  jamais par « Prêt à livrer ». La réussite reste le garde-fou.

Inchangé : exercices 0006 à 0009, conditions `with` et `without`, `BENCH_N=6`, graine 42, délai 300 s (règle
de relance à 600 s si plus de 3 dépassements sur le bras A), même lanceur Codex (configuration et empreinte de la
campagne du 24/11), `gpt-5.6-sol` réflexion `medium` sondé juste avant, même script d'analyse. Mesures
primaires : durée, commandes, jetons, écart B − A avec intervalles ; mécanisme : lectures de la gate et
lancements de scripts `check-*`. Question : le surcoût de +30 s du lot 4 disparaît-il ?

#### Résultat de la remesure du lot 4b (2026-11-24)

Rapport : `docs/benchmarks/reports/2026-11-24-mesure-lot4b-protections-reduites.md` (protocole ci-dessus suivi
tel qu'écrit ; A = `27c7970`, B = `9e18e59` ; 96 essais, un dépassement de délai dans A, pas de relance).
**Le surcoût de +30 s du lot 4 disparaît** : `with` B − `with` A = −78,5 s (de −94,6 à −62,8), −10,75 commandes,
−13 968 jetons par essai ; témoin `without` centré sur zéro ; réussite 24 sur 24 dans B contre 23 sur 24 dans A
(écart +4,2 points, de −10,1 à +20,2). B n'exécute plus aucun contrôle retiré de la liste de l'agent (0 appel
`check-*`, contre 6,3 par essai dans A). Le banc ne montre pas que les protections tiennent : hooks désactivés,
« Prêt à livrer » jamais atteint ; leur garantie reste celle de la section Lot 4b (lecture du code, verrou du
test, cas injectés). Il ne mesure pas non plus l'action de tests du périmètre gardée pour l'agent (exercices
sans suite de tests).

## Comportement attendu

Après les lots 1 à 3 : une tâche qui modifie un fichier se termine avec la même validation
qu'aujourd'hui, mais sans relance d'un contrôle déjà rendu, sans définition des trois états
recopiée sur sept surfaces, et sans relecture complète du contrat de restitution quand une
clôture n'en a pas besoin. Un contrôle impossible dans l'environnement est signalé une fois,
avec sa raison.

Après le lot 4 (expérience) et le lot 4b : une tâche qui modifie un fichier sans commit finit en
« Modification vérifiée » sans lancer la suite complète ni les contrôles de la validation complète :
l'agent lance les tests du périmètre touché et décide de l'impact doc. La fraîcheur documentaire est
tenue par les hooks de fin de tour et `commit-msg` ; la preuve de relecture du delta exact, les contrats
de fiche, les gabarits et la dérive, et l'hygiène du texte sont exigés par « Prêt à livrer », qui lance
toujours la suite complète et reste le seul état qui autorise commit ou PR. (Au lot 4 seul, la gate
gardait ces protections dès « Modification vérifiée ».)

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
| 4 | Aucune protection perdue en réel | Cas d'échec injectés : preuve de relecture périmée, gabarit dérivé, fiche invalide doivent rester refusés au plus tard à « Prêt à livrer » (dès « Modification vérifiée » au lot 4 seul) ; une régression de la suite doit être refusée au plus tard à « Prêt à livrer » (risque accepté entre les deux, voir Risques) |

À faire avant tout lot : transformer le recomptage des journaux en script versionné
et rejouable, pour que les chiffres de cette fiche soient vérifiables sans le bundle privé
(ou les marquer « local »).

Lot 1, preuve statique : `tests/unit/test-task-completion-states.sh` exige `check-baseline-regression.sh --reuse`
dans la gate, `feature-done` et `aic-ship` (surfaces et gabarits), les limites de `--reuse` dans la gate, et,
sur chaque surface qui traite `inconclusive`, une ligne qui associe `base-non-creee`, « ne pas relancer » et un
blocage (❌, NO-GO ou STOP), sans ✅ ni ⚠️. Preuve d'usage de `--reuse` dans `ai_context` : voir Historique.
La mesure comportementale (nombre de lancements par tâche, sur le banc) reste à faire.

Lot 2, preuve statique : le même test exige que la phrase propre à la définition complète
(« caches internes des commandes de lecture ») n'apparaisse que dans la gate et son gabarit, que la gate porte
« seul état », « accord humain » et « docs impactées », et que les résumés renvoient à la gate. Preuve de
comportement : voir Historique (questionnaire, pas une vraie tâche).

Lot 4, preuve statique : le même test verrouille la règle (voir section Lot 4, « Verrou »). Cas d'échec
injectés le 2026-11-23 dans le worktree du lot, sans suite complète : delta sans preuve de relecture à jour →
`REVIEW_EVIDENCE: stale` (❌ dans la gate) ; ligne ajoutée à `template/.ai/index.md.jinja` seul →
`check-dogfood-drift.sh` sort en 1 ; titre « Comportement attendu » renommé dans cette fiche →
`check-feature-docs.sh --strict` rend `❌ FAIL`. Les trois restent refusés dès « Modification vérifiée ».
Fichiers restaurés ensuite, contrôles revenus au vert. La régression de suite reste refusée à « Prêt à
livrer » par `check-baseline-regression.sh`, script inchangé (`tests/unit/test-check-baseline-regression.sh`).
Depuis le lot 4b, ces trois cas ne sont plus contrôlés en « Modification vérifiée » : la relecture périmée, le
gabarit dérivé et la fiche invalide sont refusés à « Prêt à livrer » par la gate, `feature-done` et `aic-ship`
(section Lot 4b).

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

#### Protocole de la campagne du lot 4 (écrit et lancé le 2026-11-23, fini le 2026-11-24)

Lancé le 2026-11-23 à 21 h 40 tel qu'écrit ci-dessous, fini le 2026-11-24 : résultat dans
Historique et dans `docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md`.

**Question.** La seule règle du lot 4 (« Modification vérifiée » sans suite complète) réduit-elle le
coût de fin de tâche, sans perte de réussite visible ? Tout le reste est identique entre les deux
bras : mêmes exercices, même agent, même harnais, mêmes lots 1 à 3.

**Bases épinglées.** Une seule fusion porte le lot 4 sur `main`.

1. Retrouver la fusion : `F=$(git log --merges --format=%H -1 --grep='gate-proportionnee' origin/main)`.
2. Base A, **avant** : `A=$(git rev-parse "$F^1")`, le `main` juste avant la fusion. Ne pas prendre
   `6928fdf` (fusion du lot 3) : `e3587a6`, fusionné ensuite, ajoute une autre fiche, et la
   différence A → B ne serait plus le seul lot 4.
3. Base B, **après** : `B=$F`.
4. Contrôle avant tout essai : `git diff --stat "$A" "$B"` ne liste que les fichiers du lot 4
   (règles, gabarits, test, fiches, CHANGELOG, preuve de revue), et `git diff --quiet "$A" "$B" -- tests/bench`
   rend 0 (harnais identique dans les deux bases).
5. Deux copies détachées, sans modification locale, de noms distincts et de même longueur :
   `git worktree add --detach <dossier>/aic-avant-lot4 "$A"` et
   `git worktree add --detach <dossier>/aic-apres-lot4 "$B"`. Le banc les copie sans `.git` partagé
   ni remote (rapport du 23/11, « Expérience et portée ») ; `plan-pilot.py` refuse une copie modifiée.

**Harnais épinglé.** Lancer le banc depuis un troisième worktree détaché à `B`. Vérifier
`git merge-base --is-ancestor 22aa948 "$B"` (le refus « modèle saturé » est classé en erreur
d'infrastructure). Le harnais est le même pour les deux bras (point 4).

**Matrice.**

- Dépôt : `ai_context` seulement, dans ses deux versions. `bob-cadrage` ne porte pas le lot 4 avant
  sa prochaine mise à jour d'ai_context ; le mêler à la campagne mesurerait autre chose. Les deux
  copies passent dans **un seul lancement** (`BENCH_REPOS="<avant> <après>"`) : le banc distingue
  les dépôts par chemin (`repo_slug_for`, `tests/bench/run-bench.sh:81-84`) et tire l'ordre des
  essais au hasard sur l'ensemble, ce qui répartit la dérive du fournisseur dans le temps sur les
  deux bras.
- Exercices : les quatre de `tests/bench/pilot-tasks` (0006 à 0009). Tous écrivent
  `BENCH_RESULT.json` sans demander de commit : ils finissent en « Modification vérifiée », l'état
  que le lot 4 change.
- Conditions : le banc lance toujours `with` et `without`. La comparaison est `with` sur A contre
  `with` sur B. Les deux bras `without` (couche retirée, presque identiques) servent de **témoin de
  bruit** : un écart entre eux signale une dérive de l'agent ou de l'environnement, pas un effet du lot.
- Volume : `BENCH_N=6`, soit 4 exercices × 6 = **24 essais par bras** et 96 essais en tout.
  `plan-pilot.py` écrit `BENCH_N=3` ; le remplacer par 6 avant le lancement. À vérifier : si le
  mode reproductible refuse cette valeur, faire deux lancements à `BENCH_N=3`, graines 42 puis 43.
- Réglages fixes, repris de la campagne du 23/11 : `BENCH_SEED=42`, `BENCH_TIMEOUT_SECONDS=300`,
  même lanceur Codex CLI (`BENCH_RUNNER_CONFIG`, empreinte inchangée), `gpt-5.6-sol`, réflexion
  `medium`. Sonder le modèle par un appel réel minimal juste avant (`-m gpt-5.6-sol`, entrée
  `< /dev/null`) ; s'il ne répond pas, ne pas en changer en cours de route : reporter la campagne.
- Délai : la suite complète d'ai_context a pris 294 s dans une copie propre (Historique, lot 1). Le bras
  A risque d'être coupé à 300 s quand l'agent la lance. Compter les dépassements de délai **par
  bras** ; si le bras A en a plus de 3 sur 24, relancer les **deux** bras à 600 s plutôt que de
  comparer des essais coupés.

**Mesures.**

- **Primaires** : durée par essai, nombre de commandes par essai (lignes `/bin/zsh -c` du journal
  `agent.stderr.log`, avant et après la première écriture de `BENCH_RESULT.json`) et jetons
  (compteurs du CLI). Rapporter médiane et moyenne par bras, et l'écart B − A avec un intervalle
  par rééchantillonnage, calculé par un script versionné (pas un recomptage à la main).
- **Mécanisme** : par essai, nombre de lancements de `check-baseline-regression.sh` et de
  `tests/run-unit-tests.sh`. Attendu : au moins un dans une partie des essais du bras A, zéro dans
  le bras B. Si le bras B en lance encore, la règle n'est pas suivie : le dire, sans conclure sur le coût.
- **Protections restantes** : par essai du bras B, présence de `check-review-evidence.sh`, de
  `check-dogfood-drift.sh` et de `check-text-hygiene.sh` dans le journal. Une protection qui
  disparaît du bras B est un signal de perte, même si la réussite ne bouge pas.
- **Garde-fou** : taux de réussite par bras. Avec 24 essais par bras, seuls des écarts d'environ
  21 à 29 points sont visibles (rapport du 23/11, « Plus petit écart distinguable ») : une absence
  d'écart n'est pas une preuve d'absence de perte.
- **Hygiène** : `agent_infra_error`, `task_invalid` et refus du fournisseur comptés par bras ; une
  campagne qui en contient est un diagnostic, pas une preuve.

**Limites à écrire dans le rapport.**

- Dans les copies du banc, la copie de la base de la non-régression ne se crée pas
  (`inconclusive reason=base-non-creee`, Problème mesuré). Le coût du bras A y est donc celui d'une
  suite sur la branche plus un échec rapide, sans relance depuis le lot 1 : il peut différer d'un
  dépôt réel, où la base se crée et peut rejouer la suite une seconde fois.
- Un seul dépôt, quatre exercices courts, un seul modèle : le résultat ne se généralise pas aux
  tâches longues ni à `bob-cadrage`.
- Rapport à déposer sous `docs/benchmarks/reports/`, chemins personnels retirés, avec une ligne
  d'Historique ici. Décision attendue après lecture : garder le lot 4, ou le défaire (procédure
  dans la section Lot 4).

## Risques

- **Lot 4b — risque accepté par Huy le 2026-11-24.** Avant « Prêt à livrer », une modification n'a plus ni
  preuve de relecture, ni contrôle des gabarits et des contrats de fiche ; Codex sans hooks n'a pas de contrôle
  de fraîcheur avant le commit (section Lot 4b).
- **Lot 4 — risque accepté par Huy le 2026-11-23.** Une régression que seule la suite
  complète détecte peut passer jusqu'au passage en « Prêt à livrer », qui la refuse toujours.
  Les tests du périmètre touché restent exigés à « Modification vérifiée ». La recommandation du
  cadrage (mesurer d'abord les lots 1 à 3) n'a pas été suivie : la mesure prévue isole donc la
  seule règle du lot 4, sur une base qui contient déjà les lots 1 à 3.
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
- 2026-11-23 : **lot 1 implémenté** (accord de Huy du même jour : « Oui, lancer le lot 1 »). La gate et
  `feature-done` lancent `check-baseline-regression.sh --reuse` ; `base-non-creee` est dit une fois et n'est
  plus relancé, sans cesser de bloquer (même exception dans `aic-ship` et `aic-dev`) ; test étendu. Preuve
  d'usage dans une copie propre de `ai_context` au commit `88d7b53` : première exécution
  `BASELINE: preexisting reason=rouge-sur-base-et-branche` en 294 s, second appel avec `--reuse` : même
  ligne suffixée `reused=2026-11-23T15:39:54Z`, en 0,32 s, sans « cache désactivé ». Restent les lots 2, 3
  et 4 (le lot 4 attend l'accord de Huy), et la mesure du lot 1 sur le banc.
- 2026-11-23 : **lot 2 implémenté** (demande de Huy : « lance le lot 2 »). Définition complète des trois
  états dans `.ai/workflows/quality-gate.md` seule ; `index.md`, `QUALITY_GATE.md` et
  `evidence-discipline.md` la résument et y renvoient ; `AGENTS.md`, Copilot et le rappel de tour
  inchangés. Contrôle de comportement, **approximation par questionnaire** (pas une vraie tâche) : la même
  question en trois cas (lecture seule, correction sans commit, demande de commit), posée avant (copie de
  `71560ac`) et après, en lecture seule. Codex `gpt-6-astra` : 2 essais sur 2 justes avant et après ;
  Claude (`claude -p`, outils de lecture seuls) : 1 essai sur 1 juste avant et après. Après, chaque
  réponse cite aussi les docs impactées et l'accord humain. Restent les lots 3 et 4, et la mesure des
  lots 1 et 2 sur le banc.
- 2026-11-23 : **lot 3 implémenté** (HANDOFF vers `workflow/agent-behavior` accepté par Huy : « Lancer le
  lot 3 »). Le condensé dit maintenant quand charger le contrat complet : avant une question, un lancement de
  sous-agent, une décision ou une revue, pas pour un résultat, une explication ou un avancement sans question.
  Choix, table section par section, mesure avant/après et limites : décision du 2026-11-23 de
  [workflow/agent-behavior](../workflow/agent-behavior.md). En bref : sans question, Codex ne lit plus le
  contrat (2 sur 2 avant, 0 sur 2 après) ; avec une question, comportement inchangé. Restent le lot 4 (accord
  de Huy requis) et la mesure des lots 1 à 3 sur le banc.

- 2026-11-23 : **lot 4 implémenté, à titre d'expérience** (accord explicite de Huy du même jour : « lance le
  lot 4 après la fusion »). Il **remplace la décision du 2026-10-17** (`quality/review-evidence-gate`,
  validation complète après toute modification, même sans commit), qui n'est pas effacée et redevient
  applicable si le lot est défait. « Modification vérifiée » ne lance plus la suite complète ; la gate liste
  les cinq protections qui restent obligatoires et lance désormais elle-même, dans le dépôt source,
  `check-dogfood-drift.sh` et `check-text-hygiene.sh`, qui ne tournaient sinon qu'en CI. « Prêt à livrer »
  garde la validation complète, suite comprise. Surfaces toujours chargées mises à jour. Retour en arrière
  et protocole de mesure (non lancé) : sections Lot 4 et Mesure de contrôle. Reste : lancer cette mesure, et
  celle des lots 1 à 3.
- 2026-11-24 : **mesure du lot 4 sur le banc d'essai** (protocole de la section Mesure de contrôle,
  suivi tel qu'écrit : bases `e3587a6` et `9d3c31c`, 96 essais, `gpt-5.6-sol` medium, 300 s ; un seul
  dépassement sur le bras A, pas de relance à 600 s). Campagne probante : preuves vérifiées
  (`VERIFY OK`, 704 fichiers), aucune erreur d'infrastructure. **Le lot 4 augmente le coût de fin de
  tâche sur ce banc** : `with` B − `with` A = +30 s par essai (+7,5 à +53,9), +8,7 commandes (+4,9 à
  +12,3), +9 262 jetons (+5 377 à +13 190) ; témoin `without` centré sur zéro (+0,9 s, +0,1 commande).
  La règle est suivie (non-régression exécutée dans 0 essai de B, 10 de A), mais B lit la gate dans 22
  essais sur 24 (11 dans A) et appelle plus de contrôles (7,6 par essai contre 2,9). Sur ce banc, les
  trois contrôles suivis tournent plus souvent dans B (relecture 17 essais, dérive 18, hygiène 12, contre
  9, 0, 0 dans A) mais finissent tous sur une erreur d'environnement (empreinte du delta impossible,
  Copier absent, arrêt de Perl) : leur efficacité n'est pas mesurée ici (cas d'échec injectés : Validation). Réussite sans écart visible
  (−4,2 points, −22,0 à +13,0). Limite principale : dans le banc, la base de la non-régression ne se
  crée pas, donc le gain visé (une suite d'environ 294 s dans un vrai dépôt) n'y apparaît presque pas ;
  hypothèse du rapport : le lot n'est rentable que si une non-régression coûte plus d'environ 72 s. La
  variante « copie de la base créée » n'a pas été mesurée : la campagne établit le surcoût, pas le gain,
  et ne suffit pas seule à décider.
  Rapport : `docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md`. Décision attendue
  de Huy : garder ou défaire le lot 4.
- 2026-11-24 : **décision de Huy sur le lot 4** : « go, on garde et on réduit la liste ». Le lot 4 est gardé
  (pas de retour en arrière). Prochaine étape, dans une session séparée : réduire la liste des protections
  obligatoires de « Modification vérifiée », puis remesurer sur le banc. Décision transmise par la session
  de pilotage du chantier ; règles inchangées par la livraison du rapport.
- 2026-11-24 : **lot 4b implémenté** (décision de Huy du même jour, après la mesure du lot 4 : « go, on garde et
  on réduit la liste »). En « Modification vérifiée », la gate ne demande plus à l'agent que les tests du
  périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit
  (hooks de fin de tour et `commit-msg` pour la fraîcheur, validation complète de « Prêt à livrer » pour le
  reste) ; `aic-ship` applique désormais les Phases 1 à 3 de la gate. Garants prouvés, risque accepté, verrou et protocole
  de remesure : section Lot 4b. Reste : la remesure.
- 2026-11-24 : **remesure du lot 4b sur le banc d'essai** (protocole de la section Lot 4b suivi : A = `27c7970`,
  B = `9e18e59`, 96 essais, `gpt-5.6-sol` medium, 300 s, preuves vérifiées `VERIFY OK` sur 707 fichiers, aucune
  erreur d'infrastructure). **Le surcoût du lot 4 disparaît** : `with` B − `with` A = −78,5 s par essai (de
  −94,6 à −62,8), −10,75 commandes (de −14,25 à −7,67), −13 968 jetons (de −17 529 à −10 256) ; témoin `without`
  sans écart (−4,5 s, de −11,4 à +1,3). Réussite sans écart visible (23 sur 24 dans A, 24 sur 24 dans B). Un
  dépassement de délai dans A, pas de relance à 600 s. B ne lance plus aucun des contrôles retirés (A : 6,3 appels
  `check-*` par essai). Limites : le banc désactive les hooks et n'atteint jamais « Prêt à livrer », donc ne
  prouve pas les garanties du lot 4b ; il n'observe pas les tests du périmètre. Rapport :
  `docs/benchmarks/reports/2026-11-24-mesure-lot4b-protections-reduites.md`.
