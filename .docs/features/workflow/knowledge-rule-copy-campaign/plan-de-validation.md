# Plan de test, de vérification et de validation — campagne de reprise des règles recopiées

Fiche : `workflow/knowledge-rule-copy-campaign`. État au 2026-11-28 : les trois lots (inventaire, campagne,
contrôle des copies restantes) sont fusionnés dans `main` (PR 35 et 37), mais pas encore publiés dans une
version : ils figurent sous « Unreleased » dans `CHANGELOG.md`. Ce plan dit ce qu'il reste à prouver avant
de publier puis de clore la fiche.

Trois niveaux, du moins cher au plus probant :

- **Tests** : scripts automatiques, rejouables à volonté sur des données fictives.
- **Vérification** : les commandes jouées sur un vrai projet, en lecture seule, pour mesurer le rappel, la
  précision et le coût.
- **Validation** : un humain juge, sur une vraie campagne, que le résultat est celui attendu.

## 1. Tests automatisés

```bash
bash tests/run-unit-tests.sh tests/unit/test-knowledge-rule-copies.sh tests/unit/test-knowledge-copy-campaign.sh tests/unit/test-knowledge-copy-control.sh tests/unit/test-knowledge-business-links.sh tests/unit/test-knowledge-workflow.sh tests/unit/test-knowledge-source-contract.sh tests/unit/test-knowledge-large-index.sh
```

| Test | Ce qu'il prouve | Résultat du 2026-11-28 |
|---|---|---|
| `test-knowledge-rule-copies.sh` | Inventaire : signatures `copy_terms`, copies trouvées passage par passage, fiches liées, closes et la référence elle-même exclues, corpus fictif conforme aux réponses figées. | Vert |
| `test-knowledge-copy-campaign.sh` | Campagne : contrôle `--check` (0 fidèle, 2 divergente, 1 erreur), valeurs cherchées délimitées, doute tranché vers « divergente », essai complet sur le corpus. | Vert |
| `test-knowledge-copy-control.sh` | Copies restantes : `check-links --copies`, exception `knowledge_not_copy`, ligne de gate informative sauf `copies_strict: true`, dépôt voisin illisible ignoré. | Vert |
| `test-knowledge-business-links.sh`, `test-knowledge-workflow.sh`, `test-knowledge-source-contract.sh` | Non-régression : sans signature déclarée, les sorties de la v1.21 sont identiques. | Vert |
| `test-knowledge-large-index.sh` | Gros projet : index des fiches et liste des copies au-delà du plafond d'arguments d'une commande ; `search`, `impacts` d'une règle du hub et `check-links --copies` répondent ; le préfiltre garde un terme coupé par un retour à la ligne et un terme en capitales. | Vert (ajouté le 2026-11-28) |

Ce niveau tourne sur macOS seulement : l'intégration continue GitHub ne démarre pas (facturation), donc
Linux et Windows ne sont pas vérifiés.

## 2. Vérification sur un vrai projet, en lecture seule

À jouer sur le projet consommateur déjà utilisé pour la mesure du lot 1 (famille « bénéficiaire »), et sur le
dépôt voisin qui porte sa référence. Rien n'est écrit dans les projets réels : tout se fait sur des copies
jetables, préparées ainsi pour que `copier update` puisse tourner.

1. Prendre l'empreinte des `.docs` des deux projets réels (par exemple
   `find .docs -type f -print0 | sort -z | xargs -0 shasum | shasum`).
2. Copier dans un dossier jetable les seuls fichiers de contexte de chaque projet : `.ai`, `.claude` (sans
   `.claude/worktrees`), `.codex`, `.agents`, `.docs`, `AGENTS.md`, `CLAUDE.md` et **`.copier-answers.yml`**,
   sans lequel Copier ne sait pas mettre à jour.
3. Dans chaque copie : `git init`, `git add -A`, puis un commit de référence. `copier update` refuse un arbre
   sale (`docs/upgrading.md`, section « Mettre à jour un workspace TFVC (sans `.git`) », qui suit ces étapes).
4. Mettre à jour la copie consommatrice vers `main` (`copier update --trust --defaults --conflict=rej`, en
   pointant `_src_path` vers un clone propre de ce dépôt) ; le code de sortie doit être nul, sans fichier de rejet.
5. Créer dans la copie consommatrice un `.ai/neighbors.local` (ou poser `AI_CONTEXT_NEIGHBOR_REPOS`) qui donne
   le chemin de la **copie** du dépôt voisin, jamais celui du vrai dépôt : sans lui, l'inventaire ne lit pas la
   référence voisine.

Les signatures de V1 s'écrivent dans la copie jetable de la référence. Fin d'essai : reprendre l'empreinte de
l'étape 1, qui doit être identique.

| # | Action | Résultat attendu | Statut |
|---|---|---|---|
| V1 | Déclarer `copy_terms` et `copy_values` sur la copie jetable de la référence de la famille. | Le contrôle de schéma (`check-features`) accepte la référence. | Vert le 2026-11-28 : signatures posées sur la copie de `bobv2/beneficiaire-conditions-modification` (termes `IsSpectatorAmendable`, `NB_MOD_BENEF`, « bénéficiaire modifiable » ; valeurs 10430, « 11 conditions », 24926), acceptées par le schéma. |
| V2 | `bash .ai/scripts/aic.sh knowledge copies <référence>` | Les deux fiches qui portaient la règle au lot 1 sont retrouvées ; chaque faux positif s'explique par une signature. | Vert le 2026-11-28 sur `main` : les deux fiches liées au pilote du 2026-11-26 sont exclues comme déjà liées ; 4 candidates, toutes des faux positifs dus au seul terme `NB_MOD_BENEF` (colonne `GRI_NB_MOD_BENEF` citée dans un autre sens) ; 2,7 s. |
| V3 | `bash .ai/scripts/aic.sh knowledge copies <référence> --check <fiche>:<début>-<fin>` sur une copie connue fidèle, puis sur une copie connue divergente. | Code 0, puis code 2 ; jamais 0 sur une copie dont un seuil diffère. | Vert le 2026-11-28 : plage recopiée à l'identique de la référence, code 0 ; même plage avec 10431 au lieu de 10430, code 2 ; plage qui coupe un passage et fiche déjà liée, code 1. |
| V4 | `bash .ai/scripts/aic.sh knowledge check-links --copies` | Chaque copie probable sans lien est signalée ; aucune fiche liée ni close. | Vert le 2026-11-28 : 4 signalements, les mêmes que V2 ; fiches liées exclues ; `--gate --copies` informatif (code 0), `--strict --copies` bloquant (code 1), comme le contrat le prévoit. |
| V5 | Mesurer la durée de V4 (`time`) sur tout le projet (environ 440 fiches), avec 1 puis 40 références signées (copies jetables de références). | Au plus 5 s pour 1 référence et au plus 30 s pour 40 références (la mesure fictive donne 9,1 s pour 40 références sur 300 fiches). Au-delà, V5 n'est pas vert : il faut une optimisation ou une décision consignée qui accepte ce coût. | Vert le 2026-11-28 après correction : 1 référence, 3,7 s pour 477 fiches. 40 références : **plantage** (code 126, « Argument list too long », aucune sortie, 35 s), puis 35 s une fois le plantage corrigé ; après le préfiltre des fiches, 17,8 s, sorties identiques octet pour octet. Voir « Défauts trouvés ». |
| V6 | Sur le projet sans aucune signature déclarée : `knowledge check-links` avec et sans `--copies`, en texte, en `--json`, avec `--gate` et avec `--strict`. (`knowledge copies` n'entre pas dans ce scénario : il exige une référence signée.) | Sorties et codes identiques deux à deux, comme dans `test-knowledge-copy-control.sh`. | Vert le 2026-11-28 (copies de bobv2 sans signature) : sorties et codes identiques avec et sans `--copies` dans les quatre modes. |

### Défauts trouvés et corrigés par ce niveau (2026-11-28)

- **Plantage sur un gros projet.** `knowledge.sh` passait l'index des fiches (1,4 Mo pour les 477 fiches de
  bobv2) et la liste des copies restantes en argument de `jq`, au-delà du plafond d'arguments d'une commande
  (1 Mo sous macOS ; 128 Ko par argument sous Linux). `check-links --copies` à 40 références et `knowledge search`
  sur bobv2, ainsi que `knowledge impacts` d'une règle du hub sur le corpus du test, s'arrêtaient en code 126
  sans rien rendre (`check-links` seul n'était pas touché). Les volumes passent désormais par un flux ; test `tests/unit/test-knowledge-large-index.sh`, qui échoue
  sur l'ancien script.
- **Coût linéaire en taille du corpus.** Chaque référence relisait le corps des 477 fiches (12,5 Mo) passage
  par passage, soit 0,65 s par référence. Un préfiltre ne lit plus que les fiches qui contiennent, à la casse
  près, le plus long morceau de chaque terme ; comme un passage ne change que les blancs et la casse, la sortie
  est identique (vérifié sur les trois mesures, et par le test pour un terme coupé et un terme en capitales).

Observation sur la qualité des signatures : `NB_MOD_BENEF` ramène quatre faux positifs, tous par la colonne
`GRI_NB_MOD_BENEF` employée dans un autre sens. À la campagne réelle, retirer ce terme ou déclarer ces fiches
dans `external_refs.knowledge_not_copy`.

## 3. Validation humaine sur une vraie campagne

Une campagne complète sur une seule famille, en suivant le guide `.ai/workflows/business-knowledge.md`
(section « Campagne de reprise d'une famille ») et le gabarit de pilotage `.docs/pilots/0000-template-reprise.md`.

Critères d'acceptation, tous à cocher :

- [ ] Avant la campagne, la référence est vérifiée contre le code pour son contenu actuel et applicable
      (fiche `active` ou `done` ; une règle héritée du hub n'est jamais une référence de campagne : arrêt et question à l'utilisateur) : `check-links --reviews` ne signale aucun problème
      sur elle, et un premier `copies --check` sur une copie connue rend le code 0 ou 2 (le code 1, erreur,
      et le code 3, référence non vérifiée ou non applicable, interdisent de poursuivre).
- [ ] Le fichier de pilotage classe chaque candidate (fidèle, divergente, faux positif) et garde la trace avant/après.
- [ ] Aucune copie fidèle n'a été remplacée sans un code 0 du contrôle `--check` juste avant, ni sans que
      l'agent ait confirmé qu'aucune condition ni exception ne diffère.
- [ ] Aucune copie divergente (code 2) n'a été remplacée sans que le code la contredise, et chaque remplacement
      de ce type est consigné avant écriture : texte d'avant au tableau « Copies contredites par le code », lignes
      de code qui font foi (`fichier:ligne`), ligne `R<n>` dans « Copies remplacées » de la référence.
- [ ] Une référence contredite par le code a été corrigée d'après lui, et aucune autre reprise ne l'a touchée
      avant un nouveau rapport de vérification scellé, d'un autre modèle que celui qui l'a corrigée.
- [ ] Aucune fiche n'a été modifiée après un code 3 ou un code 1 ; un écart que le code ne permet pas de
      trancher laisse la fiche intacte et figure dans « Incohérences ouvertes » de la référence.
- [ ] La relecture humaine du delta de campagne ne trouve aucun remplacement qui change le sens de la règle, et
      confirme chaque écart tranché par le code avec les lignes citées.
- [ ] Après la campagne, `check-links --copies` ne signale plus que les cas que le code ne permet pas de
      trancher et les faux positifs non déclarés.
- [ ] Le temps humain passé est consigné dans le fichier de pilotage.

## Ce que ce plan ne couvre pas

- Le jugement « fidèle » repose sur les valeurs déclarées : une signature mal choisie donne un mauvais
  inventaire. La qualité des signatures se juge à la vérification (V2) et à la validation, pas par un test.
- La campagne sur d'autres familles que la première : chacune se lance à part, quand l'équipe le décide.

## Décision de clôture

Quand les niveaux 1 et 2 sont verts et les critères du niveau 3 cochés : publier la version (procédure
`aic-release`), puis clore la fiche avec `feature-done`. Un écart trouvé en route devient un correctif sur
cette fiche, pas une nouvelle fiche.
