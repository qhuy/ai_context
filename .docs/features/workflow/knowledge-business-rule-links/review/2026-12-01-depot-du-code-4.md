---
delta: sha256:cd450553688ccee8d8eeaa55c1dc161a042654d4a23b26a8fb7f04e5beeb42a0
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
duration_s: 154
previous_delta: sha256:02c7765897fc2a0511e8333f8e723e70d4033f60cd8f9a8fd15c866b72f72045
---
**Décision : blocked.** La correction ne supprime pas la procédure qui recrée une référence dans chaque projet. Elle laisse aussi un conflit entre le dépôt du code et le hub comme emplacement canonique.

Reviewer effectif : Codex, reviewer délégué en lecture seule. Niveau `risky` maintenu. Aucun sous-agent lancé.

Contexte chargé : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; plan de validation ; modules de revue métier, documentation, socle commun et odeurs de conception.

## Vérification des constats précédents

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** les formulations visées désignent maintenant le dépôt du code dans la description et les décisions (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:215-221`) ainsi que dans l’exemple (`.ai/workflows/business-knowledge.md:938-940`). Le test refuse les anciennes variantes (`tests/unit/test-business-knowledge-pointers.sh:153-160`).
- **Impact :** ces formulations précises ne dirigent plus vers le projet consommateur. Un autre conflit de placement subsiste toutefois dans le nouveau constat N1.
- **Correction attendue :** aucune pour les formulations visées par P1.
- **Validation :** les assertions correspondantes ont été franchies avant l’arrêt ultérieur du test sur `mktemp`.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche choisit le dépôt dont le code produit le résultat observable et traite le contrôle redondant comme une citation (`.docs/features/workflow/knowledge-business-rule-links.md:242-246`). Le test exige ce critère (`tests/unit/test-business-knowledge-pointers.sh:163-164`).
- **Impact :** le cas où plusieurs dépôts codent différentes parties de la règle est déterministe.
- **Correction attendue :** aucune.
- **Validation :** vérifier ce choix sur le scénario C#/SQL décrit dans la fiche.

### P3 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt.
- **Preuve :** le plan n’autorise que les codes 0 et 2 et interdit toute modification après les codes 1 et 3 (`.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`). Le guide définit les mêmes issues (`.ai/workflows/business-knowledge.md:818-827`).
- **Impact :** une erreur technique ne peut plus être acceptée comme preuve d’applicabilité.
- **Correction attendue :** aucune.
- **Validation :** exercer les quatre codes pendant la campagne réelle.

### P4 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** pour une règle sans code, la fiche exige le dépôt qui la codera et arrête le cadrage tant qu’il reste indécis (`.docs/features/workflow/knowledge-business-rule-links.md:247-254`). Le guide porte la même règle (`.ai/workflows/business-knowledge.md:466-472`) et le test l’exige (`tests/unit/test-business-knowledge-pointers.sh:165-166`).
- **Impact :** une référence ne peut plus être placée arbitrairement avant son implémentation.
- **Correction attendue :** aucune.
- **Validation :** tester une règle nouvelle avec deux dépôts candidats et vérifier l’arrêt tant qu’aucun dépôt n’est confirmé.

### P5 — levé

- **Sévérité initiale :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs concernés ne portent plus d’espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`) et `git diff --cached --check` passe.
- **Impact :** le contrôle déterministe des espaces est vert.
- **Correction attendue :** aucune.
- **Validation :** `git diff --cached --check`.

### P6 — non levé

- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche active conserve « chaque projet porte ses propres références » dans son titre, ses mots-clés, son objectif et ses décisions (`.docs/features/workflow/knowledge-reference-extraction.md:4-13`, `:53-66`, `:171-172`). Elle demande toujours de recréer la référence dans le projet consommateur et de relier ses fiches localement (`:79-81`, `:250-260`). Le guide permet encore à chaque projet de rapatrier la référence à son tour (`.ai/workflows/business-knowledge.md:516-523`). Seul le paragraphe de précondition et une ligne de contrat ont été corrigés (`.ai/workflows/business-knowledge.md:499-505`, `.docs/features/workflow/knowledge-reference-extraction.md:278-282`). Le comportement central reste **non vérifiable depuis la doc feature**.
- **Impact :** un projet consommateur peut encore dupliquer la référence du dépôt du code, puis contribuer au retrait de la source canonique.
- **Correction attendue :** aligner toute la fiche de rapatriement et les étapes 2 à 4 du guide sur une migration unique vers le dépôt du code. Les autres projets doivent seulement remplacer leur ancien lien par un lien vers cette référence canonique.
- **Validation :** couvrir deux scénarios : code maintenu dans le dépôt distant, donc aucune copie ; code réellement transféré, donc migration unique puis mise à jour des liens de tous les consommateurs. Le test doit aussi contrôler `knowledge-reference-extraction.md`, actuellement absent de sa liste (`tests/unit/test-business-knowledge-pointers.sh:153-158`).

## Nouveau constat bloquant

### N1 — le hub et le dépôt du code sont tous deux présentés comme canoniques

- **Classement :** manqué au premier passage.
- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche et le guide choisissent le hub dès qu’une règle est partagée entre projets sans dépôt commun (`.docs/features/workflow/knowledge-business-rule-links.md:72-75`, `:215-221`, `.ai/workflows/business-knowledge.md:125-129`). Ils imposent parallèlement le dépôt du code lorsqu’un projet consomme une règle codée dans un autre dépôt (`.docs/features/workflow/knowledge-business-rule-links.md:237-246`, `.ai/workflows/business-knowledge.md:363-372`). Ces conditions se recouvrent lorsqu’un dépôt porte le code et qu’un autre projet le consomme. L’exemple choisit encore le hub sur le seul critère de deux projets sans dépôt commun (`.ai/workflows/business-knowledge.md:933-940`). La priorité entre les deux emplacements est **non vérifiable depuis la doc feature**.
- **Impact :** pour une même règle codée dans le dépôt CRM et consommée par un front séparé, un agent peut créer une fiche dans le dépôt CRM tandis qu’un autre publie la règle dans le hub. Deux sources de vérité redeviennent possibles.
- **Correction attendue :** définir un ordre de priorité explicite entre fiche du dépôt du code et hub, puis aligner le résumé, les décisions, le guide, l’exemple et le miroir. Le test doit couvrir le chevauchement des deux conditions.
- **Validation :** tester une règle codée dans un dépôt, consommée par un second dépôt sans dépôt commun, et vérifier qu’un seul emplacement canonique est obtenu.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le test ciblé franchit les assertions ajoutées, puis s’arrête sur `mktemp`, interdit par le bac à sable. Aucun résultat complet n’est disponible.
- `review-delta.sh --staged`, `review-level.sh --staged` et le routage automatique des fiches échouent également faute de fichier temporaire.
- L’état reste inchangé : dix fichiers indexés et aucun changement non indexé. **Lecture terminée**, sans modification durable.

Sources : delta indexé ciblé ; fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; plan de validation ; rapports précédents ; test shell ; commandes `git status --short`, `git diff --cached --check`, `bash -n`, test ciblé et recherches `rg`.

VERDICT: blocked