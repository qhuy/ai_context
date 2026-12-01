---
delta: sha256:281290d49acc57e1bf64c79ba5844b4eea8782f21a23c6fbd92e6df591627682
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
duration_s: 185
previous_delta: sha256:de4bf2e59b215249a441ef064c756110d0f7c3d3f7e0a03be3fdb92778f2a008
---
**Décision : blocked.** La règle de placement reste ambiguë dans plusieurs passages, et le cas d’une règle créée avant son code n’a aucun dépôt canonique vérifiable.

Reviewer effectif : Codex, reviewer délégué en lecture seule. Niveau `risky` maintenu pour cette revue de vérification. Aucun sous-agent lancé.

## Vérification des constats précédents

### P1 — non levé

- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le guide place désormais la référence dans le dépôt qui porte le code (`.ai/workflows/business-knowledge.md:125`, `:362-370`), mais sa procédure générale demande encore une « fiche `reference` du projet » (`.ai/workflows/business-knowledge.md:50-56`). Le résumé général conserve également cette formulation (`.ai/workflows/business-knowledge.md:13`). Le test refuse seulement deux anciennes phrases exactes et ne détecte pas cette consigne non qualifiée (`tests/unit/test-business-knowledge-pointers.sh:152-157`).
- **Impact :** dans un projet consommateur dont la règle est codée ailleurs, un agent peut encore créer la référence dans le dépôt courant tandis qu’un autre suit la nouvelle section et la crée dans le dépôt du code. Deux sources de vérité restent donc possibles.
- **Correction attendue :** aligner les passages généraux, le miroir et la fiche sur « dépôt dont le code porte la règle ». Le test doit refuser toute consigne non qualifiée de type « fiche `reference` du projet » dans les sections opératoires.
- **Validation :** rechercher toutes les formulations de placement, exécuter le test ciblé et vérifier un scénario où la fiche consommatrice et le code se trouvent dans deux dépôts distincts.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche choisit désormais le dépôt dont le code produit le résultat observable et précise que le contrôle seulement redondant reste une citation (`.docs/features/workflow/knowledge-business-rule-links.md:237-249`). Le guide et son miroir portent le même critère (`.ai/workflows/business-knowledge.md:368-370`). Le test l’exige (`tests/unit/test-business-knowledge-pointers.sh:156-157`).
- **Impact :** le manque signalé pour le cas de plusieurs dépôts est corrigé.
- **Correction attendue :** aucune correction supplémentaire pour ce constat précis.
- **Validation :** le scénario C#/SQL est décrit dans la fiche et les assertions correspondantes ont été atteintes sans échec avant l’arrêt ultérieur du test sur `mktemp`.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes de retour du contrôle des copies doivent commander explicitement la poursuite ou l’arrêt.
- **Preuve :** le plan autorise seulement les codes 0 et 2, puis interdit explicitement de poursuivre après les codes 1 et 3 (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`). Cela correspond au contrat du guide (`.ai/workflows/business-knowledge.md:807-816`).
- **Impact :** le plan ne permet plus de déclarer la référence applicable après une erreur technique.
- **Correction attendue :** aucune correction supplémentaire pour ce constat.
- **Validation :** vérifier lors de la campagne réelle que seuls 0 et 2 permettent de poursuivre, conformément au critère désormais écrit.

## Nouveau constat bloquant

### N1 — le placement d’une règle créée avant son code reste indéterminé

- **Classement :** manqué au premier passage.
- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le nouveau principe choisit le dépôt dont le code porte la règle (`.ai/workflows/business-knowledge.md:125-128`). Pourtant, le même guide impose de créer et valider une règle nouvelle avant son code (`.ai/workflows/business-knowledge.md:59-62`) et décrit explicitement une règle qu’aucun code n’applique encore (`.ai/workflows/business-knowledge.md:456-469`). La fiche promet aussi cette création anticipée sans définir le dépôt à utiliser (`.docs/features/workflow/knowledge-business-rule-links.md:229-236`). Le choix est **non vérifiable depuis la doc feature**.
- **Impact :** avant toute implémentation, deux équipes peuvent choisir respectivement le dépôt consommateur et le futur dépôt d’implémentation. Le doublon que la règle cherche à empêcher peut donc apparaître dès le cadrage.
- **Correction attendue :** définir dans la fiche et le guide un critère déterministe pour une règle sans code : dépôt d’implémentation déjà désigné, règle de repli explicite, ou arrêt du cadrage tant que ce dépôt n’est pas décidé.
- **Validation :** ajouter un scénario avec une règle nouvelle, aucun code existant et deux dépôts candidats ; le scénario doit produire un seul emplacement ou un blocage explicite.

## Standards

### N2 — le delta échoue au contrôle des espaces finaux

- **Sévérité :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs `base` et `head` du rapport ajouté contiennent un espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`). `git diff --cached --check` échoue sur ces deux lignes.
- **Impact :** le contrôle déterministe du delta reste rouge.
- **Correction attendue :** retirer les deux espaces finaux.
- **Validation :** relancer `git diff --cached --check`.

## Vérifications

- `git diff --cached --check` échoue sur les deux espaces finaux ci-dessus.
- La syntaxe du script indexé passe avec `bash -n`.
- `tests/unit/test-business-knowledge-pointers.sh` atteint les nouvelles assertions sans échec, puis s’arrête à sa première création temporaire, ligne 196, interdite par le bac à sable. Le test complet n’a donc pas de résultat.
- `review-delta.sh --staged`, `review-level.sh --staged` et le routage des fiches par chemin ne peuvent pas fonctionner dans cet environnement pour la même raison.
- L’état Git est resté inchangé : sept fichiers indexés. Lecture terminée, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; plan de validation ; rapport précédent ; test des renvois ; commandes Git ciblées, recherches `git grep`, `bash -n`, test ciblé et `git diff --cached --check`.

VERDICT: blocked