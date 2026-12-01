---
delta: sha256:7394838154f43edc720d3189895e752525ab11fd775024452facd1c3ac5878c7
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
duration_s: 192
---
**Décision : blocked.** Le lecteur Markdown peut masquer une règle pourtant présente dans une section couverte.

## Métier

- **Sévérité : blocker**
- **Preuve :** `.ai/scripts/features-search.sh:134-139` inverse un simple booléen pour toute ligne commençant par trois accents graves ou tildes. Il ne vérifie ni le caractère ni la longueur du délimiteur ouvrant. Un délimiteur différent placé dans un bloc valide ferme donc artificiellement celui-ci et peut masquer le texte suivant. Cela contredit l’invariant `.docs/features/core/rule-reference-search.md:110-111` et le contrat `.docs/features/core/rule-reference-search.md:159-164`. Le dépôt contient déjà une lecture correcte fondée sur le caractère et la longueur dans `.ai/scripts/_knowledge-review.sh:110-122`.
- **Impact :** une référence applicable peut ne pas être retrouvée alors que le terme recherché figure bien dans sa section `Règle`, `Périmètre` ou `Exceptions`. Le comportement central de la feature devient faux négatif.
- **Correction attendue :** réutiliser ou extraire la gestion robuste des blocs délimités déjà présente dans `_knowledge-review.sh`, puis reporter la correction dans le miroir du modèle. La trace de réutilisation doit citer les recherches et les candidats examinés conformément à `.ai/rules/utility-reuse.md:14-24`.
- **Validation :** ajouter des tests avec un bloc `~~~` contenant une ligne ``` et un bloc ```` contenant une ligne ```. Vérifier qu’un terme placé après la véritable clôture reste indexé. Les cas équivalents existent déjà dans `tests/unit/test-knowledge-reference-review.sh:307-315`, mais le nouveau test ne couvre qu’une ouverture et une fermeture identiques dans `tests/unit/test-features-search-rule-references.sh:89-103`.

## Standards

- **Sévérité : major**
- **Preuve :** `.ai/scripts/features-search.sh:359` et son miroir construisent la commande de repli en plaçant directement la requête entre guillemets doubles. Une requête littérale comme `$(touch /tmp/x)` produit une commande contenant cette substitution active. Le test ne vérifie qu’une requête ordinaire dans `tests/unit/test-features-search-rule-references.sh:132-140`.
- **Impact :** si un humain ou un agent copie la commande proposée, une requête contenant `$()`, des accents graves ou un guillemet peut exécuter une commande locale. Une requête commençant par une option reconnue peut aussi changer la sémantique de `knowledge search`.
- **Correction attendue :** produire une représentation sûre avec `printf %q` et ajouter un séparateur `--` réellement compris par `knowledge search`, ou remplacer la ligne par une indication non exécutable.
- **Validation :** tester les requêtes contenant `$()`, des accents graves, des guillemets, des retours à la ligne et `--json`. Vérifier qu’elles arrivent littéralement au moteur de recherche et qu’aucune commande secondaire n’est exécutée.

## Vérifications

Reviewer effectif : Codex, en lecture seule et sans délégation. `bash -n` passe sur le script et son test staged ; `git diff --cached --check` ne remonte aucune erreur. ShellCheck ne signale que les deux inclusions dynamiques déjà annotées. Les tests dynamiques et le calcul automatique du niveau de revue n’ont pas pu s’exécuter, car le bac à sable interdit la création de leurs fichiers temporaires. Le dépôt est resté inchangé : état final **Lecture terminée**.

Sources : fiche `core/rule-reference-search` ; `.ai/scripts/features-search.sh`, `.ai/scripts/_knowledge-review.sh`, `tests/unit/test-features-search-rule-references.sh`, `tests/unit/test-knowledge-reference-review.sh` ; commandes `git diff --cached --check`, `bash -n`, ShellCheck et reproduction isolée du lecteur Markdown.

VERDICT: blocked