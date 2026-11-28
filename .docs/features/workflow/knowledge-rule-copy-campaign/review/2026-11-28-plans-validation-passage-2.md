---
delta: sha256:e9545aee09bd38ad916e39fa28bd4143fd744d5e92547999d1270ed2805b292a
base:
head:
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: standard
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
previous_delta: sha256:8581d369c8a3ee7bfc4c0d82a164b3fa3818f572ab0f3b23da72ec08114277d8
---
**Go avec réserves.** Les cinq constats précédents sont levés. Le delta courant conserve toutefois quatre écarts majeurs et un écart mineur. Aucun nouveau `blocker` n’est prouvé.

Reviewer effectif : Codex, reviewer délégué, sans délégation. Niveau estimé : `standard` selon les règles statiques du dépôt ; le calcul automatique échoue faute de fichiers temporaires.

## Vérification de la revue précédente

- **P1 — levé.** Les trois défauts sont désormais décrits et conditionnent explicitement la clôture : `.docs/features/workflow/knowledge-business-rule-links/plan-de-validation.md:16-26` et `:80-81`. **famille récurrente : les conditions de clôture doivent inclure toutes les dettes connues.**

- **P2 — levé.** V7 donne la requête, le résultat attendu et un échec explicite qui empêche de déclarer le niveau vert : `.docs/features/workflow/knowledge-business-rule-links/plan-de-validation.md:58`. **famille récurrente : un critère de validation doit permettre une décision verte ou rouge objective.**

- **P3 — levé.** V6 compare désormais `check-links` avec et sans `--copies`, dans toutes les variantes demandées : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:43`, conforme à `tests/unit/test-knowledge-copy-control.sh:161-170`. **famille récurrente : un scénario de validation doit appeler une commande exécutable dans son état initial.**

- **P4 — levé.** La fiche canonique cite maintenant les deux contrôles et attribue correctement la comparaison des trois empreintes à `aic.sh dev check-lot` : `.docs/features/workflow/aic-dev-chantier-autonome.md:774-776`. Le plan utilise cette commande à `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:49`. **famille récurrente : les procédures canoniques de validation ne doivent pas se contredire.**

- **P5 — levé.** Le plan sépare maintenant la sortie de `dev round`, le dépôt de la preuve et l’ouverture de la PR : `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:50-52`. Cette séparation correspond à `.ai/scripts/dev-batch.sh:1129-1135`. **famille récurrente : chaque scénario doit attribuer son résultat à la commande qui le produit réellement.**

## Standards

### N1. L’ouverture de la PR « non abouti » reste inexécutable telle qu’écrite

- **Sévérité :** major
- **Preuve :** V7c demande seulement d’exécuter `delivery.pr_create_cmd` avec `AIC_PR_DRAFT=1` dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:52`. La procédure exige aussi `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE` et `AIC_PR_BODY_FILE` dans `.ai/workflows/dev.md:109`. Le faux outil journalise précisément ces valeurs dans `tests/unit/test-dev-batch.sh:88-89`.
- **Impact :** le scénario ne peut pas produire seul le titre préfixé ni les autres valeurs attendues. L’opérateur doit inventer une invocation, ce qui affaiblit la preuve.
- **Correction attendue :** donner l’invocation complète, avec les cinq variables et un titre commençant par `[non abouti]`.
- **Validation :** vérifier dans le journal du faux outil le brouillon, la branche, la base, le titre préfixé et le corps.
- **famille récurrente : les scénarios d’ouverture de PR ne décrivent pas toutes les entrées nécessaires.**

### N2. La vérification déclarée en lecture seule commence par modifier le projet consommateur

- **Sévérité :** major
- **Preuve :** le plan promet qu’aucune écriture n’est faite dans le projet à `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:31-34`, puis V1 demande d’ajouter `copy_terms` et `copy_values` à une référence à la ligne 38.
- **Impact :** suivre le plan salit le checkout consommateur et peut modifier les résultats des étapes suivantes, contrairement à la garantie annoncée.
- **Correction attendue :** utiliser une copie ou un worktree jetable, ou choisir une référence déjà signée. À défaut, retirer la promesse de lecture seule et documenter la restauration.
- **Validation :** vérifier que le checkout consommateur d’origine reste propre après V1.
- **famille : frontière de lecture seule contredite.**

### N3. La fiche canonique documente encore l’ancienne option désormais refusée

- **Sévérité :** major
- **Preuve :** la fiche présente toujours `--open=` comme l’invocation réalisée de `dev round` dans `.docs/features/workflow/aic-dev-chantier-autonome.md:389-397`. Le nouveau plan exige au contraire que cette option soit refusée à `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:48`.
- **Impact :** deux contrats incompatibles subsistent dans la même fiche. Un lecteur peut suivre une commande que le plan attend de voir échouer.
- **Correction attendue :** marquer explicitement ce passage comme historique et remplacé par le lot 9, ou le réécrire avec les options `--review=`.
- **Validation :** rechercher les usages normatifs de `--open=` dans la fiche et vérifier qu’ils annoncent tous son refus.
- **famille récurrente : la fiche canonique conserve des procédures de validation contradictoires.**

### N4. Le contrôle de performance ne possède aucun seuil de réussite

- **Sévérité :** major
- **Preuve :** V5 attend un coût « proportionnel » et « de l’ordre » d’une mesure antérieure dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:42`. La fiche fournit des mesures historiques mais aucun seuil d’acceptation dans `.docs/features/workflow/knowledge-rule-copy-campaign.md:236-241`.
- **Impact :** le résultat est **non vérifiable depuis la doc feature**. Une régression importante peut être déclarée verte, alors que la clôture exige que tout le niveau 2 le soit.
- **Correction attendue :** définir les tailles mesurées et une limite chiffrée, ou exiger une décision documentée lorsque cette limite est dépassée.
- **Validation :** rejouer V5 aux tailles définies et comparer chaque mesure au seuil retenu.
- **famille récurrente : un niveau peut être déclaré vert sans critère de décision objectif.**

### N5. La preuve précédente introduit des espaces de fin de ligne

- **Sévérité :** minor
- **Preuve :** `.docs/features/workflow/knowledge-rule-copy-campaign/review/2026-11-28-plans-validation.md:3-4` contient des espaces après `base:` et `head:`. `git diff --cached --check` les signale.
- **Impact :** le contrôle de propreté du delta échoue.
- **Correction attendue :** retirer ces deux espaces.
- **Validation :** relancer `git diff --cached --check`.
- **famille : formatage de la preuve de revue.**

Les chemins de tests cités existent tous. Aucun test dynamique n’a été relancé. Les scripts `review-delta.sh`, `features-for-path.sh`, `review-level.sh` et `delta-fingerprint.sh` n’ont pas pu créer leurs fichiers temporaires dans le bac à sable. L’état Git final est identique à l’état initial.

État : **Lecture terminée**.

Sources : fiches `workflow/aic-dev-chantier-autonome`, `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` avec leurs plans staged ; `.ai/review/application-review.md`, `common.md`, `smells.md`, `business.md`, `documentation.md` ; `.ai/scripts/dev-batch.sh`, `.ai/scripts/check-review-evidence.sh`, `.ai/workflows/dev.md`, `.ai/workflows/dev-annexe.md`, `tests/unit/test-dev-batch.sh`, `tests/unit/test-knowledge-copy-control.sh` ; commandes `git status --short`, différences staged ciblées, `git diff --cached --numstat`, `git diff --cached --check`, recherche des tests cités et tentative de `review-level.sh --staged`.

VERDICT: go avec réserves