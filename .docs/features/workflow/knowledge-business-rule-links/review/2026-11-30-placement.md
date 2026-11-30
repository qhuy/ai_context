---
delta: sha256:ecdc55891d2eac22367c5005200650051e39179915ddcd8ad81da6638c455b85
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
**blocked** — le contrat de clôture d’une règle nouvelle contredit encore le schéma de référence.

Reviewer effectif : Codex, sans sous-agent. Niveau retenu : `risky`, évalué manuellement car le calcul automatique ne peut pas créer ses fichiers temporaires.

## Standards

### Le schéma impose encore une transition interdite par le nouveau parcours

- **Sévérité :** blocker.
- **Preuve :** le guide prévoit qu’à la clôture d’un livrable lié à une nouvelle règle encore en brouillon validé, le lien reste `knowledge_proposes` (`.ai/workflows/business-knowledge.md:491-496`). La fiche confirme cette exception (`.docs/features/workflow/knowledge-business-rule-links.md:232-243`). Pourtant, le schéma présenté comme source du contrat affirme toujours qu’à toute livraison la référence est mise à jour et que le lien passe à `knowledge_applies` (`.ai/schema/feature.schema.json:5-6,106-108`). Le test ajouté vérifie le guide et son miroir, mais pas ce schéma (`tests/unit/test-business-knowledge-pointers.sh:86-129`).
- **Impact :** les agents ou outils qui suivent le schéma appliqueront l’ancien cycle. Ils pourront transformer prématurément le lien en `knowledge_applies`, alors que la référence est toujours en brouillon et que ce lien est explicitement refusé.
- **Correction attendue :** aligner la description de `knowledge_proposes` dans le schéma sur l’exception du brouillon validé. Rattacher également ce fichier à une fiche couvrante, car `features-for-path.sh` n’y trouve actuellement aucune feature.
- **Validation :** ajouter une assertion qui lit la description dans le schéma et vérifie l’exception, puis exécuter le test ciblé et le contrôle de couverture du chemin.

## Vérifications

`git diff --cached --check` et `bash -n tests/unit/test-business-knowledge-pointers.sh` passent. Le test ciblé atteint sa première création temporaire, puis échoue parce que le bac à sable interdit `mktemp`. Aucun fichier n’a été modifié.

Sources : fiche `workflow/knowledge-business-rule-links` ; guide `.ai/workflows/business-knowledge.md` ; schéma `.ai/schema/feature.schema.json` ; test `tests/unit/test-business-knowledge-pointers.sh` ; différences Git indexées ciblées et commandes citées. Lecture terminée.

VERDICT: blocked