---
delta: sha256:4dcc50a25bcdb56e6f2963381b6835cd3a5eab618a137059c15556becc1c11ae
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
duration_s: 176
---
**Décision : blocked.** Niveau de revue : risqué. Reviewer effectif : Codex, reviewer adverse délégué.

## Standards

### 1. Le contrat d’empreinte contredit l’implémentation

- **Sévérité :** blocker.
- **Preuve :** le contrat exclut seulement « Historique / décisions » et « Incohérences ouvertes » de l’empreinte (`.docs/features/core/aic-shell-knowledge-reference-review.md:121-123`). Le script exclut désormais aussi « Copies remplacées » (`.ai/scripts/_knowledge-review.sh:193-204`). Seul un worklog mentionne ce nouveau contrat (`.docs/features/core/aic-shell-knowledge-reference-review.worklog.md:2-4`).
- **Impact :** le comportement central est **non vérifiable depuis la doc feature**. Un rapport reste valide après une modification que la fiche de contrat affirme devoir rendre l’empreinte différente.
- **Correction attendue :** mettre à jour la fiche `core/aic-shell-knowledge-reference-review`, notamment son périmètre, son contrat d’empreinte et sa validation.
- **Validation :** vérifier qu’une modification sous « Copies remplacées » conserve l’empreinte, tandis qu’une modification d’une section métier la change, dans le test propre à cette capacité.

### 2. Une source peut provenir d’un rapport obsolète

- **Sévérité :** blocker.
- **Preuve :** la validation exige que la source soit présente dans le rapport scellé (`.docs/features/workflow/knowledge-rule-copy-campaign.md:275-280`). Le test identifie le rapport scellé à partir de la signature (`tests/unit/test-knowledge-copy-campaign.sh:175-185`), mais recherche ensuite la source dans tous les rapports du dossier (`tests/unit/test-knowledge-copy-campaign.sh:242-243`).
- **Impact :** un ancien rapport non signé peut fournir la citation absente du rapport valide et autoriser le remplacement destructif d’une copie sans la preuve exigée.
- **Correction attendue :** conserver le chemin exact du rapport validé et chercher la source uniquement dans ce fichier.
- **Validation :** ajouter un rapport obsolète qui cite la source et un rapport scellé qui ne la cite pas ; la reprise doit être refusée et la copie rester intacte.

### 3. Le registre ne conserve pas correctement certains textes Markdown

- **Sévérité :** blocker.
- **Preuve :** une copie peut être une ligne de tableau Markdown (`.docs/features/workflow/knowledge-rule-copy-campaign.md:216-218`) et son texte exact doit être conservé avant remplacement (`:124-127`). Le registre place ce texte dans une cellule de tableau (`.docs/pilots/0000-template-reprise.md:69-71`), tandis que le test y injecte le contenu brut, avec les retours à la ligne seulement remplacés par des espaces (`tests/unit/test-knowledge-copy-campaign.sh:247-254`). Les caractères `|` ne sont pas protégés.
- **Impact :** une copie provenant d’un tableau casse la structure du registre ; la preuve durable exigée avant suppression devient ambiguë ou inexploitable.
- **Correction attendue :** stocker le texte exact dans un bloc délimité associé à l’identifiant, ou définir un encodage réversible qui protège les séparateurs et les retours à la ligne.
- **Validation :** reprendre une copie divergente contenant plusieurs lignes et des caractères `|`, puis relire automatiquement le registre et comparer le texte restauré octet par octet au champ `before`.

### 4. La troisième issue annoncée n’est pas testée

- **Sévérité :** major.
- **Preuve :** la fiche affirme que le cas où le code ne tranche pas est couvert (`.docs/features/workflow/knowledge-rule-copy-campaign.md:275-280`). Le scénario de campagne teste la référence non vérifiée, les citations incorrectes et une copie contredite puis remplacée (`tests/unit/test-knowledge-copy-campaign.sh:265-294`). La seule vérification du cas non tranchable porte sur la présence d’un titre dans le gabarit (`:322-323`), pas sur le maintien de la copie.
- **Impact :** une régression pourrait remplacer une copie alors que le code est ambigu, sans faire échouer le test présenté comme couvrant les trois issues.
- **Correction attendue :** ajouter un scénario avec des chemins de code contradictoires, vérifier que la fiche reste intacte et que l’incohérence ainsi que le registre sont renseignés.
- **Validation :** faire échouer ce scénario si la copie ou son lien change, puis vérifier les traces durables attendues.

Les analyses syntaxiques Bash, ShellCheck, `git diff --cached --check` et la parité des deux scripts avec leurs miroirs passent. Les tests fonctionnels n’ont pas été exécutés, car le bac à sable en lecture seule interdit leurs fichiers temporaires. La cartographie automatique des fiches a échoué pour la même raison ; aucune absence de couverture n’en a été déduite. Aucun fichier n’a été modifié.

Sources : fiches `workflow/knowledge-rule-copy-campaign` et `core/aic-shell-knowledge-reference-review` ; guide `.ai/workflows/business-knowledge.md` ; scripts et tests cités ; commandes `git status --short`, diffs staged ciblés, `rg`, `bash -n`, ShellCheck, contrôles de parité et contrôle Git.

VERDICT: blocked