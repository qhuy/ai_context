---
delta: sha256:92fdf2b8876da7f1a8dd1b59bc8307bfda866ac52a56ba9add08170bfa5e1d1b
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
**blocked** — le cycle d’une règle nouvelle crée une impasse entre clôture, commit et mise en production.

Contexte chargé : fiche `workflow/knowledge-business-rule-links`, guide métier, workflows de cadrage, planification et clôture, modules de revue commun, smells, métier et documentation. Aucun sous-agent lancé.

## Métier

### 1. Cycle de publication impossible

- **Sévérité :** blocker
- **Preuve :** le guide impose d’attendre la mise en production pour publier la référence (`.ai/workflows/business-knowledge.md:437-445`). Pourtant, le cycle générique exige cette publication dès `feature-done` (`.ai/workflows/business-knowledge.md:477-491`), et `feature-done` précède le commit tout en refusant de continuer tant que cette étape manque (`.ai/workflows/feature-done.md:7`, `.ai/workflows/feature-done.md:28`).
- **Impact :** la feature ne peut pas être clôturée ni commitée avant une production qui nécessite elle-même ce commit. Le comportement central est également **non vérifiable depuis la doc feature** : sa validation ne décrit aucun scénario couvrant les états avant et après déploiement (`.docs/features/workflow/knowledge-business-rule-links.md:347-378`).
- **Correction attendue :** créer une branche explicite pour les règles nouvelles. `feature-done` doit accepter une référence validée encore en brouillon avec `knowledge_proposes`, puis une tâche post-déploiement doit vérifier et publier la référence avant de passer le lien à `knowledge_applies`.
- **Validation :** couvrir la séquence complète : brouillon validé, clôture du livrable, commit, déploiement, vérification contre la production, publication, puis passage à `knowledge_applies`.

## Standards

### 2. La transition post-déploiement franchit deux scopes sans relais

- **Sévérité :** blocker
- **Preuve :** un relais est prévu entre la création de la référence et celle du livrable (`.ai/workflows/business-knowledge.md:430-436`). Après production, l’étape suivante modifie à nouveau la référence puis le lien porté par le livrable, sans nouveau relais (`.ai/workflows/business-knowledge.md:437-441`). Le cycle demande même ces deux modifications dans le même changement (`.ai/workflows/business-knowledge.md:482-486`), contrairement à l’invariant d’un scope primaire par tâche (`.ai/index.md:18-20`).
- **Impact :** l’agent doit soit modifier les scopes `reference` et livrable sous une seule autorisation, soit interrompre la procédure faute de transition conforme.
- **Correction attendue :** définir des tâches séparées et confirmées après déploiement : relais vers `reference` pour vérifier et publier, puis relais vers le scope du livrable pour remplacer `knowledge_proposes` par `knowledge_applies`.
- **Validation :** simuler un parcours `reference → livrable → reference → livrable` et vérifier qu’aucune écriture dans le scope suivant ne précède la confirmation du relais.

### 3. La provenance d’une preuve de revue se contredit

- **Sévérité :** major
- **Preuve :** le rapport déclare `crossed: yes` (`.docs/features/workflow/knowledge-business-rule-links/review/2026-11-30-p1retire.md:10`), puis se présente comme une revue déléguée non croisée (`.docs/features/workflow/knowledge-business-rule-links/review/2026-11-30-p1retire.md:32`). La fiche la qualifie pourtant de revue croisée (`.docs/features/workflow/knowledge-business-rule-links.md:464`).
- **Impact :** un lecteur ne peut pas déterminer si la preuve satisfait réellement l’exigence de relecture croisée pour un delta risqué.
- **Correction attendue :** régénérer la preuve avec une provenance cohérente, ou corriger les citations durables pour ne plus la présenter comme croisée tant que la provenance n’est pas établie.
- **Validation :** vérifier l’accord entre `crossed`, le reviewer effectif et la restitution du rapport.

### 4. Les rapports ajoutés échouent au contrôle des espaces

- **Sévérité :** minor
- **Preuve :** les lignes `base:` et `head:` portent un espace final dans les neuf rapports ajoutés, par exemple `.docs/features/workflow/knowledge-business-rule-links/review/2026-11-29-29a82c2b.md:3-4` et `.docs/features/workflow/knowledge-business-rule-links/review/2026-11-30-procedure.md:3-4`. La commande `git diff --cached --check` les signale.
- **Impact :** le delta échoue à un contrôle standard de propreté.
- **Correction attendue :** retirer les espaces finaux de ces dix-huit lignes.
- **Validation :** relancer `git diff --cached --check` et obtenir une sortie vide avec un code nul.

L’analyse syntaxique de `tests/unit/test-business-knowledge-pointers.sh` passe. Le test complet et les rapports automatisés n’ont pas pu être exécutés, car leur création de fichiers temporaires est interdite dans cet environnement en lecture seule.

Sources : `.ai/index.md`, fiche et worklog `workflow/knowledge-business-rule-links`, guide métier, workflows `feature-done`, `dev-plan`, `aic-frame` et `aic-pilot`, test ciblé ; commandes `git status --short`, diffs staged ciblés, `git diff --cached --check` et `bash -n`. Lecture terminée, sans modification du dépôt.

VERDICT: blocked