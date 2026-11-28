---
delta: sha256:8581d369c8a3ee7bfc4c0d82a164b3fa3818f572ab0f3b23da72ec08114277d8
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
---
**Go avec réserves.** Les plans contiennent cinq écarts majeurs à corriger avant leur utilisation comme preuve de validation.

Reviewer effectif : Codex, reviewer délégué, sans délégation supplémentaire.

## Standards

### 1. Les défauts reportés en version 1.21.1 disparaissent du chemin de reprise

- **Sévérité :** major
- **Preuve :** trois défauts sont explicitement reportés en 1.21.1 dans `.docs/features/workflow/knowledge-business-rule-links.md:421`. Pourtant, le nouveau chemin de reprise ne mentionne que le plan de validation puis la clôture, avec une liste de blocages vide, dans `.docs/features/workflow/knowledge-business-rule-links.md:53-55`. Le plan autorise la clôture après ses trois niveaux dans `.docs/features/workflow/knowledge-business-rule-links/plan-de-validation.md:66-69`.
- **Impact :** la feature peut être close alors que les défauts reportés restent sans suivi opérationnel.
- **Correction attendue :** ajouter ces trois défauts au plan, aux blocages ou à une fiche liée clairement identifiée, puis conditionner la clôture à leur traitement ou à une décision explicite de les abandonner.
- **Validation :** vérifier avant `feature-done` que chaque défaut est corrigé, rejeté par décision documentée ou suivi par une autre fiche active.

### 2. La validation du serveur documentaire peut être déclarée verte sans validation

- **Sévérité :** major
- **Preuve :** V7 accepte soit que le lien soit visible, soit que l’écart soit simplement noté, dans `.docs/features/workflow/knowledge-business-rule-links/plan-de-validation.md:46`. La clôture exige ensuite seulement que le niveau 2 soit « vert », aux lignes 66-69.
- **Impact :** le comportement du serveur documentaire est **non vérifiable depuis la doc feature**. Un échec peut être transformé en simple suite à donner tout en permettant la clôture.
- **Correction attendue :** préciser la commande ou la requête, le résultat attendu et un critère d’échec. Un écart doit empêcher de déclarer V7 vert ou être suivi par une décision explicite excluant cette surface.
- **Validation :** exécuter la requête décrite sur un projet consommateur et vérifier que le lien attendu est effectivement présent.

### 3. Le scénario sans signature de la campagne de copies n’est pas exécutable

- **Sévérité :** major
- **Preuve :** V6 demande d’exécuter `knowledge copies` sans aucune signature et d’obtenir une sortie identique à la v1.21 dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:43`. Or cette commande exige une référence, puis refuse une référence sans termes déclarés, comme le documentent `.ai/scripts/knowledge.sh:1506-1517` et `.docs/features/workflow/knowledge-rule-copy-campaign.md:165-170`. Le test réel de non-régression compare `check-links --copies` à `check-links`, dans `tests/unit/test-knowledge-copy-control.sh:161-174`.
- **Impact :** le critère central de compatibilité peut produire un échec artificiel ou être déclaré vert sans comparaison valable.
- **Correction attendue :** remplacer V6 par la comparaison des sorties et codes de `check-links` avec et sans `--copies` sur un projet sans signature. Retirer `knowledge copies` de ce scénario.
- **Validation :** rejouer les variantes texte, JSON, gate et strict décrites dans `test-knowledge-copy-control.sh`, avec des sorties identiques deux à deux.

### 4. La fiche canonique conserve une procédure de validation reconnue comme erronée

- **Sévérité :** major
- **Preuve :** le nouveau plan reconnaît que le contrôle doit utiliser `aic.sh dev check-lot` dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:71-73`. Le contrat canonique confirme cette commande dans `.docs/features/workflow/aic-dev-chantier-autonome.md:561-564`, mais la section Validation cite toujours `check-review-evidence.sh --require-delta` aux lignes 774-776.
- **Impact :** deux procédures contradictoires subsistent pour vérifier l’empreinte d’une preuve. Un lecteur de la fiche canonique peut valider le mauvais contrôle.
- **Correction attendue :** corriger la section Validation de la fiche dans ce delta et retirer ce point de la liste des travaux ouverts.
- **Validation :** présenter une preuve portant une autre empreinte à `aic.sh dev check-lot`; la commande doit refuser avec le code prévu sans modifier le fichier de lot.

### 5. V7 attend une PR que la commande testée ne crée pas

- **Sévérité :** major
- **Preuve :** V7 attend qu’après deux rondes une PR en brouillon soit créée, dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:50`. Pourtant, `dev round` ne crée pas cette PR : il affiche l’instruction de déposer une preuve puis de l’ouvrir, dans `.ai/scripts/dev-batch.sh:1129-1135`. La procédure complète confirme ces étapes distinctes dans `.ai/workflows/dev-annexe.md:70`.
- **Impact :** le scénario ne peut pas produire seul son résultat attendu et risque d’échouer malgré un comportement correct.
- **Correction attendue :** séparer la vérification de `ROUND: not-converged` de la création de la preuve et de l’ouverture de la PR avec `AIC_PR_DRAFT=1`, en donnant les commandes correspondantes.
- **Validation :** utiliser le faux outil d’ouverture de PR annoncé dans le plan, puis vérifier le mode brouillon et le préfixe `[non abouti]`.

Le contrôle `git diff --cached --check` ne signale aucune erreur. Les 19 fichiers de tests cités par les plans existent. Le calcul automatique du niveau de revue n’a pas pu s’exécuter, car le bac à sable interdit la création de ses fichiers temporaires.

Sources : `.ai/review/application-review.md`, `.ai/review/common.md`, `.ai/review/smells.md`, `.ai/review/business.md`, `.ai/review/documentation.md` ; les trois fiches et plans staged cités ; `.ai/scripts/knowledge.sh`, `.ai/scripts/dev-batch.sh`, `.ai/workflows/dev-annexe.md`, `tests/unit/test-knowledge-copy-control.sh` ; commandes `git status --short`, différences staged ciblées, `git diff --cached --check`, `review-level.sh --staged`.

VERDICT: go avec réserves