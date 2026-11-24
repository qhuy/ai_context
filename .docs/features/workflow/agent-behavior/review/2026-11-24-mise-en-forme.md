---
delta: sha256:1bccc8e6be2066bff6e8a81be04538e41d2d09de9bffb32f8f80a7399f34d32d
base: 
head: 
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-6-astra
effort: none
---
**go avec réserves** — Une ambiguïté subsiste dans les consignes de présentation. Revue effectuée par Codex, sans délégation.

**Standards — minor**

- **Preuve :** `.ai/agent/response-style.md:16` impose des phrases complètes pour « le texte hors tableau », alors que la ligne 49 en dispense explicitement les titres. Le condensé est également utilisé seul, sans chargement du contrat complet, conformément à la ligne 21.
- **Impact :** les réponses peuvent appliquer des règles différentes aux titres selon le contexte chargé.
- **Correction attendue :** préciser dans le condensé que les titres sont également exemptés, puis propager cette formulation aux copies.
- **Validation :** comparer les condensés et vérifier qu’un titre court comme « Vérifications » est autorisé avec ou sans lecture du contrat complet.

Les contrôles `check-shims.sh`, `git diff --cached --check` et la comparaison des six condensés préparés passent. Les outils `review-delta.sh` et `features-for-path.sh` ont échoué sur la création de fichiers temporaires ; la vérification a été poursuivie par lecture directe.

**Lecture terminée.** Aucune modification effectuée.

Sources : `.docs/features/workflow/agent-behavior.md:141`, `.ai/agent/response-style.md:16`, `.ai/agent/response-style.md:49`, différences ciblées de l’index Git et contrôles cités.

VERDICT: go avec réserves