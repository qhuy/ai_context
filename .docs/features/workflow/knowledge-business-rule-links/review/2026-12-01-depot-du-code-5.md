---
delta: sha256:6df70e2a213268d54ec0611e714ddb3965a87921c89d25ecc3c60874282920f1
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
duration_s: 207
previous_delta: sha256:cd450553688ccee8d8eeaa55c1dc161a042654d4a23b26a8fb7f04e5beeb42a0
---
**Décision : blocked.** Le delta conserve une contradiction bloquante : l’exemple CRM annonce une référence dans le dépôt du code, mais crée ensuite cette même référence dans le hub.

Reviewer effectif : Codex, reviewer délégué en lecture seule. Niveau `risky` maintenu. Aucun sous-agent lancé.

## Vérification des constats précédents

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la description et les décisions désignent maintenant le dépôt du code (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:216-222`).
- **Impact :** les formulations visées ne dirigent plus vers le dépôt consommateur.
- **Correction attendue :** aucune pour ce constat précis.
- **Validation :** les assertions correspondantes du test ciblé sont franchies avant son arrêt ultérieur sur `mktemp`.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le dépôt retenu est celui dont le code produit le résultat observable ; le contrôle redondant est seulement cité (`.docs/features/workflow/knowledge-business-rule-links.md:238-247`, `.ai/workflows/business-knowledge.md:371-374`).
- **Impact :** le cas où plusieurs dépôts participent à la règle est déterministe.
- **Correction attendue :** aucune.
- **Validation :** exercer le scénario C#/SQL décrit dans la fiche.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt.
- **Preuve :** seuls les codes 0 et 2 permettent de poursuivre ; les codes 1 et 3 interdisent toute modification (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`).
- **Impact :** une erreur technique ne peut plus être acceptée comme preuve d’applicabilité.
- **Correction attendue :** aucune.
- **Validation :** exercer les quatre codes pendant la campagne réelle.

### P4 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** une règle sans code est créée dans le dépôt qui la codera ; le cadrage s’arrête tant que ce dépôt n’est pas confirmé (`.docs/features/workflow/knowledge-business-rule-links.md:252-255`, `.ai/workflows/business-knowledge.md:468-474`).
- **Impact :** la référence ne peut plus être placée arbitrairement avant l’implémentation.
- **Correction attendue :** aucune.
- **Validation :** tester une règle nouvelle avec deux dépôts candidats et vérifier l’arrêt en l’absence de décision.

### P5 — levé

- **Sévérité initiale :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs concernés ne portent plus d’espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`) et `git diff --cached --check` rend 0.
- **Impact :** le contrôle déterministe des espaces est vert.
- **Correction attendue :** aucune.
- **Validation :** `git diff --cached --check`.

### P6 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche décrit maintenant une migration unique vers le dépôt du code (`.docs/features/workflow/knowledge-reference-extraction.md:82-85`, `:257-291`). Le guide conserve le lien inter-dépôts quand le code reste distant et demande aux autres projets de modifier seulement leur lien (`.ai/workflows/business-knowledge.md:499-529`).
- **Impact :** un projet consommateur n’est plus invité à dupliquer la référence.
- **Correction attendue :** aucune pour la procédure centrale.
- **Validation :** couvrir les scénarios « code distant conservé » et « code réellement transféré ».

### P7 — non levé

Ancien constat N1 de la revue précédente.

- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** l’exemple affirme que le CRM code la règle et que sa référence est une fiche du dépôt CRM (`.ai/workflows/business-knowledge.md:938-943`). Il fournit pourtant immédiatement un fichier du hub `knowledge/crm/...` et des liens `knowledge://crm/...` (`.ai/workflows/business-knowledge.md:945-980`). Le miroir contient la même contradiction. Cela contredit la priorité explicitement définie par la fiche (`.docs/features/workflow/knowledge-business-rule-links.md:238-251`).
- **Impact :** un agent qui suit l’exemple peut publier dans le hub une deuxième source de vérité pour une règle déjà portée par le dépôt CRM.
- **Correction attendue :** remplacer tout le corps de l’exemple par une fiche `.docs/features/reference/...` et des liens `feature://`, ou changer réellement le scénario pour qu’aucun dépôt ne code seul la règle. Aligner le miroir.
- **Validation :** tester le bloc complet de l’exemple CRM et vérifier qu’il ne contient ni chemin `knowledge/` ni lien `knowledge://` lorsque le CRM porte seul le code.

Aucun nouveau bloquant distinct n’a été trouvé : le bloquant courant reste la famille déjà signalée par P7.

## Nouveau constat de standards

### N1 — la nouvelle protection contre l’ancien placement est inefficace

- **Sévérité :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas contrôlé uniformément.
- **Preuve :** le test aplatit tout le document puis cherche `chaque projet porte ses propres références$` (`tests/unit/test-business-knowledge-pointers.sh:153-156`). L’ancre `$` ne peut trouver cette formulation que si elle termine le document entier. La phrase existe pourtant au milieu de la fiche (`.docs/features/workflow/knowledge-reference-extraction.md:175-179`) et la sonde rend `anchored_regex_exit=1`. Le test ne contrôle pas non plus les chemins et liens du corps de l’exemple (`tests/unit/test-business-knowledge-pointers.sh:178-180`).
- **Impact :** le test peut rester vert malgré une consigne de placement ancienne ou un exemple contradictoire, comme dans le delta courant.
- **Correction attendue :** contrôler les sections normatives sans ancre de fin appliquée au document aplati, puis ajouter une assertion positive sur la forme complète de l’exemple CRM.
- **Validation :** injecter l’ancienne formulation au milieu d’un document de test et vérifier l’échec ; vérifier ensuite les versions guide et miroir.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le test ciblé franchit les nouvelles assertions, puis s’arrête sur `mktemp`, interdit par le bac à sable ; aucun résultat complet n’est disponible.
- `review-delta.sh --staged`, `review-level.sh --staged`, la recherche de fiches et leur routage échouent également faute de fichier temporaire.
- Les différences entre le guide et son miroir sont limitées aux variables attendues `{{ docs_root }}`.
- L’état reste à onze fichiers indexés, sans changement non indexé. **Lecture terminée**, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; plan de validation ; quatre rapports précédents ; test shell ; commandes Git ciblées, `diff`, `git grep`, `bash -n`, test ciblé et sondes des assertions.

VERDICT: blocked