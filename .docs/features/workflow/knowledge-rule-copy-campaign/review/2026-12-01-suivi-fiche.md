---
delta: sha256:7da2dff960eeaa92dfb5e50fa5bb98627a7cc97222bf066722aab41b8e87161c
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
duration_s: 232
---
**Décision : go avec réserves.** Aucun défaut fonctionnel ou documentaire exploitable n’a été trouvé. Niveau retenu manuellement : risqué, car le delta modifie une règle métier et le contrat public de `knowledge copies --check`. Reviewer effectif : Codex, sans autre IA.

### Standards

- **Sévérité :** note.
- **Preuve :** les tests ciblés créent un dossier temporaire (`tests/unit/test-knowledge-copy-campaign.sh:23-26`). Le calcul du niveau et `review-delta.sh --staged` ont échoué avec `tmp-indisponible` dans le bac à sable.
- **Impact :** les tests dynamiques n’ont pas été rejoués indépendamment pendant cette revue. Aucun défaut n’est toutefois prouvé.
- **Correction attendue :** rejouer les tests ciblés dans un environnement autorisant les fichiers temporaires avant livraison.
- **Validation :** exécuter `tests/unit/test-knowledge-copy-campaign.sh` et `tests/unit/test-business-knowledge-pointers.sh`.

Les contrôles statiques passent : syntaxe Bash, `git diff --cached --check` et parité des quatre miroirs. ShellCheck ne remonte que des informations ou remarques de style.

Scope principal : workflow. La traversée vers core est explicitement tracée dans `.docs/features/core/aic-shell-knowledge-reference-review.worklog.md:2-4`.

Sources : fiche `workflow/knowledge-rule-copy-campaign` (`:120-135`, `:177-271`, `:293-316`) ; contrat core `core/aic-shell-knowledge-reference-review` (`:121-125`, `:246-253`) ; code `.ai/scripts/knowledge.sh:1798-2023` et `.ai/scripts/_knowledge-review.sh:195-204` ; guide `.ai/workflows/business-knowledge.md:753-862` ; commandes ciblées `git status --short`, `git diff --cached --name-status`, `bash -n`, ShellCheck et `git diff --cached --check`.

VERDICT: go avec réserves