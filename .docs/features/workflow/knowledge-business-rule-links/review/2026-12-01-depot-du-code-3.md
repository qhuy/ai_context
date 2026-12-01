---
delta: sha256:02c7765897fc2a0511e8333f8e723e70d4033f60cd8f9a8fd15c866b72f72045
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
duration_s: 182
previous_delta: sha256:281290d49acc57e1bf64c79ba5844b4eea8782f21a23c6fbd92e6df591627682
---
**Décision : blocked.** Le dépôt canonique d’une règle reste contradictoire dans les documents indexés. Une procédure active permet encore de recréer la référence dans chaque projet consommateur.

Reviewer effectif : Codex, reviewer délégué en lecture seule. Niveau `risky` maintenu. Aucun sous-agent lancé.

Contexte chargé : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-planned-then-verified` ; guide métier, miroir, plan de validation et tests du delta.

## Vérification des constats précédents

### P1 — non levé

- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche indexée conserve « fiche de référence du projet » dans sa description et « fiche `reference` du projet » dans ses décisions (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:215-221`), puis impose le dépôt du code quelques lignes plus loin (`:237-254`). Le guide conserve aussi l’exemple « fiche `reference` de ce projet » sans condition sur l’emplacement du code (`.ai/workflows/business-knowledge.md:927-933`). Le test refuse seulement deux formulations exactes et ne contrôle pas ces variantes ni le placement décrit par la fiche (`tests/unit/test-business-knowledge-pointers.sh:152-170`).
- **Impact :** un agent peut encore choisir le dépôt consommateur alors que le code vit ailleurs. Le comportement central est **non vérifiable depuis la doc feature**, et deux références concurrentes restent possibles.
- **Correction attendue :** aligner la description, la décision historique encore normative et l’exemple sur le dépôt du code. Étendre le test au guide, à son miroir et à la fiche, sans dépendre de deux phrases exactes.
- **Validation :** vérifier un scénario où les livrables sont dans un même projet mais où le code de la règle se trouve dans un autre dépôt ; une seule référence, dans le dépôt du code, doit être obtenue.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche choisit le dépôt qui produit le résultat observable et traite le contrôle redondant comme une citation (`.docs/features/workflow/knowledge-business-rule-links.md:242-246`). Le guide porte le même critère (`.ai/workflows/business-knowledge.md:369-372`) et le test l’exige (`tests/unit/test-business-knowledge-pointers.sh:156-157`).
- **Impact :** le cas où plusieurs dépôts participent à la règle est désormais déterministe.
- **Correction attendue :** aucune pour ce constat précis.
- **Validation :** l’assertion ciblée a été franchie avant l’arrêt ultérieur du test sur `mktemp`.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt.
- **Preuve :** le plan n’autorise que les codes 0 et 2, puis interdit toute modification après les codes 1 et 3 (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`). Le guide définit les mêmes issues (`.ai/workflows/business-knowledge.md:812-821`).
- **Impact :** une erreur technique ne peut plus être acceptée comme preuve que la référence est applicable.
- **Correction attendue :** aucune.
- **Validation :** vérifier ces quatre codes pendant la campagne réelle.

### P4 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** pour une règle sans code, la fiche exige désormais le dépôt qui la codera et arrête le cadrage tant qu’il n’est pas décidé (`.docs/features/workflow/knowledge-business-rule-links.md:247-254`). Le guide porte la même règle (`.ai/workflows/business-knowledge.md:466-472`) et le test l’exige (`tests/unit/test-business-knowledge-pointers.sh:158-159`).
- **Impact :** la référence ne peut plus être placée arbitrairement avant l’implémentation.
- **Correction attendue :** aucune pour ce cas.
- **Validation :** l’assertion ciblée a été franchie avant l’arrêt du test sur `mktemp`.

### P5 — levé

- **Sévérité initiale :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs `base` et `head` ne portent plus d’espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`). `git diff --cached --check` passe.
- **Impact :** le contrôle déterministe des espaces est revenu au vert.
- **Correction attendue :** aucune.
- **Validation :** `git diff --cached --check`.

## Nouveau constat bloquant

### N1 — la procédure de rapatriement recrée encore une référence par projet

- **Classement :** manqué au premier passage.
- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la procédure demande de recréer la référence dans le projet, de remplacer le lien inter-dépôts par un lien local, puis permet à chaque autre projet de la rapatrier à son tour (`.ai/workflows/business-knowledge.md:497-520`, miroir `template/.ai/workflows/business-knowledge.md.jinja:497-520`). La fiche active propriétaire de cette procédure impose également que chaque projet possède ses références et décrive ce rapatriement (`.docs/features/workflow/knowledge-reference-extraction.md:4-13`, `:64-80`, `:250-280`). Cela contredit le dépôt unique du code défini par le delta (`.ai/workflows/business-knowledge.md:363-372`). Le comportement est **non vérifiable depuis la doc feature**.
- **Impact :** un projet consommateur peut copier la référence canonique localement et préparer le retrait de celle qui reste adossée au code. Plusieurs sources de vérité ou la dépréciation de la bonne source redeviennent possibles.
- **Correction attendue :** réserver le rapatriement au cas où le code canonique est déjà dans le projet cible ou y est réellement transféré. Sinon, conserver le lien inter-dépôts. Mettre à jour la fiche `workflow/knowledge-reference-extraction` et couvrir cette précondition dans le test.
- **Validation :** tester deux scénarios : code maintenu dans le dépôt distant, donc lien conservé sans copie ; code transféré, donc migration unique et dépréciation de l’ancienne référence seulement après transfert complet.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le test ciblé franchit les nouvelles assertions, puis s’arrête à sa première création temporaire : `mktemp` est interdit par le bac à sable. Aucun résultat complet n’est donc disponible.
- `review-delta.sh --staged`, `review-level.sh --staged` et le routage automatique des fiches ne peuvent pas fonctionner pour la même raison.
- L’état Git reste inchangé avec huit fichiers indexés. **Lecture terminée**, sans modification durable.

Sources : delta indexé ciblé ; fiches feature citées ; guide métier et miroir ; rapports de revue précédents ; plan de validation ; test shell ; commandes `git status --short`, `git diff --cached --check`, `bash -n`, test ciblé, recherches `rg` et lectures `git show`.

VERDICT: blocked