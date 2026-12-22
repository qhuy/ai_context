---
delta: sha256:21ed33e7f6272d2e0499f8227de4d87b5858c622e13b62a1a1f1dbdeab39e3c3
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
duration_s: 220
---
Décision : **blocked**. Reviewer effectif : Codex, sur les fichiers staged uniquement.

### Standards

1. **Sévérité : blocker**

   **Preuve :** `.ai/scripts/check-agent-config.sh:29-35` introduit le helper générique privé `read_all_lines`. Le journal `.docs/features/quality/agent-config-validation.worklog.md:185-223` ne consigne ni recherche des capacités existantes, ni candidats examinés, ni décision « réutiliser, étendre ou créer ». Cette trace est obligatoire, y compris pour une fonction privée, et son absence constitue explicitement un refus de revue (`.ai/rules/utility-reuse.md:3-28,101-105`, `.ai/review/common.md:46-54`).

   **Impact :** aucune preuve ne permet d’écarter une duplication d’un mécanisme shell déjà traité dans `_lib.sh` et `dev-batch.sh`, ni de vérifier le bon rattachement de cette capacité distribuée au modèle.

   **Correction attendue :** documenter la recherche dans la fiche ou son journal, nommer les implémentations candidates, puis justifier le choix. Si ce helper générique est conservé, documenter sa racine et son rattachement de capacité ; si une extraction partagée est retenue, ouvrir le passage explicite vers le périmètre concerné.

   **Validation :** relire la décision documentée, refaire la recherche ciblée, puis lancer `check-features.sh --no-write`.

2. **Sévérité : major**

   **Preuve :** `tests/unit/test-check-agent-config.sh:260` utilise `cat … | grep -q` sous `set -o pipefail` activé à la ligne 4. Avec une sortie volumineuse contenant le message recherché, la reproduction rend `pipeline_status=141` puis `negated_status=0` : l’assertion considère donc à tort que le message est absent. Ce défaut est précisément celui documenté par `.docs/features/core/tubes-lecteur-sortie-precoce.md:49-55`.

   **Impact :** le nouveau test peut passer alors que « Interrupted system call » est bien présent ; il ne protège donc pas de manière fiable la régression qu’il prétend couvrir.

   **Correction attendue :** appeler directement `grep` sur les deux fichiers, sans tube alimenté par `cat`, par exemple `grep -q 'Interrupted system call' "$b32/err.txt" "$b32/out.stderr"`.

   **Validation :** injecter le message au début d’un fichier dépassant la taille du tube et vérifier que le test échoue, puis exécuter `tests/unit/test-check-agent-config.sh` sous Bash 3.2.

### Vérifications

`bash -n`, ShellCheck au niveau erreur, `git diff --cached --check` et la validation de la configuration sous Bash 5 passent. Le test unitaire complet n’a pas été lancé, car il écrit des fichiers temporaires et cette session est strictement en lecture seule. Aucune modification du dépôt n’a été effectuée.

Sources : fiche `quality/agent-config-validation` ; règle `.ai/rules/utility-reuse.md` ; delta staged ciblé ; reproduction du tube sous Bash 3.2 ; commandes `bash -n`, `shellcheck -S error`, `git diff --cached --check` et `/opt/homebrew/bin/bash .ai/scripts/check-agent-config.sh`.

VERDICT: blocked
