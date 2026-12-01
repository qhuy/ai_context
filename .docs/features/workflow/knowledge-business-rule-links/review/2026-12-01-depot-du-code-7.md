---
delta: sha256:ffe7ab998e27e4e9a99e7fa62c8332452762161f50c4d52afbb4d284b525f3af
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
duration_s: 169
previous_delta: sha256:449880f0e2b4a175f8dfec574a54f329e87010d3eaa7693b3679e78f81626fef
---
**Décision : blocked.** Le bloquant précédent sur la vérification des règles codées dans plusieurs dépôts reste ouvert : la documentation exige de vérifier chaque implémentation, mais le contrôle de campagne accepte encore une preuve libre non vide.

Reviewer effectif : Codex, en lecture seule, sans sous-agent. Niveau `risky` maintenu.

## Vérification des constats précédents

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la description et la décision désignent le dépôt dont le code porte la règle (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:216-222`).
- **Impact :** les passages concernés ne dirigent plus vers le dépôt consommateur.
- **Correction attendue :** aucune.
- **Validation :** les assertions documentaires correspondantes sont atteintes avant l’échec environnemental du test complet.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le dépôt retenu produit le résultat observable ; le contrôle redondant est seulement cité (`.docs/features/workflow/knowledge-business-rule-links.md:238-247`, `.ai/workflows/business-knowledge.md:377-380`).
- **Impact :** le cas où plusieurs dépôts participent à une décision devient déterministe.
- **Correction attendue :** aucune.
- **Validation :** le test exige ce critère (`tests/unit/test-business-knowledge-pointers.sh:163-164`) ; le scénario réel C#/SQL reste à exercer.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt.
- **Preuve :** seuls les codes 0 et 2 permettent de poursuivre ; les codes 1 et 3 interdisent toute modification (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`).
- **Impact :** une erreur technique ne peut plus être acceptée comme preuve d’applicabilité.
- **Correction attendue :** aucune.
- **Validation :** les quatre codes restent à exercer pendant la campagne réelle.

### P4 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** une règle sans code est créée dans le dépôt qui la codera ; le cadrage s’arrête tant que ce dépôt n’est pas décidé (`.docs/features/workflow/knowledge-business-rule-links.md:257-260`, `.ai/workflows/business-knowledge.md:474-480`).
- **Impact :** la référence ne peut plus être rangée arbitrairement avant l’implémentation.
- **Correction attendue :** aucune.
- **Validation :** le test exige ces deux conditions (`tests/unit/test-business-knowledge-pointers.sh:165-166`).

### P5 — levé

- **Sévérité initiale :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs concernés n’ont plus d’espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`).
- **Impact :** le contrôle déterministe du format est vert.
- **Correction attendue :** aucune.
- **Validation :** `git diff --cached --check` rend 0.

### P6 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le rapatriement est une migration unique vers le dépôt du code ; les autres projets mettent uniquement leur lien à jour (`.docs/features/workflow/knowledge-reference-extraction.md:265-291`, `.ai/workflows/business-knowledge.md:505-530`).
- **Impact :** un dépôt consommateur n’est plus invité à dupliquer la référence.
- **Correction attendue :** aucune.
- **Validation :** les scénarios « code distant conservé » et « code transféré » restent à jouer.

### P7 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** l’exemple décrit maintenant deux implémentations séparées et cite leurs deux sources ; le contre-exemple place la référence dans le dépôt CRM (`.ai/workflows/business-knowledge.md:941-972`).
- **Impact :** l’exemple ne publie plus dans le hub une règle codée uniquement par le CRM.
- **Correction attendue :** aucune.
- **Validation :** l’assertion sur l’exemple est présente (`tests/unit/test-business-knowledge-pointers.sh:180-187`) et le guide correspond à son modèle après substitution.

### P8 — non levé

- **Sévérité :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas contrôlé uniformément.
- **Preuve :** le contrôle commun aux quatre documents ne recherche que deux variantes différentes (`tests/unit/test-business-knowledge-pointers.sh:153-158`). La formulation exacte « chaque projet porte ses propres références » n’est refusée qu’à l’intérieur de la boucle du guide et de son modèle (`:174-176`), pas dans les fiches. Sa citation historique existe d’ailleurs dans la fiche d’extraction (`.docs/features/workflow/knowledge-reference-extraction.md:173-179`), ce qui impose de distinguer historique et sections normatives.
- **Impact :** l’ancienne consigne peut être réintroduite dans l’objectif ou le contrat d’une fiche sans faire échouer cette protection.
- **Correction attendue :** contrôler explicitement cette formulation dans les sections normatives de chaque document, tout en autorisant sa citation historique.
- **Validation :** injecter la phrase dans une section normative de chaque document contrôlé et vérifier que le test échoue.

### P9 — non levé

Ancien constat N1 de la revue précédente.

- **Sévérité :** blocker.
- **Famille récurrente :** une source de vérité n’est pas vérifiée uniformément lorsque plusieurs dépôts portent la règle.
- **Preuve :** le nouveau contrat exige bien une source et une vérification par dépôt, puis impose le statut `draft` en cas de divergence (`.ai/workflows/business-knowledge.md:153-158`, `.docs/features/workflow/knowledge-business-rule-links.md:252-256`). Cependant, le contrôle réellement utilisé par la campagne considère une règle du hub vérifiée dès qu’elle est `published`, que son statut de fraîcheur vaut `verified` et que sa preuve est non vide ; il ne consulte jamais `source_refs` (`.ai/scripts/knowledge.sh:1896-1905`). La publication exige seulement une source quelconque et une preuve quelconque (`.ai/scripts/knowledge.sh:1391-1407`). Le nouveau test vérifie uniquement la présence de phrases dans le guide (`tests/unit/test-business-knowledge-pointers.sh:177-179`).
- **Impact :** une règle comportant deux sources peut toujours être déclarée applicable après la seule vérification du CRM. La campagne peut ensuite remplacer les documents du front sans que son implémentation ait été vérifiée.
- **Correction attendue :** représenter une preuve vérifiable pour chaque `source_ref`, faire refuser par la publication et par `copies --check` toute source sans preuve ou toute divergence ouverte, puis aligner l’aide et les tests fonctionnels.
- **Validation :** tester deux sources avec seulement une preuve, deux implémentations identiques toutes deux vérifiées, puis deux implémentations divergentes. Seul le deuxième scénario doit permettre la campagne.

Aucun nouveau bloquant distinct n’a été trouvé : le bloquant courant est P9, toujours ouvert, sans baisse de sévérité.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le test complet atteint ensuite `mktemp` et échoue, car le bac à sable interdit les fichiers temporaires ; aucun résultat complet n’est disponible.
- Le guide et son modèle ont la même empreinte après substitution de `{{ docs_root }}`.
- `review-delta.sh`, `review-level.sh` et le routage automatique des fiches échouent également faute de fichiers temporaires ; ces échecs ne constituent pas une validation.
- L’état final comporte treize fichiers indexés et aucun changement non indexé. **Lecture terminée**, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-rule-copy-campaign` et `core/knowledge-source-contract` ; guide métier et modèle ; contrôle de campagne `.ai/scripts/knowledge.sh` ; plan de validation ; six rapports indexés ; tests shell ; commandes Git ciblées, contrôle de syntaxe, test ciblé et comparaison d’empreintes.

VERDICT: blocked