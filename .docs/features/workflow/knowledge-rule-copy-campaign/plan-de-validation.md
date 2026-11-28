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
bash tests/run-unit-tests.sh tests/unit/test-knowledge-rule-copies.sh tests/unit/test-knowledge-copy-campaign.sh tests/unit/test-knowledge-copy-control.sh tests/unit/test-knowledge-business-links.sh tests/unit/test-knowledge-workflow.sh tests/unit/test-knowledge-source-contract.sh
```

| Test | Ce qu'il prouve | Résultat du 2026-11-28 |
|---|---|---|
| `test-knowledge-rule-copies.sh` | Inventaire : signatures `copy_terms`, copies trouvées passage par passage, fiches liées, closes et la référence elle-même exclues, corpus fictif conforme aux réponses figées. | Vert |
| `test-knowledge-copy-campaign.sh` | Campagne : contrôle `--check` (0 fidèle, 2 divergente, 1 erreur), valeurs cherchées délimitées, doute tranché vers « divergente », essai complet sur le corpus. | Vert |
| `test-knowledge-copy-control.sh` | Copies restantes : `check-links --copies`, exception `knowledge_not_copy`, ligne de gate informative sauf `copies_strict: true`, dépôt voisin illisible ignoré. | Vert |
| `test-knowledge-business-links.sh`, `test-knowledge-workflow.sh`, `test-knowledge-source-contract.sh` | Non-régression : sans signature déclarée, les sorties de la v1.21 sont identiques. | Vert |

Ce niveau tourne sur macOS seulement : l'intégration continue GitHub ne démarre pas (facturation), donc
Linux et Windows ne sont pas vérifiés.

## 2. Vérification sur un vrai projet, en lecture seule

À jouer sur le projet consommateur déjà utilisé pour la mesure du lot 1 (famille « bénéficiaire »), et sur le
dépôt voisin qui porte sa référence. Les deux sont copiés dans un dossier jetable (fichiers de contexte
seulement), versionnés par un `git init` local pour garder une trace avant/après, puis mis à jour par Copier vers
`main`. Les signatures de V1 s'écrivent dans la copie jetable de la référence, jamais dans le projet réel :
rien n'est écrit dans les projets eux-mêmes. Fin d'essai : empreinte des `.docs` des projets réels identique à
celle du départ.

| # | Action | Résultat attendu | Statut |
|---|---|---|---|
| V1 | Déclarer `copy_terms` et `copy_values` sur la copie jetable de la référence de la famille. | Le contrôle de schéma (`check-features`) accepte la référence. | À faire |
| V2 | `bash .ai/scripts/aic.sh knowledge copies <référence>` | Les deux fiches qui portaient la règle au lot 1 sont retrouvées ; chaque faux positif s'explique par une signature. | Fait au lot 1 (worklog), à rejouer sur la version fusionnée |
| V3 | `bash .ai/scripts/aic.sh knowledge copies <référence> --check <fiche>:<début>-<fin>` sur une copie connue fidèle, puis sur une copie connue divergente. | Code 0, puis code 2 ; jamais 0 sur une copie dont un seuil diffère. | À faire |
| V4 | `bash .ai/scripts/aic.sh knowledge check-links --copies` | Chaque copie probable sans lien est signalée ; aucune fiche liée ni close. | À faire (reprise prévue par la fiche) |
| V5 | Mesurer la durée de V4 (`time`) sur tout le projet (environ 440 fiches), avec 1 puis 40 références signées (copies jetables de références). | Au plus 5 s pour 1 référence et au plus 30 s pour 40 références (la mesure fictive donne 9,1 s pour 40 références sur 300 fiches). Au-delà, V5 n'est pas vert : il faut une optimisation ou une décision consignée qui accepte ce coût. | À faire (« point à revalider » de la fiche) |
| V6 | Sur le projet sans aucune signature déclarée : `knowledge check-links` avec et sans `--copies`, en texte, en `--json`, avec `--gate` et avec `--strict`. (`knowledge copies` n'entre pas dans ce scénario : il exige une référence signée.) | Sorties et codes identiques deux à deux, comme dans `test-knowledge-copy-control.sh`. | À faire |

## 3. Validation humaine sur une vraie campagne

Une campagne complète sur une seule famille, en suivant le guide `.ai/workflows/business-knowledge.md`
(section « Campagne de reprise d'une famille ») et le gabarit de pilotage `.docs/pilots/0000-template-reprise.md`.

Critères d'acceptation, tous à cocher :

- [ ] Le fichier de pilotage classe chaque candidate (fidèle, divergente, faux positif) et garde la trace avant/après.
- [ ] Aucune copie n'a été remplacée sans un code 0 du contrôle `--check` juste avant.
- [ ] Aucune divergence n'a été tranchée par l'agent : chacune est devenue une question métier groupée.
- [ ] La relecture humaine du delta de campagne ne trouve aucun remplacement qui change le sens de la règle.
- [ ] Après la campagne, `check-links --copies` ne signale plus que les divergences en attente et les faux
      positifs non déclarés.
- [ ] Le temps humain passé est consigné dans le fichier de pilotage.

## Ce que ce plan ne couvre pas

- Le jugement « fidèle » repose sur les valeurs déclarées : une signature mal choisie donne un mauvais
  inventaire. La qualité des signatures se juge à la vérification (V2) et à la validation, pas par un test.
- La campagne sur d'autres familles que la première : chacune se lance à part, quand l'équipe le décide.

## Décision de clôture

Quand les niveaux 1 et 2 sont verts et les critères du niveau 3 cochés : publier la version (procédure
`aic-release`), puis clore la fiche avec `feature-done`. Un écart trouvé en route devient un correctif sur
cette fiche, pas une nouvelle fiche.
