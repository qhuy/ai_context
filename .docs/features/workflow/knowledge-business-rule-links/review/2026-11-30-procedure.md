---
delta: sha256:cdd683df45b3e6143de30b098d7d91c602c96073220a1ce26342b1eae21d0c9e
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
---
**Décision : blocked.** Deux contradictions rendent le nouveau parcours inexécutable. Reviewer effectif : Codex, sans sous-agent. Niveau de revue : risqué.

## Métier

### Publication impossible avant la mise en production

- **Sévérité :** blocker
- **Preuve :** `.ai/workflows/business-knowledge.md:424-427` renvoie la règle nouvelle aux étapes d’extraction, mais celles-ci maintiennent la référence en brouillon tant que le code n’a pas été comparé à la production (`.ai/workflows/business-knowledge.md:376-390`). La fiche promet pourtant une publication après vérification contre le « code livré » (`.docs/features/workflow/knowledge-business-rule-links.md:228-235`). Le moment et les conditions de cette transition sont **non vérifiables depuis la doc feature**.
- **Impact :** avant commit ou déploiement, la référence ne peut pas devenir active et le lien ne peut pas passer à `knowledge_applies`. Le workflow doit soit rester bloqué, soit enfreindre son contrat.
- **Correction attendue :** définir un parcours propre aux règles nouvelles : soit autoriser leur activation après vérification contre la révision candidate, soit conserver le brouillon jusqu’au déploiement et définir explicitement la transition après production.
- **Validation :** tester les états et relations depuis le cadrage jusqu’à la livraison, puis après déploiement.

## Standards

### Le parcours franchit deux scopes sans passage de relais

- **Sévérité :** blocker
- **Preuve :** `.ai/index.md:18-20` impose un scope primaire par tâche et un `HANDOFF` confirmé avant tout changement de scope. La nouvelle procédure crée pourtant une fiche dans `reference`, puis la fiche du livrable (`.ai/workflows/business-knowledge.md:407-423`) sous une confirmation unique. `aic-frame` reprend cet enchaînement sans passage de relais (`.agents/skills/aic-frame/workflow.md:197-200`).
- **Impact :** l’agent peut modifier deux scopes sous un seul accord, contrairement à la règle non négociable du dépôt.
- **Correction attendue :** terminer la tâche `reference`, produire un `HANDOFF`, attendre sa confirmation, puis ouvrir la tâche du scope du livrable.
- **Validation :** couvrir un scénario `reference/<règle>` puis `front/<livrable>` et vérifier qu’aucune fiche du second scope n’est créée avant confirmation.

### La provenance d’une revue est contradictoire

- **Sévérité :** major
- **Preuve :** `.docs/features/workflow/knowledge-business-rule-links/review/2026-11-30-p1retire.md:10` déclare une relecture croisée, tandis que la ligne 32 la qualifie de non croisée.
- **Impact :** il est impossible de déterminer si cette preuve satisfait réellement l’exigence de relecture par un autre fournisseur.
- **Correction attendue :** rétablir la provenance réelle dans l’en-tête et le corps du rapport.
- **Validation :** vérifier la cohérence entre `crossed`, le reviewer et la phrase de restitution.

### Les nouveaux rapports échouent au contrôle des espaces

- **Sévérité :** minor
- **Preuve :** les huit rapports ajoutés contiennent des espaces finaux sur `base:` et `head:` aux lignes 3 et 4. `git diff --cached --check` termine avec le code 2.
- **Impact :** le delta reste en échec sur un contrôle standard de propreté.
- **Correction attendue :** remplacer `base: ` et `head: ` par des clés sans espace final.
- **Validation :** relancer `git diff --cached --check`.

Le contrôle syntaxique du test shell passe. Les tests fonctionnels et les scripts de synthèse n’ont pas pu s’exécuter, car le bac à sable interdit leurs fichiers temporaires. Aucun fichier n’a été modifié.

Sources : fiche `workflow/knowledge-business-rule-links`, guide métier, workflows `aic-frame`, `aic-pilot`, `feature-new`, contrats de revue, contenu Git indexé, `git diff --cached --check`, contrôle `bash -n`, empreintes normalisées des miroirs.

VERDICT: blocked