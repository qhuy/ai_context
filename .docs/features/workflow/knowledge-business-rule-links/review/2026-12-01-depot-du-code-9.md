---
delta: sha256:0a453ca60e4f252e81817c0c50faf49dacd03900f483502c0b86c031a342fd2f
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
duration_s: 204
previous_delta: sha256:a0d2fc42ec25e22f2e26bead1a8032dc144310e6747901e0239185b613c4d081
---
**Décision : blocked.** La correction retire bien le cas qui exigeait une preuve par dépôt, mais elle introduit une contradiction bloquante : les règles du hub viennent désormais d’un texte, tandis que la campagne continue de les considérer comme vérifiées contre le code et peut les corriger d’après ce code.

Reviewer effectif : Codex, en lecture seule, sans sous-agent. Niveau `risky` maintenu.

Contexte chargé : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; plan de validation ; contrôle de campagne ; tests et rapports indexés.

## Vérification des constats précédents

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la description et la décision désignent le dépôt dont le code porte la règle (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:215-221`).
- **Impact :** les passages visés ne dirigent plus vers le dépôt consommateur.
- **Correction attendue :** aucune pour ces passages.
- **Validation :** les assertions documentaires correspondantes passent avant l’échec environnemental du test complet.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** lorsque plusieurs dépôts participent à une décision, la référence va dans celui qui produit le résultat observable ; un contrôle redondant est seulement cité (`.docs/features/workflow/knowledge-business-rule-links.md:242-246`).
- **Impact :** le choix du dépôt est déterministe pour ce scénario.
- **Correction attendue :** aucune.
- **Validation :** le test exige ce critère (`tests/unit/test-business-knowledge-pointers.sh:171-172`) ; le scénario réel reste à exercer.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt.
- **Preuve :** seuls les codes 0 et 2 autorisent la poursuite ; les codes 1 et 3 interdisent toute modification (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`).
- **Impact :** une erreur technique ne peut plus être acceptée comme preuve d’applicabilité.
- **Correction attendue :** aucune.
- **Validation :** exercer les quatre codes pendant la campagne réelle.

### P4 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** une règle sans code est créée dans le dépôt qui la codera ; le cadrage s’arrête tant que ce dépôt n’est pas décidé (`.ai/workflows/business-knowledge.md:470-476`, `.docs/features/workflow/knowledge-business-rule-links.md:258-260`).
- **Impact :** la référence ne peut plus être rangée arbitrairement avant son implémentation.
- **Correction attendue :** aucune.
- **Validation :** le test contrôle le dépôt futur et l’arrêt du cadrage (`tests/unit/test-business-knowledge-pointers.sh:173-174`).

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
- **Preuve :** le rapatriement est une migration unique vers le dépôt du code ; les autres projets mettent uniquement leur lien à jour (`.docs/features/workflow/knowledge-reference-extraction.md:258-268`, `.ai/workflows/business-knowledge.md:501-530`).
- **Impact :** un dépôt consommateur n’est plus invité à dupliquer la référence.
- **Correction attendue :** aucune.
- **Validation :** exercer les scénarios « code distant conservé » et « code réellement transféré ».

### P7 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** l’exemple du hub décrit maintenant une règle issue d’un contrat et donne explicitement le dépôt CRM comme contre-exemple lorsqu’un code porte la règle (`.ai/workflows/business-knowledge.md:935-963`).
- **Impact :** l’exemple ne publie plus dans le hub une règle présentée comme provenant du seul code CRM.
- **Correction attendue :** aucune pour cette contradiction.
- **Validation :** le test contrôle le scénario contractuel, le contre-exemple et la source du contrat (`tests/unit/test-business-knowledge-pointers.sh:193-200`).

### P8 — non levé

- **Sévérité :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas contrôlé uniformément.
- **Preuve :** le guide conserve la consigne normative « Chaque projet porte ses propres fiches de référence » (`.ai/workflows/business-knowledge.md:367`, miroir à la même ligne), alors que les lignes suivantes interdisent justement au projet consommateur de recopier la référence. Le test ne refuse que l’ancienne phrase suivie de « une règle appliquée par un projet » (`tests/unit/test-business-knowledge-pointers.sh:182-184`) ; la formulation courante utilise « une règle a sa référence » et échappe au contrôle. La sonde du motif rend `placement_guard_exit=1`.
- **Impact :** le contrôle reste vert malgré une consigne générale qui peut conduire un projet consommateur à recréer une référence locale.
- **Correction attendue :** remplacer cette phrase par une formulation centrée sur la règle et le dépôt du code, puis faire refuser le préfixe ancien dans les sections normatives du guide et du miroir.
- **Validation :** la formulation actuelle doit faire échouer la sonde, puis le test complet doit passer après correction.

### P9 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** une source de vérité n’est pas vérifiée uniformément lorsque plusieurs dépôts portent la règle.
- **Preuve :** ce scénario est désormais exclu : lorsqu’une règle est codée séparément par plusieurs dépôts sans dépôt commun, le cadrage s’arrête (`.ai/workflows/business-knowledge.md:125-133`, `.docs/features/workflow/knowledge-business-rule-links.md:252-257`). L’exemple du hub porte maintenant une source contractuelle, non deux implémentations (`.ai/workflows/business-knowledge.md:940-963`).
- **Impact :** le contrat courant n’autorise plus une campagne multi-implémentations sur la base d’une preuve unique.
- **Correction attendue :** aucune pour le scénario retiré.
- **Validation :** le test exige l’arrêt du cadrage et refuse l’ancien régime multi-dépôts (`tests/unit/test-business-knowledge-pointers.sh:185-200`).

## Métier — nouveau bloquant

### N1 — une règle contractuelle du hub est traitée comme vérifiée contre le code

- **Classement :** introduit par la correction.
- **Sévérité :** blocker.
- **Famille récurrente :** l’autorité et la vérification d’une source de vérité ne sont pas définies uniformément.
- **Preuve :** le nouveau contrat réserve le hub aux règles venant d’un texte et non d’un code (`.ai/workflows/business-knowledge.md:125-133`). L’exemple porte une preuve de lecture du contrat (`:957-963`). Pourtant, la campagne exige que toute référence, règle du hub comprise, soit « vérifiée contre le code » (`:786-798`) et permet ensuite de corriger la référence d’après ce code (`:849-866`). Le contrôle réel du hub vérifie seulement `published`, `freshness.status: verified` et une preuve non vide (`.ai/scripts/knowledge.sh:1896-1905`). Une sonde avec la seule preuve « Contrat organisateurs relu, article 4 » produit `{"verified":true,"problems":[]}`.
- **Impact :** une règle dont l’autorité est un contrat peut être présentée comme vérifiée contre le code sans qu’aucun code ait été relu. Si une implémentation diverge, la campagne peut ensuite modifier la référence contractuelle d’après cette implémentation, inversant la source de vérité.
- **Correction attendue :** définir un parcours distinct pour les règles du hub issues d’un texte. Soit elles sont exclues de cette campagne fondée sur le code, soit leur vérification et le traitement des divergences restent fondés sur le texte source et ne corrigent jamais la règle d’après une implémentation. Aligner le guide, `copies --check`, le plan et les tests fonctionnels.
- **Validation :** tester une règle du hub avec preuve contractuelle et un code divergent. Elle ne doit pas être déclarée « vérifiée contre le code » ni être corrigée d’après ce code sans décision explicitement documentée.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le test ciblé franchit les assertions modifiées, puis échoue à sa première utilisation de `mktemp`, interdite par le bac à sable ; aucun résultat complet n’est disponible.
- Le guide et son miroir ont la même empreinte après substitution de `{{ docs_root }}`.
- `review-delta.sh`, `review-level.sh`, la recherche et le routage des fiches échouent faute de fichiers temporaires.
- L’état final comporte quinze fichiers indexés et aucune modification non indexée. **Lecture terminée**, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; plan de validation ; schéma et contrôle de campagne ; huit rapports indexés ; tests Shell ; commandes Git ciblées, contrôle de syntaxe, contrôle de format, comparaison d’empreintes et sondes des deux défauts.
VERDICT: blocked