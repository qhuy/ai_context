---
delta: sha256:6b23b4e57fff7617819a264694d0745ae7d3b40cf986701da28381c3279eec52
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
duration_s: 256
previous_delta: sha256:7394838154f43edc720d3189895e752525ab11fd775024452facd1c3ac5878c7
---
**Décision : blocked.** Les deux défauts fonctionnels précédents sont corrigés, mais la correction conserve deux lecteurs Markdown indépendants, ce que le contrat du dépôt classe comme bloquant.

## Vérification de la revue précédente

- **P1 — levé.** La clôture vérifie désormais le même caractère et une longueur au moins égale à l’ouverture (`.ai/scripts/features-search.sh:134-145`). Les deux régressions demandées sont présentes (`tests/unit/test-features-search-rule-references.sh:105-125`, `:169-173`).
  **Famille récurrente : la lecture des blocs Markdown existe dans plusieurs implémentations susceptibles de diverger.**

- **P2 — levé.** La ligne de repli contient uniquement le littéral `<termes>` et ne reprend plus la requête (`.ai/scripts/features-search.sh:370-373`). Le test vérifie l’absence de recopie d’une substitution de commande (`tests/unit/test-features-search-rule-references.sh:154-167`).
  **Famille récurrente : une entrée utilisateur était auparavant intégrée dans une commande proposée.**

## Standards

### N1 — nouveau blocker, révélé par la correction

**Famille récurrente : la lecture des blocs Markdown reste dupliquée dans deux programmes indépendants.**

- **Sévérité :** blocker
- **Preuve :** `.ai/scripts/features-search.sh:134-145` réimplémente la détection des clôtures déjà présente dans `.ai/scripts/_knowledge-review.sh:110-122`. La fiche reconnaît explicitement « deux copies de la même règle Markdown » (`.docs/features/core/rule-reference-search.md:131-140`). Cette copie contrevient au contrat bloquant de réutilisation (`.ai/review/common.md:48-54`) et la trace ne contient pas les requêtes de recherche exigées par `.ai/rules/utility-reuse.md:14-24`.
- **Impact :** les deux lecteurs peuvent diverger de nouveau. Cette divergence est précisément la cause du faux négatif signalé lors de la première revue.
- **Correction attendue :** extraire un point d’entrée réellement partagé, utilisé par les deux lecteurs, puis documenter les recherches, les candidats examinés et le choix de réutilisation. Reporter la correction dans le modèle.
- **Validation :** exécuter `test-features-search-rule-references.sh` et `test-knowledge-reference-review.sh`, puis les contrôles de réutilisation et de parité du modèle.

### N2 — le mode JSON omet le repli en l’absence de résultat

**Famille : sortie JSON sans résultat.**

- **Sévérité :** major
- **Preuve :** le contrat exige un message dédié et le repli vers le hub lorsqu’aucun résultat n’est trouvé (`.docs/features/core/rule-reference-search.md:153-158`), et `--rules` doit être combinable avec `--json` (`:160-165`). Or la branche JSON sort dès `.ai/scripts/features-search.sh:375-382`, avant la production du repli aux lignes `385-388`. Le test d’absence de résultat ne couvre que la sortie texte (`tests/unit/test-features-search-rule-references.sh:182-187`).
- **Impact :** un consommateur JSON reçoit seulement `[]` et ne voit pas la recherche de secours requise pour une règle héritée du hub.
- **Correction attendue :** préserver `[]` sur la sortie standard, mais écrire l’indication de repli sur la sortie d’erreur avant de rendre le code 1.
- **Validation :** ajouter un cas `--rules --json` sans résultat qui contrôle séparément la sortie standard, la sortie d’erreur et le code retour.

## Vérifications

Reviewer effectif : Codex, en lecture seule et sans délégation. Niveau conservé à `risky`, le calcul automatique ayant échoué faute de fichier temporaire autorisé.

`git diff --cached --check` et les vérifications de syntaxe Bash passent. ShellCheck ne remonte que trois informations non bloquantes. Le script et son modèle rendu ont la même empreinte SHA-1. Le test dynamique n’a pas pu démarrer, car le bac à sable refuse son répertoire temporaire. Le dépôt est resté inchangé : **Lecture terminée**.

Sources : fiche `core/rule-reference-search` ; `.ai/scripts/features-search.sh`, `.ai/scripts/_knowledge-review.sh`, `template/.ai/scripts/features-search.sh.jinja`, tests ciblés et règle `.ai/rules/utility-reuse.md` ; commandes `git diff --cached --check`, `bash -n`, ShellCheck, comparaison d’empreintes et tentative du test ciblé.

VERDICT: blocked