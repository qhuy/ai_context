---
delta: sha256:6f377cb1ea90cb6ab5ed62047dc647711ff41caf8b8ed5907fa09d1638b6d345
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
duration_s: 203
---
**blocked** — le cycle central d’une règle nouvelle contient deux transitions contradictoires. Reviewer effectif : Codex, reviewer délégué, sans sous-agent.

## Métier

1. **Sévérité : blocker**

   - **Preuve :** le cycle spécialisé fait passer le livrable de `knowledge_proposes` à `knowledge_applies` pendant le développement, lorsque la référence est encore `planned` (`.ai/workflows/business-knowledge.md:499-500`). Plus loin, le cycle général affirme qu’une référence nouvelle suit le même cycle que les autres propositions et que le lien change seulement lors de sa publication (`.ai/workflows/business-knowledge.md:545-554`). Le miroir reproduit cette contradiction (`template/.ai/workflows/business-knowledge.md.jinja:499-500,545-554`). La fiche déjà livrée impose pourtant la première séquence : validation, passage à `planned`, puis `knowledge_applies` avant la vérification et la publication (`.docs/features/workflow/knowledge-rule-planned-then-verified.md:62-67,214-218`).
   - **Impact :** selon la section suivie, un agent conserve `knowledge_proposes` jusqu’à la publication ou le remplace dès le développement. Le premier chemin peut bloquer à tort `feature-done`, qui exige de traiter toute proposition ouverte, et rend le parcours central non déterministe.
   - **Correction attendue :** exclure explicitement les règles nouvelles validées avant leur code du cycle général, ou retirer la phrase qui les rattache à la publication. Le guide et son miroir doivent indiquer une seule transition : `planned` puis `knowledge_applies` au développement.
   - **Validation :** compléter `tests/unit/test-business-knowledge-pointers.sh` pour contrôler cette transition et empêcher le retour de la formulation contradictoire, puis exécuter ce test ainsi que `tests/unit/test-knowledge-rule-lifecycle.sh`.

## Vérifications

`git diff --cached --check` et l’analyse syntaxique du test shell indexé passent. Les tests fonctionnels et `review-delta.sh` n’ont pas pu s’exécuter : leur création de fichiers temporaires est refusée par l’environnement en lecture seule. L’état Git final est inchangé.

Sources : fiches `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-planned-then-verified` ; guide métier et miroir ; test `test-business-knowledge-pointers.sh` ; différences Git indexées ciblées ; commandes `git diff --cached --check`, `bash -n` et `git status --short`.

VERDICT: blocked