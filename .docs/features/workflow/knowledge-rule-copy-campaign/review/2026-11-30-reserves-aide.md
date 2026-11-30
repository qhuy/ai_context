---
delta: sha256:2f83870641d6a05c2ee41d2391cd31b4483cbde21c83c25cc8b328369a133fcc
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
duration_s: 245
---
**Décision : blocked.** La barrière centrale autorise une reprise depuis une référence encore brouillon.

## Métier

### 1. Référence brouillon acceptée pour remplacer une copie

- **Sévérité :** blocker
- **Preuve :** `.ai/scripts/knowledge.sh:1973-1976` accepte tout statut de fiche sauf `deprecated` et `archived`. `.ai/scripts/knowledge.sh:1883-1888` décide ensuite que la référence est vérifiée sans examiner son statut. Pour le hub, `.ai/scripts/knowledge.sh:1893-1898` ne vérifie également que la fraîcheur. Pourtant, une règle brouillon n’est pas applicable (`.docs/features/workflow/knowledge-business-rule-links.md:186-189`) et `check-links` signale explicitement `applies_draft` (`.ai/scripts/knowledge.sh:1076-1088`).
- **Impact :** `copies --check` peut rendre le code 0 ou 2 pour une référence `draft` munie d’un rapport valide, ou pour une règle de hub `draft` marquée fraîche. La campagne peut alors supprimer le texte local et poser `knowledge_applies` vers une règle non applicable. Cela contredit la garantie centrale de reprise sûre.
- **Correction attendue :** intégrer l’applicabilité au contrôle préalable. Une fiche doit avoir un statut permettant son application, et une règle du hub doit être `published`. Sinon, rendre le code 3 avec un problème explicite, sans consigne de remplacement.
- **Validation :** ajouter deux cas négatifs dans `tests/unit/test-knowledge-copy-campaign.sh` : une fiche `draft` avec rapport valide et une règle du hub `draft` avec fraîcheur vérifiée. Les deux doivent rendre le code 3. Conserver les codes 0 et 2 pour leurs équivalents actifs ou publiés.

## Standards

### 2. Le contrat figé du corpus décrit encore l’ancien comportement

- **Sévérité :** minor
- **Preuve :** `tests/fixtures/knowledge-copies-corpus.sh:107-113` affirme que la copie divergente reste intacte, et `tests/fixtures/knowledge-copies-corpus.sh:145-147` annonce encore deux divergences après campagne. Le nouveau contrat remplace désormais la copie que le code contredit (`.docs/features/workflow/knowledge-rule-copy-campaign.md:183-192`).
- **Impact :** le commentaire qui sert d’oracle au corpus contredit le test staged et peut conduire une prochaine modification à restaurer l’ancien comportement.
- **Correction attendue :** mettre à jour le contrat commenté du corpus avec le code 3, la vérification préalable de la référence et les trois issues actuelles de la campagne.
- **Validation :** relire ensemble le commentaire du corpus et les scénarios de `tests/unit/test-knowledge-copy-campaign.sh`, puis rechercher les formulations obsolètes « ne touche ni revente » et « divergences en attente ».

Vérifications effectuées : syntaxe Bash valide, `git diff --cached --check` sans erreur et ShellCheck sans avertissement bloquant. Les tests fonctionnels n’ont pas pu être exécutés, car le bac à sable interdit leurs fichiers temporaires. Aucun sous-agent ni autre IA n’a été lancé.

Sources : fiches `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-business-rule-links` et `core/aic-shell-knowledge-reference-review` ; code et tests staged cités ci-dessus ; commandes `git diff --cached` ciblées, `bash -n`, `shellcheck` et `git diff --cached --check`.

VERDICT: blocked