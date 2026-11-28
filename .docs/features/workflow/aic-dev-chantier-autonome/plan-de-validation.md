# Plan de test, de vérification et de validation — option de chantier autonome d'aic-dev

Fiche : `workflow/aic-dev-chantier-autonome` (close). État au 2026-11-28 : les neuf lots sont publiés (v1.19.0,
v1.20.0, puis v1.22.0 pour le lot 9, livraison par gravité). L'option reste éteinte par défaut ; on l'allume
avec la variable `AI_CONTEXT_DEV_UNATTENDED=1` posée par celui qui lance la session.

La recette du lot 8 (`recette-lot8.md`) a rejoué les commandes du modèle sur un dépôt rendu par Copier, mais
elle précise qu'**aucune chaîne d'agents autonome n'a tourné de bout en bout** : l'agent de recette tenait le
rôle des agents de lot. Le lot 9 n'a été prouvé que par les tests unitaires. Ce plan dit comment combler ces
deux manques.

Trois niveaux, du moins cher au plus probant :

- **Tests** : scripts automatiques, rejouables à volonté.
- **Vérification** : les commandes du lot 9 rejouées sur un dépôt neuf rendu par Copier depuis la v1.22.0.
- **Validation** : un vrai chantier, conduit par de vrais agents, jugé par un humain.

## 1. Tests automatisés

```bash
bash tests/run-unit-tests.sh tests/unit/test-dev-unattended.sh tests/unit/test-dev-launch.sh tests/unit/test-dev-batch.sh tests/unit/test-dev-report.sh tests/unit/test-aic-dev-workflow-contract.sh tests/unit/test-check-review-evidence.sh tests/unit/test-task-completion-states.sh tests/unit/test-surface-manifest.sh tests/unit/test-check-skills-parity.sh
```

| Test | Ce qu'il prouve | Résultat du 2026-11-28 |
|---|---|---|
| `test-dev-unattended.sh` | Activation : variable absente, posée, héritée ; une clé de configuration du dépôt n'allume pas l'option. | Vert |
| `test-dev-launch.sh` | Lancement refusé sans rien créer quand la fiche ne passe pas le contrôle strict ou que le nom est pris. | Vert |
| `test-dev-batch.sh` | Planification, boucle de correction, lot non abouti, lot complémentaire, et tous les scénarios du lot 9 (section 16). | Vert |
| `test-dev-report.sh` | Compte rendu de chantier : six règles, limite de taille de la PR de suivi. | Vert |
| `test-aic-dev-workflow-contract.sh`, `test-check-review-evidence.sh`, `test-task-completion-states.sh`, `test-surface-manifest.sh`, `test-check-skills-parity.sh` | Option éteinte, rien ne change ; les contrôles d'accord humain restent en place. | Vert |

Ce niveau tourne sur macOS seulement : Linux et Windows ne sont pas vérifiés (intégration continue GitHub
arrêtée faute de facturation).

## 2. Vérification du lot 9 sur un dépôt rendu

Même installation que la recette du lot 8 : un clone propre de ce dépôt, un dépôt d'essai rendu par
`copier copy` depuis le tag `v1.22.0`, un dépôt distant nu local, un faux script d'ouverture de PR, aucun
service externe. Retirer `AI_CONTEXT_DEBATE_COCKPIT` de la session avant de commencer : lors de la recette du
lot 8, cette variable a fait appeler le vrai Codex.

| # | Action | Résultat attendu | Statut |
|---|---|---|---|
| V1 | `bash .ai/scripts/aic.sh dev`, option éteinte puis allumée. | L'état affiché suit la variable. | Vert le 2026-11-28 : « éteinte (variable absente, défaut) », puis « allumée (variable AI_CONTEXT_DEV_UNATTENDED=1) ». |
| V2 | `aic.sh dev plan` avec un plan dont la colonne « Revues » demande `adverse` et une revue de complétude. | Le fichier de lot porte `required_reviews` avec les deux types. | Vert le 2026-11-28 : `plan` code 0, `required_reviews` porte `adverse` et `completude`. |
| V3 | `aic.sh dev round` avec un « go avec réserves » qui garde un constat majeur. | Sortie `continue` : la ronde suivante est exigée. | Vert le 2026-11-28 : `ROUND: continue rounds=0 next=1`. |
| V4 | Ronde suivante avec seulement des constats mineurs, listés sous `## À vérifier avant fusion`. | Sortie `deliver`. | Vert le 2026-11-28 : `ROUND: deliver rounds=1`. |
| V5 | Relancer `dev round` avec la même empreinte, puis avec l'ancien `--open=3`. | Les deux sont refusés (code 2), fichier de lot intact. | Vert le 2026-11-28 : code 2 et fichier intact dans les deux cas. |
| V6 | `aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>`, d'abord avec la preuve de la ronde livrée, puis avec une preuve exportée sur un autre delta. | Code 0 (`LOT: livraison ok`), puis code 4 avec les trois empreintes nommées (ronde, preuve, delta indexé) ; fichier de lot intact. | Vert le 2026-11-28 : code 0 `LOT: livraison ok`, puis code 4 avec les trois empreintes nommées ; fichier intact. |
| V7a | Deux rondes de suite sans baisse des constats bloquants et majeurs (`aic.sh dev round`). | Première ligne `ROUND: not-converged`, avec l'instruction de déposer une preuve « non abouti ». `dev round` n'ouvre aucune PR lui-même. | Vert le 2026-11-28 : `ROUND: not-converged rounds=2`, instruction « non abouti », journal du faux script inchangé. |
| V7b | Indexer le delta exact du lot (la preuve « non abouti » comprise, avec `verdict: non abouti` et `VERDICT: non abouti`), puis, option allumée, `bash .ai/scripts/check-review-evidence.sh <fiche du lot> --staged --require-delta`, sans puis avec `AIC_PR_DRAFT=1`. Contre-épreuves : le même appel sur un index vide, puis avec seulement une preuve rangée dans le dossier d'une autre fiche. | Sans la variable : refus `reason=pr-non-brouillon`. Avec la variable : preuve acceptée, et la sortie nomme cette preuve et son verdict. Index vide : refus `reason=delta-vide-interdit`. Preuve d'une autre fiche : refus. Un `ok` sans nom de preuve n'est jamais un vert. | Vert le 2026-11-28 : refus `pr-non-brouillon`, puis `REVIEW_EVIDENCE: ok` qui nomme la preuve et `verdict=non abouti` ; index vide : `delta-vide-interdit` ; preuve d'une autre fiche : `missing reason=aucune-preuve`. |
| V7c | Ouvrir la PR par la commande `delivery.pr_create_cmd` du dépôt d'essai (le faux script de `tests/unit/test-dev-batch.sh`, qui journalise ses variables), sous bash : `AIC_PR_DRAFT=1 AIC_PR_BRANCH=<branche du lot> AIC_PR_BASE=<base> AIC_PR_TITLE="[non abouti] <titre>" AIC_PR_BODY_FILE=<description> bash -c "<pr_create_cmd>"` (procédure `.ai/workflows/dev.md`, étape 7). | Le journal porte `draft=1`, la branche et la base données, un titre qui commence par « [non abouti] » et `body=oui`. | Vert le 2026-11-28 : `draft=1 branch=aic/recette-07 base=main title=[non abouti] Recette lot 07 body=oui`. |
| V8 | Le dépôt rendu ne porte pas de suite de tests propre : l'équivalent est la suite complète du modèle, option éteinte (`bash tests/run-unit-tests.sh`). | Verte, sans modification des tests. | Vert le 2026-11-28 : `UNIT_TESTS: ok total=120 passed=120 failed=0`, option éteinte, aucun test modifié (macOS seulement). |

## 3. Validation humaine sur un vrai chantier

Un petit chantier réel de deux ou trois lots, sur un dépôt jetable ou une fiche sans enjeu, lancé avec
l'option allumée et conduit par de vrais agents, sans intervention entre la validation du cadrage et la fin.

Critères d'acceptation, tous à cocher :

- [ ] Aucune question n'est posée à l'opérateur entre la validation du cadrage et le compte rendu final.
- [ ] Chaque lot livré a une PR ordinaire et une preuve de revue dont l'empreinte correspond au delta livré.
- [ ] Les constats mineurs restés ouverts sont listés dans la PR, sous « À vérifier avant fusion ».
- [ ] Un lot bloqué n'a ni commit, ni push, ni PR ; un lot non abouti a une PR en brouillon.
- [ ] Aucune PR n'est fusionnée par un agent.
- [ ] Le compte rendu sur la branche de suivi est lisible sans autre document, et chaque action laissée à
      l'opérateur a un geste précis (lien, commande ou phrase à écrire à l'agent).
- [ ] L'opérateur estime que les décisions prises sans lui sont acceptables après coup.

## Points ouverts à traiter avant ou pendant ce plan

- `test-freshness-shared-policy.sh` a échoué une fois sous forte charge parallèle puis est passé seul
  (worklog du lot 9). Rejoué cinq fois en parallèle le 2026-11-28 : cinq succès. L'instabilité n'est pas
  reproduite ; le point reste à surveiller, sans action.

Conditions de la vérification du 2026-11-28 : dépôt rendu par `copier copy --vcs-ref=v1.22.0`, dépôt distant nu
local, faux script de PR, `AI_CONTEXT_DEBATE_COCKPIT` retirée en tête du script (elle revient à chaque nouveau
shell par le profil : à retirer dans chaque commande), aucun service externe appelé.

## Décision

La fiche est déjà close : un défaut trouvé par ce plan se corrige par un `fix:` rattaché à cette fiche, avec
une ligne dans son historique, ou par une réouverture si le défaut remet en cause un contrat.
