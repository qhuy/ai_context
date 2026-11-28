---
delta: sha256:97b4d23e2e7e57483b41a5cb6a40352886ea521ee453093d4e915d3f0ae158b8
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
previous_delta: sha256:50410492fd24e0e0023aee1e957fb593bf648b0ddd9a45e69c07383560374450
---
**Go avec réserves.** Les sept constats précédents restent levés. La relecture du delta entier révèle un nouveau constat majeur non bloquant. Aucun nouveau `blocker` n’est prouvé.

## Vérification des constats précédents

- **P1 — levé, major.** L’ouverture de PR fournit les cinq variables requises et un titre préfixé dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:52`. Aucun correctif supplémentaire n’est attendu. La validation consignée contrôle chaque variable. **famille récurrente : les scénarios d’ouverture de PR doivent décrire toutes leurs entrées.**

- **P2 — levé, major.** Les empreintes initiales, les copies jetables et la vérification finale figurent dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:33-51`. Les projets réels restent en lecture seule. Aucun correctif supplémentaire n’est attendu. **famille récurrente : la frontière de lecture seule doit être explicite et vérifiable.**

- **P3 — levé, major.** L’utilisation de `--open=` est explicitement historique dans `.docs/features/workflow/aic-dev-chantier-autonome.md:389-392` et refusée dans le contrat courant aux lignes 554 et 774. Aucun correctif supplémentaire n’est attendu. **famille récurrente : la fiche canonique ne doit pas conserver de procédure contradictoire.**

- **P4 — levé, major.** V5 impose les seuils de cinq et trente secondes et précise qu’un dépassement empêche le vert dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:59`. Les mesures consignées respectent ces limites. **famille récurrente : un niveau ne peut être déclaré vert sans critère objectif.**

- **P5 — levé, minor.** Les champs `base:` et `head:` ne portent plus d’espace final dans `.docs/features/workflow/knowledge-rule-copy-campaign/review/2026-11-28-plans-validation.md:3-4` et `plans-validation-passage-2.md:3-4`. `git diff --cached --check` réussit. **famille récurrente : les preuves de revue doivent passer le contrôle de formatage.**

- **P6 — levé, major.** V7b cible la fiche, impose `--staged --require-delta` et couvre l’index vide ainsi que la preuve étrangère dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:51`. Aucun faux vert décrit précédemment ne subsiste. **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

- **P7 — levé, major.** La procédure copie `.copier-answers.yml`, crée un commit propre, exige un `copier update` réussi et recrée `.ai/neighbors.local` vers la copie voisine dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:39-48`. Aucun correctif supplémentaire n’est attendu. **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

## Standards

### N1. Le plan automatisé omet le test de la correction principale

- **Sévérité :** major.
- **Preuve :** la commande du niveau automatisé ne contient pas `tests/unit/test-knowledge-large-index.sh` dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:18`. La section canonique de validation l’omet également aux lignes 218-227 de la fiche. Pourtant, le défaut corrigé et ce test sont cités dans le même plan aux lignes 64-73, et le test exerce précisément les gros index, les grosses sorties et le préfiltre dans `tests/unit/test-knowledge-large-index.sh:62-86`.
- **Impact :** un opérateur peut déclarer le niveau automatisé vert sans exécuter l’unique test ciblé contre l’arrêt en code 126 et les pertes introduites par le préfiltre.
- **Correction attendue :** ajouter ce test à la commande et au tableau du niveau 1, puis le citer dans la section `Validation` de la fiche canonique.
- **Validation :** exécuter la commande corrigée et vérifier une ligne de succès pour `test-knowledge-large-index`, puis `UNIT_TESTS: ok total=7 passed=7 failed=0`.
- **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et contre-preuves empêchant un faux vert.**

Le code et son miroir sont identiques. `bash -n`, `shellcheck -S error` et `git diff --cached --check` réussissent. Les tests dynamiques n’ont pas été rejoués, car ce bac à sable en lecture seule interdit les dossiers temporaires nécessaires.

Reviewer effectif : Codex, reviewer délégué, sans délégation. Niveau attendu : `risky`, car le script couvert modifie un contrat déclaré par la fiche `workflow/knowledge-rule-copy-campaign`.

État : **Lecture terminée**.

Sources : fiches `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-business-rule-links` et `workflow/aic-dev-chantier-autonome` avec leurs plans ; contrats de revue `application-review.md`, `common.md`, `smells.md`, `business.md` et `documentation.md` ; `.ai/scripts/knowledge.sh`, son miroir et `tests/unit/test-knowledge-large-index.sh` ; différences staged ciblées, état Git, contrôle de formatage, analyse ShellCheck et contrôles de syntaxe.

VERDICT: go avec réserves