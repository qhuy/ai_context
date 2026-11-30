---
delta: sha256:a1c56688bd3c2dc76bbc03fbec465eae86da6c9615e31e476e340f54d58714fb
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
duration_s: 190
---
**Décision : blocked.** Le parcours annoncé comme entièrement automatisé exige en réalité une signature humaine.

Reviewer effectif : Codex. Aucun sous-agent lancé.

## Métier

### 1. Une référence publiée sans relecture humaine ne permet plus de lancer la campagne

- **Sévérité :** blocker.
- **Preuve :** la fiche d’extraction autorise une référence active sans signature humaine et promet ensuite une campagne sans intervention humaine (`.docs/features/workflow/knowledge-reference-extraction.md:91-116,252-257`). À l’inverse, le nouveau contrat exige une relecture signée (`.docs/features/workflow/knowledge-rule-copy-campaign.md:240-247`). Le code impose effectivement `reviewed == true` et ajoute `review_missing` même lorsqu’une relecture croisée valide existe (`.ai/scripts/knowledge.sh:1866-1880`).
- **Impact :** toute référence locale ou voisine publiée avec une relecture croisée, mais sans signature métier, reçoit le code 3. La reprise des copies est donc bloquée. Le comportement central est **non vérifiable depuis la doc feature**, puisque deux fiches actives prescrivent des parcours opposés.
- **Correction attendue :** considérer une référence comme vérifiée lorsqu’elle possède soit une signature métier valide, soit une relecture croisée valide avec les garde-fous documentés, puis aligner le contrat de la campagne. Si la signature humaine est désormais obligatoire, retirer explicitement la promesse de campagne sans humain de la fiche d’extraction et du guide.
- **Validation :** ajouter un scénario avec une référence locale publiée non relue, munie d’une relecture croisée valide, et vérifier que les codes 0 et 2 restent accessibles. Ajouter le même scénario négatif avec une relecture croisée absente ou invalide, qui doit rendre le code 3.

## Vérifications

`git diff --cached --check` et la vérification de syntaxe Bash passent. ShellCheck ne rapporte aucune erreur bloquante. Les tests dynamiques et `review-delta.sh` n’ont pas pu être exécutés, car le bac à sable interdit la création de leurs fichiers temporaires. Lecture terminée sans modification du dépôt.

Contexte chargé : contrat de revue applicative, socle commun, smells, modules métier et documentation, quality gate, fiches directement concernées et delta staged ciblé. Aucun module technique supplémentaire ne correspond aux fichiers Shell et Markdown touchés.

Sources : `.ai/index.md`, `.ai/review/application-review.md`, `.ai/review/common.md`, `.ai/review/smells.md`, `.ai/review/business.md`, `.ai/review/documentation.md`, fiches citées, code staged cité, `git status --short`, diffs staged ciblés, `git diff --cached --check`, `bash -n`, `shellcheck`.

VERDICT: blocked