---
delta: sha256:de4bf2e59b215249a441ef064c756110d0f7c3d3f7e0a03be3fdb92778f2a008
base:
head:
reviewer: codex
verdict: blocked
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 197
---
**Décision : blocked.** La règle centrale de placement des références est contradictoire et le test actuel protège encore l’ancien comportement.

Reviewer effectif : Codex, reviewer délégué en lecture seule.

## Métier

### 1. Deux emplacements incompatibles pour une même référence

- **Sévérité :** blocker.
- **Preuve :** la fiche impose le dépôt qui porte le code (`.docs/features/workflow/knowledge-business-rule-links.md:237`), tandis que le guide conserve le dépôt du projet consommateur (`.ai/workflows/business-knowledge.md:125` et `:746`). Le même guide énonce la nouvelle règle à `.ai/workflows/business-knowledge.md:362`. Le test exige encore explicitement l’ancienne formulation (`tests/unit/test-business-knowledge-pointers.sh:149`).
- **Impact :** deux agents peuvent créer deux références concurrentes, chacune présentée comme source de vérité. Le test empêcherait ensuite de supprimer proprement l’ancienne consigne.
- **Correction attendue :** aligner toutes les occurrences du guide et du modèle sur le dépôt qui porte le code, notamment « Quand créer une fiche métier » et « Référence absente ». Modifier le test pour refuser l’ancienne formulation et exiger la nouvelle.
- **Validation :** exécuter `tests/unit/test-business-knowledge-pointers.sh` sur le guide et son modèle, avec des assertions explicites sur l’absence de l’ancienne règle.

### 2. Le cas où plusieurs dépôts portent le code n’est pas défini par la fiche

- **Sévérité :** major.
- **Preuve :** le guide choisit « le dépôt qui prend la décision finale » lorsque plusieurs dépôts codent une partie de la règle (`.ai/workflows/business-knowledge.md:368`), mais la fiche ne décrit que le cas d’un unique dépôt portant le code (`.docs/features/workflow/knowledge-business-rule-links.md:237`). Le critère permettant d’identifier la décision finale est **non vérifiable depuis la doc feature**.
- **Impact :** le choix du dépôt canonique dépend d’une interprétation locale et peut recréer les doublons que cette évolution cherche à éviter.
- **Correction attendue :** documenter un critère déterministe dans les décisions ou invariants de la fiche, ou retirer ce cas du guide jusqu’à décision.
- **Validation :** ajouter un scénario avec deux dépôts qui appliquent chacun une partie de la règle et vérifier qu’un seul emplacement canonique est obtenu.

## Standards

### 3. Le plan de validation accepte implicitement un contrôle en erreur

- **Sévérité :** major.
- **Preuve :** le critère accepte tout résultat autre que le code 3 (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87`), alors que le guide définit le code 1 comme une erreur qui interdit toute écriture (`.ai/workflows/business-knowledge.md:812`).
- **Impact :** le critère « référence vérifiée et applicable » peut être coché après un contrôle techniquement invalide.
- **Correction attendue :** exiger explicitement le code 0 ou 2 ; refuser les codes 1 et 3.
- **Validation :** vérifier les quatre codes dans le scénario de campagne et confirmer que seuls 0 et 2 permettent de poursuivre.

## Vérifications

`git diff --cached --check` est passé. Le test ciblé n’a pas pu obtenir de résultat, car son appel à `mktemp` est interdit par le bac à sable en lecture seule. L’état Git est resté inchangé : cinq fichiers indexés, aucune écriture effectuée.

Sources : fiches `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` ; guide et modèle de règle métier ; plan de validation ; test des renvois documentaires ; commandes `features-search.sh`, commandes Git ciblées, recherche `rg` et `git diff --cached --check`.

VERDICT: blocked