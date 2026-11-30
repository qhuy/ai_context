---
delta: sha256:1a91198acfe7ae7caf576681a82be743ce57c60d380217d4935a6221195718c9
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
duration_s: 155
---
**Décision : blocked.** Le delta modifie une règle métier centrale et autorise la suppression de copies divergentes sans que toutes les barrières documentées soient réellement validées. Niveau de revue : risqué. Reviewer effectif : Codex, reviewer adverse délégué.

## Métier

### 1. La fiche décrit encore l’ancien comportement

- **Sévérité :** blocker.
- **Preuve :** `.docs/features/workflow/knowledge-rule-copy-campaign.md:13` affirme que seules les copies fidèles sont reprises et que les divergences deviennent des questions. Les lignes `68-74` imposent désormais aussi le remplacement des copies contredites par le code.
- **Impact :** le comportement central est **non vérifiable depuis la doc feature**. La recherche de fiches expose un contrat opposé au corps de la fiche.
- **Correction attendue :** aligner la description indexée, l’objectif et la validation sur les trois issues actuelles : copie fidèle, copie contredite par le code et cas non tranchable.
- **Validation :** rechercher les formulations « seules les copies fidèles » et « divergences en questions métier », puis relire intégralement la fiche.

### 2. Une copie remplacée ouvre et n’ouvre pas une incohérence

- **Sévérité :** blocker.
- **Preuve :** la fiche affirme que seul un code non tranchable ouvre une incohérence (`.docs/features/workflow/knowledge-rule-copy-campaign.md:155-160`), puis exige une ligne `copie remplacée` dans `## Incohérences ouvertes` (`:166-169`, `:242-244`). Le guide contient la même opposition entre `.ai/workflows/business-knowledge.md:539-546` et `:792-814`. Cette section est réellement comptée comme ouverte par `.ai/scripts/_knowledge-review.sh:167-174`, puis peut produire `accuracy_mismatch` dans `.ai/scripts/knowledge.sh:814-818`.
- **Impact :** le cycle d’exactitude est indécidable : une reprise censée ne pas créer de conflit crée pourtant un état ouvert qui interdit certaines valeurs d’exactitude. Le comportement est **non vérifiable depuis la doc feature**.
- **Correction attendue :** placer les copies remplacées dans une section de trace distincte, non comptée comme incohérence ouverte, puis aligner le guide, la recherche et les contrôles. À défaut, assumer explicitement l’ouverture d’une incohérence et adapter le cycle d’état.
- **Validation :** créer une référence avec une copie remplacée, exécuter `knowledge check-links --reviews --json` et vérifier qu’elle suit sans ambiguïté l’état documenté.

## Standards

### 3. Les copies fidèles sont remplacées avant vérification de leur référence

- **Sévérité :** blocker.
- **Preuve :** toute reprise exige une référence vérifiée dans `.docs/features/workflow/knowledge-rule-copy-campaign.md:117-119` et `:233-240`. Pourtant, `tests/unit/test-knowledge-copy-campaign.sh:182-185` effectue quatre reprises fidèles sans cette précondition. Le test démontre ensuite que la référence principale n’est pas vérifiée à la ligne `220` et ne crée son rapport qu’aux lignes `228-235`.
- **Impact :** l’essai présenté comme une campagne complète valide des écritures interdites par l’invariant.
- **Correction attendue :** faire vérifier la référence dans la fonction de reprise fidèle et créer les rapports nécessaires avant toute reprise.
- **Validation :** ajouter un cas fidèle sans rapport qui doit laisser la fiche intacte, puis vérifier que chaque reprise positive commence après une vérification valide.

### 4. La ligne de code citée n’est pas contrôlée

- **Sévérité :** blocker.
- **Preuve :** `tests/unit/test-knowledge-copy-campaign.sh:199-203` reçoit une preuve `fichier:ligne`, supprime la ligne avec `${code%:*}` et cherche la valeur dans tout le fichier. La fonction ne vérifie pas non plus que cette source figure dans le rapport validé.
- **Impact :** une valeur située ailleurs dans le fichier, ou absente du rapport, peut autoriser le remplacement destructif d’une copie sur la base d’une citation fausse.
- **Correction attendue :** analyser la ligne ou la plage exacte, contrôler la valeur uniquement à cet emplacement et vérifier que cette source appartient au rapport scellé.
- **Validation :** ajouter deux refus : valeur présente à une autre ligne du même fichier et fichier non cité par le rapport.

### 5. La trace durable obligatoire n’est pas exercée avant la mutation

- **Sévérité :** blocker.
- **Preuve :** le contrat exige avant remplacement le registre, les lignes de code et l’incohérence de référence (`.docs/features/workflow/knowledge-rule-copy-campaign.md:120-123`, `:242-244`). Le test écrit seulement le texte dans un fichier temporaire à `tests/unit/test-knowledge-copy-campaign.sh:207-209`, puis modifie la fiche aux lignes `210-215`. Il ne remplit ni le fichier de pilotage ni la référence.
- **Impact :** le test passe même si la campagne détruit le texte original sans preuve durable et sans question consultable.
- **Correction attendue :** matérialiser dans le corpus le registre et la trace de référence avant la mutation, avec identifiant, texte exact, source et question.
- **Validation :** faire échouer le scénario si un champ manque ou si la fiche est modifiée avant l’écriture des deux traces.

## Vérifications

`git diff --cached --check` et les analyses syntaxiques Bash passent. Le script et son miroir sont identiques ; les deux autres miroirs ne diffèrent que par les variables de gabarit attendues. Les tests fonctionnels n’ont pas été exécutés, car leur création de fichiers temporaires est incompatible avec ce bac à sable en lecture seule.

**État : Lecture terminée.** Aucun fichier n’a été modifié.

Sources : contrats `.ai/review/application-review.md`, `common.md`, `smells.md`, `business.md` et `documentation.md` ; fiches workflow citées ; `.ai/workflows/business-knowledge.md` ; `.ai/scripts/knowledge.sh` et `_knowledge-review.sh` ; tests staged ; commandes Git, `rg`, `bash -n`, `cmp` et `diff`.

VERDICT: blocked