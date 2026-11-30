---
delta: sha256:11d1c8f0ea04c73030574d44f481d7d428195df23104e0b61185ac7950f114ee
base:
head:
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 263
---
**Go avec réserves.** Aucun défaut fonctionnel bloquant n’est prouvé. Le risque principal est une instruction incomplète dans le gabarit de campagne.

## Standards

### Le gabarit omet le nouveau code d’arrêt

- **Sévérité :** minor.
- **Preuve :** le gabarit ne décrit que les codes 0 et 2 ([0000-template-reprise.md:47](.docs/pilots/0000-template-reprise.md:47)), tandis que le contrat définit aussi le code 3, qui interdit toute reprise lorsque la référence n’est pas vérifiée ([knowledge-rule-copy-campaign.md:222](.docs/features/workflow/knowledge-rule-copy-campaign.md:222)).
- **Impact :** un agent suivant le registre de campagne ne sait pas comment consigner ni traiter ce nouvel arrêt. La commande reste sûre, car elle rend un code non nul.
- **Correction attendue :** ajouter le code 3 dans le gabarit et son miroir, avec la consigne « aucune écriture, vérifier la référence puis relancer ».
- **Validation :** étendre `test-business-knowledge-pointers.sh` pour contrôler cette mention dans les deux gabarits, puis relancer les tests ciblés.

## Validation

Le delta est de niveau risqué, estimé manuellement. `git diff --cached --check` et la syntaxe Bash des cinq fichiers concernés passent. ShellCheck ne produit que des diagnostics informatifs ou de style.

Les tests dynamiques n’ont pas pu être rejoués : `review-delta.sh`, les recherches de fiches et `review-level.sh` échouent lorsque le bac à sable refuse leurs fichiers temporaires. Cette limite motive la réserve.

Reviewer effectif : Codex, sans délégation ni appel à une autre IA. Lecture terminée, dépôt inchangé.

Sources : fiches `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-business-rule-links` et `core/aic-shell-knowledge-reference-review` ; scripts `.ai/scripts/knowledge.sh` et `.ai/scripts/_knowledge-review.sh` ; tests et gabarits indexés ; commandes `git diff --cached --check`, `bash -n`, `shellcheck`, `git status --short`.

VERDICT: go avec réserves