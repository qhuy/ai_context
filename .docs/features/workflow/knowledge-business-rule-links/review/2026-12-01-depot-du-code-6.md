---
delta: sha256:449880f0e2b4a175f8dfec574a54f329e87010d3eaa7693b3679e78f81626fef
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
duration_s: 244
previous_delta: sha256:6df70e2a213268d54ec0611e714ddb3965a87921c89d25ecc3c60874282920f1
---
**Décision : blocked.** La correction lève la contradiction de l’exemple CRM, mais le scénario où deux dépôts codent séparément la règle ne définit pas comment établir une référence vérifiée contre les deux implémentations.

Reviewer effectif : Codex, reviewer délégué en lecture seule. Niveau `risky` maintenu depuis la revue précédente. Aucun sous-agent lancé.

## Vérification des constats précédents

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la description et les décisions désignent le dépôt dont le code porte la règle (`.docs/features/workflow/knowledge-business-rule-links.md:7`, `:216-222`).
- **Impact :** les formulations concernées ne dirigent plus vers le dépôt consommateur.
- **Correction attendue :** aucune pour ce constat.
- **Validation :** les assertions documentaires précédant la création des fichiers temporaires passent.

### P2 — levé

- **Sévérité initiale :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** le dépôt retenu est celui qui produit le résultat observable ; le contrôle redondant est seulement cité (`.docs/features/workflow/knowledge-business-rule-links.md:243-247`, `.ai/workflows/business-knowledge.md:371-374`).
- **Impact :** le cas où plusieurs dépôts participent à une même décision devient déterministe.
- **Correction attendue :** aucune.
- **Validation :** le test exige ce critère (`tests/unit/test-business-knowledge-pointers.sh:163-164`). Le scénario C#/SQL réel reste à exercer.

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
- **Preuve :** une règle sans code est créée dans le dépôt qui la codera et le cadrage s’arrête tant que celui-ci n’est pas confirmé (`.docs/features/workflow/knowledge-business-rule-links.md:252-255`, `.ai/workflows/business-knowledge.md:468-474`).
- **Impact :** la référence ne peut plus être rangée arbitrairement avant l’implémentation.
- **Correction attendue :** aucune.
- **Validation :** le test exige les deux conditions (`tests/unit/test-business-knowledge-pointers.sh:165-166`).

### P5 — levé

- **Sévérité initiale :** minor.
- **Famille :** hygiène Markdown.
- **Preuve :** les champs concernés n’ont plus d’espace final (`.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code.md:3-4`) et `git diff --cached --check` rend 0.
- **Impact :** le contrôle déterministe du format est vert.
- **Correction attendue :** aucune.
- **Validation :** `git diff --cached --check`.

### P6 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** la fiche décrit une migration unique vers le dépôt du code (`.docs/features/workflow/knowledge-reference-extraction.md:82-85`, `:257-291`). Le guide conserve le lien inter-dépôts lorsque le code reste distant et demande aux autres projets de modifier uniquement leur lien (`.ai/workflows/business-knowledge.md:501-529`).
- **Impact :** un projet consommateur n’est plus invité à dupliquer la référence.
- **Correction attendue :** aucune.
- **Validation :** les scénarios « code distant conservé » et « code réellement transféré » restent à jouer.

### P7 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas défini uniformément.
- **Preuve :** l’exemple précise désormais que le CRM et le front codent séparément la règle, ce qui justifie le hub. Il donne aussi le contre-exemple où le CRM seul porte le code et où le front utilise un lien inter-dépôts (`.ai/workflows/business-knowledge.md:935-943`). Le modèle est identique après substitution de `{{ docs_root }}`.
- **Impact :** l’exemple ne crée plus directement une référence dans le hub pour une règle portée uniquement par le CRM.
- **Correction attendue :** aucune pour cette contradiction.
- **Validation :** l’assertion sur le bloc complet de l’exemple passe (`tests/unit/test-business-knowledge-pointers.sh:175-179`).

### P8 — non levé

Ancien constat N1 de la revue précédente.

- **Sévérité :** major.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas contrôlé uniformément.
- **Preuve :** le test n’emploie plus l’ancre de fin inefficace, mais son nouveau motif ne recherche pas la formulation initialement signalée, « chaque projet porte ses propres références » (`tests/unit/test-business-knowledge-pointers.sh:153-158`). Une sonde avec cette phrase au milieu d’un texte rend `old_phrase_detected=no`. L’assertion positive sur l’exemple a bien été ajoutée (`:175-179`).
- **Impact :** l’ancienne consigne exacte peut être réintroduite dans une section normative sans faire échouer cette protection.
- **Correction attendue :** contrôler explicitement cette formulation dans les seules sections normatives, afin de ne pas bloquer sa citation dans l’historique.
- **Validation :** injecter la formulation au milieu d’une section normative de chaque document contrôlé et vérifier que le test échoue.

## Nouveau constat bloquant

### N1 — la règle du hub peut être déclarée vérifiée après la lecture d’une seule des deux implémentations

- **Classement :** révélé par la correction.
- **Sévérité :** blocker.
- **Famille récurrente :** une source de vérité n’est pas définie uniformément lorsque plusieurs dépôts portent la règle.
- **Preuve :** l’exemple corrigé affirme que le CRM et le front codent chacun la règle (`.ai/workflows/business-knowledge.md:935-940`), mais la fiche du hub ne cite que le CRM comme projet source, preuve de fraîcheur et référence source (`:945-965`). Pendant une reprise, le guide affirme pourtant que le code fait foi (`:21-25`). La fiche feature considère une règle vérifiée dès que la preuve de fraîcheur est non vide (`.docs/features/workflow/knowledge-business-rule-links.md:187-190`), sans exiger la vérification de chaque implémentation. La campagne accepte ensuite une règle du hub simplement publiée avec cette preuve (`.ai/workflows/business-knowledge.md:784-796`). Le comportement en cas d’accord ou de divergence entre les deux codes est **non vérifiable depuis la doc feature**.
- **Impact :** une référence peut être présentée comme applicable après la seule revue du CRM alors que le front applique une variante différente. Une campagne peut alors remplacer des documents du front à partir d’une autorité qui n’a jamais vérifié son code.
- **Correction attendue :** définir le contrat des règles codées séparément : recenser chaque dépôt qui implémente la règle, vérifier chaque implémentation, décrire le traitement des divergences et interdire l’état applicable tant qu’un dépôt reste non vérifié ou contradictoire. Aligner l’exemple, ses `source_refs`, la fiche feature et le test.
- **Validation :** tester deux dépôts avec des implémentations identiques puis divergentes. Seul le premier cas, après vérification des deux sources, doit permettre la publication applicable et la campagne.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Les assertions ciblées jusqu’à la première création temporaire passent.
- Le test complet s’arrête sur `mktemp`, interdit par le bac à sable ; aucun résultat complet n’est disponible.
- Le guide et son modèle sont identiques après substitution de `{{ docs_root }}`.
- `review-delta.sh`, `review-level.sh`, la recherche et le routage des fiches échouent faute de fichier temporaire. Ces échecs ne constituent pas une validation.
- L’état final comporte douze fichiers indexés et aucun changement non indexé. **Lecture terminée**, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-rule-copy-campaign` et `core/knowledge-source-contract` ; guide métier et modèle ; plan de validation ; cinq rapports précédents ; test shell ; commandes Git ciblées, contrôle de syntaxe, comparaison du modèle, test ciblé et sondes des assertions.

VERDICT: blocked