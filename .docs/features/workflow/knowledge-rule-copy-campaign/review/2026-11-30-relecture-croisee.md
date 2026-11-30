---
delta: sha256:1f38cd3dd203f0d6b57f71d753dcd36689ea3a47bccc4c99c6a75dc23b65d2cd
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
duration_s: 171
---
**Décision : go avec réserves.** Deux incohérences documentaires restent. Aucun défaut métier bloquant n’est prouvé.

Contexte chargé : contrat de revue applicative, modules commun, conception, métier et documentation ; fiches directement concernées. Reviewer effectif : Codex, sans sous-agent. Niveau retenu : risqué.

## Standards

### 1. L’aide principale expose l’ancien contrat

- **Sévérité :** major
- **Preuve :** `.ai/scripts/knowledge.sh:44-50` ne mentionne que les codes 0, 2 et 1 et décrit une empreinte excluant seulement l’historique et les incohérences. L’implémentation ajoute le code 3 à `.ai/scripts/knowledge.sh:2004-2010` et exclut aussi « Copies remplacées » à `.ai/scripts/_knowledge-review.sh:193-204`.
- **Impact :** l’aide publique masque le blocage de sécurité d’une référence non vérifiée et donne une définition incomplète de l’empreinte.
- **Correction attendue :** documenter le code 3 et les trois sections exclues dans l’aide principale, puis propager au miroir.
- **Validation :** vérifier la sortie de `knowledge.sh --help` et ajouter une assertion couvrant ces deux contrats.

### 2. La dépendance envers le lecteur de relecture manque dans la fiche

- **Sévérité :** major
- **Preuve :** la commande charge cette capacité à `.ai/scripts/knowledge.sh:14-20` et l’exige pour vérifier les références à `.ai/scripts/knowledge.sh:1869-1878`. Pourtant, `.docs/features/workflow/knowledge-rule-copy-campaign.md:14-17` ne dépend pas de `core/aic-shell-knowledge-reference-review`.
- **Impact :** le maillage des features ne représente pas une dépendance d’exécution directe. Une reprise ou une analyse ciblée peut donc omettre le contrat central qui conditionne le code 3.
- **Correction attendue :** ajouter `core/aic-shell-knowledge-reference-review` à `depends_on`.
- **Validation :** relancer le contrôle structurel des features et vérifier la résolution de cette dépendance.

## Vérifications

La syntaxe Bash, ShellCheck, la parité des scripts avec leurs miroirs et `git diff --cached --check` sont verts. Les tests fonctionnels, le niveau automatique de revue et la cartographie automatique n’ont pas pu être exécutés : le bac à sable interdit leurs fichiers temporaires. Les 28 fichiers indexés sont restés inchangés.

Sources : `.ai/scripts/knowledge.sh`, `.ai/scripts/_knowledge-review.sh`, fiches `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-reference-extraction` et `core/aic-shell-knowledge-reference-review` ; commandes `git status --short`, `git diff --cached --check`, `bash -n`, ShellCheck, comparaisons des miroirs et recherches ciblées.

VERDICT: go avec réserves