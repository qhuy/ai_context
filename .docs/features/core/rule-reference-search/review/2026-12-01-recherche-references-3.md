---
delta: sha256:98fe7052a7e96d2c517ccbe209b992af59e621326f1b370d1364c93b4d42d0ea
base:
head:
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 181
previous_delta: sha256:6b23b4e57fff7617819a264694d0745ae7d3b40cf986701da28381c3279eec52
---
**Décision : go avec réserves.** Les quatre constats antérieurs sont levés. Aucun nouveau constat bloquant n’est prouvé. La réserve concerne uniquement l’impossibilité d’exécuter les tests dynamiques dans le bac à sable.

## Vérification des constats précédents

- **P1 — levé.** La clôture Markdown vérifie le caractère et la longueur grâce à la fonction partagée `md_fence_line` (`.ai/scripts/_knowledge-review.sh:62-75`), appelée par la recherche (`.ai/scripts/features-search.sh:139-153`). Les régressions restent couvertes (`tests/unit/test-features-search-rule-references.sh:105-125`, `:169-173`).
  **Famille récurrente : la lecture des blocs Markdown risquait de diverger entre plusieurs implémentations.**

- **P2 — levé.** La commande proposée contient désormais le littéral fixe `<termes>`, jamais la requête utilisateur (`.ai/scripts/features-search.sh:368-369`, `:384-387`). Le test d’injection est présent (`tests/unit/test-features-search-rule-references.sh:163-167`).
  **Famille récurrente : une entrée utilisateur était auparavant intégrée dans une commande proposée.**

- **P3 — levé.** Il n’existe plus deux lecteurs indépendants : `KNOWLEDGE_MD_FENCE_AWK` fournit la fonction commune (`.ai/scripts/_knowledge-review.sh:55-76`), utilisée par le lecteur historique (`:130-132`) et par `--rules` (`.ai/scripts/features-search.sh:139-153`). La recherche de réutilisation, les candidats et la décision sont maintenant documentés (`.docs/features/core/rule-reference-search.md:133-149`).
  **Famille récurrente : la lecture des blocs Markdown risquait de diverger entre plusieurs implémentations.**

- **P4 — levé.** En JSON sans résultat, `[]` reste sur la sortie standard et le repli est écrit sur la sortie d’erreur avant le retour 1 (`.ai/scripts/features-search.sh:371-381`). Le test contrôle séparément sortie standard, sortie d’erreur et code retour (`tests/unit/test-features-search-rule-references.sh:189-195`).
  **Famille récurrente : la sortie JSON sans résultat omettait le chemin de secours.**

## Vérifications

Le niveau reste **risky** et le reviewer effectif est **Codex**, en lecture seule et sans délégation.

`git diff --cached --check`, `bash -n` et ShellCheck passent. Les corps du script et de son modèle sont identiques, hors nom de projet attendu ; le lecteur partagé et son modèle sont strictement identiques. La comparaison du lecteur `awk` avant et après extraction sur les sept fiches `reference` ou `contract` indexées ne montre aucune divergence.

Les deux tests ciblés et le calcul automatique du niveau n’ont pas pu démarrer : le bac à sable refuse la création de leurs répertoires temporaires. Le dépôt est resté inchangé : **Lecture terminée**.

Sources : fiches `core/rule-reference-search`, `core/aic-shell-knowledge-reference-review` et `core/feature-intent-retrieval` ; règle `.ai/rules/utility-reuse.md` ; scripts, modèles et test staged ; commandes `git diff --cached --check`, `bash -n`, ShellCheck, comparaisons de modèles, comparaison du lecteur `awk` et tentatives des tests ciblés.

VERDICT: go avec réserves