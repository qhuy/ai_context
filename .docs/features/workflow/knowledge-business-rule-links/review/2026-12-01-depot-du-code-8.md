---
delta: sha256:a0d2fc42ec25e22f2e26bead1a8032dc144310e6747901e0239185b613c4d081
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
previous_delta: sha256:ffe7ab998e27e4e9a99e7fa62c8332452762161f50c4d52afbb4d284b525f3af
---
**Décision : blocked.** Le bloquant sur la vérification de chaque implémentation d’une règle multi-dépôts reste ouvert. Le delta documente désormais cette limite, mais ne la corrige pas.

Reviewer effectif : Codex, en lecture seule, sans sous-agent. Niveau `risky` maintenu.

## Vérification des constats précédents

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la description et les décisions désignent le dépôt dont le code porte la règle (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:216-222`).
- **Impact :** les passages concernés ne dirigent plus vers le dépôt consommateur.
- **Correction attendue :** aucune.
- **Validation :** les assertions documentaires passent avant l’échec environnemental du test complet.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le dépôt retenu est celui dont le code produit le résultat observable ; un contrôle redondant est seulement cité (`.docs/features/workflow/knowledge-business-rule-links.md:243-247`).
- **Impact :** le cas où plusieurs dépôts participent à une décision est déterministe.
- **Correction attendue :** aucune.
- **Validation :** le test exige ce critère (`tests/unit/test-business-knowledge-pointers.sh:171-172`) ; le scénario réel C#/SQL reste à exercer.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt.
- **Preuve :** seuls les codes 0 et 2 autorisent la poursuite ; les codes 1 et 3 interdisent toute modification (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`).
- **Impact :** une erreur technique ne peut plus être acceptée comme preuve d’applicabilité.
- **Correction attendue :** aucune.
- **Validation :** les quatre codes restent à exercer pendant la campagne réelle.

### P4 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** une règle sans code est créée dans le dépôt qui la codera et le cadrage s’arrête tant que celui-ci n’est pas décidé (`.docs/features/workflow/knowledge-business-rule-links.md:257-260`).
- **Impact :** la référence ne peut plus être rangée arbitrairement avant son implémentation.
- **Correction attendue :** aucune.
- **Validation :** le test contrôle les deux conditions (`tests/unit/test-business-knowledge-pointers.sh:173-174`).

### P5 — levé

- **Sévérité initiale :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs `base` et `head` ne portent plus d’espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`).
- **Impact :** le contrôle déterministe du format est vert.
- **Correction attendue :** aucune.
- **Validation :** `git diff --cached --check` rend 0.

### P6 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le rapatriement est une migration unique vers le dépôt du code ; les autres projets mettent uniquement leur lien à jour (`.docs/features/workflow/knowledge-reference-extraction.md:258-268`, `.ai/workflows/business-knowledge.md:505-530`).
- **Impact :** un dépôt consommateur n’est plus invité à dupliquer la référence.
- **Correction attendue :** aucune.
- **Validation :** les scénarios « code distant conservé » et « code transféré » restent à jouer.

### P7 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** l’exemple décrit deux implémentations séparées, cite leurs deux sources et place le contre-exemple dans le dépôt CRM (`.ai/workflows/business-knowledge.md:941-972`).
- **Impact :** l’exemple ne publie plus dans le hub une règle codée uniquement par le CRM.
- **Correction attendue :** aucune.
- **Validation :** le test contrôle le scénario et ses deux sources (`tests/unit/test-business-knowledge-pointers.sh:188-195`) ; le guide et son modèle ont la même empreinte après substitution.

### P8 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas contrôlé uniformément.
- **Preuve :** le test coupe désormais chaque fiche avant sa section historique et refuse explicitement « chaque projet porte ses propres références » ainsi que la variante avec « fiches de référence » (`tests/unit/test-business-knowledge-pointers.sh:159-166`).
- **Impact :** l’ancienne consigne ne peut plus être réintroduite dans une section normative sans échec.
- **Correction attendue :** aucune.
- **Validation :** les deux formulations ont été détectées par une sonde ; le test complet franchit ces assertions avant d’échouer sur sa première création de fichier temporaire.

### P9 — non levé

- **Sévérité :** blocker.
- **Famille récurrente :** une source de vérité n’est pas vérifiée uniformément lorsque plusieurs dépôts portent la règle.
- **Preuve :** le contrat exige une source et une vérification par dépôt (`.ai/workflows/business-knowledge.md:153-158`, `.docs/features/workflow/knowledge-business-rule-links.md:252-255`). Pourtant, la preuve reste une chaîne de texte unique alors que les sources forment une liste (`.ai/schema/knowledge.schema.json:65-82`, `:108-114`). La publication exige seulement une source quelconque et une preuve non vide (`.ai/scripts/knowledge.sh:1391-1407`). Le contrôle de campagne ne consulte jamais les sources et accepte seulement les trois critères `published`, `verified` et preuve non vide (`.ai/scripts/knowledge.sh:1896-1905`). Une sonde avec deux sources et la seule preuve « CRM vérifié seulement » produit `{"verified":true,"problems":[]}`. La fiche reconnaît elle-même que l’outil ne contrôle pas encore ce contrat (`.docs/features/workflow/knowledge-business-rule-links.md:438-444`).
- **Impact :** une règle portée par le CRM et le front peut être déclarée applicable après la seule vérification du CRM. La campagne peut ensuite remplacer les documents du front sans avoir vérifié son implémentation.
- **Correction attendue :** représenter une preuve vérifiable pour chaque source, puis faire refuser par la publication et par `copies --check` toute source sans preuve ou toute divergence ouverte. Aligner également l’aide et les tests fonctionnels.
- **Validation :** tester deux sources avec une seule preuve, deux implémentations identiques toutes deux vérifiées, puis deux implémentations divergentes. Seul le deuxième scénario doit autoriser la campagne.

Aucun nouveau bloquant distinct n’a été trouvé. La correction rend P9 explicite comme limite connue, mais ne le lève pas ; sa sévérité reste donc `blocker`.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le test ciblé franchit les nouvelles assertions, puis échoue sur `mktemp`, interdit par le bac à sable. Aucun résultat complet n’est disponible.
- Le guide et son modèle ont la même empreinte après substitution de `{{ docs_root }}`.
- `review-delta.sh`, `review-level.sh` et le routage automatique des fiches échouent faute de fichiers temporaires.
- L’état final comporte quatorze fichiers indexés et aucun changement non indexé. **Lecture terminée**, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et modèle ; schéma et contrôle de campagne ; plan de validation ; sept rapports indexés ; tests Shell ; commandes Git ciblées, contrôle de syntaxe, test ciblé, comparaison d’empreintes et sonde du contrôle multi-dépôts.

VERDICT: blocked